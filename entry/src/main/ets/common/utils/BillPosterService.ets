import { common } from '@kit.AbilityKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import { UIContext } from '@kit.ArkUI';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { systemShare } from '@kit.ShareKit';
import { AppUpdateHelper } from './AppUpdateHelper';
import { Logger } from './Logger';
import { SharePosterBuilder } from './SharePosterBuilder';

const POSTER_CACHE_DIR_NAME: string = 'share_posters';
const STALE_POSTER_TTL_MS: number = 60 * 60 * 1000; // 1 小时后自动清理旧缓存海报

/**
 * 账单海报图片导出与系统分享服务（零 INTERNET 权限、零 WRITE_IMAGEVIDEO 权限）：
 * - 通过组件快照将已渲染的 poster 卡片打包为高清 PNG
 * - 通过 Share Kit (systemShare) 仅分享图片文件 URI
 * - 配合 ArkUI SaveButton 安全控件写入系统相册
 */
export class BillPosterService {
  public static async capturePosterPngBytes(
    uiContext: UIContext,
    componentId: string
  ): Promise<ArrayBuffer> {
    let pixelMap: image.PixelMap | null = null;
    let imagePacker: image.ImagePacker | null = null;
    try {
      pixelMap = await uiContext.getComponentSnapshot().get(componentId, {
        scale: 2,
        waitUntilRenderFinished: true
      });
      imagePacker = image.createImagePacker();
      const packOpts: image.PackingOption = {
        format: 'image/png',
        quality: 95
      };
      const pngBuffer: ArrayBuffer = await imagePacker.packing(pixelMap, packOpts);
      if (pngBuffer.byteLength === 0) {
        throw new Error('生成的海报图片为空，请稍后重试');
      }
      return pngBuffer;
    } catch (err) {
      const msg: string = Logger.extractErrorMessage(err as Object, '生成海报图片失败');
      Logger.error('BillPosterService', `capturePosterPngBytes failed: ${msg}`);
      throw new Error(msg);
    } finally {
      if (imagePacker !== null) {
        try {
          await imagePacker.release();
        } catch (_releasePackErr) {
          // 忽略打包器释放异常
        }
      }
      if (pixelMap !== null) {
        try {
          await pixelMap.release();
        } catch (_releasePxErr) {
          // 忽略 PixelMap 释放异常
        }
      }
    }
  }

  public static async sharePosterImage(
    uiContext: UIContext,
    context: common.UIAbilityContext,
    componentId: string,
    fileNameStem: string,
    shareTitle: string
  ): Promise<void> {
    const pngBytes: ArrayBuffer = await BillPosterService.capturePosterPngBytes(uiContext, componentId);
    await BillPosterService.sharePosterBytes(context, pngBytes, fileNameStem, shareTitle);
  }

  public static async sharePosterBytes(
    context: common.UIAbilityContext,
    pngBytes: ArrayBuffer,
    fileNameStem: string,
    shareTitle: string
  ): Promise<void> {
    const posterPath: string = BillPosterService.writePosterToCache(context, fileNameStem, pngBytes);
    const posterUri: string = fileUri.getUriFromPath(posterPath);

    AppUpdateHelper.beginSuppressNextLock();
    try {
      const safeTitle: string = shareTitle.trim().length > 0 ? shareTitle.trim().slice(0, 40) : '记一笔账海报';
      const shareData: systemShare.SharedData = new systemShare.SharedData({
        utd: utd.UniformDataType.PNG,
        uri: posterUri,
        title: safeTitle
      });
      const controller: systemShare.ShareController = new systemShare.ShareController(shareData);
      await controller.show(context, {
        previewMode: systemShare.SharePreviewMode.DETAIL,
        selectionMode: systemShare.SelectionMode.SINGLE
      });
      Logger.info('BillPosterService', `Opened system share sheet for poster: ${fileNameStem}.png`);
    } catch (err) {
      AppUpdateHelper.endSuppressNextLock();
      const msg: string = Logger.extractErrorMessage(err as Object, '调起系统分享面板失败');
      Logger.error('BillPosterService', `sharePosterBytes failed: ${msg}`);
      throw new Error(msg);
    }
  }

  /**
   * 需在 ArkUI SaveButton 安全控件授权回调（SAVE_BUTTON_CLICK_SUCCESS）内调用
   */
  public static async savePosterToGallery(
    uiContext: UIContext,
    context: common.UIAbilityContext,
    componentId: string,
    fileNameStem: string
  ): Promise<string> {
    const pngBytes: ArrayBuffer = await BillPosterService.capturePosterPngBytes(uiContext, componentId);
    return await BillPosterService.savePosterBytesToGallery(context, pngBytes, fileNameStem);
  }

  public static async savePosterBytesToGallery(
    context: common.UIAbilityContext,
    pngBytes: ArrayBuffer,
    fileNameStem: string
  ): Promise<string> {
    const safeTitle: string = SharePosterBuilder.sanitizeFileNameStem(fileNameStem);
    try {
      const helper: photoAccessHelper.PhotoAccessHelper = photoAccessHelper.getPhotoAccessHelper(context);
      const assetUri: string = await helper.createAsset(photoAccessHelper.PhotoType.IMAGE, 'png', {
        title: safeTitle
      });
      BillPosterService.writeBufferToMediaUri(assetUri, pngBytes);
      Logger.info('BillPosterService', `Saved poster to gallery: ${safeTitle}.png`);
      return `${safeTitle}.png`;
    } catch (err) {
      const msg: string = Logger.extractErrorMessage(err as Object, '保存海报到相册失败');
      Logger.error('BillPosterService', `savePosterBytesToGallery failed: ${msg}`);
      throw new Error(msg);
    }
  }

  private static writePosterToCache(
    context: common.UIAbilityContext,
    fileNameStem: string,
    pngBytes: ArrayBuffer
  ): string {
    const baseCache: string = context.cacheDir;
    const normalizedBase: string = baseCache.endsWith('/') ? baseCache.slice(0, baseCache.length - 1) : baseCache;
    const dirPath: string = `${normalizedBase}/${POSTER_CACHE_DIR_NAME}`;
    BillPosterService.ensureDir(dirPath);
    BillPosterService.cleanupStalePosters(dirPath);

    const safeStem: string = SharePosterBuilder.sanitizeFileNameStem(fileNameStem);
    const uniquePath: string = `${dirPath}/${safeStem}_${Date.now()}.png`;
    BillPosterService.writeBufferToSandboxPath(uniquePath, pngBytes);
    return uniquePath;
  }

  private static writeBufferToSandboxPath(targetPath: string, buffer: ArrayBuffer): void {
    const file: fileIo.File = fileIo.openSync(
      targetPath,
      fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC
    );
    try {
      BillPosterService.writeFullBuffer(file.fd, buffer);
    } finally {
      fileIo.closeSync(file);
    }
  }

  private static writeBufferToMediaUri(assetUri: string, buffer: ArrayBuffer): void {
    const file: fileIo.File = fileIo.openSync(
      assetUri,
      fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE
    );
    try {
      fileIo.truncateSync(file.fd);
      BillPosterService.writeFullBuffer(file.fd, buffer);
    } finally {
      fileIo.closeSync(file);
    }
  }

  private static writeFullBuffer(fd: number, buffer: ArrayBuffer): void {
    let writtenTotal: number = 0;
    while (writtenTotal < buffer.byteLength) {
      const remaining: number = buffer.byteLength - writtenTotal;
      const written: number = fileIo.writeSync(fd, buffer, {
        offset: writtenTotal,
        length: remaining
      });
      if (written <= 0) {
        throw new Error('海报图片写入不完整，请检查剩余存储空间');
      }
      writtenTotal += written;
    }
  }

  private static ensureDir(dirPath: string): void {
    try {
      if (fileIo.accessSync(dirPath)) {
        return;
      }
    } catch (_err) {
      // 目录不存在，继续创建
    }
    try {
      fileIo.mkdirSync(dirPath);
    } catch (mkdirErr) {
      try {
        if (fileIo.accessSync(dirPath)) {
          return;
        }
      } catch (_recheckErr) {
        // 忽略二次探测异常，抛出原始创建错误
      }
      throw new Error(Logger.extractErrorMessage(mkdirErr as Object, '创建海报缓存目录失败'));
    }
  }

  private static cleanupStalePosters(dirPath: string): void {
    try {
      const names: string[] = fileIo.listFileSync(dirPath);
      const nowMs: number = Date.now();
      for (let i: number = 0; i < names.length; i++) {
        const fullPath: string = `${dirPath}/${names[i]}`;
        try {
          const stat: fileIo.Stat = fileIo.statSync(fullPath);
          const mtimeMs: number = stat.mtime > 1e12 ? stat.mtime : stat.mtime * 1000;
          if (nowMs - mtimeMs > STALE_POSTER_TTL_MS) {
            fileIo.unlinkSync(fullPath);
          }
        } catch (_itemErr) {
          // 忽略单个过期文件清理失败
        }
      }
    } catch (_listErr) {
      // 忽略缓存目录扫描失败
    }
  }
}
