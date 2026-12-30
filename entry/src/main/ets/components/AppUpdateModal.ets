import { AppConstants } from '../common/constants/AppConstants';
import {
  APP_CHANGELOG,
  AppUpdateHelper,
  ReleaseNoteItem
} from '../common/utils/AppUpdateHelper';
import { IconRegistry } from '../common/utils/IconRegistry';
import { AppIcon } from './AppIcon';

/**
 * 纯离线「版本信息与更新日志」弹窗：
 * - 不发起任何网络检测或外链跳转，断网与飞行模式下 100% 正常可用
 * - 展示当前版本、构建号、包名、纯单机运行说明及全量历史更新日志，支持一键复制版本信息
 * - 遵循居中弹窗防穿透层级契约（叶子遮罩 HitTestMode.Block + 卡片 onClick 空拦截 + zIndex(100)）
 */
@Component
export struct AppUpdateModal {
  onCancel: () => void = () => {};

  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';
  @StorageProp(AppConstants.KEY_THEME_GRAD_START) themeGradStart: string = '#10B290';
  @StorageProp(AppConstants.KEY_THEME_GRAD_MID) themeGradMid: string = '#1AC4A4';
  @StorageProp(AppConstants.KEY_THEME_GRAD_END) themeGradEnd: string = '#32D4C6';

  private isDisposed: boolean = false;
  private isCopying: boolean = false;

  aboutToAppear(): void {
    this.isDisposed = false;
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
  }

  private async copyVersionSummary(): Promise<void> {
    if (this.isCopying) {
      return;
    }
    this.isCopying = true;
    try {
      const copied: boolean = await AppUpdateHelper.copyTextToClipboard(
        AppUpdateHelper.buildVersionSummaryText()
      );
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: copied ? '已复制当前版本信息到剪贴板' : '复制版本信息失败，请稍后重试',
          duration: 1800
        });
      }
    } finally {
      this.isCopying = false;
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 底层叶子半透明遮罩（唯一 HitTestMode.Block 节点，防止点击穿透）
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#73000000')
        .hitTestBehavior(HitTestMode.Block)
        .onClick(() => this.onCancel())

      // 居中版本信息与更新日志卡片
      Column() {
        Scroll() {
          Column({ space: 14 }) {
            // 顶部标题栏
            Row() {
              Row({ space: 8 }) {
                AppIcon({
                  icon: IconRegistry.UI_UPDATE,
                  iconSize: 19,
                  tintColor: this.themePrimary
                })
                Text('版本信息与更新日志')
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
              }
              .alignItems(VerticalAlign.Center)

              Stack({ alignContent: Alignment.Center }) {
                Circle()
                  .width(28)
                  .height(28)
                  .fill($r('app.color.bg_input'))
                AppIcon({
                  icon: IconRegistry.UI_CLOSE,
                  iconSize: 14,
                  tintColor: $r('app.color.text_tertiary')
                })
              }
              .onClick(() => this.onCancel())
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            .alignItems(VerticalAlign.Center)

            // 品牌与当前版本展示卡
            Row({ space: 12 }) {
              Stack({ alignContent: Alignment.Center }) {
                Column()
                  .width(48)
                  .height(48)
                  .borderRadius(15)
                  .backgroundColor('#32FFFFFF')
                  .border({ width: 1.2, color: '#58FFFFFF' })
                Image($r('app.media.brand_mascot'))
                  .width(38)
                  .height(38)
                  .objectFit(ImageFit.Contain)
              }

              Column({ space: 3 }) {
                Row({ space: 6 }) {
                  Text(AppConstants.APP_NAME)
                    .fontSize(16)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Color.White)
                  Text(`v${AppConstants.APP_VERSION}`)
                    .fontSize(11)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Color.White)
                    .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                    .borderRadius(8)
                    .backgroundColor('#38FFFFFF')
                }
                .alignItems(VerticalAlign.Center)

                Text(`Build ${AppConstants.APP_VERSION_CODE} · ${AppConstants.BUNDLE_NAME}`)
                  .fontSize(11)
                  .fontColor('#EBFFFFFF')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
            }
            .width('100%')
            .padding(14)
            .borderRadius(16)
            .alignItems(VerticalAlign.Center)
            .linearGradient({
              direction: GradientDirection.RightBottom,
              colors: [[this.themeGradStart, 0.0], [this.themeGradMid, 0.55], [this.themeGradEnd, 1.0]]
            })

            // 纯单机离线运行状态卡片（断网/飞行模式始终可用）
            Column({ space: 10 }) {
              Row({ space: 10 }) {
                Stack({ alignContent: Alignment.Center }) {
                  Circle()
                    .width(26)
                    .height(26)
                    .fill(this.themePrimary)
                  AppIcon({
                    icon: IconRegistry.UI_CHECK,
                    iconSize: 14,
                    tintColor: Color.White
                  })
                }

                Column({ space: 3 }) {
                  Text(`当前版本 v${AppConstants.APP_VERSION}（纯单机离线版）`)
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                    .width('100%')
                  Text('本应用不申请任何网络权限，所有记账、统计、预算、海报与备份功能均在本机离线运行，断网或飞行模式下均可完整使用。后续版本将由应用市场统一推送更新。')
                    .fontSize(12)
                    .lineHeight(18)
                    .fontColor($r('app.color.text_secondary'))
                    .width('100%')
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width('100%')
              .alignItems(VerticalAlign.Top)

              Button('复制当前版本信息')
                .width('100%')
                .height(38)
                .borderRadius(11)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.themePrimary)
                .backgroundColor($r('app.color.bg_card'))
                .onClick(() => {
                  this.copyVersionSummary();
                })
            }
            .width('100%')
            .padding(14)
            .borderRadius(14)
            .backgroundColor(this.themePrimarySoft)

            // 版本更新日志时间线
            Column({ space: 10 }) {
              Row() {
                Text('版本更新日志')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                Text(`共 ${APP_CHANGELOG.length} 个版本`)
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .width('100%')
              .justifyContent(FlexAlign.SpaceBetween)
              .alignItems(VerticalAlign.Center)

              ForEach(APP_CHANGELOG, (item: ReleaseNoteItem, idx: number) => {
                Column({ space: 6 }) {
                  Row({ space: 8 }) {
                    Text(item.version)
                      .fontSize(14)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                    Text(item.tag)
                      .fontSize(10)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(idx === 0 ? this.themePrimary : $r('app.color.text_secondary'))
                      .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                      .borderRadius(7)
                      .backgroundColor(idx === 0 ? this.themePrimarySoft : $r('app.color.bg_input'))
                    Blank()
                    Text(item.date)
                      .fontSize(11)
                      .fontColor($r('app.color.text_tertiary'))
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)

                  Column({ space: 4 }) {
                    ForEach(item.highlights, (point: string, pIdx: number) => {
                      Row({ space: 6 }) {
                        Text('·')
                          .fontSize(13)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(idx === 0 ? this.themePrimary : $r('app.color.text_tertiary'))
                        Text(point)
                          .fontSize(12)
                          .lineHeight(18)
                          .fontColor($r('app.color.text_secondary'))
                          .layoutWeight(1)
                      }
                      .width('100%')
                      .alignItems(VerticalAlign.Top)
                    }, (_pt: string, pIdx: number) => `chg_${item.version}_${pIdx}`)
                  }
                  .width('100%')
                }
                .width('100%')
                .padding(12)
                .borderRadius(12)
                .backgroundColor($r('app.color.bg_card_elevated'))
                .alignItems(HorizontalAlign.Start)
              }, (item: ReleaseNoteItem) => `release_${item.version}_${this.themePrimary}`)
            }
            .width('100%')
          }
          .width('100%')
          .padding(18)
        }
        .align(Alignment.TopStart)
        .scrollBar(BarState.Off)
        .width('100%')
      }
      .width('90%')
      .constraintSize({ maxWidth: 420, maxHeight: '88%' })
      .borderRadius(20)
      .backgroundColor($r('app.color.bg_card'))
      .shadow({ radius: 24, color: '#33000000', offsetX: 0, offsetY: 8 })
      .clip(true)
      .onClick(() => {})
    }
    .width('100%')
    .height('100%')
    .zIndex(100)
  }
}
