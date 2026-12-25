import { AppConstants } from '../common/constants/AppConstants';
import { DateUtils } from '../common/utils/DateUtils';
import { FormatUtils } from '../common/utils/FormatUtils';
import { IconRegistry } from '../common/utils/IconRegistry';
import { LedgerRepository } from '../data/LedgerRepository';
import { AccountItem } from '../model/AccountModel';
import { CategoryItem } from '../model/CategoryModel';
import {
  calculateEqualPrincipal,
  EqualPrincipalCalcResult,
  getFrequencyLabel,
  RecurringAmountMode,
  RecurringFrequency,
  RecurringRuleItem
} from '../model/RecurringModel';
import { TransactionType } from '../model/TransactionModel';
import { AppIcon } from './AppIcon';

const MONTHLY_DAY_ROWS: number[][] = [
  [1, 2, 3, 4, 5, 6, 7],
  [8, 9, 10, 11, 12, 13, 14],
  [15, 16, 17, 18, 19, 20, 21],
  [22, 23, 24, 25, 26, 27, 28]
];

const WEEKLY_LABELS: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];

/**
 * 周期固定账单管理半模态页（支持房租/工资/订阅固定金额及等额本金还贷逐期递减自动记账）
 */
@Component
export struct RecurringManageSheet {
  @Prop initialShowCreateForm: boolean = false;
  @Prop initialEditRuleId: number = 0;
  onDismiss: () => void = () => {};

  @StorageProp(AppConstants.KEY_DATA_VERSION) @Watch('onDataChange') dataVersion: number = 0;
  @StorageProp(AppConstants.KEY_CURRENCY_SYMBOL) currencySymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;
  @StorageProp(AppConstants.KEY_HIDE_AMOUNT) hideAmount: boolean = false;
  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';

  @State rules: RecurringRuleItem[] = [];
  @State showCreateForm: boolean = false;
  @State editingRule: RecurringRuleItem | null = null;
  @State isSaving: boolean = false;
  @State isLoaded: boolean = false;

  // 新建 / 编辑规则表单状态
  @State titleInput: string = '';
  @State amountInput: string = '';
  @State amountMode: RecurringAmountMode = RecurringAmountMode.FIXED;
  @State amountStepInput: string = '';
  @State remainingCountInput: string = '';
  @State showLoanCalc: boolean = false;
  @State loanPrincipalInput: string = '';
  @State loanAnnualRateInput: string = '';
  @State loanMonthsInput: string = '';
  @State noteInput: string = '';
  @State selectedType: TransactionType = TransactionType.EXPENSE;
  @State selectedFrequency: RecurringFrequency = RecurringFrequency.MONTHLY;
  @State selectedDayOfPeriod: number = 1;
  @State selectedCategoryId: number = 0;
  @State selectedAccountId: number = 0;
  @State expenseCategories: CategoryItem[] = [];
  @State incomeCategories: CategoryItem[] = [];
  @State accounts: AccountItem[] = [];

  private repo: LedgerRepository = LedgerRepository.getInstance();
  private loadSeq: number = 0;
  private handledInitialEdit: boolean = false;
  private isDisposed: boolean = false;
  private togglingRuleId: number = 0;
  private deletingRuleId: number = 0;

  aboutToAppear(): void {
    this.isDisposed = false;
    if (this.initialShowCreateForm && this.initialEditRuleId <= 0) {
      this.showCreateForm = true;
    }
    this.loadData();
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
  }

  onDataChange(): void {
    this.loadData();
  }

  private async loadData(): Promise<void> {
    const seq: number = ++this.loadSeq;
    try {
      const nextRules: RecurringRuleItem[] = await this.repo.getRecurringRules();
      const nextExpCats: CategoryItem[] = await this.repo.getCategoriesByType(TransactionType.EXPENSE);
      const nextIncCats: CategoryItem[] = await this.repo.getCategoriesByType(TransactionType.INCOME);
      const nextAccounts: AccountItem[] = await this.repo.getAccounts();
      if (seq !== this.loadSeq || this.isDisposed) {
        return;
      }
      this.rules = nextRules;
      this.expenseCategories = nextExpCats;
      this.incomeCategories = nextIncCats;
      this.accounts = nextAccounts;
      this.isLoaded = true;
      if (!this.handledInitialEdit && this.initialEditRuleId > 0) {
        this.handledInitialEdit = true;
        for (let i: number = 0; i < nextRules.length; i++) {
          if (nextRules[i].id === this.initialEditRuleId) {
            this.startEditRule(nextRules[i]);
            return;
          }
        }
      }
      this.ensureFormDefaults();
    } catch (_err) {
      if (seq === this.loadSeq && !this.isDisposed) {
        this.isLoaded = true;
      }
    }
  }

  private getActiveCategories(): CategoryItem[] {
    return this.selectedType === TransactionType.INCOME ? this.incomeCategories : this.expenseCategories;
  }

  private getCategoryGridRows(): CategoryItem[][] {
    const cats: CategoryItem[] = this.getActiveCategories();
    const cols: number = 3;
    const rows: CategoryItem[][] = [];
    for (let i: number = 0; i < cats.length; i += cols) {
      const row: CategoryItem[] = [];
      for (let j: number = 0; j < cols && (i + j) < cats.length; j++) {
        row.push(cats[i + j]);
      }
      rows.push(row);
    }
    return rows;
  }

  private getAccountGridRows(): AccountItem[][] {
    const cols: number = 3;
    const rows: AccountItem[][] = [];
    for (let i: number = 0; i < this.accounts.length; i += cols) {
      const row: AccountItem[] = [];
      for (let j: number = 0; j < cols && (i + j) < this.accounts.length; j++) {
        row.push(this.accounts[i + j]);
      }
      rows.push(row);
    }
    return rows;
  }

  private getTrailingSpacerIndices(rowLen: number, cols: number): number[] {
    const res: number[] = [];
    for (let i: number = rowLen; i < cols; i++) {
      res.push(i);
    }
    return res;
  }

  private buildCategoryRowKey(row: CategoryItem[], rowIdx: number): string {
    let key: string = `rc_crow_${this.selectedType}_${rowIdx}_${this.selectedCategoryId}`;
    for (let i: number = 0; i < row.length; i++) {
      key += `|${row[i].id}:${row[i].name}:${row[i].icon}:${row[i].color}`;
    }
    return key;
  }

  private buildAccountRowKey(row: AccountItem[], rowIdx: number): string {
    let key: string = `rc_arow_${rowIdx}_${this.selectedAccountId}_${this.themePrimary}`;
    for (let i: number = 0; i < row.length; i++) {
      key += `|${row[i].id}:${row[i].name}:${row[i].icon}:${row[i].color}`;
    }
    return key;
  }

  private ensureFormDefaults(): void {
    const cats: CategoryItem[] = this.getActiveCategories();
    let catFound: boolean = false;
    for (let i: number = 0; i < cats.length; i++) {
      if (cats[i].id === this.selectedCategoryId) {
        catFound = true;
        break;
      }
    }
    if (!catFound && cats.length > 0) {
      this.selectedCategoryId = cats[0].id;
    }

    let accFound: boolean = false;
    for (let i: number = 0; i < this.accounts.length; i++) {
      if (this.accounts[i].id === this.selectedAccountId) {
        accFound = true;
        break;
      }
    }
    if (!accFound && this.accounts.length > 0) {
      this.selectedAccountId = this.accounts[0].id;
    }
  }

  private getSelectedFrequencySummary(): string {
    if (this.selectedFrequency === RecurringFrequency.MONTHLY) {
      return `每月 ${this.selectedDayOfPeriod} 日`;
    }
    if (this.selectedFrequency === RecurringFrequency.WEEKLY) {
      const idx: number = this.selectedDayOfPeriod >= 0 && this.selectedDayOfPeriod < WEEKLY_LABELS.length
        ? this.selectedDayOfPeriod
        : 1;
      return `每${WEEKLY_LABELS[idx]}`;
    }
    return '每天执行';
  }

  private getSelectedCategoryName(): string {
    const cats: CategoryItem[] = this.getActiveCategories();
    for (let i: number = 0; i < cats.length; i++) {
      if (cats[i].id === this.selectedCategoryId) {
        return cats[i].name;
      }
    }
    return '未选择';
  }

  private getSelectedAccountName(): string {
    for (let i: number = 0; i < this.accounts.length; i++) {
      if (this.accounts[i].id === this.selectedAccountId) {
        return this.accounts[i].name;
      }
    }
    return '未选择';
  }

  private resetFormState(): void {
    this.editingRule = null;
    this.titleInput = '';
    this.amountInput = '';
    this.amountMode = RecurringAmountMode.FIXED;
    this.amountStepInput = '';
    this.remainingCountInput = '';
    this.showLoanCalc = false;
    this.loanPrincipalInput = '';
    this.loanAnnualRateInput = '';
    this.loanMonthsInput = '';
    this.noteInput = '';
    this.selectedType = TransactionType.EXPENSE;
    this.selectedFrequency = RecurringFrequency.MONTHLY;
    this.selectedDayOfPeriod = 1;
    this.selectedCategoryId = 0;
    this.selectedAccountId = 0;
    this.ensureFormDefaults();
  }

  private startCreateRule(): void {
    this.resetFormState();
    this.showCreateForm = true;
  }

  private startEditRule(rule: RecurringRuleItem): void {
    this.editingRule = rule.clone();
    this.titleInput = rule.title;
    this.amountInput = rule.amount.toFixed(2);
    this.amountMode = rule.amountStep > 0 ? RecurringAmountMode.DECREASING : RecurringAmountMode.FIXED;
    this.amountStepInput = rule.amountStep > 0 ? rule.amountStep.toFixed(2) : '';
    this.remainingCountInput = rule.hasInstallmentLimit() ? `${rule.remainingCount}` : '';
    this.showLoanCalc = false;
    this.loanPrincipalInput = '';
    this.loanAnnualRateInput = '';
    this.loanMonthsInput = '';
    this.noteInput = rule.note;
    this.selectedType = rule.transactionType === TransactionType.INCOME
      ? TransactionType.INCOME
      : TransactionType.EXPENSE;
    this.selectedFrequency = rule.frequency;
    this.selectedDayOfPeriod = rule.dayOfPeriod;
    this.selectedCategoryId = rule.categoryId;
    this.selectedAccountId = rule.accountId;
    this.ensureFormDefaults();
    this.showCreateForm = true;
  }

  private cancelForm(): void {
    this.showCreateForm = false;
    this.resetFormState();
  }

  private parseRemainingCountInput(): number {
    const raw: string = this.remainingCountInput.trim();
    if (raw.length === 0) {
      return 0;
    }
    if (!/^\d+$/.test(raw)) {
      return -1;
    }
    const val: number = Number(raw);
    if (!Number.isSafeInteger(val)) {
      return -1;
    }
    return val;
  }

  private getLoanCalcPreview(): EqualPrincipalCalcResult | null {
    const principal: number = FormatUtils.parseAmount(this.loanPrincipalInput);
    const rateRaw: string = this.loanAnnualRateInput.trim();
    const annualRate: number = rateRaw.length > 0 && /^\d+(?:\.\d+)?$/.test(rateRaw) ? Number(rateRaw) : -1;
    const monthsRaw: string = this.loanMonthsInput.trim();
    const months: number = /^\d+$/.test(monthsRaw) ? Number(monthsRaw) : 0;
    if (principal <= 0 || !Number.isFinite(annualRate) || annualRate < 0 || annualRate > 50 || months < 1 || months > 600) {
      return null;
    }
    return calculateEqualPrincipal(principal, annualRate, months);
  }

  private getLoanCalcSummaryText(): string {
    const res: EqualPrincipalCalcResult | null = this.getLoanCalcPreview();
    if (res === null) {
      return '输入剩余本金、年利率和期数，自动测算等额本金还款计划';
    }
    return `月还本金 ${FormatUtils.formatCurrency(res.monthlyPrincipal, this.currencySymbol, this.hideAmount)} · ` +
      `下期应还 ${FormatUtils.formatCurrency(res.firstPayment, this.currencySymbol, this.hideAmount)} · ` +
      `每月递减 ${FormatUtils.formatCurrency(res.monthlyDecrease, this.currencySymbol, this.hideAmount)} · ` +
      `剩余总息 ${FormatUtils.formatCurrency(res.totalInterest, this.currencySymbol, this.hideAmount)}`;
  }

  private applyLoanCalcToForm(): void {
    const res: EqualPrincipalCalcResult | null = this.getLoanCalcPreview();
    if (res === null) {
      this.getUIContext().getPromptAction().showToast({
        message: '请输入有效的本金、年利率（0~50%）和期数（1~600月整数）',
        duration: 1800
      });
      return;
    }
    const months: number = Math.max(1, Math.min(600, Number(this.loanMonthsInput.trim())));
    if (res.monthlyDecrease <= 0) {
      this.amountMode = RecurringAmountMode.FIXED;
      this.amountStepInput = '';
    } else {
      this.amountMode = RecurringAmountMode.DECREASING;
      this.amountStepInput = res.monthlyDecrease.toFixed(2);
    }
    this.amountInput = res.firstPayment.toFixed(2);
    this.remainingCountInput = `${months}`;
    this.selectedFrequency = RecurringFrequency.MONTHLY;
    this.showLoanCalc = false;
    this.getUIContext().getPromptAction().showToast({
      message: res.monthlyDecrease <= 0
        ? '0% 利率无递减额，已自动切换为固定金额并填入期数'
        : '已自动填入下期金额、每月递减额与剩余期数',
      duration: 1800
    });
  }

  private getNextPeriodPreviewText(): string {
    const amt: number = FormatUtils.parseAmount(this.amountInput);
    const rem: number = this.parseRemainingCountInput();
    if (amt <= 0) {
      return '';
    }
    if (this.amountMode === RecurringAmountMode.DECREASING) {
      const step: number = FormatUtils.parseAmount(this.amountStepInput);
      if (step <= 0) {
        return '请输入每期递减金额（如等额本金每月固定减少的利息额）';
      }
      if (rem === 1) {
        return `当前为最后 1 期（${FormatUtils.formatCurrency(amt, this.currencySymbol, this.hideAmount)}），记账后自动标记已还清`;
      }
      const second: number = FormatUtils.roundCurrency(amt - step);
      if (second <= 0) {
        return '提示：每期递减金额需小于当前期金额';
      }
      const third: number = FormatUtils.roundCurrency(amt - step * 2);
      if (third > 0 && (rem <= 0 || rem >= 3)) {
        return `走势预览：本期 ${FormatUtils.formatCurrency(amt, this.currencySymbol, this.hideAmount)} → 下期 ${FormatUtils.formatCurrency(second, this.currencySymbol, this.hideAmount)} → 第3期 ${FormatUtils.formatCurrency(third, this.currencySymbol, this.hideAmount)}`;
      }
      return `走势预览：本期 ${FormatUtils.formatCurrency(amt, this.currencySymbol, this.hideAmount)} → 下期 ${FormatUtils.formatCurrency(second, this.currencySymbol, this.hideAmount)}`;
    }
    if (rem > 0) {
      return `按期计次：剩余 ${rem} 期，每记账 1 期自动减 1，还完自动暂停`;
    }
    return '';
  }

  private buildRuleLoanMetaText(rule: RecurringRuleItem): string {
    if (rule.isPaidOff()) {
      return rule.isDecreasing()
        ? `等额递减（已还清 · 共 ${rule.totalCount} 期）`
        : `分期账单（已还清 · 共 ${rule.totalCount} 期）`;
    }
    const parts: string[] = [];
    if (rule.isDecreasing()) {
      parts.push(`每期递减 ${FormatUtils.formatCurrency(rule.amountStep, this.currencySymbol, this.hideAmount)}`);
    }
    if (rule.hasInstallmentLimit()) {
      parts.push(`剩余 ${rule.remainingCount}/${rule.totalCount} 期`);
    }
    return parts.join(' · ');
  }

  private async handleSaveRule(): Promise<void> {
    if (this.isSaving) {
      return;
    }
    const title: string = this.titleInput.trim();
    if (title.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请输入周期账单名称（如：房租、房贷、工资）', duration: 1800 });
      return;
    }
    const amount: number = FormatUtils.parseAmount(this.amountInput);
    if (amount <= 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请输入大于 0 的金额', duration: 1800 });
      return;
    }
    const step: number = this.amountMode === RecurringAmountMode.DECREASING
      ? FormatUtils.parseAmount(this.amountStepInput)
      : 0;
    if (this.amountMode === RecurringAmountMode.DECREASING && step <= 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请输入大于 0 的每期递减金额', duration: 1800 });
      return;
    }
    const rawRem: string = this.remainingCountInput.trim();
    const rem: number = this.parseRemainingCountInput();
    if (rem < 0 || rem > 600) {
      this.getUIContext().getPromptAction().showToast({ message: '剩余期数请输入 0~600 之间的整数', duration: 1800 });
      return;
    }
    if (step > 0 && step >= amount && rem !== 1) {
      this.getUIContext().getPromptAction().showToast({ message: '每期递减金额需小于当前期金额', duration: 1800 });
      return;
    }
    if (this.selectedCategoryId <= 0 || this.selectedAccountId <= 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请选择分类和账户', duration: 1800 });
      return;
    }

    this.isSaving = true;
    try {
      const isEditing: boolean = this.editingRule !== null;
      const rule: RecurringRuleItem = this.editingRule !== null
        ? this.editingRule.clone()
        : new RecurringRuleItem();
      const prevFrequency: RecurringFrequency = rule.frequency;
      const prevDayOfPeriod: number = rule.dayOfPeriod;
      const prevNextRunAt: number = rule.nextRunAt;
      const prevTotalCount: number = rule.totalCount;

      rule.title = title;
      rule.transactionType = this.selectedType;
      rule.amount = amount;
      rule.amountStep = step;
      if (rawRem === '0' && isEditing && prevTotalCount > 0) {
        rule.totalCount = prevTotalCount;
        rule.remainingCount = 0;
        rule.enabled = false;
      } else if (rem <= 0) {
        rule.totalCount = 0;
        rule.remainingCount = 0;
      } else {
        rule.remainingCount = rem;
        rule.totalCount = isEditing && prevTotalCount >= rem ? prevTotalCount : rem;
      }
      rule.categoryId = this.selectedCategoryId;
      rule.accountId = this.selectedAccountId;
      rule.note = this.noteInput.trim();
      rule.frequency = this.selectedFrequency;
      rule.dayOfPeriod = this.selectedDayOfPeriod;

      const now: number = Date.now();
      if (isEditing) {
        const scheduleChanged: boolean =
          prevFrequency !== this.selectedFrequency || prevDayOfPeriod !== this.selectedDayOfPeriod;
        if (!scheduleChanged && prevNextRunAt > now) {
          rule.nextRunAt = prevNextRunAt;
        } else {
          rule.nextRunAt = DateUtils.computeNextRecurringRun(
            this.selectedFrequency,
            this.selectedDayOfPeriod,
            now,
            false
          );
        }
      } else {
        rule.enabled = true;
        rule.nextRunAt = DateUtils.computeNextRecurringRun(
          this.selectedFrequency,
          this.selectedDayOfPeriod,
          now,
          false
        );
      }

      await this.repo.saveRecurringRule(rule);
      if (!this.isDisposed) {
        this.showCreateForm = false;
        this.resetFormState();
        this.getUIContext().getPromptAction().showToast({
          message: isEditing ? '周期账单已更新' : '周期账单已创建，到期将自动记账',
          duration: 1800
        });
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '保存失败';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 1800 });
      }
    } finally {
      this.isSaving = false;
    }
  }

  private async handleTriggerNow(rule: RecurringRuleItem): Promise<void> {
    if (this.isSaving) {
      return;
    }
    this.isSaving = true;
    try {
      await this.repo.triggerRecurringRuleNow(rule.id);
      if (!this.isDisposed) {
        let toastMsg: string = `已立即记账「${rule.title}」`;
        if (rule.hasInstallmentLimit() && rule.remainingCount <= 1) {
          toastMsg = `已记账最后一期「${rule.title}」，该规则已自动标记还清`;
        } else if (rule.isDecreasing()) {
          const nextAmt: number = FormatUtils.roundCurrency(rule.amount - rule.amountStep);
          toastMsg = nextAmt > 0
            ? `已记账「${rule.title}」，下期将自动递减为 ${FormatUtils.formatCurrency(nextAmt, this.currencySymbol, this.hideAmount)}`
            : `已记账「${rule.title}」，金额已递减完成并自动暂停`;
        }
        this.getUIContext().getPromptAction().showToast({
          message: toastMsg,
          duration: 2000
        });
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '记账失败';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 1800 });
      }
    } finally {
      this.isSaving = false;
    }
  }

  private confirmDeleteRule(rule: RecurringRuleItem): void {
    if (this.isSaving || this.deletingRuleId === rule.id) {
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '删除周期账单',
      message: `确认删除规则「${rule.title}」？已生成的历史账单不受影响。`,
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '删除',
        fontColor: $r('app.color.expense_color'),
        action: () => {
          if (this.isDisposed || this.deletingRuleId === rule.id) {
            return;
          }
          this.deletingRuleId = rule.id;
          this.repo.deleteRecurringRule(rule.id).then(() => {
            if (!this.isDisposed) {
              if (this.editingRule !== null && this.editingRule.id === rule.id) {
                this.cancelForm();
              }
              this.getUIContext().getPromptAction().showToast({ message: '周期规则已删除', duration: 1500 });
            }
          }).catch((err: Error) => {
            if (!this.isDisposed) {
              this.getUIContext().getPromptAction().showToast({ message: err.message || '删除失败', duration: 1800 });
            }
          }).finally(() => {
            if (this.deletingRuleId === rule.id) {
              this.deletingRuleId = 0;
            }
          });
        }
      }
    });
  }

  build() {
    Column({ space: 12 }) {
      // 标题栏
      Row() {
        Text(this.showCreateForm ? (this.editingRule !== null ? '编辑周期规则' : '新建周期规则') : '周期固定账单')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))

        Row({ space: 10 }) {
          Button(this.showCreateForm ? '返回列表' : '+ 新建规则')
            .height(32)
            .padding({ left: 12, right: 12 })
            .borderRadius(16)
            .fontSize(12)
            .fontColor(Color.White)
            .backgroundColor(this.themePrimary)
            .enabled(!this.isSaving)
            .onClick(() => {
              if (this.showCreateForm) {
                this.cancelForm();
              } else {
                this.startCreateRule();
              }
            })

          Text('关闭')
            .fontSize(14)
            .fontColor($r('app.color.text_secondary'))
            .onClick(() => {
              if (!this.isSaving) {
                this.onDismiss();
              }
            })
        }
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .alignItems(VerticalAlign.Center)

      if (this.showCreateForm) {
        Scroll() {
          Column({ space: 14 }) {
            if (this.editingRule !== null) {
              Text(`正在编辑「${this.editingRule.title}」· 修改规则仅影响后续自动记账，历史账单保持不变`)
                .fontSize(12)
                .fontColor(this.themePrimary)
                .width('100%')
                .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                .borderRadius(10)
                .backgroundColor(this.themePrimarySoft)
            }

            // 收支类型
            Row({ space: 8 }) {
              Button('固定支出')
                .layoutWeight(1)
                .height(36)
                .borderRadius(10)
                .fontSize(13)
                .fontColor(this.selectedType === TransactionType.EXPENSE ? Color.White : $r('app.color.text_secondary'))
                .backgroundColor(
                  this.selectedType === TransactionType.EXPENSE ? $r('app.color.expense_color') : $r('app.color.bg_input')
                )
                .onClick(() => {
                  this.selectedType = TransactionType.EXPENSE;
                  this.ensureFormDefaults();
                })

              Button('固定收入')
                .layoutWeight(1)
                .height(36)
                .borderRadius(10)
                .fontSize(13)
                .fontColor(this.selectedType === TransactionType.INCOME ? Color.White : $r('app.color.text_secondary'))
                .backgroundColor(
                  this.selectedType === TransactionType.INCOME ? $r('app.color.income_color') : $r('app.color.bg_input')
                )
                .onClick(() => {
                  this.selectedType = TransactionType.INCOME;
                  this.ensureFormDefaults();
                })
            }
            .width('100%')

            // 规则名称（独立整行）
            Column({ space: 6 }) {
              Row({ space: 6 }) {
                Column()
                  .width(3.5)
                  .height(13)
                  .borderRadius(2)
                  .backgroundColor(this.themePrimary)
                Text('规则名称')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              TextInput({
                placeholder: this.selectedType === TransactionType.INCOME
                  ? '例如：月薪发放 / 理财收益 / 兼职收入'
                  : '例如：房租 / 房贷 / 话费 / 会员订阅',
                text: this.titleInput
              })
                .width('100%')
                .height(42)
                .borderRadius(12)
                .fontSize(14)
                .padding({ left: 12, right: 12 })
                .backgroundColor($r('app.color.bg_input'))
                .fontColor($r('app.color.text_primary'))
                .placeholderColor($r('app.color.text_tertiary'))
                .maxLength(20)
                .onChange((v: string) => { this.titleInput = v; })
            }
            .width('100%')

            // 金额（独立整行，采用与收支类型一致的同色浅底边框样式）
            Column({ space: 6 }) {
              Row() {
                Row({ space: 6 }) {
                  Column()
                    .width(3.5)
                    .height(13)
                    .borderRadius(2)
                    .backgroundColor(
                      this.selectedType === TransactionType.INCOME
                        ? $r('app.color.income_color')
                        : $r('app.color.expense_color')
                    )
                  Text(this.selectedType === TransactionType.INCOME ? '收入金额' : '支出金额')
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                }
                .alignItems(VerticalAlign.Center)

                if (this.amountMode === RecurringAmountMode.DECREASING) {
                  Text('填下期 / 本期应还额')
                    .fontSize(11)
                    .fontColor(this.themePrimary)
                }
              }
              .width('100%')
              .justifyContent(FlexAlign.SpaceBetween)
              .alignItems(VerticalAlign.Center)

              Row({ space: 8 }) {
                Text(this.currencySymbol)
                  .fontSize(18)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(
                    this.selectedType === TransactionType.INCOME
                      ? $r('app.color.income_color')
                      : $r('app.color.expense_color')
                  )

                TextInput({ placeholder: '0.00', text: this.amountInput })
                  .layoutWeight(1)
                  .height(42)
                  .fontSize(18)
                  .fontWeight(FontWeight.Bold)
                  .type(InputType.NUMBER_DECIMAL)
                  .maxLength(12)
                  .backgroundColor(Color.Transparent)
                  .fontColor(
                    this.selectedType === TransactionType.INCOME
                      ? $r('app.color.income_color')
                      : $r('app.color.expense_color')
                  )
                  .placeholderColor($r('app.color.text_tertiary'))
                  .padding({ left: 0, right: 0, top: 0, bottom: 0 })
                  .onChange((v: string) => { this.amountInput = v; })
              }
              .width('100%')
              .height(46)
              .padding({ left: 14, right: 14 })
              .borderRadius(12)
              .backgroundColor(
                this.selectedType === TransactionType.INCOME
                  ? $r('app.color.income_soft_bg')
                  : $r('app.color.danger_soft')
              )
              .border({
                width: 1.2,
                color: this.selectedType === TransactionType.INCOME
                  ? $r('app.color.income_border')
                  : $r('app.color.expense_border')
              })
              .alignItems(VerticalAlign.Center)
            }
            .width('100%')

            // 金额变化方式与分期/等额本金还贷设置
            Column({ space: 10 }) {
              Row() {
                Row({ space: 6 }) {
                  Column()
                    .width(3.5)
                    .height(13)
                    .borderRadius(2)
                    .backgroundColor(this.themePrimary)
                  Text('金额变化与期数')
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                }
                .alignItems(VerticalAlign.Center)

                Text(this.amountMode === RecurringAmountMode.DECREASING ? '适合等额本金还贷' : '适合房租/订阅/等额本息')
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .width('100%')
              .justifyContent(FlexAlign.SpaceBetween)
              .alignItems(VerticalAlign.Center)

              Row({ space: 8 }) {
                Text('固定金额')
                  .layoutWeight(1)
                  .textAlign(TextAlign.Center)
                  .fontSize(12)
                  .fontWeight(this.amountMode === RecurringAmountMode.FIXED ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.amountMode === RecurringAmountMode.FIXED ? Color.White : $r('app.color.text_secondary'))
                  .padding({ top: 7, bottom: 7 })
                  .borderRadius(10)
                  .backgroundColor(
                    this.amountMode === RecurringAmountMode.FIXED ? this.themePrimary : $r('app.color.bg_card')
                  )
                  .onClick(() => {
                    this.amountMode = RecurringAmountMode.FIXED;
                    this.showLoanCalc = false;
                  })

                Text('每期递减（等额本金）')
                  .layoutWeight(1)
                  .textAlign(TextAlign.Center)
                  .fontSize(12)
                  .fontWeight(this.amountMode === RecurringAmountMode.DECREASING ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(
                    this.amountMode === RecurringAmountMode.DECREASING ? Color.White : $r('app.color.text_secondary')
                  )
                  .padding({ top: 7, bottom: 7 })
                  .borderRadius(10)
                  .backgroundColor(
                    this.amountMode === RecurringAmountMode.DECREASING ? this.themePrimary : $r('app.color.bg_card')
                  )
                  .onClick(() => {
                    this.amountMode = RecurringAmountMode.DECREASING;
                  })
              }
              .width('100%')

              if (this.amountMode === RecurringAmountMode.DECREASING) {
                Row({ space: 8 }) {
                  Column({ space: 4 }) {
                    Text(`每期递减（${this.currencySymbol}）`)
                      .fontSize(11)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_secondary'))
                    TextInput({ placeholder: '例如 12.35', text: this.amountStepInput })
                      .width('100%')
                      .height(38)
                      .borderRadius(10)
                      .fontSize(13)
                      .type(InputType.NUMBER_DECIMAL)
                      .maxLength(12)
                      .padding({ left: 10, right: 10 })
                      .backgroundColor($r('app.color.bg_card'))
                      .fontColor($r('app.color.text_primary'))
                      .placeholderColor($r('app.color.text_tertiary'))
                      .onChange((v: string) => { this.amountStepInput = v; })
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)

                  Column({ space: 4 }) {
                    Text('剩余期数（选填）')
                      .fontSize(11)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_secondary'))
                    TextInput({ placeholder: '留空不限，如 240', text: this.remainingCountInput })
                      .width('100%')
                      .height(38)
                      .borderRadius(10)
                      .fontSize(13)
                      .type(InputType.Number)
                      .padding({ left: 10, right: 10 })
                      .backgroundColor($r('app.color.bg_card'))
                      .fontColor($r('app.color.text_primary'))
                      .placeholderColor($r('app.color.text_tertiary'))
                      .maxLength(3)
                      .onChange((v: string) => { this.remainingCountInput = v; })
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                }
                .width('100%')

                if (this.getNextPeriodPreviewText().length > 0) {
                  Text(this.getNextPeriodPreviewText())
                    .fontSize(11)
                    .fontColor(this.themePrimary)
                    .width('100%')
                    .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                    .borderRadius(8)
                    .backgroundColor(this.themePrimarySoft)
                }

                // 等额本金快捷测算助手（可展开/收起）
                Column({ space: 8 }) {
                  Row() {
                    Text('不知道每月递减多少？等额本金一键测算')
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.themePrimary)
                    Text(this.showLoanCalc ? '收起 ▲' : '展开测算 ▼')
                      .fontSize(11)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.themePrimary)
                  }
                  .width('100%')
                  .justifyContent(FlexAlign.SpaceBetween)
                  .alignItems(VerticalAlign.Center)
                  .onClick(() => {
                    this.showLoanCalc = !this.showLoanCalc;
                  })

                  if (this.showLoanCalc) {
                    Row({ space: 6 }) {
                      Column({ space: 3 }) {
                        Text(`剩余本金(${this.currencySymbol})`)
                          .fontSize(10)
                          .fontColor($r('app.color.text_tertiary'))
                        TextInput({ placeholder: '500000', text: this.loanPrincipalInput })
                          .width('100%')
                          .height(36)
                          .borderRadius(9)
                          .fontSize(12)
                          .type(InputType.NUMBER_DECIMAL)
                          .maxLength(12)
                          .padding({ left: 8, right: 8 })
                          .backgroundColor($r('app.color.bg_input'))
                          .fontColor($r('app.color.text_primary'))
                          .placeholderColor($r('app.color.text_tertiary'))
                          .onChange((v: string) => { this.loanPrincipalInput = v; })
                      }
                      .layoutWeight(1.3)
                      .alignItems(HorizontalAlign.Start)

                      Column({ space: 3 }) {
                        Text('年利率(%)')
                          .fontSize(10)
                          .fontColor($r('app.color.text_tertiary'))
                        TextInput({ placeholder: '3.20', text: this.loanAnnualRateInput })
                          .width('100%')
                          .height(36)
                          .borderRadius(9)
                          .fontSize(12)
                          .type(InputType.NUMBER_DECIMAL)
                          .maxLength(6)
                          .padding({ left: 8, right: 8 })
                          .backgroundColor($r('app.color.bg_input'))
                          .fontColor($r('app.color.text_primary'))
                          .placeholderColor($r('app.color.text_tertiary'))
                          .onChange((v: string) => { this.loanAnnualRateInput = v; })
                      }
                      .layoutWeight(0.9)
                      .alignItems(HorizontalAlign.Start)

                      Column({ space: 3 }) {
                        Text('剩余月数')
                          .fontSize(10)
                          .fontColor($r('app.color.text_tertiary'))
                        TextInput({ placeholder: '240', text: this.loanMonthsInput })
                          .width('100%')
                          .height(36)
                          .borderRadius(9)
                          .fontSize(12)
                          .type(InputType.Number)
                          .padding({ left: 8, right: 8 })
                          .backgroundColor($r('app.color.bg_input'))
                          .fontColor($r('app.color.text_primary'))
                          .placeholderColor($r('app.color.text_tertiary'))
                          .maxLength(3)
                          .onChange((v: string) => { this.loanMonthsInput = v; })
                      }
                      .layoutWeight(0.85)
                      .alignItems(HorizontalAlign.Start)
                    }
                    .width('100%')

                    Text(this.getLoanCalcSummaryText())
                      .fontSize(11)
                      .fontColor($r('app.color.text_secondary'))
                      .width('100%')
                      .lineHeight(16)

                    Button('一键填入下期金额与递减额')
                      .width('100%')
                      .height(34)
                      .borderRadius(10)
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(Color.White)
                      .backgroundColor(this.themePrimary)
                      .onClick(() => this.applyLoanCalcToForm())
                  }
                }
                .width('100%')
                .padding(10)
                .borderRadius(11)
                .backgroundColor($r('app.color.bg_card'))
                .border({ width: 0.8, color: $r('app.color.divider') })
              } else {
                Row({ space: 8 }) {
                  Text('剩余期数（选填）')
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_secondary'))
                  TextInput({ placeholder: '留空则长期循环，分期可填如 12', text: this.remainingCountInput })
                    .layoutWeight(1)
                    .height(36)
                    .borderRadius(10)
                    .fontSize(12)
                    .type(InputType.Number)
                    .padding({ left: 10, right: 10 })
                    .backgroundColor($r('app.color.bg_card'))
                    .fontColor($r('app.color.text_primary'))
                    .placeholderColor($r('app.color.text_tertiary'))
                    .maxLength(3)
                    .onChange((v: string) => { this.remainingCountInput = v; })
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)

                if (this.getNextPeriodPreviewText().length > 0) {
                  Text(this.getNextPeriodPreviewText())
                    .fontSize(11)
                    .fontColor(this.themePrimary)
                    .width('100%')
                }
              }
            }
            .width('100%')
            .padding(12)
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_input'))

            // 重复周期与完整执行日网格（无横向滚动）
            Column({ space: 8 }) {
              Row() {
                Row({ space: 6 }) {
                  Column()
                    .width(3.5)
                    .height(13)
                    .borderRadius(2)
                    .backgroundColor(this.themePrimary)
                  Text('重复频率与执行日')
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                }
                .alignItems(VerticalAlign.Center)

                Text(this.getSelectedFrequencySummary())
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.themePrimary)
                  .maxLines(1)
              }
              .width('100%')
              .justifyContent(FlexAlign.SpaceBetween)
              .alignItems(VerticalAlign.Center)

              Row({ space: 8 }) {
                Text('每月')
                  .layoutWeight(1)
                  .textAlign(TextAlign.Center)
                  .fontSize(12)
                  .fontWeight(this.selectedFrequency === RecurringFrequency.MONTHLY ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.selectedFrequency === RecurringFrequency.MONTHLY ? Color.White : $r('app.color.text_secondary'))
                  .padding({ top: 7, bottom: 7 })
                  .borderRadius(12)
                  .backgroundColor(this.selectedFrequency === RecurringFrequency.MONTHLY ? this.themePrimary : $r('app.color.bg_card'))
                  .onClick(() => {
                    if (this.selectedFrequency !== RecurringFrequency.MONTHLY) {
                      this.selectedFrequency = RecurringFrequency.MONTHLY;
                      this.selectedDayOfPeriod = 1;
                    }
                  })

                Text('每周')
                  .layoutWeight(1)
                  .textAlign(TextAlign.Center)
                  .fontSize(12)
                  .fontWeight(this.selectedFrequency === RecurringFrequency.WEEKLY ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.selectedFrequency === RecurringFrequency.WEEKLY ? Color.White : $r('app.color.text_secondary'))
                  .padding({ top: 7, bottom: 7 })
                  .borderRadius(12)
                  .backgroundColor(this.selectedFrequency === RecurringFrequency.WEEKLY ? this.themePrimary : $r('app.color.bg_card'))
                  .onClick(() => {
                    if (this.selectedFrequency !== RecurringFrequency.WEEKLY) {
                      this.selectedFrequency = RecurringFrequency.WEEKLY;
                      this.selectedDayOfPeriod = 1;
                    }
                  })

                Text('每天')
                  .layoutWeight(1)
                  .textAlign(TextAlign.Center)
                  .fontSize(12)
                  .fontWeight(this.selectedFrequency === RecurringFrequency.DAILY ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.selectedFrequency === RecurringFrequency.DAILY ? Color.White : $r('app.color.text_secondary'))
                  .padding({ top: 7, bottom: 7 })
                  .borderRadius(12)
                  .backgroundColor(this.selectedFrequency === RecurringFrequency.DAILY ? this.themePrimary : $r('app.color.bg_card'))
                  .onClick(() => {
                    if (this.selectedFrequency !== RecurringFrequency.DAILY) {
                      this.selectedFrequency = RecurringFrequency.DAILY;
                      this.selectedDayOfPeriod = 1;
                    }
                  })
              }
              .width('100%')

              if (this.selectedFrequency === RecurringFrequency.MONTHLY) {
                Column({ space: 6 }) {
                  ForEach(MONTHLY_DAY_ROWS, (rowDays: number[], rIdx: number) => {
                    Row({ space: 4 }) {
                      ForEach(rowDays, (day: number) => {
                        Text(`${day}日`)
                          .layoutWeight(1)
                          .textAlign(TextAlign.Center)
                          .fontSize(11)
                          .fontWeight(this.selectedDayOfPeriod === day ? FontWeight.Bold : FontWeight.Normal)
                          .fontColor(this.selectedDayOfPeriod === day ? Color.White : $r('app.color.text_primary'))
                          .padding({ top: 6, bottom: 6 })
                          .borderRadius(8)
                          .backgroundColor(
                            this.selectedDayOfPeriod === day ? this.themePrimary : $r('app.color.bg_card')
                          )
                          .maxLines(1)
                          .onClick(() => { this.selectedDayOfPeriod = day; })
                      }, (day: number) => `md_${day}_${this.selectedDayOfPeriod === day}_${this.themePrimary}`)
                    }
                    .width('100%')
                  }, (_rowDays: number[], rIdx: number) => `md_row_${rIdx}_${this.selectedDayOfPeriod}_${this.themePrimary}`)
                }
                .width('100%')
              } else if (this.selectedFrequency === RecurringFrequency.WEEKLY) {
                Row({ space: 4 }) {
                  ForEach(WEEKLY_LABELS, (label: string, idx: number) => {
                    Text(label)
                      .layoutWeight(1)
                      .textAlign(TextAlign.Center)
                      .fontSize(11)
                      .fontWeight(this.selectedDayOfPeriod === idx ? FontWeight.Bold : FontWeight.Normal)
                      .fontColor(this.selectedDayOfPeriod === idx ? Color.White : $r('app.color.text_primary'))
                      .padding({ top: 7, bottom: 7 })
                      .borderRadius(9)
                      .backgroundColor(
                        this.selectedDayOfPeriod === idx ? this.themePrimary : $r('app.color.bg_card')
                      )
                      .maxLines(1)
                      .onClick(() => { this.selectedDayOfPeriod = idx; })
                  }, (label: string, idx: number) => `wd_${idx}_${label}_${this.selectedDayOfPeriod === idx}_${this.themePrimary}`)
                }
                .width('100%')
              }
            }
            .width('100%')
            .padding(12)
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_input'))

            // 消费分类 / 收入分类：固定 3 列网格全量展示（零横向滚动）
            Column({ space: 10 }) {
              Row() {
                Row({ space: 6 }) {
                  Column()
                    .width(3.5)
                    .height(13)
                    .borderRadius(2)
                    .backgroundColor(
                      this.selectedType === TransactionType.INCOME
                        ? $r('app.color.income_color')
                        : $r('app.color.expense_color')
                    )
                  Text(this.selectedType === TransactionType.INCOME ? '收入分类' : '消费分类')
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                }
                .alignItems(VerticalAlign.Center)

                Text(`已选：${this.getSelectedCategoryName()}`)
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.themePrimary)
                  .layoutWeight(1)
                  .textAlign(TextAlign.End)
                  .margin({ left: 8 })
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .width('100%')
              .justifyContent(FlexAlign.SpaceBetween)
              .alignItems(VerticalAlign.Center)

              Column({ space: 8 }) {
                ForEach(this.getCategoryGridRows(), (row: CategoryItem[], rowIdx: number) => {
                  Row({ space: 8 }) {
                    ForEach(row, (cat: CategoryItem) => {
                      Row({ space: 4 }) {
                        AppIcon({
                          icon: cat.icon,
                          iconSize: 14,
                          tintColor: this.selectedCategoryId === cat.id ? Color.White : cat.color
                        })
                        Text(cat.name)
                          .fontSize(12)
                          .fontWeight(this.selectedCategoryId === cat.id ? FontWeight.Medium : FontWeight.Normal)
                          .fontColor(this.selectedCategoryId === cat.id ? Color.White : $r('app.color.text_primary'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }
                      .layoutWeight(1)
                      .padding({ left: 6, right: 6, top: 8, bottom: 8 })
                      .borderRadius(12)
                      .backgroundColor(
                        this.selectedCategoryId === cat.id ? cat.color : $r('app.color.bg_input')
                      )
                      .justifyContent(FlexAlign.Center)
                      .alignItems(VerticalAlign.Center)
                      .onClick(() => { this.selectedCategoryId = cat.id; })
                    }, (cat: CategoryItem) =>
                      `rc_cat_${cat.id}_${cat.name}_${cat.icon}_${cat.color}_${this.selectedCategoryId === cat.id}`
                    )

                    ForEach(this.getTrailingSpacerIndices(row.length, 3), (spIdx: number) => {
                      Column()
                        .layoutWeight(1)
                    }, (spIdx: number) => `rc_csp_${this.selectedType}_${rowIdx}_${spIdx}`)
                  }
                  .width('100%')
                }, (row: CategoryItem[], rowIdx: number) => this.buildCategoryRowKey(row, rowIdx))
              }
              .width('100%')
            }
            .width('100%')
            .padding(12)
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_card_elevated'))
            .border({ width: 1, color: $r('app.color.divider') })

            // 扣款 / 收款账户：固定 3 列网格全量展示（零横向滚动）
            Column({ space: 10 }) {
              Row() {
                Row({ space: 6 }) {
                  Column()
                    .width(3.5)
                    .height(13)
                    .borderRadius(2)
                    .backgroundColor(
                      this.selectedType === TransactionType.INCOME
                        ? $r('app.color.income_color')
                        : $r('app.color.expense_color')
                    )
                  Text(this.selectedType === TransactionType.INCOME ? '收款账户' : '扣款账户')
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                }
                .alignItems(VerticalAlign.Center)

                Text(`已选：${this.getSelectedAccountName()}`)
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.themePrimary)
                  .layoutWeight(1)
                  .textAlign(TextAlign.End)
                  .margin({ left: 8 })
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .width('100%')
              .justifyContent(FlexAlign.SpaceBetween)
              .alignItems(VerticalAlign.Center)

              Column({ space: 8 }) {
                ForEach(this.getAccountGridRows(), (row: AccountItem[], rowIdx: number) => {
                  Row({ space: 8 }) {
                    ForEach(row, (acc: AccountItem) => {
                      Row({ space: 4 }) {
                        AppIcon({
                          icon: acc.icon,
                          iconSize: 14,
                          tintColor: this.selectedAccountId === acc.id ? Color.White : acc.color
                        })
                        Text(acc.name)
                          .fontSize(12)
                          .fontWeight(this.selectedAccountId === acc.id ? FontWeight.Medium : FontWeight.Normal)
                          .fontColor(this.selectedAccountId === acc.id ? Color.White : $r('app.color.text_primary'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }
                      .layoutWeight(1)
                      .padding({ left: 6, right: 6, top: 8, bottom: 8 })
                      .borderRadius(12)
                      .backgroundColor(
                        this.selectedAccountId === acc.id ? this.themePrimary : $r('app.color.bg_input')
                      )
                      .justifyContent(FlexAlign.Center)
                      .alignItems(VerticalAlign.Center)
                      .onClick(() => { this.selectedAccountId = acc.id; })
                    }, (acc: AccountItem) =>
                      `rc_acc_${acc.id}_${acc.name}_${acc.icon}_${acc.color}_${this.selectedAccountId === acc.id}_${this.themePrimary}`
                    )

                    ForEach(this.getTrailingSpacerIndices(row.length, 3), (spIdx: number) => {
                      Column()
                        .layoutWeight(1)
                    }, (spIdx: number) => `rc_asp_${rowIdx}_${spIdx}`)
                  }
                  .width('100%')
                }, (row: AccountItem[], rowIdx: number) => this.buildAccountRowKey(row, rowIdx))
              }
              .width('100%')
            }
            .width('100%')
            .padding(12)
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_card_elevated'))
            .border({ width: 1, color: $r('app.color.divider') })

            // 备注说明（独立整行）
            Column({ space: 6 }) {
              Row({ space: 6 }) {
                Column()
                  .width(3.5)
                  .height(13)
                  .borderRadius(2)
                  .backgroundColor(this.themePrimary)
                Text('备注说明（选填）')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              TextInput({ placeholder: '留空则自动使用规则名称作为账单备注', text: this.noteInput })
                .width('100%')
                .height(42)
                .borderRadius(12)
                .fontSize(13)
                .padding({ left: 12, right: 12 })
                .backgroundColor($r('app.color.bg_input'))
                .fontColor($r('app.color.text_primary'))
                .placeholderColor($r('app.color.text_tertiary'))
                .maxLength(36)
                .onChange((v: string) => { this.noteInput = v; })
            }
            .width('100%')

            Button(this.isSaving ? '保存中...' : (this.editingRule !== null ? '保存修改' : '保存周期规则'))
              .width('100%')
              .height(44)
              .borderRadius(14)
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .backgroundColor(this.themePrimary)
              .enabled(!this.isSaving)
              .opacity(this.isSaving ? 0.65 : 1)
              .onClick(() => this.handleSaveRule())

            if (this.editingRule !== null) {
              Button('删除此规则')
                .width('100%')
                .height(40)
                .borderRadius(12)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.expense_color'))
                .backgroundColor($r('app.color.danger_soft'))
                .enabled(!this.isSaving)
                .onClick(() => {
                  if (this.editingRule !== null) {
                    this.confirmDeleteRule(this.editingRule);
                  }
                })
            }
          }
          .width('100%')
          .padding({ bottom: 20 })
        }
        .layoutWeight(1)
        .align(Alignment.TopStart)
        .scrollBar(BarState.Off)
      } else {
        Text('开启后的周期规则会在到期打开 App 时自动记账并同步账户余额，点击规则或「编辑」可随时修改，也可随时「立即记账」。')
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .width('100%')
          .padding(10)
          .borderRadius(10)
          .backgroundColor(this.themePrimarySoft)

        if (!this.isLoaded) {
          Column()
            .width('100%')
            .layoutWeight(1)
        } else if (this.rules.length === 0) {
          Column({ space: 10 }) {
            Stack({ alignContent: Alignment.Center }) {
              Circle()
                .width(60)
                .height(60)
                .fill(this.themePrimarySoft)
              AppIcon({
                icon: IconRegistry.UI_RECURRING,
                iconSize: 28,
                tintColor: this.themePrimary
              })
            }
            .margin({ top: 36 })
            Text('还没有周期固定账单')
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
            Text('适合房租、月薪、话费、会员订阅等定期收支')
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
          }
          .width('100%')
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Center)
        } else {
          Scroll() {
            Column({ space: 10 }) {
              ForEach(this.rules, (rule: RecurringRuleItem) => {
                Column({ space: 10 }) {
                  Row({ space: 10 }) {
                    Stack({ alignContent: Alignment.Center }) {
                      Circle()
                        .width(40)
                        .height(40)
                        .fill(rule.categoryColor)
                        .opacity(0.16)
                      AppIcon({
                        icon: rule.categoryIcon,
                        iconSize: 20,
                        tintColor: rule.categoryColor
                      })
                    }

                    Column({ space: 3 }) {
                      Row({ space: 6 }) {
                        Text(rule.title)
                          .fontSize(15)
                          .fontWeight(FontWeight.Bold)
                          .fontColor($r('app.color.text_primary'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .flexShrink(1)
                        Text(getFrequencyLabel(rule.frequency, rule.dayOfPeriod))
                          .fontSize(10)
                          .fontColor(this.themePrimary)
                          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                          .borderRadius(6)
                          .backgroundColor(this.themePrimarySoft)
                          .maxLines(1)
                      }
                      .width('100%')
                      .alignItems(VerticalAlign.Center)

                      Text(
                        rule.isPaidOff()
                          ? `${rule.categoryName} · ${rule.accountName} · 全部期数已还清`
                          : `${rule.categoryName} · ${rule.accountName} · 下次 ${DateUtils.formatShortDate(rule.nextRunAt)}`
                      )
                        .fontSize(11)
                        .fontColor($r('app.color.text_tertiary'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })

                      if (rule.isDecreasing() || rule.hasInstallmentLimit()) {
                        Text(this.buildRuleLoanMetaText(rule))
                          .fontSize(11)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(this.themePrimary)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }

                      if (rule.note.trim().length > 0) {
                        Text(`备注：${rule.note.trim()}`)
                          .fontSize(11)
                          .fontColor($r('app.color.text_secondary'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    Text(
                      `${rule.transactionType === TransactionType.INCOME ? '+' : '-'}${FormatUtils.formatCurrency(rule.amount, this.currencySymbol, this.hideAmount)}`
                    )
                      .fontSize(15)
                      .fontWeight(FontWeight.Bold)
                      .maxLines(1)
                      .flexShrink(0)
                      .fontColor(
                        rule.isPaidOff()
                          ? $r('app.color.text_tertiary')
                          : (rule.transactionType === TransactionType.INCOME
                            ? $r('app.color.income_color')
                            : $r('app.color.expense_color'))
                      )
                  }
                  .width('100%')
                  .onClick(() => this.startEditRule(rule))

                  Divider().color($r('app.color.divider')).strokeWidth(0.5)

                  Row({ space: 6 }) {
                    if (rule.isPaidOff()) {
                      Text('已还清')
                        .fontSize(11)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.themePrimary)
                        .maxLines(1)
                        .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                        .borderRadius(10)
                        .backgroundColor(this.themePrimarySoft)
                    } else {
                      Row({ space: 4 }) {
                        Toggle({ type: ToggleType.Switch, isOn: rule.enabled })
                          .selectedColor(this.themePrimary)
                          .enabled(!this.isSaving && this.togglingRuleId !== rule.id)
                          .onChange((isOn: boolean) => {
                            if (isOn !== rule.enabled && this.togglingRuleId !== rule.id) {
                              this.togglingRuleId = rule.id;
                              this.repo.toggleRecurringRule(rule.id, isOn).catch((err: Error) => {
                                if (!this.isDisposed) {
                                  this.loadData();
                                  this.getUIContext().getPromptAction().showToast({
                                    message: err.message || '状态切换失败',
                                    duration: 1600
                                  });
                                }
                              }).finally(() => {
                                if (this.togglingRuleId === rule.id) {
                                  this.togglingRuleId = 0;
                                }
                              });
                            }
                          })
                        Text(rule.enabled ? '自动' : '暂停')
                          .fontSize(11)
                          .maxLines(1)
                          .fontColor(rule.enabled ? this.themePrimary : $r('app.color.text_tertiary'))
                      }
                      .flexShrink(1)
                    }

                    Row({ space: 4 }) {
                      Button('编辑')
                        .height(26)
                        .padding({ left: 8, right: 8 })
                        .borderRadius(13)
                        .fontSize(10.5)
                        .fontColor($r('app.color.text_primary'))
                        .backgroundColor($r('app.color.bg_card'))
                        .border({ width: 0.8, color: $r('app.color.divider') })
                        .enabled(!this.isSaving)
                        .onClick(() => this.startEditRule(rule))

                      if (!rule.isPaidOff()) {
                        Button('立即记账')
                          .height(26)
                          .padding({ left: 6, right: 6 })
                          .borderRadius(13)
                          .fontSize(10)
                          .fontColor(this.themePrimary)
                          .backgroundColor(this.themePrimarySoft)
                          .enabled(!this.isSaving)
                          .onClick(() => this.handleTriggerNow(rule))
                      }

                      Button('删除')
                        .height(26)
                        .padding({ left: 8, right: 8 })
                        .borderRadius(13)
                        .fontSize(10.5)
                        .fontColor($r('app.color.expense_color'))
                        .backgroundColor($r('app.color.danger_soft'))
                        .enabled(!this.isSaving)
                        .onClick(() => this.confirmDeleteRule(rule))
                    }
                  }
                  .width('100%')
                  .justifyContent(FlexAlign.SpaceBetween)
                  .alignItems(VerticalAlign.Center)
                }
                .width('100%')
                .padding(14)
                .borderRadius(14)
                .backgroundColor($r('app.color.bg_input'))
              }, (rule: RecurringRuleItem) =>
                `rule_${rule.id}_${rule.enabled}_${rule.nextRunAt}_${rule.transactionType}_${rule.amount}_` +
                `${rule.amountStep}_${rule.totalCount}_${rule.remainingCount}_${rule.title}_` +
                `${rule.note}_${rule.frequency}_${rule.dayOfPeriod}_${rule.categoryId}_${rule.accountId}_` +
                `${rule.categoryName}_${rule.categoryIcon}_${rule.categoryColor}_` +
                `${rule.accountName}_${this.currencySymbol}_${this.themePrimary}`
              )
            }
            .width('100%')
            .padding({ bottom: 16 })
          }
          .layoutWeight(1)
          .align(Alignment.TopStart)
          .scrollBar(BarState.Off)
        }
      }
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16, top: 16, bottom: 20 })
    .backgroundColor($r('app.color.bg_card'))
  }
}
