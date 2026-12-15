import { common } from '@kit.AbilityKit';
import { AppConstants } from '../common/constants/AppConstants';
import { CsvFileExporter } from '../common/utils/CsvFileExporter';
import { DateUtils } from '../common/utils/DateUtils';
import { BudgetEditSheet } from '../components/BudgetEditSheet';
import { CategoryManageSheet } from '../components/CategoryManageSheet';
import { LedgerRepository } from '../data/LedgerRepository';
import { PreferencesManager } from '../data/PreferencesManager';
import { RdbHelper } from '../data/RdbHelper';
import { LedgerOverview } from '../model/StatisticsModel';

/**
 * 我的页：账本概览、预算与分类管理入口、货币与隐私偏好、CSV 导出与数据维护
 */
@Component
export struct ProfileView {
  @Prop topSafeVp: number = 0;

  @StorageProp(AppConstants.KEY_DATA_VERSION) @Watch('onDataVersionChange') dataVersion: number = 0;
  @StorageProp(AppConstants.KEY_HIDE_AMOUNT) hideAmount: boolean = false;
  @StorageProp(AppConstants.KEY_CURRENCY_SYMBOL) currencySymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;

  @State overview: LedgerOverview = new LedgerOverview();
  @State showBudgetSheet: boolean = false;
  @State showCategorySheet: boolean = false;
  @State isExporting: boolean = false;

  private repo: LedgerRepository = LedgerRepository.getInstance();
  private readonly currencyOptions: string[] = ['¥', '$', '€', '£', 'HK$'];

  aboutToAppear(): void {
    this.reloadOverview();
  }

  onDataVersionChange(): void {
    this.reloadOverview();
  }

  private async reloadOverview(): Promise<void> {
    if (!RdbHelper.getInstance().isReady()) {
      return;
    }
    this.overview = await this.repo.getLedgerOverview();
  }

  private cycleCurrencySymbol(): void {
    const idx: number = this.currencyOptions.indexOf(this.currencySymbol);
    const nextIdx: number = (idx + 1) % this.currencyOptions.length;
    const nextSymbol: string = this.currencyOptions[nextIdx];
    PreferencesManager.getInstance().setCurrencySymbol(nextSymbol).then(() => {
      this.getUIContext().getPromptAction().showToast({
        message: `货币符号已切换为 ${nextSymbol}`,
        duration: 1500
      });
    });
  }

  private async exportAllToCsv(): Promise<void> {
    if (this.isExporting) {
      return;
    }
    if (!RdbHelper.getInstance().isReady()) {
      this.getUIContext().getPromptAction().showToast({ message: '数据库正在初始化，请稍候', duration: 1500 });
      return;
    }
    this.isExporting = true;
    try {
      const overview: LedgerOverview = await this.repo.getLedgerOverview();
      if (overview.totalRecordCount === 0) {
        this.getUIContext().getPromptAction().showToast({ message: '暂无账单可导出，先记一笔吧', duration: 1800 });
        return;
      }
      const csvContent: string = await this.repo.buildExportCsv();
      const context: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const dateStr: string = DateUtils.formatDateKey(Date.now()).replace(/-/g, '');
      const fileName: string = `记一笔账_${dateStr}.csv`;
      const saved: boolean = await CsvFileExporter.saveCsvFile(context, fileName, csvContent);
      if (saved) {
        this.getUIContext().getPromptAction().showToast({ message: `已导出 ${fileName}`, duration: 2000 });
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '导出失败';
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
    } finally {
      this.isExporting = false;
    }
  }

  private async seedSampleBills(): Promise<void> {
    const count: number = await this.repo.seedSampleTransactions();
    this.getUIContext().getPromptAction().showToast({
      message: `已写入 ${count} 笔本月演示账单`,
      duration: 1800
    });
  }

  private confirmClearAllBills(): void {
    this.getUIContext().showAlertDialog({
      title: '清空全部账单',
      message: '将删除所有历史收支与转账记录，并自动回滚各账户余额。账户与分类配置会保留。确认继续？',
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '确认清空',
        fontColor: '#E5484D',
        action: () => {
          this.repo.clearAllTransactions().then(() => {
            this.getUIContext().getPromptAction().showToast({ message: '全部账单已清空', duration: 1600 });
          });
        }
      }
    });
  }

  @Builder
  private buildBudgetSheetContent() {
    BudgetEditSheet({
      year: new Date().getFullYear(),
      month: new Date().getMonth() + 1,
      onDismiss: () => {
        this.showBudgetSheet = false;
      }
    })
  }

  @Builder
  private buildCategorySheetContent() {
    CategoryManageSheet({
      onDismiss: () => {
        this.showCategorySheet = false;
      }
    })
  }

  @Builder
  private buildMenuRow(icon: string, title: string, subtitle: string, trailingText: string, onTap: () => void) {
    Row({ space: 12 }) {
      Text(icon).fontSize(20)
      Column({ space: 2 }) {
        Text(title)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        if (subtitle.length > 0) {
          Text(subtitle)
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (trailingText.length > 0) {
        Text(trailingText)
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
      }
      Text('›')
        .fontSize(18)
        .fontColor($r('app.color.text_tertiary'))
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .onClick(() => onTap())
  }

  build() {
    Column() {
      // 顶部标题
      Row() {
        Text('我的账本')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: this.topSafeVp + 12, bottom: 12 })
      .backgroundColor($r('app.color.bg_card'))

      Scroll() {
        Column({ space: 14 }) {
          // 品牌与记账里程碑卡片
          Column({ space: 16 }) {
            Row({ space: 12 }) {
              Stack({ alignContent: Alignment.Center }) {
                Circle()
                  .width(50)
                  .height(50)
                  .fill('#26FFFFFF')
                Text('📒').fontSize(25)
              }

              Column({ space: 3 }) {
                Text(AppConstants.APP_NAME)
                  .fontSize(18)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                Text('HarmonyOS NEXT 本地离线账本 · 数据仅存于本机')
                  .fontSize(12)
                  .fontColor('#D1FAE5')
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
            }
            .width('100%')

            Row() {
              Column({ space: 2 }) {
                Text(`${this.overview.activeDaysCount}`)
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                Text('记账天数')
                  .fontSize(11)
                  .fontColor('#D1FAE5')
              }
              .layoutWeight(1)

              Column({ space: 2 }) {
                Text(`${this.overview.totalRecordCount}`)
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                Text('累计笔数')
                  .fontSize(11)
                  .fontColor('#D1FAE5')
              }
              .layoutWeight(1)

              Column({ space: 2 }) {
                Text(`${this.overview.accountCount}`)
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                Text('管理账户')
                  .fontSize(11)
                  .fontColor('#D1FAE5')
              }
              .layoutWeight(1)

              Column({ space: 2 }) {
                Text(`${this.overview.categoryCount}`)
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                Text('收支分类')
                  .fontSize(11)
                  .fontColor('#D1FAE5')
              }
              .layoutWeight(1)
            }
            .width('100%')
          }
          .width('100%')
          .padding(18)
          .borderRadius(20)
          .linearGradient({
            direction: GradientDirection.RightBottom,
            colors: [['#0B8769', 0.0], ['#12B588', 1.0]]
          })

          // 账本设置卡片
          Column() {
            this.buildMenuRow('🎯', '月度预算管理', '设置月度总预算与分类专项预算', '', () => {
              this.showBudgetSheet = true;
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 48, right: 16 })

            this.buildMenuRow('🏷️', '收支分类管理', '自定义支出与收入分类及图标配色', `${this.overview.categoryCount} 项`, () => {
              this.showCategorySheet = true;
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 48, right: 16 })

            this.buildMenuRow('💱', '默认货币符号', '点击循环切换常用币种符号', this.currencySymbol, () => {
              this.cycleCurrencySymbol();
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 48, right: 16 })

            Row({ space: 12 }) {
              Text('🔒').fontSize(20)
              Column({ space: 2 }) {
                Text('金额隐私隐藏模式')
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                Text('开启后首页、统计与资产金额均以 **** 掩码显示')
                  .fontSize(12)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Toggle({ type: ToggleType.Switch, isOn: this.hideAmount })
                .selectedColor($r('app.color.brand_primary'))
                .onChange((isOn: boolean) => {
                  PreferencesManager.getInstance().setHideAmount(isOn);
                })
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          }
          .width('100%')
          .borderRadius(16)
          .backgroundColor($r('app.color.bg_card'))
          .bindSheet($$this.showBudgetSheet, this.buildBudgetSheetContent(), {
            height: SheetSize.LARGE,
            showClose: false,
            dragBar: true,
            backgroundColor: $r('app.color.bg_card')
          })

          // 数据管理卡片
          Column() {
            this.buildMenuRow(
              '📤',
              '导出账单为 CSV',
              '调用系统文件选择器保存，支持 Excel 直接打开',
              this.isExporting ? '导出中...' : '',
              () => {
                this.exportAllToCsv();
              }
            )
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 48, right: 16 })

            this.buildMenuRow('✨', '生成本月演示账单', '一键写入 12 笔样例数据，快速体验图表与预算', '', () => {
              this.seedSampleBills();
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 48, right: 16 })

            this.buildMenuRow('🗑️', '清空全部账单记录', '删除所有明细并自动还原各账户余额', '', () => {
              this.confirmClearAllBills();
            })
          }
          .width('100%')
          .borderRadius(16)
          .backgroundColor($r('app.color.bg_card'))

          // 关于信息
          Column({ space: 4 }) {
            Text(`${AppConstants.APP_NAME} v${AppConstants.APP_VERSION}`)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
            Text('HarmonyOS 5.0.0 (API 12) · Stage 模型 · ArkTS + RelationalStore')
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
          }
          .width('100%')
          .padding({ top: 10, bottom: 16 })
          .alignItems(HorizontalAlign.Center)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 24 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_page'))
    .bindSheet($$this.showCategorySheet, this.buildCategorySheetContent(), {
      height: SheetSize.LARGE,
      showClose: false,
      dragBar: true,
      backgroundColor: $r('app.color.bg_card')
    })
  }
}
