import { AppConstants } from '../common/constants/AppConstants';
import { DateUtils } from '../common/utils/DateUtils';
import { FormatUtils } from '../common/utils/FormatUtils';
import { IconRegistry } from '../common/utils/IconRegistry';
import { LedgerRepository } from '../data/LedgerRepository';
import { CategoryStatItem } from '../model/StatisticsModel';
import { TransactionItem, TransactionType } from '../model/TransactionModel';
import { AppIcon } from './AppIcon';

/**
 * 统计分类下钻明细半模态页：查看某周期内单个分类的全部账单，支持分享海报、编辑与左滑删除
 */
@Component
export struct CategoryTransactionsSheet {
  @Prop categoryStat: CategoryStatItem = new CategoryStatItem();
  @Prop isYearly: boolean = false;
  @Prop year: number = new Date().getFullYear();
  @Prop month: number = new Date().getMonth() + 1;
  @Prop targetType: TransactionType = TransactionType.EXPENSE;
  @Prop periodLabel: string = '';
  onDismiss: () => void = () => {};
  onRequestEditTransaction: (tx: TransactionItem) => void = () => {};
  onShareCategory: (transactions: TransactionItem[]) => void = () => {};

  @StorageProp(AppConstants.KEY_DATA_VERSION) @Watch('onDataChange') dataVersion: number = 0;
  @StorageProp(AppConstants.KEY_HIDE_AMOUNT) hideAmount: boolean = false;
  @StorageProp(AppConstants.KEY_CURRENCY_SYMBOL) currencySymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;
  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';

  @State transactions: TransactionItem[] = [];
  @State totalAmount: number = 0;

  private repo: LedgerRepository = LedgerRepository.getInstance();
  private loadSeq: number = 0;
  private isDisposed: boolean = false;
  private deletingTxId: number = 0;

  aboutToAppear(): void {
    this.isDisposed = false;
    this.loadTransactions();
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
  }

  onDataChange(): void {
    this.loadTransactions();
  }

  private async loadTransactions(): Promise<void> {
    const seq: number = ++this.loadSeq;
    try {
      const list: TransactionItem[] = await this.repo.getCategoryPeriodTransactions(
        this.isYearly,
        this.year,
        this.month,
        this.targetType,
        this.categoryStat.categoryId
      );
      if (seq !== this.loadSeq || this.isDisposed) {
        return;
      }
      let sum: number = 0;
      for (let i: number = 0; i < list.length; i++) {
        sum += list[i].amount;
      }
      this.transactions = list;
      this.totalAmount = FormatUtils.roundCurrency(sum);
    } catch (_err) {
      // 忽略瞬态查询异常
    }
  }

  private confirmDelete(tx: TransactionItem): void {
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
          if (this.isDisposed || this.deletingTxId === tx.id) {
            return;
          }
          this.deletingTxId = tx.id;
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
  private buildSwipeDelete(tx: TransactionItem) {
    Row() {
      Button('删除')
        .width(72)
        .height('100%')
        .fontSize(14)
        .fontColor(Color.White)
        .backgroundColor($r('app.color.expense_color'))
        .borderRadius(0)
        .onClick(() => this.confirmDelete(tx))
    }
    .height('100%')
  }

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

  build() {
    Column({ space: 14 }) {
      // 标题栏
      Row() {
        Row({ space: 10 }) {
          Stack({ alignContent: Alignment.Center }) {
            Circle()
              .width(38)
              .height(38)
              .fill(this.categoryStat.categoryColor)
              .opacity(0.18)
            AppIcon({
              icon: this.categoryStat.categoryIcon,
              iconSize: 20,
              tintColor: this.categoryStat.categoryColor
            })
          }
          Column({ space: 2 }) {
            Text(this.categoryStat.categoryName)
              .fontSize(17)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(`${this.periodLabel} · ${this.targetType === TransactionType.EXPENSE ? '支出明细' : '收入明细'}`)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)

        Row({ space: 8 }) {
          if (this.transactions.length > 0) {
            Row({ space: 4 }) {
              AppIcon({
                icon: IconRegistry.UI_SHARE,
                iconSize: 14,
                tintColor: this.themePrimary
              })
              Text('海报')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.themePrimary)
            }
            .padding({ left: 9, right: 9, top: 5, bottom: 5 })
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_input'))
            .stateStyles({
              normal: this.normalControl,
              pressed: this.pressedPill
            })
            .animation({ duration: 110, curve: Curve.EaseOut })
            .onClick(() => {
              this.onShareCategory(this.transactions);
            })
          }

          Text('关闭')
            .fontSize(14)
            .fontColor($r('app.color.text_secondary'))
            .padding({ left: 4, right: 4, top: 6, bottom: 6 })
            .stateStyles({
              normal: this.normalControl,
              pressed: this.pressedPill
            })
            .animation({ duration: 110, curve: Curve.EaseOut })
            .onClick(() => this.onDismiss())
        }
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .alignItems(VerticalAlign.Center)

      // 分类汇总指标条
      Row({ space: 10 }) {
        Column({ space: 2 }) {
          Text('分类总额')
            .fontSize(11)
            .fontColor($r('app.color.text_secondary'))
          Text(FormatUtils.formatCurrency(this.totalAmount, this.currencySymbol, this.hideAmount))
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.targetType === TransactionType.EXPENSE ? $r('app.color.expense_color') : $r('app.color.income_color'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .padding(12)
        .borderRadius(12)
        .backgroundColor($r('app.color.bg_input'))
        .alignItems(HorizontalAlign.Start)

        Column({ space: 2 }) {
          Text('账单笔数')
            .fontSize(11)
            .fontColor($r('app.color.text_secondary'))
          Text(`${this.transactions.length} 笔`)
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .padding(12)
        .borderRadius(12)
        .backgroundColor($r('app.color.bg_input'))
        .alignItems(HorizontalAlign.Start)

        Column({ space: 2 }) {
          Text('均笔金额')
            .fontSize(11)
            .fontColor($r('app.color.text_secondary'))
          Text(
            FormatUtils.formatCurrency(
              this.transactions.length > 0 ? this.totalAmount / this.transactions.length : 0,
              this.currencySymbol,
              this.hideAmount
            )
          )
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .padding(12)
        .borderRadius(12)
        .backgroundColor($r('app.color.bg_input'))
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')

      // 明细列表
      if (this.transactions.length === 0) {
        Column({ space: 10 }) {
          Stack({ alignContent: Alignment.Center }) {
            Circle()
              .width(56)
              .height(56)
              .fill($r('app.color.bg_input'))
            AppIcon({
              icon: 'ic_cat_bill',
              iconSize: 28,
              tintColor: $r('app.color.text_tertiary')
            })
          }
          .margin({ top: 32 })
          Text('该分类当前周期暂无账单')
            .fontSize(14)
            .fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Center)
      } else {
        List() {
          ForEach(this.transactions, (tx: TransactionItem) => {
            ListItem() {
              Row({ space: 12 }) {
                Column({ space: 3 }) {
                  Text(tx.note.length > 0 ? tx.note : tx.categoryName)
                    .fontSize(14)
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

                Text(
                  `${this.targetType === TransactionType.EXPENSE ? '-' : '+'}${FormatUtils.formatCurrency(tx.amount, this.currencySymbol, this.hideAmount)}`
                )
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .maxLines(1)
                  .fontColor(
                    this.targetType === TransactionType.EXPENSE ? $r('app.color.text_primary') : $r('app.color.income_color')
                  )
              }
              .width('100%')
              .padding({ left: 12, right: 12, top: 12, bottom: 12 })
              .onClick(() => {
                const cloned: TransactionItem = tx.clone();
                this.onRequestEditTransaction(cloned);
              })
            }
            .backgroundColor($r('app.color.bg_card'))
            .swipeAction({ end: this.buildSwipeDelete(tx) })
          }, (tx: TransactionItem) =>
            `cat_tx_${tx.id}_${tx.updatedAt}_${tx.transactionType}_${tx.amount}_${tx.categoryId}_` +
            `${tx.categoryName}_${tx.occurredAt}_${tx.note}_${tx.accountName}_${this.hideAmount}_${this.currencySymbol}`
          )
        }
        .divider({ strokeWidth: 0.5, color: $r('app.color.divider') })
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16, top: 16, bottom: 20 })
    .backgroundColor($r('app.color.bg_card'))
  }
}
