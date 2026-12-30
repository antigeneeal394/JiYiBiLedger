import { AppConstants } from '../common/constants/AppConstants';
import {
  ConsentSummaryItem,
  PolicySection,
  PolicyTextSegment,
  PrivacyPolicyContent,
  SensitiveInfoItem
} from '../common/constants/PrivacyPolicyContent';
import { IconRegistry } from '../common/utils/IconRegistry';
import { AppIcon } from './AppIcon';

const MODE_SUMMARY: number = 0;
const MODE_PRIVACY_FULL: number = 1;
const MODE_TERMS_FULL: number = 2;

/**
 * 首次启动《隐私政策与用户协议》合规同意弹窗：
 * - 顶层 zIndex(1000)，仅纯叶子遮罩使用 HitTestMode.Block（绝不挂在含子节点卡片容器上）
 * - 支持在同意前原地展开阅读《隐私政策》与《用户服务协议》全文，并对个人敏感信息以字体加粗、增大字号、醒目红色及下划线突出明示
 * - 提供明确对等的「不同意并退出」与「同意并继续」选项，拒绝后不初始化业务数据库并优雅退出
 */
@Component
export struct PrivacyConsentModal {
  onAgree: (onError?: () => void) => void = () => {};
  onDecline: () => void = () => {};

  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SHADOW) themePrimaryShadow: string = '#4812B896';
  @StorageProp(AppConstants.KEY_THEME_GRAD_START) themeGradStart: string = '#10B290';
  @StorageProp(AppConstants.KEY_THEME_GRAD_END) themeGradEnd: string = '#32D4C6';

  @State viewMode: number = MODE_SUMMARY;
  @State isSubmitting: boolean = false;

  private getActiveSections(): PolicySection[] {
    return this.viewMode === MODE_TERMS_FULL
      ? PrivacyPolicyContent.TERMS_SECTIONS
      : PrivacyPolicyContent.PRIVACY_SECTIONS;
  }

  @Builder
  private buildSensitiveFullBox() {
    Column({ space: 8 }) {
      Row({ space: 6 }) {
        Text('重要提示')
          .fontSize(10.5)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .borderRadius(6)
          .backgroundColor($r('app.color.sensitive_highlight'))
        Text(PrivacyPolicyContent.SENSITIVE_NOTICE_TITLE)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.sensitive_highlight'))
          .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Text(PrivacyPolicyContent.SENSITIVE_NOTICE_INTRO)
        .fontSize(12)
        .lineHeight(19)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .width('100%')

      ForEach(PrivacyPolicyContent.SENSITIVE_INFO_ITEMS, (item: SensitiveInfoItem, idx: number) => {
        Column({ space: 4 }) {
          Text(item.category)
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.sensitive_highlight'))
            .width('100%')
          Text() {
            Span('涉及敏感信息：')
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Span(item.fields)
              .fontSize(13.5)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.sensitive_highlight'))
              .decoration({ type: TextDecorationType.Underline, color: $r('app.color.sensitive_highlight') })
          }
          .lineHeight(20)
          .width('100%')
          Text(item.purposeAndProtection)
            .fontSize(11.5)
            .lineHeight(18)
            .fontColor($r('app.color.text_secondary'))
            .width('100%')
        }
        .width('100%')
        .padding(9)
        .borderRadius(10)
        .backgroundColor($r('app.color.bg_card'))
        .alignItems(HorizontalAlign.Start)
      }, (item: SensitiveInfoItem, idx: number) => `modal_sens_${idx}_${item.category}`)
    }
    .width('100%')
    .padding(12)
    .borderRadius(12)
    .backgroundColor($r('app.color.sensitive_bg'))
    .border({ width: 1.5, color: $r('app.color.sensitive_border') })
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 叶子半透明遮罩（唯一 HitTestMode.Block 节点，防止穿透操作下层主界面）
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#99000000')
        .hitTestBehavior(HitTestMode.Block)

      // 居中合规弹窗卡片（不设 HitTestMode.Block，确保内部全部按钮与滚动可交互）
      Column() {
        if (this.viewMode === MODE_SUMMARY) {
          // 顶部品牌与标题区（展示方案 D 立体记账本徽标）
          Column({ space: 8 }) {
            Stack({ alignContent: Alignment.Center }) {
              Column()
                .width(64)
                .height(64)
                .borderRadius(20)
                .linearGradient({
                  direction: GradientDirection.RightBottom,
                  colors: [[this.themeGradStart, 0.0], [this.themeGradEnd, 1.0]]
                })
                .shadow({ radius: 12, color: this.themePrimaryShadow, offsetX: 0, offsetY: 4 })
              Image($r('app.media.brand_mascot'))
                .width(48)
                .height(48)
                .objectFit(ImageFit.Contain)
            }

            Text(`欢迎使用${AppConstants.APP_NAME}`)
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))

            Text(`隐私政策与用户协议（更新于 ${PrivacyPolicyContent.EFFECTIVE_DATE}）`)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
          }
          .width('100%')
          .padding({ top: 20, bottom: 12, left: 20, right: 20 })
          .alignItems(HorizontalAlign.Center)

          // 可滚动核心隐私要点 + 敏感信息突出提示 + 全文入口
          Scroll() {
            Column({ space: 12 }) {
              // 敏感个人信息首屏突出明示框
              Column({ space: 5 }) {
                Text('敏感个人信息特别提示')
                  .fontSize(14.5)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.sensitive_highlight'))
                  .width('100%')
                Text() {
                  Span('本应用纯本机离线处理您主动录入的')
                    .fontSize(12)
                    .fontColor($r('app.color.text_primary'))
                  Span('金融账户与个人财产信息（账户名称及余额、收支流水明细、交易金额、预算与周期还贷记录、导入/导出账单备份）')
                    .fontSize(13.5)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.sensitive_highlight'))
                    .decoration({ type: TextDecorationType.Underline, color: $r('app.color.sensitive_highlight') })
                  Span('；仅当您开启应用锁时由系统本地核验')
                    .fontSize(12)
                    .fontColor($r('app.color.text_primary'))
                  Span('指纹、面部（人脸）识别特征')
                    .fontSize(13.5)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.sensitive_highlight'))
                    .decoration({ type: TextDecorationType.Underline, color: $r('app.color.sensitive_highlight') })
                  Span('（不采集原始特征）；不面向')
                    .fontSize(12)
                    .fontColor($r('app.color.text_primary'))
                  Span('不满十四周岁未成年人')
                    .fontSize(13.5)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.sensitive_highlight'))
                    .decoration({ type: TextDecorationType.Underline, color: $r('app.color.sensitive_highlight') })
                  Span('主动收集任何信息。')
                    .fontSize(12)
                    .fontColor($r('app.color.text_primary'))
                }
                .lineHeight(20)
                .width('100%')
              }
              .width('100%')
              .padding(11)
              .borderRadius(12)
              .backgroundColor($r('app.color.sensitive_bg'))
              .border({ width: 1.5, color: $r('app.color.sensitive_border') })
              .alignItems(HorizontalAlign.Start)

              Text('请您在使用前仔细阅读并充分理解以下隐私保护承诺：')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
                .width('100%')

              Column({ space: 8 }) {
                ForEach(PrivacyPolicyContent.CONSENT_SUMMARY_ITEMS, (item: ConsentSummaryItem, idx: number) => {
                  Row({ space: 8 }) {
                    Circle()
                      .width(6)
                      .height(6)
                      .fill(this.themePrimary)
                      .margin({ top: 7 })
                    Text() {
                      ForEach(item.segments, (seg: PolicyTextSegment, sIdx: number) => {
                        Span(seg.text)
                          .fontSize(seg.sensitive ? 13.5 : 12)
                          .fontWeight(seg.sensitive ? FontWeight.Bold : FontWeight.Normal)
                          .fontColor(seg.sensitive ? $r('app.color.sensitive_highlight') : $r('app.color.text_secondary'))
                          .decoration({
                            type: seg.sensitive ? TextDecorationType.Underline : TextDecorationType.None,
                            color: $r('app.color.sensitive_highlight')
                          })
                      }, (seg: PolicyTextSegment, sIdx: number) => `consent_seg_${idx}_${sIdx}_${seg.sensitive ? 1 : 0}`)
                    }
                    .lineHeight(20)
                    .layoutWeight(1)
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Top)
                }, (item: ConsentSummaryItem, idx: number) => `consent_pt_${idx}_${item.text.length}`)
              }
              .width('100%')
              .padding(12)
              .borderRadius(12)
              .backgroundColor($r('app.color.bg_input'))

              // 点击阅读完整协议入口（固定两列按钮，无 FlexWrap）
              Row({ space: 10 }) {
                Row({ space: 5 }) {
                  AppIcon({
                    icon: IconRegistry.UI_SHIELD,
                    iconSize: 14,
                    tintColor: this.themePrimary
                  })
                  Text('《隐私政策》全文')
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.themePrimary)
                    .maxLines(1)
                }
                .layoutWeight(1)
                .height(36)
                .borderRadius(10)
                .backgroundColor(this.themePrimarySoft)
                .justifyContent(FlexAlign.Center)
                .alignItems(VerticalAlign.Center)
                .onClick(() => {
                  this.viewMode = MODE_PRIVACY_FULL;
                })

                Row({ space: 5 }) {
                  AppIcon({
                    icon: IconRegistry.UI_LIST,
                    iconSize: 14,
                    tintColor: this.themePrimary
                  })
                  Text('《用户服务协议》')
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.themePrimary)
                    .maxLines(1)
                }
                .layoutWeight(1)
                .height(36)
                .borderRadius(10)
                .backgroundColor(this.themePrimarySoft)
                .justifyContent(FlexAlign.Center)
                .alignItems(VerticalAlign.Center)
                .onClick(() => {
                  this.viewMode = MODE_TERMS_FULL;
                })
              }
              .width('100%')

              Text('点击「同意并继续」即表示您已阅读并同意《隐私政策》与《用户服务协议》。如您不同意，可点击「不同意并退出」，本应用不会保存任何账务数据。')
                .fontSize(11)
                .lineHeight(17)
                .fontColor($r('app.color.text_tertiary'))
                .width('100%')
            }
            .width('100%')
            .padding({ left: 20, right: 20, bottom: 12 })
          }
          .layoutWeight(1)
          .align(Alignment.TopStart)
          .scrollBar(BarState.Off)
          .width('100%')
        } else {
          // 全文阅读模式（隐私政策 / 用户协议）
          Row() {
            Row({ space: 4 }) {
              AppIcon({
                icon: IconRegistry.UI_ARROW_LEFT,
                iconSize: 18,
                tintColor: this.themePrimary
              })
              Text('返回')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.themePrimary)
            }
            .alignItems(VerticalAlign.Center)
            .padding({ right: 8, top: 4, bottom: 4 })
            .onClick(() => {
              this.viewMode = MODE_SUMMARY;
            })

            Text(this.viewMode === MODE_TERMS_FULL ? '用户服务协议' : '隐私政策')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
              .textAlign(TextAlign.Center)

            Text(this.viewMode === MODE_TERMS_FULL ? '看隐私' : '看协议')
              .fontSize(12)
              .fontColor(this.themePrimary)
              .padding({ left: 8, top: 4, bottom: 4 })
              .onClick(() => {
                this.viewMode = this.viewMode === MODE_TERMS_FULL ? MODE_PRIVACY_FULL : MODE_TERMS_FULL;
              })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 16, bottom: 10 })
          .alignItems(VerticalAlign.Center)

          Divider().color($r('app.color.divider')).strokeWidth(0.5)

          Scroll() {
            Column({ space: 14 }) {
              if (this.viewMode === MODE_PRIVACY_FULL) {
                this.buildSensitiveFullBox()
              }

              ForEach(this.getActiveSections(), (sec: PolicySection, idx: number) => {
                Column({ space: 5 }) {
                  Text(sec.title)
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                    .width('100%')
                  Text() {
                    ForEach(sec.segments, (seg: PolicyTextSegment, segIdx: number) => {
                      Span(seg.text)
                        .fontSize(seg.sensitive ? 14 : 12)
                        .fontWeight(seg.sensitive ? FontWeight.Bold : FontWeight.Normal)
                        .fontColor(seg.sensitive ? $r('app.color.sensitive_highlight') : $r('app.color.text_secondary'))
                        .decoration({
                          type: seg.sensitive ? TextDecorationType.Underline : TextDecorationType.None,
                          color: $r('app.color.sensitive_highlight')
                        })
                    }, (seg: PolicyTextSegment, segIdx: number) => `full_seg_${this.viewMode}_${idx}_${segIdx}_${seg.sensitive ? 1 : 0}`)
                  }
                  .lineHeight(21)
                  .width('100%')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }, (sec: PolicySection, idx: number) => `full_${this.viewMode}_${idx}_${sec.title}`)
            }
            .width('100%')
            .padding({ left: 18, right: 18, top: 12, bottom: 16 })
          }
          .layoutWeight(1)
          .align(Alignment.TopStart)
          .scrollBar(BarState.Auto)
          .width('100%')
        }

        Divider().color($r('app.color.divider')).strokeWidth(0.5)

        // 底部吸底对等操作按钮栏
        Row({ space: 10 }) {
          Button('不同意并退出')
            .layoutWeight(1)
            .height(44)
            .borderRadius(14)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_secondary'))
            .backgroundColor($r('app.color.bg_input'))
            .enabled(!this.isSubmitting)
            .onClick(() => {
              if (this.isSubmitting) {
                return;
              }
              this.onDecline();
            })

          Button(this.isSubmitting ? '正在进入...' : '同意并继续')
            .layoutWeight(1)
            .height(44)
            .borderRadius(14)
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .backgroundColor(this.themePrimary)
            .enabled(!this.isSubmitting)
            .onClick(() => {
              if (this.isSubmitting) {
                return;
              }
              this.isSubmitting = true;
              this.onAgree(() => {
                this.isSubmitting = false;
              });
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 16 })
      }
      .width('90%')
      .height('74%')
      .constraintSize({ maxWidth: 420, maxHeight: '86%' })
      .borderRadius(24)
      .backgroundColor($r('app.color.bg_card'))
      .shadow({ radius: 28, color: '#44000000', offsetX: 0, offsetY: 10 })
      .clip(true)
      .onClick(() => {})
    }
    .width('100%')
    .height('100%')
    .zIndex(1000)
  }
}
