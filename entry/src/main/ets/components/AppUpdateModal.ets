import { common } from '@kit.AbilityKit';
import { AppConstants } from '../common/constants/AppConstants';
import {
  APP_CHANGELOG,
  AppUpdateCheckResult,
  AppUpdateHelper,
  ReleaseNoteItem,
  UpdateCheckStatus
} from '../common/utils/AppUpdateHelper';
import { IconRegistry } from '../common/utils/IconRegistry';
import { AppIcon } from './AppIcon';

/**
 * 检查更新弹窗：
 * - 基于 HarmonyOS 官方 @kit.StoreKit (updateManager) 检测华为应用市场新版本，无需 INTERNET 权限
 * - 兼容模拟器/本地调试包友好降级，提供版本更新日志与 GitHub Releases 外链/复制入口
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

  @State checkStatus: UpdateCheckStatus = UpdateCheckStatus.CHECKING;
  @State statusMessage: string = '正在连接华为应用市场检测新版本...';
  @State statusDetail: string = '应用自身保持纯离线零联网权限，仅通过系统级 StoreKit 查询官方更新。';
  @State isOpeningStore: boolean = false;

  private isDisposed: boolean = false;

  aboutToAppear(): void {
    this.isDisposed = false;
    this.runUpdateCheck();
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
  }

  private getAbilityContext(): common.UIAbilityContext | undefined {
    return this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
  }

  private async runUpdateCheck(): Promise<void> {
    this.checkStatus = UpdateCheckStatus.CHECKING;
    this.statusMessage = '正在连接华为应用市场检测新版本...';
    this.statusDetail = '应用自身保持纯离线零联网权限，仅通过系统级 StoreKit 查询官方更新。';

    const result: AppUpdateCheckResult = await AppUpdateHelper.checkForUpdate(this.getAbilityContext());
    if (this.isDisposed) {
      return;
    }
    this.checkStatus = result.status;
    this.statusMessage = result.message;
    this.statusDetail = result.detail;
  }

  private async launchStoreUpgrade(): Promise<void> {
    if (this.isOpeningStore) {
      return;
    }
    this.isOpeningStore = true;
    try {
      const ok: boolean = await AppUpdateHelper.showStoreUpdateDialog(this.getAbilityContext());
      if (!ok && !this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: '未能拉起华为应用市场升级窗，请前往应用市场手动更新',
          duration: 2200
        });
      }
    } finally {
      this.isOpeningStore = false;
    }
  }

  private isOpeningLink: boolean = false;
  private isCopying: boolean = false;

  private async openReleasesPage(): Promise<void> {
    if (this.isOpeningLink) {
      return;
    }
    this.isOpeningLink = true;
    try {
      const ok: boolean = await AppUpdateHelper.openExternalUrl(
        this.getAbilityContext(),
        AppConstants.REPO_RELEASES_URL
      );
      if (!ok && !this.isDisposed) {
        const copied: boolean = await AppUpdateHelper.copyTextToClipboard(AppConstants.REPO_RELEASES_URL);
        if (!this.isDisposed) {
          this.getUIContext().getPromptAction().showToast({
            message: copied ? '未能唤起浏览器，已将发布页链接复制到剪贴板' : '未能唤起系统浏览器，请手动访问 GitHub 发布页',
            duration: 2200
          });
        }
      }
    } finally {
      this.isOpeningLink = false;
    }
  }

  private async copyReleasesUrl(): Promise<void> {
    if (this.isCopying) {
      return;
    }
    this.isCopying = true;
    try {
      const copied: boolean = await AppUpdateHelper.copyTextToClipboard(AppConstants.REPO_RELEASES_URL);
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: copied ? '已复制版本发布页链接到剪贴板' : '复制链接失败，请稍后重试',
          duration: 1800
        });
      }
    } finally {
      this.isCopying = false;
    }
  }

  private getStatusAccentColor(): string {
    if (this.checkStatus === UpdateCheckStatus.AVAILABLE || this.checkStatus === UpdateCheckStatus.UP_TO_DATE) {
      return this.themePrimary;
    }
    if (this.checkStatus === UpdateCheckStatus.NETWORK_ERROR) {
      return '#F25C69';
    }
    return '#F09E1A';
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

      // 居中检查更新卡片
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
                Text('检查更新')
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

            // 实时检测结果状态面板
            Column({ space: 10 }) {
              Row({ space: 10 }) {
                if (this.checkStatus === UpdateCheckStatus.CHECKING) {
                  LoadingProgress()
                    .width(24)
                    .height(24)
                    .color(this.themePrimary)
                } else {
                  Stack({ alignContent: Alignment.Center }) {
                    Circle()
                      .width(26)
                      .height(26)
                      .fill(this.getStatusAccentColor())
                    AppIcon({
                      icon: this.checkStatus === UpdateCheckStatus.UP_TO_DATE
                        ? IconRegistry.UI_CHECK
                        : IconRegistry.UI_UPDATE,
                      iconSize: 14,
                      tintColor: Color.White
                    })
                  }
                }

                Column({ space: 3 }) {
                  Text(this.statusMessage)
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                    .width('100%')
                  Text(this.statusDetail)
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

              // 检测到新版本时显示直达应用市场升级按钮
              if (this.checkStatus === UpdateCheckStatus.AVAILABLE) {
                Button(this.isOpeningStore ? '正在打开华为应用市场...' : '立即前往华为应用市场升级')
                  .width('100%')
                  .height(40)
                  .borderRadius(12)
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .backgroundColor(this.themePrimary)
                  .enabled(!this.isOpeningStore)
                  .onClick(() => {
                    this.launchStoreUpgrade();
                  })
              }

              // 模拟器/本地包或网络异常时提供手动发布页入口
              if (this.checkStatus === UpdateCheckStatus.UNAVAILABLE ||
                this.checkStatus === UpdateCheckStatus.NETWORK_ERROR) {
                Row({ space: 8 }) {
                  Button('前往发布页查看')
                    .layoutWeight(1)
                    .height(36)
                    .borderRadius(10)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(Color.White)
                    .backgroundColor(this.themePrimary)
                    .onClick(() => {
                      this.openReleasesPage();
                    })

                  Button('复制发布页链接')
                    .layoutWeight(1)
                    .height(36)
                    .borderRadius(10)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.themePrimary)
                    .backgroundColor(this.themePrimarySoft)
                    .onClick(() => {
                      this.copyReleasesUrl();
                    })
                }
                .width('100%')
              }
            }
            .width('100%')
            .padding(14)
            .borderRadius(14)
            .backgroundColor(
              this.checkStatus === UpdateCheckStatus.AVAILABLE || this.checkStatus === UpdateCheckStatus.UP_TO_DATE
                ? this.themePrimarySoft
                : $r('app.color.bg_input')
            )

            // 重新检测按钮
            Button(this.checkStatus === UpdateCheckStatus.CHECKING ? '检测中...' : '重新检查更新')
              .width('100%')
              .height(40)
              .borderRadius(12)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.checkStatus === UpdateCheckStatus.CHECKING ? $r('app.color.text_tertiary') : this.themePrimary)
              .backgroundColor($r('app.color.bg_input'))
              .enabled(this.checkStatus !== UpdateCheckStatus.CHECKING)
              .onClick(() => {
                this.runUpdateCheck();
              })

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
