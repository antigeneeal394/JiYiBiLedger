import { common } from '@kit.AbilityKit';
import { AppConstants } from '../common/constants/AppConstants';
import {
  PermissionDisclosureItem,
  PolicySection,
  PrivacyPolicyContent
} from '../common/constants/PrivacyPolicyContent';
import { IconRegistry } from '../common/utils/IconRegistry';
import { AppBootstrapHelper } from '../data/AppBootstrapHelper';
import { AppIcon } from './AppIcon';

export const PRIVACY_TAB_POLICY: number = 0;
export const PRIVACY_TAB_TERMS: number = 1;
export const PRIVACY_TAB_ABOUT: number = 2;

/**
 * 应用内常驻《隐私政策》《用户服务协议》及「权限与关于」半模态页：
 * - 纯离线完整查阅隐私政策与用户协议
 * - 透明展示系统权限清单、版本/包名信息与开源图标致谢
 * - 支持一键撤回隐私政策同意（符合华为应用市场正式上架隐私合规要求）
 */
@Component
export struct PrivacyPolicySheet {
  @Prop initialTab: number = PRIVACY_TAB_POLICY;
  onDismiss: () => void = () => {};

  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#0F9D7A';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E6F6F1';

  @State activeTab: number = PRIVACY_TAB_POLICY;

  aboutToAppear(): void {
    this.activeTab = this.initialTab;
  }

  private confirmWithdrawConsent(): void {
    this.getUIContext().showAlertDialog({
      title: '撤回隐私政策同意',
      message: '撤回同意后应用将立即退出，下次打开时会重新请您确认《隐私政策与用户协议》。您已记录的本地账单不会被删除。确认撤回？',
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '确认撤回并退出',
        fontColor: '#E5484D',
        action: () => {
          AppBootstrapHelper.withdrawPrivacyConsent().then(() => {
            const ctx: common.UIAbilityContext | undefined =
              this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
            if (ctx !== undefined) {
              ctx.terminateSelf().catch(() => {});
            }
          }).catch(() => {});
        }
      }
    });
  }

  @Builder
  private buildTabChip(tabIndex: number, label: string) {
    Text(label)
      .layoutWeight(1)
      .height(34)
      .textAlign(TextAlign.Center)
      .borderRadius(10)
      .fontSize(13)
      .fontWeight(this.activeTab === tabIndex ? FontWeight.Bold : FontWeight.Medium)
      .fontColor(this.activeTab === tabIndex ? Color.White : $r('app.color.text_secondary'))
      .backgroundColor(this.activeTab === tabIndex ? this.themePrimary : Color.Transparent)
      .onClick(() => {
        this.activeTab = tabIndex;
      })
  }

  @Builder
  private buildInfoLine(label: string, value: string) {
    Row({ space: 10 }) {
      Text(label)
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
      Text(value)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
        .textAlign(TextAlign.End)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .padding({ top: 10, bottom: 10 })
  }

  build() {
    Column() {
      // 顶部标题栏
      Row() {
        Row({ space: 8 }) {
          AppIcon({
            icon: IconRegistry.UI_SHIELD,
            iconSize: 20,
            tintColor: this.themePrimary
          })
          Text('隐私合规与关于')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
        }
        .alignItems(VerticalAlign.Center)

        Text('完成')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.themePrimary)
          .padding({ left: 10, right: 4, top: 6, bottom: 6 })
          .onClick(() => this.onDismiss())
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .alignItems(VerticalAlign.Center)
      .padding({ left: 20, right: 20, top: 16, bottom: 10 })

      // 顶部三段切换
      Row({ space: 4 }) {
        this.buildTabChip(PRIVACY_TAB_POLICY, '隐私政策')
        this.buildTabChip(PRIVACY_TAB_TERMS, '用户协议')
        this.buildTabChip(PRIVACY_TAB_ABOUT, '权限与关于')
      }
      .width('100%')
      .padding(4)
      .margin({ left: 16, right: 16, bottom: 10 })
      .borderRadius(12)
      .backgroundColor($r('app.color.bg_input'))

      Scroll() {
        Column({ space: 14 }) {
          if (this.activeTab === PRIVACY_TAB_POLICY || this.activeTab === PRIVACY_TAB_TERMS) {
            Row({ space: 8 }) {
              AppIcon({
                icon: IconRegistry.UI_SHIELD,
                iconSize: 16,
                tintColor: this.themePrimary
              })
              Text(`生效日期：${PrivacyPolicyContent.EFFECTIVE_DATE} · 纯本地离线零数据上传`)
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.themePrimary)
                .layoutWeight(1)
            }
            .width('100%')
            .padding(12)
            .borderRadius(12)
            .backgroundColor(this.themePrimarySoft)
            .alignItems(VerticalAlign.Center)

            Column({ space: 14 }) {
              ForEach(
                this.activeTab === PRIVACY_TAB_POLICY
                  ? PrivacyPolicyContent.PRIVACY_SECTIONS
                  : PrivacyPolicyContent.TERMS_SECTIONS,
                (sec: PolicySection, idx: number) => {
                  Column({ space: 6 }) {
                    Text(sec.title)
                      .fontSize(15)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                      .width('100%')
                    Text(sec.body)
                      .fontSize(13)
                      .lineHeight(21)
                      .fontColor($r('app.color.text_secondary'))
                      .width('100%')
                  }
                  .width('100%')
                  .padding(14)
                  .borderRadius(14)
                  .backgroundColor($r('app.color.bg_card_elevated'))
                  .alignItems(HorizontalAlign.Start)
                },
                (sec: PolicySection, idx: number) => `sheet_sec_${this.activeTab}_${idx}_${sec.title}`
              )
            }
            .width('100%')
          } else {
            // 权限清单与关于应用
            Column({ space: 8 }) {
              Text('应用权限透明清单（共 1 项）')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
                .width('100%')

              ForEach(PrivacyPolicyContent.PERMISSION_DISCLOSURES, (item: PermissionDisclosureItem) => {
                Column({ space: 6 }) {
                  Row() {
                    Text(item.name)
                      .fontSize(14)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                    Text('可选触发')
                      .fontSize(11)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.themePrimary)
                      .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                      .borderRadius(8)
                      .backgroundColor(this.themePrimarySoft)
                  }
                  .width('100%')
                  .justifyContent(FlexAlign.SpaceBetween)

                  Text(item.permission)
                    .fontSize(11)
                    .fontColor($r('app.color.text_tertiary'))
                    .width('100%')
                  Text(`用途说明：${item.usage}`)
                    .fontSize(12)
                    .lineHeight(19)
                    .fontColor($r('app.color.text_secondary'))
                    .width('100%')
                  Text(`触发时机：${item.trigger}`)
                    .fontSize(12)
                    .lineHeight(19)
                    .fontColor($r('app.color.text_secondary'))
                    .width('100%')
                }
                .width('100%')
                .padding(14)
                .borderRadius(14)
                .backgroundColor($r('app.color.bg_card_elevated'))
                .alignItems(HorizontalAlign.Start)
              }, (item: PermissionDisclosureItem) => `perm_${item.permission}`)

              Text('注：本应用未申请任何联网权限（INTERNET），不会接入第三方广告或统计 SDK。')
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
                .width('100%')
            }
            .width('100%')

            // 应用基础与合规信息卡片
            Column() {
              this.buildInfoLine('应用名称', AppConstants.APP_NAME)
              Divider().color($r('app.color.divider')).strokeWidth(0.5)
              this.buildInfoLine('当前版本', `v${AppConstants.APP_VERSION}`)
              Divider().color($r('app.color.divider')).strokeWidth(0.5)
              this.buildInfoLine('应用包名', AppConstants.BUNDLE_NAME)
              Divider().color($r('app.color.divider')).strokeWidth(0.5)
              this.buildInfoLine('数据存储', '纯本地沙箱（SQLite + Preferences）')
              Divider().color($r('app.color.divider')).strokeWidth(0.5)
              this.buildInfoLine('第三方 SDK', '无（纯原生 HarmonyOS API 12）')
              Divider().color($r('app.color.divider')).strokeWidth(0.5)
              this.buildInfoLine('图标开源致谢', 'RemixIcon (Apache-2.0)')
              Divider().color($r('app.color.divider')).strokeWidth(0.5)
              this.buildInfoLine('在线隐私网址', AppConstants.PRIVACY_POLICY_URL)
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 4, bottom: 4 })
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_card_elevated'))

            // 撤回同意按钮（华为应用市场合规必需能力）
            Button('撤回隐私政策同意并退出')
              .width('100%')
              .height(44)
              .borderRadius(12)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.expense_color'))
              .backgroundColor($r('app.color.danger_soft'))
              .onClick(() => {
                this.confirmWithdrawConsent();
              })
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 28 })
      }
      .layoutWeight(1)
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_card'))
  }
}
