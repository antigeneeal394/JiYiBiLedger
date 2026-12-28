import { common } from '@kit.AbilityKit';
import { AppConstants } from '../common/constants/AppConstants';
import { AppearanceMode, ThemePaletteId } from '../common/theme/ThemeManager';
import { ThemeRuntimeHelper } from '../common/theme/ThemeRuntimeHelper';
import { IconRegistry } from '../common/utils/IconRegistry';
import { Logger } from '../common/utils/Logger';
import { AppIcon } from '../components/AppIcon';
import { AppLockOverlay } from '../components/AppLockOverlay';
import { PrivacyConsentModal } from '../components/PrivacyConsentModal';
import { QuickRecordSheet } from '../components/QuickRecordSheet';
import { AppBootstrapHelper } from '../data/AppBootstrapHelper';
import { TransactionItem, TransactionType } from '../model/TransactionModel';
import { AssetsView } from '../views/AssetsView';
import { LedgerHomeView } from '../views/LedgerHomeView';
import { ProfileView } from '../views/ProfileView';
import { StatisticsView } from '../views/StatisticsView';

/**
 * 《记一笔账》主页面壳：首次启动隐私协议门控 + 4 大功能页 + 中央凸起“记一笔”快捷按钮 + 5 款桌面卡片深度跳转 + 动态主题时段巡检 + 隐私应用锁遮罩
 */
@Entry
@Component
struct Index {
  @StorageProp(AppConstants.KEY_TOP_AVOID_PX) topAvoidPx: number = 0;
  @StorageProp(AppConstants.KEY_BOTTOM_AVOID_PX) bottomAvoidPx: number = 0;
  @StorageProp(AppConstants.KEY_PRIVACY_AGREED) privacyAgreed: boolean = false;
  @StorageProp(AppConstants.KEY_PRIVACY_LOADED) privacyLoaded: boolean = false;
  @StorageProp(AppConstants.KEY_APP_LOCKED) @Watch('onAppLockedChange') isAppLocked: boolean = false;
  @StorageProp(AppConstants.KEY_QUICK_RECORD_TRIGGER) @Watch('onQuickRecordTriggerChange') quickRecordTrigger: number = 0;
  @StorageProp(AppConstants.KEY_TARGET_TAB_TRIGGER) @Watch('onTargetTabTriggerChange') targetTabTrigger: number = 0;
  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SHADOW) themePrimaryShadow: string = '#4812B896';
  @StorageProp(AppConstants.KEY_THEME_GRAD_START) themeGradStart: string = '#10B290';
  @StorageProp(AppConstants.KEY_THEME_GRAD_END) themeGradEnd: string = '#32D4C6';
  @StorageProp(AppConstants.KEY_THEME_PALETTE) themePalette: string = ThemePaletteId.EMERALD;
  @StorageProp(AppConstants.KEY_THEME_APPEARANCE) themeAppearance: string = AppearanceMode.SYSTEM;

  @State tabsIndex: number = 0;
  @State currentTabIndex: number = 0;
  @State showQuickRecordSheet: boolean = false;
  @State quickRecordInitialType: TransactionType = TransactionType.EXPENSE;
  @State quickRecordCategoryName: string = '';
  @State editingTransaction: TransactionItem | null = null;

  private tabsController: TabsController = new TabsController();
  private lastHandledTrigger: number = 0;
  private lastHandledTabTrigger: number = 0;
  private pendingWidgetQuickRecord: boolean = false;
  private pendingPresetType: TransactionType = TransactionType.EXPENSE;
  private pendingPresetCategory: string = '';
  private unlockSheetTimer: number = -1;
  private themeClockTimer: number = -1;
  private isDisposed: boolean = false;

  aboutToAppear(): void {
    this.isDisposed = false;
    if (this.targetTabTrigger > this.lastHandledTabTrigger) {
      this.handleTargetTabTrigger(true);
    }
    if (this.quickRecordTrigger > this.lastHandledTrigger) {
      this.handleQuickRecordTrigger();
    }
    this.startThemeClockWatcher();
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
    if (this.unlockSheetTimer >= 0) {
      clearTimeout(this.unlockSheetTimer);
      this.unlockSheetTimer = -1;
    }
    if (this.themeClockTimer >= 0) {
      clearInterval(this.themeClockTimer);
      this.themeClockTimer = -1;
    }
  }

  private startThemeClockWatcher(): void {
    if (this.themeClockTimer >= 0) {
      clearInterval(this.themeClockTimer);
    }
    // 每分钟检查一次系统时间，支持“随时间流转配色”与“跟随时间日浅夜深”在前台无缝自动过渡
    this.themeClockTimer = setInterval(() => {
      if (this.isDisposed) {
        return;
      }
      if (this.themePalette === ThemePaletteId.AUTO_TIME || this.themeAppearance === AppearanceMode.AUTO_TIME) {
        const hostCtx: common.Context | undefined = this.getUIContext().getHostContext();
        ThemeRuntimeHelper.refreshForCurrentTime(hostCtx);
      }
    }, 60000);
  }

  onAppLockedChange(): void {
    if (this.isAppLocked) {
      if (this.unlockSheetTimer >= 0) {
        clearTimeout(this.unlockSheetTimer);
        this.unlockSheetTimer = -1;
      }
      if (this.showQuickRecordSheet) {
        this.showQuickRecordSheet = false;
      }
      this.editingTransaction = null;
      this.quickRecordCategoryName = '';
    }
  }

  onQuickRecordTriggerChange(): void {
    if (this.quickRecordTrigger > this.lastHandledTrigger) {
      this.handleQuickRecordTrigger();
    }
  }

  onTargetTabTriggerChange(): void {
    if (this.targetTabTrigger > this.lastHandledTabTrigger) {
      this.handleTargetTabTrigger(false);
    }
  }

  private handleTargetTabTrigger(isColdStart: boolean): void {
    this.lastHandledTabTrigger = this.targetTabTrigger;
    const targetIdx: number = AppStorage.get<number>(AppConstants.KEY_TARGET_TAB_INDEX) ?? 0;
    if (targetIdx >= 0 && targetIdx <= 3) {
      if (isColdStart) {
        this.tabsIndex = targetIdx;
        this.currentTabIndex = targetIdx;
      } else {
        this.switchTab(targetIdx);
      }
    }
  }

  private handleQuickRecordTrigger(): void {
    this.lastHandledTrigger = this.quickRecordTrigger;
    const rawType: number = AppStorage.get<number>(AppConstants.KEY_QUICK_RECORD_TYPE) ?? 0;
    const presetType: TransactionType = (rawType >= 0 && rawType <= 2)
      ? rawType as TransactionType
      : TransactionType.EXPENSE;
    const presetCat: string = AppStorage.get<string>(AppConstants.KEY_QUICK_RECORD_CATEGORY) ?? '';

    if (this.isAppLocked || !this.privacyAgreed) {
      this.pendingWidgetQuickRecord = true;
      this.pendingPresetType = presetType;
      this.pendingPresetCategory = presetCat;
      return;
    }
    this.openQuickRecord(presetType, null, presetCat);
  }

  private schedulePendingQuickRecord(): void {
    if (!this.pendingWidgetQuickRecord) {
      return;
    }
    this.pendingWidgetQuickRecord = false;
    const pType: TransactionType = this.pendingPresetType;
    const pCat: string = this.pendingPresetCategory;
    if (this.unlockSheetTimer >= 0) {
      clearTimeout(this.unlockSheetTimer);
    }
    this.unlockSheetTimer = setTimeout(() => {
      this.unlockSheetTimer = -1;
      if (this.isDisposed || this.isAppLocked || !this.privacyAgreed) {
        return;
      }
      this.openQuickRecord(pType, null, pCat);
    }, 160);
  }

  private handleAcceptPrivacy(onError?: () => void): void {
    const hostCtx: common.Context | undefined = this.getUIContext().getHostContext();
    if (hostCtx === undefined) {
      this.getUIContext().getPromptAction().showToast({ message: '初始化上下文异常，请重试', duration: 2000 });
      if (onError !== undefined) {
        onError();
      }
      return;
    }
    AppBootstrapHelper.acceptPrivacyAndInit(hostCtx).then(() => {
      if (this.isDisposed) {
        return;
      }
      if (!this.isAppLocked) {
        this.schedulePendingQuickRecord();
      }
    }).catch((err: Error) => {
      Logger.error('Index', `acceptPrivacyAndInit failed: ${err.message}`);
      if (this.isDisposed) {
        return;
      }
      this.getUIContext().getPromptAction().showToast({
        message: err.message || '初始化失败，请重试',
        duration: 2200
      });
      if (onError !== undefined) {
        onError();
      }
    });
  }

  private handleDeclinePrivacy(): void {
    const ctx: common.UIAbilityContext | undefined =
      this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    if (ctx !== undefined) {
      ctx.terminateSelf().catch(() => {});
    }
  }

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

  private openQuickRecord(
    type: TransactionType,
    editing: TransactionItem | null = null,
    presetCategoryName: string = ''
  ): void {
    this.quickRecordInitialType = type;
    this.quickRecordCategoryName = presetCategoryName;
    this.editingTransaction = editing;
    this.showQuickRecordSheet = true;
  }

  @Styles
  pressedSoft() {
    .scale({ x: 0.93, y: 0.93 })
    .opacity(0.84)
  }

  @Styles
  normalSoft() {
    .scale({ x: 1, y: 1 })
    .opacity(1)
  }

  @Styles
  pressedFab() {
    .scale({ x: 0.9, y: 0.9 })
    .opacity(0.92)
  }

  private switchTab(index: number): void {
    if (this.currentTabIndex === index && this.tabsIndex === index) {
      return;
    }
    this.tabsController.changeIndex(index);
  }

  @Builder
  private buildQuickRecordSheetContent() {
    QuickRecordSheet({
      editingTransaction: this.editingTransaction,
      initialType: this.quickRecordInitialType,
      initialCategoryName: this.quickRecordCategoryName,
      onDismiss: () => {
        this.showQuickRecordSheet = false;
        this.editingTransaction = null;
        this.quickRecordCategoryName = '';
      },
      onSaved: () => {
        // 保存完成后视图通过 ledgerDataVersion 自动刷新，5 款桌面卡片通过仓库钩子自动同步
      }
    })
  }

  @Builder
  private buildTabButton(index: number, lineIcon: string, fillIcon: string, label: string) {
    Column({ space: 3 }) {
      AppIcon({
        icon: this.currentTabIndex === index ? fillIcon : lineIcon,
        iconSize: 22,
        tintColor: this.currentTabIndex === index ? this.themePrimary : $r('app.color.text_secondary')
      })
        .scale({
          x: this.currentTabIndex === index ? 1.08 : 1.0,
          y: this.currentTabIndex === index ? 1.08 : 1.0
        })
        .animation({ duration: 180, curve: Curve.FastOutSlowIn })
      Text(label)
        .fontSize(11)
        .fontColor(this.currentTabIndex === index ? this.themePrimary : $r('app.color.text_secondary'))
        .animation({ duration: 160, curve: Curve.EaseOut })
        .fontWeight(this.currentTabIndex === index ? FontWeight.Bold : FontWeight.Normal)
    }
    .layoutWeight(1)
    .height(54)
    .justifyContent(FlexAlign.Center)
    .stateStyles({
      normal: this.normalSoft,
      pressed: this.pressedSoft
    })
    .animation({ duration: 110, curve: Curve.EaseOut })
    .onClick(() => this.switchTab(index))
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
        // 主内容区（4 个业务 Tab，启用 $$ 双向绑定、TabsController.changeIndex 驱动切页动效与惰性刷新）
        Tabs({ barPosition: BarPosition.End, controller: this.tabsController, index: $$this.tabsIndex }) {
          TabContent() {
            LedgerHomeView({
              topSafeVp: this.getTopSafeVp(),
              isActiveTab: this.currentTabIndex === 0,
              onRequestQuickRecord: (type: TransactionType) => {
                this.openQuickRecord(type, null, '');
              },
              onRequestEditTransaction: (tx: TransactionItem) => {
                this.openQuickRecord(tx.transactionType, tx.clone(), '');
              }
            })
          }

          TabContent() {
            StatisticsView({
              topSafeVp: this.getTopSafeVp(),
              isActiveTab: this.currentTabIndex === 1,
              onRequestEditTransaction: (tx: TransactionItem) => {
                this.openQuickRecord(tx.transactionType, tx.clone(), '');
              }
            })
          }

          TabContent() {
            AssetsView({
              topSafeVp: this.getTopSafeVp(),
              isActiveTab: this.currentTabIndex === 2,
              onRequestTransfer: () => {
                this.openQuickRecord(TransactionType.TRANSFER, null, '');
              },
              onRequestRecord: () => {
                this.openQuickRecord(TransactionType.EXPENSE, null, '');
              },
              onRequestEditTransaction: (tx: TransactionItem) => {
                this.openQuickRecord(tx.transactionType, tx.clone(), '');
              }
            })
          }

          TabContent() {
            ProfileView({
              topSafeVp: this.getTopSafeVp(),
              isActiveTab: this.currentTabIndex === 3
            })
          }
        }
        .barHeight(0)
        .scrollable(false)
        .animationDuration(220)
        .onAnimationStart((_index: number, targetIndex: number) => {
          this.currentTabIndex = targetIndex;
        })
        .onChange((index: number) => {
          this.tabsIndex = index;
          this.currentTabIndex = index;
        })
        .layoutWeight(1)
        .width('100%')

        // 自定义底部导航栏 + 中央快捷记账按钮
        Column() {
          Divider().color($r('app.color.divider')).strokeWidth(0.5)

          Row() {
            this.buildTabButton(0, IconRegistry.TAB_LEDGER_LINE, IconRegistry.TAB_LEDGER_FILL, '明细')
            this.buildTabButton(1, IconRegistry.TAB_STATS_LINE, IconRegistry.TAB_STATS_FILL, '统计')

            // 中央快捷“+ 记一笔”按钮（呼应方案 D 明快薄荷渐变质感，随主题色与时段动态变色）
            Column() {
              Stack({ alignContent: Alignment.Center }) {
                Column()
                  .width(48)
                  .height(48)
                  .borderRadius(24)
                  .linearGradient({
                    direction: GradientDirection.RightBottom,
                    colors: [[this.themeGradStart, 0.0], [this.themeGradEnd, 1.0]]
                  })
                  .border({ width: 2, color: '#48FFFFFF' })
                  .shadow({ radius: 14, color: this.themePrimaryShadow, offsetX: 0, offsetY: 4 })
                AppIcon({
                  icon: IconRegistry.UI_ADD,
                  iconSize: 26,
                  tintColor: Color.White
                })
              }
              .stateStyles({
                normal: this.normalSoft,
                pressed: this.pressedFab
              })
              .animation({ duration: 110, curve: Curve.EaseOut })
              .onClick(() => {
                this.openQuickRecord(TransactionType.EXPENSE, null, '');
              })
            }
            .width(64)
            .height(54)
            .justifyContent(FlexAlign.Center)

            this.buildTabButton(2, IconRegistry.TAB_ASSETS_LINE, IconRegistry.TAB_ASSETS_FILL, '资产')
            this.buildTabButton(3, IconRegistry.TAB_PROFILE_LINE, IconRegistry.TAB_PROFILE_FILL, '我的')
          }
          .width('100%')
          .padding({ left: 6, right: 6, bottom: this.getBottomSafeVp() })
        }
        .width('100%')
        .backgroundColor($r('app.color.bg_tabbar'))
        .zIndex(20)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_page'))
      .zIndex(1)
      .bindSheet($$this.showQuickRecordSheet, this.buildQuickRecordSheetContent(), {
        height: SheetSize.LARGE,
        showClose: false,
        dragBar: false,
        backgroundColor: $r('app.color.bg_card'),
        onDisappear: () => {
          if (!this.showQuickRecordSheet) {
            this.editingTransaction = null;
            this.quickRecordCategoryName = '';
          }
        }
      })

      if (this.isAppLocked && this.privacyAgreed) {
        AppLockOverlay({
          onUnlocked: () => {
            this.schedulePendingQuickRecord();
          }
        })
          .zIndex(999)
      }

      if (this.privacyLoaded && !this.privacyAgreed) {
        PrivacyConsentModal({
          onAgree: (onError?: () => void) => {
            this.handleAcceptPrivacy(onError);
          },
          onDecline: () => {
            this.handleDeclinePrivacy();
          }
        })
          .zIndex(1000)
      }
    }
    .width('100%')
    .height('100%')
  }
}
