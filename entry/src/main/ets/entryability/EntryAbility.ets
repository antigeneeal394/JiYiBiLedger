import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { AppConstants } from '../common/constants/AppConstants';
import { AppearanceMode, ThemeManager, ThemePaletteId } from '../common/theme/ThemeManager';
import { ThemeRuntimeHelper } from '../common/theme/ThemeRuntimeHelper';
import { AppUpdateHelper } from '../common/utils/AppUpdateHelper';
import { FormSyncManager } from '../common/utils/FormSyncManager';
import { Logger } from '../common/utils/Logger';
import { AppBootstrapHelper } from '../data/AppBootstrapHelper';
import { LedgerRepository } from '../data/LedgerRepository';
import { PreferencesManager } from '../data/PreferencesManager';
import { RdbHelper } from '../data/RdbHelper';

interface CardRouterPayload {
  targetAction?: string;
  presetType?: number;
  presetCategoryName?: string;
  tabIndex?: number;
  targetDateKey?: string;
}

const APP_LOCK_GRACE_MS: number = 10000; // 10 秒后台宽限期，避免切回系统弹窗误锁

/**
 * 《记一笔账》主入口 UIAbility
 * 负责隐私合规门控冷启动、初始化本地 RDB 与 Preferences、动态主题配色与系统深浅色联动、周期账单自动入账、5 款桌面卡片深度路由、隐私锁生命周期与全屏安全区适配
 */
export default class EntryAbility extends UIAbility {
  private lastBackgroundAt: number = 0;
  private isWindowStageDestroyed: boolean = false;
  private mainWindow: window.Window | null = null;
  private avoidAreaListener: ((data: window.AvoidAreaOptions) => void) | null = null;

  public onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    const initialSystemDark: boolean =
      this.context.config !== undefined &&
      this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;

    AppStorage.setOrCreate<number>(AppConstants.KEY_DATA_VERSION, 0);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_DB_READY, false);
    AppStorage.setOrCreate<number>(AppConstants.KEY_TOP_AVOID_PX, 0);
    AppStorage.setOrCreate<number>(AppConstants.KEY_BOTTOM_AVOID_PX, 0);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_HIDE_AMOUNT, false);
    AppStorage.setOrCreate<string>(AppConstants.KEY_CURRENCY_SYMBOL, AppConstants.DEFAULT_CURRENCY_SYMBOL);
    AppStorage.setOrCreate<number>(AppConstants.KEY_LAST_BACKUP_AT, 0);
    AppStorage.setOrCreate<number>(AppConstants.KEY_UPGRADE_BACKUP_AT, 0);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_APP_LOCK_ENABLED, false);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_APP_LOCKED, false);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_SUPPRESS_NEXT_LOCK, false);
    AppStorage.setOrCreate<number>(AppConstants.KEY_SUPPRESS_NEXT_LOCK_UNTIL, 0);
    AppStorage.setOrCreate<number>(AppConstants.KEY_QUICK_RECORD_TRIGGER, 0);
    AppStorage.setOrCreate<number>(AppConstants.KEY_QUICK_RECORD_TYPE, 0);
    AppStorage.setOrCreate<string>(AppConstants.KEY_QUICK_RECORD_CATEGORY, '');
    AppStorage.setOrCreate<number>(AppConstants.KEY_TARGET_TAB_TRIGGER, 0);
    AppStorage.setOrCreate<number>(AppConstants.KEY_TARGET_TAB_INDEX, 0);
    AppStorage.setOrCreate<number>(AppConstants.KEY_OPEN_CALENDAR_TRIGGER, 0);
    AppStorage.setOrCreate<string>(AppConstants.KEY_OPEN_CALENDAR_DATE, '');
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_PRIVACY_AGREED, false);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_PRIVACY_LOADED, false);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_SYSTEM_IS_DARK, initialSystemDark);
    ThemeRuntimeHelper.initDefaultColorModeIfUnset(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    ThemeManager.publishToAppStorage(
      ThemeManager.resolve(ThemePaletteId.EMERALD, AppearanceMode.SYSTEM, initialSystemDark)
    );

    this.handleCardRouterWant(want);
    Logger.info('EntryAbility', `onCreate want=${want.abilityName ?? ''} reason=${launchParam.launchReason}`);
  }

  public onConfigurationUpdate(newConfig: Configuration): void {
    if (newConfig.colorMode !== undefined &&
      newConfig.colorMode !== ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET) {
      const isDark: boolean = newConfig.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
      const prevSystemDark: boolean | undefined = AppStorage.get<boolean>(AppConstants.KEY_SYSTEM_IS_DARK);
      AppStorage.setOrCreate<boolean>(AppConstants.KEY_SYSTEM_IS_DARK, isDark);
      const currentMode: string = AppStorage.get<string>(AppConstants.KEY_THEME_APPEARANCE) ?? AppearanceMode.SYSTEM;
      if (currentMode === AppearanceMode.SYSTEM) {
        const prevEffectiveDark: boolean | undefined = AppStorage.get<boolean>(AppConstants.KEY_THEME_IS_DARK);
        if (prevSystemDark === isDark && prevEffectiveDark === isDark) {
          return;
        }
        ThemeRuntimeHelper.onSystemColorModeChanged(this.context, isDark);
        if (!ThemeRuntimeHelper.isUpdatingSystemColorMode() && RdbHelper.getInstance().isReady()) {
          FormSyncManager.syncAllWidgets();
        }
      }
    }
  }

  public onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    Logger.info('EntryAbility', `onNewWant reason=${launchParam.launchReason}`);
    this.handleCardRouterWant(want);
  }

  public onDestroy(): void {
    this.isWindowStageDestroyed = true;
    LedgerRepository.getInstance().setOnDataChangedHook(null);
    if (RdbHelper.getInstance().isReady()) {
      RdbHelper.getInstance().checkpointSafely(true).catch(() => {});
    }
    PreferencesManager.getInstance().flushSafely().catch(() => {});
    Logger.info('EntryAbility', 'onDestroy');
  }

  public onWindowStageCreate(windowStage: window.WindowStage): void {
    Logger.info('EntryAbility', 'onWindowStageCreate');
    this.isWindowStageDestroyed = false;

    this.initStorageAsync();

    windowStage.getMainWindow((err: BusinessError, mainWindow: window.Window) => {
      if (err.code) {
        Logger.error('EntryAbility', `getMainWindow failed: code=${err.code}, msg=${err.message}`);
        return;
      }
      if (this.isWindowStageDestroyed) {
        return;
      }
      this.configureImmersiveWindow(mainWindow);
    });

    windowStage.loadContent('pages/Index', (err: BusinessError) => {
      if (err.code) {
        Logger.error('EntryAbility', `loadContent failed: code=${err.code}, msg=${err.message}`);
        return;
      }
      Logger.info('EntryAbility', 'Loaded pages/Index successfully');
    });
  }

  public onWindowStageDestroy(): void {
    this.isWindowStageDestroyed = true;
    if (this.mainWindow !== null && this.avoidAreaListener !== null) {
      try {
        this.mainWindow.off('avoidAreaChange', this.avoidAreaListener);
      } catch (err) {
        const error: BusinessError = err as BusinessError;
        Logger.warn('EntryAbility', `off(avoidAreaChange) skipped: ${error.message}`);
      }
    }
    this.avoidAreaListener = null;
    this.mainWindow = null;
    Logger.info('EntryAbility', 'onWindowStageDestroy');
  }

  public onForeground(): void {
    Logger.info('EntryAbility', 'onForeground');
    const activeAppearance: string = AppStorage.get<string>(AppConstants.KEY_THEME_APPEARANCE) ?? AppearanceMode.SYSTEM;
    if (activeAppearance === AppearanceMode.SYSTEM &&
      this.context.config !== undefined &&
      this.context.config.colorMode !== ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET) {
      const liveSystemDark: boolean =
        this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
      if (AppStorage.get<boolean>(AppConstants.KEY_SYSTEM_IS_DARK) !== liveSystemDark) {
        AppStorage.setOrCreate<boolean>(AppConstants.KEY_SYSTEM_IS_DARK, liveSystemDark);
      }
    }
    ThemeRuntimeHelper.refreshForCurrentTime(this.context);

    const privacyAgreed: boolean = AppStorage.get<boolean>(AppConstants.KEY_PRIVACY_AGREED) ?? false;
    if (!privacyAgreed) {
      this.lastBackgroundAt = 0;
      return;
    }

    const nowMs: number = Date.now();
    const suppressActive: boolean = AppUpdateHelper.consumeSuppressNextLock(nowMs);

    const bgAt: number = this.lastBackgroundAt;
    this.lastBackgroundAt = 0;
    if (!suppressActive) {
      const lockEnabled: boolean = AppStorage.get<boolean>(AppConstants.KEY_APP_LOCK_ENABLED) ?? false;
      const elapsed: number = bgAt > 0 ? nowMs - bgAt : 0;
      // 超过宽限期或检测到系统时钟回拨（elapsed < 0）均重新锁定以防绕过
      if (lockEnabled && (elapsed >= APP_LOCK_GRACE_MS || elapsed < 0)) {
        AppStorage.setOrCreate<boolean>(AppConstants.KEY_APP_LOCKED, true);
      }
    }

    if (RdbHelper.getInstance().isReady()) {
      LedgerRepository.getInstance()
        .processDueRecurringRules(nowMs)
        .then(() => FormSyncManager.syncAllWidgets())
        .catch((err: Error) => {
          Logger.warn('EntryAbility', `Foreground recurring sync skipped: ${err.message}`);
        });
    }
  }

  public onBackground(): void {
    this.lastBackgroundAt = Date.now();
    if (RdbHelper.getInstance().isReady()) {
      RdbHelper.getInstance().checkpointSafely(false).catch(() => {});
    }
    PreferencesManager.getInstance().flushSafely().catch(() => {});
    Logger.info('EntryAbility', 'onBackground');
  }

  private handleCardRouterWant(want: Want): void {
    if (want.parameters === undefined) {
      return;
    }
    const rawParams: Object | undefined = want.parameters['params'];
    if (typeof rawParams !== 'string' || rawParams.trim().length === 0) {
      return;
    }
    try {
      const payload: CardRouterPayload = JSON.parse(rawParams) as CardRouterPayload;
      if (payload === null || typeof payload !== 'object') {
        return;
      }
      if (payload.targetAction === 'quick_record') {
        const rawType: number = typeof payload.presetType === 'number' && Number.isFinite(payload.presetType)
          ? Math.floor(payload.presetType)
          : 0;
        const pType: number = Math.max(0, Math.min(2, rawType));
        const pCat: string = typeof payload.presetCategoryName === 'string'
          ? payload.presetCategoryName.trim().slice(0, 32)
          : '';
        AppStorage.setOrCreate<number>(AppConstants.KEY_QUICK_RECORD_TYPE, pType);
        AppStorage.setOrCreate<string>(AppConstants.KEY_QUICK_RECORD_CATEGORY, pCat);
        const current: number = AppStorage.get<number>(AppConstants.KEY_QUICK_RECORD_TRIGGER) ?? 0;
        AppStorage.setOrCreate<number>(AppConstants.KEY_QUICK_RECORD_TRIGGER, current + 1);
      } else if (payload.targetAction === 'home') {
        AppStorage.setOrCreate<number>(AppConstants.KEY_TARGET_TAB_INDEX, 0);
        const curTabTrig: number = AppStorage.get<number>(AppConstants.KEY_TARGET_TAB_TRIGGER) ?? 0;
        AppStorage.setOrCreate<number>(AppConstants.KEY_TARGET_TAB_TRIGGER, curTabTrig + 1);
      } else if (payload.targetAction === 'open_tab' && typeof payload.tabIndex === 'number' && Number.isFinite(payload.tabIndex)) {
        const safeTab: number = Math.max(0, Math.min(3, Math.floor(payload.tabIndex)));
        AppStorage.setOrCreate<number>(AppConstants.KEY_TARGET_TAB_INDEX, safeTab);
        const curTabTrig: number = AppStorage.get<number>(AppConstants.KEY_TARGET_TAB_TRIGGER) ?? 0;
        AppStorage.setOrCreate<number>(AppConstants.KEY_TARGET_TAB_TRIGGER, curTabTrig + 1);
      } else if (payload.targetAction === 'open_calendar') {
        const rawDate: string = typeof payload.targetDateKey === 'string' ? payload.targetDateKey.trim() : '';
        const dateKey: string = /^\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$/.test(rawDate) ? rawDate : '';
        AppStorage.setOrCreate<number>(AppConstants.KEY_TARGET_TAB_INDEX, 0);
        const curTabTrig: number = AppStorage.get<number>(AppConstants.KEY_TARGET_TAB_TRIGGER) ?? 0;
        AppStorage.setOrCreate<number>(AppConstants.KEY_TARGET_TAB_TRIGGER, curTabTrig + 1);
        AppStorage.setOrCreate<string>(AppConstants.KEY_OPEN_CALENDAR_DATE, dateKey);
        const curCalTrig: number = AppStorage.get<number>(AppConstants.KEY_OPEN_CALENDAR_TRIGGER) ?? 0;
        AppStorage.setOrCreate<number>(AppConstants.KEY_OPEN_CALENDAR_TRIGGER, curCalTrig + 1);
      }
    } catch (_err) {
      // 忽略非 JSON 路由参数
    }
  }

  private initStorageAsync(): void {
    PreferencesManager.getInstance()
      .init(this.context)
      .then(async () => {
        const privacyAgreed: boolean = await PreferencesManager.getInstance().getPrivacyAgreed();
        if (!privacyAgreed) {
          Logger.info('EntryAbility', 'Waiting for user privacy policy consent before initializing RDB');
          return;
        }
        await AppBootstrapHelper.ensureBusinessStorageReady(this.context);
      })
      .catch((err: Error) => {
        Logger.error('EntryAbility', `Storage init error: ${err.message}`);
      });
  }

  private configureImmersiveWindow(mainWindow: window.Window): void {
    this.mainWindow = mainWindow;
    mainWindow.setWindowLayoutFullScreen(true).then(() => {
      if (this.isWindowStageDestroyed || this.mainWindow !== mainWindow) {
        return;
      }
      try {
        const topAvoid: window.AvoidArea = mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
        const bottomAvoid: window.AvoidArea =
          mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
        AppStorage.setOrCreate<number>(AppConstants.KEY_TOP_AVOID_PX, topAvoid.topRect.height);
        AppStorage.setOrCreate<number>(AppConstants.KEY_BOTTOM_AVOID_PX, bottomAvoid.bottomRect.height);

        const listener: (data: window.AvoidAreaOptions) => void = (data: window.AvoidAreaOptions) => {
          if (data.type === window.AvoidAreaType.TYPE_SYSTEM) {
            AppStorage.setOrCreate<number>(AppConstants.KEY_TOP_AVOID_PX, data.area.topRect.height);
          } else if (data.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR) {
            AppStorage.setOrCreate<number>(AppConstants.KEY_BOTTOM_AVOID_PX, data.area.bottomRect.height);
          }
        };
        if (this.avoidAreaListener !== null) {
          try {
            mainWindow.off('avoidAreaChange', this.avoidAreaListener);
          } catch (_err) {
            // 忽略旧监听清理异常
          }
        }
        this.avoidAreaListener = listener;
        mainWindow.on('avoidAreaChange', listener);
      } catch (err) {
        const error: BusinessError = err as BusinessError;
        Logger.warn('EntryAbility', `configureImmersiveWindow avoidArea skipped: ${error.message}`);
      }
    }).catch((err: BusinessError) => {
      Logger.warn('EntryAbility', `setWindowLayoutFullScreen failed: ${err.message}`);
    });
  }
}
