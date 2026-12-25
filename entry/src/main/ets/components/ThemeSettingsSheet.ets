import { common } from '@kit.AbilityKit';
import { AppConstants } from '../common/constants/AppConstants';
import {
  AppearanceMode,
  AppearanceOptionMeta,
  ThemeManager,
  ThemePaletteId,
  ThemePaletteMeta,
  TimeSlotInfo
} from '../common/theme/ThemeManager';
import { FormSyncManager } from '../common/utils/FormSyncManager';
import { IconRegistry } from '../common/utils/IconRegistry';
import { PreferencesManager } from '../data/PreferencesManager';
import { AppIcon } from './AppIcon';

interface TimeSlotPreviewSpec {
  slotId: string;
  label: string;
  range: string;
  color: string;
  icon: string;
}

const TIME_SLOT_PREVIEWS: TimeSlotPreviewSpec[] = [
  { slotId: 'dawn', label: '晨曦', range: '05-10时', color: '#16BF9E', icon: IconRegistry.UI_SUNRISE },
  { slotId: 'day', label: '晴昼', range: '10-17时', color: '#3B9EFF', icon: IconRegistry.UI_SUN },
  { slotId: 'dusk', label: '暮霞', range: '17-21时', color: '#FF6F59', icon: IconRegistry.UI_SUNSET },
  { slotId: 'night', label: '星夜', range: '21-05时', color: '#6378F5', icon: IconRegistry.UI_MOON }
];

/**
 * 外观与主题配色设置半模态面板：
 * - 外观模式（跟随系统 / 跟随时间日浅夜深 / 始终浅色 / 始终深色）
 * - 动态主题「随时间流转」（晨曦 · 晴昼 · 暮霞 · 星夜四时段自动换肤）
 * - 6 套精选年轻化马卡龙配色实时切换并同步 5 款桌面服务卡片
 */
@Component
export struct ThemeSettingsSheet {
  onDismiss: () => void = () => {};

  @StorageProp(AppConstants.KEY_THEME_PALETTE) currentPalette: string = ThemePaletteId.EMERALD;
  @StorageProp(AppConstants.KEY_THEME_APPEARANCE) currentAppearance: string = AppearanceMode.SYSTEM;
  @StorageProp(AppConstants.KEY_THEME_IS_DARK) effectiveIsDark: boolean = false;
  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';
  @StorageProp(AppConstants.KEY_THEME_GRAD_START) themeGradStart: string = '#10B290';
  @StorageProp(AppConstants.KEY_THEME_GRAD_MID) themeGradMid: string = '#1AC4A4';
  @StorageProp(AppConstants.KEY_THEME_GRAD_END) themeGradEnd: string = '#32D4C6';
  @StorageProp(AppConstants.KEY_THEME_TIME_SLOT_LABEL) timeSlotLabel: string = '晴昼';
  @StorageProp(AppConstants.KEY_THEME_TIME_SLOT_ICON) timeSlotIcon: string = IconRegistry.UI_SUN;

  private isDisposed: boolean = false;

  aboutToAppear(): void {
    this.isDisposed = false;
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
  }

  private getCurrentTimeSlotId(): string {
    const info: TimeSlotInfo = ThemeManager.getTimeSlotForHour(new Date().getHours());
    return info.slotId;
  }

  private getAppearanceRows(): AppearanceOptionMeta[][] {
    const list: AppearanceOptionMeta[] = ThemeManager.APPEARANCE_OPTIONS;
    return [
      [list[0], list[1]],
      [list[2], list[3]]
    ];
  }

  private getPaletteRows(): ThemePaletteMeta[][] {
    const list: ThemePaletteMeta[] = ThemeManager.PALETTE_PRESETS;
    return [
      [list[0], list[1], list[2]],
      [list[3], list[4], list[5]]
    ];
  }

  private async selectAppearance(mode: string): Promise<void> {
    if (mode === this.currentAppearance) {
      return;
    }
    try {
      const hostCtx: common.Context | undefined = this.getUIContext().getHostContext();
      await PreferencesManager.getInstance().setAppearanceMode(mode, hostCtx);
      await FormSyncManager.syncAllWidgets();
    } catch (_err) {
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: '切换外观模式失败，请稍后重试', duration: 1600 });
      }
    }
  }

  private async selectPalette(paletteId: string): Promise<void> {
    if (paletteId === this.currentPalette) {
      return;
    }
    try {
      const hostCtx: common.Context | undefined = this.getUIContext().getHostContext();
      await PreferencesManager.getInstance().setThemePalette(paletteId, hostCtx);
      await FormSyncManager.syncAllWidgets();
    } catch (_err) {
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: '切换主题配色失败，请稍后重试', duration: 1600 });
      }
    }
  }

  private getActiveSummaryText(): string {
    const pName: string = this.currentPalette === ThemePaletteId.AUTO_TIME
      ? `随时间流转 · ${this.timeSlotLabel}`
      : ThemeManager.getPaletteName(this.currentPalette);
    const aName: string = ThemeManager.getAppearanceLabel(this.currentAppearance);
    return `${pName} · ${aName}`;
  }

  build() {
    Column() {
      // 顶部标题栏
      Row() {
        Row({ space: 8 }) {
          AppIcon({
            icon: IconRegistry.UI_PALETTE,
            iconSize: 20,
            tintColor: this.themePrimary
          })
          Text('外观与主题配色')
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
      .padding({ left: 20, right: 20, top: 16, bottom: 12 })

      Scroll() {
        Column({ space: 16 }) {
          // 顶部实时效果预览卡片
          Column({ space: 12 }) {
            Row() {
              Row({ space: 6 }) {
                AppIcon({
                  icon: this.timeSlotIcon,
                  iconSize: 15,
                  tintColor: Color.White
                })
                Text(`当前时段 · ${this.timeSlotLabel}`)
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor('#E8FFFFFF')
              }
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(12)
              .backgroundColor('#28FFFFFF')

              Text(this.effectiveIsDark ? '当前深色' : '当前浅色')
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor('#E8FFFFFF')
                .padding({ left: 9, right: 9, top: 4, bottom: 4 })
                .borderRadius(12)
                .backgroundColor('#24FFFFFF')
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            .alignItems(VerticalAlign.Center)

            Column({ space: 4 }) {
              Text(this.getActiveSummaryText())
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text('主题色与深浅外观会实时应用到账本首页、图表、记账面板及 5 款桌面卡片')
                .fontSize(11)
                .fontColor('#D8FFFFFF')
                .lineHeight(17)
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')
          }
          .width('100%')
          .padding(18)
          .borderRadius(18)
          .linearGradient({
            direction: GradientDirection.RightBottom,
            colors: [[this.themeGradStart, 0.0], [this.themeGradMid, 0.55], [this.themeGradEnd, 1.0]]
          })
          .shadow({ radius: 14, color: '#26000000', offsetX: 0, offsetY: 6 })

          // 一、外观模式（深浅色切换 — 确定性 2x2 网格）
          Column({ space: 10 }) {
            Text('外观模式（深浅色切换）')
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .width('100%')

            Column({ space: 8 }) {
              ForEach(this.getAppearanceRows(), (row: AppearanceOptionMeta[], rIdx: number) => {
                Row({ space: 8 }) {
                  ForEach(row, (opt: AppearanceOptionMeta) => {
                    Row({ space: 10 }) {
                      Stack({ alignContent: Alignment.Center }) {
                        Circle()
                          .width(34)
                          .height(34)
                          .fill(
                            this.currentAppearance === opt.mode
                              ? this.themePrimary
                              : $r('app.color.bg_card')
                          )
                        AppIcon({
                          icon: opt.icon,
                          iconSize: 17,
                          tintColor: this.currentAppearance === opt.mode
                            ? Color.White
                            : $r('app.color.text_secondary')
                        })
                      }

                      Column({ space: 2 }) {
                        Text(opt.name)
                          .fontSize(13)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(
                            this.currentAppearance === opt.mode
                              ? this.themePrimary
                              : $r('app.color.text_primary')
                          )
                          .maxLines(1)
                        Text(opt.subtitle)
                          .fontSize(10)
                          .fontColor($r('app.color.text_tertiary'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }
                      .alignItems(HorizontalAlign.Start)
                      .layoutWeight(1)
                    }
                    .layoutWeight(1)
                    .padding({ left: 10, right: 10, top: 10, bottom: 10 })
                    .borderRadius(12)
                    .backgroundColor(
                      this.currentAppearance === opt.mode
                        ? this.themePrimarySoft
                        : $r('app.color.bg_input')
                    )
                    .border({
                      width: 1.5,
                      color: this.currentAppearance === opt.mode
                        ? this.themePrimary
                        : Color.Transparent
                    })
                    .alignItems(VerticalAlign.Center)
                    .onClick(() => {
                      this.selectAppearance(opt.mode);
                    })
                  }, (opt: AppearanceOptionMeta) => `app_opt_${opt.mode}_${this.currentAppearance === opt.mode}_${this.themePrimary}`)
                }
                .width('100%')
              }, (_row: AppearanceOptionMeta[], rIdx: number) => `app_row_${rIdx}_${this.currentAppearance}_${this.themePrimary}`)
            }
            .width('100%')
          }
          .width('100%')

          // 二、随时间流转动态配色（特色推荐）
          Column({ space: 10 }) {
            Text('智能随时间变色')
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .width('100%')

            Column({ space: 12 }) {
              Row() {
                Row({ space: 10 }) {
                  Stack({ alignContent: Alignment.Center }) {
                    Circle()
                      .width(36)
                      .height(36)
                      .fill(
                        this.currentPalette === ThemePaletteId.AUTO_TIME
                          ? this.themePrimary
                          : $r('app.color.bg_card')
                      )
                    AppIcon({
                      icon: IconRegistry.UI_SPARKLES,
                      iconSize: 18,
                      tintColor: this.currentPalette === ThemePaletteId.AUTO_TIME
                        ? Color.White
                        : this.themePrimary
                    })
                  }

                  Column({ space: 2 }) {
                    Text('随时间流转（动态氛围色）')
                      .fontSize(14)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(
                        this.currentPalette === ThemePaletteId.AUTO_TIME
                          ? this.themePrimary
                          : $r('app.color.text_primary')
                      )
                    Text('根据系统时间自动在晨曦、晴昼、暮霞、星夜之间切换主题色')
                      .fontSize(11)
                      .fontColor($r('app.color.text_secondary'))
                      .maxLines(2)
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                }
                .layoutWeight(1)

                if (this.currentPalette === ThemePaletteId.AUTO_TIME) {
                  Stack({ alignContent: Alignment.Center }) {
                    Circle()
                      .width(22)
                      .height(22)
                      .fill(this.themePrimary)
                    AppIcon({
                      icon: IconRegistry.UI_CHECK,
                      iconSize: 13,
                      tintColor: Color.White
                    })
                  }
                }
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              // 四时段色阶预览条（4 等分固定行）
              Row({ space: 6 }) {
                ForEach(TIME_SLOT_PREVIEWS, (slot: TimeSlotPreviewSpec) => {
                  Column({ space: 4 }) {
                    Row({ space: 4 }) {
                      Circle()
                        .width(8)
                        .height(8)
                        .fill(slot.color)
                      Text(slot.label)
                        .fontSize(11)
                        .fontWeight(
                          this.getCurrentTimeSlotId() === slot.slotId ? FontWeight.Bold : FontWeight.Medium
                        )
                        .fontColor(
                          this.getCurrentTimeSlotId() === slot.slotId
                            ? slot.color
                            : $r('app.color.text_primary')
                        )
                    }
                    .justifyContent(FlexAlign.Center)

                    Text(slot.range)
                      .fontSize(10)
                      .fontColor($r('app.color.text_tertiary'))
                  }
                  .layoutWeight(1)
                  .padding({ top: 7, bottom: 7, left: 4, right: 4 })
                  .borderRadius(10)
                  .backgroundColor($r('app.color.bg_card'))
                  .border({
                    width: 1,
                    color: this.getCurrentTimeSlotId() === slot.slotId ? slot.color : $r('app.color.divider')
                  })
                  .alignItems(HorizontalAlign.Center)
                }, (slot: TimeSlotPreviewSpec) => `tslot_${slot.slotId}_${this.getCurrentTimeSlotId()}_${this.timeSlotLabel}`)
              }
              .width('100%')
            }
            .width('100%')
            .padding(14)
            .borderRadius(14)
            .backgroundColor(
              this.currentPalette === ThemePaletteId.AUTO_TIME
                ? this.themePrimarySoft
                : $r('app.color.bg_input')
            )
            .border({
              width: 1.5,
              color: this.currentPalette === ThemePaletteId.AUTO_TIME
                ? this.themePrimary
                : Color.Transparent
            })
            .onClick(() => {
              this.selectPalette(ThemePaletteId.AUTO_TIME);
            })
          }
          .width('100%')

          // 三、精选固定配色（确定性 3x2 卡片网格）
          Column({ space: 10 }) {
            Text('精选主题配色')
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .width('100%')

            Column({ space: 8 }) {
              ForEach(this.getPaletteRows(), (row: ThemePaletteMeta[], rIdx: number) => {
                Row({ space: 8 }) {
                  ForEach(row, (pal: ThemePaletteMeta) => {
                    Column({ space: 8 }) {
                      Stack({ alignContent: Alignment.Center }) {
                        Row()
                          .width('100%')
                          .height(34)
                          .borderRadius(10)
                          .linearGradient({
                            direction: GradientDirection.Right,
                            colors: [[pal.previewGradStart, 0.0], [pal.previewGradEnd, 1.0]]
                          })

                        if (this.currentPalette === pal.id) {
                          Stack({ alignContent: Alignment.Center }) {
                            Circle()
                              .width(20)
                              .height(20)
                              .fill('#36000000')
                            AppIcon({
                              icon: IconRegistry.UI_CHECK,
                              iconSize: 13,
                              tintColor: Color.White
                            })
                          }
                        }
                      }
                      .width('100%')

                      Column({ space: 2 }) {
                        Text(pal.name)
                          .fontSize(13)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(
                            this.currentPalette === pal.id
                              ? pal.previewPrimary
                              : $r('app.color.text_primary')
                          )
                          .maxLines(1)
                        Text(pal.subtitle)
                          .fontSize(10)
                          .fontColor($r('app.color.text_tertiary'))
                          .maxLines(1)
                      }
                      .alignItems(HorizontalAlign.Center)
                    }
                    .layoutWeight(1)
                    .padding(10)
                    .borderRadius(12)
                    .backgroundColor(
                      this.currentPalette === pal.id
                        ? this.themePrimarySoft
                        : $r('app.color.bg_input')
                    )
                    .border({
                      width: 1.5,
                      color: this.currentPalette === pal.id
                        ? pal.previewPrimary
                        : Color.Transparent
                    })
                    .onClick(() => {
                      this.selectPalette(pal.id);
                    })
                  }, (pal: ThemePaletteMeta) => `pal_${pal.id}_${this.currentPalette === pal.id}_${this.themePrimarySoft}`)
                }
                .width('100%')
              }, (_row: ThemePaletteMeta[], rIdx: number) => `pal_row_${rIdx}_${this.currentPalette}_${this.themePrimarySoft}`)
            }
            .width('100%')
          }
          .width('100%')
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
