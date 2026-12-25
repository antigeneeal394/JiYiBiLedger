import { preferences, relationalStore } from '@kit.ArkData';
import { BackupExtensionAbility, BundleVersion, fileIo } from '@kit.CoreFileKit';
import { AppConstants } from '../common/constants/AppConstants';
import { DatabaseSchema } from '../common/constants/DatabaseSchema';
import { Logger } from '../common/utils/Logger';

const PREFS_NAME: string = AppConstants.PREFS_STORE_NAME;
const KEY_ACTIVE_FORM_IDS: string = AppConstants.PREF_KEY_ACTIVE_FORM_IDS;
const KEY_WIDGET_SNAPSHOT: string = AppConstants.PREF_KEY_WIDGET_SNAPSHOT;
const KEY_LAST_BACKUP_AT: string = AppConstants.PREF_KEY_LAST_BACKUP_AT;
const KEY_PRIVACY_AGREED_PREF: string = 'privacy_policy_agreed';

/**
 * HarmonyOS NEXT 系统级云备份与换机克隆扩展能力（BackupExtensionAbility）：
 * - 备份前先确认隐私同意与库文件存在，避免未同意前意外建库；执行 SQLite WAL 一致性落盘并校验 busy === 0
 * - 换机/云恢复后清理源设备遗留的桌面卡片 ID 并完整遍历校验数据库 integrity_check
 * - 全程依托系统备份恢复框架，应用自身无需申请 ohos.permission.INTERNET 权限
 */
export default class EntryBackupAbility extends BackupExtensionAbility {
  public async onBackup(): Promise<void> {
    Logger.info('EntryBackupAbility', 'onBackup started: flushing SQLite WAL & Preferences');
    const privacyAgreed: boolean = await this.isPrivacyAgreedSafely();
    if (!privacyAgreed) {
      Logger.info('EntryBackupAbility', 'onBackup skipped RDB checkpoint before privacy consent');
      return;
    }
    const checkpointOk: boolean = await this.checkpointRdbSafely();
    await this.flushPreferencesSafely(checkpointOk);
    Logger.info('EntryBackupAbility', `onBackup completed (checkpointOk=${checkpointOk})`);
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

  private hasDatabaseFile(): boolean {
    const dbDir: string = this.context !== undefined && typeof this.context.databaseDir === 'string'
      ? this.context.databaseDir.trim()
      : '';
    if (dbDir.length === 0) {
      // 测试环境或精简上下文未暴露 databaseDir 时放行至 getRdbStore
      return true;
    }
    const normalized: string = dbDir.endsWith('/') ? dbDir.slice(0, dbDir.length - 1) : dbDir;
    const candidateRdb: string = `${normalized}/rdb/${DatabaseSchema.DB_NAME}`;
    const candidateDirect: string = `${normalized}/${DatabaseSchema.DB_NAME}`;
    try {
      return fileIo.accessSync(candidateRdb) || fileIo.accessSync(candidateDirect);
    } catch (_err) {
      return false;
    }
  }

  private async isPrivacyAgreedSafely(): Promise<boolean> {
    try {
      const pref: preferences.Preferences = await preferences.getPreferences(this.context, PREFS_NAME);
      const val: preferences.ValueType = await pref.get(KEY_PRIVACY_AGREED_PREF, false);
      return typeof val === 'boolean' ? val : false;
    } catch (_err) {
      return false;
    }
  }

  private async checkpointRdbSafely(): Promise<boolean> {
    if (!this.hasDatabaseFile()) {
      Logger.info('EntryBackupAbility', 'Database file does not exist yet; skipping checkpoint');
      return false;
    }
    let store: relationalStore.RdbStore | null = null;
    try {
      const config: relationalStore.StoreConfig = {
        name: DatabaseSchema.DB_NAME,
        securityLevel: relationalStore.SecurityLevel.S1
      };
      store = await relationalStore.getRdbStore(this.context, config);
      const rs: relationalStore.ResultSet = await store.querySql('PRAGMA wal_checkpoint(TRUNCATE)');
      try {
        if (rs.goToFirstRow()) {
          const busy: number = rs.getLong(0);
          const logPages: number = rs.getLong(1);
          const checkpointed: number = rs.getLong(2);
          if (busy === 0) {
            Logger.info(
              'EntryBackupAbility',
              `SQLite WAL checkpoint truncated cleanly: busy=${busy}, log=${logPages}, checkpointed=${checkpointed}`
            );
            return true;
          }
          Logger.warn(
            'EntryBackupAbility',
            `SQLite WAL checkpoint incomplete: busy=${busy}, log=${logPages}, checkpointed=${checkpointed}`
          );
          return false;
        }
        return false;
      } finally {
        rs.close();
      }
    } catch (err) {
      Logger.warn(
        'EntryBackupAbility',
        `checkpointRdbSafely skipped: ${Logger.extractErrorMessage(err as Object, 'checkpoint error')}`
      );
      return false;
    } finally {
      if (store !== null) {
        try {
          await store.close();
        } catch (_closeErr) {
          // 忽略关闭异常
        }
      }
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
      Logger.warn(
        'EntryBackupAbility',
        `flushPreferencesSafely skipped: ${Logger.extractErrorMessage(err as Object, 'flush error')}`
      );
    }
  }

  /**
   * 跨设备恢复后清理旧手机绑定的桌面服务卡片 formId 与缓存快照，防止新设备尝试刷新失效卡片
   */
  private async sanitizeRestoredPreferencesSafely(): Promise<void> {
    try {
      await preferences.removePreferencesFromCache(this.context, { name: PREFS_NAME });
      const pref: preferences.Preferences = await preferences.getPreferences(this.context, PREFS_NAME);
      await pref.put(KEY_ACTIVE_FORM_IDS, '');
      await pref.put(KEY_WIDGET_SNAPSHOT, '');
      await pref.flush();
      Logger.info('EntryBackupAbility', 'Cleared stale device-local widget formIds after restore');
    } catch (err) {
      Logger.warn(
        'EntryBackupAbility',
        `sanitizeRestoredPreferencesSafely skipped: ${Logger.extractErrorMessage(err as Object, 'sanitize error')}`
      );
    }
  }

  private async verifyRestoredRdbSafely(): Promise<void> {
    if (!this.hasDatabaseFile()) {
      Logger.info('EntryBackupAbility', 'No restored database file found; skipping integrity_check');
      return;
    }
    let store: relationalStore.RdbStore | null = null;
    try {
      const config: relationalStore.StoreConfig = {
        name: DatabaseSchema.DB_NAME,
        securityLevel: relationalStore.SecurityLevel.S1
      };
      store = await relationalStore.getRdbStore(this.context, config);
      const rs: relationalStore.ResultSet = await store.querySql('PRAGMA integrity_check');
      try {
        let rowCount: number = 0;
        let allOk: boolean = true;
        while (rs.goToNextRow()) {
          rowCount += 1;
          const checkVal: string = rs.getString(0).trim();
          if (checkVal.toLowerCase() !== 'ok') {
            allOk = false;
            Logger.error('EntryBackupAbility', `Restored RDB integrity issue: ${checkVal}`);
          }
        }
        if (rowCount > 0 && allOk) {
          Logger.info('EntryBackupAbility', 'Restored RDB integrity_check=ok');
        } else if (rowCount === 0) {
          Logger.warn('EntryBackupAbility', 'Restored RDB integrity_check returned empty result');
        }
      } finally {
        rs.close();
      }
    } catch (err) {
      Logger.warn(
        'EntryBackupAbility',
        `verifyRestoredRdbSafely skipped: ${Logger.extractErrorMessage(err as Object, 'integrity error')}`
      );
    } finally {
      if (store !== null) {
        try {
          await store.close();
        } catch (_closeErr) {
          // 忽略关闭异常
        }
      }
    }
  }
}
