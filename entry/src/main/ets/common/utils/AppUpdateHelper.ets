import { common, OpenLinkOptions } from '@kit.AbilityKit';
import { BusinessError, pasteboard } from '@kit.BasicServicesKit';
import { updateManager } from '@kit.StoreKit';
import { AppConstants } from '../constants/AppConstants';
import { Logger } from './Logger';

/**
 * 应用更新检测状态
 */
export enum UpdateCheckStatus {
  IDLE = 'idle',
  CHECKING = 'checking',
  AVAILABLE = 'available',
  UP_TO_DATE = 'up_to_date',
  NETWORK_ERROR = 'network_error',
  UNAVAILABLE = 'unavailable'
}

/**
 * 应用更新检测结果
 */
export interface AppUpdateCheckResult {
  status: UpdateCheckStatus;
  message: string;
  detail: string;
  errorCode: number;
}

/**
 * 版本更新日志条目
 */
export interface ReleaseNoteItem {
  version: string;
  date: string;
  tag: string;
  highlights: string[];
}

export const APP_CHANGELOG: ReleaseNoteItem[] = [
  {
    version: 'v1.4.2',
    date: '2026-12-30',
    tag: '当前版本',
    highlights: [
      '全面加固手机多尺寸屏幕适配：固定竖屏交互防误旋、全站居中弹窗统一最大宽度上限（适配宽屏/折叠屏展开态），统计页环形图/趋势图/对比图新增 onAreaChange 窗口尺寸变化实时重绘',
      '优化窄屏（≤360vp）与系统大字号关怀模式下的顶栏、筛选条、资产净值卡与脱敏开关排版，自动缩字与防溢出不裁剪',
      '加固文件分片写入与相册保存稳定性：修正 fileIo.writeSync 分段切片语义、释放 PhotoAccessHelper 实例并优化 SaveButton 安全控件真机授权合规',
      '无损兼容 v1.0.0–v1.4.0 历史账本数据、账户余额、预算、周期规则与偏好设置，升级自动校验数据库完整性并留存升级安全快照'
    ]
  },
  {
    version: 'v1.4.0',
    date: '2026-12-28',
    tag: '功能升级',
    highlights: [
      '四大入口新增纯图片「账单海报」分享与保存（单笔详情、统计月/年/对比报表、分类明细、首页筛选汇总），内置隐藏金额/账户/备注三项脱敏开关',
      '相册保存采用 HarmonyOS ArkUI 安全控件（SaveButton）单次临时授权，系统分享基于 Share Kit 传递本地临时图片，保持零联网与零相册常驻权限',
      '全面优化界面切换与操作流畅度：底部 Tab 丝滑切页、非活跃页延迟惰性刷新、全站按压反馈与海报预览平滑过渡动画',
      '全面兼容 v1.0.0–v1.3.0 历史账本数据与偏好配置，覆盖更新自动校验数据库完整性并留存本机升级安全快照，零数据丢失'
    ]
  },
  {
    version: 'v1.3.0',
    date: '2026-12-22',
    tag: '功能升级',
    highlights: [
      '首页明细新增月度/年度切换与宫格选年，月度预算下新增可展开分类分支预算与周期固定账单（支持编辑、等额本金递减及到期自动还清）；点击日历保留上方卡片并平滑定位至完整月历',
      '统计页全新升级：新增支出/收入「明细排行」板块（支持展开与点击查看/编辑详情），月度页新增「每日收支列表」（收入/支出/余额），年度页新增「月度收支列表」（每月收入/支出/剩余，点击月份直达月度统计）',
      '全新优化记账页、周期账单页及桌面日历大卡片布局：突出转出/转入账户卡片与消费/收入分类标题，金额带同色边框并默认保留两位小数，日历大卡片补齐月度余额展示',
      '升级覆盖更新防丢数据保护：新增数据库迁移前备份与事务迁移、退后台 WAL/偏好落盘及本机升级安全快照一键恢复，全面提升响应流畅度与稳定性'
    ]
  },
  {
    version: 'v1.2.0',
    date: '2026-12-16',
    tag: '功能升级',
    highlights: [
      '新增「离线多币种汇率换算」与外币记账自动折算（8 种常用币种，支持自定义牌价）',
      '升级 HarmonyOS 系统云备份与换机克隆（SQLite WAL 落盘保护），新增「华为云盘跨设备一键同步」入口',
      '新增「检查更新」（华为应用市场 StoreKit 检测 + 更新日志）与「问题反馈」（脱敏诊断 + 离线历史留存）',
      '升级年轻化「薄荷马卡龙」应用图标与视觉体系，支持 6 套主题配色、随时间/系统深浅切换及华为应用市场隐私合规闭环'
    ]
  },
  {
    version: 'v1.1.0',
    date: '2026-11-28',
    tag: '功能升级',
    highlights: [
      '新增 5 款 HarmonyOS 桌面服务卡片（预算、高频快捷记账、净资产、月度统计、账单热力日历）',
      '新增周期固定账单、月度/年度同比对比统计及账单热力日历视图',
      '支持自定义收支分类增删改与关联记录迁移、分类专属历史备注记忆'
    ]
  },
  {
    version: 'v1.0.0',
    date: '2026-10-15',
    tag: '首发版本',
    highlights: [
      '基于 HarmonyOS NEXT Stage 模型与本地 RelationalStore 打造的纯离线个人记账本',
      '支持支出/收入/转账、多账户资产总览、月度预算、JSON 全量备份恢复与微信/支付宝 CSV 导入导出',
      '内置生物识别隐私应用锁与金额隐私隐藏模式，零联网权限守护数据安全'
    ]
  }
];

/**
 * 应用更新检测与外链/剪贴板工具（基于 HarmonyOS 官方 @kit.StoreKit 与 @kit.BasicServicesKit）
 * - 通过华为应用市场系统服务检测新版本，应用自身无需申请 ohos.permission.INTERNET 权限
 * - 唤起应用市场弹窗或外部浏览器前自动设置 KEY_SUPPRESS_NEXT_LOCK，避免返回时误触应用锁
 */
const SUPPRESS_LOCK_TTL_MS: number = 60 * 1000;

export class AppUpdateHelper {
  private static suppressLockRefCount: number = 0;

  public static beginSuppressNextLock(): void {
    const nowMs: number = Date.now();
    const prevFlag: boolean = AppStorage.get<boolean>(AppConstants.KEY_SUPPRESS_NEXT_LOCK) ?? false;
    const prevUntil: number = AppStorage.get<number>(AppConstants.KEY_SUPPRESS_NEXT_LOCK_UNTIL) ?? 0;
    if (!prevFlag || (prevUntil > 0 && nowMs > prevUntil)) {
      AppUpdateHelper.suppressLockRefCount = 0;
    }
    AppUpdateHelper.suppressLockRefCount += 1;
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_SUPPRESS_NEXT_LOCK, true);
    AppStorage.setOrCreate<number>(AppConstants.KEY_SUPPRESS_NEXT_LOCK_UNTIL, nowMs + SUPPRESS_LOCK_TTL_MS);
  }

  public static endSuppressNextLock(): void {
    AppUpdateHelper.suppressLockRefCount = Math.max(0, AppUpdateHelper.suppressLockRefCount - 1);
    if (AppUpdateHelper.suppressLockRefCount === 0) {
      AppStorage.setOrCreate<boolean>(AppConstants.KEY_SUPPRESS_NEXT_LOCK, false);
      AppStorage.setOrCreate<number>(AppConstants.KEY_SUPPRESS_NEXT_LOCK_UNTIL, 0);
    }
  }

  public static consumeSuppressNextLock(nowMs: number = Date.now()): boolean {
    const suppressFlag: boolean = AppStorage.get<boolean>(AppConstants.KEY_SUPPRESS_NEXT_LOCK) ?? false;
    const suppressUntil: number = AppStorage.get<number>(AppConstants.KEY_SUPPRESS_NEXT_LOCK_UNTIL) ?? 0;
    const suppressActive: boolean = suppressFlag && (suppressUntil <= 0 || nowMs <= suppressUntil);
    AppUpdateHelper.suppressLockRefCount = 0;
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_SUPPRESS_NEXT_LOCK, false);
    AppStorage.setOrCreate<number>(AppConstants.KEY_SUPPRESS_NEXT_LOCK_UNTIL, 0);
    return suppressActive;
  }

  public static async checkForUpdate(context: common.UIAbilityContext | undefined): Promise<AppUpdateCheckResult> {
    if (context === undefined) {
      return {
        status: UpdateCheckStatus.UNAVAILABLE,
        message: '暂未获取到应用环境',
        detail: '无法初始化华为应用市场检测，您可以前往版本发布页手动查看最新版本。',
        errorCode: 401
      };
    }

    try {
      const checkResult: updateManager.CheckUpdateResult = await updateManager.checkAppUpdate(context);
      if (checkResult.updateAvailable === updateManager.UpdateAvailableCode.LATER_VERSION_EXIST) {
        Logger.info('AppUpdateHelper', 'StoreKit checkAppUpdate: later version exists');
        return {
          status: UpdateCheckStatus.AVAILABLE,
          message: '发现新版本可升级',
          detail: '华为应用市场已检测到更新版本，建议立即升级以获得最新功能与体验优化。',
          errorCode: 0
        };
      }
      if (checkResult.updateAvailable === updateManager.UpdateAvailableCode.LATER_VERSION_NOT_EXIST) {
        Logger.info('AppUpdateHelper', 'StoreKit checkAppUpdate: already up to date');
        return {
          status: UpdateCheckStatus.UP_TO_DATE,
          message: '当前已是最新版本',
          detail: `正在运行 ${AppConstants.APP_NAME} v${AppConstants.APP_VERSION}（Build ${AppConstants.APP_VERSION_CODE}），暂无需更新。`,
          errorCode: 0
        };
      }
      Logger.warn('AppUpdateHelper', `StoreKit checkAppUpdate: unexpected code=${checkResult.updateAvailable}`);
      return {
        status: UpdateCheckStatus.UNAVAILABLE,
        message: '无法确认最新版本状态',
        detail: '华为应用市场返回了未知状态，您可以前往版本发布页手动查看最新版本。',
        errorCode: -1
      };
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      const code: number = typeof error.code === 'number' ? error.code : -1;
      Logger.warn('AppUpdateHelper', `checkAppUpdate failed: code=${code}, msg=${error.message}`);

      if (code === 1009400003) {
        return {
          status: UpdateCheckStatus.NETWORK_ERROR,
          message: '网络连接异常',
          detail: '当前设备网络不可用或应用市场服务连接超时，请检查网络后重新检测。',
          errorCode: code
        };
      }
      if (code === 1009400006) {
        return {
          status: UpdateCheckStatus.NETWORK_ERROR,
          message: '检测过于频繁',
          detail: '华为应用市场更新检测已触发短时频率保护，请稍候片刻再试。',
          errorCode: code
        };
      }
      if (code === 1009400005) {
        return {
          status: UpdateCheckStatus.UNAVAILABLE,
          message: '请先同意应用市场服务协议',
          detail: '请先在手机中打开「华为应用市场」并同意服务协议，随后返回此处重新检测。',
          errorCode: code
        };
      }
      if (code === 1009400004) {
        return {
          status: UpdateCheckStatus.UNAVAILABLE,
          message: '请保持应用位于前台',
          detail: '请在应用处于前台显示状态时点击重新检测。',
          errorCode: code
        };
      }

      return {
        status: UpdateCheckStatus.UNAVAILABLE,
        message: '本地测试版或应用市场暂不可用',
        detail: '当前设备（如模拟器或本地调试安装包）未关联线上华为应用市场版本，您可点击下方前往发布页手动查看新版本。',
        errorCode: code
      };
    }
  }

  public static async showStoreUpdateDialog(context: common.UIAbilityContext | undefined): Promise<boolean> {
    if (context === undefined) {
      return false;
    }
    AppUpdateHelper.beginSuppressNextLock();
    try {
      const resultCode: updateManager.ShowUpdateResultCode = await updateManager.showUpdateDialog(context);
      const ok: boolean = resultCode === updateManager.ShowUpdateResultCode.SHOW_DIALOG_SUCCESS;
      if (!ok) {
        AppUpdateHelper.endSuppressNextLock();
      }
      Logger.info('AppUpdateHelper', `showUpdateDialog result=${resultCode}, ok=${ok}`);
      return ok;
    } catch (err) {
      AppUpdateHelper.endSuppressNextLock();
      const error: BusinessError = err as BusinessError;
      Logger.warn('AppUpdateHelper', `showUpdateDialog failed: code=${error.code}, msg=${error.message}`);
      return false;
    }
  }

  public static isAllowedExternalUrl(url: string): boolean {
    const lower: string = url.trim().toLowerCase();
    return lower.startsWith('https://') || lower.startsWith('http://') || lower.startsWith('mailto:');
  }

  public static async openExternalUrl(context: common.UIAbilityContext | undefined, url: string): Promise<boolean> {
    const target: string = url.trim();
    if (context === undefined || target.length === 0 || !AppUpdateHelper.isAllowedExternalUrl(target)) {
      return false;
    }
    AppUpdateHelper.beginSuppressNextLock();
    try {
      const options: OpenLinkOptions = {
        appLinkingOnly: false
      };
      await context.openLink(target, options);
      Logger.info('AppUpdateHelper', 'Opened external link successfully');
      return true;
    } catch (err) {
      AppUpdateHelper.endSuppressNextLock();
      const error: BusinessError = err as BusinessError;
      Logger.warn('AppUpdateHelper', `openExternalUrl failed: code=${error.code}, msg=${error.message}`);
      return false;
    }
  }

  public static async copyTextToClipboard(text: string): Promise<boolean> {
    if (text.length === 0) {
      return false;
    }
    try {
      const pasteData: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      const sysPasteboard: pasteboard.SystemPasteboard = pasteboard.getSystemPasteboard();
      await sysPasteboard.setData(pasteData);
      Logger.info('AppUpdateHelper', `Copied ${text.length} chars to system pasteboard`);
      return true;
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn('AppUpdateHelper', `copyTextToClipboard failed: code=${error.code}, msg=${error.message}`);
      return false;
    }
  }
}
