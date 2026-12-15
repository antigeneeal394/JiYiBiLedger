import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { AppConstants } from '../common/constants/AppConstants';
import { Logger } from '../common/utils/Logger';
import { PreferencesManager } from '../data/PreferencesManager';
import { RdbHelper } from '../data/RdbHelper';

/**
 * 《记一笔账》主入口 UIAbility
 * 负责初始化本地 RDB 与 Preferences、适配深浅色模式及全屏沉浸式安全区
 */
export default class EntryAbility extends UIAbility {
  public onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn('EntryAbility', `setColorMode skipped: ${error.message}`);
    }
    AppStorage.setOrCreate<number>(AppConstants.KEY_DATA_VERSION, 0);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_DB_READY, false);
    AppStorage.setOrCreate<number>(AppConstants.KEY_TOP_AVOID_PX, 0);
    AppStorage.setOrCreate<number>(AppConstants.KEY_BOTTOM_AVOID_PX, 0);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_HIDE_AMOUNT, false);
    AppStorage.setOrCreate<string>(AppConstants.KEY_CURRENCY_SYMBOL, AppConstants.DEFAULT_CURRENCY_SYMBOL);
    Logger.info('EntryAbility', `onCreate want=${want.abilityName ?? ''} reason=${launchParam.launchReason}`);
  }

  public onDestroy(): void {
    Logger.info('EntryAbility', 'onDestroy');
  }

  public onWindowStageCreate(windowStage: window.WindowStage): void {
    Logger.info('EntryAbility', 'onWindowStageCreate');

    this.initStorageAsync();

    windowStage.getMainWindow((err: BusinessError, mainWindow: window.Window) => {
      if (err.code) {
        Logger.error('EntryAbility', `getMainWindow failed: code=${err.code}, msg=${err.message}`);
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
    Logger.info('EntryAbility', 'onWindowStageDestroy');
  }

  public onForeground(): void {
    Logger.info('EntryAbility', 'onForeground');
  }

  public onBackground(): void {
    Logger.info('EntryAbility', 'onBackground');
  }

  private initStorageAsync(): void {
    PreferencesManager.getInstance()
      .init(this.context)
      .then(() => RdbHelper.getInstance().init(this.context))
      .then(() => {
        const curVersion: number = AppStorage.get<number>(AppConstants.KEY_DATA_VERSION) ?? 0;
        AppStorage.setOrCreate<number>(AppConstants.KEY_DATA_VERSION, curVersion + 1);
      })
      .catch((err: Error) => {
        Logger.error('EntryAbility', `Storage init error: ${err.message}`);
      });
  }

  private configureImmersiveWindow(mainWindow: window.Window): void {
    mainWindow.setWindowLayoutFullScreen(true).then(() => {
      const topAvoid: window.AvoidArea = mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const bottomAvoid: window.AvoidArea =
        mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      AppStorage.setOrCreate<number>(AppConstants.KEY_TOP_AVOID_PX, topAvoid.topRect.height);
      AppStorage.setOrCreate<number>(AppConstants.KEY_BOTTOM_AVOID_PX, bottomAvoid.bottomRect.height);

      mainWindow.on('avoidAreaChange', (data: window.AvoidAreaOptions) => {
        if (data.type === window.AvoidAreaType.TYPE_SYSTEM) {
          AppStorage.setOrCreate<number>(AppConstants.KEY_TOP_AVOID_PX, data.area.topRect.height);
        } else if (data.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR) {
          AppStorage.setOrCreate<number>(AppConstants.KEY_BOTTOM_AVOID_PX, data.area.bottomRect.height);
        }
      });
    }).catch((err: BusinessError) => {
      Logger.warn('EntryAbility', `setWindowLayoutFullScreen failed: ${err.message}`);
    });
  }
}
