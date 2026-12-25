import { AppConstants } from '../common/constants/AppConstants';
import { DateUtils } from '../common/utils/DateUtils';
import { FormatUtils } from '../common/utils/FormatUtils';
import { IconRegistry } from '../common/utils/IconRegistry';
import { LedgerRepository } from '../data/LedgerRepository';
import { AccountItem, getAccountTypeLabel } from '../model/AccountModel';
import { TransactionItem, TransactionType } from '../model/TransactionModel';
import { AppIcon } from './AppIcon';

/**
 * 单账户流水详情半模态页：展示账户实时余额、累计流入/流出与全部关联账单
 */
@Component
export struct AccountDetailSheet {
  @Prop account: AccountItem = new AccountItem();
  onDismiss: () => void = () => {};
  onEditAccount: (acc: AccountItem) => void = () => {};
  onRequestTransfer: () => void = () => {};
  onRequestRecord: () => void = () => {};
  onRequestEditTransaction: (tx: TransactionItem) => void = () => {};

  @StorageProp(AppConstants.KEY_DATA_VERSION) @Watch('onDataChange') dataVersion: number = 0;
  @StorageProp(AppConstants.KEY_HIDE_AMOUNT) hideAmount: boolean = false;
  @StorageProp(AppConstants.KEY_CURRENCY_SYMBOL) currencySymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;
  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';

  @State liveAccount: AccountItem = new AccountItem();
  @State transactions: TransactionItem[] = [];
  @State totalInflow: number = 0;
  @State totalOutflow: number = 0;

  private repo: LedgerRepository = LedgerRepository.getInstance();
  private loadSeq: number = 0;
  private isDisposed: boolean = false;
  private deletingTxId: number = 0;

  aboutToAppear(): void {
    this.isDisposed = false;
    this.liveAccount = this.account.clone();
    this.reload();
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
  }

  onDataChange(): void {
    this.reload();
  }

  private async reload(): Promise<void> {
    const seq: number = ++this.loadSeq;
    try {
      const accounts: AccountItem[] = await this.repo.getAccounts();
      let matchedAcc: AccountItem | null = null;
      for (let i: number = 0; i < accounts.length; i++) {
        if (accounts[i].id === this.account.id) {
          matchedAcc = accounts[i];
          break;
        }
      }

      const list: TransactionItem[] = await this.repo.getAccountTransactions(this.account.id);
      if (seq !== this.loadSeq || this.isDisposed) {
        return;
      }
      if (matchedAcc !== null) {
        this.liveAccount = matchedAcc;
      }
      let inflow: number = 0;
      let outflow: number = 0;
      for (let i: number = 0; i < list.length; i++) {
        const tx: TransactionItem = list[i];
        if (this.isInflowForAccount(tx)) {
          inflow += tx.amount;
        } else {
          outflow += tx.amount;
        }
      }
      this.transactions = list;
      this.totalInflow = FormatUtils.roundCurrency(inflow);
      this.totalOutflow = FormatUtils.roundCurrency(outflow);
    } catch (_err) {
      // 忽略瞬态查询异常，保持当前展示状态
    }
  }

  private isInflowForAccount(tx: TransactionItem): boolean {
    if (tx.transactionType === TransactionType.INCOME) {
      return true;
    }
    if (tx.transactionType === TransactionType.TRANSFER && tx.toAccountId === this.liveAccount.id) {
      return true;
    }
    return false;
  }

  private confirmDelete(tx: TransactionItem): void {
    if (this.deletingTxId === tx.id) {
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '删除账单',
      message: `确认删除该笔「${tx.categoryName} ${FormatUtils.formatCurrency(tx.amount, this.currencySymbol, this.hideAmount)}」？账户余额将自动回滚。`,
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

  build() {
    Column({ space: 14 }) {
      // 顶部标题栏
      Row() {
        Text('账户流水')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text('关闭')
          .fontSize(14)
          .fontColor($r('app.color.text_secondary'))
          .padding({ left: 8, right: 4, top: 6, bottom: 6 })
          .onClick(() => this.onDismiss())
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)

      // 账户概览卡片
      Column({ space: 12 }) {
        Row({ space: 10 }) {
          Stack({ alignContent: Alignment.Center }) {
            Circle()
              .width(42)
              .height(42)
              .fill('#28FFFFFF')
            AppIcon({
              icon: this.liveAccount.icon,
              iconSize: 22,
              tintColor: Color.White
            })
          }
          Column({ space: 2 }) {
            Row({ space: 6 }) {
              Text(this.liveAccount.name)
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .flexShrink(1)
              Text(getAccountTypeLabel(this.liveAccount.accountType))
                .fontSize(10)
                .fontColor(Color.White)
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .borderRadius(6)
                .backgroundColor('#33FFFFFF')
                .maxLines(1)
            }
            .width('100%')
            if (this.liveAccount.note.length > 0) {
              Text(this.liveAccount.note)
                .fontSize(11)
                .fontColor('#E2E8F0')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Column({ space: 2 }) {
            Text('当前余额')
              .fontSize(10)
              .fontColor('#E2E8F0')
            Text(FormatUtils.formatCurrency(this.liveAccount.balance, this.currencySymbol, this.hideAmount))
              .fontSize(19)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .alignItems(HorizontalAlign.End)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Divider().color('#33FFFFFF').strokeWidth(0.5)

        Row() {
          Column({ space: 2 }) {
            Text('累计流入')
              .fontSize(10)
              .fontColor('#E2E8F0')
            Text(FormatUtils.formatCurrency(this.totalInflow, this.currencySymbol, this.hideAmount))
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Column({ space: 2 }) {
            Text('累计流出')
              .fontSize(10)
              .fontColor('#E2E8F0')
            Text(FormatUtils.formatCurrency(this.totalOutflow, this.currencySymbol, this.hideAmount))
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Column({ space: 2 }) {
            Text('关联笔数')
              .fontSize(10)
              .fontColor('#E2E8F0')
            Text(`${this.transactions.length} 笔`)
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
          }
          .alignItems(HorizontalAlign.End)
        }
        .width('100%')
      }
      .width('100%')
      .padding(16)
      .borderRadius(16)
      .backgroundColor(this.liveAccount.color)

      // 快捷操作栏
      Row({ space: 10 }) {
        Row({ space: 5 }) {
          AppIcon({
            icon: IconRegistry.UI_EDIT,
            iconSize: 15,
            tintColor: $r('app.color.text_primary')
          })
          Text('编辑账户')
            .fontSize(13)
            .fontColor($r('app.color.text_primary'))
        }
        .layoutWeight(1)
        .height(38)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .borderRadius(12)
        .backgroundColor($r('app.color.bg_input'))
        .onClick(() => {
          const copy: AccountItem = this.liveAccount.clone();
          this.onEditAccount(copy);
        })

        Row({ space: 5 }) {
          AppIcon({
            icon: IconRegistry.UI_TRANSFER,
            iconSize: 15,
            tintColor: $r('app.color.transfer_color')
          })
          Text('记转账')
            .fontSize(13)
            .fontColor($r('app.color.transfer_color'))
        }
        .layoutWeight(1)
        .height(38)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .borderRadius(12)
        .backgroundColor($r('app.color.bg_input'))
        .onClick(() => {
          this.onRequestTransfer();
        })

        Row({ space: 4 }) {
          AppIcon({
            icon: IconRegistry.UI_ADD,
            iconSize: 15,
            tintColor: Color.White
          })
          Text('记一笔')
            .fontSize(13)
            .fontColor(Color.White)
        }
        .layoutWeight(1)
        .height(38)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .borderRadius(12)
        .backgroundColor(this.themePrimary)
        .onClick(() => {
          this.onRequestRecord();
        })
      }
      .width('100%')

      // 账户流水明细
      if (this.transactions.length === 0) {
        Column({ space: 10 }) {
          Stack({ alignContent: Alignment.Center }) {
            Circle()
              .width(58)
              .height(58)
              .fill(this.themePrimarySoft)
            AppIcon({
              icon: this.liveAccount.icon,
              iconSize: 28,
              tintColor: this.themePrimary
            })
          }
          .margin({ top: 28 })
          Text('该账户暂无关联交易流水')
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
              Row({ space: 10 }) {
                Stack({ alignContent: Alignment.Center }) {
                  Circle()
                    .width(36)
                    .height(36)
                    .fill(tx.categoryColor)
                    .opacity(0.16)
                  AppIcon({
                    icon: tx.categoryIcon,
                    iconSize: 18,
                    tintColor: tx.categoryColor
                  })
                }

                Column({ space: 3 }) {
                  Text(
                    tx.transactionType === TransactionType.TRANSFER
                      ? (tx.toAccountId === this.liveAccount.id
                        ? `从 ${tx.accountName} 转入`
                        : `转出至 ${tx.toAccountName}`)
                      : tx.categoryName
                  )
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })

                  Text(
                    `${DateUtils.formatFullDateTime(tx.occurredAt)}` +
                    (tx.note.length > 0 ? ` · ${tx.note}` : '')
                  )
                    .fontSize(11)
                    .fontColor($r('app.color.text_tertiary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Text(
                  `${this.isInflowForAccount(tx) ? '+' : '-'}${FormatUtils.formatCurrency(tx.amount, this.currencySymbol, this.hideAmount)}`
                )
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(
                    this.isInflowForAccount(tx) ? $r('app.color.income_color') : $r('app.color.text_primary')
                  )
              }
              .width('100%')
              .padding({ left: 6, right: 6, top: 11, bottom: 11 })
              .onClick(() => {
                const cloned: TransactionItem = tx.clone();
                this.onRequestEditTransaction(cloned);
              })
            }
            .backgroundColor($r('app.color.bg_card'))
            .swipeAction({ end: this.buildSwipeDelete(tx) })
          }, (tx: TransactionItem) =>
            `acc_tx_${this.liveAccount.id}_${tx.id}_${tx.updatedAt}_${tx.transactionType}_${tx.amount}_${tx.categoryId}_` +
            `${tx.categoryName}_${tx.categoryIcon}_${tx.categoryColor}_${tx.occurredAt}_${tx.note}_` +
            `${tx.toAccountId}_${tx.accountName}_${tx.toAccountName}_${this.hideAmount}_${this.currencySymbol}`
          )
        }
        .divider({ strokeWidth: 0.5, color: $r('app.color.divider'), startMargin: 46 })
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
