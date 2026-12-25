import { AppConstants } from '../common/constants/AppConstants';
import { DateUtils } from '../common/utils/DateUtils';
import { FormatUtils } from '../common/utils/FormatUtils';
import { LedgerRepository } from '../data/LedgerRepository';
import { RdbHelper } from '../data/RdbHelper';
import { BudgetProgress } from '../model/BudgetModel';
import { CategoryItem } from '../model/CategoryModel';
import { TransactionType } from '../model/TransactionModel';
import { AppIcon } from './AppIcon';

/**
 * 月度预算配置半模态组件：支持当月总预算与分类预算管理
 */
@Component
export struct BudgetEditSheet {
  @Prop year: number = new Date().getFullYear();
  @Prop month: number = new Date().getMonth() + 1;
  onDismiss: () => void = () => {};

  @StorageProp(AppConstants.KEY_CURRENCY_SYMBOL) currencySymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;
  @StorageProp(AppConstants.KEY_HIDE_AMOUNT) hideAmount: boolean = false;
  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';

  @State totalBudgetInput: string = '';
  @State totalProgress: BudgetProgress = new BudgetProgress();
  @State categoryBudgets: BudgetProgress[] = [];
  @State expenseCategories: CategoryItem[] = [];
  @State selectedCategoryId: number = 0;
  @State categoryBudgetInput: string = '';
  @State isSaving: boolean = false;

  private repo: LedgerRepository = LedgerRepository.getInstance();
  private loadSeq: number = 0;
  private isDisposed: boolean = false;
  private readonly quickPresets: number[] = [2000, 3000, 5000, 8000, 12000];

  aboutToAppear(): void {
    this.isDisposed = false;
    this.loadBudgetData(true, true);
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
  }

  private async loadBudgetData(
    refreshTotalInput: boolean = true,
    refreshCategoryInput: boolean = true
  ): Promise<void> {
    if (!RdbHelper.getInstance().isReady()) {
      return;
    }
    const seq: number = ++this.loadSeq;
    try {
      const nextTotal: BudgetProgress = await this.repo.getMonthlyBudgetProgress(this.year, this.month);
      const nextCatBudgets: BudgetProgress[] = await this.repo.getCategoryBudgetProgressList(this.year, this.month);
      const nextExpCats: CategoryItem[] = await this.repo.getCategoriesByType(TransactionType.EXPENSE);
      if (seq !== this.loadSeq || this.isDisposed) {
        return;
      }
      this.totalProgress = nextTotal;
      if (refreshTotalInput) {
        this.totalBudgetInput = this.formatEditableAmount(this.totalProgress.budgetAmount);
      }
      this.categoryBudgets = nextCatBudgets;
      this.expenseCategories = nextExpCats;

      let selectedExists: boolean = false;
      for (let i: number = 0; i < this.expenseCategories.length; i++) {
        if (this.expenseCategories[i].id === this.selectedCategoryId) {
          selectedExists = true;
          break;
        }
      }
      let selectionChanged: boolean = false;
      if (!selectedExists && this.expenseCategories.length > 0) {
        this.selectedCategoryId = this.expenseCategories[0].id;
        selectionChanged = true;
      }
      if (refreshCategoryInput || selectionChanged) {
        this.categoryBudgetInput = this.formatEditableAmount(this.getCategoryBudgetAmount(this.selectedCategoryId));
      }
    } catch (_err) {
      // 忽略瞬态查询异常
    }
  }

  private formatEditableAmount(amount: number): string {
    if (amount <= 0) {
      return '';
    }
    if (Math.abs(amount - Math.round(amount)) < 0.005) {
      return Math.round(amount).toFixed(0);
    }
    return amount.toFixed(2);
  }

  private getCategoryBudgetAmount(categoryId: number): number {
    for (let i: number = 0; i < this.categoryBudgets.length; i++) {
      if (this.categoryBudgets[i].categoryId === categoryId) {
        return this.categoryBudgets[i].budgetAmount;
      }
    }
    return 0;
  }

  private hasCategoryBudget(categoryId: number): boolean {
    return this.getCategoryBudgetAmount(categoryId) > 0;
  }

  private getSelectedCategoryName(): string {
    for (let i: number = 0; i < this.expenseCategories.length; i++) {
      if (this.expenseCategories[i].id === this.selectedCategoryId) {
        return this.expenseCategories[i].name;
      }
    }
    return '该分类';
  }

  private selectCategory(categoryId: number): void {
    this.selectedCategoryId = categoryId;
    this.categoryBudgetInput = this.formatEditableAmount(this.getCategoryBudgetAmount(categoryId));
  }

  private getCategoryChipBg(cat: CategoryItem): ResourceColor {
    if (this.selectedCategoryId === cat.id) {
      return cat.color;
    }
    if (this.hasCategoryBudget(cat.id)) {
      return $r('app.color.budget_configured_bg');
    }
    return $r('app.color.bg_input');
  }

  private getCategoryChipBorder(cat: CategoryItem): ResourceColor {
    if (this.selectedCategoryId === cat.id) {
      return cat.color;
    }
    if (this.hasCategoryBudget(cat.id)) {
      return $r('app.color.budget_configured_border');
    }
    return Color.Transparent;
  }

  private getExpenseCategoryGridRows(): CategoryItem[][] {
    const cols: number = 3;
    const rows: CategoryItem[][] = [];
    for (let i: number = 0; i < this.expenseCategories.length; i += cols) {
      const row: CategoryItem[] = [];
      for (let j: number = 0; j < cols && (i + j) < this.expenseCategories.length; j++) {
        row.push(this.expenseCategories[i + j]);
      }
      rows.push(row);
    }
    return rows;
  }

  private getTrailingSpacerIndices(rowLen: number): number[] {
    const res: number[] = [];
    for (let i: number = rowLen; i < 3; i++) {
      res.push(i);
    }
    return res;
  }

  private buildCategoryCellKey(cat: CategoryItem): string {
    const configured: number = this.getCategoryBudgetAmount(cat.id);
    return `bcat_${cat.id}_${cat.name}_${cat.icon}_${cat.color}_${this.selectedCategoryId === cat.id}_${configured}_${this.currencySymbol}_${this.themePrimary}`;
  }

  private buildCategoryRowKey(row: CategoryItem[], rowIdx: number): string {
    let key: string = `brow_${rowIdx}_${this.selectedCategoryId}_${this.currencySymbol}_${this.themePrimary}`;
    for (let i: number = 0; i < row.length; i++) {
      const c: CategoryItem = row[i];
      key += `|${c.id}:${c.name}:${c.icon}:${c.color}:${this.getCategoryBudgetAmount(c.id)}`;
    }
    return key;
  }

  private async saveTotalBudget(): Promise<void> {
    if (this.isSaving) {
      return;
    }
    const raw: string = this.totalBudgetInput.trim();
    if (raw.length > 0 && !/^\d+(?:\.\d{1,2})?$/.test(raw)) {
      this.getUIContext().getPromptAction().showToast({ message: '请输入有效的非负预算金额（最多两位小数）', duration: 1800 });
      return;
    }
    const amount: number = raw.length === 0 ? 0 : FormatUtils.parseAmount(raw);
    if (amount < 0) {
      this.getUIContext().getPromptAction().showToast({ message: '预算金额不能为负数', duration: 1800 });
      return;
    }
    this.isSaving = true;
    try {
      await this.repo.saveBudget(this.year, this.month, 0, amount);
      await this.loadBudgetData(true, false);
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: amount > 0 ? '月度总预算已更新' : '已清除本月总预算',
          duration: 1600
        });
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '保存月度预算失败';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 1800 });
      }
    } finally {
      this.isSaving = false;
    }
  }

  private async saveCategoryBudget(): Promise<void> {
    if (this.isSaving) {
      return;
    }
    if (this.selectedCategoryId <= 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请选择支出分类', duration: 1600 });
      return;
    }
    const raw: string = this.categoryBudgetInput.trim();
    if (raw.length > 0 && !/^\d+(?:\.\d{1,2})?$/.test(raw)) {
      this.getUIContext().getPromptAction().showToast({ message: '请输入有效的分类预算金额（最多两位小数）', duration: 1800 });
      return;
    }
    const amount: number = raw.length === 0 ? 0 : FormatUtils.parseAmount(raw);
    if (amount <= 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请输入大于 0 的分类预算金额', duration: 1600 });
      return;
    }
    this.isSaving = true;
    try {
      await this.repo.saveBudget(this.year, this.month, this.selectedCategoryId, amount);
      await this.loadBudgetData(false, true);
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: '分类预算已保存', duration: 1500 });
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '保存分类预算失败';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 1800 });
      }
    } finally {
      this.isSaving = false;
    }
  }

  private async removeCategoryBudget(categoryId: number): Promise<void> {
    if (this.isSaving) {
      return;
    }
    this.isSaving = true;
    try {
      await this.repo.saveBudget(this.year, this.month, categoryId, 0);
      await this.loadBudgetData(false, categoryId === this.selectedCategoryId);
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: '已移除该分类预算', duration: 1500 });
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '移除分类预算失败';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 1800 });
      }
    } finally {
      this.isSaving = false;
    }
  }

  build() {
    Column() {
      // 标题栏
      Row() {
        Text(`${DateUtils.formatYearMonthLabel(this.year, this.month)}预算管理`)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text('完成')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.themePrimary)
          .padding({ left: 10, top: 4, bottom: 4 })
          .onClick(() => this.onDismiss())
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .padding({ left: 20, right: 20, top: 16, bottom: 12 })

      Scroll() {
        Column({ space: 16 }) {
          // 月度总预算设置卡片
          Column({ space: 12 }) {
            Row({ space: 8 }) {
              Text('月度总预算')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
                .maxLines(1)
              Text(`本月已支出 ${FormatUtils.formatCurrency(this.totalProgress.spentAmount, this.currencySymbol, this.hideAmount)}`)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .flexShrink(1)
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)

            Row({ space: 10 }) {
              TextInput({ placeholder: '输入预算金额（0 表示不设限）', text: this.totalBudgetInput })
                .type(InputType.NUMBER_DECIMAL)
                .maxLength(12)
                .layoutWeight(1)
                .height(42)
                .borderRadius(10)
                .backgroundColor($r('app.color.bg_input'))
                .fontColor($r('app.color.text_primary'))
                .padding({ left: 12, right: 12 })
                .onChange((val: string) => {
                  this.totalBudgetInput = val;
                })

              Button('保存')
                .height(42)
                .padding({ left: 18, right: 18 })
                .borderRadius(10)
                .fontSize(14)
                .fontColor(Color.White)
                .backgroundColor(this.themePrimary)
                .enabled(!this.isSaving)
                .onClick(() => this.saveTotalBudget())
            }
            .width('100%')

            // 快捷金额预设（单行 5 等分布局，零横向滚动）
            Row({ space: 6 }) {
              ForEach(this.quickPresets, (preset: number) => {
                Text(`${this.currencySymbol}${preset}`)
                  .layoutWeight(1)
                  .textAlign(TextAlign.Center)
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.themePrimary)
                  .padding({ top: 6, bottom: 6 })
                  .borderRadius(12)
                  .backgroundColor(this.themePrimarySoft)
                  .maxLines(1)
                  .onClick(() => {
                    this.totalBudgetInput = `${preset}`;
                  })
              }, (preset: number) => `preset_${preset}_${this.currencySymbol}_${this.themePrimary}`)
            }
            .width('100%')
          }
          .width('100%')
          .padding(16)
          .borderRadius(16)
          .backgroundColor($r('app.color.bg_card_elevated'))

          // 添加/更新分类预算卡片（全部支出分类固定 3 列网格全显示 + 已设置分类异色填充区分）
          Column({ space: 12 }) {
            Row() {
              Text('分类专项预算')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))

              Row({ space: 6 }) {
                Row({ space: 4 }) {
                  Column()
                    .width(7)
                    .height(7)
                    .borderRadius(4)
                    .backgroundColor($r('app.color.budget_configured_border'))
                  Text(`已设 ${this.categoryBudgets.length} 项`)
                    .fontSize(10)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.budget_configured_text'))
                }
                .padding({ left: 7, right: 7, top: 3, bottom: 3 })
                .borderRadius(10)
                .backgroundColor($r('app.color.budget_configured_bg'))
                .border({ width: 0.5, color: $r('app.color.budget_configured_border') })
                .alignItems(VerticalAlign.Center)

                Row({ space: 4 }) {
                  Column()
                    .width(7)
                    .height(7)
                    .borderRadius(4)
                    .backgroundColor($r('app.color.text_tertiary'))
                  Text('未设')
                    .fontSize(10)
                    .fontColor($r('app.color.text_tertiary'))
                }
                .padding({ left: 6, right: 6, top: 3, bottom: 3 })
                .borderRadius(10)
                .backgroundColor($r('app.color.bg_input'))
                .alignItems(VerticalAlign.Center)
              }
              .alignItems(VerticalAlign.Center)
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            .alignItems(VerticalAlign.Center)

            // 全量支出分类 3 列确定性网格（无横向滚动，点击即回填当前预算值）
            Column({ space: 8 }) {
              ForEach(this.getExpenseCategoryGridRows(), (row: CategoryItem[], rowIdx: number) => {
                Row({ space: 8 }) {
                  ForEach(row, (cat: CategoryItem) => {
                    Column({ space: 3 }) {
                      Row({ space: 4 }) {
                        AppIcon({
                          icon: cat.icon,
                          iconSize: 14,
                          tintColor: this.selectedCategoryId === cat.id ? Color.White : cat.color
                        })
                        Text(cat.name)
                          .fontSize(12)
                          .fontWeight(
                            this.selectedCategoryId === cat.id || this.hasCategoryBudget(cat.id)
                              ? FontWeight.Medium
                              : FontWeight.Normal
                          )
                          .fontColor(
                            this.selectedCategoryId === cat.id
                              ? Color.White
                              : $r('app.color.text_primary')
                          )
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }
                      .alignItems(VerticalAlign.Center)
                      .justifyContent(FlexAlign.Center)

                      Text(
                        this.hasCategoryBudget(cat.id)
                          ? (this.hideAmount
                            ? `${this.currencySymbol}****`
                            : `${this.currencySymbol}${FormatUtils.formatCompact(this.getCategoryBudgetAmount(cat.id))}`)
                          : '未设置'
                      )
                        .fontSize(10)
                        .fontWeight(this.hasCategoryBudget(cat.id) ? FontWeight.Medium : FontWeight.Normal)
                        .fontColor(
                          this.selectedCategoryId === cat.id
                            ? '#EEFFFFFF'
                            : (this.hasCategoryBudget(cat.id)
                              ? $r('app.color.budget_configured_text')
                              : $r('app.color.text_tertiary'))
                        )
                        .maxLines(1)
                    }
                    .layoutWeight(1)
                    .padding({ left: 6, right: 6, top: 8, bottom: 7 })
                    .borderRadius(12)
                    .backgroundColor(this.getCategoryChipBg(cat))
                    .border({ width: 1, color: this.getCategoryChipBorder(cat) })
                    .alignItems(HorizontalAlign.Center)
                    .justifyContent(FlexAlign.Center)
                    .onClick(() => {
                      this.selectCategory(cat.id);
                    })
                  }, (cat: CategoryItem) => this.buildCategoryCellKey(cat))

                  ForEach(this.getTrailingSpacerIndices(row.length), (spIdx: number) => {
                    Column()
                      .layoutWeight(1)
                  }, (spIdx: number) => `bspacer_${rowIdx}_${spIdx}`)
                }
                .width('100%')
              }, (row: CategoryItem[], rowIdx: number) => this.buildCategoryRowKey(row, rowIdx))
            }
            .width('100%')

            Row({ space: 10 }) {
              TextInput({
                placeholder: `输入「${this.getSelectedCategoryName()}」月预算金额`,
                text: this.categoryBudgetInput
              })
                .type(InputType.NUMBER_DECIMAL)
                .maxLength(12)
                .layoutWeight(1)
                .height(40)
                .borderRadius(10)
                .backgroundColor($r('app.color.bg_input'))
                .fontColor($r('app.color.text_primary'))
                .padding({ left: 12, right: 12 })
                .onChange((val: string) => {
                  this.categoryBudgetInput = val;
                })

              Button(this.hasCategoryBudget(this.selectedCategoryId) ? '更新' : '设置')
                .height(40)
                .padding({ left: 18, right: 18 })
                .borderRadius(10)
                .fontSize(14)
                .fontColor(Color.White)
                .backgroundColor(this.themePrimary)
                .enabled(!this.isSaving)
                .onClick(() => this.saveCategoryBudget())
            }
            .width('100%')

            if (this.categoryBudgets.length === 0) {
              Text('暂未设置分类预算，点击上方任意分类即可单独控费')
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
                .width('100%')
                .padding({ top: 4, bottom: 4 })
            } else {
              Column({ space: 10 }) {
                ForEach(this.categoryBudgets, (bp: BudgetProgress) => {
                  Column({ space: 6 }) {
                    Row() {
                      Row({ space: 8 }) {
                        Stack({ alignContent: Alignment.Center }) {
                          Circle()
                            .width(26)
                            .height(26)
                            .fill(bp.categoryColor)
                            .opacity(0.16)
                          AppIcon({
                            icon: bp.categoryIcon,
                            iconSize: 14,
                            tintColor: bp.categoryColor
                          })
                        }
                        Text(bp.categoryName)
                          .fontSize(14)
                          .fontWeight(FontWeight.Medium)
                          .fontColor($r('app.color.text_primary'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .flexShrink(1)
                      }
                      .layoutWeight(1)
                      .alignItems(VerticalAlign.Center)

                      Row({ space: 6 }) {
                        Text(
                          `${FormatUtils.formatCurrency(bp.spentAmount, this.currencySymbol, this.hideAmount)} / ` +
                          `${FormatUtils.formatCurrency(bp.budgetAmount, this.currencySymbol, this.hideAmount)}`
                        )
                          .fontSize(12)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .constraintSize({ maxWidth: '72%' })
                          .fontColor(bp.isOverBudget ? $r('app.color.expense_color') : $r('app.color.text_secondary'))

                        Text('移除')
                          .fontSize(12)
                          .maxLines(1)
                          .flexShrink(0)
                          .fontColor($r('app.color.expense_color'))
                          .opacity(this.isSaving ? 0.5 : 1)
                          .padding({ left: 6, right: 2, top: 3, bottom: 3 })
                          .onClick(() => this.removeCategoryBudget(bp.categoryId))
                      }
                      .flexShrink(0)
                    }
                    .width('100%')
                    .justifyContent(FlexAlign.SpaceBetween)

                    Progress({
                      value: Math.min(100, Math.round(bp.usageRatio * 100)),
                      total: 100,
                      type: ProgressType.Linear
                    })
                      .width('100%')
                      .height(6)
                      .color(
                        bp.isOverBudget
                          ? $r('app.color.expense_color')
                          : (bp.isWarning ? $r('app.color.warning_color') : bp.categoryColor)
                      )
                      .backgroundColor($r('app.color.divider'))
                  }
                  .width('100%')
                  .padding({ left: 10, right: 10, top: 8, bottom: 8 })
                  .borderRadius(12)
                  .backgroundColor($r('app.color.budget_configured_bg'))
                  .border({
                    width: this.selectedCategoryId === bp.categoryId ? 1 : 0.5,
                    color: this.selectedCategoryId === bp.categoryId
                      ? bp.categoryColor
                      : $r('app.color.budget_configured_border')
                  })
                  .onClick(() => {
                    this.selectCategory(bp.categoryId);
                  })
                }, (bp: BudgetProgress) =>
                  `cbp_${bp.categoryId}_${bp.categoryName}_${bp.categoryIcon}_${bp.categoryColor}_${bp.budgetAmount}_${bp.spentAmount}_${this.selectedCategoryId === bp.categoryId}_${this.currencySymbol}`
                )
              }
              .width('100%')
              .padding({ top: 4 })
            }
          }
          .width('100%')
          .padding(16)
          .borderRadius(16)
          .backgroundColor($r('app.color.bg_card_elevated'))
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 28 })
      }
      .layoutWeight(1)
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_card'))
  }
}
