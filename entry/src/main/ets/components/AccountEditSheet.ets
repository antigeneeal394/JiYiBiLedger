import { AppConstants } from '../common/constants/AppConstants';
import { FormatUtils } from '../common/utils/FormatUtils';
import { IconRegistry } from '../common/utils/IconRegistry';
import { LedgerRepository } from '../data/LedgerRepository';
import { ACCOUNT_TYPE_LIST, AccountItem, AccountType, AccountTypeMeta } from '../model/AccountModel';
import { AppIcon } from './AppIcon';

/**
 * 新建 / 编辑账户半模态组件
 */
@Component
export struct AccountEditSheet {
  @Prop editingAccount: AccountItem | null = null;
  onDismiss: () => void = () => {};

  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';

  @State nameText: string = '';
  @State accountType: AccountType = AccountType.WECHAT;
  @State balanceText: string = '0';
  @State selectedIcon: string = 'ic_acc_wechat';
  @State selectedColor: string = '#10C469';
  @State includeInNetWorth: boolean = true;
  @State noteText: string = '';
  @State isSaving: boolean = false;
  @State isDeletingAccount: boolean = false;

  private repo: LedgerRepository = LedgerRepository.getInstance();
  private isDisposed: boolean = false;
  private hasUserPickedIcon: boolean = false;
  private hasUserPickedColor: boolean = false;

  aboutToAppear(): void {
    this.isDisposed = false;
    this.hasUserPickedIcon = false;
    this.hasUserPickedColor = false;
    if (this.editingAccount !== null) {
      this.nameText = this.editingAccount.name;
      this.accountType = this.editingAccount.accountType;
      this.balanceText = this.editingAccount.balance.toFixed(2);
      this.selectedIcon = IconRegistry.normalizeKey(this.editingAccount.icon);
      this.selectedColor = this.editingAccount.color;
      this.includeInNetWorth = this.editingAccount.includeInNetWorth;
      this.noteText = this.editingAccount.note;
    } else {
      this.nameText = '';
      this.accountType = AccountType.BANK_CARD;
      this.balanceText = '0';
      this.selectedIcon = 'ic_acc_bank';
      this.selectedColor = '#12B896';
      this.includeInNetWorth = true;
      this.noteText = '';
    }
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
  }

  private selectType(meta: AccountTypeMeta): void {
    this.accountType = meta.type;
    if (this.editingAccount === null) {
      if (!this.hasUserPickedIcon) {
        this.selectedIcon = IconRegistry.normalizeKey(meta.defaultIcon);
      }
      if (!this.hasUserPickedColor) {
        this.selectedColor = meta.defaultColor;
      }
    }
  }

  private getAccountTypeRows(): number[][] {
    const cols: number = 3;
    const rows: number[][] = [];
    for (let i: number = 0; i < ACCOUNT_TYPE_LIST.length; i += cols) {
      const row: number[] = [];
      for (let c: number = 0; c < cols; c++) {
        row.push(i + c < ACCOUNT_TYPE_LIST.length ? i + c : -1);
      }
      rows.push(row);
    }
    return rows;
  }

  private getAccountIconGridRows(): number[][] {
    const cols: number = 4;
    const total: number = AppConstants.ACCOUNT_ICONS.length;
    const rows: number[][] = [];
    for (let i: number = 0; i < total; i += cols) {
      const row: number[] = [];
      for (let c: number = 0; c < cols; c++) {
        row.push(i + c < total ? i + c : -1);
      }
      rows.push(row);
    }
    return rows;
  }

  private async handleSave(): Promise<void> {
    if (this.isSaving || this.isDeletingAccount) {
      return;
    }
    const trimmedName: string = this.nameText.trim();
    if (trimmedName.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请输入账户名称', duration: 1800 });
      return;
    }

    const cleanedBalance: string = this.balanceText.trim().replace(/,/g, '');
    if (cleanedBalance.length > 0 && !/^[+-]?\d+(?:\.\d{1,2})?$/.test(cleanedBalance)) {
      this.getUIContext().getPromptAction().showToast({ message: '请输入有效的余额数字（最多两位小数）', duration: 1800 });
      return;
    }
    const numericBalance: number = cleanedBalance.length === 0 ? 0 : Number(cleanedBalance);
    if (!Number.isFinite(numericBalance) || Math.abs(numericBalance) > 1e12) {
      this.getUIContext().getPromptAction().showToast({ message: '余额超出允许范围', duration: 1800 });
      return;
    }

    const parsedBalance: number = FormatUtils.roundCurrency(numericBalance);
    this.isSaving = true;
    try {
      const account: AccountItem = new AccountItem();
      account.id = this.editingAccount !== null ? this.editingAccount.id : 0;
      account.name = trimmedName;
      account.accountType = this.accountType;
      account.balance = parsedBalance;
      account.icon = this.selectedIcon;
      account.color = this.selectedColor;
      account.includeInNetWorth = this.includeInNetWorth;
      account.note = this.noteText.trim();
      account.sortOrder = this.editingAccount !== null ? this.editingAccount.sortOrder : 10;

      await this.repo.saveAccount(account);
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: this.editingAccount !== null ? '账户已更新' : '账户已添加',
          duration: 1500
        });
        this.onDismiss();
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '保存账户失败';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 1800 });
      }
    } finally {
      this.isSaving = false;
    }
  }

  private confirmDelete(): void {
    if (this.editingAccount === null || this.isSaving || this.isDeletingAccount) {
      return;
    }
    const targetId: number = this.editingAccount.id;
    const targetName: string = this.editingAccount.name;
    this.getUIContext().showAlertDialog({
      title: '删除账户',
      message: `确认删除「${targetName}」？已有历史账单不会被删除，但会显示为未知账户。`,
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '删除',
        fontColor: $r('app.color.expense_color'),
        action: () => {
          if (this.isDisposed || this.isDeletingAccount) {
            return;
          }
          this.isDeletingAccount = true;
          this.repo.deleteAccount(targetId).then(() => {
            if (!this.isDisposed) {
              this.getUIContext().getPromptAction().showToast({ message: '账户已删除', duration: 1500 });
              this.onDismiss();
            }
          }).catch((err: Error) => {
            if (!this.isDisposed) {
              this.getUIContext().getPromptAction().showToast({ message: err.message || '删除账户失败', duration: 1800 });
            }
          }).finally(() => {
            this.isDeletingAccount = false;
          });
        }
      }
    });
  }

  build() {
    Column() {
      Row() {
        Text('取消')
          .fontSize(15)
          .fontColor($r('app.color.text_secondary'))
          .onClick(() => {
            if (!this.isSaving && !this.isDeletingAccount) {
              this.onDismiss();
            }
          })

        Text(this.editingAccount !== null ? '编辑账户' : '新建账户')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))

        Text('保存')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.themePrimary)
          .enabled(!this.isSaving)
          .opacity(this.isSaving ? 0.5 : 1)
          .onClick(() => this.handleSave())
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .padding({ left: 20, right: 20, top: 16, bottom: 12 })

      Scroll() {
        Column({ space: 16 }) {
            // 账户类型选择（确定性 3 列网格，杜绝 FlexWrap 高度误算遮挡下方输入框）
            Column({ space: 8 }) {
              Row({ space: 6 }) {
                Column()
                  .width(3.5)
                  .height(13)
                  .borderRadius(2)
                  .backgroundColor(this.themePrimary)
                Text('账户类型')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              Column({ space: 8 }) {
                ForEach(this.getAccountTypeRows(), (rowIndices: number[], rowIdx: number) => {
                  Row({ space: 8 }) {
                    ForEach(rowIndices, (idx: number, colIdx: number) => {
                      if (idx >= 0 && idx < ACCOUNT_TYPE_LIST.length) {
                        Row({ space: 5 }) {
                          AppIcon({
                            icon: ACCOUNT_TYPE_LIST[idx].defaultIcon,
                            iconSize: 15,
                            tintColor: this.accountType === ACCOUNT_TYPE_LIST[idx].type
                              ? Color.White
                              : ACCOUNT_TYPE_LIST[idx].defaultColor
                          })
                          Text(ACCOUNT_TYPE_LIST[idx].label)
                            .fontSize(13)
                            .fontColor(
                              this.accountType === ACCOUNT_TYPE_LIST[idx].type
                                ? Color.White
                                : $r('app.color.text_primary')
                            )
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                        }
                        .layoutWeight(1)
                        .height(36)
                        .justifyContent(FlexAlign.Center)
                        .alignItems(VerticalAlign.Center)
                        .padding({ left: 8, right: 8 })
                        .borderRadius(12)
                        .backgroundColor(
                          this.accountType === ACCOUNT_TYPE_LIST[idx].type
                            ? ACCOUNT_TYPE_LIST[idx].defaultColor
                            : $r('app.color.bg_input')
                        )
                        .onClick(() => this.selectType(ACCOUNT_TYPE_LIST[idx]))
                      } else {
                        Column()
                          .layoutWeight(1)
                          .height(36)
                      }
                    }, (idx: number, colIdx: number) =>
                      `atype_${rowIdx}_${colIdx}_${idx}_${idx >= 0 && idx < ACCOUNT_TYPE_LIST.length && this.accountType === ACCOUNT_TYPE_LIST[idx].type}`
                    )
                  }
                  .width('100%')
                }, (rowIndices: number[], rowIdx: number) => `atype_row_${rowIdx}_${this.accountType}`)
              }
              .width('100%')
            }
            .width('100%')

          // 账户名称
          Column({ space: 6 }) {
            Row({ space: 6 }) {
              Column()
                .width(3.5)
                .height(13)
                .borderRadius(2)
                .backgroundColor(this.themePrimary)
              Text('账户名称')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            TextInput({ placeholder: '例如：招行储蓄卡 / 微信零钱', text: this.nameText })
              .height(44)
              .borderRadius(12)
              .backgroundColor($r('app.color.bg_input'))
              .fontColor($r('app.color.text_primary'))
              .padding({ left: 14, right: 14 })
              .maxLength(20)
              .onChange((val: string) => {
                this.nameText = val;
              })
          }
          .width('100%')

          // 当前余额
          Column({ space: 6 }) {
            Row() {
              Row({ space: 6 }) {
                Column()
                  .width(3.5)
                  .height(13)
                  .borderRadius(2)
                  .backgroundColor(this.themePrimary)
                Text('当前余额')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
              }
              .alignItems(VerticalAlign.Center)

              Text('信用卡欠款可输入负数，如 -1200')
                .fontSize(11)
                .fontColor($r('app.color.text_tertiary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .flexShrink(1)
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            .alignItems(VerticalAlign.Center)

            TextInput({ placeholder: '0.00', text: this.balanceText })
              .height(44)
              .maxLength(18)
              .borderRadius(12)
              .backgroundColor($r('app.color.bg_input'))
              .fontColor($r('app.color.text_primary'))
              .padding({ left: 14, right: 14 })
              .onChange((val: string) => {
                this.balanceText = val;
              })
          }
          .width('100%')

          // 矢量图标与颜色全量展示（确定性 4×2 图标网格 + 10 色等分平铺，无需横向滚动）
          Column({ space: 8 }) {
            Row({ space: 6 }) {
              Column()
                .width(3.5)
                .height(13)
                .borderRadius(2)
                .backgroundColor(this.themePrimary)
              Text('选择图标')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            Column({ space: 10 }) {
              ForEach(this.getAccountIconGridRows(), (rowIndices: number[], rIdx: number) => {
                Row() {
                  ForEach(rowIndices, (iconIdx: number, cIdx: number) => {
                    if (iconIdx >= 0 && iconIdx < AppConstants.ACCOUNT_ICONS.length) {
                      Column() {
                        Stack({ alignContent: Alignment.Center }) {
                          Circle()
                            .width(42)
                            .height(42)
                            .fill(
                              this.selectedIcon === AppConstants.ACCOUNT_ICONS[iconIdx]
                                ? this.selectedColor
                                : $r('app.color.bg_input')
                            )
                          AppIcon({
                            icon: AppConstants.ACCOUNT_ICONS[iconIdx],
                            iconSize: 20,
                            tintColor: this.selectedIcon === AppConstants.ACCOUNT_ICONS[iconIdx]
                              ? Color.White
                              : $r('app.color.text_secondary')
                          })
                        }
                      }
                      .layoutWeight(1)
                      .alignItems(HorizontalAlign.Center)
                      .onClick(() => {
                        this.hasUserPickedIcon = true;
                        this.selectedIcon = AppConstants.ACCOUNT_ICONS[iconIdx];
                      })
                    } else {
                      Column()
                        .layoutWeight(1)
                        .height(42)
                    }
                  }, (iconIdx: number, cIdx: number) => {
                    if (iconIdx >= 0 && iconIdx < AppConstants.ACCOUNT_ICONS.length) {
                      const icon: string = AppConstants.ACCOUNT_ICONS[iconIdx];
                      return `aicon_${rIdx}_${cIdx}_${icon}_${this.selectedIcon === icon}_${this.selectedColor}`;
                    }
                    return `aicon_empty_${rIdx}_${cIdx}`;
                  })
                }
                .width('100%')
              }, (_row: number[], rIdx: number) => `aicon_row_${rIdx}_${this.selectedIcon}_${this.selectedColor}`)
            }
            .width('100%')
          }
          .width('100%')

          Column({ space: 8 }) {
            Row({ space: 6 }) {
              Column()
                .width(3.5)
                .height(13)
                .borderRadius(2)
                .backgroundColor(this.themePrimary)
              Text('卡片主题色')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            Row() {
              ForEach(AppConstants.COLOR_PALETTE, (colorHex: string) => {
                Column() {
                  Stack({ alignContent: Alignment.Center }) {
                    Circle()
                      .width(26)
                      .height(26)
                      .fill(colorHex)
                    if (this.selectedColor === colorHex) {
                      Circle()
                        .width(9)
                        .height(9)
                        .fill(Color.White)
                    }
                  }
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Center)
                .padding({ top: 3, bottom: 3 })
                .onClick(() => {
                  this.hasUserPickedColor = true;
                  this.selectedColor = colorHex;
                })
              }, (colorHex: string) => `acolor_${colorHex}_${this.selectedColor === colorHex}`)
            }
            .width('100%')
          }
          .width('100%')

          // 计入净资产开关
          Row() {
            Column({ space: 2 }) {
              Text('计入总资产/净资产')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text('关闭后仅保留记录，不参与总资产汇总')
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Toggle({ type: ToggleType.Switch, isOn: this.includeInNetWorth })
              .selectedColor(this.themePrimary)
              .onChange((isOn: boolean) => {
                this.includeInNetWorth = isOn;
              })
          }
          .width('100%')
          .justifyContent(FlexAlign.SpaceBetween)
          .padding(14)
          .borderRadius(12)
          .backgroundColor($r('app.color.bg_card_elevated'))

          // 备注
          Column({ space: 6 }) {
            Text('备注（选填）')
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')
            TextInput({ placeholder: '例如：还款日每月10号', text: this.noteText })
              .height(44)
              .borderRadius(12)
              .backgroundColor($r('app.color.bg_input'))
              .fontColor($r('app.color.text_primary'))
              .padding({ left: 14, right: 14 })
              .maxLength(30)
              .onChange((val: string) => {
                this.noteText = val;
              })
          }
          .width('100%')

          if (this.editingAccount !== null) {
            Button('删除此账户')
              .width('100%')
              .height(44)
              .borderRadius(12)
              .fontSize(15)
              .fontColor($r('app.color.expense_color'))
              .backgroundColor($r('app.color.danger_soft'))
              .margin({ top: 6 })
              .enabled(!this.isSaving && !this.isDeletingAccount)
              .opacity(this.isSaving || this.isDeletingAccount ? 0.5 : 1)
              .onClick(() => this.confirmDelete())
          }
        }
        .width('100%')
        .padding({ left: 20, right: 20, bottom: 28 })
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
