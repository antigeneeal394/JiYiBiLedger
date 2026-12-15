import { BackupExtensionAbility, BundleVersion } from '@kit.CoreFileKit';
import { Logger } from '../common/utils/Logger';

/**
 * 系统应用备份与恢复扩展能力
 */
export default class EntryBackupAbility extends BackupExtensionAbility {
  public async onBackup(): Promise<void> {
    Logger.info('EntryBackupAbility', 'onBackup invoked');
  }

  public async onRestore(bundleVersion: BundleVersion): Promise<void> {
    Logger.info('EntryBackupAbility', `onRestore bundleVersion=${bundleVersion.name}`);
  }
}
