import { AppConstants } from '../common/constants/AppConstants';
import { BiometricAuthHelper } from '../common/utils/BiometricAuthHelper';
import { IconRegistry } from '../common/utils/IconRegistry';
import { AppIcon } from './AppIcon';

/**
 * 全屏隐私应用锁遮罩层：保护账本敏感数据，支持人脸、指纹与系统锁屏密码解锁
 */
@Component
export struct AppLockOverlay {
  onUnlocked: () => void = () => {};

  @StorageProp(AppConstants.KEY_THEME_PRIMARY_DARK) themePrimaryDark: string = '#0A7E62';
  @StorageProp(AppConstants.KEY_THEME_GRAD_START) themeGradStart: string = '#086A52';
  @StorageProp(AppConstants.KEY_THEME_GRAD_MID) themeGradMid: string = '#0F9D7A';
  @StorageProp(AppConstants.KEY_THEME_GRAD_END) themeGradEnd: string = '#14B88A';

  @State isAuthenticating: boolean = false;
  @State hintMessage: string = '已开启隐私保护，请验证身份查看账本';
  private autoTriggerTimer: number = -1;

  aboutToAppear(): void {
    this.autoTriggerTimer = setTimeout(() => {
      this.autoTriggerTimer = -1;
      this.triggerUnlock();
    }, 220);
  }

  aboutToDisappear(): void {
    if (this.autoTriggerTimer >= 0) {
      clearTimeout(this.autoTriggerTimer);
      this.autoTriggerTimer = -1;
    }
  }

  private async triggerUnlock(): Promise<void> {
    if (this.isAuthenticating) {
      return;
    }
    this.isAuthenticating = true;
    this.hintMessage = '正在拉起系统生物识别验证...';
    try {
      const supported: boolean = BiometricAuthHelper.isDeviceAuthSupported();
      if (!supported) {
        this.hintMessage = '当前设备未设置系统锁屏密码或生物识别，已自动放行';
        AppStorage.setOrCreate<boolean>(AppConstants.KEY_APP_LOCKED, false);
        this.onUnlocked();
        return;
      }

      const ok: boolean = await BiometricAuthHelper.authenticate('解锁《记一笔账》');
      if (ok) {
        AppStorage.setOrCreate<boolean>(AppConstants.KEY_APP_LOCKED, false);
        this.onUnlocked();
      } else {
        this.hintMessage = '身份验证未通过或已取消，点击下方按钮重试';
      }
    } finally {
      this.isAuthenticating = false;
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 底层纯叶子背景挡板（无子节点，安全使用 HitTestMode.Block 彻底拦截下层页面触摸与滑动穿透）
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          direction: GradientDirection.RightBottom,
          colors: [[this.themeGradStart, 0.0], [this.themeGradMid, 0.6], [this.themeGradEnd, 1.0]]
        })
        .hitTestBehavior(HitTestMode.Block)

      // 交互内容区使用默认 HitTestMode.Default，确保解锁按钮可正常点击
      Column({ space: 20 }) {
        Stack({ alignContent: Alignment.Center }) {
          Circle()
            .width(88)
            .height(88)
            .fill('#28FFFFFF')
          AppIcon({
            icon: IconRegistry.UI_LOCK,
            iconSize: 40,
            tintColor: Color.White
          })
        }

        Column({ space: 6 }) {
          Text(AppConstants.APP_NAME)
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
          Text(this.hintMessage)
            .fontSize(13)
            .fontColor('#E4FFFFFF')
            .textAlign(TextAlign.Center)
            .padding({ left: 32, right: 32 })
        }
        .alignItems(HorizontalAlign.Center)

        Button(this.isAuthenticating ? '验证中...' : '指纹 / 人脸 / 密码解锁')
          .height(46)
          .padding({ left: 28, right: 28 })
          .borderRadius(23)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.themePrimaryDark)
          .backgroundColor(Color.White)
          .enabled(!this.isAuthenticating)
          .margin({ top: 12 })
          .onClick(() => {
            this.triggerUnlock();
          })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height('100%')
    .zIndex(999)
  }
}
