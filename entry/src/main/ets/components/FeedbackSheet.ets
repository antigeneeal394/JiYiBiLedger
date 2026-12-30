import { common } from '@kit.AbilityKit';
import { AppConstants } from '../common/constants/AppConstants';
import { BackupFileService } from '../common/utils/BackupFileService';
import { DateUtils } from '../common/utils/DateUtils';
import {
  DeviceDiagnosticInfo,
  FEEDBACK_CATEGORIES,
  FeedbackCategoryMeta,
  FeedbackHelper,
  FeedbackRecordItem
} from '../common/utils/FeedbackHelper';
import { IconRegistry } from '../common/utils/IconRegistry';
import { PreferencesManager } from '../data/PreferencesManager';
import { AppIcon } from './AppIcon';

const FEEDBACK_TAB_SUBMIT: number = 0;
const FEEDBACK_TAB_HISTORY: number = 1;
const MAX_FEEDBACK_CONTENT_LEN: number = 500;
const MIN_FEEDBACK_CONTENT_LEN: number = 4;

enum FeedbackChannelType {
  SAVE_AND_COPY = 'save_copy',
  EXPORT_FILE = 'export_file',
  SAVE_ONLY = 'save_only'
}

const CATEGORY_GRID_ROWS: number[][] = [
  [0, 1],
  [2, 3],
  [4, 5]
];

/**
 * 纯离线问题反馈与诊断记录半模态面板：
 * - 固定 2×3 分类卡片网格（无横向滚动、无流式折行抖动），快速定位问题类型
 * - 支持可选附带脱敏环境诊断信息（严格不含任何账单、账户余额与设备唯一码）
 * - 提供「保存并复制反馈报告」「导出为文本文件(.txt)」「仅存本机记录」3 种 100% 离线可用通道，不拉起任何在线外链
 * - 自动保存反馈记录到本机 Preferences，支持随时查阅、再次复制或删除
 */
@Component
export struct FeedbackSheet {
  onDismiss: () => void = () => {};

  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';

  @State activeTab: number = FEEDBACK_TAB_SUBMIT;
  @State selectedCategoryId: string = FEEDBACK_CATEGORIES[0].id;
  @State contentInput: string = '';
  @State contactInput: string = '';
  @State includeDiagnostics: boolean = true;
  @State diagnosticPreview: string = '';
  @State historyRecords: FeedbackRecordItem[] = [];
  @State isSubmitting: boolean = false;

  private isDisposed: boolean = false;
  private deletingRecordId: string = '';

  aboutToAppear(): void {
    this.isDisposed = false;
    this.refreshDiagnosticPreview();
    this.loadHistoryRecords();
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
  }

  private getAbilityContext(): common.UIAbilityContext | undefined {
    return this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
  }

  private refreshDiagnosticPreview(): void {
    const info: DeviceDiagnosticInfo = FeedbackHelper.collectDiagnosticInfo();
    this.diagnosticPreview = FeedbackHelper.formatDiagnosticsBlock(info);
  }

  private async loadHistoryRecords(): Promise<void> {
    try {
      const list: FeedbackRecordItem[] = await PreferencesManager.getInstance().getFeedbackRecords();
      if (!this.isDisposed) {
        this.historyRecords = list;
      }
    } catch (_err) {
      // 忽略历史记录读取异常
    }
  }

  private validateInput(): boolean {
    const trimmed: string = this.contentInput.trim();
    if (trimmed.length < MIN_FEEDBACK_CONTENT_LEN) {
      this.getUIContext().getPromptAction().showToast({
        message: `请至少输入 ${MIN_FEEDBACK_CONTENT_LEN} 个字的问题或建议描述`,
        duration: 1800
      });
      return false;
    }
    return true;
  }

  private async submitViaChannel(channelType: FeedbackChannelType): Promise<void> {
    if (this.isSubmitting || !this.validateInput()) {
      return;
    }
    this.isSubmitting = true;
    try {
      const catMeta: FeedbackCategoryMeta = FeedbackHelper.getCategoryMeta(this.selectedCategoryId);
      const rawContent: string = this.contentInput;
      const rawContact: string = this.contactInput;
      const attachDiagnostics: boolean = this.includeDiagnostics;
      const nowMs: number = Date.now();
      const diag: DeviceDiagnosticInfo = FeedbackHelper.collectDiagnosticInfo(nowMs);
      this.diagnosticPreview = FeedbackHelper.formatDiagnosticsBlock(diag);

      const report: string = FeedbackHelper.buildFeedbackReport(
        catMeta.label,
        rawContent,
        rawContact,
        attachDiagnostics,
        diag,
        nowMs
      );

      let channelLabel: string = '本机记录';
      let toastMsg: string = '反馈已保存至本机「反馈记录」';
      let shouldSaveHistory: boolean = true;

      if (channelType === FeedbackChannelType.SAVE_AND_COPY) {
        const copied: boolean = await FeedbackHelper.copyFeedbackReport(report);
        if (this.isDisposed) {
          return;
        }
        channelLabel = copied ? '已复制并保存' : '本机记录';
        toastMsg = copied
          ? '反馈报告已复制到剪贴板并存入本机记录'
          : '剪贴板复制未成功，已为您保存至本机记录';
      } else if (channelType === FeedbackChannelType.EXPORT_FILE) {
        const ctx: common.UIAbilityContext | undefined = this.getAbilityContext();
        if (ctx === undefined) {
          if (!this.isDisposed) {
            this.getUIContext().getPromptAction().showToast({
              message: '未获取到应用上下文，请使用保存并复制功能',
              duration: 2000
            });
          }
          return;
        }
        const savedFile: boolean = await BackupFileService.saveTextFile(
          ctx,
          FeedbackHelper.buildExportFileName(nowMs),
          report,
          ['.txt'],
          '导出反馈报告文件失败',
          'FeedbackSheet'
        );
        if (this.isDisposed) {
          return;
        }
        if (!savedFile) {
          shouldSaveHistory = false;
          this.getUIContext().getPromptAction().showToast({
            message: '已取消导出反馈文件',
            duration: 1600
          });
        } else {
          channelLabel = '已导出文本文件';
          toastMsg = '反馈报告已导出为本地文本文件并存入记录';
        }
      }

      if (!shouldSaveHistory) {
        return;
      }

      let historySaved: boolean = false;
      const record: FeedbackRecordItem = FeedbackHelper.createRecord(
        catMeta.label,
        rawContent,
        rawContact,
        attachDiagnostics,
        channelLabel,
        report,
        nowMs
      );
      try {
        const updatedList: FeedbackRecordItem[] = await PreferencesManager.getInstance().addFeedbackRecord(record);
        historySaved = true;
        if (!this.isDisposed) {
          this.historyRecords = updatedList;
        }
      } catch (_saveErr) {
        historySaved = false;
      }

      if (!this.isDisposed) {
        this.contentInput = '';
        const finalMsg: string = !historySaved
          ? `${toastMsg}（本机记录保存失败）`
          : toastMsg;
        this.getUIContext().getPromptAction().showToast({
          message: finalMsg,
          duration: 2200
        });
      }
    } catch (_err) {
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: '生成反馈报告失败，请稍后重试',
          duration: 2000
        });
      }
    } finally {
      this.isSubmitting = false;
    }
  }

  private async copyHistoryItem(item: FeedbackRecordItem): Promise<void> {
    try {
      const ok: boolean = await FeedbackHelper.copyFeedbackReport(item.fullReport);
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: ok ? '已复制该条完整反馈报告到剪贴板' : '复制失败，请稍后重试',
          duration: 1800
        });
      }
    } catch (_err) {
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: '复制失败，请稍后重试',
          duration: 1800
        });
      }
    }
  }

  private confirmDeleteHistoryItem(item: FeedbackRecordItem): void {
    if (this.deletingRecordId.length > 0) {
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '删除反馈记录',
      message: '仅删除保存在本机的这条历史记录，是否确认删除？',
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
          if (this.isDisposed || this.deletingRecordId.length > 0) {
            return;
          }
          this.deletingRecordId = item.id;
          PreferencesManager.getInstance().deleteFeedbackRecord(item.id).then((nextList: FeedbackRecordItem[]) => {
            if (!this.isDisposed) {
              this.historyRecords = nextList;
              this.getUIContext().getPromptAction().showToast({
                message: '反馈记录已删除',
                duration: 1500
              });
            }
          }).catch(() => {
            if (!this.isDisposed) {
              this.getUIContext().getPromptAction().showToast({
                message: '删除反馈记录失败，请稍后重试',
                duration: 1800
              });
            }
          }).finally(() => {
            this.deletingRecordId = '';
          });
        }
      }
    });
  }

  build() {
    Column() {
      // 顶部标题栏
      Row() {
        Row({ space: 8 }) {
          AppIcon({
            icon: IconRegistry.UI_FEEDBACK,
            iconSize: 20,
            tintColor: this.themePrimary
          })
          Text('问题反馈')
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

      // 顶部两段切换（内联响应式写法，避免 primitive @Builder 静态快照问题）
      Row({ space: 4 }) {
        Text('提交反馈')
          .layoutWeight(1)
          .height(34)
          .textAlign(TextAlign.Center)
          .borderRadius(10)
          .fontSize(13)
          .fontWeight(this.activeTab === FEEDBACK_TAB_SUBMIT ? FontWeight.Bold : FontWeight.Medium)
          .fontColor(this.activeTab === FEEDBACK_TAB_SUBMIT ? Color.White : $r('app.color.text_secondary'))
          .backgroundColor(this.activeTab === FEEDBACK_TAB_SUBMIT ? this.themePrimary : Color.Transparent)
          .onClick(() => {
            this.activeTab = FEEDBACK_TAB_SUBMIT;
          })

        Text(`反馈记录 (${this.historyRecords.length})`)
          .layoutWeight(1)
          .height(34)
          .textAlign(TextAlign.Center)
          .borderRadius(10)
          .fontSize(13)
          .fontWeight(this.activeTab === FEEDBACK_TAB_HISTORY ? FontWeight.Bold : FontWeight.Medium)
          .fontColor(this.activeTab === FEEDBACK_TAB_HISTORY ? Color.White : $r('app.color.text_secondary'))
          .backgroundColor(this.activeTab === FEEDBACK_TAB_HISTORY ? this.themePrimary : Color.Transparent)
          .onClick(() => {
            this.activeTab = FEEDBACK_TAB_HISTORY;
            this.loadHistoryRecords();
          })
      }
      .width('100%')
      .padding(4)
      .margin({ left: 16, right: 16, bottom: 10 })
      .borderRadius(12)
      .backgroundColor($r('app.color.bg_input'))

      Scroll() {
        Column({ space: 14 }) {
          if (this.activeTab === FEEDBACK_TAB_SUBMIT) {
            // 离线隐私承诺提示条
            Row({ space: 8 }) {
              AppIcon({
                icon: IconRegistry.UI_SHIELD,
                iconSize: 16,
                tintColor: this.themePrimary
              })
              Text('本应用为纯单机离线应用、零联网权限；反馈报告可保存至本机记录、一键复制或导出本地文本文件，绝不附带任何账单与账户金额。')
                .fontSize(12)
                .lineHeight(18)
                .fontColor(this.themePrimary)
                .layoutWeight(1)
            }
            .width('100%')
            .padding(12)
            .borderRadius(12)
            .backgroundColor(this.themePrimarySoft)
            .alignItems(VerticalAlign.Top)

            // 1. 反馈类型（2×3 固定网格全展示，无横向滚动）
            Column({ space: 10 }) {
              Text('选择反馈类型')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
                .width('100%')

              Column({ space: 8 }) {
                ForEach(CATEGORY_GRID_ROWS, (rowIndices: number[], rIdx: number) => {
                  Row({ space: 8 }) {
                    ForEach(rowIndices, (catIdx: number) => {
                      Row({ space: 8 }) {
                        Stack({ alignContent: Alignment.Center }) {
                          Row()
                            .width(30)
                            .height(30)
                            .borderRadius(9)
                            .backgroundColor(
                              this.selectedCategoryId === FEEDBACK_CATEGORIES[catIdx].id
                                ? this.themePrimary
                                : $r('app.color.bg_card')
                            )
                          AppIcon({
                            icon: FEEDBACK_CATEGORIES[catIdx].icon,
                            iconSize: 15,
                            tintColor: this.selectedCategoryId === FEEDBACK_CATEGORIES[catIdx].id
                              ? Color.White
                              : FEEDBACK_CATEGORIES[catIdx].accentColor
                          })
                        }

                        Column({ space: 2 }) {
                          Text(FEEDBACK_CATEGORIES[catIdx].label)
                            .fontSize(13)
                            .fontWeight(FontWeight.Bold)
                            .fontColor(
                              this.selectedCategoryId === FEEDBACK_CATEGORIES[catIdx].id
                                ? this.themePrimary
                                : $r('app.color.text_primary')
                            )
                            .maxLines(1)
                          Text(FEEDBACK_CATEGORIES[catIdx].hint)
                            .fontSize(10)
                            .fontColor($r('app.color.text_tertiary'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                        }
                        .alignItems(HorizontalAlign.Start)
                        .layoutWeight(1)
                      }
                      .layoutWeight(1)
                      .padding({ left: 10, right: 8, top: 10, bottom: 10 })
                      .borderRadius(12)
                      .backgroundColor(
                        this.selectedCategoryId === FEEDBACK_CATEGORIES[catIdx].id
                          ? this.themePrimarySoft
                          : $r('app.color.bg_input')
                      )
                      .border({
                        width: 1.5,
                        color: this.selectedCategoryId === FEEDBACK_CATEGORIES[catIdx].id
                          ? this.themePrimary
                          : Color.Transparent
                      })
                      .alignItems(VerticalAlign.Center)
                      .onClick(() => {
                        this.selectedCategoryId = FEEDBACK_CATEGORIES[catIdx].id;
                      })
                    }, (catIdx: number) =>
                      `fb_cat_${catIdx}_${this.selectedCategoryId === FEEDBACK_CATEGORIES[catIdx].id}_${this.themePrimary}`
                    )
                  }
                  .width('100%')
                }, (_row: number[], rIdx: number) => `fb_row_${rIdx}_${this.selectedCategoryId}_${this.themePrimary}`)
              }
              .width('100%')
            }
            .width('100%')

            // 2. 详细问题描述
            Column({ space: 8 }) {
              Row() {
                Text('问题或建议描述')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                Text(`${this.contentInput.length}/${MAX_FEEDBACK_CONTENT_LEN}`)
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .width('100%')
              .justifyContent(FlexAlign.SpaceBetween)
              .alignItems(VerticalAlign.Center)

              TextArea({
                placeholder: '请描述您遇到的异常现象、复现步骤，或希望新增的功能体验（至少 4 个字）',
                text: this.contentInput
              })
                .width('100%')
                .height(120)
                .fontSize(14)
                .fontColor($r('app.color.text_primary'))
                .placeholderColor($r('app.color.text_tertiary'))
                .backgroundColor($r('app.color.bg_input'))
                .borderRadius(12)
                .padding(12)
                .maxLength(MAX_FEEDBACK_CONTENT_LEN)
                .onChange((val: string) => {
                  this.contentInput = val;
                })
            }
            .width('100%')

            // 3. 联系方式（选填）
            Column({ space: 8 }) {
              Text('联系方式（选填）')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
                .width('100%')

              TextInput({
                placeholder: '邮箱或其他联系方式（仅随反馈报告留存本机，选填）',
                text: this.contactInput
              })
                .width('100%')
                .height(42)
                .fontSize(14)
                .fontColor($r('app.color.text_primary'))
                .placeholderColor($r('app.color.text_tertiary'))
                .backgroundColor($r('app.color.bg_input'))
                .borderRadius(12)
                .padding({ left: 12, right: 12 })
                .maxLength(80)
                .onChange((val: string) => {
                  this.contactInput = val;
                })
            }
            .width('100%')

            // 4. 脱敏诊断环境信息开关与预览
            Column({ space: 10 }) {
              Row({ space: 10 }) {
                Column({ space: 3 }) {
                  Text('附带脱敏环境诊断信息')
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                  Text('仅含版本号、系统与机型、外观主题，不含账单与设备唯一码')
                    .fontSize(11)
                    .fontColor($r('app.color.text_tertiary'))
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Toggle({ type: ToggleType.Switch, isOn: this.includeDiagnostics })
                  .selectedColor(this.themePrimary)
                  .onChange((isOn: boolean) => {
                    this.includeDiagnostics = isOn;
                    if (isOn) {
                      this.refreshDiagnosticPreview();
                    }
                  })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              if (this.includeDiagnostics) {
                Text(this.diagnosticPreview)
                  .fontSize(11)
                  .lineHeight(18)
                  .fontColor($r('app.color.text_secondary'))
                  .width('100%')
                  .padding(10)
                  .borderRadius(10)
                  .backgroundColor($r('app.color.bg_card'))
              }
            }
            .width('100%')
            .padding(12)
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_input'))

            // 5. 离线保存、复制与导出操作区（断网/飞行模式下 100% 可用）
            Column({ space: 10 }) {
              Button(this.isSubmitting ? '正在生成反馈...' : '保存并复制反馈报告')
                .width('100%')
                .height(44)
                .borderRadius(14)
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .backgroundColor(this.themePrimary)
                .enabled(!this.isSubmitting)
                .onClick(() => {
                  this.submitViaChannel(FeedbackChannelType.SAVE_AND_COPY);
                })

              Row({ space: 10 }) {
                Button('导出为文本文件')
                  .layoutWeight(1)
                  .height(40)
                  .borderRadius(12)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.themePrimary)
                  .backgroundColor(this.themePrimarySoft)
                  .enabled(!this.isSubmitting)
                  .onClick(() => {
                    this.submitViaChannel(FeedbackChannelType.EXPORT_FILE);
                  })

                Button('仅存本机记录')
                  .layoutWeight(1)
                  .height(40)
                  .borderRadius(12)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                  .backgroundColor($r('app.color.bg_input'))
                  .enabled(!this.isSubmitting)
                  .onClick(() => {
                    this.submitViaChannel(FeedbackChannelType.SAVE_ONLY);
                  })
              }
              .width('100%')

              Text('纯单机离线模式：反馈报告将自动存入本机「反馈记录」，支持随时一键复制或导出本地文本文件。')
                .fontSize(11)
                .lineHeight(17)
                .fontColor($r('app.color.text_tertiary'))
                .width('100%')
            }
            .width('100%')
            .padding({ top: 4, bottom: 16 })
          } else {
            // 反馈历史记录页签
            if (this.historyRecords.length === 0) {
              Column({ space: 10 }) {
                Stack({ alignContent: Alignment.Center }) {
                  Circle()
                    .width(52)
                    .height(52)
                    .fill(this.themePrimarySoft)
                  AppIcon({
                    icon: IconRegistry.UI_FEEDBACK,
                    iconSize: 24,
                    tintColor: this.themePrimary
                  })
                }

                Text('暂无本机反馈记录')
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))

                Text('您提交或复制的每一条反馈报告都会保存在本机，方便离线整理、再次复制或核对进度。')
                  .fontSize(12)
                  .lineHeight(19)
                  .fontColor($r('app.color.text_tertiary'))
                  .textAlign(TextAlign.Center)
                  .width('84%')

                Button('写一条反馈')
                  .height(38)
                  .padding({ left: 24, right: 24 })
                  .margin({ top: 6 })
                  .borderRadius(12)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(Color.White)
                  .backgroundColor(this.themePrimary)
                  .onClick(() => {
                    this.activeTab = FEEDBACK_TAB_SUBMIT;
                  })
              }
              .width('100%')
              .padding({ top: 44, bottom: 44 })
              .alignItems(HorizontalAlign.Center)
            } else {
              Column({ space: 10 }) {
                ForEach(this.historyRecords, (record: FeedbackRecordItem) => {
                  Column({ space: 8 }) {
                    Row({ space: 8 }) {
                      Text(record.category)
                        .fontSize(11)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(this.themePrimary)
                        .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                        .borderRadius(8)
                        .backgroundColor(this.themePrimarySoft)
                        .maxLines(1)

                      Text(record.channel)
                        .fontSize(11)
                        .fontColor($r('app.color.text_secondary'))
                        .padding({ left: 7, right: 7, top: 3, bottom: 3 })
                        .borderRadius(8)
                        .backgroundColor($r('app.color.bg_input'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .flexShrink(1)

                      Blank()

                      Text(DateUtils.formatFullDateTime(record.createdAt))
                        .fontSize(11)
                        .fontColor($r('app.color.text_tertiary'))
                        .maxLines(1)
                    }
                    .width('100%')
                    .alignItems(VerticalAlign.Center)

                    Text(record.content)
                      .fontSize(13)
                      .lineHeight(20)
                      .fontColor($r('app.color.text_primary'))
                      .maxLines(4)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .width('100%')

                    if (record.contact.length > 0) {
                      Text(`联系方式：${record.contact}`)
                        .fontSize(11)
                        .fontColor($r('app.color.text_tertiary'))
                        .width('100%')
                    }

                    Row({ space: 10 }) {
                      Text(record.includeDiagnostics ? '已附脱敏诊断信息' : '未附诊断信息')
                        .fontSize(11)
                        .fontColor($r('app.color.text_tertiary'))
                      Blank()
                      Text('复制报告')
                        .fontSize(12)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.themePrimary)
                        .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                        .borderRadius(8)
                        .backgroundColor(this.themePrimarySoft)
                        .onClick(() => {
                          this.copyHistoryItem(record);
                        })

                      Text('删除')
                        .fontSize(12)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.expense_color'))
                        .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                        .borderRadius(8)
                        .backgroundColor($r('app.color.bg_input'))
                        .onClick(() => {
                          this.confirmDeleteHistoryItem(record);
                        })
                    }
                    .width('100%')
                    .alignItems(VerticalAlign.Center)
                  }
                  .width('100%')
                  .padding(14)
                  .borderRadius(14)
                  .backgroundColor($r('app.color.bg_card_elevated'))
                  .alignItems(HorizontalAlign.Start)
                }, (record: FeedbackRecordItem) => `fb_rec_${record.id}_${this.themePrimary}`)
              }
              .width('100%')
              .padding({ bottom: 16 })
            }
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 4, bottom: 24 })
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
