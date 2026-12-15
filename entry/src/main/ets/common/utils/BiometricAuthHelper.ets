import { BusinessError } from '@kit.BasicServicesKit';
import { userAuth } from '@kit.UserAuthenticationKit';
import { Logger } from './Logger';

/**
 * 鸿蒙原生生物识别与锁屏口令身份认证封装（@kit.UserAuthenticationKit）
 * 支持自动降级：人脸识别 -> 指纹识别 -> 锁屏口令
 */
export class BiometricAuthHelper {
  public static getAvailableAuthTypes(): userAuth.UserAuthType[] {
    const candidates: userAuth.UserAuthType[] = [
      userAuth.UserAuthType.FACE,
      userAuth.UserAuthType.FINGERPRINT,
      userAuth.UserAuthType.PIN
    ];
    const supported: userAuth.UserAuthType[] = [];
    for (let i: number = 0; i < candidates.length; i++) {
      try {
        userAuth.getAvailableStatus(candidates[i], userAuth.AuthTrustLevel.ATL1);
        supported.push(candidates[i]);
      } catch (_err) {
        // 该设备未录入或不支持此认证方式，自动尝试下一种
      }
    }
    return supported;
  }

  public static isDeviceAuthSupported(): boolean {
    return BiometricAuthHelper.getAvailableAuthTypes().length > 0;
  }

  public static authenticate(title: string = '验证身份以解锁记一笔账'): Promise<boolean> {
    return new Promise<boolean>((resolve: (ok: boolean) => void) => {
      const authTypes: userAuth.UserAuthType[] = BiometricAuthHelper.getAvailableAuthTypes();
      if (authTypes.length === 0) {
        Logger.warn('BiometricAuthHelper', 'No biometric or PIN auth enrolled on device');
        resolve(false);
        return;
      }

      const challenge: Uint8Array = new Uint8Array(16);
      for (let i: number = 0; i < challenge.length; i++) {
        challenge[i] = Math.floor(Math.random() * 256);
      }

      const authParam: userAuth.AuthParam = {
        challenge: challenge,
        authType: authTypes,
        authTrustLevel: userAuth.AuthTrustLevel.ATL1
      };
      const widgetParam: userAuth.WidgetParam = {
        title: title
      };

      try {
        const instance: userAuth.UserAuthInstance = userAuth.getUserAuthInstance(authParam, widgetParam);
        let settled: boolean = false;
        const finish: (ok: boolean) => void = (ok: boolean): void => {
          if (settled) {
            return;
          }
          settled = true;
          try {
            instance.off('result');
          } catch (_e) {
            // 忽略取消订阅异常
          }
          resolve(ok);
        };

        instance.on('result', {
          onResult(result: userAuth.UserAuthResult): void {
            const ok: boolean = result.result === userAuth.UserAuthResultCode.SUCCESS;
            Logger.info('BiometricAuthHelper', `Auth result code=${result.result}, success=${ok}`);
            finish(ok);
          }
        });
        instance.start();
      } catch (err) {
        const error: BusinessError = err as BusinessError;
        Logger.error('BiometricAuthHelper', `authenticate failed: code=${error.code}, msg=${error.message}`);
        resolve(false);
      }
    });
  }
}
