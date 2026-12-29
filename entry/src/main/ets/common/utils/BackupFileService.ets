import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { fileIo, picker } from '@kit.CoreFileKit';
import { AppUpdateHelper } from './AppUpdateHelper';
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
    AppUpdateHelper.beginSuppressNextLock();
    try {
      const saveOptions: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
      saveOptions.newFileNames = [fileName];
      saveOptions.fileSuffixChoices = fileSuffixChoices;

      const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
      const uris: string[] = await documentPicker.save(saveOptions);
      if (uris.length === 0) {
        AppUpdateHelper.endSuppressNextLock();
        return false;
      }

      const file: fileIo.File = fileIo.openSync(
        uris[0],
        fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC
      );
      try {
        const encoder: util.TextEncoder = new util.TextEncoder();
        const encoded: Uint8Array = encoder.encodeInto(content);
        const backingBuffer: ArrayBuffer = encoded.buffer as ArrayBuffer;
        const rawBuffer: ArrayBuffer =
          (encoded.byteOffset === 0 && encoded.byteLength === backingBuffer.byteLength)
            ? backingBuffer
            : backingBuffer.slice(encoded.byteOffset, encoded.byteOffset + encoded.byteLength);
        let writtenTotal: number = 0;
        while (writtenTotal < rawBuffer.byteLength) {
          // HarmonyOS fileIo.writeSync 的 options.offset 为文件偏移而非缓冲区偏移，部分写入后必须切片剩余缓冲区
          const chunk: ArrayBuffer = writtenTotal === 0 ? rawBuffer : rawBuffer.slice(writtenTotal);
          const written: number = fileIo.writeSync(file.fd, chunk, {
            offset: writtenTotal,
            length: chunk.byteLength
          });
          if (written <= 0) {
            throw new Error('文件写入不完整，请检查剩余存储空间');
          }
          writtenTotal += written;
        }
      } finally {
        fileIo.closeSync(file);
      }
      Logger.info(logTag, `Saved file: ${fileName}`);
      return true;
    } catch (err) {
      AppUpdateHelper.endSuppressNextLock();
      const msg: string = Logger.extractErrorMessage(err as Object, errorFallback);
      Logger.error(logTag, `saveTextFile failed: ${msg}`);
      throw new Error(msg);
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
    return await BackupFileService.pickAndReadTextFile(context, ['.json'], false);
  }

  public static async pickAndReadCsvStatement(context: common.UIAbilityContext): Promise<string | null> {
    return await BackupFileService.pickAndReadTextFile(context, ['.csv', '.txt'], true);
  }

  private static async pickAndReadTextFile(
    context: common.UIAbilityContext,
    suffixFilters: string[],
    allowGbkFallback: boolean
  ): Promise<string | null> {
    AppUpdateHelper.beginSuppressNextLock();
    try {
      const selectOptions: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
      selectOptions.maxSelectNumber = 1;
      selectOptions.fileSuffixFilters = suffixFilters;

      const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
      const uris: string[] = await documentPicker.select(selectOptions);
      if (uris.length === 0) {
        AppUpdateHelper.endSuppressNextLock();
        return null;
      }
      return BackupFileService.readTextFromUri(uris[0], allowGbkFallback);
    } catch (err) {
      AppUpdateHelper.endSuppressNextLock();
      const msg: string = Logger.extractErrorMessage(err as Object, '读取本地文件失败');
      Logger.error('BackupFileService', `pickAndReadTextFile failed: ${msg}`);
      throw new Error(msg);
    }
  }

  private static readTextFromUri(uri: string, allowGbkFallback: boolean): string {
    const file: fileIo.File = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
    try {
      const chunks: Uint8Array[] = [];
      let totalRead: number = 0;
      const chunkSize: number = 64 * 1024;
      while (totalRead <= MAX_IMPORT_BYTES) {
        const buffer: ArrayBuffer = new ArrayBuffer(chunkSize);
        const bytesRead: number = fileIo.readSync(file.fd, buffer);
        if (bytesRead <= 0) {
          break;
        }
        totalRead += bytesRead;
        if (totalRead > MAX_IMPORT_BYTES) {
          throw new Error('所选文件超过 20MB 限制，请确认文件是否正确');
        }
        chunks.push(new Uint8Array(buffer, 0, bytesRead));
      }
      if (totalRead <= 0) {
        return '';
      }
      const bytes: Uint8Array = new Uint8Array(totalRead);
      let offset: number = 0;
      for (let i: number = 0; i < chunks.length; i++) {
        bytes.set(chunks[i], offset);
        offset += chunks[i].byteLength;
      }
      if (allowGbkFallback) {
        try {
          const utf8Strict: util.TextDecoder = util.TextDecoder.create('utf-8', { fatal: true, ignoreBOM: true });
          return utf8Strict.decodeToString(bytes, { stream: false });
        } catch (_utfErr) {
          try {
            const gbkDecoder: util.TextDecoder = util.TextDecoder.create('gb18030', { ignoreBOM: true });
            return gbkDecoder.decodeToString(bytes, { stream: false });
          } catch (_gbkErr) {
            const utf8Fallback: util.TextDecoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
            return utf8Fallback.decodeToString(bytes, { stream: false });
          }
        }
      }
      const decoder: util.TextDecoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
      return decoder.decodeToString(bytes, { stream: false });
    } finally {
      fileIo.closeSync(file);
    }
  }
}
