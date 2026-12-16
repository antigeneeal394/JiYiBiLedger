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
  private readonly quickPresets: number[] = [2000, 3000, 5000, 8000, 12000];

  aboutToAppear(): void {
    this.loadBudgetData();
  }

  private async loadBudgetData(): Promise<void> {
    if (!RdbHelper.getInstance().isReady()) {
      return;
    }
    this.totalProgress = await this.repo.getMonthlyBudgetProgress(this.year, this.month);
    this.totalBudgetInput = this.totalProgress.budgetAmount > 0
      ? this.totalProgress.budgetAmount.toFixed(0)
      : '';
    this.categoryBudgets = await this.repo.getCategoryBudgetProgressList(this.year, this.month);
    this.expenseCategories = await this.repo.getCategoriesByType(TransactionType.EXPENSE);
    if (this.selectedCategoryId === 0 && this.expenseCategories.length > 0) {
      this.selectedCategoryId = this.expenseCategories[0].id;
    }
  }

  private async saveTotalBudget(): Promise<void> {
    if (this.isSaving) {
      return;
    }
    const amount: number = FormatUtils.parseAmount(this.totalBudgetInput);
    if (amount < 0) {
      this.getUIContext().getPromptAction().showToast({ message: '预算金额不能为负数', duration: 1800 });
      return;
    }
    this.isSaving = true;
    try {
      await this.repo.saveBudget(this.year, this.month, 0, amount);
      await this.loadBudgetData();
      this.getUIContext().getPromptAction().showToast({
        message: amount > 0 ? '月度总预算已更新' : '已清除本月总预算',
        duration: 1600
      });
    } finally {
      this.isSaving = false;
    }
  }

  private async saveCategoryBudget(): Promise<void> {
    if (this.selectedCategoryId <= 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请选择支出分类', duration: 1600 });
      return;
    }
    const amount: number = FormatUtils.parseAmount(this.categoryBudgetInput);
    if (amount <= 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请输入大于 0 的分类预算金额', duration: 1600 });
      return;
    }
    await this.repo.saveBudget(this.year, this.month, this.selectedCategoryId, amount);
    this.categoryBudgetInput = '';
    await this.loadBudgetData();
    this.getUIContext().getPromptAction().showToast({ message: '分类预算已保存', duration: 1500 });
  }

  private async removeCategoryBudget(categoryId: number): Promise<void> {
    await this.repo.saveBudget(this.year, this.month, categoryId, 0);
    await this.loadBudgetData();
    this.getUIContext().getPromptAction().showToast({ message: '已移除该分类预算', duration: 1500 });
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
            Row() {
              Text('月度总预算')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Text(`本月已支出 ${FormatUtils.formatCurrency(this.totalProgress.spentAmount, this.currencySymbol, false)}`)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)

            Row({ space: 10 }) {
              TextInput({ placeholder: '输入预算金额（0 表示不设限）', text: this.totalBudgetInput })
                .type(InputType.NUMBER_DECIMAL)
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
                .onClick(() => this.saveTotalBudget())
            }
            .width('100%')

            // 快捷金额预设（支持横向滚动适配窄屏）
            Scroll() {
              Row({ space: 8 }) {
                ForEach(this.quickPresets, (preset: number) => {
                  Text(`${this.currencySymbol}${preset}`)
                    .fontSize(12)
                    .fontColor(this.themePrimary)
                    .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                    .borderRadius(14)
                    .backgroundColor(this.themePrimarySoft)
                    .onClick(() => {
                      this.totalBudgetInput = `${preset}`;
                    })
                }, (preset: number) => `preset_${preset}_${this.currencySymbol}_${this.themePrimary}`)
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')
          }
          .width('100%')
          .padding(16)
          .borderRadius(16)
          .backgroundColor($r('app.color.bg_card_elevated'))

          // 添加/更新分类预算卡片
          Column({ space: 12 }) {
            Text('分类专项预算')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .width('100%')

            Scroll() {
              Row({ space: 8 }) {
                ForEach(this.expenseCategories, (cat: CategoryItem) => {
                  Row({ space: 5 }) {
                    AppIcon({
                      icon: cat.icon,
                      iconSize: 14,
                      tintColor: this.selectedCategoryId === cat.id ? Color.White : cat.color
                    })
                    Text(cat.name)
                      .fontSize(12)
                      .fontColor(this.selectedCategoryId === cat.id ? Color.White : $r('app.color.text_primary'))
                  }
                  .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                  .borderRadius(14)
                  .backgroundColor(
                    this.selectedCategoryId === cat.id ? cat.color : $r('app.color.bg_input')
                  )
                  .alignItems(VerticalAlign.Center)
                  .onClick(() => {
                    this.selectedCategoryId = cat.id;
                  })
                }, (cat: CategoryItem) =>
                  `bcat_${cat.id}_${cat.name}_${cat.icon}_${cat.color}_${this.selectedCategoryId === cat.id}`
                )
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')

            Row({ space: 10 }) {
              TextInput({ placeholder: '输入该分类月预算金额', text: this.categoryBudgetInput })
                .type(InputType.NUMBER_DECIMAL)
                .layoutWeight(1)
                .height(40)
                .borderRadius(10)
                .backgroundColor($r('app.color.bg_input'))
                .fontColor($r('app.color.text_primary'))
                .padding({ left: 12, right: 12 })
                .onChange((val: string) => {
                  this.categoryBudgetInput = val;
                })

              Button('设置')
                .height(40)
                .padding({ left: 18, right: 18 })
                .borderRadius(10)
                .fontSize(14)
                .fontColor(Color.White)
                .backgroundColor(this.themePrimary)
                .onClick(() => this.saveCategoryBudget())
            }
            .width('100%')

            if (this.categoryBudgets.length === 0) {
              Text('暂未设置分类预算，可在上方按需为餐饮、购物等分类单独控费')
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
                .width('100%')
                .padding({ top: 6, bottom: 4 })
            } else {
              Column({ space: 12 }) {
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
                      }
                      .alignItems(VerticalAlign.Center)

                      Row({ space: 8 }) {
                        Text(
                          `${FormatUtils.formatCurrency(bp.spentAmount, this.currencySymbol, false)} / ` +
                          `${FormatUtils.formatCurrency(bp.budgetAmount, this.currencySymbol, false)}`
                        )
                          .fontSize(12)
                          .fontColor(bp.isOverBudget ? $r('app.color.expense_color') : $r('app.color.text_secondary'))

                        Text('移除')
                          .fontSize(12)
                          .fontColor($r('app.color.expense_color'))
                          .onClick(() => this.removeCategoryBudget(bp.categoryId))
                      }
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
                }, (bp: BudgetProgress) =>
                  `cbp_${bp.categoryId}_${bp.categoryName}_${bp.categoryIcon}_${bp.categoryColor}_${bp.budgetAmount}_${bp.spentAmount}_${this.currencySymbol}`
                )
              }
              .width('100%')
              .padding({ top: 6 })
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
