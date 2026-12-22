import { common } from '@kit.AbilityKit';
import { AppConstants } from '../common/constants/AppConstants';
import { FormSyncManager } from '../common/utils/FormSyncManager';
import { Logger } from '../common/utils/Logger';
import { LedgerRepository } from './LedgerRepository';
import { PreferencesManager } from './PreferencesManager';
import { PreviewDataSeeder } from './PreviewDataSeeder';
import { RdbHelper } from './RdbHelper';
import { UpgradeGuardResult, UpgradeSafetyHelper } from './UpgradeSafetyHelper';

/**
 * 合规启动引导管理器：
 * 严格保证用户同意《隐私政策与用户协议》后才初始化本地业务数据库、升级数据保护快照、周期记账任务与桌面卡片同步
 */
export class AppBootstrapHelper {
  private static initInFlight: Promise<void> | null = null;

  public static async ensureBusinessStorageReady(context: common.Context): Promise<void> {
    if (AppBootstrapHelper.initInFlight !== null) {
      return AppBootstrapHelper.initInFlight;
    }
    const task: Promise<void> = AppBootstrapHelper.runInit(context);
    AppBootstrapHelper.initInFlight = task;
    try {
      await task;
    } finally {
      AppBootstrapHelper.initInFlight = null;
    }
  }

  private static async runInit(context: common.Context): Promise<void> {
    await RdbHelper.getInstance().init(context);
    const guard: UpgradeGuardResult = await UpgradeSafetyHelper.runPreUpgradeGuard(context);
    // [PREVIEW_ONLY_DATA] 仅开发预览期对全新空白安装自动生成随机样本，绝不干扰升级或已有数据的账本；正式打包上架前删除此行及 PreviewDataSeeder.ets
    await PreviewDataSeeder.seedOnStartupIfSparse(guard.isAppUpgrade || guard.hasExistingUserData);
    LedgerRepository.getInstance().setOnDataChangedHook(() => {
      FormSyncManager.syncAllWidgets();
    });
    await LedgerRepository.getInstance().processDueRecurringRules(Date.now());
    const curVersion: number = AppStorage.get<number>(AppConstants.KEY_DATA_VERSION) ?? 0;
    AppStorage.setOrCreate<number>(AppConstants.KEY_DATA_VERSION, curVersion + 1);
    await FormSyncManager.syncAllWidgets();
    Logger.info('AppBootstrapHelper', 'Business storage initialized after privacy consent');
  }

  public static async acceptPrivacyAndInit(context: common.Context): Promise<void> {
    await PreferencesManager.getInstance().init(context);
    await PreferencesManager.getInstance().setPrivacyAgreed(true);
    await AppBootstrapHelper.ensureBusinessStorageReady(context);
  }

  public static async withdrawPrivacyConsent(): Promise<void> {
    await PreferencesManager.getInstance().setPrivacyAgreed(false);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_APP_LOCKED, false);
    Logger.info('AppBootstrapHelper', 'User withdrew privacy consent');
  }
}
