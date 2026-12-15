import { common } from '@kit.AbilityKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { AppConstants } from '../constants/AppConstants';
import { Logger } from './Logger';

/**
 * 通过系统 DocumentViewPicker 导出 CSV 文件，无需额外存储权限
 */
export class CsvFileExporter {
  public static async saveCsvFile(
    context: common.UIAbilityContext,
    fileName: string,
    csvContent: string
  ): Promise<boolean> {
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_SUPPRESS_NEXT_LOCK, true);
    try {
      const saveOptions: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
      saveOptions.newFileNames = [fileName];
      saveOptions.fileSuffixChoices = ['CSV 账单文件|.csv'];

      const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
      const uris: string[] = await documentPicker.save(saveOptions);
      if (uris.length === 0) {
        return false;
      }

      const targetUri: string = uris[0];
      const file: fileIo.File = fileIo.openSync(
        targetUri,
        fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC
      );
      try {
        fileIo.writeSync(file.fd, csvContent);
      } finally {
        fileIo.closeSync(file);
      }
      Logger.info('CsvFileExporter', `Exported CSV successfully: ${fileName}`);
      return true;
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.error('CsvFileExporter', `Export failed: code=${error.code}, msg=${error.message}`);
      throw new Error(error.message || '导出 CSV 文件失败');
    }
  }
}
