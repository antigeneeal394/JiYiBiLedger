import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN: number = 0x2026;
const TAG: string = 'JiYiBiLedger';

/**
 * 统一日志工具，封装 HarmonyOS hilog
 */
export class Logger {
  public static info(moduleName: string, message: string): void {
    hilog.info(DOMAIN, TAG, '[%{public}s] %{private}s', moduleName, message);
  }

  public static warn(moduleName: string, message: string): void {
    hilog.warn(DOMAIN, TAG, '[%{public}s] %{private}s', moduleName, message);
  }

  public static error(moduleName: string, message: string): void {
    hilog.error(DOMAIN, TAG, '[%{public}s] %{private}s', moduleName, message);
  }

  public static debug(moduleName: string, message: string): void {
    hilog.debug(DOMAIN, TAG, '[%{public}s] %{private}s', moduleName, message);
  }

  public static extractErrorMessage(err: Object | null | undefined, fallback: string): string {
    if (err === null || err === undefined) {
      return fallback;
    }
    if (err instanceof Error && err.message.length > 0) {
      const be: BusinessError = err as BusinessError;
      if (typeof be.code === 'number' && be.code !== 0) {
        return `${err.message} (code=${be.code})`;
      }
      return err.message;
    }
    const be: BusinessError = err as BusinessError;
    const codeText: string = typeof be.code === 'number' ? `code=${be.code}` : '';
    const msgText: string = typeof be.message === 'string' && be.message.length > 0 ? be.message : '';
    if (msgText.length > 0 && codeText.length > 0) {
      return `${msgText} (${codeText})`;
    }
    if (msgText.length > 0) {
      return msgText;
    }
    if (codeText.length > 0) {
      return `${fallback} (${codeText})`;
    }
    return fallback;
  }
}
