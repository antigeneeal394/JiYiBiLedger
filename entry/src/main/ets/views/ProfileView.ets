import { common } from '@kit.AbilityKit';
import { AppConstants } from '../common/constants/AppConstants';
import { AppearanceMode, ThemeManager, ThemePaletteId } from '../common/theme/ThemeManager';
import { BackupFileService } from '../common/utils/BackupFileService';
import { BackupSnapshot, BackupUtils } from '../common/utils/BackupUtils';
import { BiometricAuthHelper } from '../common/utils/BiometricAuthHelper';
import { CsvFileExporter } from '../common/utils/CsvFileExporter';
import { DateUtils } from '../common/utils/DateUtils';
import { FormSyncManager } from '../common/utils/FormSyncManager';
import { IconRegistry } from '../common/utils/IconRegistry';
import { AppIcon } from '../components/AppIcon';
import { AppUpdateModal } from '../components/AppUpdateModal';
import { BudgetEditSheet } from '../components/BudgetEditSheet';
import { CategoryManageSheet } from '../components/CategoryManageSheet';
import { CloudBackupGuideModal } from '../components/CloudBackupGuideModal';
import {
  CurrencyOptionMeta,
  CurrencyPickerModal,
  getCurrencyDisplayText
} from '../components/CurrencyPickerModal';
import { FeedbackSheet } from '../components/FeedbackSheet';
import {
  PRIVACY_TAB_ABOUT,
  PRIVACY_TAB_POLICY,
  PrivacyPolicySheet
} from '../components/PrivacyPolicySheet';
import { ProfileMenuRow } from '../components/ProfileMenuRow';
import { RecurringManageSheet } from '../components/RecurringManageSheet';
import { ThemeSettingsSheet } from '../components/ThemeSettingsSheet';
import { LedgerRepository } from '../data/LedgerRepository';
import { PreferencesManager } from '../data/PreferencesManager';
import { PreviewDataSeeder, PreviewSeedSummary } from '../data/PreviewDataSeeder';
import { RdbHelper } from '../data/RdbHelper';
import { UpgradeSafetyHelper } from '../data/UpgradeSafetyHelper';
import { CsvImportResult, RecurringRuleItem } from '../model/RecurringModel';
import { LedgerOverview } from '../model/StatisticsModel';

/**
 * 我的页：账本概览、主题配色与深浅外观设置、预算/分类/周期账单管理、币种与汇率、生物识别应用锁、华为云备份与多端同步、JSON/CSV 备份导出、检查更新、问题反馈与隐私合规
 */
@Component
export struct ProfileView {
  @Prop topSafeVp: number = 0;
  @Prop @Watch('onActiveTabChange') isActiveTab: boolean = false;

  @StorageProp(AppConstants.KEY_DATA_VERSION) @Watch('onDataVersionChange') dataVersion: number = 0;
  @StorageProp(AppConstants.KEY_APP_LOCKED) @Watch('onAppLockedChange') isAppLocked: boolean = false;
  @StorageProp(AppConstants.KEY_HIDE_AMOUNT) hideAmount: boolean = false;
  @StorageProp(AppConstants.KEY_CURRENCY_SYMBOL) currencySymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;
  @StorageProp(AppConstants.KEY_LAST_BACKUP_AT) lastBackupAt: number = 0;
  @StorageProp(AppConstants.KEY_UPGRADE_BACKUP_AT) lastUpgradeBackupAt: number = 0;
  @StorageProp(AppConstants.KEY_APP_LOCK_ENABLED) @Watch('onAppLockStorageChange') appLockEnabled: boolean = false;
  @StorageProp(AppConstants.KEY_THEME_PALETTE) themePalette: string = ThemePaletteId.EMERALD;
  @StorageProp(AppConstants.KEY_THEME_APPEARANCE) themeAppearance: string = AppearanceMode.SYSTEM;
  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SHADOW) themePrimaryShadow: string = '#4812B896';
  @StorageProp(AppConstants.KEY_THEME_GRAD_START) themeGradStart: string = '#10B290';
  @StorageProp(AppConstants.KEY_THEME_GRAD_MID) themeGradMid: string = '#1AC4A4';
  @StorageProp(AppConstants.KEY_THEME_GRAD_END) themeGradEnd: string = '#32D4C6';
  @StorageProp(AppConstants.KEY_THEME_TIME_SLOT_LABEL) timeSlotLabel: string = '晴昼';
  @StorageProp(AppConstants.KEY_THEME_TIME_SLOT_ICON) timeSlotIcon: string = IconRegistry.UI_SUN;

  @State overview: LedgerOverview = new LedgerOverview();
  @State recurringCount: number = 0;
  @State showBudgetSheet: boolean = false;
  @State showCategorySheet: boolean = false;
  @State showRecurringSheet: boolean = false;
  @State showThemeSheet: boolean = false;
  @State showPrivacySheet: boolean = false;
  @State showFeedbackSheet: boolean = false;
  @State showCurrencyModal: boolean = false;
  @State showUpdateModal: boolean = false;
  @State showCloudBackupModal: boolean = false;
  @State privacyInitialTab: number = PRIVACY_TAB_POLICY;
  @State isBusy: boolean = false;
  @State lockSwitchOn: boolean = false;
  @State isTogglingLock: boolean = false;

  private repo: LedgerRepository = LedgerRepository.getInstance();
  private hasLoadedOnce: boolean = false;
  private isDirty: boolean = true;
  private loadSeq: number = 0;
  private lockRevertTimer: number = -1;
  private clearConfirmTimer: number = -1;
  private isTogglingHideAmount: boolean = false;
  private isDisposed: boolean = false;

  aboutToAppear(): void {
    this.isDisposed = false;
    this.lockSwitchOn = this.appLockEnabled;
    if (this.isActiveTab) {
      this.reloadOverview();
    }
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
    if (this.lockRevertTimer >= 0) {
      clearTimeout(this.lockRevertTimer);
      this.lockRevertTimer = -1;
    }
    if (this.clearConfirmTimer >= 0) {
      clearTimeout(this.clearConfirmTimer);
      this.clearConfirmTimer = -1;
    }
  }

  private closeAllOverlays(): void {
    if (this.clearConfirmTimer >= 0) {
      clearTimeout(this.clearConfirmTimer);
      this.clearConfirmTimer = -1;
    }
    this.showBudgetSheet = false;
    this.showCategorySheet = false;
    this.showRecurringSheet = false;
    this.showThemeSheet = false;
    this.showPrivacySheet = false;
    this.showFeedbackSheet = false;
    this.showCurrencyModal = false;
    this.showUpdateModal = false;
    this.showCloudBackupModal = false;
  }

  onAppLockedChange(): void {
    if (this.isAppLocked) {
      if (this.lockRevertTimer >= 0) {
        clearTimeout(this.lockRevertTimer);
        this.lockRevertTimer = -1;
      }
      this.closeAllOverlays();
    }
  }

  onActiveTabChange(): void {
    if (!this.isActiveTab) {
      this.closeAllOverlays();
    }
    if (this.isActiveTab && (this.isDirty || !this.hasLoadedOnce)) {
      this.reloadOverview();
    }
  }

  onDataVersionChange(): void {
    if (this.isActiveTab) {
      this.reloadOverview();
    } else {
      this.isDirty = true;
    }
  }

  onAppLockStorageChange(): void {
    this.lockSwitchOn = this.appLockEnabled;
  }

  private async reloadOverview(): Promise<void> {
    if (!RdbHelper.getInstance().isReady()) {
      return;
    }
    const seq: number = ++this.loadSeq;
    try {
      const nextOverview: LedgerOverview = await this.repo.getLedgerOverview();
      const rules: RecurringRuleItem[] = await this.repo.getRecurringRules();
      if (seq !== this.loadSeq || this.isDisposed) {
        return;
      }
      this.isDirty = false;
      this.hasLoadedOnce = true;
      this.overview = nextOverview;
      this.recurringCount = rules.length;
    } catch (_err) {
      if (seq === this.loadSeq && !this.isDisposed) {
        this.isDirty = true;
      }
    }
  }

  private selectCurrencyOption(option: CurrencyOptionMeta): void {
    this.showCurrencyModal = false;
    if (this.isBusy || option.symbol === this.currencySymbol) {
      return;
    }
    this.isBusy = true;
    PreferencesManager.getInstance().setCurrencySymbol(option.symbol).then(() => {
      FormSyncManager.syncAllWidgets();
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: `默认货币已切换为 ${option.name}（${option.symbol}）`,
          duration: 1500
        });
      }
    }).catch((err: Error) => {
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: err.message || '切换货币符号失败',
          duration: 1800
        });
      }
    }).finally(() => {
      this.isBusy = false;
    });
  }

  private scheduleLockSwitchRevert(): void {
    if (this.lockRevertTimer >= 0) {
      clearTimeout(this.lockRevertTimer);
    }
    this.lockRevertTimer = setTimeout(() => {
      this.lockRevertTimer = -1;
      if (!this.isDisposed && !this.isTogglingLock) {
        this.lockSwitchOn = this.appLockEnabled;
      }
    }, 50);
  }

  private async handleAppLockSwitchChange(targetOn: boolean): Promise<void> {
    if (this.isTogglingLock || targetOn === this.appLockEnabled) {
      return;
    }
    if (this.lockRevertTimer >= 0) {
      clearTimeout(this.lockRevertTimer);
      this.lockRevertTimer = -1;
    }
    this.isTogglingLock = true;
    this.lockSwitchOn = targetOn;
    try {
      if (!BiometricAuthHelper.isDeviceAuthSupported()) {
        this.scheduleLockSwitchRevert();
        if (!this.isDisposed) {
          this.getUIContext().getPromptAction().showToast({
            message: '请先在系统设置中录入指纹、人脸或锁屏密码',
            duration: 2200
          });
        }
        return;
      }

      const reason: string = targetOn ? '验证身份以开启隐私应用锁' : '验证身份以关闭隐私应用锁';
      const verified: boolean = await BiometricAuthHelper.authenticate(reason);
      if (this.isDisposed || this.isAppLocked) {
        return;
      }
      if (verified) {
        await PreferencesManager.getInstance().setAppLockEnabled(targetOn);
        if (!this.isDisposed) {
          this.lockSwitchOn = targetOn;
          this.getUIContext().getPromptAction().showToast({
            message: targetOn ? '隐私应用锁已开启' : '隐私应用锁已关闭',
            duration: 1800
          });
        }
      } else {
        this.scheduleLockSwitchRevert();
        if (!this.isDisposed) {
          this.getUIContext().getPromptAction().showToast({
            message: '身份验证未通过，设置未更改',
            duration: 1800
          });
        }
      }
    } catch (_err) {
      if (!this.isDisposed && !this.isAppLocked) {
        this.scheduleLockSwitchRevert();
        this.getUIContext().getPromptAction().showToast({
          message: '身份验证异常，设置未更改',
          duration: 1800
        });
      }
    } finally {
      this.isTogglingLock = false;
    }
  }

  private async exportAllToCsv(): Promise<void> {
    if (this.isBusy) {
      return;
    }
    if (!RdbHelper.getInstance().isReady()) {
      this.getUIContext().getPromptAction().showToast({ message: '数据库正在初始化，请稍候', duration: 1500 });
      return;
    }
    const context: common.UIAbilityContext | undefined =
      this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    if (context === undefined) {
      this.getUIContext().getPromptAction().showToast({ message: '上下文不可用，请重试', duration: 1800 });
      return;
    }
    this.isBusy = true;
    try {
      const overview: LedgerOverview = await this.repo.getLedgerOverview();
      if (overview.totalRecordCount === 0) {
        if (!this.isDisposed) {
          this.getUIContext().getPromptAction().showToast({ message: '暂无账单可导出，先记一笔吧', duration: 1800 });
        }
        return;
      }
      const csvContent: string = await this.repo.buildExportCsv();
      const dateStr: string = DateUtils.formatDateKey(Date.now()).replace(/-/g, '');
      const fileName: string = `记一笔账_${dateStr}.csv`;
      const saved: boolean = await CsvFileExporter.saveCsvFile(context, fileName, csvContent);
      if (saved && !this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: `已导出 ${fileName}`, duration: 2000 });
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '导出失败';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
      }
    } finally {
      this.isBusy = false;
    }
  }

  private getCloudBackupTrailingText(): string {
    if (this.lastBackupAt > 0) {
      return `已备份 ${DateUtils.formatShortDate(this.lastBackupAt).slice(5)}`;
    }
    return '已就绪';
  }

  private getUpgradeSafetyTrailingText(): string {
    if (this.lastUpgradeBackupAt > 0) {
      return `已保护 ${DateUtils.formatShortDate(this.lastUpgradeBackupAt).slice(5)}`;
    }
    return '自动保护';
  }

  private async exportJsonBackup(customFileName?: string): Promise<void> {
    if (this.isBusy) {
      return;
    }
    if (!RdbHelper.getInstance().isReady()) {
      this.getUIContext().getPromptAction().showToast({ message: '数据库正在初始化，请稍候', duration: 1500 });
      return;
    }
    const context: common.UIAbilityContext | undefined =
      this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    if (context === undefined) {
      this.getUIContext().getPromptAction().showToast({ message: '上下文不可用，请重试', duration: 1800 });
      return;
    }
    this.isBusy = true;
    try {
      const jsonContent: string = await this.repo.exportBackupJson();
      const dateStr: string = DateUtils.formatDateKey(Date.now()).replace(/-/g, '');
      const fileName: string = customFileName !== undefined && customFileName.length > 0
        ? customFileName
        : `记一笔账_全量备份_${dateStr}.json`;
      const saved: boolean = await BackupFileService.saveJsonBackup(context, fileName, jsonContent);
      if (saved) {
        await PreferencesManager.getInstance().setLastBackupAt(Date.now());
        if (!this.isDisposed) {
          this.getUIContext().getPromptAction().showToast({ message: `已保存备份 ${fileName}`, duration: 2000 });
        }
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '导出备份失败';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2000 });
      }
    } finally {
      this.isBusy = false;
    }
  }

  private async importJsonBackup(): Promise<void> {
    if (this.isBusy) {
      return;
    }
    if (!RdbHelper.getInstance().isReady()) {
      this.getUIContext().getPromptAction().showToast({ message: '数据库正在初始化，请稍候', duration: 1500 });
      return;
    }
    const context: common.UIAbilityContext | undefined =
      this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    if (context === undefined) {
      this.getUIContext().getPromptAction().showToast({ message: '上下文不可用，请重试', duration: 1800 });
      return;
    }
    this.isBusy = true;
    try {
      const content: string | null = await BackupFileService.pickAndReadJsonBackup(context);
      if (content === null || this.isDisposed || this.isAppLocked) {
        return;
      }
      const preview: BackupSnapshot = BackupUtils.parseBackup(content);
      this.getUIContext().showAlertDialog({
        title: '确认恢复全量备份',
        message:
          `检测到备份包含 ${preview.accounts.length} 个账户、${preview.categories.length} 个分类、` +
          `${preview.transactions.length} 笔账单、${preview.recurringRules.length} 条周期规则。` +
          `恢复前会自动留存当前本机安全快照，是否继续覆盖恢复？`,
        autoCancel: true,
        alignment: DialogAlignment.Center,
        primaryButton: { value: '取消', action: () => {} },
        secondaryButton: {
          value: '立即恢复',
          fontColor: this.themePrimary,
          action: () => {
            if (this.isBusy || this.isDisposed || this.isAppLocked) {
              return;
            }
            this.isBusy = true;
            UpgradeSafetyHelper.createLocalSafetyBackupNow(context)
              .catch(() => false)
              .then(() => this.repo.restoreFromBackupJson(content))
              .then((txCount: number) => {
                if (!this.isDisposed) {
                  this.getUIContext().getPromptAction().showToast({
                    message: `备份恢复成功（共 ${txCount} 笔账单）`,
                    duration: 2200
                  });
                }
              })
              .catch((err: Error) => {
                if (!this.isDisposed) {
                  this.getUIContext().getPromptAction().showToast({
                    message: err.message || '恢复失败',
                    duration: 2200
                  });
                }
              })
              .finally(() => {
                this.isBusy = false;
              });
          }
        }
      });
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '读取备份文件失败';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2200 });
      }
    } finally {
      this.isBusy = false;
    }
  }

  private async handleLocalSafetySnapshotAction(): Promise<void> {
    if (this.isBusy) {
      return;
    }
    if (!RdbHelper.getInstance().isReady()) {
      this.getUIContext().getPromptAction().showToast({ message: '数据库正在初始化，请稍候', duration: 1500 });
      return;
    }
    const context: common.UIAbilityContext | undefined =
      this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    if (context === undefined) {
      this.getUIContext().getPromptAction().showToast({ message: '上下文不可用，请重试', duration: 1800 });
      return;
    }
    this.isBusy = true;
    try {
      const content: string | null = UpgradeSafetyHelper.readLocalSafetyBackup(context);
      if (content === null) {
        const created: boolean = await UpgradeSafetyHelper.createLocalSafetyBackupNow(context);
        if (!this.isDisposed) {
          this.getUIContext().getPromptAction().showToast({
            message: created ? '已立即生成本机升级安全快照' : '暂无可快照数据，记账或升级时将自动保护',
            duration: 2200
          });
        }
        return;
      }
      const preview: BackupSnapshot = BackupUtils.parseBackup(content);
      const timeText: string = DateUtils.formatFullDateTime(
        this.lastUpgradeBackupAt > 0 ? this.lastUpgradeBackupAt : preview.exportedAt
      );
      this.getUIContext().showAlertDialog({
        title: '本机升级安全快照',
        message:
          `快照时间：${timeText}（版本 v${preview.appVersion}）\n` +
          `包含 ${preview.accounts.length} 个账户、${preview.categories.length} 个分类、` +
          `${preview.transactions.length} 笔账单、${preview.recurringRules.length} 条周期规则。\n\n` +
          `点击「立即恢复」将用此本机快照无损还原账本；若当前账本正常，点击「更新快照」可立即刷新最新安全快照。`,
        autoCancel: true,
        alignment: DialogAlignment.Center,
        primaryButton: {
          value: '更新快照',
          action: () => {
            if (this.isBusy || this.isDisposed || this.isAppLocked) {
              return;
            }
            this.isBusy = true;
            UpgradeSafetyHelper.createLocalSafetyBackupNow(context).then((ok: boolean) => {
              if (!this.isDisposed) {
                this.getUIContext().getPromptAction().showToast({
                  message: ok ? '已刷新最新本机安全快照' : '刷新安全快照失败',
                  duration: 2000
                });
              }
            }).catch(() => {
              if (!this.isDisposed) {
                this.getUIContext().getPromptAction().showToast({
                  message: '刷新安全快照失败',
                  duration: 2000
                });
              }
            }).finally(() => {
              this.isBusy = false;
            });
          }
        },
        secondaryButton: {
          value: '立即恢复',
          fontColor: this.themePrimary,
          action: () => {
            if (this.isBusy || this.isDisposed || this.isAppLocked) {
              return;
            }
            this.isBusy = true;
            this.repo.restoreFromBackupJson(content).then((txCount: number) => {
              if (!this.isDisposed) {
                this.getUIContext().getPromptAction().showToast({
                  message: `已从升级安全快照恢复（共 ${txCount} 笔账单）`,
                  duration: 2200
                });
              }
            }).catch((err: Error) => {
              if (!this.isDisposed) {
                this.getUIContext().getPromptAction().showToast({
                  message: err.message || '从安全快照恢复失败',
                  duration: 2200
                });
              }
            }).finally(() => {
              this.isBusy = false;
            });
          }
        }
      });
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '读取安全快照失败';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2200 });
      }
    } finally {
      this.isBusy = false;
    }
  }

  private async importCsvBills(): Promise<void> {
    if (this.isBusy) {
      return;
    }
    if (!RdbHelper.getInstance().isReady()) {
      this.getUIContext().getPromptAction().showToast({ message: '数据库正在初始化，请稍候', duration: 1500 });
      return;
    }
    const context: common.UIAbilityContext | undefined =
      this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    if (context === undefined) {
      this.getUIContext().getPromptAction().showToast({ message: '上下文不可用，请重试', duration: 1800 });
      return;
    }
    this.isBusy = true;
    try {
      const csvText: string | null = await BackupFileService.pickAndReadCsvStatement(context);
      if (csvText === null || this.isDisposed || this.isAppLocked) {
        return;
      }
      const res: CsvImportResult = await this.repo.importFromCsvText(csvText);
      if (!this.isDisposed) {
        const dupHint: string = res.skippedDuplicateCount > 0 ? `，跳过重复 ${res.skippedDuplicateCount} 笔` : '';
        const invHint: string = res.skippedInvalidCount > 0 ? `，忽略异常 ${res.skippedInvalidCount} 行` : '';
        this.getUIContext().getPromptAction().showToast({
          message: `[${res.detectedSource}] 导入 ${res.importedCount} 笔${dupHint}${invHint}`,
          duration: 2600
        });
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '导入 CSV 失败';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2400 });
      }
    } finally {
      this.isBusy = false;
    }
  }

  private confirmClearAllBills(): void {
    if (this.isBusy) {
      return;
    }
    if (!RdbHelper.getInstance().isReady()) {
      this.getUIContext().getPromptAction().showToast({ message: '数据库正在初始化，请稍候', duration: 1500 });
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '清空全部账单',
      message: '将删除所有历史收支与转账记录、自动回滚各账户余额，并同步清除本机升级安全快照。账户、分类与周期规则会保留。确认继续？',
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '继续清空',
        fontColor: $r('app.color.expense_color'),
        action: () => {
          if (!this.isDisposed && !this.isAppLocked) {
            this.scheduleFinalClearAllBillsDialog();
          }
        }
      }
    });
  }

  private scheduleFinalClearAllBillsDialog(): void {
    if (this.clearConfirmTimer >= 0) {
      clearTimeout(this.clearConfirmTimer);
    }
    this.clearConfirmTimer = setTimeout(() => {
      this.clearConfirmTimer = -1;
      if (!this.isDisposed && !this.isAppLocked && this.isActiveTab) {
        this.showFinalClearAllBillsDialog();
      }
    }, 120);
  }

  private showFinalClearAllBillsDialog(): void {
    const countHint: string = this.overview.totalRecordCount > 0
      ? `（当前共 ${this.overview.totalRecordCount} 笔）`
      : '';
    this.getUIContext().showAlertDialog({
      title: '再次确认：永久清空全部账单',
      message:
        `【重要提示】清空后所有历史账单${countHint}及本机升级安全快照将被永久删除，且无法撤销恢复！\n\n` +
        `建议先通过「导出账本备份 (JSON)」或「导出账单为 CSV」留存备份后再清空。确定要彻底清空吗？`,
      autoCancel: false,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: '暂不清空',
        action: () => {}
      },
      secondaryButton: {
        value: '确认永久清空',
        fontColor: $r('app.color.expense_color'),
        action: () => {
          if (!this.isDisposed && !this.isAppLocked) {
            this.executeClearAllBills();
          }
        }
      }
    });
  }

  private executeClearAllBills(): void {
    if (this.isBusy || !RdbHelper.getInstance().isReady()) {
      return;
    }
    const hostContext: common.Context | undefined = this.getUIContext().getHostContext();
    this.isBusy = true;
    this.repo.clearAllTransactions().then(async () => {
      if (hostContext !== undefined) {
        UpgradeSafetyHelper.deleteLocalSafetyBackup(hostContext);
      }
      await PreferencesManager.getInstance().setLastUpgradeBackupAt(0);
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: '全部账单已永久清空，各账户余额已回滚',
          duration: 2000
        });
      }
    }).catch((err: Error) => {
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: err.message || '清空账单失败',
          duration: 1800
        });
      }
    }).finally(() => {
      this.isBusy = false;
    });
  }

  // [PREVIEW_ONLY_DATA] 仅用于测试阶段随机生成多月/跨年预览数据，正式打包上架前删除
  private confirmGeneratePreviewData(): void {
    if (this.isBusy || !RdbHelper.getInstance().isReady()) {
      return;
    }
    if (this.overview.totalRecordCount > 0) {
      this.getUIContext().showAlertDialog({
        title: '重新生成随机测试数据',
        message:
          `当前已有 ${this.overview.totalRecordCount} 笔账单。重新生成会先清空现有账单并生成新的跨月/跨年随机测试数据、预算与周期规则，确定继续吗？`,
        autoCancel: true,
        alignment: DialogAlignment.Center,
        primaryButton: {
          value: '取消',
          action: () => {}
        },
        secondaryButton: {
          value: '确定生成',
          fontColor: this.themePrimary,
          action: () => {
            if (!this.isDisposed && !this.isAppLocked) {
              this.executeGeneratePreviewData(true);
            }
          }
        }
      });
      return;
    }
    this.executeGeneratePreviewData(false);
  }

  // [PREVIEW_ONLY_DATA] 执行随机测试数据生成
  private async executeGeneratePreviewData(resetExistingBills: boolean): Promise<void> {
    if (this.isBusy || !RdbHelper.getInstance().isReady()) {
      return;
    }
    this.isBusy = true;
    try {
      const summary: PreviewSeedSummary = await PreviewDataSeeder.generateRandomPreviewData(resetExistingBills);
      await this.reloadOverview();
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: `已生成 ${summary.transactionCount} 笔账单、${summary.budgetCount} 项预算、${summary.recurringCount} 条周期规则`,
          duration: 2400
        });
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '生成测试数据失败';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: msg,
          duration: 1800
        });
      }
    } finally {
      this.isBusy = false;
    }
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
  private buildRecurringSheetContent() {
    RecurringManageSheet({
      onDismiss: () => {
        this.showRecurringSheet = false;
      }
    })
  }

  @Builder
  private buildThemeSheetContent() {
    ThemeSettingsSheet({
      onDismiss: () => {
        this.showThemeSheet = false;
      }
    })
  }

  @Builder
  private buildPrivacySheetContent() {
    PrivacyPolicySheet({
      initialTab: this.privacyInitialTab,
      onDismiss: () => {
        this.showPrivacySheet = false;
      }
    })
  }

  @Builder
  private buildFeedbackSheetContent() {
    FeedbackSheet({
      onDismiss: () => {
        this.showFeedbackSheet = false;
      }
    })
  }

  private openPrivacySheet(tab: number): void {
    this.privacyInitialTab = tab;
    this.showPrivacySheet = true;
  }

  private getThemeTrailingSummary(): string {
    const pName: string = this.themePalette === ThemePaletteId.AUTO_TIME
      ? `随时间 · ${this.timeSlotLabel}`
      : ThemeManager.getPaletteName(this.themePalette);
    const aName: string = ThemeManager.getAppearanceLabel(this.themeAppearance);
    return `${pName} / ${aName}`;
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
      // 顶部标题（独立非滚动持久宿主：挂主题配色、隐私合规与预算半模态，杜绝挂在滚动项内）
      Row() {
        Text('我的账本')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .bindSheet($$this.showThemeSheet, this.buildThemeSheetContent(), {
            height: SheetSize.LARGE,
            showClose: false,
            dragBar: true,
            backgroundColor: $r('app.color.bg_card')
          })

        // 右侧快捷主题入口胶囊（非滚动持久宿主，挂载隐私合规半模态）
        Row({ space: 5 }) {
          AppIcon({
            icon: this.timeSlotIcon,
            iconSize: 14,
            tintColor: this.themePrimary
          })
          Text(this.themePalette === ThemePaletteId.AUTO_TIME ? this.timeSlotLabel : ThemeManager.getPaletteName(this.themePalette))
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.themePrimary)
        }
        .padding({ left: 10, right: 10, top: 5, bottom: 5 })
        .borderRadius(14)
        .backgroundColor(this.themePrimarySoft)
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          this.showThemeSheet = true;
        })
        .bindSheet($$this.showPrivacySheet, this.buildPrivacySheetContent(), {
          height: SheetSize.LARGE,
          showClose: false,
          dragBar: true,
          backgroundColor: $r('app.color.bg_card')
        })
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .alignItems(VerticalAlign.Center)
      .padding({ left: 16, right: 16, top: this.topSafeVp + 12, bottom: 12 })
      .backgroundColor($r('app.color.bg_card'))
      .zIndex(10)
      .bindSheet($$this.showBudgetSheet, this.buildBudgetSheetContent(), {
        height: SheetSize.LARGE,
        showClose: false,
        dragBar: true,
        backgroundColor: $r('app.color.bg_card')
      })

      Scroll() {
        Column({ space: 14 }) {
          // 品牌与记账里程碑卡片（方案 D 立体记账本徽标 + 马卡龙渐变动感风格）
          Column({ space: 16 }) {
            Row({ space: 12 }) {
              Stack({ alignContent: Alignment.Center }) {
                Column()
                  .width(56)
                  .height(56)
                  .borderRadius(18)
                  .backgroundColor('#32FFFFFF')
                  .border({ width: 1.5, color: '#58FFFFFF' })
                Image($r('app.media.brand_mascot'))
                  .width(44)
                  .height(44)
                  .objectFit(ImageFit.Contain)
              }

              Column({ space: 4 }) {
                Row({ space: 8 }) {
                  Text(AppConstants.APP_NAME)
                    .fontSize(18)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(Color.White)
                  Row({ space: 3 }) {
                    Column().width(10).height(4).borderRadius(2).backgroundColor('#FF858F')
                    Column().width(10).height(4).borderRadius(2).backgroundColor('#FFE066')
                    Column().width(10).height(4).borderRadius(2).backgroundColor('#6CC8FF')
                  }
                }
                .alignItems(VerticalAlign.Center)

                Text('HarmonyOS NEXT 本地离线账本 · 数据仅存于本机')
                  .fontSize(12)
                  .fontColor('#ECFFFFFF')
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            Row() {
              Column({ space: 2 }) {
                Text(`${this.overview.activeDaysCount}`)
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                Text('记账天数')
                  .fontSize(11)
                  .fontColor('#E0FFFFFF')
              }
              .layoutWeight(1)

              Column({ space: 2 }) {
                Text(`${this.overview.totalRecordCount}`)
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                Text('累计笔数')
                  .fontSize(11)
                  .fontColor('#E0FFFFFF')
              }
              .layoutWeight(1)

              Column({ space: 2 }) {
                Text(`${this.overview.accountCount}`)
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                Text('管理账户')
                  .fontSize(11)
                  .fontColor('#E0FFFFFF')
              }
              .layoutWeight(1)

              Column({ space: 2 }) {
                Text(`${this.overview.categoryCount}`)
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                Text('收支分类')
                  .fontSize(11)
                  .fontColor('#E0FFFFFF')
              }
              .layoutWeight(1)
            }
            .width('100%')
          }
          .width('100%')
          .padding(18)
          .borderRadius(22)
          .linearGradient({
            direction: GradientDirection.RightBottom,
            colors: [[this.themeGradStart, 0.0], [this.themeGradMid, 0.55], [this.themeGradEnd, 1.0]]
          })
          .shadow({ radius: 16, color: this.themePrimaryShadow, offsetX: 0, offsetY: 6 })

          // 外观配色、账本设置与安全卡片（采用响应式 @Component ProfileMenuRow，所有动态角标实时刷新）
          Column() {
            ProfileMenuRow({
              icon: IconRegistry.UI_PALETTE,
              accentColor: this.themePrimary,
              title: '外观与主题配色',
              subtitle: '自定义主题色板，支持随系统时间与深浅色自动变化',
              trailingText: this.getThemeTrailingSummary(),
              onTap: () => {
                this.showThemeSheet = true;
              }
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            ProfileMenuRow({
              icon: IconRegistry.UI_BUDGET,
              accentColor: '#F5B727',
              title: '月度预算管理',
              subtitle: '设置月度总预算与分类专项预算',
              trailingText: '',
              onTap: () => {
                this.showBudgetSheet = true;
              }
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            ProfileMenuRow({
              icon: IconRegistry.UI_RECURRING,
              accentColor: '#3B9EFF',
              title: '周期固定账单',
              subtitle: '房租、月薪、会员订阅到期自动记账',
              trailingText: `${this.recurringCount} 条`,
              onTap: () => {
                this.showRecurringSheet = true;
              }
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            ProfileMenuRow({
              icon: IconRegistry.UI_SETTINGS,
              accentColor: '#8B6EFF',
              title: '收支分类管理',
              subtitle: '自定义支出与收入分类及矢量图标配色',
              trailingText: `${this.overview.categoryCount} 项`,
              onTap: () => {
                this.showCategorySheet = true;
              }
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            ProfileMenuRow({
              icon: IconRegistry.UI_CURRENCY,
              accentColor: '#12B896',
              title: '默认币种与汇率',
              subtitle: '切换默认币种、自定义离线汇率与即时换算',
              trailingText: getCurrencyDisplayText(this.currencySymbol),
              onTap: () => {
                this.showUpdateModal = false;
                this.showCloudBackupModal = false;
                this.showCurrencyModal = true;
              }
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            Row({ space: 12 }) {
              Stack({ alignContent: Alignment.Center }) {
                Row()
                  .width(34)
                  .height(34)
                  .borderRadius(10)
                  .backgroundColor($r('app.color.bg_input'))
                AppIcon({
                  icon: IconRegistry.UI_SHIELD,
                  iconSize: 18,
                  tintColor: '#29B6F6'
                })
              }
              Column({ space: 2 }) {
                Text('隐私应用锁')
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                Text('进入账本前通过指纹、人脸或系统锁屏密码解锁')
                  .fontSize(12)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Toggle({ type: ToggleType.Switch, isOn: this.lockSwitchOn })
                .selectedColor(this.themePrimary)
                .onChange((isOn: boolean) => {
                  this.handleAppLockSwitchChange(isOn);
                })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            Row({ space: 12 }) {
              Stack({ alignContent: Alignment.Center }) {
                Row()
                  .width(34)
                  .height(34)
                  .borderRadius(10)
                  .backgroundColor($r('app.color.bg_input'))
                AppIcon({
                  icon: this.hideAmount ? IconRegistry.UI_EYE_OFF : IconRegistry.UI_EYE_ON,
                  iconSize: 18,
                  tintColor: '#6E7BF2'
                })
              }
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
                .selectedColor(this.themePrimary)
                .onChange((isOn: boolean) => {
                  if (isOn === this.hideAmount || this.isTogglingHideAmount || this.isDisposed || this.isAppLocked) {
                    return;
                  }
                  this.isTogglingHideAmount = true;
                  PreferencesManager.getInstance().setHideAmount(isOn).then(() => {
                    FormSyncManager.syncAllWidgets();
                  }).catch(() => {}).finally(() => {
                    this.isTogglingHideAmount = false;
                  });
                })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
          }
          .width('100%')
          .borderRadius(18)
          .backgroundColor($r('app.color.bg_card'))

          // 数据迁移与备份卡片
          Column() {
            ProfileMenuRow({
              icon: IconRegistry.UI_CLOUD,
              accentColor: '#3B9EFF',
              title: '华为云备份与多端同步',
              subtitle: '系统云备份、手机克隆自动迁移与华为云盘跨设备同步',
              trailingText: this.getCloudBackupTrailingText(),
              onTap: () => {
                this.showCurrencyModal = false;
                this.showUpdateModal = false;
                this.showCloudBackupModal = true;
              }
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            ProfileMenuRow({
              icon: IconRegistry.UI_BACKUP,
              accentColor: '#12B896',
              title: '导出全量备份（JSON）',
              subtitle: '完整备份账户、分类、预算、周期规则与全部账单',
              trailingText: this.isBusy ? '处理中...' : '',
              onTap: () => {
                this.exportJsonBackup();
              }
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            ProfileMenuRow({
              icon: IconRegistry.UI_RESTORE,
              accentColor: '#3B9EFF',
              title: '从 JSON 备份恢复',
              subtitle: '换机或重装后一键完整还原历史账本',
              trailingText: '',
              onTap: () => {
                this.importJsonBackup();
              }
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            ProfileMenuRow({
              icon: IconRegistry.UI_SHIELD,
              accentColor: '#12B896',
              title: '本机升级安全快照',
              subtitle: '覆盖更新与每日自动留存保护快照，随时刷新或一键无损恢复',
              trailingText: this.getUpgradeSafetyTrailingText(),
              onTap: () => {
                this.handleLocalSafetySnapshotAction();
              }
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            ProfileMenuRow({
              icon: IconRegistry.UI_IMPORT,
              accentColor: '#8B6EFF',
              title: '导入 CSV 账单（微信 / 支付宝）',
              subtitle: '自动识别记一笔账、微信与支付宝账单，智能分类并去重',
              trailingText: '',
              onTap: () => {
                this.importCsvBills();
              }
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            ProfileMenuRow({
              icon: IconRegistry.UI_EXPORT,
              accentColor: '#29B6F6',
              title: '导出账单为 CSV',
              subtitle: '调用系统文件选择器保存，支持 Excel 直接打开',
              trailingText: '',
              onTap: () => {
                this.exportAllToCsv();
              }
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            // [PREVIEW_ONLY_DATA] 临时随机测试数据入口，正式打包上架前移除
            ProfileMenuRow({
              icon: IconRegistry.UI_SPARKLES,
              accentColor: '#F5B727',
              title: '随机生成测试数据（上线前删除）',
              subtitle: '生成跨月/跨年账单、转账、分支预算及等额本金周期规则以便测试',
              trailingText: this.isBusy ? '生成中...' : '一键生成',
              onTap: () => {
                this.confirmGeneratePreviewData();
              }
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            ProfileMenuRow({
              icon: IconRegistry.UI_TRASH,
              accentColor: '#F25C69',
              title: '清空全部账单记录',
              subtitle: '删除所有明细并自动还原各账户余额',
              trailingText: '',
              onTap: () => {
                this.confirmClearAllBills();
              }
            })
          }
          .width('100%')
          .borderRadius(18)
          .backgroundColor($r('app.color.bg_card'))

          // 支持、更新与隐私合规卡片（含检查更新、问题反馈及华为应用市场隐私常驻查阅与撤回同意）
          Column() {
            ProfileMenuRow({
              icon: IconRegistry.UI_UPDATE,
              accentColor: '#12B896',
              title: '检查更新',
              subtitle: '通过华为应用市场检测新版本并查阅版本更新日志',
              trailingText: `v${AppConstants.APP_VERSION}`,
              onTap: () => {
                this.showCurrencyModal = false;
                this.showCloudBackupModal = false;
                this.showUpdateModal = true;
              }
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            ProfileMenuRow({
              icon: IconRegistry.UI_FEEDBACK,
              accentColor: '#3B9EFF',
              title: '问题反馈',
              subtitle: '提交异常反馈与功能建议，支持脱敏诊断与本地历史记录',
              trailingText: '',
              onTap: () => {
                this.showFeedbackSheet = true;
              }
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            ProfileMenuRow({
              icon: IconRegistry.UI_SHIELD,
              accentColor: this.themePrimary,
              title: '隐私政策与用户协议',
              subtitle: '纯本地离线存储承诺 · 支持随时查阅全文与撤回同意',
              trailingText: '',
              onTap: () => {
                this.openPrivacySheet(PRIVACY_TAB_POLICY);
              }
            })
            Divider().color($r('app.color.divider')).strokeWidth(0.5).margin({ left: 62, right: 16 })

            ProfileMenuRow({
              icon: IconRegistry.UI_LIST,
              accentColor: '#6F8598',
              title: '权限清单与关于应用',
              subtitle: '透明权限用途说明、开源致谢与版本合规信息',
              trailingText: '合规说明',
              onTap: () => {
                this.openPrivacySheet(PRIVACY_TAB_ABOUT);
              }
            })
          }
          .width('100%')
          .borderRadius(18)
          .backgroundColor($r('app.color.bg_card'))

          // 桌面卡片使用提示
          Row({ space: 10 }) {
            AppIcon({
              icon: IconRegistry.UI_WIDGET,
              iconSize: 18,
              tintColor: this.themePrimary
            })
            Text('长按桌面《记一笔账》图标 → 服务卡片，提供 5 款卡片：月度预算、高频分类一键记账、净资产账户、月度收支统计与账单热力日历（2×2 / 2×4 / 4×4），均随主题色联动。')
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .layoutWeight(1)
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)
          .padding(12)
          .borderRadius(12)
          .backgroundColor(this.themePrimarySoft)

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
          .padding({ top: 8, bottom: 16 })
          .alignItems(HorizontalAlign.Center)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 24 })
      }
      .layoutWeight(1)
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .bindSheet($$this.showRecurringSheet, this.buildRecurringSheetContent(), {
        height: SheetSize.LARGE,
        showClose: false,
        dragBar: true,
        backgroundColor: $r('app.color.bg_card')
      })
    }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_page'))
      .zIndex(1)
      .bindSheet($$this.showCategorySheet, this.buildCategorySheetContent(), {
        height: SheetSize.LARGE,
        showClose: false,
        dragBar: true,
        backgroundColor: $r('app.color.bg_card')
      })

      // 常用货币符号卡片式点选弹窗（非滚轮，zIndex(100) 顶层居中）
      if (this.showCurrencyModal) {
        CurrencyPickerModal({
          selectedSymbol: this.currencySymbol,
          onSelect: (option: CurrencyOptionMeta) => {
            this.selectCurrencyOption(option);
          },
          onCancel: () => {
            this.showCurrencyModal = false;
          }
        })
          .zIndex(100)
      }

      // 检查更新与版本日志居中弹窗（StoreKit + 更新日志，zIndex(100) 顶层居中）
      if (this.showUpdateModal) {
        AppUpdateModal({
          onCancel: () => {
            this.showUpdateModal = false;
          }
        })
          .zIndex(100)
      }

      // 华为云备份与华为云盘多端同步居中弹窗（零联网权限，zIndex(100) 顶层居中）
      if (this.showCloudBackupModal) {
        CloudBackupGuideModal({
          isBusy: this.isBusy,
          onBackupToCloudDrive: () => {
            this.exportJsonBackup('记一笔账_云盘同步.json');
          },
          onRestoreFromCloudDrive: () => {
            this.showCloudBackupModal = false;
            this.importJsonBackup();
          },
          onCancel: () => {
            this.showCloudBackupModal = false;
          }
        })
          .zIndex(100)
      }
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.showFeedbackSheet, this.buildFeedbackSheetContent(), {
      height: SheetSize.LARGE,
      showClose: false,
      dragBar: true,
      backgroundColor: $r('app.color.bg_card')
    })
  }
}
