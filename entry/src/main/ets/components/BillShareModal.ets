import { common } from '@kit.AbilityKit';
import { AppConstants } from '../common/constants/AppConstants';
import { BillPosterService } from '../common/utils/BillPosterService';
import { IconRegistry } from '../common/utils/IconRegistry';
import { SharePosterBuilder } from '../common/utils/SharePosterBuilder';
import {
  SharePosterData,
  SharePosterRequest,
  SharePosterRow,
  SharePrivacyOptions
} from '../model/SharePosterModel';
import { AppIcon } from './AppIcon';

const POSTER_SNAPSHOT_ID: string = 'jiyibi_bill_share_poster_card';
const POSTER_INK_PRIMARY: string = '#1C272E';
const POSTER_INK_SECONDARY: string = '#5F717A';
const POSTER_INK_TERTIARY: string = '#64748B';
const POSTER_DIVIDER: string = '#E6F0ED';
const POSTER_PILL_BG: string = '#F4F9F7';

/**
 * 账单海报预览与分享弹窗（仅图片海报，零 INTERNET / WRITE_IMAGEVIDEO 权限）：
 * - 固定纸感浅底海报卡片，确保微信/相册/深浅模式下均可清晰阅读
 * - 支持隐藏金额、隐藏账户、隐藏备注三项实时脱敏开关（开关位于截图边界之外）
 * - 支持 Share Kit 系统图片分享与 SaveButton 安全控件保存至相册
 */
@Component
export struct BillShareModal {
  request: SharePosterRequest = new SharePosterRequest();
  onDismiss: () => void = () => {};

  @StorageProp(AppConstants.KEY_HIDE_AMOUNT) globalHideAmount: boolean = false;
  @StorageProp(AppConstants.KEY_CURRENCY_SYMBOL) currencySymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;
  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';
  @StorageProp(AppConstants.KEY_THEME_GRAD_START) themeGradStart: string = '#10B290';
  @StorageProp(AppConstants.KEY_THEME_GRAD_MID) themeGradMid: string = '#1AC4A4';
  @StorageProp(AppConstants.KEY_THEME_GRAD_END) themeGradEnd: string = '#32D4C6';

  @State posterHideAmount: boolean = false;
  @State posterHideAccount: boolean = false;
  @State posterHideNote: boolean = false;
  @State posterData: SharePosterData = new SharePosterData();
  @State isExporting: boolean = false;
  @State showAccountToggle: boolean = false;
  @State showNoteToggle: boolean = false;
  @State isPosterReady: boolean = false;
  @State backdropOpacity: number = 0;
  @State posterOpacity: number = 0;
  @State posterScale: number = 0.95;
  @State posterOffsetY: number = 12;

  private isDisposed: boolean = false;
  private isClosing: boolean = false;
  private hasPlayedEnter: boolean = false;
  private cachedPngBytes: ArrayBuffer | null = null;
  private cachedPngKey: string = '';

  @Styles
  pressedChip() {
    .scale({ x: 0.95, y: 0.95 })
    .opacity(0.84)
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

  aboutToAppear(): void {
    this.isDisposed = false;
    this.isClosing = false;
    this.hasPlayedEnter = false;
    this.posterHideAmount = this.globalHideAmount;
    this.posterHideAccount = false;
    this.posterHideNote = false;
    this.showAccountToggle = this.request.hasAccountInfo();
    this.showNoteToggle = this.request.hasNoteInfo();
    this.rebuildPoster();
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
    this.cachedPngBytes = null;
    this.cachedPngKey = '';
  }

  private playEnterAnimation(): void {
    if (this.hasPlayedEnter || this.isDisposed || this.isClosing) {
      return;
    }
    this.hasPlayedEnter = true;
    this.getUIContext().animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, () => {
      this.backdropOpacity = 1;
      this.posterOpacity = 1;
      this.posterScale = 1;
      this.posterOffsetY = 0;
    });
  }

  private closeWithAnimation(): void {
    if (this.isExporting || this.isClosing) {
      return;
    }
    this.isClosing = true;
    this.getUIContext().animateTo({
      duration: 150,
      curve: Curve.EaseIn,
      onFinish: () => {
        if (!this.isDisposed) {
          this.onDismiss();
        }
      }
    }, () => {
      this.backdropOpacity = 0;
      this.posterOpacity = 0;
      this.posterScale = 0.95;
      this.posterOffsetY = 10;
    });
  }

  private buildCacheKey(): string {
    return `${this.posterHideAmount}_${this.posterHideAccount}_${this.posterHideNote}_${this.posterData.fileNameStem}_${this.posterData.heroValueText}`;
  }

  private async getOrCapturePngBytes(): Promise<ArrayBuffer> {
    const key: string = this.buildCacheKey();
    if (this.cachedPngBytes !== null && this.cachedPngKey === key) {
      return this.cachedPngBytes;
    }
    const bytes: ArrayBuffer = await BillPosterService.capturePosterPngBytes(
      this.getUIContext(),
      POSTER_SNAPSHOT_ID
    );
    if (!this.isDisposed && !this.isClosing) {
      this.cachedPngBytes = bytes;
      this.cachedPngKey = key;
    }
    return bytes;
  }

  private rebuildPoster(): void {
    this.cachedPngBytes = null;
    this.cachedPngKey = '';
    const opts: SharePrivacyOptions = SharePrivacyOptions.create(
      this.posterHideAmount,
      this.posterHideAccount,
      this.posterHideNote
    );
    this.posterData = SharePosterBuilder.buildFromRequest(this.request, this.currencySymbol, opts);
  }

  private toggleHideAmount(): void {
    if (this.isExporting || this.isClosing) {
      return;
    }
    this.getUIContext().animateTo({ duration: 140, curve: Curve.EaseOut }, () => {
      this.posterHideAmount = !this.posterHideAmount;
      this.rebuildPoster();
    });
  }

  private toggleHideAccount(): void {
    if (this.isExporting || this.isClosing) {
      return;
    }
    this.getUIContext().animateTo({ duration: 140, curve: Curve.EaseOut }, () => {
      this.posterHideAccount = !this.posterHideAccount;
      this.rebuildPoster();
    });
  }

  private toggleHideNote(): void {
    if (this.isExporting || this.isClosing) {
      return;
    }
    this.getUIContext().animateTo({ duration: 140, curve: Curve.EaseOut }, () => {
      this.posterHideNote = !this.posterHideNote;
      this.rebuildPoster();
    });
  }

  private resolveHostContext(): common.UIAbilityContext | undefined {
    return this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
  }

  private async handleSystemShare(): Promise<void> {
    if (this.isExporting || this.isClosing) {
      return;
    }
    if (!this.isPosterReady) {
      this.getUIContext().getPromptAction().showToast({ message: '海报正在渲染，请稍后再试', duration: 1500 });
      return;
    }
    const ctx: common.UIAbilityContext | undefined = this.resolveHostContext();
    if (ctx === undefined) {
      this.getUIContext().getPromptAction().showToast({ message: '当前环境暂不支持系统分享', duration: 1800 });
      return;
    }
    this.isExporting = true;
    try {
      const pngBytes: ArrayBuffer = await this.getOrCapturePngBytes();
      await BillPosterService.sharePosterBytes(
        ctx,
        pngBytes,
        this.posterData.fileNameStem,
        this.posterData.title
      );
    } catch (err) {
      if (!this.isDisposed) {
        const msg: string = err instanceof Error && err.message.length > 0 ? err.message : '分享海报失败，请重试';
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
      }
    } finally {
      if (!this.isDisposed) {
        this.isExporting = false;
      }
    }
  }

  private async handleSaveToGallery(result: SaveButtonOnClickResult): Promise<void> {
    if (result !== SaveButtonOnClickResult.SUCCESS) {
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: '未授权保存至相册', duration: 1800 });
      }
      return;
    }
    if (this.isExporting || this.isClosing) {
      return;
    }
    if (!this.isPosterReady) {
      this.getUIContext().getPromptAction().showToast({ message: '海报正在渲染，请稍后再试', duration: 1500 });
      return;
    }
    const ctx: common.UIAbilityContext | undefined = this.resolveHostContext();
    if (ctx === undefined) {
      this.getUIContext().getPromptAction().showToast({ message: '当前环境暂不支持保存图片', duration: 1800 });
      return;
    }
    this.isExporting = true;
    try {
      const pngBytes: ArrayBuffer = await this.getOrCapturePngBytes();
      await BillPosterService.savePosterBytesToGallery(
        ctx,
        pngBytes,
        this.posterData.fileNameStem
      );
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: '海报已保存至系统相册', duration: 2000 });
      }
    } catch (err) {
      if (!this.isDisposed) {
        const msg: string = err instanceof Error && err.message.length > 0 ? err.message : '保存海报失败，请重试';
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
      }
    } finally {
      if (!this.isDisposed) {
        this.isExporting = false;
      }
    }
  }

  @Builder
  private buildPosterCard() {
    Column() {
      // 顶部年轻化薄荷渐变海报头
      Column({ space: 8 }) {
        Row() {
          Row({ space: 6 }) {
            Stack({ alignContent: Alignment.Center }) {
              Circle()
                .width(24)
                .height(24)
                .fill('#33FFFFFF')
                .stroke('#55FFFFFF')
                .strokeWidth(1)
              Image($r('app.media.brand_mascot'))
                .width(18)
                .height(18)
                .objectFit(ImageFit.Contain)
            }
            Text(AppConstants.APP_NAME)
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
          }
          .alignItems(VerticalAlign.Center)

          Text(this.posterData.badgeLabel)
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
            .padding({ left: 9, right: 9, top: 3, bottom: 3 })
            .borderRadius(10)
            .backgroundColor('#33FFFFFF')
            .border({ width: 1, color: '#44FFFFFF' })
            .maxLines(1)
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceBetween)
        .alignItems(VerticalAlign.Center)

        Row({ space: 10 }) {
          if (this.posterData.heroIcon.length > 0) {
            Stack({ alignContent: Alignment.Center }) {
              Circle()
                .width(38)
                .height(38)
                .fill(Color.White)
              Circle()
                .width(32)
                .height(32)
                .fill(this.posterData.heroIconBgHex)
              AppIcon({
                icon: this.posterData.heroIcon,
                iconSize: 17,
                tintColor: Color.White
              })
            }
          }

          Column({ space: 2 }) {
            Text(this.posterData.title)
              .fontSize(17)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            if (this.posterData.subtitle.length > 0) {
              Text(this.posterData.subtitle)
                .fontSize(11)
                .fontColor('#E8FFFFFF')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .margin({ top: 2 })

        Row({ space: 4 }) {
          Column().width(14).height(4).borderRadius(2).backgroundColor('#FF858F')
          Column().width(14).height(4).borderRadius(2).backgroundColor('#FFE066')
          Column().width(14).height(4).borderRadius(2).backgroundColor('#6CC8FF')
        }
        .width('100%')
        .justifyContent(FlexAlign.Start)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 16, bottom: 16 })
      .linearGradient({
        direction: GradientDirection.Bottom,
        colors: [[this.themeGradStart, 0.0], [this.themeGradMid, 0.52], [this.themeGradEnd, 1.0]]
      })

      // 白色纸感海报正文（始终固定亮色纸感，保证分享至任意 App 都清晰易读）
      Column({ space: 12 }) {
        // 主金额 / 变化指标区
        Column({ space: 4 }) {
          Text(this.posterData.heroLabel)
            .fontSize(12)
            .fontColor(POSTER_INK_SECONDARY)
            .maxLines(1)
          Text(this.posterData.heroValueText)
            .fontSize(26)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.posterData.heroValueColorHex)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%')
        .padding({ top: 4, bottom: 4 })
        .alignItems(HorizontalAlign.Center)

        // 三列摘要指标条
        if (this.posterData.summaryItems.length > 0) {
          Row({ space: 6 }) {
            ForEach(this.posterData.summaryItems, (item: SharePosterRow) => {
              Column({ space: 3 }) {
                Text(item.label)
                  .fontSize(10.5)
                  .fontColor(POSTER_INK_SECONDARY)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(item.valueText)
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(item.valueColorHex)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                if (item.subLabel.length > 0) {
                  Text(item.subLabel)
                    .fontSize(9.5)
                    .fontColor(POSTER_INK_TERTIARY)
                    .maxLines(1)
                }
              }
              .layoutWeight(1)
              .padding({ left: 6, right: 6, top: 8, bottom: 8 })
              .borderRadius(10)
              .backgroundColor(POSTER_PILL_BG)
              .alignItems(HorizontalAlign.Center)
            }, (item: SharePosterRow) => `${item.key}_${item.label}_${item.subLabel}_${item.valueText}_${item.valueColorHex}`)
          }
          .width('100%')
        }

        // 详情 / 排行 / 明细行列表
        if (this.posterData.rows.length > 0) {
          Column({ space: 8 }) {
            Row() {
              Text(this.posterData.rowsTitle)
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(POSTER_INK_PRIMARY)
              if (this.posterData.omittedCount > 0) {
                Text(`展示前 ${this.posterData.rows.length} 项`)
                  .fontSize(10)
                  .fontColor(POSTER_INK_TERTIARY)
              }
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            .alignItems(VerticalAlign.Center)

            Column({ space: 8 }) {
              ForEach(this.posterData.rows, (row: SharePosterRow) => {
                Column({ space: 4 }) {
                  Row({ space: 8 }) {
                    Circle()
                      .width(7)
                      .height(7)
                      .fill(row.dotColorHex)

                    Column({ space: 1 }) {
                      Text(row.label)
                        .fontSize(12.5)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(POSTER_INK_PRIMARY)
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      if (row.subLabel.length > 0) {
                        Text(row.subLabel)
                          .fontSize(10.5)
                          .fontColor(POSTER_INK_TERTIARY)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    Text(row.valueText)
                      .fontSize(12.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(row.valueColorHex)
                      .maxLines(2)
                      .textAlign(TextAlign.End)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .constraintSize({ maxWidth: '48%' })
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)

                  if (row.ratio >= 0) {
                    Progress({ value: Math.round(row.ratio * 100), total: 100, type: ProgressType.Linear })
                      .width('100%')
                      .height(4)
                      .color(row.dotColorHex)
                      .backgroundColor('#EBF2F0')
                      .style({ strokeWidth: 4, enableSmoothEffect: false })
                  }
                }
                .width('100%')
              }, (row: SharePosterRow) => `${row.key}_${row.label}_${row.subLabel}_${row.valueText}_${row.valueColorHex}_${row.ratio}`)
            }
            .width('100%')

            if (this.posterData.omittedCount > 0) {
              Text(`还有 ${this.posterData.omittedCount} 项未展开，仅呈现核心摘要`)
                .fontSize(10.5)
                .fontColor(POSTER_INK_TERTIARY)
                .width('100%')
                .textAlign(TextAlign.Center)
                .padding({ top: 2 })
            }
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 10, bottom: 10 })
          .borderRadius(12)
          .backgroundColor('#FAFDFC')
          .border({ width: 1, color: POSTER_DIVIDER })
        } else {
          Text('当前筛选范围内暂无明细记录')
            .fontSize(12)
            .fontColor(POSTER_INK_TERTIARY)
            .width('100%')
            .textAlign(TextAlign.Center)
            .padding({ top: 14, bottom: 14 })
            .borderRadius(12)
            .backgroundColor('#FAFDFC')
        }

        // 海报底部品牌水印
        Divider().color(POSTER_DIVIDER).strokeWidth(0.6)
        Row() {
          Text(this.posterData.footerTagline)
            .fontSize(10.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(POSTER_INK_SECONDARY)
            .maxLines(1)
          Text(this.posterData.generatedAtText)
            .fontSize(9.5)
            .fontColor(POSTER_INK_TERTIARY)
            .maxLines(1)
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceBetween)
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 14, bottom: 14 })
      .backgroundColor('#FFFFFF')
    }
    .width('100%')
    .borderRadius(18)
    .clip(true)
    .backgroundColor('#FFFFFF')
    .border({ width: 1, color: POSTER_DIVIDER })
    .id(POSTER_SNAPSHOT_ID)
    .onAreaChange((_oldArea: Area, newArea: Area) => {
      const w: number = Number(newArea.width);
      const h: number = Number(newArea.height);
      if (w > 20 && h > 20) {
        this.isPosterReady = true;
      }
    })
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 半透明蒙层，阻止底层透传并支持轻点关闭
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#88000000')
        .opacity(this.backdropOpacity)
        .hitTestBehavior(HitTestMode.Block)
        .onClick(() => {
          this.closeWithAnimation();
        })

      // 居中海报预览弹窗卡片
      Column({ space: 12 }) {
        Row() {
          Text('海报预览')
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Row() {
            AppIcon({
              icon: IconRegistry.UI_CLOSE,
              iconSize: 18,
              tintColor: $r('app.color.text_secondary')
            })
          }
          .width(30)
          .height(30)
          .borderRadius(15)
          .backgroundColor($r('app.color.bg_input'))
          .justifyContent(FlexAlign.Center)
          .alignItems(VerticalAlign.Center)
          .stateStyles({
            normal: this.normalControl,
            pressed: this.pressedChip
          })
          .animation({ duration: 110, curve: Curve.EaseOut })
          .onClick(() => {
            this.closeWithAnimation();
          })
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceBetween)
        .alignItems(VerticalAlign.Center)

        // 可滚动预览区（动效仅作用于海报预览区，绝不包裹 SaveButton 安全控件祖先链）
        Scroll() {
          Column() {
            this.buildPosterCard()
          }
          .width('100%')
          .padding({ bottom: 4 })
        }
        .width('100%')
        .constraintSize({ maxHeight: '64%' })
        .flexShrink(1)
        .align(Alignment.TopStart)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .opacity(this.posterOpacity)
        .scale({ x: this.posterScale, y: this.posterScale })
        .translate({ y: this.posterOffsetY })

        // 脱敏开关区（全量展示无横向截断，兼容窄屏与大字号，直接读取 @State 确保实时响应，不进入海报截图）
        Row({ space: 6 }) {
          Row({ space: 4 }) {
            AppIcon({
              icon: this.posterHideAmount ? IconRegistry.UI_EYE_OFF : IconRegistry.UI_EYE_ON,
              iconSize: 13,
              tintColor: this.posterHideAmount ? this.themePrimary : $r('app.color.text_secondary')
            })
            Text('隐藏金额')
              .fontSize(12)
              .minFontSize(10)
              .maxFontSize(12)
              .fontWeight(this.posterHideAmount ? FontWeight.Medium : FontWeight.Normal)
              .fontColor(this.posterHideAmount ? this.themePrimary : $r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .flexShrink(1)
          .stateStyles({
            normal: this.normalControl,
            pressed: this.pressedChip
          })
          .animation({ duration: 110, curve: Curve.EaseOut })
          .padding({ left: 9, right: 9, top: 6, bottom: 6 })
          .borderRadius(14)
          .backgroundColor(this.posterHideAmount ? this.themePrimarySoft : $r('app.color.bg_input'))
          .border({ width: 1, color: this.posterHideAmount ? this.themePrimary : Color.Transparent })
          .onClick(() => this.toggleHideAmount())

          if (this.showAccountToggle) {
            Row({ space: 4 }) {
              AppIcon({
                icon: this.posterHideAccount ? IconRegistry.UI_EYE_OFF : IconRegistry.UI_EYE_ON,
                iconSize: 13,
                tintColor: this.posterHideAccount ? this.themePrimary : $r('app.color.text_secondary')
              })
              Text('隐藏账户')
                .fontSize(12)
                .minFontSize(10)
                .maxFontSize(12)
                .fontWeight(this.posterHideAccount ? FontWeight.Medium : FontWeight.Normal)
                .fontColor(this.posterHideAccount ? this.themePrimary : $r('app.color.text_secondary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .flexShrink(1)
            .stateStyles({
              normal: this.normalControl,
              pressed: this.pressedChip
            })
            .animation({ duration: 110, curve: Curve.EaseOut })
            .padding({ left: 9, right: 9, top: 6, bottom: 6 })
            .borderRadius(14)
            .backgroundColor(this.posterHideAccount ? this.themePrimarySoft : $r('app.color.bg_input'))
            .border({ width: 1, color: this.posterHideAccount ? this.themePrimary : Color.Transparent })
            .onClick(() => this.toggleHideAccount())
          }

          if (this.showNoteToggle) {
            Row({ space: 4 }) {
              AppIcon({
                icon: this.posterHideNote ? IconRegistry.UI_EYE_OFF : IconRegistry.UI_EYE_ON,
                iconSize: 13,
                tintColor: this.posterHideNote ? this.themePrimary : $r('app.color.text_secondary')
              })
              Text('隐藏备注')
                .fontSize(12)
                .minFontSize(10)
                .maxFontSize(12)
                .fontWeight(this.posterHideNote ? FontWeight.Medium : FontWeight.Normal)
                .fontColor(this.posterHideNote ? this.themePrimary : $r('app.color.text_secondary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .flexShrink(1)
            .stateStyles({
              normal: this.normalControl,
              pressed: this.pressedChip
            })
            .animation({ duration: 110, curve: Curve.EaseOut })
            .padding({ left: 9, right: 9, top: 6, bottom: 6 })
            .borderRadius(14)
            .backgroundColor(this.posterHideNote ? this.themePrimarySoft : $r('app.color.bg_input'))
            .border({ width: 1, color: this.posterHideNote ? this.themePrimary : Color.Transparent })
            .onClick(() => this.toggleHideNote())
          }
        }
        .width('100%')
        .justifyContent(FlexAlign.Start)
        .alignItems(VerticalAlign.Center)

        // 底部双按钮（仅图片海报：SaveButton 遵循华为官方安全控件规范，不设百分比宽度，由 padding 自然撑开避免真机授权失败）
        Row({ space: 10 }) {
          SaveButton({
            icon: SaveIconStyle.FULL_FILLED,
            text: SaveDescription.SAVE_IMAGE,
            buttonType: ButtonType.Normal
          })
            .height(44)
            .padding({ left: 18, right: 18, top: 12, bottom: 12 })
            .borderRadius(12)
            .iconSize(16)
            .iconColor('#1C272E')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor('#1C272E')
            .backgroundColor('#EEF6F4')
            .onClick((_event: ClickEvent, result: SaveButtonOnClickResult) => {
              this.handleSaveToGallery(result);
            })

          Button(this.isExporting ? '生成中...' : '分享海报')
            .stateStyles({
              normal: this.normalControl,
              pressed: this.pressedBtn
            })
            .animation({ duration: 110, curve: Curve.EaseOut })
            .layoutWeight(1)
            .height(44)
            .borderRadius(12)
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .backgroundColor(this.themePrimary)
            .enabled(!this.isExporting)
            .onClick(() => {
              this.handleSystemShare();
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
      .width('90%')
      .constraintSize({ maxWidth: 380, maxHeight: '86%' })
      .margin({ top: 32, bottom: 8 })
      .padding({ left: 16, right: 16, top: 14, bottom: 16 })
      .borderRadius(22)
      .backgroundColor($r('app.color.bg_card'))
      .shadow({ radius: 18, color: '#24000000', offsetX: 0, offsetY: 8 })
      .onClick(() => {})
    }
    .width('100%')
    .height('100%')
    .zIndex(100)
    .onAppear(() => {
      this.playEnterAnimation();
    })
  }
}
