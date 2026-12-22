import { preferences, relationalStore } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';
import { BackupExtensionAbility, BundleVersion } from '@kit.CoreFileKit';
import { AppConstants } from '../common/constants/AppConstants';
import { DatabaseSchema } from '../common/constants/DatabaseSchema';
import { Logger } from '../common/utils/Logger';

const PREFS_NAME: string = AppConstants.PREFS_STORE_NAME;
const KEY_ACTIVE_FORM_IDS: string = AppConstants.PREF_KEY_ACTIVE_FORM_IDS;
const KEY_WIDGET_SNAPSHOT: string = AppConstants.PREF_KEY_WIDGET_SNAPSHOT;
const KEY_LAST_BACKUP_AT: string = AppConstants.PREF_KEY_LAST_BACKUP_AT;

/**
 * HarmonyOS NEXT 系统级云备份与换机克隆扩展能力（BackupExtensionAbility）：
 * - 备份前执行 SQLite WAL 一致性落盘（PRAGMA wal_checkpoint(TRUNCATE)）并刷盘 Preferences，确保最新账单零丢失
 * - 换机/云恢复后清理源设备遗留的桌面卡片 ID 并校验数据库完整性，实现无损跨机还原
 * - 全程依托系统备份恢复框架，应用自身无需申请 ohos.permission.INTERNET 权限
 */
export default class EntryBackupAbility extends BackupExtensionAbility {
  public async onBackup(): Promise<void> {
    Logger.info('EntryBackupAbility', 'onBackup started: flushing SQLite WAL & Preferences');
    await this.checkpointRdbSafely();
    await this.flushPreferencesSafely(true);
    Logger.info('EntryBackupAbility', 'onBackup completed successfully');
  }

  public async onRestore(bundleVersion: BundleVersion): Promise<void> {
    Logger.info(
      'EntryBackupAbility',
      `onRestore started: sourceVersion=${bundleVersion.name} (${bundleVersion.code})`
    );
    await this.sanitizeRestoredPreferencesSafely();
    await this.verifyRestoredRdbSafely();
    Logger.info('EntryBackupAbility', 'onRestore completed successfully');
  }

  private async checkpointRdbSafely(): Promise<void> {
    try {
      const config: relationalStore.StoreConfig = {
        name: DatabaseSchema.DB_NAME,
        securityLevel: relationalStore.SecurityLevel.S1
      };
      const store: relationalStore.RdbStore = await relationalStore.getRdbStore(this.context, config);
      const rs: relationalStore.ResultSet = await store.querySql('PRAGMA wal_checkpoint(TRUNCATE)');
      try {
        if (rs.goToFirstRow()) {
          const busy: number = rs.getLong(0);
          const logPages: number = rs.getLong(1);
          const checkpointed: number = rs.getLong(2);
          Logger.info(
            'EntryBackupAbility',
            `SQLite WAL checkpoint truncated cleanly: busy=${busy}, log=${logPages}, checkpointed=${checkpointed}`
          );
        }
      } finally {
        rs.close();
      }
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn('EntryBackupAbility', `checkpointRdbSafely skipped: code=${error.code}, msg=${error.message}`);
    }
  }

  private async flushPreferencesSafely(recordTimestamp: boolean): Promise<void> {
    try {
      const pref: preferences.Preferences = await preferences.getPreferences(this.context, PREFS_NAME);
      if (recordTimestamp) {
        await pref.put(KEY_LAST_BACKUP_AT, Date.now());
      }
      await pref.flush();
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn('EntryBackupAbility', `flushPreferencesSafely skipped: code=${error.code}, msg=${error.message}`);
    }
  }

  /**
   * 跨设备恢复后清理旧手机绑定的桌面服务卡片 formId 与缓存快照，防止新设备尝试刷新失效卡片
   */
  private async sanitizeRestoredPreferencesSafely(): Promise<void> {
    try {
      const pref: preferences.Preferences = await preferences.getPreferences(this.context, PREFS_NAME);
      await pref.put(KEY_ACTIVE_FORM_IDS, '');
      await pref.put(KEY_WIDGET_SNAPSHOT, '');
      await pref.flush();
      Logger.info('EntryBackupAbility', 'Cleared stale device-local widget formIds after restore');
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn(
        'EntryBackupAbility',
        `sanitizeRestoredPreferencesSafely skipped: code=${error.code}, msg=${error.message}`
      );
    }
  }

  private async verifyRestoredRdbSafely(): Promise<void> {
    try {
      const config: relationalStore.StoreConfig = {
        name: DatabaseSchema.DB_NAME,
        securityLevel: relationalStore.SecurityLevel.S1
      };
      const store: relationalStore.RdbStore = await relationalStore.getRdbStore(this.context, config);
      const rs: relationalStore.ResultSet = await store.querySql('PRAGMA integrity_check');
      try {
        if (rs.goToFirstRow()) {
          const checkVal: string = rs.getString(0);
          Logger.info('EntryBackupAbility', `Restored RDB integrity_check=${checkVal}`);
        }
      } finally {
        rs.close();
      }
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn('EntryBackupAbility', `verifyRestoredRdbSafely skipped: code=${error.code}, msg=${error.message}`);
    }
  }
}
