import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN: number = 0x2026;
const TAG: string = 'JiYiBiLedger';

/**
 * 统一日志工具，封装 HarmonyOS hilog
 */
export class Logger {
  public static info(moduleName: string, message: string): void {
    hilog.info(DOMAIN, TAG, '[%{public}s] %{public}s', moduleName, message);
  }

  public static warn(moduleName: string, message: string): void {
    hilog.warn(DOMAIN, TAG, '[%{public}s] %{public}s', moduleName, message);
  }

  public static error(moduleName: string, message: string): void {
    hilog.error(DOMAIN, TAG, '[%{public}s] %{public}s', moduleName, message);
  }

  public static debug(moduleName: string, message: string): void {
    hilog.debug(DOMAIN, TAG, '[%{public}s] %{public}s', moduleName, message);
  }
}
