import { AppConstants } from '../common/constants/AppConstants';
import { DateUtils } from '../common/utils/DateUtils';
import { IconRegistry } from '../common/utils/IconRegistry';
import { AppIcon } from './AppIcon';

/**
 * 华为云备份与华为云盘多端同步弹窗（纯离线零联网权限 · 零备案极简方案）：
 * - 方式一：HarmonyOS 系统级云备份与换机克隆（BackupExtensionAbility + SQLite WAL 一致性落盘）
 * - 方式二：通过系统文件选择器直连「华为云盘（Huawei Drive）」一键保存/恢复固定命名同步包
 */
@Component
export struct CloudBackupGuideModal {
  @Prop isBusy: boolean = false;
  onBackupToCloudDrive: () => void = () => {};
  onRestoreFromCloudDrive: () => void = () => {};
  onCancel: () => void = () => {};

  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';
  @StorageProp(AppConstants.KEY_THEME_GRAD_START) themeGradStart: string = '#10B290';
  @StorageProp(AppConstants.KEY_THEME_GRAD_MID) themeGradMid: string = '#1AC4A4';
  @StorageProp(AppConstants.KEY_THEME_GRAD_END) themeGradEnd: string = '#32D4C6';
  @StorageProp(AppConstants.KEY_LAST_BACKUP_AT) lastBackupAt: number = 0;

  private getLastBackupStatusText(): string {
    if (this.lastBackupAt > 0) {
      return `最近备份：${DateUtils.formatFullDateTime(this.lastBackupAt)}`;
    }
    return '尚未手动导出云盘备份 · 系统云备份已就绪';
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 底层叶子遮罩（唯一 HitTestMode.Block 节点，阻止点击穿透）
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#73000000')
        .hitTestBehavior(HitTestMode.Block)
        .onClick(() => {
          if (!this.isBusy) {
            this.onCancel();
          }
        })

      // 居中云备份与同步卡片
      Column() {
        Scroll() {
          Column({ space: 14 }) {
            // 顶部标题栏
            Row() {
              Row({ space: 8 }) {
                AppIcon({
                  icon: IconRegistry.UI_CLOUD,
                  iconSize: 20,
                  tintColor: this.themePrimary
                })
                Text('华为云备份与多端同步')
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .flexShrink(1)
              }
              .layoutWeight(1)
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
              .opacity(this.isBusy ? 0.45 : 1)
              .onClick(() => {
                if (!this.isBusy) {
                  this.onCancel();
                }
              })
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            .alignItems(VerticalAlign.Center)

            // 状态总览渐变横幅
            Column({ space: 8 }) {
              Row({ space: 8 }) {
                Stack({ alignContent: Alignment.Center }) {
                  Column()
                    .width(36)
                    .height(36)
                    .borderRadius(11)
                    .backgroundColor('#32FFFFFF')
                  AppIcon({
                    icon: IconRegistry.UI_CLOUD,
                    iconSize: 20,
                    tintColor: Color.White
                  })
                }

                Column({ space: 2 }) {
                  Row({ space: 6 }) {
                    Text('系统云备份与换机克隆')
                      .fontSize(15)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .flexShrink(1)
                    Text('已就绪')
                      .fontSize(10)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                      .maxLines(1)
                      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                      .borderRadius(7)
                      .backgroundColor('#38FFFFFF')
                      .flexShrink(0)
                  }
                  .alignItems(VerticalAlign.Center)

                  Text(this.getLastBackupStatusText())
                    .fontSize(11)
                    .fontColor('#ECFFFFFF')
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              Text('免登录 · 零联网权限 · 账本仅存于您的本机与个人华为云空间')
                .fontSize(11)
                .fontColor('#E4FFFFFF')
                .width('100%')
            }
            .width('100%')
            .padding(14)
            .borderRadius(16)
            .linearGradient({
              direction: GradientDirection.RightBottom,
              colors: [[this.themeGradStart, 0.0], [this.themeGradMid, 0.55], [this.themeGradEnd, 1.0]]
            })

            // 方式一：华为系统云备份与手机克隆（全自动）
            Column({ space: 10 }) {
              Row({ space: 6 }) {
                Text('方式一：华为云空间自动备份（推荐）')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
                Text('全自动')
                  .fontSize(10)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.themePrimary)
                  .maxLines(1)
                  .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                  .borderRadius(7)
                  .backgroundColor(this.themePrimarySoft)
                  .flexShrink(0)
              }
              .width('100%')
              .justifyContent(FlexAlign.SpaceBetween)
              .alignItems(VerticalAlign.Center)

              Column({ space: 8 }) {
                Row({ space: 8 }) {
                  Text('01')
                    .fontSize(11)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Color.White)
                    .width(22)
                    .height(22)
                    .textAlign(TextAlign.Center)
                    .borderRadius(11)
                    .backgroundColor(this.themePrimary)
                  Column({ space: 2 }) {
                    Text('开启手机系统云备份')
                      .fontSize(13)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                    Text('前往系统「设置 → 华为账号 → 云空间 → 云备份」，确保开启「记一笔账」。系统会自动加密备份全部账单、账户、分类、主题与自定义汇率。')
                      .fontSize(11)
                      .lineHeight(17)
                      .fontColor($r('app.color.text_secondary'))
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                }
                .width('100%')
                .alignItems(VerticalAlign.Top)

                Row({ space: 8 }) {
                  Text('02')
                    .fontSize(11)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Color.White)
                    .width(22)
                    .height(22)
                    .textAlign(TextAlign.Center)
                    .borderRadius(11)
                    .backgroundColor(this.themePrimary)
                  Column({ space: 2 }) {
                    Text('覆盖更新与换机自动无损保护')
                      .fontSize(13)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                    Text('应用更新时自动执行 SQLite 事务迁移、WAL 落盘与本机安全快照，全部账单、账户、分类与设置完整保留；换新机或重装可通过华为「手机克隆」或云备份自动还原。')
                      .fontSize(11)
                      .lineHeight(17)
                      .fontColor($r('app.color.text_secondary'))
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                }
                .width('100%')
                .alignItems(VerticalAlign.Top)
              }
              .width('100%')
            }
            .width('100%')
            .padding(14)
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_input'))

            // 方式二：华为云盘跨手机一键同步（仅手机端适配）
            Column({ space: 10 }) {
              Row({ space: 6 }) {
                Text('方式二：华为云盘跨手机同步')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
                Text('多机互通')
                  .fontSize(10)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.transfer_color'))
                  .maxLines(1)
                  .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                  .borderRadius(7)
                  .backgroundColor($r('app.color.bg_card'))
                  .flexShrink(0)
              }
              .width('100%')
              .justifyContent(FlexAlign.SpaceBetween)
              .alignItems(VerticalAlign.Center)

              Text('点击下方按钮后，在系统文件选择器左侧选择「云盘（Huawei Drive）」保存或选取「记一笔账_云盘同步.json」，即可在多台华为手机之间随时同步账本。')
                .fontSize(11)
                .lineHeight(17)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')

              Row({ space: 8 }) {
                Button(this.isBusy ? '处理中...' : '备份到华为云盘')
                  .layoutWeight(1)
                  .height(38)
                  .borderRadius(11)
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .backgroundColor(this.themePrimary)
                  .enabled(!this.isBusy)
                  .onClick(() => {
                    this.onBackupToCloudDrive();
                  })

                Button('从华为云盘恢复')
                  .layoutWeight(1)
                  .height(38)
                  .borderRadius(11)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.themePrimary)
                  .backgroundColor(this.themePrimarySoft)
                  .enabled(!this.isBusy)
                  .onClick(() => {
                    this.onRestoreFromCloudDrive();
                  })
              }
              .width('100%')
            }
            .width('100%')
            .padding(14)
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_input'))

            // 隐私承诺脚注
            Row({ space: 6 }) {
              AppIcon({
                icon: IconRegistry.UI_SHIELD,
                iconSize: 14,
                tintColor: this.themePrimary
              })
              Text('全流程基于 HarmonyOS 系统备份框架与系统文件选择器完成，应用始终保持零联网权限，不经过任何第三方服务器。')
                .fontSize(11)
                .lineHeight(16)
                .fontColor($r('app.color.text_tertiary'))
                .layoutWeight(1)
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)
          }
          .width('100%')
          .padding(16)
        }
        .align(Alignment.TopStart)
        .scrollBar(BarState.Off)
        .width('100%')
      }
      .width('92%')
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
