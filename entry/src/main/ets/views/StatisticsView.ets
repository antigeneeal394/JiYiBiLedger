import { AppConstants } from '../common/constants/AppConstants';
import { DateUtils } from '../common/utils/DateUtils';
import { FormatUtils } from '../common/utils/FormatUtils';
import { IconRegistry } from '../common/utils/IconRegistry';
import { AppIcon } from '../components/AppIcon';
import { BillShareModal } from '../components/BillShareModal';
import { CategoryTransactionsSheet } from '../components/CategoryTransactionsSheet';
import { ComparisonBarChartCanvas } from '../components/ComparisonBarChartCanvas';
import { DonutChartCanvas } from '../components/DonutChartCanvas';
import { PeriodGridPickerModal } from '../components/PeriodGridPickerModal';
import { TransactionDetailSheet } from '../components/TransactionDetailSheet';
import { TrendBarChartCanvas } from '../components/TrendBarChartCanvas';
import { LedgerRepository } from '../data/LedgerRepository';
import { RdbHelper } from '../data/RdbHelper';
import { SharePosterKind, SharePosterRequest } from '../model/SharePosterModel';
import {
  CategoryComparisonItem,
  CategoryStatItem,
  PeriodBreakdownItem,
  PeriodComparisonResult,
  PeriodStatistics
} from '../model/StatisticsModel';
import { TransactionItem, TransactionType } from '../model/TransactionModel';

const VIEW_MODE_MONTH: number = 0;
const VIEW_MODE_YEAR: number = 1;
const VIEW_MODE_COMPARE: number = 2;

const PICKER_TARGET_SINGLE: number = 0;
const PICKER_TARGET_CMP_A: number = 1;
const PICKER_TARGET_CMP_B: number = 2;

/**
 * 统计页：月度统计、年度统计、月度对比与年度对比、分时段收支列表、分类排行与单笔明细排行
 */
@Component
export struct StatisticsView {
  @Prop topSafeVp: number = 0;
  @Prop @Watch('onActiveTabChange') isActiveTab: boolean = true;
  onRequestEditTransaction: (tx: TransactionItem) => void = () => {};

  @StorageProp(AppConstants.KEY_DATA_VERSION) @Watch('onDataVersionChange') dataVersion: number = 0;
  @StorageProp(AppConstants.KEY_APP_LOCKED) @Watch('onAppLockedChange') isAppLocked: boolean = false;
  @StorageProp(AppConstants.KEY_HIDE_AMOUNT) hideAmount: boolean = false;
  @StorageProp(AppConstants.KEY_CURRENCY_SYMBOL) currencySymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;
  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';

  // 主模式：0 月度 / 1 年度 / 2 对比
  @State viewMode: number = VIEW_MODE_MONTH;
  @State activeType: TransactionType = TransactionType.EXPENSE;
  @State currentYear: number = new Date().getFullYear();
  @State currentMonth: number = new Date().getMonth() + 1;
  @State stats: PeriodStatistics = new PeriodStatistics();

  // 明细排行展开与每日/月度收支列表筛选状态
  @State isBillRankExpanded: boolean = false;
  @State showEmptyDaysInMonth: boolean = false;
  @State hideEmptyMonthsInYear: boolean = false;

  // 对比模式状态（支持月度对比 & 年度对比）
  @State compareIsYearly: boolean = false;
  @State cmpYearA: number = new Date().getFullYear();
  @State cmpMonthA: number = new Date().getMonth() + 1;
  @State cmpYearB: number = new Date().getMonth() === 0 ? new Date().getFullYear() - 1 : new Date().getFullYear();
  @State cmpMonthB: number = new Date().getMonth() === 0 ? 12 : new Date().getMonth();
  @State cmpYearOnlyA: number = new Date().getFullYear();
  @State cmpYearOnlyB: number = Math.max(2010, new Date().getFullYear() - 1);
  @State comparison: PeriodComparisonResult = new PeriodComparisonResult();

  // 宫格日期选择器弹层状态
  @State showPickerModal: boolean = false;
  @State pickerTarget: number = PICKER_TARGET_SINGLE;

  // 分类下钻弹层状态
  @State showCategoryDetailSheet: boolean = false;
  @State drillCategory: CategoryStatItem = new CategoryStatItem();
  @State drillIsYearly: boolean = false;
  @State drillYear: number = new Date().getFullYear();
  @State drillMonth: number = new Date().getMonth() + 1;
  @State drillPeriodLabel: string = '';

  // 单笔明细排行详情半模态状态
  @State showBillDetailSheet: boolean = false;
  @State selectedBill: TransactionItem = new TransactionItem();

  // 账单海报预览弹窗状态
  @State showShareModal: boolean = false;
  @State shareRequest: SharePosterRequest = new SharePosterRequest();

  private repo: LedgerRepository = LedgerRepository.getInstance();
  private hasLoadedOnce: boolean = false;
  private isDirty: boolean = true;
  private loadSeq: number = 0;
  private editTransitionTimer: number = -1;
  private tabReloadTimer: number = -1;
  private isDisposed: boolean = false;
  private deletingTxId: number = 0;

  @Styles
  pressedPill() {
    .scale({ x: 0.94, y: 0.94 })
    .opacity(0.84)
  }

  @Styles
  normalControl() {
    .scale({ x: 1, y: 1 })
    .opacity(1)
  }

  aboutToAppear(): void {
    this.isDisposed = false;
    if (this.isActiveTab) {
      this.reloadActiveData();
    }
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
    if (this.editTransitionTimer >= 0) {
      clearTimeout(this.editTransitionTimer);
      this.editTransitionTimer = -1;
    }
    if (this.tabReloadTimer >= 0) {
      clearTimeout(this.tabReloadTimer);
      this.tabReloadTimer = -1;
    }
  }

  onAppLockedChange(): void {
    if (this.isAppLocked) {
      if (this.editTransitionTimer >= 0) {
        clearTimeout(this.editTransitionTimer);
        this.editTransitionTimer = -1;
      }
      if (this.tabReloadTimer >= 0) {
        clearTimeout(this.tabReloadTimer);
        this.tabReloadTimer = -1;
      }
      this.showPickerModal = false;
      this.showCategoryDetailSheet = false;
      this.showBillDetailSheet = false;
      this.showShareModal = false;
    }
  }

  onActiveTabChange(): void {
    if (!this.isActiveTab) {
      if (this.showPickerModal) {
        this.showPickerModal = false;
      }
      if (this.showShareModal) {
        this.showShareModal = false;
      }
      if (this.showCategoryDetailSheet) {
        this.showCategoryDetailSheet = false;
      }
      if (this.showBillDetailSheet) {
        this.showBillDetailSheet = false;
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
      this.reloadActiveData();
      return;
    }
    if (this.isDirty) {
      if (this.tabReloadTimer >= 0) {
        clearTimeout(this.tabReloadTimer);
      }
      this.tabReloadTimer = setTimeout(() => {
        this.tabReloadTimer = -1;
        if (!this.isDisposed && this.isActiveTab && this.isDirty) {
          this.reloadActiveData();
        }
      }, 180);
    }
  }

  onDataVersionChange(): void {
    if (this.isActiveTab) {
      this.reloadActiveData();
    } else {
      this.isDirty = true;
    }
  }

  private async reloadActiveData(): Promise<void> {
    if (!RdbHelper.getInstance().isReady()) {
      return;
    }
    const seq: number = ++this.loadSeq;
    try {
      if (this.viewMode === VIEW_MODE_COMPARE) {
        const yearA: number = this.compareIsYearly ? this.cmpYearOnlyA : this.cmpYearA;
        const monthA: number = this.compareIsYearly ? 1 : this.cmpMonthA;
        const yearB: number = this.compareIsYearly ? this.cmpYearOnlyB : this.cmpYearB;
        const monthB: number = this.compareIsYearly ? 1 : this.cmpMonthB;
        const nextCmp: PeriodComparisonResult = await this.repo.getPeriodComparison(
          this.compareIsYearly,
          yearA,
          monthA,
          yearB,
          monthB,
          this.activeType
        );
        if (seq !== this.loadSeq || this.isDisposed) {
          return;
        }
        this.isDirty = false;
        this.hasLoadedOnce = true;
        this.comparison = nextCmp;
      } else {
        const isYearly: boolean = this.viewMode === VIEW_MODE_YEAR;
        const nextStats: PeriodStatistics = await this.repo.getPeriodStatistics(
          isYearly,
          this.currentYear,
          this.currentMonth,
          this.activeType
        );
        if (seq !== this.loadSeq || this.isDisposed) {
          return;
        }
        this.isDirty = false;
        this.hasLoadedOnce = true;
        this.stats = nextStats;
      }
    } catch (_err) {
      if (seq === this.loadSeq && !this.isDisposed) {
        this.isDirty = true;
      }
    }
  }

  private switchViewMode(mode: number): void {
    if (this.viewMode === mode) {
      return;
    }
    this.isBillRankExpanded = false;
    this.getUIContext().animateTo({ duration: 200, curve: Curve.EaseOut }, () => {
      this.viewMode = mode;
    });
    this.reloadActiveData();
  }

  private enterCompareFromCurrent(yearly: boolean): void {
    this.compareIsYearly = yearly;
    if (yearly) {
      this.cmpYearOnlyA = this.currentYear;
      this.cmpYearOnlyB = Math.max(2010, this.currentYear - 1);
    } else {
      this.cmpYearA = this.currentYear;
      this.cmpMonthA = this.currentMonth;
      if (this.currentMonth === 1) {
        this.cmpYearB = Math.max(2010, this.currentYear - 1);
        this.cmpMonthB = this.currentYear > 2010 ? 12 : 1;
      } else {
        this.cmpYearB = this.currentYear;
        this.cmpMonthB = this.currentMonth - 1;
      }
    }
    this.getUIContext().animateTo({ duration: 200, curve: Curve.EaseOut }, () => {
      this.viewMode = VIEW_MODE_COMPARE;
    });
    this.reloadActiveData();
  }

  private shiftPeriod(delta: number): void {
    this.isBillRankExpanded = false;
    if (this.viewMode === VIEW_MODE_YEAR) {
      const targetYear: number = Math.max(2010, Math.min(2040, this.currentYear + delta));
      if (targetYear === this.currentYear) {
        return;
      }
      this.currentYear = targetYear;
    } else {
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
    }
    this.reloadActiveData();
  }

  private isCurrentPeriod(): boolean {
    const now: Date = new Date();
    if (this.viewMode === VIEW_MODE_YEAR) {
      return this.currentYear === now.getFullYear();
    }
    return this.currentYear === now.getFullYear() && this.currentMonth === (now.getMonth() + 1);
  }

  private jumpToCurrentPeriod(): void {
    const now: Date = new Date();
    this.currentYear = now.getFullYear();
    this.currentMonth = now.getMonth() + 1;
    this.isBillRankExpanded = false;
    this.reloadActiveData();
  }

  private openPicker(target: number): void {
    this.pickerTarget = target;
    this.showPickerModal = true;
  }

  private isPickerYearOnly(): boolean {
    if (this.pickerTarget === PICKER_TARGET_SINGLE) {
      return this.viewMode === VIEW_MODE_YEAR;
    }
    return this.compareIsYearly;
  }

  private getPickerInitialYear(): number {
    if (this.pickerTarget === PICKER_TARGET_CMP_A) {
      return this.compareIsYearly ? this.cmpYearOnlyA : this.cmpYearA;
    }
    if (this.pickerTarget === PICKER_TARGET_CMP_B) {
      return this.compareIsYearly ? this.cmpYearOnlyB : this.cmpYearB;
    }
    return this.currentYear;
  }

  private getPickerInitialMonth(): number {
    if (this.pickerTarget === PICKER_TARGET_CMP_A) {
      return this.cmpMonthA;
    }
    if (this.pickerTarget === PICKER_TARGET_CMP_B) {
      return this.cmpMonthB;
    }
    return this.currentMonth;
  }

  private getPickerTitle(): string {
    if (this.pickerTarget === PICKER_TARGET_CMP_A) {
      return this.compareIsYearly ? '选择本期年份' : '选择本期月份';
    }
    if (this.pickerTarget === PICKER_TARGET_CMP_B) {
      return this.compareIsYearly ? '选择对比年份' : '选择对比月份';
    }
    return this.viewMode === VIEW_MODE_YEAR ? '选择年份' : '选择月份';
  }

  private handlePickerSelected(pickedYear: number, pickedMonth: number): void {
    this.showPickerModal = false;
    if (this.pickerTarget === PICKER_TARGET_SINGLE) {
      if (this.viewMode === VIEW_MODE_YEAR) {
        if (pickedYear !== this.currentYear) {
          this.currentYear = pickedYear;
          this.isBillRankExpanded = false;
          this.reloadActiveData();
        }
      } else if (pickedYear !== this.currentYear || pickedMonth !== this.currentMonth) {
        this.currentYear = pickedYear;
        this.currentMonth = pickedMonth;
        this.isBillRankExpanded = false;
        this.reloadActiveData();
      }
      return;
    }

    if (this.pickerTarget === PICKER_TARGET_CMP_A) {
      if (this.compareIsYearly) {
        this.cmpYearOnlyA = pickedYear;
      } else {
        this.cmpYearA = pickedYear;
        this.cmpMonthA = pickedMonth;
      }
    } else if (this.pickerTarget === PICKER_TARGET_CMP_B) {
      if (this.compareIsYearly) {
        this.cmpYearOnlyB = pickedYear;
      } else {
        this.cmpYearB = pickedYear;
        this.cmpMonthB = pickedMonth;
      }
    }
    this.reloadActiveData();
  }

  private swapComparePeriods(): void {
    if (this.compareIsYearly) {
      const tmpY: number = this.cmpYearOnlyA;
      this.cmpYearOnlyA = this.cmpYearOnlyB;
      this.cmpYearOnlyB = tmpY;
    } else {
      const tmpY: number = this.cmpYearA;
      const tmpM: number = this.cmpMonthA;
      this.cmpYearA = this.cmpYearB;
      this.cmpMonthA = this.cmpMonthB;
      this.cmpYearB = tmpY;
      this.cmpMonthB = tmpM;
    }
    this.reloadActiveData();
  }

  private applyComparePreset(preset: string): void {
    const now: Date = new Date();
    const curY: number = Math.max(2010, Math.min(2040, now.getFullYear()));
    const curM: number = now.getMonth() + 1;
    if (preset === 'mom') {
      // 环比：本月 vs 上月
      this.compareIsYearly = false;
      this.cmpYearA = curY;
      this.cmpMonthA = curM;
      this.cmpYearB = curM === 1 ? Math.max(2010, curY - 1) : curY;
      this.cmpMonthB = curM === 1 ? (curY > 2010 ? 12 : 1) : curM - 1;
    } else if (preset === 'yoy_month') {
      // 同比：今年同月 vs 去年同月
      this.compareIsYearly = false;
      this.cmpYearA = curY;
      this.cmpMonthA = curM;
      this.cmpYearB = Math.max(2010, curY - 1);
      this.cmpMonthB = curM;
    } else if (preset === 'this_vs_last_year') {
      // 今年 vs 去年
      this.compareIsYearly = true;
      this.cmpYearOnlyA = curY;
      this.cmpYearOnlyB = Math.max(2010, curY - 1);
    } else if (preset === 'last_vs_prev_year') {
      // 去年 vs 前年
      this.compareIsYearly = true;
      this.cmpYearOnlyA = Math.max(2010, curY - 1);
      this.cmpYearOnlyB = Math.max(2010, curY - 2);
    }
    this.reloadActiveData();
  }

  private openCategoryDetail(cat: CategoryStatItem): void {
    const copy: CategoryStatItem = new CategoryStatItem();
    copy.categoryId = cat.categoryId;
    copy.categoryName = cat.categoryName;
    copy.categoryIcon = cat.categoryIcon;
    copy.categoryColor = cat.categoryColor;
    copy.totalAmount = cat.totalAmount;
    copy.count = cat.count;
    copy.ratio = cat.ratio;
    this.drillCategory = copy;
    this.drillIsYearly = this.viewMode === VIEW_MODE_YEAR;
    this.drillYear = this.currentYear;
    this.drillMonth = this.currentMonth;
    this.drillPeriodLabel = this.stats.periodLabel.length > 0
      ? this.stats.periodLabel
      : (this.drillIsYearly ? `${this.currentYear}年` : DateUtils.formatYearMonthLabel(this.currentYear, this.currentMonth));
    this.showCategoryDetailSheet = true;
  }

  private openCompareCategoryDetail(item: CategoryComparisonItem): void {
    const useCurrentPeriod: boolean = item.currentCount > 0;
    if (!useCurrentPeriod && item.compareCount <= 0) {
      return;
    }
    const stat: CategoryStatItem = new CategoryStatItem();
    stat.categoryId = item.categoryId;
    stat.categoryName = item.categoryName;
    stat.categoryIcon = item.categoryIcon;
    stat.categoryColor = item.categoryColor;
    stat.totalAmount = useCurrentPeriod ? item.currentAmount : item.compareAmount;
    stat.count = useCurrentPeriod ? item.currentCount : item.compareCount;
    const baseTotal: number = useCurrentPeriod
      ? this.comparison.currentActiveTotal
      : this.comparison.compareActiveTotal;
    stat.ratio = baseTotal > 0 ? stat.totalAmount / baseTotal : 0;
    this.drillCategory = stat;
    this.drillIsYearly = this.compareIsYearly;
    if (useCurrentPeriod) {
      this.drillYear = this.compareIsYearly ? this.cmpYearOnlyA : this.cmpYearA;
      this.drillMonth = this.compareIsYearly ? 1 : this.cmpMonthA;
      this.drillPeriodLabel = this.comparison.currentLabel;
    } else {
      this.drillYear = this.compareIsYearly ? this.cmpYearOnlyB : this.cmpYearB;
      this.drillMonth = this.compareIsYearly ? 1 : this.cmpMonthB;
      this.drillPeriodLabel = this.comparison.compareLabel;
    }
    this.showCategoryDetailSheet = true;
  }

  private openCurrentStatsShare(): void {
    const req: SharePosterRequest = new SharePosterRequest();
    if (this.viewMode === VIEW_MODE_COMPARE) {
      req.kind = SharePosterKind.COMPARISON_REPORT;
      req.comparison = this.comparison;
      req.activeType = this.activeType;
    } else {
      req.kind = SharePosterKind.PERIOD_REPORT;
      req.periodStats = this.stats;
      req.isYearly = this.viewMode === VIEW_MODE_YEAR;
      req.year = this.currentYear;
      req.month = this.currentMonth;
      req.activeType = this.activeType;
    }
    if (this.editTransitionTimer >= 0) {
      clearTimeout(this.editTransitionTimer);
      this.editTransitionTimer = -1;
    }
    this.showPickerModal = false;
    this.shareRequest = req;
    this.showShareModal = true;
  }

  private openCategoryShare(transactions: TransactionItem[]): void {
    const clonedList: TransactionItem[] = [];
    for (let i: number = 0; i < transactions.length; i++) {
      clonedList.push(transactions[i].clone());
    }
    const req: SharePosterRequest = new SharePosterRequest();
    req.kind = SharePosterKind.CATEGORY_LIST;
    req.categoryStat = this.drillCategory;
    req.periodLabel = this.drillPeriodLabel;
    req.activeType = this.activeType;
    req.transactions = clonedList;
    this.showCategoryDetailSheet = false;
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

  private openBillShare(tx: TransactionItem): void {
    const req: SharePosterRequest = new SharePosterRequest();
    req.kind = SharePosterKind.TRANSACTION;
    req.transaction = tx.clone();
    this.showBillDetailSheet = false;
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

  @Builder
  private buildCategoryDetailSheetContent() {
    CategoryTransactionsSheet({
      categoryStat: this.drillCategory,
      isYearly: this.drillIsYearly,
      year: this.drillYear,
      month: this.drillMonth,
      targetType: this.activeType,
      periodLabel: this.drillPeriodLabel,
      onDismiss: () => {
        this.showCategoryDetailSheet = false;
      },
      onRequestEditTransaction: (tx: TransactionItem) => {
        this.showCategoryDetailSheet = false;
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
      onShareCategory: (transactions: TransactionItem[]) => {
        this.openCategoryShare(transactions);
      }
    })
  }

  private openBillDetail(tx: TransactionItem): void {
    this.selectedBill = tx.clone();
    this.showBillDetailSheet = true;
  }

  private confirmDeleteBill(tx: TransactionItem): void {
    if (this.deletingTxId === tx.id) {
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '删除账单',
      message: `确认删除「${tx.categoryName} ${FormatUtils.formatCurrency(tx.amount, this.currencySymbol, this.hideAmount)}」？对应账户余额将同步回滚。`,
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '删除',
        fontColor: $r('app.color.expense_color'),
        action: () => {
          if (this.isDisposed || this.isAppLocked || this.deletingTxId === tx.id) {
            return;
          }
          this.deletingTxId = tx.id;
          this.showBillDetailSheet = false;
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

  @Builder
  private buildBillDetailSheetContent() {
    TransactionDetailSheet({
      transaction: this.selectedBill,
      onDismiss: () => {
        this.showBillDetailSheet = false;
      },
      onEdit: (tx: TransactionItem) => {
        this.showBillDetailSheet = false;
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
        this.confirmDeleteBill(tx);
      },
      onShare: (tx: TransactionItem) => {
        this.openBillShare(tx);
      }
    })
  }

  private getVisibleTopTransactions(): TransactionItem[] {
    if (this.isBillRankExpanded || this.stats.topTransactions.length <= 5) {
      return this.stats.topTransactions;
    }
    const list: TransactionItem[] = [];
    for (let i: number = 0; i < 5; i++) {
      list.push(this.stats.topTransactions[i]);
    }
    return list;
  }

  private getVisibleBreakdownRows(): PeriodBreakdownItem[] {
    const all: PeriodBreakdownItem[] = this.stats.periodBreakdowns;
    const isYearly: boolean = this.viewMode === VIEW_MODE_YEAR;
    const includeEmpty: boolean = isYearly ? !this.hideEmptyMonthsInYear : this.showEmptyDaysInMonth;
    if (includeEmpty) {
      return all;
    }
    const filtered: PeriodBreakdownItem[] = [];
    for (let i: number = 0; i < all.length; i++) {
      if (all[i].count > 0) {
        filtered.push(all[i]);
      }
    }
    return filtered;
  }

  private getActiveBreakdownCount(): number {
    let cnt: number = 0;
    for (let i: number = 0; i < this.stats.periodBreakdowns.length; i++) {
      if (this.stats.periodBreakdowns[i].count > 0) {
        cnt++;
      }
    }
    return cnt;
  }

  private formatBreakdownCellAmount(val: number): string {
    if (this.hideAmount) {
      return '****';
    }
    return FormatUtils.formatNumber(val);
  }

  private getRankBadgeBg(rankIdx: number): ResourceColor {
    if (rankIdx === 0) {
      return $r('app.color.danger_soft');
    }
    if (rankIdx === 1) {
      return '#24F59E0B';
    }
    if (rankIdx === 2) {
      return this.themePrimarySoft;
    }
    return $r('app.color.bg_input');
  }

  private getRankBadgeColor(rankIdx: number): ResourceColor {
    if (rankIdx === 0) {
      return $r('app.color.expense_color');
    }
    if (rankIdx === 1) {
      return $r('app.color.warning_color');
    }
    if (rankIdx === 2) {
      return this.themePrimary;
    }
    return $r('app.color.text_secondary');
  }

  private jumpToMonthFromYearlyRow(month: number): void {
    if (month < 1 || month > 12) {
      return;
    }
    this.currentMonth = month;
    this.isBillRankExpanded = false;
    this.switchViewMode(VIEW_MODE_MONTH);
  }

  private getTopLegendItems(): CategoryStatItem[] {
    const maxLen: number = Math.min(4, this.stats.categoryStats.length);
    const top: CategoryStatItem[] = [];
    for (let i: number = 0; i < maxLen; i++) {
      top.push(this.stats.categoryStats[i]);
    }
    return top;
  }

  private formatDeltaBadge(diff: number, ratio: number, hasBase: boolean, currentVal: number): string {
    if (diff === 0) {
      return '持平';
    }
    if (!hasBase) {
      return currentVal > 0 ? '新增' : '持平';
    }
    const pct: string = `${Math.abs(ratio * 100).toFixed(1)}%`;
    return diff > 0 ? `↑ ${pct}` : `↓ ${pct}`;
  }

  private getDeltaTextColor(diff: number, isExpenseMetric: boolean): ResourceColor {
    if (diff === 0) {
      return $r('app.color.text_tertiary');
    }
    if (isExpenseMetric) {
      return diff > 0 ? $r('app.color.expense_color') : $r('app.color.income_color');
    }
    return diff > 0 ? $r('app.color.income_color') : $r('app.color.expense_color');
  }

  private getDeltaBgColor(diff: number, isExpenseMetric: boolean): ResourceColor {
    if (diff === 0) {
      return $r('app.color.bg_input');
    }
    if (isExpenseMetric) {
      return diff > 0 ? $r('app.color.danger_soft') : this.themePrimarySoft;
    }
    return diff > 0 ? this.themePrimarySoft : $r('app.color.danger_soft');
  }

  private formatSignedCurrency(diff: number): string {
    if (this.hideAmount) {
      return `${this.currencySymbol}****`;
    }
    if (diff === 0) {
      return `${this.currencySymbol}0.00`;
    }
    const prefix: string = diff > 0 ? '+' : '-';
    return `${prefix}${FormatUtils.formatCurrency(Math.abs(diff), this.currencySymbol, false)}`;
  }

  private getMaxCategoryCompareAmount(): number {
    let maxVal: number = 0;
    for (let i: number = 0; i < this.comparison.categoryComparisons.length; i++) {
      const c: CategoryComparisonItem = this.comparison.categoryComparisons[i];
      if (c.currentAmount > maxVal) {
        maxVal = c.currentAmount;
      }
      if (c.compareAmount > maxVal) {
        maxVal = c.compareAmount;
      }
    }
    return maxVal > 0 ? maxVal : 1;
  }

  @Builder
  private buildModePill(label: string, mode: number) {
    Text(label)
      .fontSize(12)
      .minFontSize(10)
      .maxFontSize(12)
      .maxLines(1)
      .fontWeight(this.viewMode === mode ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(this.viewMode === mode ? Color.White : $r('app.color.text_secondary'))
      .padding({ left: 10, right: 10, top: 5, bottom: 5 })
      .borderRadius(14)
      .backgroundColor(this.viewMode === mode ? this.themePrimary : Color.Transparent)
      .onClick(() => this.switchViewMode(mode))
  }

  @Builder
  private buildTypeToggle() {
    Row({ space: 6 }) {
      Text('支出')
        .fontSize(12)
        .minFontSize(10)
        .maxFontSize(12)
        .maxLines(1)
        .fontWeight(this.activeType === TransactionType.EXPENSE ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.activeType === TransactionType.EXPENSE ? Color.White : $r('app.color.text_secondary'))
        .padding({ left: 10, right: 10, top: 5, bottom: 5 })
        .borderRadius(14)
        .backgroundColor(
          this.activeType === TransactionType.EXPENSE ? $r('app.color.expense_color') : $r('app.color.bg_input')
        )
        .onClick(() => {
          if (this.activeType !== TransactionType.EXPENSE) {
            this.isBillRankExpanded = false;
            this.getUIContext().animateTo({ duration: 180, curve: Curve.EaseOut }, () => {
              this.activeType = TransactionType.EXPENSE;
            });
            this.reloadActiveData();
          }
        })

      Text('收入')
        .fontSize(12)
        .minFontSize(10)
        .maxFontSize(12)
        .maxLines(1)
        .fontWeight(this.activeType === TransactionType.INCOME ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.activeType === TransactionType.INCOME ? Color.White : $r('app.color.text_secondary'))
        .padding({ left: 10, right: 10, top: 5, bottom: 5 })
        .borderRadius(14)
        .backgroundColor(
          this.activeType === TransactionType.INCOME ? $r('app.color.income_color') : $r('app.color.bg_input')
        )
        .onClick(() => {
          if (this.activeType !== TransactionType.INCOME) {
            this.isBillRankExpanded = false;
            this.getUIContext().animateTo({ duration: 180, curve: Curve.EaseOut }, () => {
              this.activeType = TransactionType.INCOME;
            });
            this.reloadActiveData();
          }
        })
    }
  }

  @Builder
  private buildComparisonMetricCard(isExpenseMetric: boolean) {
    Column({ space: 6 }) {
      Row() {
        Text(isExpenseMetric ? '总支出对比' : '总收入对比')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_secondary'))
        Text(
          isExpenseMetric
            ? this.formatDeltaBadge(
              this.comparison.expenseDiff,
              this.comparison.expenseDiffRatio,
              this.comparison.hasExpenseBase,
              this.comparison.currentExpense
            )
            : this.formatDeltaBadge(
              this.comparison.incomeDiff,
              this.comparison.incomeDiffRatio,
              this.comparison.hasIncomeBase,
              this.comparison.currentIncome
            )
        )
          .fontSize(10)
          .fontWeight(FontWeight.Bold)
          .fontColor(
            this.getDeltaTextColor(
              isExpenseMetric ? this.comparison.expenseDiff : this.comparison.incomeDiff,
              isExpenseMetric
            )
          )
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .borderRadius(8)
          .backgroundColor(
            this.getDeltaBgColor(
              isExpenseMetric ? this.comparison.expenseDiff : this.comparison.incomeDiff,
              isExpenseMetric
            )
          )
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .alignItems(VerticalAlign.Center)

      Text(
        FormatUtils.formatCurrency(
          isExpenseMetric ? this.comparison.currentExpense : this.comparison.currentIncome,
          this.currencySymbol,
          this.hideAmount
        )
      )
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')

      Text(
        `对比 ${FormatUtils.formatCurrency(
          isExpenseMetric ? this.comparison.compareExpense : this.comparison.compareIncome,
          this.currencySymbol,
          this.hideAmount
        )}`
      )
        .fontSize(11)
        .fontColor($r('app.color.text_tertiary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')

      Text(
        `差额 ${this.formatSignedCurrency(
          isExpenseMetric ? this.comparison.expenseDiff : this.comparison.incomeDiff
        )}`
      )
        .fontSize(11)
        .fontWeight(FontWeight.Medium)
        .fontColor(
          this.getDeltaTextColor(
            isExpenseMetric ? this.comparison.expenseDiff : this.comparison.incomeDiff,
            isExpenseMetric
          )
        )
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
    }
    .layoutWeight(1)
    .padding(12)
    .borderRadius(14)
    .backgroundColor($r('app.color.bg_card'))
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
        // 顶部标题与维度控制栏（显式 zIndex(10) 稳居滚动内容之上）
        Column({ space: 12 }) {
          Row({ space: 8 }) {
            Text('收支统计')
              .fontSize(20)
              .minFontSize(15)
              .maxFontSize(20)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))

            Row({ space: 6 }) {
              Row() {
                AppIcon({
                  icon: IconRegistry.UI_SHARE,
                  iconSize: 16,
                  tintColor: this.themePrimary
                })
              }
              .width(32)
              .height(32)
              .borderRadius(16)
              .backgroundColor(this.themePrimarySoft)
              .justifyContent(FlexAlign.Center)
              .alignItems(VerticalAlign.Center)
              .stateStyles({
                normal: this.normalControl,
                pressed: this.pressedPill
              })
              .animation({ duration: 110, curve: Curve.EaseOut })
              .onClick(() => this.openCurrentStatsShare())

              Row({ space: 2 }) {
                this.buildModePill('月度', VIEW_MODE_MONTH)
                this.buildModePill('年度', VIEW_MODE_YEAR)
                this.buildModePill('对比', VIEW_MODE_COMPARE)
              }
              .padding(3)
              .borderRadius(18)
              .backgroundColor($r('app.color.bg_input'))
            }
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .justifyContent(FlexAlign.SpaceBetween)
          .alignItems(VerticalAlign.Center)

          if (this.viewMode === VIEW_MODE_COMPARE) {
            // 对比模式子栏：月度对比 / 年度对比 + 支出 / 收入
            Row({ space: 6 }) {
              Row({ space: 4 }) {
                Text('月度对比')
                  .stateStyles({
                    normal: this.normalControl,
                    pressed: this.pressedPill
                  })
                  .animation({ duration: 110, curve: Curve.EaseOut })
                  .fontSize(12)
                  .minFontSize(10)
                  .maxFontSize(12)
                  .maxLines(1)
                  .fontWeight(!this.compareIsYearly ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(!this.compareIsYearly ? this.themePrimary : $r('app.color.text_secondary'))
                  .padding({ left: 9, right: 9, top: 5, bottom: 5 })
                  .borderRadius(12)
                  .backgroundColor(!this.compareIsYearly ? this.themePrimarySoft : $r('app.color.bg_input'))
                  .onClick(() => {
                    if (this.compareIsYearly) {
                      this.getUIContext().animateTo({ duration: 180, curve: Curve.EaseOut }, () => {
                        this.compareIsYearly = false;
                      });
                      this.reloadActiveData();
                    }
                  })

                Text('年度对比')
                  .stateStyles({
                    normal: this.normalControl,
                    pressed: this.pressedPill
                  })
                  .animation({ duration: 110, curve: Curve.EaseOut })
                  .fontSize(12)
                  .minFontSize(10)
                  .maxFontSize(12)
                  .maxLines(1)
                  .fontWeight(this.compareIsYearly ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.compareIsYearly ? this.themePrimary : $r('app.color.text_secondary'))
                  .padding({ left: 9, right: 9, top: 5, bottom: 5 })
                  .borderRadius(12)
                  .backgroundColor(this.compareIsYearly ? this.themePrimarySoft : $r('app.color.bg_input'))
                  .onClick(() => {
                    if (!this.compareIsYearly) {
                      this.getUIContext().animateTo({ duration: 180, curve: Curve.EaseOut }, () => {
                        this.compareIsYearly = true;
                      });
                      this.reloadActiveData();
                    }
                  })
              }
              .flexShrink(1)

              this.buildTypeToggle()
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            .alignItems(VerticalAlign.Center)
          } else {
            // 单周期栏：左右切换 + 宫格点选年月/年份 + 支出/收入（紧凑排布适配 360vp 窄屏）
            Row({ space: 6 }) {
              Row({ space: 3 }) {
                Text('‹')
                  .fontSize(20)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_secondary'))
                  .width(24)
                  .height(30)
                  .textAlign(TextAlign.Center)
                  .borderRadius(15)
                  .backgroundColor($r('app.color.bg_input'))
                  .stateStyles({
                    normal: this.normalControl,
                    pressed: this.pressedPill
                  })
                  .animation({ duration: 110, curve: Curve.EaseOut })
                  .onClick(() => this.shiftPeriod(-1))

                Row({ space: 2 }) {
                  Text(
                    this.viewMode === VIEW_MODE_YEAR
                      ? `${this.currentYear}年`
                      : `${this.currentYear}年${this.currentMonth}月`
                  )
                    .fontSize(12.5)
                    .minFontSize(10)
                    .maxFontSize(12.5)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .flexShrink(1)
                  Text('▾')
                    .fontSize(10)
                    .fontColor(this.themePrimary)
                }
                .height(30)
                .padding({ left: 6, right: 6 })
                .borderRadius(15)
                .backgroundColor($r('app.color.bg_input'))
                .alignItems(VerticalAlign.Center)
                .flexShrink(1)
                .stateStyles({
                  normal: this.normalControl,
                  pressed: this.pressedPill
                })
                .animation({ duration: 110, curve: Curve.EaseOut })
                .onClick(() => this.openPicker(PICKER_TARGET_SINGLE))

                Text('›')
                  .fontSize(20)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_secondary'))
                  .width(24)
                  .height(30)
                  .textAlign(TextAlign.Center)
                  .borderRadius(15)
                  .backgroundColor($r('app.color.bg_input'))
                  .stateStyles({
                    normal: this.normalControl,
                    pressed: this.pressedPill
                  })
                  .animation({ duration: 110, curve: Curve.EaseOut })
                  .onClick(() => this.shiftPeriod(1))

                if (!this.isCurrentPeriod()) {
                  Text(this.viewMode === VIEW_MODE_YEAR ? '今年' : '本月')
                    .fontSize(10.5)
                    .minFontSize(9.5)
                    .maxFontSize(10.5)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.themePrimary)
                    .maxLines(1)
                    .padding({ left: 6, right: 6, top: 5, bottom: 5 })
                    .borderRadius(12)
                    .backgroundColor(this.themePrimarySoft)
                    .stateStyles({
                      normal: this.normalControl,
                      pressed: this.pressedPill
                    })
                    .animation({ duration: 110, curve: Curve.EaseOut })
                    .onClick(() => this.jumpToCurrentPeriod())
                }
              }
              .layoutWeight(1)
              .alignItems(VerticalAlign.Center)

              this.buildTypeToggle()
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            .alignItems(VerticalAlign.Center)
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: this.topSafeVp + 12, bottom: 12 })
        .backgroundColor($r('app.color.bg_card'))
        .zIndex(10)

        Scroll() {
          if (this.viewMode === VIEW_MODE_COMPARE) {
            // ==================== 月度对比 / 年度对比主视图 ====================
            Column({ space: 14 }) {
              // 1. 两个账期点选卡片 + 快捷环比/同比预设
              Column({ space: 10 }) {
                Row({ space: 8 }) {
                  // 本期选择胶囊
                  Column({ space: 2 }) {
                    Text('本期')
                      .fontSize(10)
                      .fontColor(this.themePrimary)
                    Row({ space: 4 }) {
                      Text(
                        this.compareIsYearly
                          ? `${this.cmpYearOnlyA}年`
                          : `${this.cmpYearA}年${this.cmpMonthA}月`
                      )
                        .fontSize(14)
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.text_primary'))
                      Text('▾')
                        .fontSize(11)
                        .fontColor(this.themePrimary)
                    }
                  }
                  .layoutWeight(1)
                  .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                  .borderRadius(12)
                  .backgroundColor(this.themePrimarySoft)
                  .alignItems(HorizontalAlign.Center)
                  .onClick(() => this.openPicker(PICKER_TARGET_CMP_A))

                  // VS 交换按钮
                  Column({ space: 1 }) {
                    Text('VS')
                      .fontSize(10)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                    AppIcon({
                      icon: IconRegistry.UI_TRANSFER,
                      iconSize: 12,
                      tintColor: '#E4FFFFFF'
                    })
                  }
                  .width(38)
                  .height(38)
                  .borderRadius(19)
                  .backgroundColor(this.themePrimary)
                  .justifyContent(FlexAlign.Center)
                  .alignItems(HorizontalAlign.Center)
                  .onClick(() => this.swapComparePeriods())

                  // 对比期选择胶囊
                  Column({ space: 2 }) {
                    Text('对比期')
                      .fontSize(10)
                      .fontColor($r('app.color.text_secondary'))
                    Row({ space: 4 }) {
                      Text(
                        this.compareIsYearly
                          ? `${this.cmpYearOnlyB}年`
                          : `${this.cmpYearB}年${this.cmpMonthB}月`
                      )
                        .fontSize(14)
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.text_primary'))
                      Text('▾')
                        .fontSize(11)
                        .fontColor($r('app.color.text_secondary'))
                    }
                  }
                  .layoutWeight(1)
                  .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                  .borderRadius(12)
                  .backgroundColor($r('app.color.bg_input'))
                  .alignItems(HorizontalAlign.Center)
                  .onClick(() => this.openPicker(PICKER_TARGET_CMP_B))
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)

                // 快捷对比预设
                Row({ space: 8 }) {
                  if (this.compareIsYearly) {
                    Text('今年 vs 去年')
                      .fontSize(11)
                      .fontColor(this.themePrimary)
                      .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                      .borderRadius(10)
                      .backgroundColor($r('app.color.bg_input'))
                      .onClick(() => this.applyComparePreset('this_vs_last_year'))

                    Text('去年 vs 前年')
                      .fontSize(11)
                      .fontColor($r('app.color.text_secondary'))
                      .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                      .borderRadius(10)
                      .backgroundColor($r('app.color.bg_input'))
                      .onClick(() => this.applyComparePreset('last_vs_prev_year'))
                  } else {
                    Text('环比（本月 vs 上月）')
                      .fontSize(11)
                      .fontColor(this.themePrimary)
                      .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                      .borderRadius(10)
                      .backgroundColor($r('app.color.bg_input'))
                      .onClick(() => this.applyComparePreset('mom'))

                    Text('同比（较去年同月）')
                      .fontSize(11)
                      .fontColor($r('app.color.text_secondary'))
                      .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                      .borderRadius(10)
                      .backgroundColor($r('app.color.bg_input'))
                      .onClick(() => this.applyComparePreset('yoy_month'))
                  }
                }
                .width('100%')
              }
              .width('100%')
              .padding(14)
              .borderRadius(16)
              .backgroundColor($r('app.color.bg_card'))

              // 2. 支出 / 收入对比核心双卡 + 结余条
              Row({ space: 10 }) {
                this.buildComparisonMetricCard(true)
                this.buildComparisonMetricCard(false)
              }
              .width('100%')

              // 结余与笔数摘要条
              Row({ space: 8 }) {
                Column({ space: 2 }) {
                  Text('期间结余变化')
                    .fontSize(11)
                    .fontColor($r('app.color.text_secondary'))
                  Text(
                    `${FormatUtils.formatCurrency(this.comparison.currentBalance, this.currencySymbol, this.hideAmount)}` +
                    ` vs ${FormatUtils.formatCurrency(this.comparison.compareBalance, this.currencySymbol, this.hideAmount)}`
                  )
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Column({ space: 2 }) {
                  Text(
                    this.comparison.balanceDiff === 0
                      ? '结余持平'
                      : (this.comparison.balanceDiff > 0
                        ? `多结余 ${FormatUtils.formatCurrency(this.comparison.balanceDiff, this.currencySymbol, this.hideAmount)}`
                        : `少结余 ${FormatUtils.formatCurrency(Math.abs(this.comparison.balanceDiff), this.currencySymbol, this.hideAmount)}`)
                  )
                    .fontSize(12)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(
                      this.comparison.balanceDiff === 0
                        ? $r('app.color.text_tertiary')
                        : (this.comparison.balanceDiff > 0 ? $r('app.color.income_color') : $r('app.color.expense_color'))
                    )
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(`笔数 ${this.comparison.currentCount} vs ${this.comparison.compareCount}`)
                    .fontSize(10)
                    .fontColor($r('app.color.text_tertiary'))
                    .maxLines(1)
                }
                .constraintSize({ maxWidth: '52%' })
                .alignItems(HorizontalAlign.End)
              }
              .width('100%')
              .padding({ left: 14, right: 14, top: 10, bottom: 10 })
              .borderRadius(14)
              .backgroundColor($r('app.color.bg_card'))

              // 3. 双柱对比走势图卡片
              Column({ space: 10 }) {
                Row({ space: 8 }) {
                  Text(
                    this.compareIsYearly
                      ? `${this.activeType === TransactionType.EXPENSE ? '各月支出' : '各月收入'}对比`
                      : `${this.activeType === TransactionType.EXPENSE ? '分时段支出' : '分时段收入'}对比`
                  )
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                    .layoutWeight(1)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })

                  Row({ space: 8 }) {
                    Row({ space: 4 }) {
                      Circle()
                        .width(8)
                        .height(8)
                        .fill(this.activeType === TransactionType.EXPENSE ? '#F25C69' : '#12B896')
                      Text(this.comparison.currentLabel)
                        .fontSize(10)
                        .fontColor($r('app.color.text_secondary'))
                    }
                    Row({ space: 4 }) {
                      Circle()
                        .width(8)
                        .height(8)
                        .fill('#94A3B8')
                      Text(this.comparison.compareLabel)
                        .fontSize(10)
                        .fontColor($r('app.color.text_secondary'))
                    }
                  }
                }
                .width('100%')
                .justifyContent(FlexAlign.SpaceBetween)
                .alignItems(VerticalAlign.Center)

                ComparisonBarChartCanvas({
                  points: this.comparison.barPoints,
                  currentColor: this.activeType === TransactionType.EXPENSE ? '#F25C69' : '#12B896',
                  compareColor: '#94A3B8',
                  hideAmount: this.hideAmount
                })
              }
              .width('100%')
              .padding(16)
              .borderRadius(16)
              .backgroundColor($r('app.color.bg_card'))

              // 4. 分类增减对比排行卡片
              Column({ space: 12 }) {
                Row() {
                  Text(this.activeType === TransactionType.EXPENSE ? '分类支出增减对比' : '分类收入增减对比')
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                  Text(`共 ${this.comparison.categoryComparisons.length} 类`)
                    .fontSize(11)
                    .fontColor($r('app.color.text_tertiary'))
                }
                .width('100%')
                .justifyContent(FlexAlign.SpaceBetween)
                .alignItems(VerticalAlign.Center)

                if (this.comparison.categoryComparisons.length === 0) {
                  Column({ space: 8 }) {
                    Stack({ alignContent: Alignment.Center }) {
                      Circle()
                        .width(52)
                        .height(52)
                        .fill(this.themePrimarySoft)
                      AppIcon({
                        icon: IconRegistry.TAB_STATS_FILL,
                        iconSize: 26,
                        tintColor: this.themePrimary
                      })
                    }
                    Text('两个周期均暂无该类型账单记录')
                      .fontSize(13)
                      .fontColor($r('app.color.text_tertiary'))
                  }
                  .width('100%')
                  .padding({ top: 18, bottom: 18 })
                  .alignItems(HorizontalAlign.Center)
                } else {
                  ForEach(this.comparison.categoryComparisons, (item: CategoryComparisonItem) => {
                    Column({ space: 6 }) {
                      Row({ space: 8 }) {
                        Stack({ alignContent: Alignment.Center }) {
                          Circle()
                            .width(26)
                            .height(26)
                            .fill(item.categoryColor)
                            .opacity(0.16)
                          AppIcon({
                            icon: item.categoryIcon,
                            iconSize: 14,
                            tintColor: item.categoryColor
                          })
                        }
                        Text(item.categoryName)
                          .fontSize(14)
                          .fontWeight(FontWeight.Medium)
                          .fontColor($r('app.color.text_primary'))
                          .layoutWeight(1)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })

                        Text(this.formatSignedCurrency(item.diffAmount))
                          .fontSize(12)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(
                            this.getDeltaTextColor(item.diffAmount, this.activeType === TransactionType.EXPENSE)
                          )

                        Text(
                          this.formatDeltaBadge(
                            item.diffAmount,
                            item.diffRatio,
                            item.hasCompareBase,
                            item.currentAmount
                          )
                        )
                          .fontSize(10)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(
                            this.getDeltaTextColor(item.diffAmount, this.activeType === TransactionType.EXPENSE)
                          )
                          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                          .borderRadius(8)
                          .backgroundColor(
                            this.getDeltaBgColor(item.diffAmount, this.activeType === TransactionType.EXPENSE)
                          )
                      }
                      .width('100%')
                      .alignItems(VerticalAlign.Center)

                      // 本期条
                      Row({ space: 8 }) {
                        Text(this.comparison.currentLabel)
                          .fontSize(10)
                          .fontColor($r('app.color.text_secondary'))
                          .width(64)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                        Progress({
                          value: item.currentAmount > 0
                            ? Math.max(3, Math.round((item.currentAmount / this.getMaxCategoryCompareAmount()) * 100))
                            : 0,
                          total: 100,
                          type: ProgressType.Linear
                        })
                          .layoutWeight(1)
                          .height(6)
                          .color(item.categoryColor)
                          .backgroundColor($r('app.color.bg_input'))
                        Text(FormatUtils.formatCurrency(item.currentAmount, this.currencySymbol, this.hideAmount))
                          .fontSize(11)
                          .fontWeight(FontWeight.Bold)
                          .fontColor($r('app.color.text_primary'))
                          .width(74)
                          .textAlign(TextAlign.End)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }
                      .width('100%')
                      .alignItems(VerticalAlign.Center)

                      // 对比期条
                      Row({ space: 8 }) {
                        Text(this.comparison.compareLabel)
                          .fontSize(10)
                          .fontColor($r('app.color.text_tertiary'))
                          .width(64)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                        Progress({
                          value: item.compareAmount > 0
                            ? Math.max(3, Math.round((item.compareAmount / this.getMaxCategoryCompareAmount()) * 100))
                            : 0,
                          total: 100,
                          type: ProgressType.Linear
                        })
                          .layoutWeight(1)
                          .height(6)
                          .color('#94A3B8')
                          .backgroundColor($r('app.color.bg_input'))
                        Text(FormatUtils.formatCurrency(item.compareAmount, this.currencySymbol, this.hideAmount))
                          .fontSize(11)
                          .fontColor($r('app.color.text_secondary'))
                          .width(74)
                          .textAlign(TextAlign.End)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }
                      .width('100%')
                      .alignItems(VerticalAlign.Center)
                    }
                    .padding({ top: 6, bottom: 6 })
                    .onClick(() => this.openCompareCategoryDetail(item))
                  }, (item: CategoryComparisonItem) =>
                    `cmp_cat_${item.categoryId}_${item.currentAmount}_${item.compareAmount}_${item.diffAmount}_` +
                    `${item.currentCount}_${item.compareCount}_${item.hasCompareBase}_${item.diffRatio.toFixed(4)}_` +
                    `${item.categoryName}_${item.categoryIcon}_${item.categoryColor}_${this.activeType}_` +
                    `${this.getMaxCategoryCompareAmount()}_${this.comparison.currentLabel}_${this.comparison.compareLabel}_` +
                    `${this.hideAmount}_${this.currencySymbol}`
                  )
                }
              }
              .width('100%')
              .padding(16)
              .borderRadius(16)
              .backgroundColor($r('app.color.bg_card'))
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 14, bottom: 24 })
          } else {
            // ==================== 单周期月度 / 年度统计主视图 ====================
            Column({ space: 14 }) {
              // 核心指标三联卡片
              Row({ space: 10 }) {
                Column({ space: 4 }) {
                  Text(this.activeType === TransactionType.EXPENSE ? '累计支出' : '累计收入')
                    .fontSize(11)
                    .fontColor($r('app.color.text_secondary'))
                  Text(FormatUtils.formatCurrency(this.stats.activeTotal, this.currencySymbol, this.hideAmount))
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(
                      this.activeType === TransactionType.EXPENSE
                        ? $r('app.color.expense_color')
                        : $r('app.color.income_color')
                    )
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(`共 ${this.stats.transactionCount} 笔`)
                    .fontSize(10)
                    .fontColor($r('app.color.text_tertiary'))
                }
                .layoutWeight(1)
                .padding(12)
                .borderRadius(14)
                .backgroundColor($r('app.color.bg_card'))
                .alignItems(HorizontalAlign.Start)

                Column({ space: 4 }) {
                  Text(this.viewMode === VIEW_MODE_YEAR ? '月均金额' : '日均金额')
                    .fontSize(11)
                    .fontColor($r('app.color.text_secondary'))
                  Text(FormatUtils.formatCurrency(this.stats.averageAmount, this.currencySymbol, this.hideAmount))
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(
                    this.hideAmount
                      ? '单笔最高 ****'
                      : `单笔最高 ${this.currencySymbol}${FormatUtils.formatCompact(this.stats.maxSingleAmount)}`
                  )
                    .fontSize(10)
                    .fontColor($r('app.color.text_tertiary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .layoutWeight(1)
                .padding(12)
                .borderRadius(14)
                .backgroundColor($r('app.color.bg_card'))
                .alignItems(HorizontalAlign.Start)

                Column({ space: 4 }) {
                  Text('期间结余')
                    .fontSize(11)
                    .fontColor($r('app.color.text_secondary'))
                  Text(FormatUtils.formatCurrency(this.stats.balance, this.currencySymbol, this.hideAmount))
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.stats.balance >= 0 ? $r('app.color.income_color') : $r('app.color.expense_color'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(this.stats.balance >= 0 ? '收支健康' : '入不敷出')
                    .fontSize(10)
                    .fontColor($r('app.color.text_tertiary'))
                }
                .layoutWeight(1)
                .padding(12)
                .borderRadius(14)
                .backgroundColor($r('app.color.bg_card'))
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')

              // 一键直达当前账期对比条
              Row({ space: 8 }) {
                Row({ space: 6 }) {
                  AppIcon({
                    icon: IconRegistry.UI_TRANSFER,
                    iconSize: 15,
                    tintColor: this.themePrimary
                  })
                  Text(
                    this.viewMode === VIEW_MODE_YEAR
                      ? `将 ${this.currentYear}年 与 ${Math.max(2010, this.currentYear - 1)}年 做年度对比`
                      : `将 ${this.currentYear}年${this.currentMonth}月 与上月做月度对比`
                  )
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_primary'))
                    .layoutWeight(1)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .layoutWeight(1)
                .alignItems(VerticalAlign.Center)

                Text('去对比 ›')
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.themePrimary)
              }
              .width('100%')
              .justifyContent(FlexAlign.SpaceBetween)
              .alignItems(VerticalAlign.Center)
              .padding({ left: 14, right: 14, top: 10, bottom: 10 })
              .borderRadius(14)
              .backgroundColor($r('app.color.bg_card'))
              .onClick(() => this.enterCompareFromCurrent(this.viewMode === VIEW_MODE_YEAR))

              // 分类占比环形图卡片
              Column({ space: 12 }) {
                Text(this.activeType === TransactionType.EXPENSE ? '支出分类构成' : '收入来源构成')
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .width('100%')

                Row({ space: 12 }) {
                  DonutChartCanvas({
                    items: this.stats.categoryStats,
                    totalAmount: this.stats.activeTotal,
                    centerTitle: this.activeType === TransactionType.EXPENSE ? '总支出' : '总收入',
                    currencySymbol: this.currencySymbol,
                    hideAmount: this.hideAmount
                  })

                  Column({ space: 10 }) {
                    if (this.stats.categoryStats.length === 0) {
                      Text('当前周期暂无统计数据')
                        .fontSize(13)
                        .fontColor($r('app.color.text_tertiary'))
                    } else {
                      ForEach(this.getTopLegendItems(), (cat: CategoryStatItem) => {
                        Row({ space: 6 }) {
                          Circle().width(9).height(9).fill(cat.categoryColor)
                          Text(cat.categoryName)
                            .fontSize(12)
                            .fontColor($r('app.color.text_primary'))
                            .layoutWeight(1)
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                          Text(FormatUtils.formatPercent(cat.ratio))
                            .fontSize(12)
                            .fontWeight(FontWeight.Medium)
                            .fontColor($r('app.color.text_secondary'))
                        }
                        .width('100%')
                        .alignItems(VerticalAlign.Center)
                        .onClick(() => this.openCategoryDetail(cat))
                      }, (cat: CategoryStatItem) =>
                        `leg_${this.activeType}_${cat.categoryId}_${cat.totalAmount}_${cat.count}_${cat.ratio.toFixed(4)}_${cat.categoryName}_${cat.categoryColor}`
                      )
                    }
                  }
                  .layoutWeight(1)
                  .justifyContent(FlexAlign.Center)
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
              }
              .width('100%')
              .padding(16)
              .borderRadius(16)
              .backgroundColor($r('app.color.bg_card'))

              // 趋势柱状图卡片
              Column({ space: 10 }) {
                Row() {
                  Text(this.viewMode === VIEW_MODE_YEAR ? '月度收支走势' : '每日收支走势')
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                  Text('峰值高亮标注')
                    .fontSize(11)
                    .fontColor($r('app.color.text_tertiary'))
                }
                .width('100%')
                .justifyContent(FlexAlign.SpaceBetween)

                TrendBarChartCanvas({
                  points: this.stats.trendPoints,
                  barColor: this.activeType === TransactionType.EXPENSE ? this.themePrimary : '#3B9EFF',
                  highlightColor: this.activeType === TransactionType.EXPENSE ? '#F25C69' : '#10B981',
                  hideAmount: this.hideAmount
                })
              }
              .width('100%')
              .padding(16)
              .borderRadius(16)
              .backgroundColor($r('app.color.bg_card'))

              // 分时段收支列表卡片（月度：每日收入/支出/余额；年度：每月收入/支出/剩余）
              Column({ space: 10 }) {
                Row({ space: 8 }) {
                  Row({ space: 6 }) {
                    Text(this.viewMode === VIEW_MODE_YEAR ? '月度收支列表' : '每日收支列表')
                      .fontSize(15)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                      .maxLines(1)
                    Text(
                      this.viewMode === VIEW_MODE_YEAR
                        ? `${this.getActiveBreakdownCount()}月有账 · ${this.currencySymbol}`
                        : `${this.getActiveBreakdownCount()}天有账 · ${this.currencySymbol}`
                    )
                      .fontSize(10)
                      .fontColor(this.themePrimary)
                      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                      .borderRadius(8)
                      .backgroundColor(this.themePrimarySoft)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .flexShrink(1)
                  }
                  .layoutWeight(1)
                  .alignItems(VerticalAlign.Center)

                  Text(
                    this.viewMode === VIEW_MODE_YEAR
                      ? (this.hideEmptyMonthsInYear ? '全年12月' : '仅看有账单')
                      : (this.showEmptyDaysInMonth ? '仅看有账单' : '全部日期')
                  )
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.themePrimary)
                    .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                    .borderRadius(10)
                    .backgroundColor(this.themePrimarySoft)
                    .onClick(() => {
                      if (this.viewMode === VIEW_MODE_YEAR) {
                        this.hideEmptyMonthsInYear = !this.hideEmptyMonthsInYear;
                      } else {
                        this.showEmptyDaysInMonth = !this.showEmptyDaysInMonth;
                      }
                    })
                }
                .width('100%')
                .justifyContent(FlexAlign.SpaceBetween)
                .alignItems(VerticalAlign.Center)

                // 表头行：日期/月份 | 收入 | 支出 | 余额/剩余
                Row({ space: 4 }) {
                  Text(this.viewMode === VIEW_MODE_YEAR ? '月份' : '日期')
                    .width(66)
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_secondary'))
                  Text('收入')
                    .layoutWeight(1)
                    .textAlign(TextAlign.End)
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_secondary'))
                  Text('支出')
                    .layoutWeight(1)
                    .textAlign(TextAlign.End)
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_secondary'))
                  Text(this.viewMode === VIEW_MODE_YEAR ? '剩余' : '余额')
                    .layoutWeight(1)
                    .textAlign(TextAlign.End)
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_secondary'))
                }
                .width('100%')
                .padding({ left: 8, right: 8, top: 6, bottom: 6 })
                .borderRadius(8)
                .backgroundColor($r('app.color.bg_input'))

                if (this.getVisibleBreakdownRows().length === 0) {
                  Column({ space: 6 }) {
                    Text(this.viewMode === VIEW_MODE_YEAR ? '本年暂无收支记录' : '本月暂无收支记录')
                      .fontSize(13)
                      .fontColor($r('app.color.text_tertiary'))
                  }
                  .width('100%')
                  .padding({ top: 14, bottom: 14 })
                  .alignItems(HorizontalAlign.Center)
                } else {
                  Column({ space: 0 }) {
                    ForEach(this.getVisibleBreakdownRows(), (row: PeriodBreakdownItem, rowIdx: number) => {
                      Column() {
                        if (rowIdx > 0) {
                          Divider().color($r('app.color.divider')).strokeWidth(0.5)
                        }
                        Row({ space: 4 }) {
                          Column({ space: 1 }) {
                            Row({ space: 3 }) {
                              Text(row.label)
                                .fontSize(12)
                                .fontWeight(row.count > 0 ? FontWeight.Medium : FontWeight.Normal)
                                .fontColor(
                                  row.count > 0 ? $r('app.color.text_primary') : $r('app.color.text_tertiary')
                                )
                                .maxLines(1)
                              if (this.viewMode === VIEW_MODE_YEAR) {
                                Text('›')
                                  .fontSize(12)
                                  .fontColor($r('app.color.text_tertiary'))
                              }
                            }
                            if (row.subLabel.length > 0) {
                              Text(row.subLabel)
                                .fontSize(9.5)
                                .fontColor($r('app.color.text_tertiary'))
                                .maxLines(1)
                            }
                          }
                          .width(66)
                          .alignItems(HorizontalAlign.Start)

                          Text(this.formatBreakdownCellAmount(row.income))
                            .layoutWeight(1)
                            .textAlign(TextAlign.End)
                            .fontSize(11.5)
                            .fontWeight(row.income > 0 ? FontWeight.Medium : FontWeight.Normal)
                            .fontColor(row.income > 0 ? $r('app.color.income_color') : $r('app.color.text_tertiary'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })

                          Text(this.formatBreakdownCellAmount(row.expense))
                            .layoutWeight(1)
                            .textAlign(TextAlign.End)
                            .fontSize(11.5)
                            .fontWeight(row.expense > 0 ? FontWeight.Medium : FontWeight.Normal)
                            .fontColor(row.expense > 0 ? $r('app.color.expense_color') : $r('app.color.text_tertiary'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })

                          Text(this.formatBreakdownCellAmount(row.balance))
                            .layoutWeight(1)
                            .textAlign(TextAlign.End)
                            .fontSize(11.5)
                            .fontWeight(row.balance !== 0 ? FontWeight.Bold : FontWeight.Normal)
                            .fontColor(
                              row.balance > 0
                                ? this.themePrimary
                                : (row.balance < 0 ? $r('app.color.expense_color') : $r('app.color.text_tertiary'))
                            )
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                        }
                        .width('100%')
                        .padding({ left: 8, right: 8, top: 8, bottom: 8 })
                        .alignItems(VerticalAlign.Center)
                        .onClick(() => {
                          if (this.viewMode === VIEW_MODE_YEAR) {
                            this.jumpToMonthFromYearlyRow(row.periodIndex);
                          }
                        })
                      }
                      .width('100%')
                    }, (row: PeriodBreakdownItem, rowIdx: number) =>
                      `bd_${this.viewMode}_${rowIdx === 0}_${row.key}_${row.label}_${row.subLabel}_${row.income}_${row.expense}_${row.balance}_${row.count}_` +
                      `${this.hideAmount}_${this.currencySymbol}_${this.themePrimary}`
                    )
                  }
                  .width('100%')

                  // 合计尾行
                  Row({ space: 4 }) {
                    Text(this.viewMode === VIEW_MODE_YEAR ? '年度合计' : '月度合计')
                      .width(66)
                      .fontSize(12)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                    Text(this.formatBreakdownCellAmount(this.stats.totalIncome))
                      .layoutWeight(1)
                      .textAlign(TextAlign.End)
                      .fontSize(11.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.stats.totalIncome > 0 ? $r('app.color.income_color') : $r('app.color.text_tertiary'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(this.formatBreakdownCellAmount(this.stats.totalExpense))
                      .layoutWeight(1)
                      .textAlign(TextAlign.End)
                      .fontSize(11.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.stats.totalExpense > 0 ? $r('app.color.expense_color') : $r('app.color.text_tertiary'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(this.formatBreakdownCellAmount(this.stats.balance))
                      .layoutWeight(1)
                      .textAlign(TextAlign.End)
                      .fontSize(11.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(
                        this.stats.balance > 0
                          ? this.themePrimary
                          : (this.stats.balance < 0 ? $r('app.color.expense_color') : $r('app.color.text_tertiary'))
                      )
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .width('100%')
                  .padding({ left: 8, right: 8, top: 8, bottom: 8 })
                  .borderRadius(10)
                  .backgroundColor(this.themePrimarySoft)
                  .alignItems(VerticalAlign.Center)
                }
              }
              .width('100%')
              .padding(14)
              .borderRadius(16)
              .backgroundColor($r('app.color.bg_card'))

              // 分类排行明细卡片
              Column({ space: 12 }) {
                Row() {
                  Text(this.activeType === TransactionType.EXPENSE ? '支出分类排行' : '收入分类排行')
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                  if (this.stats.categoryStats.length > 0) {
                    Text('点击下钻查看明细 ›')
                      .fontSize(11)
                      .fontColor($r('app.color.text_tertiary'))
                  }
                }
                .width('100%')
                .justifyContent(FlexAlign.SpaceBetween)
                .alignItems(VerticalAlign.Center)

                if (this.stats.categoryStats.length === 0) {
                  Column({ space: 8 }) {
                    Stack({ alignContent: Alignment.Center }) {
                      Circle()
                        .width(56)
                        .height(56)
                        .fill(this.themePrimarySoft)
                      AppIcon({
                        icon: IconRegistry.TAB_STATS_FILL,
                        iconSize: 28,
                        tintColor: this.themePrimary
                      })
                    }
                    Text('记上一笔后，这里会自动生成分类排行')
                      .fontSize(13)
                      .fontColor($r('app.color.text_tertiary'))
                  }
                  .width('100%')
                  .padding({ top: 18, bottom: 18 })
                  .alignItems(HorizontalAlign.Center)
                } else {
                  ForEach(this.stats.categoryStats, (cat: CategoryStatItem) => {
                    Column({ space: 6 }) {
                      Row({ space: 10 }) {
                        Stack({ alignContent: Alignment.Center }) {
                          Circle()
                            .width(34)
                            .height(34)
                            .fill(cat.categoryColor)
                            .opacity(0.16)
                          AppIcon({
                            icon: cat.categoryIcon,
                            iconSize: 18,
                            tintColor: cat.categoryColor
                          })
                        }

                        Column({ space: 2 }) {
                          Row() {
                            Text(cat.categoryName)
                              .fontSize(14)
                              .fontWeight(FontWeight.Medium)
                              .fontColor($r('app.color.text_primary'))
                              .maxLines(1)
                              .textOverflow({ overflow: TextOverflow.Ellipsis })
                              .flexShrink(1)
                            Text(`  ${cat.count} 笔 · ${FormatUtils.formatPercent(cat.ratio)}`)
                              .fontSize(11)
                              .fontColor($r('app.color.text_tertiary'))
                              .maxLines(1)
                          }
                          .width('100%')
                          .alignItems(VerticalAlign.Center)

                          Progress({
                            value: Math.max(2, Math.round(cat.ratio * 100)),
                            total: 100,
                            type: ProgressType.Linear
                          })
                            .width('100%')
                            .height(5)
                            .color(cat.categoryColor)
                            .backgroundColor($r('app.color.divider'))
                        }
                        .layoutWeight(1)
                        .alignItems(HorizontalAlign.Start)

                        Row({ space: 4 }) {
                          Text(FormatUtils.formatCurrency(cat.totalAmount, this.currencySymbol, this.hideAmount))
                            .fontSize(14)
                            .fontWeight(FontWeight.Bold)
                            .fontColor($r('app.color.text_primary'))
                            .maxLines(1)
                          Text('›')
                            .fontSize(16)
                            .fontColor($r('app.color.text_tertiary'))
                        }
                        .flexShrink(0)
                      }
                      .width('100%')
                      .alignItems(VerticalAlign.Center)
                    }
                    .padding({ top: 4, bottom: 4 })
                    .onClick(() => this.openCategoryDetail(cat))
                  }, (cat: CategoryStatItem) =>
                    `rank_${this.activeType}_${cat.categoryId}_${cat.totalAmount}_${cat.ratio.toFixed(4)}_${cat.count}_` +
                    `${cat.categoryName}_${cat.categoryIcon}_${cat.categoryColor}_${this.hideAmount}_${this.currencySymbol}`
                  )
                }
              }
              .width('100%')
              .padding(16)
              .borderRadius(16)
              .backgroundColor($r('app.color.bg_card'))

              // 单笔明细排行板块（按单笔金额从高到低展示，支持点击查看/编辑详情及展开全部）
              Column({ space: 10 }) {
                Row({ space: 8 }) {
                  Text(this.activeType === TransactionType.EXPENSE ? '支出明细排行' : '收入明细排行')
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                    .maxLines(1)
                  if (this.stats.topTransactions.length > 0) {
                    Text(`共 ${this.stats.transactionCount} 笔 · 点击查看 ›`)
                      .fontSize(11)
                      .fontColor($r('app.color.text_tertiary'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .flexShrink(1)
                  }
                }
                .width('100%')
                .justifyContent(FlexAlign.SpaceBetween)
                .alignItems(VerticalAlign.Center)

                if (this.stats.topTransactions.length === 0) {
                  Column({ space: 6 }) {
                    Text('当前周期暂无单笔明细排行')
                      .fontSize(13)
                      .fontColor($r('app.color.text_tertiary'))
                  }
                  .width('100%')
                  .padding({ top: 14, bottom: 14 })
                  .alignItems(HorizontalAlign.Center)
                } else {
                  Column({ space: 0 }) {
                    ForEach(this.getVisibleTopTransactions(), (tx: TransactionItem, idx: number) => {
                      Column() {
                        if (idx > 0) {
                          Divider().color($r('app.color.divider')).strokeWidth(0.5)
                        }
                        Row({ space: 8 }) {
                          Text(`${idx + 1}`)
                            .width(22)
                            .height(22)
                            .borderRadius(11)
                            .textAlign(TextAlign.Center)
                            .fontSize(11)
                            .fontWeight(FontWeight.Bold)
                            .fontColor(this.getRankBadgeColor(idx))
                            .backgroundColor(this.getRankBadgeBg(idx))

                          Stack({ alignContent: Alignment.Center }) {
                            Circle()
                              .width(32)
                              .height(32)
                              .fill(tx.categoryColor)
                              .opacity(0.16)
                            AppIcon({
                              icon: tx.categoryIcon,
                              iconSize: 16,
                              tintColor: tx.categoryColor
                            })
                          }

                          Column({ space: 2 }) {
                            Text(tx.note.trim().length > 0 ? `${tx.categoryName} · ${tx.note.trim()}` : tx.categoryName)
                              .fontSize(13.5)
                              .fontWeight(FontWeight.Medium)
                              .fontColor($r('app.color.text_primary'))
                              .maxLines(1)
                              .textOverflow({ overflow: TextOverflow.Ellipsis })
                            Text(`${DateUtils.formatFullDateTime(tx.occurredAt)} · ${tx.accountName}`)
                              .fontSize(11)
                              .fontColor($r('app.color.text_tertiary'))
                              .maxLines(1)
                              .textOverflow({ overflow: TextOverflow.Ellipsis })
                          }
                          .layoutWeight(1)
                          .alignItems(HorizontalAlign.Start)

                          Column({ space: 1 }) {
                            Text(
                              `${this.activeType === TransactionType.EXPENSE ? '-' : '+'}` +
                              `${FormatUtils.formatCurrency(tx.amount, this.currencySymbol, this.hideAmount)}`
                            )
                              .fontSize(14)
                              .fontWeight(FontWeight.Bold)
                              .fontColor(
                                this.activeType === TransactionType.EXPENSE
                                  ? $r('app.color.expense_color')
                                  : $r('app.color.income_color')
                              )
                              .maxLines(1)
                            Text(
                              FormatUtils.formatPercent(
                                this.stats.activeTotal > 0 ? tx.amount / this.stats.activeTotal : 0
                              )
                            )
                              .fontSize(10)
                              .fontColor($r('app.color.text_tertiary'))
                              .maxLines(1)
                          }
                          .alignItems(HorizontalAlign.End)
                        }
                        .width('100%')
                        .padding({ top: 9, bottom: 9 })
                        .alignItems(VerticalAlign.Center)
                        .onClick(() => this.openBillDetail(tx))
                      }
                      .width('100%')
                    }, (tx: TransactionItem, idx: number) =>
                      `top_tx_${this.activeType}_${idx}_${tx.id}_${tx.updatedAt}_${tx.amount}_${tx.categoryName}_${tx.categoryIcon}_` +
                      `${tx.categoryColor}_${tx.accountName}_${tx.note}_${tx.occurredAt}_${this.stats.activeTotal}_` +
                      `${this.hideAmount}_${this.currencySymbol}_${this.themePrimary}`
                    )
                  }
                  .width('100%')

                  if (this.stats.topTransactions.length > 5) {
                    Row({ space: 4 }) {
                      Text(
                        this.isBillRankExpanded
                          ? '收起至前 5 笔'
                          : `展开更多（查看前 ${this.stats.topTransactions.length} 笔）`
                      )
                        .fontSize(12)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.themePrimary)
                      AppIcon({
                        icon: IconRegistry.UI_ARROW_DOWN,
                        iconSize: 13,
                        tintColor: this.themePrimary
                      })
                        .rotate({ angle: this.isBillRankExpanded ? 180 : 0 })
                    }
                    .width('100%')
                    .height(34)
                    .borderRadius(10)
                    .backgroundColor(this.themePrimarySoft)
                    .justifyContent(FlexAlign.Center)
                    .alignItems(VerticalAlign.Center)
                    .onClick(() => {
                      this.getUIContext().animateTo({ duration: 200, curve: Curve.EaseOut }, () => {
                        this.isBillRankExpanded = !this.isBillRankExpanded;
                      });
                    })
                  }
                }
              }
              .width('100%')
              .padding(16)
              .borderRadius(16)
              .backgroundColor($r('app.color.bg_card'))
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 14, bottom: 24 })
          }
        }
        .layoutWeight(1)
        .align(Alignment.TopStart)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_page'))
      .zIndex(1)
      .bindSheet($$this.showCategoryDetailSheet, this.buildCategoryDetailSheetContent(), {
        height: SheetSize.LARGE,
        showClose: false,
        dragBar: true,
        backgroundColor: $r('app.color.bg_card')
      })

      // 宫格点选年月 / 年份选择器弹层（非滚轮，一键点选直达）
      if (this.showPickerModal) {
        PeriodGridPickerModal({
          isYearOnly: this.isPickerYearOnly(),
          initialYear: this.getPickerInitialYear(),
          initialMonth: this.getPickerInitialMonth(),
          title: this.getPickerTitle(),
          onSelect: (pickedYear: number, pickedMonth: number) => {
            this.handlePickerSelected(pickedYear, pickedMonth);
          },
          onCancel: () => {
            this.showPickerModal = false;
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
    .bindSheet($$this.showBillDetailSheet, this.buildBillDetailSheetContent(), {
      height: SheetSize.MEDIUM,
      showClose: false,
      dragBar: true,
      backgroundColor: $r('app.color.bg_card')
    })
  }
}
