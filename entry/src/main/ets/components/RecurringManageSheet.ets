import { AppConstants } from '../common/constants/AppConstants';
import { DateUtils } from '../common/utils/DateUtils';
import { FormatUtils } from '../common/utils/FormatUtils';
import { IconRegistry } from '../common/utils/IconRegistry';
import { LedgerRepository } from '../data/LedgerRepository';
import { AccountItem } from '../model/AccountModel';
import { CategoryItem } from '../model/CategoryModel';
import {
  getFrequencyLabel,
  RecurringFrequency,
  RecurringRuleItem
} from '../model/RecurringModel';
import { TransactionType } from '../model/TransactionModel';
import { AppIcon } from './AppIcon';

const MONTHLY_DAYS: number[] = [
  1, 2, 3, 5, 8, 10, 12, 15, 18, 20, 22, 25, 28
];

const WEEKLY_LABELS: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];

/**
 * 周期固定账单管理半模态页（支持房租/工资/订阅等按月、按周、按日自动入账）
 */
@Component
export struct RecurringManageSheet {
  @Prop initialShowCreateForm: boolean = false;
  onDismiss: () => void = () => {};

  @StorageProp(AppConstants.KEY_DATA_VERSION) @Watch('onDataChange') dataVersion: number = 0;
  @StorageProp(AppConstants.KEY_CURRENCY_SYMBOL) currencySymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;
  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';

  @State rules: RecurringRuleItem[] = [];
  @State showCreateForm: boolean = false;

  // 新建规则表单状态
  @State titleInput: string = '';
  @State amountInput: string = '';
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

  aboutToAppear(): void {
    if (this.initialShowCreateForm) {
      this.showCreateForm = true;
    }
    this.loadData();
  }

  onDataChange(): void {
    this.loadData();
  }

  private async loadData(): Promise<void> {
    this.rules = await this.repo.getRecurringRules();
    this.expenseCategories = await this.repo.getCategoriesByType(TransactionType.EXPENSE);
    this.incomeCategories = await this.repo.getCategoriesByType(TransactionType.INCOME);
    this.accounts = await this.repo.getAccounts();
    this.ensureFormDefaults();
  }

  private getActiveCategories(): CategoryItem[] {
    return this.selectedType === TransactionType.INCOME ? this.incomeCategories : this.expenseCategories;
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

  private async handleCreateRule(): Promise<void> {
    const title: string = this.titleInput.trim();
    if (title.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请输入周期账单名称（如：房租、工资）', duration: 1800 });
      return;
    }
    const amount: number = FormatUtils.parseAmount(this.amountInput);
    if (amount <= 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请输入大于 0 的金额', duration: 1800 });
      return;
    }
    if (this.selectedCategoryId <= 0 || this.selectedAccountId <= 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请选择分类和账户', duration: 1800 });
      return;
    }

    try {
      const rule: RecurringRuleItem = new RecurringRuleItem();
      rule.title = title;
      rule.transactionType = this.selectedType;
      rule.amount = amount;
      rule.categoryId = this.selectedCategoryId;
      rule.accountId = this.selectedAccountId;
      rule.note = this.noteInput.trim();
      rule.frequency = this.selectedFrequency;
      rule.dayOfPeriod = this.selectedDayOfPeriod;
      rule.enabled = true;
      rule.nextRunAt = DateUtils.computeNextRecurringRun(
        this.selectedFrequency,
        this.selectedDayOfPeriod,
        Date.now(),
        false
      );

      await this.repo.saveRecurringRule(rule);
      this.titleInput = '';
      this.amountInput = '';
      this.noteInput = '';
      this.showCreateForm = false;
      this.getUIContext().getPromptAction().showToast({ message: '周期账单已创建，到期将自动入账', duration: 1800 });
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '创建失败';
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 1800 });
    }
  }

  private async handleTriggerNow(rule: RecurringRuleItem): Promise<void> {
    try {
      await this.repo.triggerRecurringRuleNow(rule.id);
      this.getUIContext().getPromptAction().showToast({
        message: `已立即入账「${rule.title}」`,
        duration: 1600
      });
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '入账失败';
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 1800 });
    }
  }

  private confirmDeleteRule(rule: RecurringRuleItem): void {
    this.getUIContext().showAlertDialog({
      title: '删除周期账单',
      message: `确认删除规则「${rule.title}」？已入账的历史账单不受影响。`,
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '删除',
        fontColor: '#F25C69',
        action: () => {
          this.repo.deleteRecurringRule(rule.id).then(() => {
            this.getUIContext().getPromptAction().showToast({ message: '周期规则已删除', duration: 1500 });
          }).catch((err: Error) => {
            this.getUIContext().getPromptAction().showToast({ message: err.message || '删除失败', duration: 1800 });
          });
        }
      }
    });
  }

  @Builder
  private buildFreqChip(label: string, freq: RecurringFrequency, defaultDay: number) {
    Text(label)
      .fontSize(12)
      .fontWeight(this.selectedFrequency === freq ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(this.selectedFrequency === freq ? Color.White : $r('app.color.text_secondary'))
      .padding({ left: 14, right: 14, top: 6, bottom: 6 })
      .borderRadius(14)
      .backgroundColor(this.selectedFrequency === freq ? this.themePrimary : $r('app.color.bg_card'))
      .onClick(() => {
        this.selectedFrequency = freq;
        this.selectedDayOfPeriod = defaultDay;
      })
  }

  build() {
    Column({ space: 12 }) {
      // 标题栏
      Row() {
        Text('周期固定账单')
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
            .onClick(() => {
              this.showCreateForm = !this.showCreateForm;
              if (this.showCreateForm) {
                this.ensureFormDefaults();
              }
            })

          Text('关闭')
            .fontSize(14)
            .fontColor($r('app.color.text_secondary'))
            .onClick(() => this.onDismiss())
        }
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .alignItems(VerticalAlign.Center)

      if (this.showCreateForm) {
        Scroll() {
          Column({ space: 14 }) {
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

            // 名称与金额
            Row({ space: 10 }) {
              TextInput({ placeholder: '规则名称（如：房租、工资）', text: this.titleInput })
                .layoutWeight(1)
                .height(42)
                .borderRadius(12)
                .fontSize(14)
                .backgroundColor($r('app.color.bg_input'))
                .fontColor($r('app.color.text_primary'))
                .placeholderColor($r('app.color.text_tertiary'))
                .maxLength(20)
                .onChange((v: string) => { this.titleInput = v; })

              TextInput({ placeholder: '金额', text: this.amountInput })
                .width(116)
                .height(42)
                .borderRadius(12)
                .fontSize(14)
                .type(InputType.NUMBER_DECIMAL)
                .backgroundColor($r('app.color.bg_input'))
                .fontColor($r('app.color.text_primary'))
                .placeholderColor($r('app.color.text_tertiary'))
                .onChange((v: string) => { this.amountInput = v; })
            }
            .width('100%')

            // 重复周期
            Column({ space: 8 }) {
              Text('重复频率与执行日')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')

              Row({ space: 8 }) {
                this.buildFreqChip('每月', RecurringFrequency.MONTHLY, 1)
                this.buildFreqChip('每周', RecurringFrequency.WEEKLY, 1)
                this.buildFreqChip('每天', RecurringFrequency.DAILY, 1)
              }
              .width('100%')

              if (this.selectedFrequency === RecurringFrequency.MONTHLY) {
                Scroll() {
                  Row({ space: 6 }) {
                    ForEach(MONTHLY_DAYS, (day: number) => {
                      Text(`${day}日`)
                        .fontSize(12)
                        .fontColor(this.selectedDayOfPeriod === day ? Color.White : $r('app.color.text_primary'))
                        .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                        .borderRadius(10)
                        .backgroundColor(
                          this.selectedDayOfPeriod === day ? this.themePrimary : $r('app.color.bg_card')
                        )
                        .onClick(() => { this.selectedDayOfPeriod = day; })
                    }, (day: number) => `md_${day}_${this.selectedDayOfPeriod === day}_${this.themePrimary}`)
                  }
                }
                .scrollable(ScrollDirection.Horizontal)
                .scrollBar(BarState.Off)
                .width('100%')
              } else if (this.selectedFrequency === RecurringFrequency.WEEKLY) {
                Scroll() {
                  Row({ space: 6 }) {
                    ForEach(WEEKLY_LABELS, (label: string, idx: number) => {
                      Text(label)
                        .fontSize(12)
                        .fontColor(this.selectedDayOfPeriod === idx ? Color.White : $r('app.color.text_primary'))
                        .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                        .borderRadius(10)
                        .backgroundColor(
                          this.selectedDayOfPeriod === idx ? this.themePrimary : $r('app.color.bg_card')
                        )
                        .onClick(() => { this.selectedDayOfPeriod = idx; })
                    }, (label: string, idx: number) => `wd_${idx}_${label}_${this.selectedDayOfPeriod === idx}_${this.themePrimary}`)
                  }
                }
                .scrollable(ScrollDirection.Horizontal)
                .scrollBar(BarState.Off)
                .width('100%')
              }
            }
            .width('100%')
            .padding(12)
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_input'))

            // 分类选择
            Column({ space: 8 }) {
              Text('入账分类')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')
              Scroll() {
                Row({ space: 8 }) {
                  ForEach(this.getActiveCategories(), (cat: CategoryItem) => {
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
                    .borderRadius(12)
                    .backgroundColor(
                      this.selectedCategoryId === cat.id ? cat.color : $r('app.color.bg_input')
                    )
                    .alignItems(VerticalAlign.Center)
                    .onClick(() => { this.selectedCategoryId = cat.id; })
                  }, (cat: CategoryItem) =>
                    `rc_cat_${cat.id}_${cat.name}_${cat.icon}_${cat.color}_${this.selectedCategoryId === cat.id}`
                  )
                }
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .width('100%')
            }

            // 账户选择
            Column({ space: 8 }) {
              Text('扣款 / 收款账户')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')
              Scroll() {
                Row({ space: 8 }) {
                  ForEach(this.accounts, (acc: AccountItem) => {
                    Row({ space: 5 }) {
                      AppIcon({
                        icon: acc.icon,
                        iconSize: 14,
                        tintColor: this.selectedAccountId === acc.id ? Color.White : acc.color
                      })
                      Text(acc.name)
                        .fontSize(12)
                        .fontColor(this.selectedAccountId === acc.id ? Color.White : $r('app.color.text_primary'))
                    }
                    .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                    .borderRadius(12)
                    .backgroundColor(
                      this.selectedAccountId === acc.id ? this.themePrimary : $r('app.color.bg_input')
                    )
                    .alignItems(VerticalAlign.Center)
                    .onClick(() => { this.selectedAccountId = acc.id; })
                  }, (acc: AccountItem) => `rc_acc_${acc.id}_${acc.icon}_${this.selectedAccountId === acc.id}_${this.themePrimary}`)
                }
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .width('100%')
            }

            TextInput({ placeholder: '备注（选填，留空则自动使用规则名称）', text: this.noteInput })
              .width('100%')
              .height(40)
              .borderRadius(12)
              .fontSize(13)
              .backgroundColor($r('app.color.bg_input'))
              .fontColor($r('app.color.text_primary'))
              .placeholderColor($r('app.color.text_tertiary'))
              .maxLength(36)
              .onChange((v: string) => { this.noteInput = v; })

            Button('保存周期规则')
              .width('100%')
              .height(44)
              .borderRadius(14)
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .backgroundColor(this.themePrimary)
              .onClick(() => this.handleCreateRule())
          }
          .width('100%')
          .padding({ bottom: 20 })
        }
        .layoutWeight(1)
        .align(Alignment.TopStart)
        .scrollBar(BarState.Off)
      } else {
        Text('开启后的周期规则会在到期打开 App 时自动入账并同步账户余额，也可随时点击「立即入账」。')
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .width('100%')
          .padding(10)
          .borderRadius(10)
          .backgroundColor(this.themePrimarySoft)

        if (this.rules.length === 0) {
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
                        Text(getFrequencyLabel(rule.frequency, rule.dayOfPeriod))
                          .fontSize(10)
                          .fontColor(this.themePrimary)
                          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                          .borderRadius(6)
                          .backgroundColor(this.themePrimarySoft)
                      }
                      Text(`${rule.categoryName} · ${rule.accountName} · 下次 ${DateUtils.formatShortDate(rule.nextRunAt)}`)
                        .fontSize(11)
                        .fontColor($r('app.color.text_tertiary'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    Text(
                      `${rule.transactionType === TransactionType.INCOME ? '+' : '-'}${FormatUtils.formatCurrency(rule.amount, this.currencySymbol, false)}`
                    )
                      .fontSize(15)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(
                        rule.transactionType === TransactionType.INCOME
                          ? $r('app.color.income_color')
                          : $r('app.color.expense_color')
                      )
                  }
                  .width('100%')

                  Divider().color($r('app.color.divider')).strokeWidth(0.5)

                  Row() {
                    Row({ space: 6 }) {
                      Toggle({ type: ToggleType.Switch, isOn: rule.enabled })
                        .selectedColor(this.themePrimary)
                        .onChange((isOn: boolean) => {
                          if (isOn !== rule.enabled) {
                            this.repo.toggleRecurringRule(rule.id, isOn);
                          }
                        })
                      Text(rule.enabled ? '自动入账中' : '已暂停')
                        .fontSize(12)
                        .fontColor(rule.enabled ? this.themePrimary : $r('app.color.text_tertiary'))
                    }

                    Row({ space: 8 }) {
                      Button('立即入账')
                        .height(28)
                        .padding({ left: 10, right: 10 })
                        .borderRadius(14)
                        .fontSize(11)
                        .fontColor(this.themePrimary)
                        .backgroundColor(this.themePrimarySoft)
                        .onClick(() => this.handleTriggerNow(rule))

                      Button('删除')
                        .height(28)
                        .padding({ left: 10, right: 10 })
                        .borderRadius(14)
                        .fontSize(11)
                        .fontColor($r('app.color.expense_color'))
                        .backgroundColor($r('app.color.danger_soft'))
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
                `rule_${rule.id}_${rule.enabled}_${rule.nextRunAt}_${rule.transactionType}_${rule.amount}_${rule.title}_` +
                `${rule.frequency}_${rule.dayOfPeriod}_${rule.categoryName}_${rule.categoryIcon}_${rule.categoryColor}_` +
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
