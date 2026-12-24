import { common } from '@kit.AbilityKit';
import { BackupFileService } from './BackupFileService';

/**
 * 通过系统 DocumentViewPicker 导出 CSV 文件，无需额外存储权限
 */
export class CsvFileExporter {
  public static async saveCsvFile(
    context: common.UIAbilityContext,
    fileName: string,
    csvContent: string
  ): Promise<boolean> {
    return await BackupFileService.saveTextFile(
      context,
      fileName,
      csvContent,
      ['CSV 账单文件|.csv'],
      '导出 CSV 文件失败',
      'CsvFileExporter'
    );
  }
}
