import { AppConstants } from '../common/constants/AppConstants';
import { DateUtils } from '../common/utils/DateUtils';
import { FormatUtils } from '../common/utils/FormatUtils';
import { getTransactionTypeLabel, TransactionItem, TransactionType } from '../model/TransactionModel';
import { AppIcon } from './AppIcon';

/**
 * 账单详情半模态组件：展示完整账单字段，支持一键编辑与删除
 */
@Component
export struct TransactionDetailSheet {
  @Prop transaction: TransactionItem = new TransactionItem();
  onDismiss: () => void = () => {};
  onEdit: (tx: TransactionItem) => void = () => {};
  onDelete: (tx: TransactionItem) => void = () => {};

  @StorageProp(AppConstants.KEY_CURRENCY_SYMBOL) currencySymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;
  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';

  private getAmountPrefix(): string {
    if (this.transaction.transactionType === TransactionType.EXPENSE) {
      return '-';
    }
    if (this.transaction.transactionType === TransactionType.INCOME) {
      return '+';
    }
    return '';
  }

  private getAmountColor(): ResourceColor {
    if (this.transaction.transactionType === TransactionType.EXPENSE) {
      return $r('app.color.expense_color');
    }
    if (this.transaction.transactionType === TransactionType.INCOME) {
      return $r('app.color.income_color');
    }
    return $r('app.color.transfer_color');
  }

  @Builder
  private buildInfoRow(label: string, value: string) {
    Row() {
      Text(label)
        .fontSize(14)
        .fontColor($r('app.color.text_secondary'))
        .margin({ right: 12 })
      Text(value)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
        .textAlign(TextAlign.End)
        .maxLines(3)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .padding({ top: 12, bottom: 12 })
  }

  build() {
    Column() {
      Scroll() {
        Column() {
          // 头部图标与金额
          Column({ space: 10 }) {
            Stack({ alignContent: Alignment.Center }) {
              Circle()
                .width(58)
                .height(58)
                .fill(this.transaction.categoryColor)
              AppIcon({
                icon: this.transaction.categoryIcon,
                iconSize: 28,
                tintColor: Color.White
              })
            }

            Text(this.transaction.categoryName)
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))

            Text(`${this.getAmountPrefix()}${FormatUtils.formatCurrency(this.transaction.amount, this.currencySymbol, false)}`)
              .fontSize(30)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.getAmountColor())
          }
          .width('100%')
          .padding({ top: 14, bottom: 16 })
          .alignItems(HorizontalAlign.Center)

          // 详细字段卡片
          Column() {
            this.buildInfoRow('账单类型', getTransactionTypeLabel(this.transaction.transactionType))
            Divider().color($r('app.color.divider')).strokeWidth(0.5)

            if (this.transaction.transactionType === TransactionType.TRANSFER) {
              this.buildInfoRow('资金流向', `${this.transaction.accountName} → ${this.transaction.toAccountName}`)
            } else {
              this.buildInfoRow('记账账户', this.transaction.accountName)
            }
            Divider().color($r('app.color.divider')).strokeWidth(0.5)

            this.buildInfoRow('记录时间', DateUtils.formatFullDateTime(this.transaction.occurredAt))
            Divider().color($r('app.color.divider')).strokeWidth(0.5)

            this.buildInfoRow('备注说明', this.transaction.note.length > 0 ? this.transaction.note : '无备注')
          }
          .width('100%')
          .padding({ left: 16, right: 16 })
          .borderRadius(14)
          .backgroundColor($r('app.color.bg_card_elevated'))
        }
        .width('100%')
        .padding({ bottom: 12 })
      }
      .layoutWeight(1)
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)
      .width('100%')

      // 底部操作按钮（始终吸底，不被长备注或大字体挤出可视区）
      Row({ space: 12 }) {
        Button('删除账单')
          .layoutWeight(1)
          .height(44)
          .borderRadius(12)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.expense_color'))
          .backgroundColor($r('app.color.danger_soft'))
          .onClick(() => {
            this.onDelete(this.transaction);
          })

        Button('编辑账单')
          .layoutWeight(1)
          .height(44)
          .borderRadius(12)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(Color.White)
          .backgroundColor(this.themePrimary)
          .onClick(() => {
            this.onEdit(this.transaction);
          })
      }
      .width('100%')
      .margin({ top: 12, bottom: 20 })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 20, right: 20 })
    .backgroundColor($r('app.color.bg_card'))
  }
}
