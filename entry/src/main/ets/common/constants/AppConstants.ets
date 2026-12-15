/**
 * 《记一笔账》全局常量、AppStorage 键名与预设配色方案
 */
export class AppConstants {
  public static readonly APP_NAME: string = '记一笔账';
  public static readonly APP_VERSION: string = '1.2.0';
  public static readonly BUNDLE_NAME: string = 'com.jiyibi.ledger';

  // AppStorage 同步键名
  public static readonly KEY_DATA_VERSION: string = 'ledgerDataVersion';
  public static readonly KEY_TOP_AVOID_PX: string = 'topAvoidAreaPx';
  public static readonly KEY_BOTTOM_AVOID_PX: string = 'bottomAvoidAreaPx';
  public static readonly KEY_HIDE_AMOUNT: string = 'hideAmountEnabled';
  public static readonly KEY_CURRENCY_SYMBOL: string = 'currencySymbol';
  public static readonly KEY_DB_READY: string = 'rdbInitialized';
  public static readonly KEY_APP_LOCK_ENABLED: string = 'appLockEnabled';
  public static readonly KEY_APP_LOCKED: string = 'appLocked';
  public static readonly KEY_SUPPRESS_NEXT_LOCK: string = 'suppressNextLock';
  public static readonly KEY_QUICK_RECORD_TRIGGER: string = 'quickRecordTrigger';
  public static readonly KEY_QUICK_RECORD_TYPE: string = 'quickRecordPresetType';
  public static readonly KEY_QUICK_RECORD_CATEGORY: string = 'quickRecordPresetCategory';
  public static readonly KEY_TARGET_TAB_TRIGGER: string = 'targetTabTrigger';
  public static readonly KEY_TARGET_TAB_INDEX: string = 'targetTabIndex';
  public static readonly KEY_OPEN_CALENDAR_TRIGGER: string = 'openCalendarTrigger';
  public static readonly KEY_OPEN_CALENDAR_DATE: string = 'openCalendarDate';

  // 默认配置
  public static readonly DEFAULT_CURRENCY_SYMBOL: string = '¥';
  public static readonly DEFAULT_MONTHLY_BUDGET: number = 3000;

  // 预设主题色板（用于新建账户与自定义分类）
  public static readonly COLOR_PALETTE: string[] = [
    '#0F9D7A',
    '#E5484D',
    '#F59E0B',
    '#2563EB',
    '#7C3AED',
    '#EC4899',
    '#06B6D4',
    '#EA580C',
    '#16A34A',
    '#475569'
  ];

  // 自定义分类可选图标（Emoji 保证全端高分屏清晰渲染）
  public static readonly CATEGORY_ICONS: string[] = [
    '🍜', '☕', '🛒', '🚇', '🏠', '👗', '🎬', '💊',
    '📚', '🎁', '✈️', '🐾', '📱', '⚡', '🏋️', '💄',
    '💰', '💼', '📈', '🧧', '🏦', '💳', '🧾', '⭐'
  ];

  // 账户可选图标
  public static readonly ACCOUNT_ICONS: string[] = [
    '💵', '💚', '💙', '🏦', '💳', '📈', '👛', '🪙'
  ];
}
