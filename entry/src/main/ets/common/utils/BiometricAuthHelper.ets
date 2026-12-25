import { BusinessError } from '@kit.BasicServicesKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { userAuth } from '@kit.UserAuthenticationKit';
import { Logger } from './Logger';

export enum DeviceAuthStatus {
  AVAILABLE = 'available',
  NOT_ENROLLED = 'not_enrolled',
  ERROR_OR_LOCKED = 'error_or_locked'
}

const AUTH_TIMEOUT_MS: number = 60000;

/**
 * 鸿蒙原生生物识别与锁屏口令身份认证封装（@kit.UserAuthenticationKit + @kit.CryptoArchitectureKit）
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

  public static getAuthAvailability(): DeviceAuthStatus {
    const candidates: userAuth.UserAuthType[] = [
      userAuth.UserAuthType.FACE,
      userAuth.UserAuthType.FINGERPRINT,
      userAuth.UserAuthType.PIN
    ];
    let sawErrorOrLock: boolean = false;
    for (let i: number = 0; i < candidates.length; i++) {
      try {
        userAuth.getAvailableStatus(candidates[i], userAuth.AuthTrustLevel.ATL1);
        return DeviceAuthStatus.AVAILABLE;
      } catch (err) {
        const error: BusinessError = err as BusinessError;
        const code: number = typeof error.code === 'number' ? error.code : -1;
        // 12500005=TYPE_NOT_SUPPORT, 12500010=NOT_ENROLLED, 12500006=TRUST_LEVEL_NOT_SUPPORT
        if (code !== 12500005 && code !== 12500010 && code !== 12500006) {
          sawErrorOrLock = true;
        }
      }
    }
    return sawErrorOrLock ? DeviceAuthStatus.ERROR_OR_LOCKED : DeviceAuthStatus.NOT_ENROLLED;
  }

  public static isDeviceAuthSupported(): boolean {
    return BiometricAuthHelper.getAvailableAuthTypes().length > 0;
  }

  private static generateSecureChallenge(length: number): Uint8Array {
    try {
      const rand: cryptoFramework.Random = cryptoFramework.createRandom();
      const blob: cryptoFramework.DataBlob = rand.generateRandomSync(length);
      if (blob.data !== undefined && blob.data.byteLength === length) {
        return blob.data;
      }
    } catch (err) {
      Logger.warn(
        'BiometricAuthHelper',
        `CSPRNG challenge failed: ${Logger.extractErrorMessage(err as Object, 'random error')}`
      );
    }
    return new Uint8Array(0);
  }

  public static authenticate(title: string = '验证身份以解锁记一笔账'): Promise<boolean> {
    return new Promise<boolean>((resolve: (ok: boolean) => void) => {
      const authTypes: userAuth.UserAuthType[] = BiometricAuthHelper.getAvailableAuthTypes();
      if (authTypes.length === 0) {
        Logger.warn('BiometricAuthHelper', 'No biometric or PIN auth enrolled on device');
        resolve(false);
        return;
      }

      const challenge: Uint8Array = BiometricAuthHelper.generateSecureChallenge(16);
      if (challenge.byteLength !== 16) {
        Logger.error('BiometricAuthHelper', 'Aborted auth due to CSPRNG failure');
        resolve(false);
        return;
      }

      const authParam: userAuth.AuthParam = {
        challenge: challenge,
        authType: authTypes,
        authTrustLevel: userAuth.AuthTrustLevel.ATL1
      };
      const widgetParam: userAuth.WidgetParam = {
        title: title
      };

      let instance: userAuth.UserAuthInstance | null = null;
      let settled: boolean = false;
      let timeoutId: number = -1;
      const finish: (ok: boolean) => void = (ok: boolean): void => {
        if (settled) {
          return;
        }
        settled = true;
        if (timeoutId !== -1) {
          clearTimeout(timeoutId);
          timeoutId = -1;
        }
        if (instance !== null) {
          try {
            instance.off('result');
          } catch (_e) {
            // 忽略取消订阅异常
          }
        }
        resolve(ok);
      };

      try {
        instance = userAuth.getUserAuthInstance(authParam, widgetParam);
        timeoutId = setTimeout(() => {
          Logger.warn('BiometricAuthHelper', 'Auth timed out');
          if (instance !== null) {
            try {
              instance.cancel();
            } catch (_cancelErr) {
              // 忽略取消异常
            }
          }
          finish(false);
        }, AUTH_TIMEOUT_MS);

        instance.on('result', {
          onResult(result: userAuth.UserAuthResult): void {
            const ok: boolean = result.result === userAuth.UserAuthResultCode.SUCCESS;
            Logger.info('BiometricAuthHelper', `Auth result code=${result.result}, success=${ok}`);
            finish(ok);
          }
        });
        instance.start();
      } catch (err) {
        Logger.error(
          'BiometricAuthHelper',
          `authenticate failed: ${Logger.extractErrorMessage(err as Object, 'auth error')}`
        );
        finish(false);
      }
    });
  }
}
