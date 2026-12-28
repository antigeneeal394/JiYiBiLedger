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
  private static initialized: boolean = false;
  private static consentEpoch: number = 0;

  public static async ensureBusinessStorageReady(context: common.Context): Promise<void> {
    if (AppBootstrapHelper.initialized) {
      return;
    }
    if (AppBootstrapHelper.initInFlight !== null) {
      return AppBootstrapHelper.initInFlight;
    }
    const startEpoch: number = AppBootstrapHelper.consentEpoch;
    const task: Promise<void> = AppBootstrapHelper.runInit(context, startEpoch);
    AppBootstrapHelper.initInFlight = task;
    try {
      await task;
    } finally {
      AppBootstrapHelper.initInFlight = null;
    }
  }

  private static async runInit(context: common.Context, startEpoch: number): Promise<void> {
    const agreed: boolean = await PreferencesManager.getInstance().getPrivacyAgreed();
    if (!agreed || startEpoch !== AppBootstrapHelper.consentEpoch) {
      Logger.info('AppBootstrapHelper', 'Skipped business init: privacy consent not active');
      return;
    }
    await RdbHelper.getInstance().init(context);
    if (startEpoch !== AppBootstrapHelper.consentEpoch) {
      return;
    }
    const guard: UpgradeGuardResult = await UpgradeSafetyHelper.runPreUpgradeGuard(context);
    if (startEpoch !== AppBootstrapHelper.consentEpoch) {
      return;
    }
    // [PREVIEW_ONLY_DATA] 仅测试预览期对全新空白安装自动注入随机样本，绝不干扰升级或已有数据的账本；正式上架前删除此调用及 PreviewDataSeeder.ets
    await PreviewDataSeeder.seedOnStartupIfSparse(guard.isAppUpgrade || guard.hasExistingUserData);
    if (startEpoch !== AppBootstrapHelper.consentEpoch) {
      return;
    }
    LedgerRepository.getInstance().setOnDataChangedHook(() => {
      FormSyncManager.syncAllWidgets().catch(() => {});
    });
    await LedgerRepository.getInstance().processDueRecurringRules(Date.now());
    if (startEpoch !== AppBootstrapHelper.consentEpoch) {
      LedgerRepository.getInstance().setOnDataChangedHook(null);
      return;
    }
    const curVersion: number = AppStorage.get<number>(AppConstants.KEY_DATA_VERSION) ?? 0;
    AppStorage.setOrCreate<number>(AppConstants.KEY_DATA_VERSION, curVersion + 1);
    AppBootstrapHelper.initialized = true;
    await FormSyncManager.syncAllWidgets();
    Logger.info('AppBootstrapHelper', 'Business storage initialized after privacy consent');
  }

  public static async acceptPrivacyAndInit(context: common.Context): Promise<void> {
    await PreferencesManager.getInstance().init(context);
    if (!PreferencesManager.getInstance().isReady()) {
      throw new Error('偏好设置初始化失败，未能保存隐私政策同意状态');
    }
    AppBootstrapHelper.consentEpoch += 1;
    await PreferencesManager.getInstance().setPrivacyAgreed(true);
    await AppBootstrapHelper.ensureBusinessStorageReady(context);
  }

  public static async withdrawPrivacyConsent(): Promise<void> {
    AppBootstrapHelper.consentEpoch += 1;
    AppBootstrapHelper.initialized = false;
    LedgerRepository.getInstance().setOnDataChangedHook(null);
    await PreferencesManager.getInstance().setPrivacyAgreed(false);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_APP_LOCKED, false);
    Logger.info('AppBootstrapHelper', 'User withdrew privacy consent');
  }
}
