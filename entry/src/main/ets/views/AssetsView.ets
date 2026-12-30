import { AppConstants } from '../common/constants/AppConstants';
import { FormatUtils } from '../common/utils/FormatUtils';
import { FormSyncManager } from '../common/utils/FormSyncManager';
import { IconRegistry } from '../common/utils/IconRegistry';
import { AccountDetailSheet } from '../components/AccountDetailSheet';
import { AccountEditSheet } from '../components/AccountEditSheet';
import { AppIcon } from '../components/AppIcon';
import { LedgerRepository } from '../data/LedgerRepository';
import { PreferencesManager } from '../data/PreferencesManager';
import { RdbHelper } from '../data/RdbHelper';
import { AccountItem, AccountSummary, getAccountTypeLabel } from '../model/AccountModel';
import { TransactionItem } from '../model/TransactionModel';

/**
 * 资产页：净资产 / 总资产 / 总负债总览、多账户余额管理、单账户流水查看与快捷转账入口
 */
@Component
export struct AssetsView {
  @Prop topSafeVp: number = 0;
  @Prop @Watch('onActiveTabChange') isActiveTab: boolean = false;
  onRequestTransfer: () => void = () => {};
  onRequestRecord: () => void = () => {};
  onRequestEditTransaction: (tx: TransactionItem) => void = () => {};

  @StorageProp(AppConstants.KEY_DATA_VERSION) @Watch('onDataVersionChange') dataVersion: number = 0;
  @StorageProp(AppConstants.KEY_APP_LOCKED) @Watch('onAppLockedChange') isAppLocked: boolean = false;
  @StorageProp(AppConstants.KEY_HIDE_AMOUNT) hideAmount: boolean = false;
  @StorageProp(AppConstants.KEY_CURRENCY_SYMBOL) currencySymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;
  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SHADOW) themePrimaryShadow: string = '#4812B896';
  @StorageProp(AppConstants.KEY_THEME_GRAD_START) themeGradStart: string = '#10B290';
  @StorageProp(AppConstants.KEY_THEME_GRAD_MID) themeGradMid: string = '#1AC4A4';
  @StorageProp(AppConstants.KEY_THEME_GRAD_END) themeGradEnd: string = '#32D4C6';

  @State accounts: AccountItem[] = [];
  @State summary: AccountSummary = new AccountSummary();
  @State showAccountSheet: boolean = false;
  @State editingAccount: AccountItem | null = null;
  @State showAccountDetailSheet: boolean = false;
  @State selectedAccount: AccountItem = new AccountItem();

  private repo: LedgerRepository = LedgerRepository.getInstance();
  private hasLoadedOnce: boolean = false;
  private isDirty: boolean = true;
  private loadSeq: number = 0;
  private sheetTransitionTimer: number = -1;
  private isDisposed: boolean = false;

  aboutToAppear(): void {
    this.isDisposed = false;
    if (this.isActiveTab) {
      this.reloadAssets();
    }
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
    if (this.sheetTransitionTimer >= 0) {
      clearTimeout(this.sheetTransitionTimer);
      this.sheetTransitionTimer = -1;
    }
  }

  onAppLockedChange(): void {
    if (this.isAppLocked) {
      if (this.sheetTransitionTimer >= 0) {
        clearTimeout(this.sheetTransitionTimer);
        this.sheetTransitionTimer = -1;
      }
      this.showAccountDetailSheet = false;
      this.showAccountSheet = false;
      this.editingAccount = null;
    }
  }

  private scheduleAfterDetailDismiss(action: () => void): void {
    this.showAccountDetailSheet = false;
    if (this.sheetTransitionTimer >= 0) {
      clearTimeout(this.sheetTransitionTimer);
    }
    this.sheetTransitionTimer = setTimeout(() => {
      this.sheetTransitionTimer = -1;
      if (this.isDisposed || this.isAppLocked) {
        return;
      }
      action();
    }, 180);
  }

  onActiveTabChange(): void {
    if (!this.isActiveTab) {
      if (this.sheetTransitionTimer >= 0) {
        clearTimeout(this.sheetTransitionTimer);
        this.sheetTransitionTimer = -1;
      }
      this.showAccountDetailSheet = false;
      this.showAccountSheet = false;
      this.editingAccount = null;
      return;
    }
    if (this.isDirty || !this.hasLoadedOnce) {
      this.reloadAssets();
    }
  }

  onDataVersionChange(): void {
    if (this.isActiveTab) {
      this.reloadAssets();
    } else {
      this.isDirty = true;
    }
  }

  private async reloadAssets(): Promise<void> {
    if (!RdbHelper.getInstance().isReady()) {
      return;
    }
    const seq: number = ++this.loadSeq;
    try {
      const nextAccounts: AccountItem[] = await this.repo.getAccounts();
      const nextSummary: AccountSummary = await this.repo.getAccountSummary();
      if (seq !== this.loadSeq || this.isDisposed) {
        return;
      }
      this.isDirty = false;
      this.hasLoadedOnce = true;
      this.accounts = nextAccounts;
      this.summary = nextSummary;
    } catch (_err) {
      if (seq === this.loadSeq && !this.isDisposed) {
        this.isDirty = true;
      }
    }
  }

  private openCreateAccount(): void {
    this.editingAccount = null;
    this.showAccountSheet = true;
  }

  private openEditAccount(account: AccountItem): void {
    this.editingAccount = account.clone();
    this.showAccountSheet = true;
  }

  private openAccountDetail(account: AccountItem): void {
    this.selectedAccount = account.clone();
    this.showAccountDetailSheet = true;
  }

  @Builder
  private buildAccountSheetContent() {
    AccountEditSheet({
      editingAccount: this.editingAccount,
      onDismiss: () => {
        this.showAccountSheet = false;
      }
    })
  }

  @Builder
  private buildAccountDetailSheetContent() {
    AccountDetailSheet({
      account: this.selectedAccount,
      onDismiss: () => {
        this.showAccountDetailSheet = false;
      },
      onEditAccount: (acc: AccountItem) => {
        const cloned: AccountItem = acc.clone();
        this.scheduleAfterDetailDismiss(() => {
          this.openEditAccount(cloned);
        });
      },
      onRequestTransfer: () => {
        this.scheduleAfterDetailDismiss(() => {
          this.onRequestTransfer();
        });
      },
      onRequestRecord: () => {
        this.scheduleAfterDetailDismiss(() => {
          this.onRequestRecord();
        });
      },
      onRequestEditTransaction: (tx: TransactionItem) => {
        const cloned: TransactionItem = tx.clone();
        this.scheduleAfterDetailDismiss(() => {
          this.onRequestEditTransaction(cloned);
        });
      }
    })
  }

  build() {
    Column() {
      // 顶部栏
      Row() {
        Text('多账户资产')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))

        Row({ space: 10 }) {
          Row() {
            AppIcon({
              icon: this.hideAmount ? IconRegistry.UI_EYE_OFF : IconRegistry.UI_EYE_ON,
              iconSize: 19,
              tintColor: $r('app.color.text_secondary')
            })
          }
          .padding(6)
          .onClick(() => {
            PreferencesManager.getInstance().setHideAmount(!this.hideAmount).then(() => {
              FormSyncManager.syncAllWidgets();
            }).catch(() => {});
          })

          Row({ space: 4 }) {
            AppIcon({
              icon: IconRegistry.UI_ADD,
              iconSize: 15,
              tintColor: Color.White
            })
            Text('新建账户')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(Color.White)
          }
          .height(32)
          .padding({ left: 11, right: 13 })
          .borderRadius(16)
          .backgroundColor(this.themePrimary)
          .alignItems(VerticalAlign.Center)
          .onClick(() => this.openCreateAccount())
        }
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .alignItems(VerticalAlign.Center)
      .padding({ left: 16, right: 16, top: this.topSafeVp + 12, bottom: 12 })
      .backgroundColor($r('app.color.bg_card'))
      .zIndex(10)

      Scroll() {
        Column({ space: 14 }) {
          // 净资产主卡片（薄荷马卡龙元气风格，随主题色与系统时段渐变）
          Column({ space: 16 }) {
            Row({ space: 10 }) {
              Column({ space: 5 }) {
                Row({ space: 6 }) {
                  Text('净资产（资产 - 负债）')
                    .fontSize(12)
                    .fontColor('#E4FFFFFF')
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .flexShrink(1)
                  Row({ space: 3 }) {
                    Column().width(10).height(4).borderRadius(2).backgroundColor('#FF858F')
                    Column().width(10).height(4).borderRadius(2).backgroundColor('#FFE066')
                    Column().width(10).height(4).borderRadius(2).backgroundColor('#6CC8FF')
                  }
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)

                Text(FormatUtils.formatCurrency(this.summary.netWorth, this.currencySymbol, this.hideAmount))
                  .fontSize(28)
                  .minFontSize(18)
                  .maxFontSize(28)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Row({ space: 5 }) {
                AppIcon({
                  icon: IconRegistry.UI_TRANSFER,
                  iconSize: 14,
                  tintColor: Color.White
                })
                Text('记转账')
                  .fontSize(12)
                  .minFontSize(10)
                  .maxFontSize(12)
                  .maxLines(1)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(Color.White)
              }
              .height(34)
              .padding({ left: 12, right: 14 })
              .borderRadius(17)
              .backgroundColor('#32FFFFFF')
              .border({ width: 1, color: '#45FFFFFF' })
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                this.onRequestTransfer();
              })
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            .alignItems(VerticalAlign.Center)

            Divider().color('#33FFFFFF').strokeWidth(0.6)

            Row() {
              Column({ space: 3 }) {
                Text('总资产')
                  .fontSize(11)
                  .fontColor('#E0FFFFFF')
                Text(FormatUtils.formatCurrency(this.summary.totalAssets, this.currencySymbol, this.hideAmount))
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Column({ space: 3 }) {
                Text('总负债')
                  .fontSize(11)
                  .fontColor('#E0FFFFFF')
                Text(FormatUtils.formatCurrency(this.summary.totalLiabilities, this.currencySymbol, this.hideAmount))
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.summary.totalLiabilities > 0 ? '#FFE0E3' : Color.White)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Column({ space: 3 }) {
                Text('账户数')
                  .fontSize(11)
                  .fontColor('#E0FFFFFF')
                Text(`${this.summary.accountCount} 个`)
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
              }
              .alignItems(HorizontalAlign.End)
            }
            .width('100%')
          }
          .width('100%')
          .padding(18)
          .borderRadius(22)
          .linearGradient({
            direction: GradientDirection.RightBottom,
            colors: [[this.themeGradStart, 0.0], [this.themeGradMid, 0.55], [this.themeGradEnd, 1.0]]
          })
          .shadow({ radius: 16, color: this.themePrimaryShadow, offsetX: 0, offsetY: 6 })

          // 账户清单标题
          Row() {
            Text('全部账户')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Text('点击账户查看流水与编辑')
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
          }
          .width('100%')
          .justifyContent(FlexAlign.SpaceBetween)
          .padding({ left: 2, right: 2 })

          // 账户列表
          Column({ space: 10 }) {
            ForEach(this.accounts, (acc: AccountItem) => {
              Row({ space: 12 }) {
                Stack({ alignContent: Alignment.Center }) {
                  Circle()
                    .width(44)
                    .height(44)
                    .fill(acc.color)
                    .opacity(0.16)
                  AppIcon({
                    icon: acc.icon,
                    iconSize: 22,
                    tintColor: acc.color
                  })
                }

                Column({ space: 4 }) {
                  Row({ space: 6 }) {
                    Text(acc.name)
                      .fontSize(15)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .flexShrink(1)
                    Text(getAccountTypeLabel(acc.accountType))
                      .fontSize(10)
                      .fontColor(acc.color)
                      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                      .borderRadius(6)
                      .backgroundColor($r('app.color.bg_input'))
                    if (!acc.includeInNetWorth) {
                      Text('不计净资产')
                        .fontSize(10)
                        .fontColor($r('app.color.text_tertiary'))
                        .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                        .borderRadius(6)
                        .backgroundColor($r('app.color.bg_input'))
                    }
                  }
                  .width('100%')

                  Text(acc.note.length > 0 ? acc.note : '点击查看账户流水与校准余额')
                    .fontSize(12)
                    .fontColor($r('app.color.text_tertiary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Row({ space: 4 }) {
                  Column({ space: 2 }) {
                    Text(FormatUtils.formatCurrency(acc.balance, this.currencySymbol, this.hideAmount))
                      .fontSize(16)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(acc.balance < 0 ? $r('app.color.expense_color') : $r('app.color.text_primary'))
                    if (acc.balance < 0) {
                      Text('待还欠款')
                        .fontSize(10)
                        .fontColor($r('app.color.expense_color'))
                    }
                  }
                  .alignItems(HorizontalAlign.End)

                  AppIcon({
                    icon: IconRegistry.UI_ARROW_RIGHT,
                    iconSize: 18,
                    tintColor: $r('app.color.text_tertiary')
                  })
                }
              }
              .width('100%')
              .padding(14)
              .borderRadius(18)
              .backgroundColor($r('app.color.bg_card'))
              .onClick(() => this.openAccountDetail(acc))
            }, (acc: AccountItem) =>
              `acc_${acc.id}_${acc.balance}_${acc.name}_${acc.color}_${acc.icon}_${acc.accountType}_${acc.includeInNetWorth}_${acc.note}_${this.hideAmount}_${this.currencySymbol}`
            )
          }
          .width('100%')

          // 同步说明提示
          Row({ space: 8 }) {
            AppIcon({
              icon: IconRegistry.UI_SPARKLES,
              iconSize: 16,
              tintColor: this.themePrimary
            })
            Text('记一笔支出、收入或转账时，对应账户余额将通过 SQLite 事务实时自动联动增减。')
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .layoutWeight(1)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .padding(12)
          .borderRadius(12)
          .backgroundColor(this.themePrimarySoft)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 24 })
      }
      .layoutWeight(1)
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .bindSheet($$this.showAccountDetailSheet, this.buildAccountDetailSheetContent(), {
        height: SheetSize.LARGE,
        showClose: false,
        dragBar: true,
        backgroundColor: $r('app.color.bg_card')
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_page'))
    .bindSheet($$this.showAccountSheet, this.buildAccountSheetContent(), {
      height: SheetSize.LARGE,
      showClose: false,
      dragBar: true,
      backgroundColor: $r('app.color.bg_card'),
      onDisappear: () => {
        if (!this.showAccountSheet) {
          this.editingAccount = null;
        }
      }
    })
  }
}
