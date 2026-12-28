import { AppConstants } from '../common/constants/AppConstants';
import { DateUtils } from '../common/utils/DateUtils';
import { FormatUtils } from '../common/utils/FormatUtils';
import { IconRegistry } from '../common/utils/IconRegistry';
import { getTransactionTypeLabel, TransactionItem, TransactionType } from '../model/TransactionModel';
import { AppIcon } from './AppIcon';

/**
 * 账单详情半模态组件：展示完整账单字段，支持分享海报、一键编辑与删除
 */
@Component
export struct TransactionDetailSheet {
  @Prop transaction: TransactionItem = new TransactionItem();
  onDismiss: () => void = () => {};
  onEdit: (tx: TransactionItem) => void = () => {};
  onDelete: (tx: TransactionItem) => void = () => {};
  onShare: (tx: TransactionItem) => void = () => {};

  @StorageProp(AppConstants.KEY_HIDE_AMOUNT) hideAmount: boolean = false;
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

  @Styles
  pressedPill() {
    .scale({ x: 0.94, y: 0.94 })
    .opacity(0.82)
  }

  @Styles
  pressedBtn() {
    .scale({ x: 0.97, y: 0.97 })
    .opacity(0.9)
  }

  @Styles
  normalControl() {
    .scale({ x: 1, y: 1 })
    .opacity(1)
  }

  build() {
    Column() {
      // 顶部标题与分享海报按钮
      Row() {
        Text('账单详情')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))

        Row({ space: 4 }) {
          AppIcon({
            icon: IconRegistry.UI_SHARE,
            iconSize: 15,
            tintColor: this.themePrimary
          })
          Text('海报')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.themePrimary)
        }
        .padding({ left: 10, right: 10, top: 6, bottom: 6 })
        .borderRadius(14)
        .backgroundColor($r('app.color.bg_input'))
        .stateStyles({
          normal: this.normalControl,
          pressed: this.pressedPill
        })
        .animation({ duration: 110, curve: Curve.EaseOut })
        .onClick(() => {
          this.onShare(this.transaction);
        })
      }
      .width('100%')
      .padding({ top: 10, bottom: 4 })
      .justifyContent(FlexAlign.SpaceBetween)
      .alignItems(VerticalAlign.Center)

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

            Text(`${this.getAmountPrefix()}${FormatUtils.formatCurrency(this.transaction.amount, this.currencySymbol, this.hideAmount)}`)
              .fontSize(30)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.getAmountColor())
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .width('100%')
          .padding({ top: 14, bottom: 16 })
          .alignItems(HorizontalAlign.Center)

          // 详细字段卡片（直接绑定 this.transaction，保障复用或切换账单时实时刷新）
          Column() {
            Row() {
              Text('账单类型')
                .fontSize(14)
                .fontColor($r('app.color.text_secondary'))
                .margin({ right: 12 })
              Text(getTransactionTypeLabel(this.transaction.transactionType))
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
                .textAlign(TextAlign.End)
                .maxLines(1)
            }
            .width('100%')
            .padding({ top: 12, bottom: 12 })

            Divider().color($r('app.color.divider')).strokeWidth(0.5)

            Row() {
              Text(this.transaction.transactionType === TransactionType.TRANSFER ? '资金流向' : '记账账户')
                .fontSize(14)
                .fontColor($r('app.color.text_secondary'))
                .margin({ right: 12 })
              Text(
                this.transaction.transactionType === TransactionType.TRANSFER
                  ? `${this.transaction.accountName} → ${this.transaction.toAccountName}`
                  : this.transaction.accountName
              )
                .fontSize(14)
                .fontWeight(
                  this.transaction.transactionType === TransactionType.TRANSFER
                    ? FontWeight.Bold
                    : FontWeight.Medium
                )
                .fontColor(
                  this.transaction.transactionType === TransactionType.TRANSFER
                    ? $r('app.color.transfer_color')
                    : $r('app.color.text_primary')
                )
                .layoutWeight(1)
                .textAlign(TextAlign.End)
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
            .padding({ top: 12, bottom: 12 })

            Divider().color($r('app.color.divider')).strokeWidth(0.5)

            Row() {
              Text('记录时间')
                .fontSize(14)
                .fontColor($r('app.color.text_secondary'))
                .margin({ right: 12 })
              Text(DateUtils.formatFullDateTime(this.transaction.occurredAt))
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
                .textAlign(TextAlign.End)
                .maxLines(1)
            }
            .width('100%')
            .padding({ top: 12, bottom: 12 })

            Divider().color($r('app.color.divider')).strokeWidth(0.5)

            Row() {
              Text('备注说明')
                .fontSize(14)
                .fontColor($r('app.color.text_secondary'))
                .margin({ right: 12 })
              Text(this.transaction.note.length > 0 ? this.transaction.note : '无备注')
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
          .stateStyles({
            normal: this.normalControl,
            pressed: this.pressedBtn
          })
          .animation({ duration: 110, curve: Curve.EaseOut })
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
          .stateStyles({
            normal: this.normalControl,
            pressed: this.pressedBtn
          })
          .animation({ duration: 110, curve: Curve.EaseOut })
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
