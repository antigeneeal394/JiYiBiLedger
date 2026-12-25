import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { AppConstants } from '../constants/AppConstants';
import { Logger } from './Logger';

const MAX_IMPORT_BYTES: number = 20 * 1024 * 1024; // 20 MB 防护上限

/**
 * 本地文件读写服务：通过系统 DocumentViewPicker 导出/导入 JSON 备份与 CSV 账单
 * 无需额外存储权限，自动规避调用系统选择器导致的误锁屏
 */
export class BackupFileService {
  public static async saveTextFile(
    context: common.UIAbilityContext,
    fileName: string,
    content: string,
    fileSuffixChoices: string[],
    errorFallback: string,
    logTag: string = 'BackupFileService'
  ): Promise<boolean> {
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_SUPPRESS_NEXT_LOCK, true);
    try {
      const saveOptions: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
      saveOptions.newFileNames = [fileName];
      saveOptions.fileSuffixChoices = fileSuffixChoices;

      const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
      const uris: string[] = await documentPicker.save(saveOptions);
      if (uris.length === 0) {
        AppStorage.setOrCreate<boolean>(AppConstants.KEY_SUPPRESS_NEXT_LOCK, false);
        return false;
      }

      const file: fileIo.File = fileIo.openSync(
        uris[0],
        fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC
      );
      try {
        fileIo.writeSync(file.fd, content);
      } finally {
        fileIo.closeSync(file);
      }
      Logger.info(logTag, `Saved file: ${fileName}`);
      return true;
    } catch (err) {
      AppStorage.setOrCreate<boolean>(AppConstants.KEY_SUPPRESS_NEXT_LOCK, false);
      const error: BusinessError = err as BusinessError;
      Logger.error(logTag, `saveTextFile failed: code=${error.code}, msg=${error.message}`);
      throw new Error(error.message || errorFallback);
    }
  }

  public static async saveJsonBackup(
    context: common.UIAbilityContext,
    fileName: string,
    jsonContent: string
  ): Promise<boolean> {
    return await BackupFileService.saveTextFile(
      context,
      fileName,
      jsonContent,
      ['记一笔账备份文件|.json'],
      '导出 JSON 备份文件失败',
      'BackupFileService'
    );
  }

  public static async pickAndReadJsonBackup(context: common.UIAbilityContext): Promise<string | null> {
    return await BackupFileService.pickAndReadTextFile(context, ['.json']);
  }

  public static async pickAndReadCsvStatement(context: common.UIAbilityContext): Promise<string | null> {
    return await BackupFileService.pickAndReadTextFile(context, ['.csv', '.txt']);
  }

  private static async pickAndReadTextFile(
    context: common.UIAbilityContext,
    suffixFilters: string[]
  ): Promise<string | null> {
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_SUPPRESS_NEXT_LOCK, true);
    try {
      const selectOptions: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
      selectOptions.maxSelectNumber = 1;
      selectOptions.fileSuffixFilters = suffixFilters;

      const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
      const uris: string[] = await documentPicker.select(selectOptions);
      if (uris.length === 0) {
        AppStorage.setOrCreate<boolean>(AppConstants.KEY_SUPPRESS_NEXT_LOCK, false);
        return null;
      }
      return BackupFileService.readUtf8TextFromUri(uris[0]);
    } catch (err) {
      AppStorage.setOrCreate<boolean>(AppConstants.KEY_SUPPRESS_NEXT_LOCK, false);
      const error: BusinessError = err as BusinessError;
      Logger.error('BackupFileService', `pickAndReadTextFile failed: code=${error.code}, msg=${error.message}`);
      throw new Error(error.message || '读取本地文件失败');
    }
  }

  private static readUtf8TextFromUri(uri: string): string {
    const file: fileIo.File = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
    try {
      const stat: fileIo.Stat = fileIo.statSync(file.fd);
      if (stat.size <= 0) {
        return '';
      }
      if (stat.size > MAX_IMPORT_BYTES) {
        throw new Error('所选文件超过 20MB 限制，请确认文件是否正确');
      }
      const buffer: ArrayBuffer = new ArrayBuffer(stat.size);
      const bytesRead: number = fileIo.readSync(file.fd, buffer);
      const bytes: Uint8Array = new Uint8Array(buffer, 0, bytesRead);
      const decoder: util.TextDecoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
      return decoder.decodeToString(bytes, { stream: false });
    } finally {
      fileIo.closeSync(file);
    }
  }
}
