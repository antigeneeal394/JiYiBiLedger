import { AppConstants } from '../common/constants/AppConstants';
import { DateUtils } from '../common/utils/DateUtils';
import { FormatUtils } from '../common/utils/FormatUtils';
import { FormSyncManager } from '../common/utils/FormSyncManager';
import { IconRegistry } from '../common/utils/IconRegistry';
import { AppIcon } from '../components/AppIcon';
import { BillShareModal } from '../components/BillShareModal';
import { BudgetEditSheet } from '../components/BudgetEditSheet';
import { LedgerCalendarView } from '../components/LedgerCalendarView';
import { PeriodGridPickerModal } from '../components/PeriodGridPickerModal';
import { RecurringManageSheet } from '../components/RecurringManageSheet';
import { TransactionDetailSheet } from '../components/TransactionDetailSheet';
import { LedgerRepository, MonthHomeSnapshot } from '../data/LedgerRepository';
import { PreferencesManager } from '../data/PreferencesManager';
import { RdbHelper } from '../data/RdbHelper';
import { BudgetProgress } from '../model/BudgetModel';
import {
  CalendarDayCell,
  getFrequencyLabel,
  RecurringRuleItem
} from '../model/RecurringModel';
import { SharePosterKind, SharePosterRequest } from '../model/SharePosterModel';
import {
  DailyTransactionGroup,
  TransactionItem,
  TransactionType
} from '../model/TransactionModel';

/**
 * 首页：收支明细、月度汇总、预算进度、周期固定账单、完整记账日历、宫格年月选择与快捷筛选
 */
@Component
export struct LedgerHomeView {
  @Prop topSafeVp: number = 0;
  @Prop @Watch('onActiveTabChange') isActiveTab: boolean = true;
  onRequestQuickRecord: (type: TransactionType) => void = () => {};
  onRequestEditTransaction: (tx: TransactionItem) => void = () => {};

  @StorageProp(AppConstants.KEY_DATA_VERSION) @Watch('onDataVersionChange') dataVersion: number = 0;
  @StorageProp(AppConstants.KEY_APP_LOCKED) @Watch('onAppLockedChange') isAppLocked: boolean = false;
  @StorageProp(AppConstants.KEY_HIDE_AMOUNT) hideAmount: boolean = false;
  @StorageProp(AppConstants.KEY_CURRENCY_SYMBOL) currencySymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;
  @StorageProp(AppConstants.KEY_OPEN_CALENDAR_TRIGGER) @Watch('onOpenCalendarTriggerChange') openCalendarTrigger: number = 0;
  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';
  @StorageProp(AppConstants.KEY_THEME_GRAD_START) themeGradStart: string = '#10B290';
  @StorageProp(AppConstants.KEY_THEME_GRAD_MID) themeGradMid: string = '#1AC4A4';
  @StorageProp(AppConstants.KEY_THEME_GRAD_END) themeGradEnd: string = '#32D4C6';

  @State isYearlyMode: boolean = false;
  @State currentYear: number = new Date().getFullYear();
  @State currentMonth: number = new Date().getMonth() + 1;
  @State selectedTypeFilter: number = -1; // -1 全部
  @State searchKeyword: string = '';
  @State isCalendarMode: boolean = false;
  @State selectedDateKey: string = '';
  @State calendarCells: CalendarDayCell[] = [];
  @State monthlyExpense: number = 0;
  @State monthlyIncome: number = 0;
  @State dailyGroups: DailyTransactionGroup[] = [];
  @State budgetProgress: BudgetProgress = new BudgetProgress();
  @State categoryBudgets: BudgetProgress[] = [];
  @State isCategoryBudgetsExpanded: boolean = true;
  @State recurringRules: RecurringRuleItem[] = [];
  @State isRecurringExpanded: boolean = true;

  @State showDetailSheet: boolean = false;
  @State selectedTransaction: TransactionItem = new TransactionItem();
  @State showBudgetSheet: boolean = false;
  @State showRecurringSheet: boolean = false;
  @State recurringInitialCreate: boolean = false;
  @State recurringInitialEditId: number = 0;
  @State showMonthPickerModal: boolean = false;
  @State showShareModal: boolean = false;
  @State shareRequest: SharePosterRequest = new SharePosterRequest();

  private repo: LedgerRepository = LedgerRepository.getInstance();
  private listScroller: Scroller = new Scroller();
  private hasLoadedOnce: boolean = false;
  private isDirty: boolean = true;
  private searchTimer: number = -1;
  private editTransitionTimer: number = -1;
  private calendarScrollTimer: number = -1;
  private tabReloadTimer: number = -1;
  private loadSeq: number = 0;
  private lastHandledCalTrigger: number = 0;
  private isDisposed: boolean = false;
  private deletingTxId: number = 0;
  private pendingScrollCalendar: boolean = false;

  @Styles
  pressedPill() {
    .scale({ x: 0.94, y: 0.94 })
    .opacity(0.82)
  }

  @Styles
  normalControl() {
    .scale({ x: 1, y: 1 })
    .opacity(1)
  }

  aboutToAppear(): void {
    this.isDisposed = false;
    if (this.openCalendarTrigger > this.lastHandledCalTrigger) {
      this.applyOpenCalendarIntent(false);
    }
    if (this.isActiveTab) {
      this.reloadData();
    }
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
    if (this.searchTimer >= 0) {
      clearTimeout(this.searchTimer);
      this.searchTimer = -1;
    }
    if (this.editTransitionTimer >= 0) {
      clearTimeout(this.editTransitionTimer);
      this.editTransitionTimer = -1;
    }
    if (this.calendarScrollTimer >= 0) {
      clearTimeout(this.calendarScrollTimer);
      this.calendarScrollTimer = -1;
    }
    if (this.tabReloadTimer >= 0) {
      clearTimeout(this.tabReloadTimer);
      this.tabReloadTimer = -1;
    }
  }

  onAppLockedChange(): void {
    if (this.isAppLocked) {
      if (this.searchTimer >= 0) {
        clearTimeout(this.searchTimer);
        this.searchTimer = -1;
      }
      if (this.editTransitionTimer >= 0) {
        clearTimeout(this.editTransitionTimer);
        this.editTransitionTimer = -1;
      }
      if (this.calendarScrollTimer >= 0) {
        clearTimeout(this.calendarScrollTimer);
        this.calendarScrollTimer = -1;
      }
      if (this.tabReloadTimer >= 0) {
        clearTimeout(this.tabReloadTimer);
        this.tabReloadTimer = -1;
      }
      this.showDetailSheet = false;
      this.showBudgetSheet = false;
      this.showRecurringSheet = false;
      this.showMonthPickerModal = false;
      this.showShareModal = false;
    }
  }

  onOpenCalendarTriggerChange(): void {
    if (this.openCalendarTrigger > this.lastHandledCalTrigger) {
      this.applyOpenCalendarIntent(true);
    }
  }

  private scrollToCalendarSection(smooth: boolean = true): void {
    if (this.calendarScrollTimer >= 0) {
      clearTimeout(this.calendarScrollTimer);
      this.calendarScrollTimer = -1;
    }
    try {
      this.listScroller.scrollToIndex(1, smooth, ScrollAlign.START);
    } catch (_err) {
      // 首次冷启动尚未挂载 List 时忽略
    }
    this.calendarScrollTimer = setTimeout(() => {
      this.calendarScrollTimer = -1;
      if (!this.isDisposed && this.isCalendarMode && !this.isYearlyMode) {
        try {
          this.listScroller.scrollToIndex(1, smooth, ScrollAlign.START);
        } catch (_err) {
          // 忽略组件卸载时的瞬态滚动异常
        }
      }
    }, 90);
  }

  private ensureCalendarSkeleton(): void {
    const expectedPrefix: string = DateUtils.formatYearMonth(this.currentYear, this.currentMonth);
    let matchesCurrentMonth: boolean = false;
    for (let i: number = 0; i < this.calendarCells.length; i++) {
      if (this.calendarCells[i].dayOfMonth > 0) {
        matchesCurrentMonth = this.calendarCells[i].dateKey.startsWith(expectedPrefix);
        break;
      }
    }
    if (!matchesCurrentMonth) {
      this.calendarCells = DateUtils.buildMonthCalendarCells(
        this.currentYear,
        this.currentMonth,
        new Map<string, number>(),
        new Map<string, number>(),
        new Map<string, number>()
      );
    }
  }

  private applyOpenCalendarIntent(shouldReload: boolean): void {
    this.lastHandledCalTrigger = this.openCalendarTrigger;
    const targetDate: string = AppStorage.get<string>(AppConstants.KEY_OPEN_CALENDAR_DATE) ?? '';
    this.isYearlyMode = false;
    this.isCalendarMode = true;
    let appliedValidDate: boolean = false;
    if (/^\d{4}-\d{2}-\d{2}$/.test(targetDate)) {
      const segs: string[] = targetDate.split('-');
      const yr: number = Number(segs[0]);
      const mo: number = Number(segs[1]);
      const dy: number = Number(segs[2]);
      if (yr >= 2010 && yr <= 2040 && mo >= 1 && mo <= 12 && dy >= 1 && dy <= DateUtils.getDaysInMonth(yr, mo)) {
        this.currentYear = yr;
        this.currentMonth = mo;
        this.selectedDateKey = targetDate;
        appliedValidDate = true;
      }
    }
    if (!appliedValidDate) {
      const now: Date = new Date();
      this.currentYear = now.getFullYear();
      this.currentMonth = now.getMonth() + 1;
      this.selectedDateKey = '';
    }
    this.ensureCalendarSkeleton();
    this.pendingScrollCalendar = true;
    this.scrollToCalendarSection(false);
    if (shouldReload) {
      if (this.isActiveTab) {
        this.reloadData();
      } else {
        this.isDirty = true;
      }
    }
  }

  onActiveTabChange(): void {
    if (!this.isActiveTab) {
      if (this.showMonthPickerModal) {
        this.showMonthPickerModal = false;
      }
      if (this.showShareModal) {
        this.showShareModal = false;
      }
      if (this.showDetailSheet) {
        this.showDetailSheet = false;
      }
      if (this.showBudgetSheet) {
        this.showBudgetSheet = false;
      }
      if (this.showRecurringSheet) {
        this.showRecurringSheet = false;
      }
      if (this.editTransitionTimer >= 0) {
        clearTimeout(this.editTransitionTimer);
        this.editTransitionTimer = -1;
      }
      if (this.tabReloadTimer >= 0) {
        clearTimeout(this.tabReloadTimer);
        this.tabReloadTimer = -1;
      }
      return;
    }
    if (!this.hasLoadedOnce) {
      this.reloadData();
      return;
    }
    if (this.isDirty) {
      if (this.tabReloadTimer >= 0) {
        clearTimeout(this.tabReloadTimer);
      }
      this.tabReloadTimer = setTimeout(() => {
        this.tabReloadTimer = -1;
        if (!this.isDisposed && this.isActiveTab && this.isDirty) {
          this.reloadData();
        }
      }, 180);
    }
  }

  onDataVersionChange(): void {
    if (this.isActiveTab) {
      this.reloadData();
    } else {
      this.isDirty = true;
    }
  }

  private scheduleSearchReload(): void {
    if (this.searchTimer >= 0) {
      clearTimeout(this.searchTimer);
    }
    this.searchTimer = setTimeout(() => {
      this.searchTimer = -1;
      if (!this.isDisposed) {
        this.reloadData();
      }
    }, 150);
  }

  private async reloadData(): Promise<void> {
    if (!RdbHelper.getInstance().isReady()) {
      return;
    }
    const seq: number = ++this.loadSeq;
    try {
      const snapshot: MonthHomeSnapshot = this.isYearlyMode
        ? await this.repo.getYearHomeSnapshot(
          this.currentYear,
          this.currentMonth,
          this.selectedTypeFilter,
          this.searchKeyword
        )
        : await this.repo.getMonthHomeSnapshot(
          this.currentYear,
          this.currentMonth,
          this.selectedTypeFilter,
          this.searchKeyword,
          this.isCalendarMode,
          this.selectedDateKey
        );
      const rules: RecurringRuleItem[] = await this.repo.getRecurringRules();
      if (seq !== this.loadSeq || this.isDisposed) {
        return;
      }
      this.isDirty = false;
      this.hasLoadedOnce = true;
      this.monthlyExpense = snapshot.monthlyExpense;
      this.monthlyIncome = snapshot.monthlyIncome;
      this.dailyGroups = snapshot.dailyGroups;
      if (!this.isYearlyMode && this.isCalendarMode) {
        this.calendarCells = snapshot.calendarCells;
      }
      this.budgetProgress = snapshot.budgetProgress;
      this.categoryBudgets = snapshot.categoryBudgets;
      this.recurringRules = rules;
      if (this.pendingScrollCalendar && this.isCalendarMode && !this.isYearlyMode) {
        this.pendingScrollCalendar = false;
        this.scrollToCalendarSection(false);
      }
    } catch (_err) {
      if (seq === this.loadSeq && !this.isDisposed) {
        this.isDirty = true;
      }
    }
  }

  private switchPeriodMode(yearly: boolean): void {
    if (this.isYearlyMode === yearly) {
      return;
    }
    this.getUIContext().animateTo({ duration: 180, curve: Curve.EaseOut }, () => {
      this.isYearlyMode = yearly;
      this.selectedDateKey = '';
      if (yearly) {
        this.isCalendarMode = false;
      }
    });
    this.reloadData();
  }

  private shiftPeriod(delta: number): void {
    if (this.isYearlyMode) {
      const targetYear: number = Math.max(2010, Math.min(2040, this.currentYear + delta));
      if (targetYear === this.currentYear) {
        return;
      }
      this.currentYear = targetYear;
      this.selectedDateKey = '';
      this.reloadData();
      return;
    }
    let targetMonth: number = this.currentMonth + delta;
    let targetYear: number = this.currentYear;
    if (targetMonth < 1) {
      targetMonth = 12;
      targetYear -= 1;
    } else if (targetMonth > 12) {
      targetMonth = 1;
      targetYear += 1;
    }
    if (targetYear < 2010 || targetYear > 2040) {
      return;
    }
    this.currentYear = targetYear;
    this.currentMonth = targetMonth;
    this.selectedDateKey = '';
    if (this.isCalendarMode) {
      this.ensureCalendarSkeleton();
      this.scrollToCalendarSection(false);
    }
    this.reloadData();
  }

  private openMonthPicker(): void {
    this.showMonthPickerModal = true;
  }

  private isCurrentPeriod(): boolean {
    const now: Date = new Date();
    if (this.isYearlyMode) {
      return this.currentYear === now.getFullYear();
    }
    return this.currentYear === now.getFullYear() && this.currentMonth === (now.getMonth() + 1);
  }

  private jumpToCurrentPeriod(): void {
    const now: Date = new Date();
    this.currentYear = now.getFullYear();
    if (!this.isYearlyMode) {
      this.currentMonth = now.getMonth() + 1;
    }
    this.selectedDateKey = '';
    if (!this.isYearlyMode && this.isCalendarMode) {
      this.ensureCalendarSkeleton();
      this.scrollToCalendarSection(false);
    }
    this.reloadData();
  }

  private toggleHideAmount(): void {
    PreferencesManager.getInstance().setHideAmount(!this.hideAmount).then(() => {
      FormSyncManager.syncAllWidgets();
    }).catch(() => {});
  }

  private confirmDeleteTransaction(tx: TransactionItem): void {
    if (this.deletingTxId === tx.id) {
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '删除账单',
      message: `确认删除「${tx.categoryName} ${FormatUtils.formatCurrency(tx.amount, this.currencySymbol, this.hideAmount)}」？对应账户余额将同步回滚。`,
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '删除',
        fontColor: $r('app.color.expense_color'),
        action: () => {
          if (this.isDisposed || this.isAppLocked || this.deletingTxId === tx.id) {
            return;
          }
          this.deletingTxId = tx.id;
          this.showDetailSheet = false;
          this.repo.deleteTransaction(tx.id).then(() => {
            if (!this.isDisposed) {
              this.getUIContext().getPromptAction().showToast({ message: '账单已删除', duration: 1500 });
            }
          }).catch((err: Error) => {
            if (!this.isDisposed) {
              this.getUIContext().getPromptAction().showToast({ message: err.message || '删除账单失败', duration: 1800 });
            }
          }).finally(() => {
            if (this.deletingTxId === tx.id) {
              this.deletingTxId = 0;
            }
          });
        }
      }
    });
  }

  private getTxAmountPrefix(tx: TransactionItem): string {
    if (tx.transactionType === TransactionType.EXPENSE) {
      return '-';
    }
    if (tx.transactionType === TransactionType.INCOME) {
      return '+';
    }
    return '';
  }

  private getTxAmountColor(tx: TransactionItem): ResourceColor {
    if (tx.transactionType === TransactionType.EXPENSE) {
      return $r('app.color.text_primary');
    }
    if (tx.transactionType === TransactionType.INCOME) {
      return $r('app.color.income_color');
    }
    return $r('app.color.transfer_color');
  }

  private buildTransactionRowKey(tx: TransactionItem): string {
    return `tx_${tx.id}_${tx.updatedAt}_${tx.transactionType}_${tx.amount}_${tx.categoryId}_` +
      `${tx.categoryName}_${tx.categoryIcon}_${tx.categoryColor}_${tx.accountId}_${tx.accountName}_` +
      `${tx.toAccountId}_${tx.toAccountName}_${tx.occurredAt}_${tx.note}_${this.hideAmount}_${this.currencySymbol}`;
  }

  private buildDayGroupKey(group: DailyTransactionGroup): string {
    let sig: string = `grp_${group.dateKey}_${group.dateLabel}_${group.items.length}_` +
      `${group.dayExpense}_${group.dayIncome}_${this.hideAmount}_${this.currencySymbol}`;
    for (let i: number = 0; i < group.items.length; i++) {
      const tx: TransactionItem = group.items[i];
      sig += `|${tx.id}:${tx.updatedAt}:${tx.transactionType}:${tx.amount}:${tx.categoryId}:` +
        `${tx.categoryName}:${tx.categoryIcon}:${tx.categoryColor}:${tx.accountId}:${tx.accountName}:` +
        `${tx.toAccountId}:${tx.toAccountName}:${tx.occurredAt}:${tx.note}`;
    }
    return sig;
  }

  private toggleCategoryBudgetsExpanded(): void {
    this.getUIContext().animateTo({ duration: 200, curve: Curve.EaseOut }, () => {
      this.isCategoryBudgetsExpanded = !this.isCategoryBudgetsExpanded;
    });
  }

  private getOverBudgetBranchCount(): number {
    let count: number = 0;
    for (let i: number = 0; i < this.categoryBudgets.length; i++) {
      if (this.categoryBudgets[i].isOverBudget) {
        count++;
      }
    }
    return count;
  }

  private buildCategoryBudgetKey(bp: BudgetProgress): string {
    return `home_cb_${bp.yearMonth}_${bp.categoryId}_${bp.categoryName}_${bp.categoryIcon}_${bp.categoryColor}_` +
      `${bp.budgetAmount}_${bp.spentAmount}_${bp.remainingAmount}_${bp.usageRatio}_${bp.isOverBudget}_` +
      `${bp.isWarning}_${this.hideAmount}_${this.currencySymbol}_${this.themePrimary}`;
  }

  private toggleRecurringExpanded(): void {
    this.getUIContext().animateTo({ duration: 200, curve: Curve.EaseOut }, () => {
      this.isRecurringExpanded = !this.isRecurringExpanded;
    });
  }

  private openRecurringSheet(openCreate: boolean, editRuleId: number = 0): void {
    this.recurringInitialCreate = editRuleId > 0 ? false : openCreate;
    this.recurringInitialEditId = editRuleId;
    this.showRecurringSheet = true;
  }

  private getEnabledRecurringCount(): number {
    let count: number = 0;
    for (let i: number = 0; i < this.recurringRules.length; i++) {
      if (this.recurringRules[i].enabled) {
        count++;
      }
    }
    return count;
  }

  private getRecurringExpenseTotal(): number {
    let sum: number = 0;
    for (let i: number = 0; i < this.recurringRules.length; i++) {
      const r: RecurringRuleItem = this.recurringRules[i];
      if (r.enabled && r.transactionType === TransactionType.EXPENSE) {
        sum += r.amount;
      }
    }
    return FormatUtils.roundCurrency(sum);
  }

  private getRecurringIncomeTotal(): number {
    let sum: number = 0;
    for (let i: number = 0; i < this.recurringRules.length; i++) {
      const r: RecurringRuleItem = this.recurringRules[i];
      if (r.enabled && r.transactionType === TransactionType.INCOME) {
        sum += r.amount;
      }
    }
    return FormatUtils.roundCurrency(sum);
  }

  private getNearestRecurringNextRunLabel(): string {
    let nearest: number = 0;
    for (let i: number = 0; i < this.recurringRules.length; i++) {
      const r: RecurringRuleItem = this.recurringRules[i];
      if (r.enabled && r.nextRunAt > 0) {
        if (nearest === 0 || r.nextRunAt < nearest) {
          nearest = r.nextRunAt;
        }
      }
    }
    if (nearest <= 0) {
      return '';
    }
    return `最近 ${DateUtils.formatShortDate(nearest)}`;
  }

  private buildRecurringRuleKey(rule: RecurringRuleItem): string {
    return `home_rec_${rule.id}_${rule.title}_${rule.note}_${rule.transactionType}_${rule.amount}_` +
      `${rule.amountStep}_${rule.totalCount}_${rule.remainingCount}_${rule.frequency}_` +
      `${rule.dayOfPeriod}_${rule.nextRunAt}_${rule.enabled}_${rule.categoryName}_${rule.categoryIcon}_` +
      `${rule.categoryColor}_${rule.accountName}_${this.hideAmount}_${this.currencySymbol}_${this.themePrimary}`;
  }

  @Builder
  private buildFilterChip(label: string, filterVal: number) {
    Text(label)
      .fontSize(12)
      .fontWeight(this.selectedTypeFilter === filterVal ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(this.selectedTypeFilter === filterVal ? Color.White : $r('app.color.text_secondary'))
      .maxLines(1)
      .padding({ left: 8, right: 8, top: 5, bottom: 5 })
      .borderRadius(14)
      .backgroundColor(
        this.selectedTypeFilter === filterVal ? this.themePrimary : $r('app.color.bg_card')
      )
      .onClick(() => {
        this.selectedTypeFilter = filterVal;
        this.reloadData();
      })
  }

  @Builder
  private buildSwipeDeleteButton(tx: TransactionItem) {
    Row() {
      Button('删除')
        .width(72)
        .height('100%')
        .fontSize(14)
        .fontColor(Color.White)
        .backgroundColor($r('app.color.expense_color'))
        .borderRadius(0)
        .onClick(() => {
          this.confirmDeleteTransaction(tx);
        })
    }
    .height('100%')
  }

  private openTransactionShare(tx: TransactionItem): void {
    const req: SharePosterRequest = new SharePosterRequest();
    req.kind = SharePosterKind.TRANSACTION;
    req.transaction = tx.clone();
    this.showDetailSheet = false;
    if (this.editTransitionTimer >= 0) {
      clearTimeout(this.editTransitionTimer);
    }
    this.editTransitionTimer = setTimeout(() => {
      this.editTransitionTimer = -1;
      if (!this.isDisposed && !this.isAppLocked) {
        this.shareRequest = req;
        this.showShareModal = true;
      }
    }, 180);
  }

  private openHomeSummaryShare(): void {
    const req: SharePosterRequest = new SharePosterRequest();
    req.kind = SharePosterKind.HOME_SUMMARY;
    if (this.selectedDateKey.trim().length > 0) {
      req.homeTitle = `${this.selectedDateKey.trim()} 账单汇总`;
    } else if (this.isYearlyMode) {
      req.homeTitle = `${this.currentYear}年 账单汇总`;
    } else {
      req.homeTitle = `${DateUtils.formatYearMonthLabel(this.currentYear, this.currentMonth)} 账单汇总`;
    }

    const filterParts: string[] = [];
    if (this.selectedTypeFilter === TransactionType.EXPENSE) {
      filterParts.push('仅支出');
    } else if (this.selectedTypeFilter === TransactionType.INCOME) {
      filterParts.push('仅收入');
    } else if (this.selectedTypeFilter === TransactionType.TRANSFER) {
      filterParts.push('仅转账');
    }
    const kw: string = this.searchKeyword.trim();
    if (kw.length > 0) {
      filterParts.push(`搜索“${kw}”`);
    }
    req.homeSubtitle = filterParts.join(' · ');
    req.homeIncome = this.monthlyIncome;
    req.homeExpense = this.monthlyExpense;
    req.selectedTypeFilter = this.selectedTypeFilter;
    req.searchKeyword = kw;
    req.selectedDateKey = this.selectedDateKey.trim();

    const clonedGroups: DailyTransactionGroup[] = [];
    for (let i: number = 0; i < this.dailyGroups.length; i++) {
      const srcGroup: DailyTransactionGroup = this.dailyGroups[i];
      const copyGroup: DailyTransactionGroup = new DailyTransactionGroup();
      copyGroup.dateKey = srcGroup.dateKey;
      copyGroup.dateLabel = srcGroup.dateLabel;
      copyGroup.dayExpense = srcGroup.dayExpense;
      copyGroup.dayIncome = srcGroup.dayIncome;
      for (let j: number = 0; j < srcGroup.items.length; j++) {
        copyGroup.items.push(srcGroup.items[j].clone());
      }
      clonedGroups.push(copyGroup);
    }
    req.homeGroups = clonedGroups;
    if (this.editTransitionTimer >= 0) {
      clearTimeout(this.editTransitionTimer);
      this.editTransitionTimer = -1;
    }
    this.showMonthPickerModal = false;
    this.shareRequest = req;
    this.showShareModal = true;
  }

  @Builder
  private buildDetailSheetContent() {
    TransactionDetailSheet({
      transaction: this.selectedTransaction,
      onDismiss: () => {
        this.showDetailSheet = false;
      },
      onEdit: (tx: TransactionItem) => {
        this.showDetailSheet = false;
        const cloned: TransactionItem = tx.clone();
        if (this.editTransitionTimer >= 0) {
          clearTimeout(this.editTransitionTimer);
        }
        this.editTransitionTimer = setTimeout(() => {
          this.editTransitionTimer = -1;
          if (!this.isDisposed && !this.isAppLocked) {
            this.onRequestEditTransaction(cloned);
          }
        }, 180);
      },
      onDelete: (tx: TransactionItem) => {
        this.confirmDeleteTransaction(tx);
      },
      onShare: (tx: TransactionItem) => {
        this.openTransactionShare(tx);
      }
    })
  }

  @Builder
  private buildBudgetSheetContent() {
    BudgetEditSheet({
      year: this.currentYear,
      month: this.currentMonth,
      onDismiss: () => {
        this.showBudgetSheet = false;
      }
    })
  }

  @Builder
  private buildRecurringSheetContent() {
    RecurringManageSheet({
      initialShowCreateForm: this.recurringInitialCreate,
      initialEditRuleId: this.recurringInitialEditId,
      onDismiss: () => {
        this.showRecurringSheet = false;
        this.recurringInitialCreate = false;
        this.recurringInitialEditId = 0;
      }
    })
  }

  @Builder
  private buildDayGroupHeader(group: DailyTransactionGroup) {
    Column() {
      Row({ space: 8 }) {
        Text(group.dateLabel)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .flexShrink(1)

        Row({ space: 10 }) {
          if (group.dayIncome > 0) {
            Text(`收 ${FormatUtils.formatCurrency(group.dayIncome, this.currencySymbol, this.hideAmount)}`)
              .fontSize(11)
              .fontColor($r('app.color.income_color'))
              .maxLines(1)
          }
          if (group.dayExpense > 0) {
            Text(`支 ${FormatUtils.formatCurrency(group.dayExpense, this.currencySymbol, this.hideAmount)}`)
              .fontSize(11)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
          }
        }
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .padding({ left: 14, right: 14, top: 10, bottom: 8 })

      Divider().color($r('app.color.divider')).strokeWidth(0.5)
    }
    .width('100%')
    .backgroundColor($r('app.color.bg_card'))
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
      // 固定顶部导航栏：方案 D 立体徽标 + 品牌标题、隐私掩码、月度/年度切换与账期宫格选择器（显式 zIndex 置顶，避免弹性回弹穿透）
      Column({ space: 8 }) {
        Row({ space: 8 }) {
          Row({ space: 8 }) {
            Stack({ alignContent: Alignment.Center }) {
              Column()
                .width(28)
                .height(28)
                .borderRadius(9)
                .backgroundColor('#30FFFFFF')
                .border({ width: 1, color: '#4DFFFFFF' })
              Image($r('app.media.brand_mascot'))
                .width(22)
                .height(22)
                .objectFit(ImageFit.Contain)
            }

            Text(AppConstants.APP_NAME)
              .fontSize(19)
              .minFontSize(15)
              .maxFontSize(19)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .flexShrink(1)
            Row() {
              AppIcon({
                icon: this.hideAmount ? IconRegistry.UI_EYE_OFF : IconRegistry.UI_EYE_ON,
                iconSize: 17,
                tintColor: '#E4FFFFFF'
              })
            }
            .padding({ left: 3, right: 3, top: 2, bottom: 2 })
            .stateStyles({
              normal: this.normalControl,
              pressed: this.pressedPill
            })
            .animation({ duration: 110, curve: Curve.EaseOut })
            .onClick(() => this.toggleHideAmount())
          }
          .layoutWeight(1)
          .alignItems(VerticalAlign.Center)

          Row({ space: 2 }) {
            Text('月度')
              .stateStyles({
                normal: this.normalControl,
                pressed: this.pressedPill
              })
              .animation({ duration: 110, curve: Curve.EaseOut })
              .fontSize(12)
              .minFontSize(10)
              .maxFontSize(12)
              .maxLines(1)
              .fontWeight(!this.isYearlyMode ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(!this.isYearlyMode ? this.themePrimary : '#EEFFFFFF')
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(12)
              .backgroundColor(!this.isYearlyMode ? Color.White : Color.Transparent)
              .onClick(() => this.switchPeriodMode(false))

            Text('年度')
              .stateStyles({
                normal: this.normalControl,
                pressed: this.pressedPill
              })
              .animation({ duration: 110, curve: Curve.EaseOut })
              .fontSize(12)
              .minFontSize(10)
              .maxFontSize(12)
              .maxLines(1)
              .fontWeight(this.isYearlyMode ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.isYearlyMode ? this.themePrimary : '#EEFFFFFF')
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(12)
              .backgroundColor(this.isYearlyMode ? Color.White : Color.Transparent)
              .onClick(() => this.switchPeriodMode(true))
          }
          .padding(2)
          .borderRadius(14)
          .backgroundColor('#2BFFFFFF')
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceBetween)
        .alignItems(VerticalAlign.Center)

        Row({ space: 6 }) {
          Row({ space: 3 }) {
            Row() {
              AppIcon({
                icon: IconRegistry.UI_ARROW_LEFT,
                iconSize: 18,
                tintColor: '#ECFFFFFF'
              })
            }
            .width(24)
            .height(28)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .stateStyles({
              normal: this.normalControl,
              pressed: this.pressedPill
            })
            .animation({ duration: 110, curve: Curve.EaseOut })
            .onClick(() => this.shiftPeriod(-1))

            Row({ space: 3 }) {
              Text(
                this.isYearlyMode
                  ? `${this.currentYear}年`
                  : DateUtils.formatYearMonthLabel(this.currentYear, this.currentMonth)
              )
                .fontSize(14)
                .minFontSize(11)
                .maxFontSize(14)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .flexShrink(1)
                .fontWeight(FontWeight.Medium)
                .fontColor(Color.White)
              AppIcon({
                icon: IconRegistry.UI_ARROW_DOWN,
                iconSize: 14,
                tintColor: '#E8FFFFFF'
              })
            }
            .padding({ left: 5, right: 5, top: 4, bottom: 4 })
            .alignItems(VerticalAlign.Center)
            .flexShrink(1)
            .stateStyles({
              normal: this.normalControl,
              pressed: this.pressedPill
            })
            .animation({ duration: 110, curve: Curve.EaseOut })
            .onClick(() => this.openMonthPicker())

            Row() {
              AppIcon({
                icon: IconRegistry.UI_ARROW_RIGHT,
                iconSize: 18,
                tintColor: '#ECFFFFFF'
              })
            }
            .width(24)
            .height(28)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .stateStyles({
              normal: this.normalControl,
              pressed: this.pressedPill
            })
            .animation({ duration: 110, curve: Curve.EaseOut })
            .onClick(() => this.shiftPeriod(1))
          }
          .padding({ left: 3, right: 3, top: 1, bottom: 1 })
          .borderRadius(16)
          .backgroundColor('#2BFFFFFF')
          .alignItems(VerticalAlign.Center)
          .flexShrink(1)

          Row({ space: 6 }) {
            if (!this.isCurrentPeriod()) {
              Text(this.isYearlyMode ? '回到今年' : '回到本月')
                .fontSize(11)
                .minFontSize(9.5)
                .maxFontSize(11)
                .maxLines(1)
                .fontWeight(FontWeight.Medium)
                .fontColor(Color.White)
                .padding({ left: 8, right: 8, top: 5, bottom: 5 })
                .borderRadius(12)
                .backgroundColor('#34FFFFFF')
                .stateStyles({
                  normal: this.normalControl,
                  pressed: this.pressedPill
                })
                .animation({ duration: 110, curve: Curve.EaseOut })
                .onClick(() => this.jumpToCurrentPeriod())
            }

            Row({ space: 4 }) {
              AppIcon({
                icon: IconRegistry.UI_SHARE,
                iconSize: 13,
                tintColor: Color.White
              })
              Text('海报')
                .fontSize(11)
                .minFontSize(9.5)
                .maxFontSize(11)
                .maxLines(1)
                .fontWeight(FontWeight.Medium)
                .fontColor(Color.White)
            }
            .padding({ left: 8, right: 8, top: 5, bottom: 5 })
            .borderRadius(12)
            .backgroundColor('#34FFFFFF')
            .alignItems(VerticalAlign.Center)
            .stateStyles({
              normal: this.normalControl,
              pressed: this.pressedPill
            })
            .animation({ duration: 110, curve: Curve.EaseOut })
            .onClick(() => this.openHomeSummaryShare())
          }
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceBetween)
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: this.topSafeVp + 8, bottom: 8 })
      .backgroundColor(this.themeGradStart)
      .zIndex(10)
      .bindSheet($$this.showBudgetSheet, this.buildBudgetSheetContent(), {
        height: SheetSize.LARGE,
        showClose: false,
        dragBar: true,
        backgroundColor: $r('app.color.bg_card')
      })

      // 统一可滚动主列表：ListItem(0)=汇总+预算+周期固定账单（始终保留不消失），ListItem(1)=搜索/筛选/列表日历切换栏，ListItem(2)=日历视图（点击日历自动平滑滑到 ListItem(1) 让整张日历完整入屏）
      List({ space: 10, scroller: this.listScroller }) {
        // ListItem(0)：汇总区 + 月度预算卡 + 周期固定账单卡（日历模式下依然完整保留，上滑随时可查看）
        ListItem() {
          Column() {
            // 无缝衔接的月度 / 年度收支汇总区（方案 D 清爽薄荷渐变 + 三色马卡龙便签点缀）
            Column({ space: 12 }) {
              Column({ space: 4 }) {
                Row() {
                  Text(this.isYearlyMode ? `${this.currentYear}年支出` : '本月支出')
                    .fontSize(12)
                    .fontColor('#E4FFFFFF')
                  Row({ space: 4 }) {
                    Column().width(12).height(4).borderRadius(2).backgroundColor('#FF858F')
                    Column().width(12).height(4).borderRadius(2).backgroundColor('#FFE066')
                    Column().width(12).height(4).borderRadius(2).backgroundColor('#6CC8FF')
                  }
                }
                .width('100%')
                .justifyContent(FlexAlign.SpaceBetween)
                .alignItems(VerticalAlign.Center)

                Text(FormatUtils.formatCurrency(this.monthlyExpense, this.currencySymbol, this.hideAmount))
                  .fontSize(31)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)

              Row() {
                Column({ space: 2 }) {
                  Text(this.isYearlyMode ? '年度收入' : '本月收入')
                    .fontSize(11)
                    .fontColor('#E0FFFFFF')
                  Text(FormatUtils.formatCurrency(this.monthlyIncome, this.currencySymbol, this.hideAmount))
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(Color.White)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Column({ space: 2 }) {
                  Text(this.isYearlyMode ? '年度结余' : '本月结余')
                    .fontSize(11)
                    .fontColor('#E0FFFFFF')
                  Text(
                    FormatUtils.formatCurrency(
                      FormatUtils.roundCurrency(this.monthlyIncome - this.monthlyExpense),
                      this.currencySymbol,
                      this.hideAmount
                    )
                  )
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(Color.White)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width('100%')
            }
            .width('100%')
            .padding({ left: 20, right: 20, top: 4, bottom: 22 })
            .linearGradient({
              direction: GradientDirection.Bottom,
              colors: [[this.themeGradStart, 0.0], [this.themeGradMid, 0.52], [this.themeGradEnd, 1.0]]
            })
            .borderRadius({ bottomLeft: 28, bottomRight: 28 })
            .zIndex(1)

            // 预算进度卡片（显式 zIndex(2) 稳居汇总区之上；下方内置可展开/收缩的各项分类分支预算）
            Column() {
              Column() {
                // 上半区：月度总预算（点击打开预算配置半模态）
                Column({ space: 8 }) {
                  Row({ space: 8 }) {
                    Row({ space: 6 }) {
                      AppIcon({
                        icon: IconRegistry.UI_BUDGET,
                        iconSize: 16,
                        tintColor: this.themePrimary
                      })
                      Text(this.isYearlyMode ? `月度预算（${this.currentMonth}月）` : '月度预算')
                        .fontSize(14)
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.text_primary'))
                        .maxLines(1)
                    }
                    .alignItems(VerticalAlign.Center)

                    if (this.budgetProgress.budgetAmount > 0) {
                      Text(
                        this.budgetProgress.isOverBudget
                          ? `已超支 ${FormatUtils.formatCurrency(Math.abs(this.budgetProgress.remainingAmount), this.currencySymbol, this.hideAmount)}`
                          : `剩余 ${FormatUtils.formatCurrency(this.budgetProgress.remainingAmount, this.currencySymbol, this.hideAmount)}`
                      )
                        .fontSize(13)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(
                          this.budgetProgress.isOverBudget
                            ? $r('app.color.expense_color')
                            : (this.budgetProgress.isWarning ? $r('app.color.warning_color') : this.themePrimary)
                        )
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .flexShrink(1)
                    } else {
                      Text('未设置 · 点击配置 ›')
                        .fontSize(12)
                        .fontColor(this.themePrimary)
                        .maxLines(1)
                    }
                  }
                  .width('100%')
                  .justifyContent(FlexAlign.SpaceBetween)

                  if (this.budgetProgress.budgetAmount > 0) {
                    Progress({
                      value: Math.min(100, Math.round(this.budgetProgress.usageRatio * 100)),
                      total: 100,
                      type: ProgressType.Linear
                    })
                      .width('100%')
                      .height(7)
                      .color(
                        this.budgetProgress.isOverBudget
                          ? $r('app.color.expense_color')
                          : (this.budgetProgress.isWarning ? $r('app.color.warning_color') : this.themePrimary)
                      )
                      .backgroundColor($r('app.color.divider'))

                    Row({ space: 8 }) {
                      Text(
                        `预算 ${FormatUtils.formatCurrency(this.budgetProgress.budgetAmount, this.currencySymbol, this.hideAmount)} · ` +
                        `已用 ${FormatUtils.formatPercent(this.budgetProgress.usageRatio)}`
                      )
                        .fontSize(11)
                        .fontColor($r('app.color.text_secondary'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .layoutWeight(1)

                      if (this.budgetProgress.dailyAllowance > 0) {
                        Text(`日均可用 ${FormatUtils.formatCurrency(this.budgetProgress.dailyAllowance, this.currencySymbol, this.hideAmount)}`)
                          .fontSize(11)
                          .fontColor($r('app.color.text_secondary'))
                          .maxLines(1)
                          .flexShrink(0)
                      }
                    }
                    .width('100%')
                    .justifyContent(FlexAlign.SpaceBetween)
                  }
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 13, bottom: 11 })
                .onClick(() => {
                  this.showBudgetSheet = true;
                })

                Divider()
                  .color($r('app.color.divider'))
                  .strokeWidth(0.5)
                  .margin({ left: 16, right: 16 })

                // 下半区标题行：分支预算摘要 + 展开/收起按钮（独立点击区，不冒泡触发预算编辑弹窗）
                Row() {
                  Row({ space: 6 }) {
                    Text('分支预算')
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_secondary'))

                    if (this.categoryBudgets.length > 0) {
                      Text(`${this.categoryBudgets.length} 项`)
                        .fontSize(10)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.text_secondary'))
                        .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                        .borderRadius(8)
                        .backgroundColor($r('app.color.bg_input'))

                      if (this.getOverBudgetBranchCount() > 0) {
                        Text(`${this.getOverBudgetBranchCount()} 项超支`)
                          .fontSize(10)
                          .fontWeight(FontWeight.Medium)
                          .fontColor($r('app.color.expense_color'))
                          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                          .borderRadius(8)
                          .backgroundColor($r('app.color.danger_soft'))
                      }
                    } else {
                      Text('未设置')
                        .fontSize(11)
                        .fontColor($r('app.color.text_tertiary'))
                    }
                  }
                  .alignItems(VerticalAlign.Center)

                  Row({ space: 3 }) {
                    Text(this.isCategoryBudgetsExpanded ? '收起' : '展开')
                      .fontSize(11)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.themePrimary)
                    AppIcon({
                      icon: IconRegistry.UI_ARROW_DOWN,
                      iconSize: 13,
                      tintColor: this.themePrimary
                    })
                      .rotate({ angle: this.isCategoryBudgetsExpanded ? 180 : 0 })
                  }
                  .padding({ left: 9, right: 7, top: 4, bottom: 4 })
                  .borderRadius(12)
                  .backgroundColor(this.themePrimarySoft)
                  .alignItems(VerticalAlign.Center)
                }
                .width('100%')
                .justifyContent(FlexAlign.SpaceBetween)
                .alignItems(VerticalAlign.Center)
                .padding({
                  left: 16,
                  right: 16,
                  top: 9,
                  bottom: this.isCategoryBudgetsExpanded ? 8 : 11
                })
                .onClick(() => {
                  this.toggleCategoryBudgetsExpanded();
                })

                // 可展开/收缩的各项分类分支预算详情列表
                if (this.isCategoryBudgetsExpanded) {
                  if (this.categoryBudgets.length === 0) {
                    Column() {
                      Row({ space: 8 }) {
                        Text('暂未设置分类分支预算，可按餐饮、购物等分类单独控费')
                          .fontSize(11)
                          .fontColor($r('app.color.text_tertiary'))
                          .layoutWeight(1)
                        Text('去设置 ›')
                          .fontSize(11)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(this.themePrimary)
                          .padding({ left: 6, right: 2, top: 2, bottom: 2 })
                      }
                      .width('100%')
                      .padding({ left: 12, right: 10, top: 9, bottom: 9 })
                      .borderRadius(12)
                      .backgroundColor($r('app.color.bg_input'))
                      .alignItems(VerticalAlign.Center)
                      .onClick(() => {
                        this.showBudgetSheet = true;
                      })
                    }
                    .width('100%')
                    .padding({ left: 16, right: 16, bottom: 12 })
                  } else {
                    Column({ space: 10 }) {
                      ForEach(this.categoryBudgets, (bp: BudgetProgress) => {
                        Column({ space: 5 }) {
                          Row({ space: 8 }) {
                            Row({ space: 7 }) {
                              Stack({ alignContent: Alignment.Center }) {
                                Circle()
                                  .width(22)
                                  .height(22)
                                  .fill(bp.categoryColor)
                                  .opacity(0.16)
                                AppIcon({
                                  icon: bp.categoryIcon,
                                  iconSize: 13,
                                  tintColor: bp.categoryColor
                                })
                              }
                              Text(bp.categoryName)
                                .fontSize(13)
                                .fontWeight(FontWeight.Medium)
                                .fontColor($r('app.color.text_primary'))
                                .maxLines(1)
                                .textOverflow({ overflow: TextOverflow.Ellipsis })
                                .layoutWeight(1)
                            }
                            .layoutWeight(1)
                            .alignItems(VerticalAlign.Center)

                            Text(
                              bp.isOverBudget
                                ? `超支 ${FormatUtils.formatCurrency(Math.abs(bp.remainingAmount), this.currencySymbol, this.hideAmount)}`
                                : `剩余 ${FormatUtils.formatCurrency(bp.remainingAmount, this.currencySymbol, this.hideAmount)}`
                            )
                              .fontSize(12)
                              .fontWeight(FontWeight.Medium)
                              .maxLines(1)
                              .flexShrink(0)
                              .fontColor(
                                bp.isOverBudget
                                  ? $r('app.color.expense_color')
                                  : (bp.isWarning ? $r('app.color.warning_color') : this.themePrimary)
                              )
                          }
                          .width('100%')
                          .justifyContent(FlexAlign.SpaceBetween)
                          .alignItems(VerticalAlign.Center)

                          Progress({
                            value: Math.min(100, Math.round(bp.usageRatio * 100)),
                            total: 100,
                            type: ProgressType.Linear
                          })
                            .width('100%')
                            .height(5)
                            .color(
                              bp.isOverBudget
                                ? $r('app.color.expense_color')
                                : (bp.isWarning ? $r('app.color.warning_color') : bp.categoryColor)
                            )
                            .backgroundColor($r('app.color.divider'))

                          Row({ space: 8 }) {
                            Text(
                              `已用 ${FormatUtils.formatCurrency(bp.spentAmount, this.currencySymbol, this.hideAmount)} / ` +
                              `预算 ${FormatUtils.formatCurrency(bp.budgetAmount, this.currencySymbol, this.hideAmount)}`
                            )
                              .fontSize(11)
                              .fontColor($r('app.color.text_tertiary'))
                              .maxLines(1)
                              .textOverflow({ overflow: TextOverflow.Ellipsis })
                              .layoutWeight(1)

                            Text(FormatUtils.formatPercent(bp.usageRatio))
                              .fontSize(11)
                              .fontWeight(bp.isOverBudget || bp.isWarning ? FontWeight.Medium : FontWeight.Normal)
                              .fontColor(
                                bp.isOverBudget
                                  ? $r('app.color.expense_color')
                                  : (bp.isWarning ? $r('app.color.warning_color') : $r('app.color.text_tertiary'))
                              )
                          }
                          .width('100%')
                          .justifyContent(FlexAlign.SpaceBetween)
                          .alignItems(VerticalAlign.Center)
                        }
                        .width('100%')
                        .padding({ left: 10, right: 10, top: 8, bottom: 8 })
                        .borderRadius(12)
                        .backgroundColor($r('app.color.bg_input'))
                        .onClick(() => {
                          this.showBudgetSheet = true;
                        })
                      }, (bp: BudgetProgress) => this.buildCategoryBudgetKey(bp))

                      Row() {
                        Text('管理 / 新增分支预算 ›')
                          .fontSize(11)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(this.themePrimary)
                      }
                      .width('100%')
                      .justifyContent(FlexAlign.End)
                      .padding({ top: 2 })
                      .onClick(() => {
                        this.showBudgetSheet = true;
                      })
                    }
                    .width('100%')
                    .padding({ left: 16, right: 16, bottom: 12 })
                  }
                }
              }
              .width('100%')
              .borderRadius(20)
              .backgroundColor($r('app.color.bg_card'))
              .shadow({ radius: 14, color: '#14000000', offsetX: 0, offsetY: 4 })
            }
            .width('100%')
            .padding({ left: 16, right: 16 })
            .margin({ top: -10 })
            .zIndex(2)

            // 周期固定账单卡片（紧跟月度预算下方，采用完全一致的卡片+可展开/收起交互）
            Column() {
              Column() {
                // 上半区：周期固定账单总览（点击打开管理/新建半模态）
                Column({ space: 6 }) {
                  Row({ space: 8 }) {
                    Row({ space: 6 }) {
                      AppIcon({
                        icon: IconRegistry.UI_RECURRING,
                        iconSize: 16,
                        tintColor: this.themePrimary
                      })
                      Text('周期固定账单')
                        .fontSize(14)
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.text_primary'))
                        .maxLines(1)
                    }
                    .alignItems(VerticalAlign.Center)

                    if (this.recurringRules.length > 0) {
                      Text(
                        this.getEnabledRecurringCount() > 0
                          ? `启用 ${this.getEnabledRecurringCount()} / ${this.recurringRules.length} 条 ›`
                          : `全部已暂停 · 管理 ›`
                      )
                        .fontSize(12)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(
                          this.getEnabledRecurringCount() > 0
                            ? this.themePrimary
                            : $r('app.color.text_tertiary')
                        )
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .flexShrink(1)
                    } else {
                      Text('未设置 · 点击新增 ›')
                        .fontSize(12)
                        .fontColor(this.themePrimary)
                        .maxLines(1)
                    }
                  }
                  .width('100%')
                  .justifyContent(FlexAlign.SpaceBetween)
                  .alignItems(VerticalAlign.Center)

                  if (this.recurringRules.length > 0) {
                    Row({ space: 6 }) {
                      Row({ space: 8 }) {
                        if (this.getRecurringExpenseTotal() > 0) {
                          Text(`固定支 ${FormatUtils.formatCurrency(this.getRecurringExpenseTotal(), this.currencySymbol, this.hideAmount)}`)
                            .fontSize(11)
                            .fontColor($r('app.color.text_secondary'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                            .flexShrink(1)
                        }
                        if (this.getRecurringIncomeTotal() > 0) {
                          Text(`固定收 ${FormatUtils.formatCurrency(this.getRecurringIncomeTotal(), this.currencySymbol, this.hideAmount)}`)
                            .fontSize(11)
                            .fontColor($r('app.color.income_color'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                            .flexShrink(1)
                        }
                        if (this.getRecurringExpenseTotal() === 0 && this.getRecurringIncomeTotal() === 0) {
                          Text('当前规则已全部暂停，点击可重新启用')
                            .fontSize(11)
                            .fontColor($r('app.color.text_tertiary'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                        }
                      }
                      .layoutWeight(1)
                      .alignItems(VerticalAlign.Center)

                      if (this.getNearestRecurringNextRunLabel().length > 0) {
                        Text(this.getNearestRecurringNextRunLabel())
                          .fontSize(11)
                          .fontColor($r('app.color.text_secondary'))
                          .maxLines(1)
                          .flexShrink(0)
                      }
                    }
                    .width('100%')
                    .justifyContent(FlexAlign.SpaceBetween)
                    .alignItems(VerticalAlign.Center)
                  }
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 13, bottom: 11 })
                .onClick(() => {
                  this.openRecurringSheet(this.recurringRules.length === 0);
                })

                Divider()
                  .color($r('app.color.divider'))
                  .strokeWidth(0.5)
                  .margin({ left: 16, right: 16 })

                // 下半区标题行：固定账单摘要 + 展开/收起按钮（独立点击区，不冒泡触发管理弹窗）
                Row() {
                  Row({ space: 6 }) {
                    Text('固定账单')
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_secondary'))

                    if (this.recurringRules.length > 0) {
                      Text(`${this.recurringRules.length} 项`)
                        .fontSize(10)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.text_secondary'))
                        .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                        .borderRadius(8)
                        .backgroundColor($r('app.color.bg_input'))

                      if (this.getEnabledRecurringCount() > 0) {
                        Text(`${this.getEnabledRecurringCount()} 项自动记账`)
                          .fontSize(10)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(this.themePrimary)
                          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                          .borderRadius(8)
                          .backgroundColor(this.themePrimarySoft)
                      }
                    } else {
                      Text('未设置')
                        .fontSize(11)
                        .fontColor($r('app.color.text_tertiary'))
                    }
                  }
                  .alignItems(VerticalAlign.Center)

                  Row({ space: 3 }) {
                    Text(this.isRecurringExpanded ? '收起' : '展开')
                      .fontSize(11)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.themePrimary)
                    AppIcon({
                      icon: IconRegistry.UI_ARROW_DOWN,
                      iconSize: 13,
                      tintColor: this.themePrimary
                    })
                      .rotate({ angle: this.isRecurringExpanded ? 180 : 0 })
                  }
                  .padding({ left: 9, right: 7, top: 4, bottom: 4 })
                  .borderRadius(12)
                  .backgroundColor(this.themePrimarySoft)
                  .alignItems(VerticalAlign.Center)
                }
                .width('100%')
                .justifyContent(FlexAlign.SpaceBetween)
                .alignItems(VerticalAlign.Center)
                .padding({
                  left: 16,
                  right: 16,
                  top: 9,
                  bottom: this.isRecurringExpanded ? 8 : 11
                })
                .onClick(() => {
                  this.toggleRecurringExpanded();
                })

                // 可展开/收缩的周期固定账单列表
                if (this.isRecurringExpanded) {
                  if (this.recurringRules.length === 0) {
                    Column() {
                      Row({ space: 8 }) {
                        Text('暂未设置周期固定账单，支持房租、月薪、订阅等到期自动记账')
                          .fontSize(11)
                          .fontColor($r('app.color.text_tertiary'))
                          .layoutWeight(1)
                        Text('去新增 ›')
                          .fontSize(11)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(this.themePrimary)
                          .padding({ left: 6, right: 2, top: 2, bottom: 2 })
                      }
                      .width('100%')
                      .padding({ left: 12, right: 10, top: 9, bottom: 9 })
                      .borderRadius(12)
                      .backgroundColor($r('app.color.bg_input'))
                      .alignItems(VerticalAlign.Center)
                      .onClick(() => {
                        this.openRecurringSheet(true);
                      })
                    }
                    .width('100%')
                    .padding({ left: 16, right: 16, bottom: 12 })
                  } else {
                    Column({ space: 8 }) {
                      ForEach(this.recurringRules, (rule: RecurringRuleItem) => {
                        Column({ space: 4 }) {
                          Row({ space: 8 }) {
                            Row({ space: 7 }) {
                              Stack({ alignContent: Alignment.Center }) {
                                Column()
                                  .width(22)
                                  .height(22)
                                  .borderRadius(11)
                                  .backgroundColor(rule.categoryColor)
                                  .opacity(rule.enabled ? 0.16 : 0.08)
                                AppIcon({
                                  icon: rule.categoryIcon,
                                  iconSize: 13,
                                  tintColor: rule.enabled ? rule.categoryColor : $r('app.color.text_tertiary')
                                })
                              }
                              Text(rule.title)
                                .fontSize(13)
                                .fontWeight(FontWeight.Medium)
                                .fontColor(
                                  rule.enabled ? $r('app.color.text_primary') : $r('app.color.text_tertiary')
                                )
                                .maxLines(1)
                                .textOverflow({ overflow: TextOverflow.Ellipsis })
                                .flexShrink(1)
                              Text(getFrequencyLabel(rule.frequency, rule.dayOfPeriod))
                                .fontSize(10)
                                .fontColor(rule.enabled ? this.themePrimary : $r('app.color.text_tertiary'))
                                .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                                .borderRadius(6)
                                .backgroundColor(rule.enabled ? this.themePrimarySoft : $r('app.color.bg_card'))
                                .maxLines(1)
                            }
                            .layoutWeight(1)
                            .alignItems(VerticalAlign.Center)

                            Text(
                              `${rule.transactionType === TransactionType.INCOME ? '+' : '-'}` +
                              `${FormatUtils.formatCurrency(rule.amount, this.currencySymbol, this.hideAmount)}`
                            )
                              .fontSize(12)
                              .fontWeight(FontWeight.Medium)
                              .maxLines(1)
                              .flexShrink(0)
                              .fontColor(
                                !rule.enabled
                                  ? $r('app.color.text_tertiary')
                                  : (rule.transactionType === TransactionType.INCOME
                                    ? $r('app.color.income_color')
                                    : $r('app.color.expense_color'))
                              )
                          }
                          .width('100%')
                          .justifyContent(FlexAlign.SpaceBetween)
                          .alignItems(VerticalAlign.Center)

                          Row({ space: 8 }) {
                            Text(
                              rule.isDecreasing()
                                ? `${rule.categoryName} · ${rule.accountName} · 每期递减 ${FormatUtils.formatCurrency(rule.amountStep, this.currencySymbol, this.hideAmount)}`
                                : `${rule.categoryName} · ${rule.accountName}`
                            )
                              .fontSize(11)
                              .fontColor($r('app.color.text_tertiary'))
                              .maxLines(1)
                              .textOverflow({ overflow: TextOverflow.Ellipsis })
                              .layoutWeight(1)

                            Text(
                              rule.isPaidOff()
                                ? '已还清'
                                : (!rule.enabled
                                  ? '已暂停'
                                  : (rule.hasInstallmentLimit()
                                    ? `剩${rule.remainingCount}期 · ${DateUtils.formatShortDate(rule.nextRunAt)}`
                                    : `下次 ${DateUtils.formatShortDate(rule.nextRunAt)}`))
                            )
                              .fontSize(11)
                              .maxLines(1)
                              .flexShrink(0)
                              .fontColor(
                                rule.isPaidOff()
                                  ? this.themePrimary
                                  : (rule.enabled ? $r('app.color.text_secondary') : $r('app.color.text_tertiary'))
                              )
                          }
                          .width('100%')
                          .justifyContent(FlexAlign.SpaceBetween)
                          .alignItems(VerticalAlign.Center)
                        }
                        .width('100%')
                        .padding({ left: 10, right: 10, top: 8, bottom: 8 })
                        .borderRadius(12)
                        .backgroundColor($r('app.color.bg_input'))
                        .onClick(() => {
                          this.openRecurringSheet(false, rule.id);
                        })
                      }, (rule: RecurringRuleItem) => this.buildRecurringRuleKey(rule))

                      Row() {
                        Text('管理 / 新增周期账单 ›')
                          .fontSize(11)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(this.themePrimary)
                      }
                      .width('100%')
                      .justifyContent(FlexAlign.End)
                      .padding({ top: 2 })
                      .onClick(() => {
                        this.openRecurringSheet(false);
                      })
                    }
                    .width('100%')
                    .padding({ left: 16, right: 16, bottom: 12 })
                  }
                }
              }
              .width('100%')
              .borderRadius(20)
              .backgroundColor($r('app.color.bg_card'))
              .shadow({ radius: 14, color: '#14000000', offsetX: 0, offsetY: 4 })
            }
            .width('100%')
            .padding({ left: 16, right: 16 })
            .margin({ top: 10 })
            .zIndex(2)
          }
          .width('100%')
        }

        // ListItem(1)：搜索与类型筛选 + 列表/日历切换栏（独立作为滑动锚点，点击「日历」平滑滚至此项让整张日历一屏完整露出）
        ListItem() {
          Column({ space: 8 }) {
            Row({ space: 8 }) {
              Row({ space: 6 }) {
                AppIcon({
                  icon: IconRegistry.UI_SEARCH,
                  iconSize: 15,
                  tintColor: $r('app.color.text_tertiary')
                })
                TextInput({ placeholder: '搜索备注、分类或账户...', text: this.searchKeyword })
                  .layoutWeight(1)
                  .height(34)
                  .maxLength(40)
                  .fontSize(13)
                  .backgroundColor(Color.Transparent)
                  .fontColor($r('app.color.text_primary'))
                  .placeholderColor($r('app.color.text_tertiary'))
                  .padding({ left: 2, right: 6 })
                  .onChange((val: string) => {
                    this.searchKeyword = val;
                    this.scheduleSearchReload();
                  })
              }
              .layoutWeight(1)
              .height(34)
              .padding({ left: 12, right: 8 })
              .borderRadius(17)
              .backgroundColor($r('app.color.bg_card'))
              .alignItems(VerticalAlign.Center)

              if (this.searchKeyword.length > 0) {
                Text('清空')
                  .fontSize(12)
                  .fontColor(this.themePrimary)
                  .padding({ left: 4, right: 4 })
                  .onClick(() => {
                    if (this.searchTimer >= 0) {
                      clearTimeout(this.searchTimer);
                      this.searchTimer = -1;
                    }
                    this.searchKeyword = '';
                    this.reloadData();
                  })
              }
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            Row({ space: 6 }) {
              Row({ space: 4 }) {
                this.buildFilterChip('全部', -1)
                this.buildFilterChip('支出', TransactionType.EXPENSE)
                this.buildFilterChip('收入', TransactionType.INCOME)
                this.buildFilterChip('转账', TransactionType.TRANSFER)
              }
              .flexShrink(1)

              Row({ space: 2 }) {
                Row({ space: 2 }) {
                  AppIcon({
                    icon: IconRegistry.UI_LIST,
                    iconSize: 12,
                    tintColor: (!this.isCalendarMode || this.isYearlyMode) ? Color.White : $r('app.color.text_secondary')
                  })
                  Text('列表')
                    .fontSize(11)
                    .maxLines(1)
                    .fontWeight((!this.isCalendarMode || this.isYearlyMode) ? FontWeight.Bold : FontWeight.Normal)
                    .fontColor((!this.isCalendarMode || this.isYearlyMode) ? Color.White : $r('app.color.text_secondary'))
                }
                .padding({ left: 6, right: 7, top: 5, bottom: 5 })
                .borderRadius(12)
                .backgroundColor((!this.isCalendarMode || this.isYearlyMode) ? this.themePrimary : Color.Transparent)
                .alignItems(VerticalAlign.Center)
                .onClick(() => {
                  if (this.isCalendarMode) {
                    this.getUIContext().animateTo({ duration: 200, curve: Curve.EaseOut }, () => {
                      this.isCalendarMode = false;
                      this.selectedDateKey = '';
                    });
                    this.reloadData();
                  }
                })

                Row({ space: 2 }) {
                  AppIcon({
                    icon: IconRegistry.UI_CALENDAR,
                    iconSize: 12,
                    tintColor: (this.isCalendarMode && !this.isYearlyMode) ? Color.White : $r('app.color.text_secondary')
                  })
                  Text('日历')
                    .fontSize(11)
                    .maxLines(1)
                    .fontWeight((this.isCalendarMode && !this.isYearlyMode) ? FontWeight.Bold : FontWeight.Normal)
                    .fontColor((this.isCalendarMode && !this.isYearlyMode) ? Color.White : $r('app.color.text_secondary'))
                }
                .padding({ left: 6, right: 7, top: 5, bottom: 5 })
                .borderRadius(12)
                .backgroundColor((this.isCalendarMode && !this.isYearlyMode) ? this.themePrimary : Color.Transparent)
                .alignItems(VerticalAlign.Center)
                .onClick(() => {
                  const needReload: boolean = this.isYearlyMode || !this.isCalendarMode;
                  if (this.isYearlyMode) {
                    this.isYearlyMode = false;
                    this.selectedDateKey = '';
                  }
                  this.ensureCalendarSkeleton();
                  if (!this.isCalendarMode) {
                    this.getUIContext().animateTo({ duration: 200, curve: Curve.EaseOut }, () => {
                      this.isCalendarMode = true;
                    });
                  }
                  this.scrollToCalendarSection(true);
                  if (needReload) {
                    this.reloadData();
                  }
                })
              }
              .padding(2)
              .borderRadius(14)
              .backgroundColor($r('app.color.bg_card'))
              .flexShrink(0)
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 6, bottom: 2 })
        }

        // ListItem(2)：日历视图项（随主列表平滑滚动，点击「日历」自动滑到此处完整展示，上方预算与固定账单卡片始终保留）
        if (this.isCalendarMode && !this.isYearlyMode) {
          ListItem() {
            Column() {
              LedgerCalendarView({
                cells: this.calendarCells,
                selectedDateKey: this.selectedDateKey,
                hideAmount: this.hideAmount,
                onSelectDate: (dateKey: string) => {
                  this.selectedDateKey = dateKey;
                  this.reloadData();
                }
              })
            }
            .width('100%')
            .padding({ left: 16, right: 16 })
          }
        }

        // 账单明细空状态或按日分组列表
        if (this.dailyGroups.length === 0) {
          ListItem() {
            Column({ space: 12 }) {
              Stack({ alignContent: Alignment.Center }) {
                Circle()
                  .width(64)
                  .height(64)
                  .fill(this.themePrimarySoft)
                AppIcon({
                  icon: IconRegistry.TAB_LEDGER_FILL,
                  iconSize: 32,
                  tintColor: this.themePrimary
                })
              }
              .margin({ top: this.isCalendarMode ? 12 : 32 })

              Text(
                this.selectedDateKey.length > 0
                  ? `${this.selectedDateKey} 当日暂无账单`
                  : (this.searchKeyword.length > 0 || this.selectedTypeFilter >= 0
                    ? '没有符合筛选条件的账单'
                    : (this.isYearlyMode ? `${this.currentYear}年暂无记账记录` : '本月暂无记账记录'))
              )
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
              Text('每一笔微小消费，都是掌控生活的开始')
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))

              Button('记第一笔账')
                .height(38)
                .padding({ left: 22, right: 22 })
                .borderRadius(19)
                .fontSize(13)
                .fontColor(Color.White)
                .backgroundColor(this.themePrimary)
                .margin({ top: 8 })
                .onClick(() => {
                  this.onRequestQuickRecord(TransactionType.EXPENSE);
                })
            }
            .width('100%')
            .padding({ left: 16, right: 16, bottom: 28 })
            .alignItems(HorizontalAlign.Center)
          }
        } else {
          ForEach(this.dailyGroups, (group: DailyTransactionGroup) => {
            ListItemGroup({ header: this.buildDayGroupHeader(group) }) {
              ForEach(group.items, (tx: TransactionItem) => {
                ListItem() {
                  Row({ space: 12 }) {
                    Stack({ alignContent: Alignment.Center }) {
                      Circle()
                        .width(40)
                        .height(40)
                        .fill(tx.categoryColor)
                        .opacity(0.16)
                      AppIcon({
                        icon: tx.categoryIcon,
                        iconSize: 20,
                        tintColor: tx.categoryColor
                      })
                    }

                    Column({ space: 3 }) {
                      Text(tx.categoryName)
                        .fontSize(15)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.text_primary'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })

                      Text(
                        tx.transactionType === TransactionType.TRANSFER
                          ? `${tx.accountName} → ${tx.toAccountName}` +
                            (tx.note.length > 0 ? ` · ${tx.note}` : '')
                          : `${tx.accountName} · ${DateUtils.formatTimeHm(tx.occurredAt)}` +
                            (tx.note.length > 0 ? ` · ${tx.note}` : '')
                      )
                        .fontSize(12)
                        .fontColor($r('app.color.text_tertiary'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    Text(
                      `${this.getTxAmountPrefix(tx)}${FormatUtils.formatCurrency(tx.amount, this.currencySymbol, this.hideAmount)}`
                    )
                      .fontSize(16)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.getTxAmountColor(tx))
                      .maxLines(1)
                  }
                  .width('100%')
                  .padding({ left: 14, right: 14, top: 11, bottom: 11 })
                  .onClick(() => {
                    this.selectedTransaction = tx.clone();
                    this.showDetailSheet = true;
                  })
                }
                .backgroundColor($r('app.color.bg_card'))
                .swipeAction({ end: this.buildSwipeDeleteButton(tx) })
              }, (tx: TransactionItem) => this.buildTransactionRowKey(tx))
            }
            .margin({ left: 16, right: 16 })
            .divider({ strokeWidth: 0.5, color: $r('app.color.divider'), startMargin: 66, endMargin: 14 })
            .borderRadius(16)
            .backgroundColor($r('app.color.bg_card'))
            .clip(true)
          }, (group: DailyTransactionGroup) => this.buildDayGroupKey(group))
        }

        // 底部留白，确保最后一条账单完整露出且日历模式有充足滑动余量可将日历平滑顶入首屏
        ListItem()
          .height(this.isCalendarMode && !this.isYearlyMode ? 64 : 14)
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .cachedCount(8)
    }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_page'))
      .zIndex(1)
      .bindSheet($$this.showDetailSheet, this.buildDetailSheetContent(), {
        height: SheetSize.MEDIUM,
        showClose: false,
        dragBar: true,
        backgroundColor: $r('app.color.bg_card')
      })

      if (this.showMonthPickerModal) {
        PeriodGridPickerModal({
          isYearOnly: this.isYearlyMode,
          initialYear: this.currentYear,
          initialMonth: this.currentMonth,
          title: this.isYearlyMode ? '选择账期年份' : '选择账期月份',
          onSelect: (pickedYear: number, pickedMonth: number) => {
            this.showMonthPickerModal = false;
            if (this.isYearlyMode) {
              if (pickedYear !== this.currentYear) {
                this.currentYear = pickedYear;
                this.selectedDateKey = '';
                this.reloadData();
              }
            } else if (pickedYear !== this.currentYear || pickedMonth !== this.currentMonth) {
              this.currentYear = pickedYear;
              this.currentMonth = pickedMonth;
              this.selectedDateKey = '';
              if (this.isCalendarMode) {
                this.ensureCalendarSkeleton();
                this.scrollToCalendarSection(false);
              }
              this.reloadData();
            }
          },
          onCancel: () => {
            this.showMonthPickerModal = false;
          }
        })
          .zIndex(100)
      }

      if (this.showShareModal) {
        BillShareModal({
          request: this.shareRequest,
          onDismiss: () => {
            this.showShareModal = false;
          }
        })
          .zIndex(100)
      }
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.showRecurringSheet, this.buildRecurringSheetContent(), {
      height: SheetSize.LARGE,
      showClose: false,
      dragBar: true,
      backgroundColor: $r('app.color.bg_card'),
      onDisappear: () => {
        if (!this.showRecurringSheet) {
          this.recurringInitialCreate = false;
          this.recurringInitialEditId = 0;
        }
      }
    })
  }
}
