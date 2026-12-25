import { common } from '@kit.AbilityKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { AppConstants } from '../constants/AppConstants';
import { AppearanceMode, ThemeManager, ThemePaletteId } from '../theme/ThemeManager';
import { AppUpdateHelper } from './AppUpdateHelper';
import { DateUtils } from './DateUtils';
import { IconRegistry } from './IconRegistry';

/**
 * 反馈问题分类元数据
 */
export interface FeedbackCategoryMeta {
  id: string;
  label: string;
  hint: string;
  icon: string;
  accentColor: string;
}

/**
 * 脱敏设备与应用诊断信息（严格不含任何账单金额、账户名称、备注或设备唯一标识 SN/UDID）
 */
export interface DeviceDiagnosticInfo {
  appName: string;
  appVersion: string;
  versionCode: number;
  bundleName: string;
  osFullName: string;
  deviceModel: string;
  deviceType: string;
  sdkApiVersion: number;
  themeSummary: string;
  currencySymbol: string;
  collectedAt: string;
}

/**
 * 本地持久化保存的问题反馈历史条目
 */
export interface FeedbackRecordItem {
  id: string;
  category: string;
  content: string;
  contact: string;
  includeDiagnostics: boolean;
  channel: string;
  createdAt: number;
  fullReport: string;
}

export const FEEDBACK_CATEGORIES: FeedbackCategoryMeta[] = [
  {
    id: 'bug',
    label: '功能异常',
    hint: '闪退、卡顿、计算偏差',
    icon: IconRegistry.UI_SHIELD,
    accentColor: '#F25C69'
  },
  {
    id: 'ui',
    label: '界面与交互',
    hint: '显示遮挡、配色或操作体验',
    icon: IconRegistry.UI_PALETTE,
    accentColor: '#8B6EFF'
  },
  {
    id: 'feature',
    label: '功能建议',
    hint: '希望新增的记账或图表功能',
    icon: IconRegistry.UI_SPARKLES,
    accentColor: '#F5B727'
  },
  {
    id: 'backup',
    label: '导入与备份',
    hint: 'JSON 备份或微信/支付宝 CSV',
    icon: IconRegistry.UI_BACKUP,
    accentColor: '#12B896'
  },
  {
    id: 'widget',
    label: '桌面卡片',
    hint: '服务卡片数据同步或点击跳转',
    icon: IconRegistry.UI_WIDGET,
    accentColor: '#3B9EFF'
  },
  {
    id: 'other',
    label: '其他反馈',
    hint: '隐私合规、文案或其他意见',
    icon: IconRegistry.UI_FEEDBACK,
    accentColor: '#6B8299'
  }
];

const MAX_URL_BODY_LENGTH: number = 1600;

/**
 * 问题反馈辅助工具：
 * - 采集纯脱敏环境诊断信息（无任何个人财务数据与设备唯一识别码）
 * - 生成标准反馈报告文本、GitHub Issue 预填链接与邮件反馈链接
 * - 复用系统浏览器外链打开与剪贴板复制，保持应用零联网权限
 */
export class FeedbackHelper {
  public static getCategoryMeta(categoryId: string): FeedbackCategoryMeta {
    for (let i: number = 0; i < FEEDBACK_CATEGORIES.length; i++) {
      if (FEEDBACK_CATEGORIES[i].id === categoryId) {
        return FEEDBACK_CATEGORIES[i];
      }
    }
    return FEEDBACK_CATEGORIES[0];
  }

  public static collectDiagnosticInfo(nowMs: number = Date.now()): DeviceDiagnosticInfo {
    let osFullName: string = 'HarmonyOS NEXT';
    let deviceModel: string = 'Unknown';
    let deviceType: string = 'phone';
    let sdkApiVersion: number = 12;

    try {
      if (typeof deviceInfo.osFullName === 'string' && deviceInfo.osFullName.trim().length > 0) {
        osFullName = deviceInfo.osFullName.trim();
      }
      const market: string = typeof deviceInfo.marketName === 'string' ? deviceInfo.marketName.trim() : '';
      const product: string = typeof deviceInfo.productModel === 'string' ? deviceInfo.productModel.trim() : '';
      if (market.length > 0) {
        deviceModel = market;
      } else if (product.length > 0) {
        deviceModel = product;
      }
      if (typeof deviceInfo.deviceType === 'string' && deviceInfo.deviceType.trim().length > 0) {
        deviceType = deviceInfo.deviceType.trim();
      }
      if (typeof deviceInfo.sdkApiVersion === 'number' && deviceInfo.sdkApiVersion > 0) {
        sdkApiVersion = deviceInfo.sdkApiVersion;
      }
    } catch (_err) {
      // 兜底使用默认环境描述
    }

    const paletteId: string = AppStorage.get<string>(AppConstants.KEY_THEME_PALETTE) ?? ThemePaletteId.EMERALD;
    const appearanceMode: string = AppStorage.get<string>(AppConstants.KEY_THEME_APPEARANCE) ?? AppearanceMode.SYSTEM;
    const currencySymbol: string =
      AppStorage.get<string>(AppConstants.KEY_CURRENCY_SYMBOL) ?? AppConstants.DEFAULT_CURRENCY_SYMBOL;
    const paletteName: string = ThemeManager.getPaletteName(paletteId);
    const appearanceName: string = ThemeManager.getAppearanceLabel(appearanceMode);

    return {
      appName: AppConstants.APP_NAME,
      appVersion: `v${AppConstants.APP_VERSION}`,
      versionCode: AppConstants.APP_VERSION_CODE,
      bundleName: AppConstants.BUNDLE_NAME,
      osFullName: osFullName,
      deviceModel: deviceModel,
      deviceType: deviceType,
      sdkApiVersion: sdkApiVersion,
      themeSummary: `${paletteName} / ${appearanceName}`,
      currencySymbol: currencySymbol,
      collectedAt: DateUtils.formatFullDateTime(nowMs)
    };
  }

  public static formatDiagnosticsBlock(diag: DeviceDiagnosticInfo): string {
    const lines: string[] = [
      `应用版本：${diag.appName} ${diag.appVersion} (Build ${diag.versionCode})`,
      `应用包名：${diag.bundleName}`,
      `系统版本：${diag.osFullName} (API ${diag.sdkApiVersion})`,
      `设备型号：${diag.deviceModel} (${diag.deviceType})`,
      `当前外观：${diag.themeSummary} · 默认币种 ${diag.currencySymbol}`,
      `采集时间：${diag.collectedAt}`
    ];
    return lines.join('\n');
  }

  public static buildFeedbackReport(
    categoryLabel: string,
    content: string,
    contact: string,
    includeDiagnostics: boolean,
    diag?: DeviceDiagnosticInfo,
    nowMs: number = Date.now()
  ): string {
    const cleanCategory: string = categoryLabel.trim().length > 0 ? categoryLabel.trim() : '其他反馈';
    const cleanContent: string = content.trim();
    const cleanContact: string = contact.trim();
    const lines: string[] = [
      `【${AppConstants.APP_NAME} 问题反馈】`,
      `反馈分类：${cleanCategory}`,
      `提交时间：${DateUtils.formatFullDateTime(nowMs)}`,
      '',
      '问题描述：',
      cleanContent
    ];

    if (cleanContact.length > 0) {
      lines.push('');
      lines.push(`联系方式：${cleanContact}`);
    }

    if (includeDiagnostics) {
      const resolvedDiag: DeviceDiagnosticInfo =
        diag !== undefined ? diag : FeedbackHelper.collectDiagnosticInfo(nowMs);
      lines.push('');
      lines.push('--- 脱敏诊断环境 ---');
      lines.push(FeedbackHelper.formatDiagnosticsBlock(resolvedDiag));
    }

    lines.push('');
    lines.push('隐私声明：本反馈文本严格不包含任何账单明细、账户余额或设备唯一识别码。');
    return lines.join('\n');
  }

  public static buildIssueTitle(categoryLabel: string, content: string): string {
    const cleanCategory: string = categoryLabel.trim().length > 0 ? categoryLabel.trim() : '问题反馈';
    const firstLine: string = content.trim().split(/\r?\n/)[0].trim();
    const chars: string[] = Array.from(firstLine);
    const snippet: string = chars.length > 36 ? `${chars.slice(0, 36).join('')}...` : firstLine;
    return `[${cleanCategory}] ${snippet.length > 0 ? snippet : '用户体验反馈'}`;
  }

  private static sliceCodePoints(text: string, maxCodePoints: number): string {
    const chars: string[] = Array.from(text);
    if (chars.length <= maxCodePoints) {
      return text;
    }
    return chars.slice(0, maxCodePoints).join('');
  }

  private static trimBodyForEncodedUrl(prefix: string, fullReport: string, maxUrlLength: number): string {
    const suffix: string = '\n\n...(报告较长，完整内容已自动复制到剪贴板，可直接粘贴补充)';
    const fullUrl: string = `${prefix}${encodeURIComponent(fullReport)}`;
    if (fullUrl.length <= maxUrlLength && fullReport.length <= MAX_URL_BODY_LENGTH) {
      return fullUrl;
    }
    const minEncoded: string = encodeURIComponent(suffix.trim());
    if (prefix.length + minEncoded.length >= maxUrlLength) {
      return `${prefix}`;
    }
    const chars: string[] = Array.from(fullReport);
    let low: number = 0;
    let high: number = Math.min(chars.length, MAX_URL_BODY_LENGTH);
    let bestEncoded: string = minEncoded;
    while (low <= high) {
      const mid: number = Math.floor((low + high) / 2);
      const candidateBody: string = `${chars.slice(0, mid).join('')}${suffix}`;
      const candidateUrl: string = `${prefix}${encodeURIComponent(candidateBody)}`;
      if (candidateUrl.length <= maxUrlLength) {
        bestEncoded = encodeURIComponent(candidateBody);
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return `${prefix}${bestEncoded}`;
  }

  public static buildGitHubIssueUrl(categoryLabel: string, content: string, fullReport: string): string {
    const title: string = FeedbackHelper.sliceCodePoints(FeedbackHelper.buildIssueTitle(categoryLabel, content), 80);
    const prefix: string = `${AppConstants.FEEDBACK_ISSUES_URL}?title=${encodeURIComponent(title)}&body=`;
    return FeedbackHelper.trimBodyForEncodedUrl(prefix, fullReport, 4000);
  }

  public static buildMailtoUrl(categoryLabel: string, content: string, fullReport: string): string {
    const subject: string = FeedbackHelper.sliceCodePoints(
      `${AppConstants.APP_NAME} ${FeedbackHelper.buildIssueTitle(categoryLabel, content)}`,
      80
    );
    const prefix: string = `mailto:${AppConstants.FEEDBACK_EMAIL}?subject=${encodeURIComponent(subject)}&body=`;
    return FeedbackHelper.trimBodyForEncodedUrl(prefix, fullReport, 1800);
  }

  public static createRecord(
    categoryLabel: string,
    content: string,
    contact: string,
    includeDiagnostics: boolean,
    channel: string,
    fullReport: string,
    nowMs: number = Date.now()
  ): FeedbackRecordItem {
    const randSuffix: number = Math.floor(Math.random() * 10000);
    return {
      id: `fb_${nowMs}_${randSuffix}`,
      category: categoryLabel.trim().length > 0 ? categoryLabel.trim() : '其他反馈',
      content: content.trim(),
      contact: contact.trim(),
      includeDiagnostics: includeDiagnostics,
      channel: channel,
      createdAt: nowMs,
      fullReport: fullReport
    };
  }

  public static async copyFeedbackReport(report: string): Promise<boolean> {
    return await AppUpdateHelper.copyTextToClipboard(report);
  }

  public static async openFeedbackLink(context: common.UIAbilityContext | undefined, url: string): Promise<boolean> {
    return await AppUpdateHelper.openExternalUrl(context, url);
  }
}
