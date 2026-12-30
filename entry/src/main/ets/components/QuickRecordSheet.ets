import { common } from '@kit.AbilityKit';
import { AppConstants } from '../common/constants/AppConstants';
import { CalculatorUtils } from '../common/utils/CalculatorUtils';
import { DateUtils } from '../common/utils/DateUtils';
import {
  CURRENCY_OPTIONS,
  CurrencyOptionMeta,
  ExchangeRateManager
} from '../common/utils/ExchangeRateManager';
import { FormatUtils } from '../common/utils/FormatUtils';
import { IconRegistry } from '../common/utils/IconRegistry';
import { LedgerRepository } from '../data/LedgerRepository';
import { PreferencesManager } from '../data/PreferencesManager';
import { RdbHelper } from '../data/RdbHelper';
import { AccountItem } from '../model/AccountModel';
import { CategoryItem } from '../model/CategoryModel';
import { TransactionItem, TransactionType } from '../model/TransactionModel';
import { AppIcon } from './AppIcon';
import { CategoryManageSheet } from './CategoryManageSheet';
import { DateTimeGridPickerModal } from './DateTimeGridPickerModal';

const QUICK_CURRENCY_ROWS: number[][] = [
  [0, 1, 2, 3],
  [4, 5, 6, 7]
];

/**
 * 快速记账 / 编辑账单半模态内容组件
 * 支持支出/收入/转账切换、分类网格（含快捷管理）、账户选择、外币按汇率自动折算、合并式非滚轮日期时间点选、备注与内置加减计算器键盘
 */
@Component
export struct QuickRecordSheet {
  @Prop @Watch('onPresetOrEditingChange') editingTransaction: TransactionItem | null = null;
  @Prop @Watch('onPresetOrEditingChange') initialType: TransactionType = TransactionType.EXPENSE;
  @Prop @Watch('onPresetOrEditingChange') initialCategoryName: string = '';
  onDismiss: () => void = () => {};
  onSaved: () => void = () => {};

  @StorageProp(AppConstants.KEY_CURRENCY_SYMBOL) currencySymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;
  @StorageProp(AppConstants.KEY_EXCHANGE_RATES_JSON) customRatesJson: string = '';
  @StorageProp(AppConstants.KEY_BOTTOM_AVOID_PX) bottomAvoidPx: number = 0;
  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';

  @State currentType: TransactionType = TransactionType.EXPENSE;
  @State amountExpr: string = '0';
  @State isAmountPristine: boolean = true;
  @State inputCurrencyCode: string = 'CNY';
  @State showInputCurrencyPicker: boolean = false;
  @State selectedCategoryId: number = 0;
  @State selectedAccountId: number = 0;
  @State selectedToAccountId: number = 0;
  @State noteText: string = '';
  @State occurredAt: number = Date.now();
  @State expenseCategories: CategoryItem[] = [];
  @State incomeCategories: CategoryItem[] = [];
  @State accounts: AccountItem[] = [];
  @State recentNotes: string[] = [];
  @State isSaving: boolean = false;
  @State showCategoryManager: boolean = false;
  @State showDateTimePicker: boolean = false;
  @State showNoteHistoryModal: boolean = false;

  private repo: LedgerRepository = LedgerRepository.getInstance();
  private categoryNotesMap: Map<number, string[]> = new Map<number, string[]>();
  private lastPickedChipNote: string = '';
  private isDisposed: boolean = false;
  private isRemovingNote: boolean = false;
  private hasUserEditedType: boolean = false;
  private hasUserEditedAmount: boolean = false;
  private hasUserEditedNote: boolean = false;
  private hasUserEditedDate: boolean = false;
  private hasUserEditedAccount: boolean = false;
  private hasUserEditedToAccount: boolean = false;
  private hasUserEditedCategory: boolean = false;
  private loadSeq: number = 0;

  aboutToAppear(): void {
    this.isDisposed = false;
    this.inputCurrencyCode = ExchangeRateManager.getBySymbol(this.currencySymbol).code;
    this.loadInitialData();
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
  }

  onPresetOrEditingChange(): void {
    this.resetUserDirtyFlags();
    this.showInputCurrencyPicker = false;
    this.showCategoryManager = false;
    this.showDateTimePicker = false;
    this.showNoteHistoryModal = false;
    this.inputCurrencyCode = ExchangeRateManager.getBySymbol(this.currencySymbol).code;
    this.loadInitialData();
  }

  private resetUserDirtyFlags(): void {
    this.hasUserEditedType = false;
    this.hasUserEditedAmount = false;
    this.hasUserEditedNote = false;
    this.hasUserEditedDate = false;
    this.hasUserEditedAccount = false;
    this.hasUserEditedToAccount = false;
    this.hasUserEditedCategory = false;
  }

  private getBottomSafePadding(): number {
    if (this.bottomAvoidPx <= 0) {
      return 18;
    }
    return Math.max(12, this.getUIContext().px2vp(this.bottomAvoidPx));
  }

  private async reloadCategoriesAfterManage(): Promise<void> {
    if (!RdbHelper.getInstance().isReady()) {
      return;
    }
    const seq: number = ++this.loadSeq;
    try {
      const expCats: CategoryItem[] = await this.repo.getCategoriesByType(TransactionType.EXPENSE);
      const incCats: CategoryItem[] = await this.repo.getCategoriesByType(TransactionType.INCOME);
      const notesMap: Map<number, string[]> = await PreferencesManager.getInstance().getUserCategoryNotesMap();
      if (seq !== this.loadSeq || this.isDisposed) {
        return;
      }
      this.expenseCategories = expCats;
      this.incomeCategories = incCats;
      this.categoryNotesMap = notesMap;
      this.ensureDefaultCategory();
      this.refreshRecentNotesFromCache();
    } catch (_err) {
      // 忽略瞬态刷新异常
    }
  }

  private async loadInitialData(): Promise<void> {
    const seq: number = ++this.loadSeq;
    try {
      const hostCtx: common.Context | undefined = this.getUIContext().getHostContext();
      if (!RdbHelper.getInstance().isReady()) {
        if (hostCtx !== undefined) {
          await RdbHelper.getInstance().init(hostCtx);
        } else {
          return;
        }
      }
      if (hostCtx !== undefined) {
        await PreferencesManager.getInstance().init(hostCtx);
      }

      const expCats: CategoryItem[] = await this.repo.getCategoriesByType(TransactionType.EXPENSE);
      const incCats: CategoryItem[] = await this.repo.getCategoriesByType(TransactionType.INCOME);
      const accs: AccountItem[] = await this.repo.getAccounts();
      const notesMap: Map<number, string[]> = await PreferencesManager.getInstance().getUserCategoryNotesMap();
      if (seq !== this.loadSeq || this.isDisposed) {
        return;
      }
      this.expenseCategories = expCats;
      this.incomeCategories = incCats;
      this.accounts = accs;
      this.categoryNotesMap = notesMap;

      if (this.editingTransaction !== null) {
        if (!this.hasUserEditedType) {
          this.currentType = this.editingTransaction.transactionType;
        }
        if (!this.hasUserEditedAmount) {
          this.amountExpr = CalculatorUtils.evaluateToString(this.editingTransaction.amount.toFixed(2));
          this.isAmountPristine = true;
        }
        if (!this.hasUserEditedCategory) {
          this.selectedCategoryId = this.editingTransaction.categoryId;
          if (this.currentType !== TransactionType.TRANSFER) {
            this.ensureDefaultCategory();
          }
        }
        if (!this.hasUserEditedAccount) {
          this.selectedAccountId = this.hasAccountId(this.editingTransaction.accountId)
            ? this.editingTransaction.accountId
            : (this.accounts.length > 0 ? this.accounts[0].id : 0);
        }
        if (!this.hasUserEditedToAccount) {
          this.selectedToAccountId = this.editingTransaction.toAccountId;
        }
        if (!this.hasUserEditedNote) {
          this.noteText = this.editingTransaction.note;
          this.lastPickedChipNote = '';
        }
        if (!this.hasUserEditedDate) {
          this.occurredAt = this.editingTransaction.occurredAt;
        }
        this.ensureTransferAccountsValid();
      } else {
        if (!this.hasUserEditedType) {
          this.currentType = this.initialType;
        }
        if (!this.hasUserEditedAmount) {
          this.amountExpr = '0';
          this.isAmountPristine = true;
        }
        if (!this.hasUserEditedNote) {
          this.noteText = '';
          this.lastPickedChipNote = '';
        }
        if (!this.hasUserEditedDate) {
          this.occurredAt = Date.now();
        }
        if (!this.hasUserEditedCategory) {
          this.applyInitialCategoryIfMatch();
          this.ensureDefaultCategory();
        }
        const defaultAccId: number = await PreferencesManager.getInstance().getDefaultAccountId();
        if (seq !== this.loadSeq || this.isDisposed) {
          return;
        }
        if (!this.hasUserEditedAccount) {
          if (this.hasAccountId(defaultAccId)) {
            this.selectedAccountId = defaultAccId;
          } else if (this.accounts.length > 0) {
            this.selectedAccountId = this.accounts[0].id;
          }
        }
        this.ensureTransferAccountsValid();
      }
      this.refreshRecentNotesFromCache();
    } catch (_err) {
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: '加载记账基础数据失败，请重试', duration: 1800 });
      }
    }
  }

  private applyInitialCategoryIfMatch(): void {
    const presetName: string = this.initialCategoryName.trim();
    if (presetName.length === 0 || this.currentType === TransactionType.TRANSFER) {
      return;
    }
    const list: CategoryItem[] = this.getActiveCategories();
    for (let i: number = 0; i < list.length; i++) {
      if (list[i].name === presetName) {
        this.selectedCategoryId = list[i].id;
        return;
      }
    }
    for (let i: number = 0; i < list.length; i++) {
      if (list[i].name.indexOf(presetName) >= 0) {
        this.selectedCategoryId = list[i].id;
        return;
      }
    }
  }

  private clearAutoPickedNoteOnCategorySwitch(): void {
    if (this.editingTransaction === null &&
      this.lastPickedChipNote.length > 0 &&
      this.noteText === this.lastPickedChipNote) {
      this.noteText = '';
      this.lastPickedChipNote = '';
    }
  }

  private refreshRecentNotesFromCache(): void {
    const catId: number = this.currentType === TransactionType.TRANSFER ? 0 : this.selectedCategoryId;
    const list: string[] | undefined = this.categoryNotesMap.get(catId);
    if (list === undefined || list.length === 0) {
      this.recentNotes = [];
    } else {
      const copy: string[] = [];
      for (let i: number = 0; i < list.length; i++) {
        copy.push(list[i]);
      }
      this.recentNotes = copy;
    }
  }

  private async refreshRecentNotes(): Promise<void> {
    try {
      const map: Map<number, string[]> = await PreferencesManager.getInstance().getUserCategoryNotesMap();
      if (this.isDisposed) {
        return;
      }
      this.categoryNotesMap = map;
      this.refreshRecentNotesFromCache();
    } catch (_err) {
      // 忽略读取历史备注异常
    }
  }

  private getCurrentCategoryLabel(): string {
    if (this.currentType === TransactionType.TRANSFER) {
      return '转账';
    }
    const cats: CategoryItem[] = this.getActiveCategories();
    for (let i: number = 0; i < cats.length; i++) {
      if (cats[i].id === this.selectedCategoryId) {
        return cats[i].name;
      }
    }
    return '当前分类';
  }

  private async removeSavedHistoryNote(note: string): Promise<void> {
    if (this.isRemovingNote) {
      return;
    }
    this.isRemovingNote = true;
    try {
      const catId: number = this.currentType === TransactionType.TRANSFER ? 0 : this.selectedCategoryId;
      const map: Map<number, string[]> = await PreferencesManager.getInstance().removeUserCategoryNote(catId, note);
      if (this.isDisposed) {
        return;
      }
      this.categoryNotesMap = map;
      if (this.noteText === note && this.lastPickedChipNote === note) {
        this.noteText = '';
        this.lastPickedChipNote = '';
      }
      this.refreshRecentNotesFromCache();
      if (this.recentNotes.length === 0) {
        this.showNoteHistoryModal = false;
      }
    } catch (_err) {
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: '删除历史备注失败', duration: 1500 });
      }
    } finally {
      this.isRemovingNote = false;
    }
  }

  private hasAccountId(id: number): boolean {
    for (let i: number = 0; i < this.accounts.length; i++) {
      if (this.accounts[i].id === id) {
        return true;
      }
    }
    return false;
  }

  private ensureTransferAccountsValid(): void {
    if (this.accounts.length === 0) {
      return;
    }
    if (!this.hasAccountId(this.selectedAccountId)) {
      this.selectedAccountId = this.accounts[0].id;
    }
    if (!this.hasAccountId(this.selectedToAccountId) || this.selectedToAccountId === this.selectedAccountId) {
      for (let i: number = 0; i < this.accounts.length; i++) {
        if (this.accounts[i].id !== this.selectedAccountId) {
          this.selectedToAccountId = this.accounts[i].id;
          return;
        }
      }
      this.selectedToAccountId = this.accounts[0].id;
    }
  }

  private getAccountNameById(accountId: number): string {
    for (let i: number = 0; i < this.accounts.length; i++) {
      if (this.accounts[i].id === accountId) {
        return this.accounts[i].name;
      }
    }
    return '未选择';
  }

  private swapTransferAccounts(): void {
    if (this.accounts.length < 2) {
      this.getUIContext().getPromptAction().showToast({
        message: '至少需要 2 个账户才可互换转出与转入方向',
        duration: 1600
      });
      return;
    }
    const prevOut: number = this.selectedAccountId;
    this.selectedAccountId = this.selectedToAccountId;
    this.selectedToAccountId = prevOut;
    this.hasUserEditedAccount = true;
    this.hasUserEditedToAccount = true;
  }

  private getActiveCategories(): CategoryItem[] {
    return this.currentType === TransactionType.INCOME ? this.incomeCategories : this.expenseCategories;
  }

  private getCategoryGridRows(): number[][] {
    const cats: CategoryItem[] = this.getActiveCategories();
    const totalSlots: number = cats.length + 1; // 末尾保留「管理」入口
    const cols: number = 5;
    const rows: number[][] = [];
    for (let i: number = 0; i < totalSlots; i += cols) {
      const row: number[] = [];
      for (let c: number = 0; c < cols; c++) {
        row.push(i + c < totalSlots ? i + c : -1);
      }
      rows.push(row);
    }
    return rows;
  }

  private getCategoryRowKey(rowIdx: number): string {
    const cats: CategoryItem[] = this.getActiveCategories();
    const start: number = rowIdx * 5;
    let sig: string = `crow_${this.currentType}_${rowIdx}_${this.selectedCategoryId}_${cats.length}`;
    for (let c: number = 0; c < 5; c++) {
      const idx: number = start + c;
      if (idx < cats.length) {
        const cat: CategoryItem = cats[idx];
        sig += `|${cat.id}:${cat.name}:${cat.icon}:${cat.color}`;
      } else if (idx === cats.length) {
        sig += '|manage';
      }
    }
    return sig;
  }

  private getAccountGridRows(): number[][] {
    const cols: number = 3;
    const rows: number[][] = [];
    for (let i: number = 0; i < this.accounts.length; i += cols) {
      const row: number[] = [];
      for (let c: number = 0; c < cols; c++) {
        row.push(i + c < this.accounts.length ? i + c : -1);
      }
      rows.push(row);
    }
    return rows;
  }

  private getAccountRowKey(prefix: string, selectedId: number, rowIdx: number): string {
    const start: number = rowIdx * 3;
    let sig: string = `${prefix}_row_${rowIdx}_${selectedId}_${this.accounts.length}_${this.themePrimary}`;
    for (let c: number = 0; c < 3; c++) {
      const idx: number = start + c;
      if (idx < this.accounts.length) {
        const acc: AccountItem = this.accounts[idx];
        sig += `|${acc.id}:${acc.name}:${acc.icon}:${acc.color}`;
      }
    }
    return sig;
  }

  private ensureDefaultCategory(): void {
    if (this.currentType === TransactionType.TRANSFER) {
      this.selectedCategoryId = 0;
      return;
    }
    const list: CategoryItem[] = this.getActiveCategories();
    for (let i: number = 0; i < list.length; i++) {
      if (list[i].id === this.selectedCategoryId) {
        return;
      }
    }
    if (list.length > 0) {
      this.selectedCategoryId = list[0].id;
    }
  }

  private switchType(type: TransactionType): void {
    this.hasUserEditedType = true;
    this.clearAutoPickedNoteOnCategorySwitch();
    this.showNoteHistoryModal = false;
    this.currentType = type;
    if (type === TransactionType.TRANSFER) {
      this.selectedCategoryId = 0;
      this.ensureTransferAccountsValid();
    } else {
      this.ensureDefaultCategory();
    }
    this.refreshRecentNotesFromCache();
  }

  private getAccentColor(): ResourceColor {
    if (this.currentType === TransactionType.EXPENSE) {
      return $r('app.color.expense_color');
    }
    if (this.currentType === TransactionType.INCOME) {
      return $r('app.color.income_color');
    }
    return $r('app.color.transfer_color');
  }

  private getAccentSoftBg(): ResourceColor {
    if (this.currentType === TransactionType.EXPENSE) {
      return $r('app.color.danger_soft');
    }
    if (this.currentType === TransactionType.INCOME) {
      return $r('app.color.income_soft_bg');
    }
    return $r('app.color.transfer_soft_bg');
  }

  private getAccentBorderColor(): ResourceColor {
    if (this.currentType === TransactionType.EXPENSE) {
      return $r('app.color.expense_border');
    }
    if (this.currentType === TransactionType.INCOME) {
      return $r('app.color.income_border');
    }
    return $r('app.color.transfer_border');
  }

  private handleKeypadInput(key: string): void {
    this.hasUserEditedAmount = true;
    this.amountExpr = CalculatorUtils.appendKey(this.amountExpr, key);
    this.isAmountPristine = (key === 'AC' || key === 'C' || this.amountExpr === '0');
  }

  private getBaseCurrencyMeta(): CurrencyOptionMeta {
    return ExchangeRateManager.getBySymbol(this.currencySymbol);
  }

  private getInputCurrencyMeta(): CurrencyOptionMeta {
    return ExchangeRateManager.getByCode(this.inputCurrencyCode);
  }

  private isUsingForeignCurrency(): boolean {
    return this.getInputCurrencyMeta().code !== this.getBaseCurrencyMeta().code;
  }

  private getConvertedBaseAmount(rawAmount: number): number {
    if (!this.isUsingForeignCurrency()) {
      return rawAmount;
    }
    const customRates: Map<string, number> = ExchangeRateManager.parseCustomRatesJson(this.customRatesJson);
    return ExchangeRateManager.convertAmount(
      rawAmount,
      this.getInputCurrencyMeta().code,
      this.getBaseCurrencyMeta().code,
      customRates
    );
  }

  private getForeignPreviewText(): string {
    const inputMeta: CurrencyOptionMeta = this.getInputCurrencyMeta();
    const baseMeta: CurrencyOptionMeta = this.getBaseCurrencyMeta();
    const customRates: Map<string, number> = ExchangeRateManager.parseCustomRatesJson(this.customRatesJson);
    const rateHint: string = ExchangeRateManager.formatCardRateHint(inputMeta, baseMeta.code, customRates);
    const raw: number = CalculatorUtils.evaluate(this.amountExpr);
    if (raw > 0) {
      const converted: number = this.getConvertedBaseAmount(raw);
      return `${rateHint} · 折合 ${FormatUtils.formatCurrency(converted, baseMeta.symbol, false)}`;
    }
    return `外币记账（${rateHint}），保存自动折算为${baseMeta.name}`;
  }

  private openDateTimePicker(): void {
    this.showInputCurrencyPicker = false;
    this.showCategoryManager = false;
    this.showNoteHistoryModal = false;
    this.showDateTimePicker = true;
  }

  private openNoteHistoryModal(): void {
    this.showInputCurrencyPicker = false;
    this.showCategoryManager = false;
    this.showDateTimePicker = false;
    this.showNoteHistoryModal = true;
  }

  private async handlePrimarySubmit(keepOpen: boolean = false): Promise<void> {
    if (CalculatorUtils.hasPendingOperator(this.amountExpr)) {
      this.amountExpr = CalculatorUtils.evaluateToString(this.amountExpr);
      this.isAmountPristine = true;
      return;
    }

    const rawAmount: number = CalculatorUtils.evaluate(this.amountExpr);
    if (rawAmount <= 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请输入大于 0 的金额', duration: 1800 });
      return;
    }
    const usingForeign: boolean = this.isUsingForeignCurrency();
    const finalAmount: number = this.getConvertedBaseAmount(rawAmount);
    if (finalAmount <= 0) {
      this.getUIContext().getPromptAction().showToast({ message: '折算后金额过小，请检查输入或汇率', duration: 1800 });
      return;
    }
    if (this.selectedAccountId <= 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请先选择记账账户', duration: 1800 });
      return;
    }
    if (this.currentType === TransactionType.TRANSFER) {
      if (this.selectedToAccountId <= 0 || this.selectedToAccountId === this.selectedAccountId) {
        this.getUIContext().getPromptAction().showToast({ message: '转出与转入账户不能相同', duration: 1800 });
        return;
      }
    } else if (this.selectedCategoryId <= 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请选择记账分类', duration: 1800 });
      return;
    }

    if (this.isSaving) {
      return;
    }
    this.isSaving = true;
    try {
      const tx: TransactionItem = new TransactionItem();
      tx.id = this.editingTransaction !== null ? this.editingTransaction.id : 0;
      tx.transactionType = this.currentType;
      tx.amount = finalAmount;
      tx.categoryId = this.currentType === TransactionType.TRANSFER ? 0 : this.selectedCategoryId;
      tx.accountId = this.selectedAccountId;
      tx.toAccountId = this.currentType === TransactionType.TRANSFER ? this.selectedToAccountId : 0;
      const userTypedNote: string = this.noteText.trim();
      const historyNote: string = ExchangeRateManager.stripForeignAmountTag(userTypedNote);
      tx.note = usingForeign
        ? ExchangeRateManager.appendForeignAmountToNote(userTypedNote, rawAmount, this.getInputCurrencyMeta())
        : userTypedNote;
      tx.occurredAt = this.occurredAt;

      await this.repo.saveTransaction(tx);
      if (historyNote.length > 0) {
        const nextMap: Map<number, string[]> = await PreferencesManager.getInstance().recordUserCategoryNote(
          tx.categoryId,
          historyNote,
          10
        );
        if (!this.isDisposed) {
          this.categoryNotesMap = nextMap;
        }
      }
      if (this.isDisposed) {
        return;
      }
      this.onSaved();

      if (keepOpen && this.editingTransaction === null) {
        this.amountExpr = '0';
        this.isAmountPristine = true;
        this.inputCurrencyCode = this.getBaseCurrencyMeta().code;
        this.showInputCurrencyPicker = false;
        this.showDateTimePicker = false;
        this.showNoteHistoryModal = false;
        this.showCategoryManager = false;
        this.noteText = '';
        this.lastPickedChipNote = '';
        this.occurredAt = Date.now();
        await this.refreshRecentNotes();
        if (!this.isDisposed) {
          this.getUIContext().getPromptAction().showToast({
            message: '已记一笔，请继续记下一笔',
            duration: 1500
          });
        }
      } else {
        this.getUIContext().getPromptAction().showToast({
          message: this.editingTransaction !== null
            ? '账单已更新'
            : (usingForeign
              ? `已按汇率折算记账 ${FormatUtils.formatCurrency(finalAmount, this.currencySymbol, false)}`
              : '已记一笔'),
          duration: 1700
        });
        this.onDismiss();
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '保存失败，请重试';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
      }
    } finally {
      this.isSaving = false;
    }
  }

  @Builder
  private buildTypePill(label: string, type: TransactionType) {
    Text(label)
      .fontSize(14)
      .fontWeight(this.currentType === type ? FontWeight.Bold : FontWeight.Medium)
      .fontColor(this.currentType === type ? Color.White : $r('app.color.text_secondary'))
      .padding({ left: 14, right: 14, top: 7, bottom: 7 })
      .borderRadius(20)
      .backgroundColor(this.currentType === type ? this.getAccentColor() : Color.Transparent)
      .onClick(() => this.switchType(type))
  }

  @Builder
  private buildKeypadButton(label: string, key: string, isOperator: boolean = false) {
    Button(label, { type: ButtonType.Normal })
      .width('100%')
      .height(44)
      .borderRadius(12)
      .fontSize(isOperator ? 20 : 19)
      .fontWeight(FontWeight.Medium)
      .fontColor(isOperator ? this.themePrimary : $r('app.color.text_primary'))
      .backgroundColor($r('app.color.keypad_btn'))
      .onClick(() => this.handleKeypadInput(key))
  }

  build() {
    Stack() {
      Column() {
      // 顶部：标题栏与类型切换
      Row() {
        Text('取消')
          .fontSize(15)
          .fontColor($r('app.color.text_secondary'))
          .padding({ left: 4, right: 8, top: 6, bottom: 6 })
          .onClick(() => this.onDismiss())

        Row({ space: 4 }) {
          this.buildTypePill('支出', TransactionType.EXPENSE)
          this.buildTypePill('收入', TransactionType.INCOME)
          this.buildTypePill('转账', TransactionType.TRANSFER)
        }
        .padding(3)
        .borderRadius(24)
        .backgroundColor($r('app.color.bg_input'))

        if (this.editingTransaction === null) {
          Text('再记一笔')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.themePrimary)
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .borderRadius(14)
            .backgroundColor(this.themePrimarySoft)
            .enabled(!this.isSaving)
            .opacity(this.isSaving ? 0.5 : 1)
            .onClick(() => {
              this.handlePrimarySubmit(true);
            })
        } else {
          Text('编辑')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_tertiary'))
        }
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .alignItems(VerticalAlign.Center)
      .padding({ left: 16, right: 16, top: 10, bottom: 8 })

      Divider().color($r('app.color.divider')).strokeWidth(0.5)

      // 中部：分类网格（确定性 5 列行布局 + 顶对齐均衡间距）或 转账固定卡片式账户选择
      if (this.currentType === TransactionType.TRANSFER) {
        Scroll() {
          Column({ space: 10 }) {
            // 转出账户独立强调卡片（蓝色语义条 + 扣款标签 + 当前已选高亮）
            Column({ space: 10 }) {
              Row() {
                Row({ space: 6 }) {
                  Column()
                    .width(4)
                    .height(14)
                    .borderRadius(2)
                    .backgroundColor($r('app.color.transfer_color'))
                  Text('转出账户')
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                  Text('扣款')
                    .fontSize(10)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Color.White)
                    .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                    .borderRadius(6)
                    .backgroundColor($r('app.color.transfer_color'))
                }
                .alignItems(VerticalAlign.Center)

                Text(`已选：${this.getAccountNameById(this.selectedAccountId)}`)
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.transfer_color'))
                  .layoutWeight(1)
                  .textAlign(TextAlign.End)
                  .margin({ left: 8 })
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .width('100%')
              .justifyContent(FlexAlign.SpaceBetween)
              .alignItems(VerticalAlign.Center)
              .padding({ left: 10, right: 10, top: 7, bottom: 7 })
              .borderRadius(10)
              .backgroundColor($r('app.color.transfer_soft_bg'))
              .border({ width: 0.5, color: $r('app.color.transfer_border') })

              // 固定 3 列卡片式账户选择（无横向滚动）
              Column({ space: 8 }) {
                ForEach(this.getAccountGridRows(), (rowIndices: number[], rIdx: number) => {
                  Row({ space: 8 }) {
                    ForEach(rowIndices, (accIdx: number, cIdx: number) => {
                      if (accIdx >= 0 && accIdx < this.accounts.length) {
                        Row({ space: 5 }) {
                          AppIcon({
                            icon: this.accounts[accIdx].icon,
                            iconSize: 15,
                            tintColor: this.selectedAccountId === this.accounts[accIdx].id
                              ? Color.White
                              : this.accounts[accIdx].color
                          })
                          Text(this.accounts[accIdx].name)
                            .fontSize(12)
                            .fontWeight(
                              this.selectedAccountId === this.accounts[accIdx].id
                                ? FontWeight.Bold
                                : FontWeight.Medium
                            )
                            .fontColor(
                              this.selectedAccountId === this.accounts[accIdx].id
                                ? Color.White
                                : $r('app.color.text_primary')
                            )
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                        }
                        .layoutWeight(1)
                        .height(38)
                        .padding({ left: 8, right: 8 })
                        .borderRadius(10)
                        .justifyContent(FlexAlign.Center)
                        .alignItems(VerticalAlign.Center)
                        .backgroundColor(
                          this.selectedAccountId === this.accounts[accIdx].id
                            ? $r('app.color.transfer_color')
                            : $r('app.color.bg_input')
                        )
                        .border({
                          width: 1,
                          color: this.selectedAccountId === this.accounts[accIdx].id
                            ? $r('app.color.transfer_color')
                            : $r('app.color.divider')
                        })
                        .onClick(() => {
                          if (accIdx >= 0 && accIdx < this.accounts.length) {
                            this.selectedAccountId = this.accounts[accIdx].id;
                            this.hasUserEditedAccount = true;
                          }
                        })
                      } else {
                        Column()
                          .layoutWeight(1)
                          .height(38)
                      }
                    }, (accIdx: number, cIdx: number) => {
                      if (accIdx >= 0 && accIdx < this.accounts.length) {
                        const acc: AccountItem = this.accounts[accIdx];
                        return `src_${rIdx}_${cIdx}_${acc.id}_${acc.name}_${this.selectedAccountId === acc.id}`;
                      }
                      return `src_empty_${rIdx}_${cIdx}`;
                    })
                  }
                  .width('100%')
                }, (rowIndices: number[], rIdx: number) => this.getAccountRowKey('src', this.selectedAccountId, rIdx))
              }
              .width('100%')
            }
            .width('100%')
            .padding({ left: 10, right: 10, top: 10, bottom: 10 })
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_card_elevated'))
            .border({ width: 1, color: $r('app.color.divider') })

            // 资金划转方向摘要条 + 一键互换按钮
            Row({ space: 8 }) {
              Text(
                this.selectedAccountId === this.selectedToAccountId
                  ? '转出与转入账户相同，请重新选择'
                  : `${this.getAccountNameById(this.selectedAccountId)} → ${this.getAccountNameById(this.selectedToAccountId)}`
              )
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(
                  this.selectedAccountId === this.selectedToAccountId
                    ? $r('app.color.expense_color')
                    : $r('app.color.transfer_color')
                )
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              Row({ space: 4 }) {
                AppIcon({
                  icon: IconRegistry.UI_TRANSFER,
                  iconSize: 13,
                  tintColor: Color.White
                })
                Text('互换')
                  .fontSize(11)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
              }
              .padding({ left: 10, right: 10, top: 5, bottom: 5 })
              .borderRadius(9)
              .backgroundColor($r('app.color.transfer_color'))
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                this.swapTransferAccounts();
              })
            }
            .width('100%')
            .padding({ left: 12, right: 8, top: 6, bottom: 6 })
            .borderRadius(12)
            .backgroundColor(
              this.selectedAccountId === this.selectedToAccountId
                ? $r('app.color.danger_soft')
                : $r('app.color.bg_input')
            )
            .alignItems(VerticalAlign.Center)

            // 转入账户独立强调卡片（主题色语义条 + 入账标签 + 当前已选高亮）
            Column({ space: 10 }) {
              Row() {
                Row({ space: 6 }) {
                  Column()
                    .width(4)
                    .height(14)
                    .borderRadius(2)
                    .backgroundColor(this.themePrimary)
                  Text('转入账户')
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                  Text('入账')
                    .fontSize(10)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Color.White)
                    .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                    .borderRadius(6)
                    .backgroundColor(this.themePrimary)
                }
                .alignItems(VerticalAlign.Center)

                Text(`已选：${this.getAccountNameById(this.selectedToAccountId)}`)
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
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
              .padding({ left: 10, right: 10, top: 7, bottom: 7 })
              .borderRadius(10)
              .backgroundColor(this.themePrimarySoft)
              .border({ width: 0.5, color: this.themePrimary })

              // 固定 3 列卡片式账户选择（无横向滚动）
              Column({ space: 8 }) {
                ForEach(this.getAccountGridRows(), (rowIndices: number[], rIdx: number) => {
                  Row({ space: 8 }) {
                    ForEach(rowIndices, (accIdx: number, cIdx: number) => {
                      if (accIdx >= 0 && accIdx < this.accounts.length) {
                        Row({ space: 5 }) {
                          AppIcon({
                            icon: this.accounts[accIdx].icon,
                            iconSize: 15,
                            tintColor: this.selectedToAccountId === this.accounts[accIdx].id
                              ? Color.White
                              : this.accounts[accIdx].color
                          })
                          Text(this.accounts[accIdx].name)
                            .fontSize(12)
                            .fontWeight(
                              this.selectedToAccountId === this.accounts[accIdx].id
                                ? FontWeight.Bold
                                : FontWeight.Medium
                            )
                            .fontColor(
                              this.selectedToAccountId === this.accounts[accIdx].id
                                ? Color.White
                                : $r('app.color.text_primary')
                            )
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                        }
                        .layoutWeight(1)
                        .height(38)
                        .padding({ left: 8, right: 8 })
                        .borderRadius(10)
                        .justifyContent(FlexAlign.Center)
                        .alignItems(VerticalAlign.Center)
                        .backgroundColor(
                          this.selectedToAccountId === this.accounts[accIdx].id
                            ? this.themePrimary
                            : $r('app.color.bg_input')
                        )
                        .border({
                          width: 1,
                          color: this.selectedToAccountId === this.accounts[accIdx].id
                            ? this.themePrimary
                            : $r('app.color.divider')
                        })
                        .onClick(() => {
                          if (accIdx >= 0 && accIdx < this.accounts.length) {
                            this.selectedToAccountId = this.accounts[accIdx].id;
                            this.hasUserEditedToAccount = true;
                          }
                        })
                      } else {
                        Column()
                          .layoutWeight(1)
                          .height(38)
                      }
                    }, (accIdx: number, cIdx: number) => {
                      if (accIdx >= 0 && accIdx < this.accounts.length) {
                        const acc: AccountItem = this.accounts[accIdx];
                        return `dst_${rIdx}_${cIdx}_${acc.id}_${acc.name}_${this.selectedToAccountId === acc.id}_${this.themePrimary}`;
                      }
                      return `dst_empty_${rIdx}_${cIdx}`;
                    })
                  }
                  .width('100%')
                }, (rowIndices: number[], rIdx: number) => this.getAccountRowKey('dst', this.selectedToAccountId, rIdx))
              }
              .width('100%')
            }
            .width('100%')
            .padding({ left: 10, right: 10, top: 10, bottom: 10 })
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_card_elevated'))
            .border({ width: 1, color: $r('app.color.divider') })
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 10, bottom: 10 })
        }
        .align(Alignment.TopStart)
        .scrollBar(BarState.Off)
        .layoutWeight(1)
        .width('100%')
      } else {
        Column() {
          // 消费分类 / 收入分类标题行（与下方付款/收款账户样式完全一致）
          Row() {
            Row({ space: 6 }) {
              Column()
                .width(3.5)
                .height(12)
                .borderRadius(2)
                .backgroundColor(this.getAccentColor())
              Text(this.currentType === TransactionType.INCOME ? '收入分类' : '消费分类')
                .fontSize(13)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
            }
            .alignItems(VerticalAlign.Center)

            Text(`已选：${this.getCurrentCategoryLabel()}`)
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.themePrimary)
              .layoutWeight(1)
              .textAlign(TextAlign.End)
              .margin({ left: 8 })
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 8, bottom: 2 })
          .justifyContent(FlexAlign.SpaceBetween)
          .alignItems(VerticalAlign.Center)

          Scroll() {
            Column({ space: 6 }) {
              ForEach(this.getCategoryGridRows(), (rowSlots: number[], rIdx: number) => {
                Row({ space: 6 }) {
                  ForEach(rowSlots, (slotIdx: number, cIdx: number) => {
                    if (slotIdx >= 0 && slotIdx < this.getActiveCategories().length) {
                      Column({ space: 5 }) {
                        Stack({ alignContent: Alignment.Center }) {
                          Circle()
                            .width(42)
                            .height(42)
                            .fill(
                              this.selectedCategoryId === this.getActiveCategories()[slotIdx].id
                                ? this.getActiveCategories()[slotIdx].color
                                : $r('app.color.bg_input')
                            )
                          AppIcon({
                            icon: this.getActiveCategories()[slotIdx].icon,
                            iconSize: 20,
                            tintColor: this.selectedCategoryId === this.getActiveCategories()[slotIdx].id
                              ? Color.White
                              : this.getActiveCategories()[slotIdx].color
                          })
                        }

                        Text(this.getActiveCategories()[slotIdx].name)
                          .fontSize(12)
                          .fontWeight(
                            this.selectedCategoryId === this.getActiveCategories()[slotIdx].id
                              ? FontWeight.Bold
                              : FontWeight.Normal
                          )
                          .fontColor(
                            this.selectedCategoryId === this.getActiveCategories()[slotIdx].id
                              ? this.getActiveCategories()[slotIdx].color
                              : $r('app.color.text_secondary')
                          )
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }
                      .layoutWeight(1)
                      .padding({ top: 4, bottom: 4, left: 2, right: 2 })
                      .alignItems(HorizontalAlign.Center)
                      .onClick(() => {
                        const cats: CategoryItem[] = this.getActiveCategories();
                        if (slotIdx >= 0 && slotIdx < cats.length) {
                          this.hasUserEditedCategory = true;
                          if (this.selectedCategoryId !== cats[slotIdx].id) {
                            this.clearAutoPickedNoteOnCategorySwitch();
                            this.selectedCategoryId = cats[slotIdx].id;
                            this.refreshRecentNotesFromCache();
                          }
                        }
                      })
                    } else if (slotIdx === this.getActiveCategories().length) {
                      // 快捷入口：直接管理/改名/增删当前类型分类
                      Column({ space: 5 }) {
                        Stack({ alignContent: Alignment.Center }) {
                          Circle()
                            .width(42)
                            .height(42)
                            .fill($r('app.color.bg_input'))
                          AppIcon({
                            icon: IconRegistry.UI_SETTINGS,
                            iconSize: 19,
                            tintColor: $r('app.color.text_secondary')
                          })
                        }

                        Text('管理')
                          .fontSize(12)
                          .fontColor($r('app.color.text_secondary'))
                          .maxLines(1)
                      }
                      .layoutWeight(1)
                      .padding({ top: 4, bottom: 4, left: 2, right: 2 })
                      .alignItems(HorizontalAlign.Center)
                      .onClick(() => {
                        this.showInputCurrencyPicker = false;
                        this.showDateTimePicker = false;
                        this.showNoteHistoryModal = false;
                        this.showCategoryManager = true;
                      })
                    } else {
                      Column()
                        .layoutWeight(1)
                    }
                  }, (slotIdx: number, cIdx: number) => {
                    const cats: CategoryItem[] = this.getActiveCategories();
                    if (slotIdx >= 0 && slotIdx < cats.length) {
                      const cat: CategoryItem = cats[slotIdx];
                      return `cat_${rIdx}_${cIdx}_${cat.id}_${cat.name}_${cat.icon}_${cat.color}_${this.selectedCategoryId === cat.id}`;
                    }
                    return `cat_slot_${rIdx}_${cIdx}_${slotIdx}`;
                  })
                }
                .width('100%')
              }, (rowSlots: number[], rIdx: number) => this.getCategoryRowKey(rIdx))
            }
            .width('100%')
            .padding({ left: 14, right: 14, top: 4, bottom: 6 })
          }
          .align(Alignment.TopStart)
          .scrollBar(BarState.Off)
          .layoutWeight(1)
          .width('100%')
        }
        .layoutWeight(1)
        .width('100%')
      }

      // 资产账户固定卡片式网格（非转账模式下展示，确定性 3 列卡片排布，无横向滚动）
      if (this.currentType !== TransactionType.TRANSFER && this.accounts.length > 0) {
        Divider().color($r('app.color.divider')).strokeWidth(0.5)

        Column({ space: 6 }) {
          Row() {
            Row({ space: 6 }) {
              Column()
                .width(3.5)
                .height(12)
                .borderRadius(2)
                .backgroundColor(this.getAccentColor())
              Text(this.currentType === TransactionType.INCOME ? '收款账户' : '付款账户')
                .fontSize(13)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
            }
            .alignItems(VerticalAlign.Center)

            Text(`已选：${this.getAccountNameById(this.selectedAccountId)}`)
              .fontSize(11)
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

          ForEach(this.getAccountGridRows(), (rowIndices: number[], rIdx: number) => {
            Row({ space: 8 }) {
              ForEach(rowIndices, (accIdx: number, cIdx: number) => {
                if (accIdx >= 0 && accIdx < this.accounts.length) {
                  Row({ space: 5 }) {
                    AppIcon({
                      icon: this.accounts[accIdx].icon,
                      iconSize: 15,
                      tintColor: this.selectedAccountId === this.accounts[accIdx].id
                        ? Color.White
                        : this.accounts[accIdx].color
                    })
                    Text(this.accounts[accIdx].name)
                      .fontSize(12)
                      .fontWeight(
                        this.selectedAccountId === this.accounts[accIdx].id
                          ? FontWeight.Bold
                          : FontWeight.Medium
                      )
                      .fontColor(
                        this.selectedAccountId === this.accounts[accIdx].id
                          ? Color.White
                          : $r('app.color.text_primary')
                      )
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .layoutWeight(1)
                  .height(36)
                  .padding({ left: 8, right: 8 })
                  .borderRadius(10)
                  .justifyContent(FlexAlign.Center)
                  .alignItems(VerticalAlign.Center)
                  .backgroundColor(
                    this.selectedAccountId === this.accounts[accIdx].id
                      ? this.themePrimary
                      : $r('app.color.bg_input')
                  )
                  .border({
                    width: 1,
                    color: this.selectedAccountId === this.accounts[accIdx].id
                      ? this.themePrimary
                      : $r('app.color.divider')
                  })
                  .onClick(() => {
                    if (accIdx >= 0 && accIdx < this.accounts.length) {
                      this.selectedAccountId = this.accounts[accIdx].id;
                      this.hasUserEditedAccount = true;
                    }
                  })
                } else {
                  Column()
                    .layoutWeight(1)
                    .height(36)
                }
              }, (accIdx: number, cIdx: number) => {
                if (accIdx >= 0 && accIdx < this.accounts.length) {
                  const acc: AccountItem = this.accounts[accIdx];
                  return `quick_acc_${rIdx}_${cIdx}_${acc.id}_${acc.name}_${this.selectedAccountId === acc.id}_${this.themePrimary}`;
                }
                return `quick_acc_empty_${rIdx}_${cIdx}`;
              })
            }
            .width('100%')
          }, (rowIndices: number[], rIdx: number) => this.getAccountRowKey('quick', this.selectedAccountId, rIdx))
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 6, bottom: 7 })
      } else if (this.currentType !== TransactionType.TRANSFER && this.accounts.length === 0) {
        Divider().color($r('app.color.divider')).strokeWidth(0.5)
        Row() {
          Text('暂无可用账户，请先在「资产」页创建账户')
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 8, bottom: 8 })
      }

      Divider().color($r('app.color.divider')).strokeWidth(0.5)

      // 金额显示条（紧贴记账时间与键盘上方，同色浅底+同色边框，默认显示两位小数 0.00，左侧币种胶囊支持外币按离线汇率实时折算）
      Column() {
        Column({ space: 6 }) {
          Row() {
            Row({ space: 3 }) {
              Text(this.getInputCurrencyMeta().symbol)
                .fontSize(this.getInputCurrencyMeta().symbol.length >= 3 ? 16 : 20)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.isUsingForeignCurrency() ? this.themePrimary : this.getAccentColor())
              AppIcon({
                icon: IconRegistry.UI_ARROW_DOWN,
                iconSize: 12,
                tintColor: this.isUsingForeignCurrency() ? this.themePrimary : this.getAccentColor()
              })
            }
            .height(32)
            .padding({ left: 9, right: 7 })
            .borderRadius(9)
            .backgroundColor(this.isUsingForeignCurrency() ? this.themePrimarySoft : $r('app.color.bg_card'))
            .border({
              width: 0.6,
              color: this.isUsingForeignCurrency() ? this.themePrimary : this.getAccentBorderColor()
            })
            .alignItems(VerticalAlign.Center)
            .margin({ right: 8 })
            .onClick(() => {
              this.showInputCurrencyPicker = !this.showInputCurrencyPicker;
            })

            Text(CalculatorUtils.formatDisplayExpression(this.amountExpr, this.isAmountPristine))
              .fontSize(30)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.getAccentColor())
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
              .textAlign(TextAlign.End)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          // 外币输入实时汇率折算条
          if (this.isUsingForeignCurrency()) {
            Row({ space: 8 }) {
              Text(this.getForeignPreviewText())
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.themePrimary)
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              Text('切回主币种')
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                .borderRadius(7)
                .backgroundColor($r('app.color.bg_card'))
                .onClick(() => {
                  this.inputCurrencyCode = this.getBaseCurrencyMeta().code;
                  this.showInputCurrencyPicker = false;
                })
            }
            .width('100%')
            .padding({ left: 10, right: 8, top: 5, bottom: 5 })
            .borderRadius(9)
            .backgroundColor($r('app.color.bg_card'))
            .alignItems(VerticalAlign.Center)
          }

          // 内联 4×2 币种快选格（无横向滚动，点选即切外币按汇率折算）
          if (this.showInputCurrencyPicker) {
            Column({ space: 6 }) {
              ForEach(QUICK_CURRENCY_ROWS, (rowIndices: number[], rIdx: number) => {
                Row({ space: 6 }) {
                  ForEach(rowIndices, (optIdx: number) => {
                    Text(`${CURRENCY_OPTIONS[optIdx].symbol} ${CURRENCY_OPTIONS[optIdx].name}`)
                      .layoutWeight(1)
                      .height(30)
                      .textAlign(TextAlign.Center)
                      .fontSize(11)
                      .fontWeight(
                        this.inputCurrencyCode === CURRENCY_OPTIONS[optIdx].code ? FontWeight.Bold : FontWeight.Medium
                      )
                      .fontColor(
                        this.inputCurrencyCode === CURRENCY_OPTIONS[optIdx].code
                          ? Color.White
                          : $r('app.color.text_primary')
                      )
                      .borderRadius(8)
                      .backgroundColor(
                        this.inputCurrencyCode === CURRENCY_OPTIONS[optIdx].code
                          ? this.themePrimary
                          : $r('app.color.bg_card')
                      )
                      .maxLines(1)
                      .minFontSize(9.5)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .onClick(() => {
                        this.inputCurrencyCode = CURRENCY_OPTIONS[optIdx].code;
                        this.showInputCurrencyPicker = false;
                      })
                  }, (optIdx: number) =>
                    `qcur_${optIdx}_${this.inputCurrencyCode === CURRENCY_OPTIONS[optIdx].code}_${this.themePrimary}`
                  )
                }
                .width('100%')
              }, (_row: number[], rIdx: number) => `qcur_row_${rIdx}_${this.inputCurrencyCode}_${this.themePrimary}`)
            }
            .width('100%')
            .padding({ top: 4, bottom: 2 })
          }
        }
        .width('100%')
        .padding({ left: 10, right: 12, top: 7, bottom: 7 })
        .borderRadius(12)
        .backgroundColor(this.getAccentSoftBg())
        .border({ width: 1.2, color: this.getAccentBorderColor() })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 6, bottom: 6 })
      .backgroundColor($r('app.color.bg_card'))

      // 日期时间选择单独占一整行（默认当日当时，点选弹窗无滚轮，行高与下方备注栏统一为 38vp）
      Row() {
        Row() {
          Row({ space: 6 }) {
            AppIcon({
              icon: IconRegistry.UI_CALENDAR,
              iconSize: 15,
              tintColor: this.themePrimary
            })
            Text('记账时间')
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
          }
          .alignItems(VerticalAlign.Center)

          Row({ space: 4 }) {
            Text(`${DateUtils.formatShortDate(this.occurredAt)} ${DateUtils.formatTimeHm(this.occurredAt)}`)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
            AppIcon({
              icon: IconRegistry.UI_ARROW_DOWN,
              iconSize: 14,
              tintColor: this.themePrimary
            })
          }
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .height(38)
        .justifyContent(FlexAlign.SpaceBetween)
        .alignItems(VerticalAlign.Center)
        .padding({ left: 12, right: 12 })
        .borderRadius(10)
        .backgroundColor($r('app.color.bg_input'))
        .onClick(() => this.openDateTimePicker())
      }
      .width('100%')
      .padding({ left: 16, right: 16 })
      .margin({ bottom: 6 })

      // 备注输入行（无固定默认文字、无横排预设条；行高 38vp 与记账时间一致，仅保存过备注时显示「历史 ▾」）
      Row({ space: 8 }) {
        TextInput({ placeholder: '添加备注（选填）', text: this.noteText })
          .layoutWeight(1)
          .height(38)
          .fontSize(13)
          .fontColor($r('app.color.text_primary'))
          .placeholderColor($r('app.color.text_tertiary'))
          .backgroundColor($r('app.color.bg_input'))
          .borderRadius(10)
          .padding({ left: 12, right: 12, top: 0, bottom: 0 })
          .maxLength(40)
          .onChange((val: string) => {
            this.noteText = val;
            this.hasUserEditedNote = true;
            if (val !== this.lastPickedChipNote) {
              this.lastPickedChipNote = '';
            }
          })

        if (this.recentNotes.length > 0) {
          Row({ space: 3 }) {
            Text('历史')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.themePrimary)
            AppIcon({
              icon: IconRegistry.UI_ARROW_DOWN,
              iconSize: 12,
              tintColor: this.themePrimary
            })
          }
          .height(38)
          .padding({ left: 10, right: 8 })
          .borderRadius(10)
          .backgroundColor(this.themePrimarySoft)
          .alignItems(VerticalAlign.Center)
          .onClick(() => this.openNoteHistoryModal())
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, bottom: 8 })
      .alignItems(VerticalAlign.Center)

      // 4x4 内置加减计算器键盘
      Column({ space: 7 }) {
        Row({ space: 7 }) {
          Column() { this.buildKeypadButton('7', '7') }.layoutWeight(1)
          Column() { this.buildKeypadButton('8', '8') }.layoutWeight(1)
          Column() { this.buildKeypadButton('9', '9') }.layoutWeight(1)
          Column() { this.buildKeypadButton('⌫', 'BACKSPACE', true) }.layoutWeight(1)
        }.width('100%')

        Row({ space: 7 }) {
          Column() { this.buildKeypadButton('4', '4') }.layoutWeight(1)
          Column() { this.buildKeypadButton('5', '5') }.layoutWeight(1)
          Column() { this.buildKeypadButton('6', '6') }.layoutWeight(1)
          Column() { this.buildKeypadButton('+', '+', true) }.layoutWeight(1)
        }.width('100%')

        Row({ space: 7 }) {
          Column() { this.buildKeypadButton('1', '1') }.layoutWeight(1)
          Column() { this.buildKeypadButton('2', '2') }.layoutWeight(1)
          Column() { this.buildKeypadButton('3', '3') }.layoutWeight(1)
          Column() { this.buildKeypadButton('-', '-', true) }.layoutWeight(1)
        }.width('100%')

        Row({ space: 7 }) {
          Column() { this.buildKeypadButton('C', 'AC', true) }.layoutWeight(1)
          Column() { this.buildKeypadButton('0', '0') }.layoutWeight(1)
          Column() { this.buildKeypadButton('.', '.') }.layoutWeight(1)
          Column() {
            Button(
              CalculatorUtils.hasPendingOperator(this.amountExpr)
                ? '='
                : (this.editingTransaction !== null ? '保存' : '完成'),
              { type: ButtonType.Normal }
            )
              .width('100%')
              .height(44)
              .borderRadius(12)
              .fontSize(17)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .backgroundColor(this.getAccentColor())
              .enabled(!this.isSaving)
              .onClick(() => {
                this.handlePrimarySubmit();
              })
          }.layoutWeight(1)
        }.width('100%')
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 9, bottom: this.getBottomSafePadding() })
      .backgroundColor($r('app.color.keypad_bg'))
    }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_card'))
      .zIndex(1)

      if (this.showCategoryManager) {
        CategoryManageSheet({
          initialType: this.currentType,
          onDismiss: () => {
            this.showCategoryManager = false;
            this.reloadCategoriesAfterManage();
          }
        })
          .zIndex(50)
      }

      if (this.showDateTimePicker) {
        DateTimeGridPickerModal({
          initialTimestamp: this.occurredAt,
          onConfirm: (ts: number) => {
            this.occurredAt = ts;
            this.hasUserEditedDate = true;
            this.showDateTimePicker = false;
          },
          onCancel: () => {
            this.showDateTimePicker = false;
          }
        })
          .zIndex(60)
      }

      // 当前分类历史备注选择弹窗（仅展示用户亲手填写保存过的备注，支持一键填入与单条移除）
      if (this.showNoteHistoryModal && this.recentNotes.length > 0) {
        Stack({ alignContent: Alignment.Center }) {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor('#73000000')
            .hitTestBehavior(HitTestMode.Block)
            .onClick(() => {
              this.showNoteHistoryModal = false;
            })

          Column() {
            Row() {
              Text(`「${this.getCurrentCategoryLabel()}」历史备注`)
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              Stack({ alignContent: Alignment.Center }) {
                Circle()
                  .width(26)
                  .height(26)
                  .fill($r('app.color.bg_input'))
                AppIcon({
                  icon: IconRegistry.UI_CLOSE,
                  iconSize: 14,
                  tintColor: $r('app.color.text_tertiary')
                })
              }
              .onClick(() => {
                this.showNoteHistoryModal = false;
              })
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            .alignItems(VerticalAlign.Center)
            .padding({ left: 16, right: 16, top: 14, bottom: 10 })

            Divider().color($r('app.color.divider')).strokeWidth(0.5)

            Scroll() {
              Column({ space: 8 }) {
                ForEach(this.recentNotes, (noteItem: string) => {
                  Row({ space: 8 }) {
                    Text(noteItem)
                      .fontSize(14)
                      .fontWeight(this.noteText === noteItem ? FontWeight.Bold : FontWeight.Normal)
                      .fontColor(this.noteText === noteItem ? this.themePrimary : $r('app.color.text_primary'))
                      .layoutWeight(1)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .padding({ top: 10, bottom: 10 })
                      .onClick(() => {
                        this.noteText = noteItem;
                        this.hasUserEditedNote = true;
                        this.lastPickedChipNote = noteItem;
                        this.showNoteHistoryModal = false;
                      })

                    Row() {
                      AppIcon({
                        icon: IconRegistry.UI_CLOSE,
                        iconSize: 13,
                        tintColor: $r('app.color.text_tertiary')
                      })
                    }
                      .width(24)
                      .height(24)
                      .justifyContent(FlexAlign.Center)
                      .alignItems(VerticalAlign.Center)
                      .borderRadius(12)
                      .backgroundColor($r('app.color.bg_card'))
                      .onClick(() => {
                        this.removeSavedHistoryNote(noteItem);
                      })
                  }
                  .width('100%')
                  .padding({ left: 12, right: 10 })
                  .borderRadius(10)
                  .backgroundColor(
                    this.noteText === noteItem ? this.themePrimarySoft : $r('app.color.bg_input')
                  )
                  .alignItems(VerticalAlign.Center)
                }, (noteItem: string) => `hist_${this.currentType}_${this.selectedCategoryId}_${noteItem}_${this.noteText === noteItem}`)
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 12, bottom: 16 })
            }
            .align(Alignment.TopStart)
            .scrollBar(BarState.Off)
            .constraintSize({ maxHeight: 260 })
            .width('100%')
          }
          .width('86%')
          .constraintSize({ maxWidth: 400, maxHeight: '62%' })
          .borderRadius(18)
          .backgroundColor($r('app.color.bg_card'))
          .shadow({ radius: 24, color: '#33000000', offsetX: 0, offsetY: 8 })
          .clip(true)
          .onClick(() => {})
        }
        .width('100%')
        .height('100%')
        .zIndex(65)
      }
    }
    .width('100%')
    .height('100%')
  }
}
