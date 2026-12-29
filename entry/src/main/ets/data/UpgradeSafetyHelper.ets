import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { fileIo } from '@kit.CoreFileKit';
import { AppConstants } from '../common/constants/AppConstants';
import { BackupUtils } from '../common/utils/BackupUtils';
import { Logger } from '../common/utils/Logger';
import { AccountItem } from '../model/AccountModel';
import { RecurringRuleItem } from '../model/RecurringModel';
import { LedgerOverview } from '../model/StatisticsModel';
import { LedgerRepository } from './LedgerRepository';
import { PreferencesManager } from './PreferencesManager';
import { RdbHelper } from './RdbHelper';

const SAFETY_BACKUP_FILENAME: string = 'jiyibi_upgrade_safety_backup.json';
const SAFETY_BACKUP_TMP_SUFFIX: string = '.tmp';
const MAX_SAFETY_BACKUP_BYTES: number = 20 * 1024 * 1024;
const PERIODIC_SAFETY_BACKUP_INTERVAL_MS: number = 24 * 60 * 60 * 1000;
const PRESET_ACCOUNT_COUNT: number = 5;

export interface UpgradeGuardResult {
  previousVersionCode: number;
  currentVersionCode: number;
  isAppUpgrade: boolean;
  hasExistingUserData: boolean;
  snapshotWritten: boolean;
  snapshotPath: string;
  integrityOk: boolean;
}

/**
 * 版本覆盖升级数据保护助手：
 * 1. 通过 versionCode 追踪识别「首次安装」与「覆盖更新」，版本只升不降
 * 2. 检测到版本升级或超过 24 小时且账本存在真实数据时，在应用私有 filesDir 原子写入全量 JSON 安全快照（.tmp + renameSync）
 *    该目录已被 backup_config.json 纳入系统云备份与换机克隆范围，形成「本地快照 + SQLite 迁移前备份 + 系统云备份」三重保护
 * 3. 提供严格校验的一键读取能力，供用户极端情况下从本机最新安全快照无损恢复
 */
export class UpgradeSafetyHelper {
  private static writeQueue: Promise<void> = Promise.resolve();

  public static getSafetyBackupPath(context: common.Context): string {
    const dir: string = context.filesDir !== undefined ? context.filesDir.trim() : '';
    if (dir.length === 0) {
      return '';
    }
    const normalizedDir: string = dir.endsWith('/') ? dir.slice(0, dir.length - 1) : dir;
    return `${normalizedDir}/${SAFETY_BACKUP_FILENAME}`;
  }

  public static hasLocalSafetyBackup(context: common.Context): boolean {
    const targetPath: string = UpgradeSafetyHelper.getSafetyBackupPath(context);
    if (targetPath.length === 0) {
      return false;
    }
    try {
      return fileIo.accessSync(targetPath);
    } catch (_err) {
      return false;
    }
  }

  public static deleteLocalSafetyBackup(context: common.Context): boolean {
    const targetPath: string = UpgradeSafetyHelper.getSafetyBackupPath(context);
    if (targetPath.length === 0) {
      return false;
    }
    try {
      if (!fileIo.accessSync(targetPath)) {
        return false;
      }
      fileIo.unlinkSync(targetPath);
      Logger.info('UpgradeSafetyHelper', `Deleted local safety backup: ${SAFETY_BACKUP_FILENAME}`);
      return true;
    } catch (err) {
      Logger.warn(
        'UpgradeSafetyHelper',
        `Delete safety backup skipped: ${Logger.extractErrorMessage(err as Object, 'unlink error')}`
      );
      return false;
    }
  }

  public static readLocalSafetyBackup(context: common.Context): string | null {
    const targetPath: string = UpgradeSafetyHelper.getSafetyBackupPath(context);
    if (targetPath.length === 0 || !UpgradeSafetyHelper.hasLocalSafetyBackup(context)) {
      return null;
    }
    let file: fileIo.File;
    try {
      file = fileIo.openSync(targetPath, fileIo.OpenMode.READ_ONLY);
    } catch (err) {
      Logger.warn(
        'UpgradeSafetyHelper',
        `Open safety backup failed: ${Logger.extractErrorMessage(err as Object, 'open error')}`
      );
      return null;
    }
    try {
      const stat: fileIo.Stat = fileIo.statSync(file.fd);
      if (stat.size <= 0 || stat.size > MAX_SAFETY_BACKUP_BYTES) {
        return null;
      }
      const chunks: Uint8Array[] = [];
      let totalRead: number = 0;
      const chunkSize: number = 64 * 1024;
      while (totalRead < MAX_SAFETY_BACKUP_BYTES) {
        const buffer: ArrayBuffer = new ArrayBuffer(chunkSize);
        const bytesRead: number = fileIo.readSync(file.fd, buffer);
        if (bytesRead <= 0) {
          break;
        }
        totalRead += bytesRead;
        if (totalRead > MAX_SAFETY_BACKUP_BYTES) {
          return null;
        }
        chunks.push(new Uint8Array(buffer, 0, bytesRead));
      }
      if (totalRead <= 0) {
        return null;
      }
      const combined: Uint8Array = new Uint8Array(totalRead);
      let offset: number = 0;
      for (let i: number = 0; i < chunks.length; i++) {
        combined.set(chunks[i], offset);
        offset += chunks[i].byteLength;
      }
      const decoder: util.TextDecoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
      return decoder.decodeToString(combined, { stream: false });
    } catch (err) {
      Logger.warn(
        'UpgradeSafetyHelper',
        `Read safety backup failed: ${Logger.extractErrorMessage(err as Object, 'read error')}`
      );
      return null;
    } finally {
      fileIo.closeSync(file);
    }
  }

  /**
   * 立即原子生成一份本机安全快照（串行化写入，供版本升级自动触发、每日保护及导入覆盖前自动兜底调用）
   */
  public static async createLocalSafetyBackupNow(
    context: common.Context,
    nowMs: number = Date.now()
  ): Promise<boolean> {
    if (!RdbHelper.getInstance().isReady()) {
      return false;
    }
    const targetPath: string = UpgradeSafetyHelper.getSafetyBackupPath(context);
    if (targetPath.length === 0) {
      return false;
    }
    let ok: boolean = false;
    const task: Promise<void> = UpgradeSafetyHelper.writeQueue.then(async () => {
      try {
        const jsonText: string = await LedgerRepository.getInstance().exportBackupJson();
        const encoder: util.TextEncoder = new util.TextEncoder();
        const encoded: Uint8Array = encoder.encodeInto(jsonText);
        if (encoded.byteLength > MAX_SAFETY_BACKUP_BYTES) {
          Logger.warn('UpgradeSafetyHelper', `Safety backup exceeds ${MAX_SAFETY_BACKUP_BYTES} bytes cap`);
          return;
        }
        // 落盘前先做结构自检，确保存入的快照一定可被完整解析恢复
        BackupUtils.parseBackup(jsonText);
        UpgradeSafetyHelper.writeAtomicTextFile(targetPath, jsonText);
        await PreferencesManager.getInstance().setLastUpgradeBackupAt(nowMs);
        Logger.info('UpgradeSafetyHelper', `Atomic local safety backup updated: ${SAFETY_BACKUP_FILENAME}`);
        ok = true;
      } catch (err) {
        Logger.warn(
          'UpgradeSafetyHelper',
          `createLocalSafetyBackupNow skipped: ${Logger.extractErrorMessage(err as Object, 'write error')}`
        );
      }
    });
    UpgradeSafetyHelper.writeQueue = task.catch(() => {});
    await task;
    return ok;
  }

  /**
   * 启动期升级守卫：识别老版本升级 / 老用户已有数据，自动校验数据库完整性并留存安全快照
   */
  public static async runPreUpgradeGuard(
    context: common.Context,
    nowMs: number = Date.now()
  ): Promise<UpgradeGuardResult> {
    const prefs: PreferencesManager = PreferencesManager.getInstance();
    const repo: LedgerRepository = LedgerRepository.getInstance();
    const currentVersionCode: number = AppConstants.APP_VERSION_CODE;
    const previousVersionCode: number = await prefs.getLastAppVersionCode();
    const targetPath: string = UpgradeSafetyHelper.getSafetyBackupPath(context);

    const overview: LedgerOverview = await repo.getLedgerOverview();
    const rules: RecurringRuleItem[] = await repo.getRecurringRules();
    const accounts: AccountItem[] = await repo.getAccounts();
    const hasCustomBudgetOrCategory: boolean = await repo.hasBudgetsOrCustomCategories();
    let hasNonZeroBalance: boolean = false;
    for (let i: number = 0; i < accounts.length; i++) {
      if (Math.abs(accounts[i].balance) > 0.005) {
        hasNonZeroBalance = true;
        break;
      }
    }
    const hasCustomAccountCount: boolean = accounts.length > 0 && accounts.length !== PRESET_ACCOUNT_COUNT;
    const hasExistingUserData: boolean =
      overview.totalRecordCount > 0 ||
      rules.length > 0 ||
      hasNonZeroBalance ||
      hasCustomAccountCount ||
      hasCustomBudgetOrCategory;

    const isAppUpgrade: boolean =
      (previousVersionCode > 0 && previousVersionCode < currentVersionCode) ||
      (previousVersionCode === 0 && hasExistingUserData);

    const integrityOk: boolean = await RdbHelper.getInstance().verifyIntegrity();
    const lastBackupAt: number = await prefs.getLastUpgradeBackupAt();
    const snapshotExists: boolean = UpgradeSafetyHelper.hasLocalSafetyBackup(context);
    const shouldRefreshPeriodic: boolean =
      !snapshotExists || lastBackupAt <= 0 || (nowMs - lastBackupAt) >= PERIODIC_SAFETY_BACKUP_INTERVAL_MS;

    let snapshotWritten: boolean = false;
    if (hasExistingUserData && integrityOk && (isAppUpgrade || shouldRefreshPeriodic)) {
      snapshotWritten = await UpgradeSafetyHelper.createLocalSafetyBackupNow(context, nowMs);
    }

    if (currentVersionCode > previousVersionCode) {
      await prefs.setLastAppVersionCode(currentVersionCode);
    }

    if (isAppUpgrade) {
      Logger.info(
        'UpgradeSafetyHelper',
        `Detected app upgrade ${previousVersionCode}->${currentVersionCode}, integrityOk=${integrityOk}, snapshotWritten=${snapshotWritten}`
      );
    }

    return {
      previousVersionCode: previousVersionCode,
      currentVersionCode: currentVersionCode,
      isAppUpgrade: isAppUpgrade,
      hasExistingUserData: hasExistingUserData,
      snapshotWritten: snapshotWritten,
      snapshotPath: targetPath,
      integrityOk: integrityOk
    };
  }

  private static writeAtomicTextFile(targetPath: string, content: string): void {
    const tmpPath: string = `${targetPath}.${Date.now()}.${Math.floor(Math.random() * 100000)}${SAFETY_BACKUP_TMP_SUFFIX}`;
    const encoder: util.TextEncoder = new util.TextEncoder();
    const encoded: Uint8Array = encoder.encodeInto(content);
    const backingBuffer: ArrayBuffer = encoded.buffer as ArrayBuffer;
    const rawBuffer: ArrayBuffer =
      (encoded.byteOffset === 0 && encoded.byteLength === backingBuffer.byteLength)
        ? backingBuffer
        : backingBuffer.slice(encoded.byteOffset, encoded.byteOffset + encoded.byteLength);
    const file: fileIo.File = fileIo.openSync(
      tmpPath,
      fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC
    );
    let closed: boolean = false;
    try {
      let writtenTotal: number = 0;
      while (writtenTotal < rawBuffer.byteLength) {
        // HarmonyOS fileIo.writeSync 的 options.offset 为文件偏移而非缓冲区偏移，部分写入后必须切片剩余缓冲区
        const chunk: ArrayBuffer = writtenTotal === 0 ? rawBuffer : rawBuffer.slice(writtenTotal);
        const written: number = fileIo.writeSync(file.fd, chunk, {
          offset: writtenTotal,
          length: chunk.byteLength
        });
        if (written <= 0) {
          throw new Error('安全快照写入不完整，请检查剩余存储空间');
        }
        writtenTotal += written;
      }
      try {
        fileIo.fsyncSync(file.fd);
      } catch (_fsyncErr) {
        // 部分虚拟文件系统不支持 fsync，忽略即可
      }
      fileIo.closeSync(file);
      closed = true;
      fileIo.renameSync(tmpPath, targetPath);
    } catch (err) {
      if (!closed) {
        try {
          fileIo.closeSync(file);
        } catch (_closeErr) {
          // 可能已关闭
        }
      }
      try {
        fileIo.unlinkSync(tmpPath);
      } catch (_unlinkErr) {
        // 清理临时文件失败忽略
      }
      throw err instanceof Error ? err : new Error(Logger.extractErrorMessage(err as Object, 'write failed'));
    }
  }
}
