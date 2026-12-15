import { AppConstants } from '../common/constants/AppConstants';
import { QuickRecordSheet } from '../components/QuickRecordSheet';
import { TransactionItem, TransactionType } from '../model/TransactionModel';
import { AssetsView } from '../views/AssetsView';
import { LedgerHomeView } from '../views/LedgerHomeView';
import { ProfileView } from '../views/ProfileView';
import { StatisticsView } from '../views/StatisticsView';

/**
 * 《记一笔账》主页面壳：4 大功能页 + 中央凸起“记一笔”快捷按钮 + 全局半模态记账弹窗
 */
@Entry
@Component
struct Index {
  @StorageProp(AppConstants.KEY_TOP_AVOID_PX) topAvoidPx: number = 0;
  @StorageProp(AppConstants.KEY_BOTTOM_AVOID_PX) bottomAvoidPx: number = 0;

  @State currentTabIndex: number = 0;
  @State showQuickRecordSheet: boolean = false;
  @State quickRecordInitialType: TransactionType = TransactionType.EXPENSE;
  @State editingTransaction: TransactionItem | null = null;

  private tabsController: TabsController = new TabsController();

  private getTopSafeVp(): number {
    if (this.topAvoidPx <= 0) {
      return 36;
    }
    return this.getUIContext().px2vp(this.topAvoidPx);
  }

  private getBottomSafeVp(): number {
    if (this.bottomAvoidPx <= 0) {
      return 12;
    }
    return this.getUIContext().px2vp(this.bottomAvoidPx);
  }

  private openQuickRecord(type: TransactionType, editing: TransactionItem | null = null): void {
    this.quickRecordInitialType = type;
    this.editingTransaction = editing;
    this.showQuickRecordSheet = true;
  }

  private switchTab(index: number): void {
    this.currentTabIndex = index;
    this.tabsController.changeIndex(index);
  }

  @Builder
  private buildQuickRecordSheetContent() {
    QuickRecordSheet({
      editingTransaction: this.editingTransaction,
      initialType: this.quickRecordInitialType,
      onDismiss: () => {
        this.showQuickRecordSheet = false;
        this.editingTransaction = null;
      },
      onSaved: () => {
        // 保存完成后自动回到明细页或保留当前页，视图通过 ledgerDataVersion 自动刷新
      }
    })
  }

  @Builder
  private buildTabButton(index: number, icon: string, activeIcon: string, label: string) {
    Column({ space: 3 }) {
      Text(this.currentTabIndex === index ? activeIcon : icon)
        .fontSize(20)
      Text(label)
        .fontSize(11)
        .fontWeight(this.currentTabIndex === index ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.currentTabIndex === index ? $r('app.color.brand_primary') : $r('app.color.text_secondary'))
    }
    .layoutWeight(1)
    .height(54)
    .justifyContent(FlexAlign.Center)
    .onClick(() => this.switchTab(index))
  }

  build() {
    Column() {
      // 主内容区（4 个业务 Tab）
      Tabs({ barPosition: BarPosition.End, controller: this.tabsController, index: this.currentTabIndex }) {
        TabContent() {
          LedgerHomeView({
            topSafeVp: this.getTopSafeVp(),
            onRequestQuickRecord: (type: TransactionType) => {
              this.openQuickRecord(type, null);
            },
            onRequestEditTransaction: (tx: TransactionItem) => {
              this.openQuickRecord(tx.transactionType, tx.clone());
            }
          })
        }

        TabContent() {
          StatisticsView({
            topSafeVp: this.getTopSafeVp()
          })
        }

        TabContent() {
          AssetsView({
            topSafeVp: this.getTopSafeVp(),
            onRequestTransfer: () => {
              this.openQuickRecord(TransactionType.TRANSFER, null);
            }
          })
        }

        TabContent() {
          ProfileView({
            topSafeVp: this.getTopSafeVp()
          })
        }
      }
      .barHeight(0)
      .scrollable(false)
      .layoutWeight(1)
      .width('100%')

      // 自定义底部导航栏 + 中央快捷记账按钮
      Column() {
        Divider().color($r('app.color.divider')).strokeWidth(0.5)

        Row() {
          this.buildTabButton(0, '📄', '📒', '明细')
          this.buildTabButton(1, '◔', '📊', '统计')

          // 中央快捷“+ 记一笔”按钮
          Column() {
            Stack({ alignContent: Alignment.Center }) {
              Circle()
                .width(48)
                .height(48)
                .fill($r('app.color.brand_primary'))
                .shadow({ radius: 10, color: '#440F9D7A', offsetX: 0, offsetY: 4 })
              Text('+')
                .fontSize(28)
                .fontWeight(FontWeight.Medium)
                .fontColor(Color.White)
                .margin({ bottom: 2 })
            }
            .onClick(() => {
              this.openQuickRecord(TransactionType.EXPENSE, null);
            })
          }
          .width(64)
          .height(54)
          .justifyContent(FlexAlign.Center)

          this.buildTabButton(2, '👛', '💳', '资产')
          this.buildTabButton(3, '☺', '⚙️', '我的')
        }
        .width('100%')
        .padding({ left: 6, right: 6, bottom: this.getBottomSafeVp() })
      }
      .width('100%')
      .backgroundColor($r('app.color.bg_tabbar'))
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_page'))
    .bindSheet($$this.showQuickRecordSheet, this.buildQuickRecordSheetContent(), {
      height: SheetSize.LARGE,
      showClose: false,
      dragBar: false,
      backgroundColor: $r('app.color.bg_card'),
      onDisappear: () => {
        this.editingTransaction = null;
      }
    })
  }
}
