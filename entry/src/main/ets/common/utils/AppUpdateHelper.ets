import { BusinessError, pasteboard } from '@kit.BasicServicesKit';
import { AppConstants } from '../constants/AppConstants';
import { Logger } from './Logger';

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
      '全面完善纯单机离线体验：版本信息与更新日志、问题反馈与诊断导出、本地账本迁移备份全链路均在断网/飞行模式下 100% 正常可用，零联网依赖与零外链跳转',
      '全面加固手机多尺寸屏幕适配：固定竖屏交互防误旋、全站居中弹窗统一最大宽度上限（适配宽屏/折叠屏展开态），统计页环形图/趋势图/对比图新增 onAreaChange 窗口尺寸变化实时重绘',
      '按华为隐私合规规范突出明示个人敏感信息（字体加粗、增大字号、醒目红色与下划线），优化窄屏与大字号排版，并加固文件分片写入与相册保存句柄释放',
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
      '升级 HarmonyOS 系统备份与换机克隆（SQLite WAL 落盘保护），新增本机同步备份包一键导出/恢复',
      '新增「版本信息与更新日志」与离线「问题反馈与诊断记录」（脱敏诊断 + 本地历史留存）',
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
 * 纯离线版本信息、剪贴板与系统选择器返回防误锁屏工具：
 * - 不依赖任何网络权限或在线检测接口，断网/飞行模式下 100% 正常工作
 * - 唤起系统文件选择器或分享面板前自动设置 KEY_SUPPRESS_NEXT_LOCK，避免返回时误触应用锁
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

  public static buildVersionSummaryText(): string {
    return `${AppConstants.APP_NAME} v${AppConstants.APP_VERSION} (Build ${AppConstants.APP_VERSION_CODE}) · ${AppConstants.BUNDLE_NAME} · 纯单机离线版`;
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
