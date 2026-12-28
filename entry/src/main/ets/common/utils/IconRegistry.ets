/**
 * 矢量图标注册表（基于 RemixIcon Apache-2.0 矢量 SVG 套件）
 * 同时支持新版标准键名（ic_cat_* / ic_acc_* / ic_ui_* / ic_tab_*）与旧版数据库 Emoji 自动无缝映射
 */
export class IconRegistry {
  // 底部导航 Tab 图标（未选中线框 / 选中面性）
  public static readonly TAB_LEDGER_LINE: string = 'ic_tab_ledger_line';
  public static readonly TAB_LEDGER_FILL: string = 'ic_tab_ledger_fill';
  public static readonly TAB_STATS_LINE: string = 'ic_tab_stats_line';
  public static readonly TAB_STATS_FILL: string = 'ic_tab_stats_fill';
  public static readonly TAB_ASSETS_LINE: string = 'ic_tab_assets_line';
  public static readonly TAB_ASSETS_FILL: string = 'ic_tab_assets_fill';
  public static readonly TAB_PROFILE_LINE: string = 'ic_tab_profile_line';
  public static readonly TAB_PROFILE_FILL: string = 'ic_tab_profile_fill';

  // 通用 UI 图标键
  public static readonly UI_ADD: string = 'ic_ui_add';
  public static readonly UI_CALENDAR: string = 'ic_ui_calendar';
  public static readonly UI_LIST: string = 'ic_ui_list';
  public static readonly UI_SEARCH: string = 'ic_ui_search';
  public static readonly UI_EYE_ON: string = 'ic_ui_eye_on';
  public static readonly UI_EYE_OFF: string = 'ic_ui_eye_off';
  public static readonly UI_LOCK: string = 'ic_ui_lock';
  public static readonly UI_SHIELD: string = 'ic_ui_shield';
  public static readonly UI_SETTINGS: string = 'ic_ui_settings';
  public static readonly UI_PALETTE: string = 'ic_ui_palette';
  public static readonly UI_SUN: string = 'ic_ui_sun';
  public static readonly UI_MOON: string = 'ic_ui_moon';
  public static readonly UI_SUNRISE: string = 'ic_ui_sunrise';
  public static readonly UI_SUNSET: string = 'ic_ui_sunset';
  public static readonly UI_TIME: string = 'ic_ui_time';
  public static readonly UI_SMARTPHONE: string = 'ic_ui_smartphone';
  public static readonly UI_BUDGET: string = 'ic_ui_budget';
  public static readonly UI_RECURRING: string = 'ic_ui_recurring';
  public static readonly UI_BACKUP: string = 'ic_ui_backup';
  public static readonly UI_RESTORE: string = 'ic_ui_restore';
  public static readonly UI_IMPORT: string = 'ic_ui_import';
  public static readonly UI_EXPORT: string = 'ic_ui_export';
  public static readonly UI_SPARKLES: string = 'ic_ui_sparkles';
  public static readonly UI_TRASH: string = 'ic_ui_trash';
  public static readonly UI_TRANSFER: string = 'ic_ui_transfer';
  public static readonly UI_WIDGET: string = 'ic_ui_widget';
  public static readonly UI_CURRENCY: string = 'ic_ui_currency';
  public static readonly UI_CHECK: string = 'ic_ui_check';
  public static readonly UI_EDIT: string = 'ic_ui_edit';
  public static readonly UI_CLOSE: string = 'ic_ui_close';
  public static readonly UI_ARROW_LEFT: string = 'ic_ui_arrow_left';
  public static readonly UI_ARROW_RIGHT: string = 'ic_ui_arrow_right';
  public static readonly UI_ARROW_DOWN: string = 'ic_ui_arrow_down';
  public static readonly UI_UPDATE: string = 'ic_ui_update';
  public static readonly UI_FEEDBACK: string = 'ic_ui_feedback';
  public static readonly UI_CLOUD: string = 'ic_ui_cloud';
  public static readonly UI_SHARE: string = 'ic_ui_share';

  private static readonly VALID_KEYS: Set<string> = new Set<string>([
    'ic_tab_ledger_line', 'ic_tab_ledger_fill', 'ic_tab_stats_line', 'ic_tab_stats_fill',
    'ic_tab_assets_line', 'ic_tab_assets_fill', 'ic_tab_profile_line', 'ic_tab_profile_fill',
    'ic_cat_food', 'ic_cat_drink', 'ic_cat_shopping', 'ic_cat_transport', 'ic_cat_home',
    'ic_cat_clothing', 'ic_cat_movie', 'ic_cat_medical', 'ic_cat_study', 'ic_cat_gift',
    'ic_cat_travel', 'ic_cat_pet', 'ic_cat_digital', 'ic_cat_utility', 'ic_cat_fitness',
    'ic_cat_beauty', 'ic_cat_salary', 'ic_cat_parttime', 'ic_cat_invest', 'ic_cat_bonus',
    'ic_cat_refund', 'ic_cat_bank', 'ic_cat_card', 'ic_cat_bill', 'ic_cat_star',
    'ic_acc_cash', 'ic_acc_wechat', 'ic_acc_alipay', 'ic_acc_bank', 'ic_acc_credit',
    'ic_acc_invest', 'ic_acc_wallet', 'ic_acc_coin',
    'ic_ui_add', 'ic_ui_calendar', 'ic_ui_list', 'ic_ui_search', 'ic_ui_eye_on',
    'ic_ui_eye_off', 'ic_ui_lock', 'ic_ui_shield', 'ic_ui_settings', 'ic_ui_palette',
    'ic_ui_sun', 'ic_ui_moon', 'ic_ui_sunrise', 'ic_ui_sunset', 'ic_ui_time',
    'ic_ui_smartphone', 'ic_ui_budget', 'ic_ui_recurring', 'ic_ui_backup', 'ic_ui_restore',
    'ic_ui_import', 'ic_ui_export', 'ic_ui_sparkles', 'ic_ui_trash', 'ic_ui_transfer',
    'ic_ui_widget', 'ic_ui_currency', 'ic_ui_check', 'ic_ui_edit', 'ic_ui_close',
    'ic_ui_arrow_left', 'ic_ui_arrow_right', 'ic_ui_arrow_down', 'ic_ui_update',
    'ic_ui_feedback', 'ic_ui_cloud', 'ic_ui_share'
  ]);

  /**
   * 将任意图标键名或历史 Emoji 字符串规范化为合法的 media 资源键名
   */
  public static normalizeKey(raw: string): string {
    if (typeof raw !== 'string') {
      return 'ic_cat_bill';
    }
    const key: string = raw.trim();
    if (key.length === 0) {
      return 'ic_cat_bill';
    }
    if (IconRegistry.VALID_KEYS.has(key)) {
      return key;
    }
    if (key.indexOf('ic_') === 0) {
      return 'ic_cat_bill';
    }
    // 兼容存量数据库、备份文件与旧版预设的 Emoji 图标
    switch (key) {
      case '🍜': return 'ic_cat_food';
      case '☕': return 'ic_cat_drink';
      case '🛒': return 'ic_cat_shopping';
      case '🚇': return 'ic_cat_transport';
      case '🏠': return 'ic_cat_home';
      case '👗': return 'ic_cat_clothing';
      case '🎬': return 'ic_cat_movie';
      case '💊': return 'ic_cat_medical';
      case '📚': return 'ic_cat_study';
      case '🎁': return 'ic_cat_gift';
      case '✈️':
      case '✈': return 'ic_cat_travel';
      case '🐾': return 'ic_cat_pet';
      case '📱': return 'ic_cat_digital';
      case '⚡': return 'ic_cat_utility';
      case '🏋️':
      case '🏋': return 'ic_cat_fitness';
      case '💄': return 'ic_cat_beauty';
      case '💰': return 'ic_cat_salary';
      case '💼': return 'ic_cat_parttime';
      case '📈': return 'ic_cat_invest';
      case '🧧': return 'ic_cat_bonus';
      case '🔄': return 'ic_cat_refund';
      case '🏦': return 'ic_acc_bank';
      case '💳': return 'ic_acc_credit';
      case '🧾': return 'ic_cat_bill';
      case '⭐': return 'ic_cat_star';
      case '💵': return 'ic_acc_cash';
      case '💚': return 'ic_acc_wechat';
      case '💙': return 'ic_acc_alipay';
      case '👛': return 'ic_acc_wallet';
      case '🪙': return 'ic_acc_coin';
      case '⇄':
      case '🔁': return 'ic_ui_transfer';
      case '📅': return 'ic_ui_calendar';
      case '⚙️':
      case '⚙': return 'ic_ui_settings';
      case '🔐': return 'ic_ui_lock';
      case '🔍': return 'ic_ui_search';
      case '🎨': return 'ic_ui_palette';
      case '✨': return 'ic_ui_sparkles';
      case '🗑️':
      case '🗑': return 'ic_ui_trash';
      case '🧩': return 'ic_ui_widget';
      case '🎯': return 'ic_ui_budget';
      default: return 'ic_cat_bill';
    }
  }

  /**
   * 返回 ArkUI Image 可直接加载的本地矢量 SVG Resource
   */
  public static resolveMedia(raw: string): Resource {
    const key: string = IconRegistry.normalizeKey(raw);
    switch (key) {
      // Tab 导航
      case 'ic_tab_ledger_line': return $r('app.media.ic_tab_ledger_line');
      case 'ic_tab_ledger_fill': return $r('app.media.ic_tab_ledger_fill');
      case 'ic_tab_stats_line': return $r('app.media.ic_tab_stats_line');
      case 'ic_tab_stats_fill': return $r('app.media.ic_tab_stats_fill');
      case 'ic_tab_assets_line': return $r('app.media.ic_tab_assets_line');
      case 'ic_tab_assets_fill': return $r('app.media.ic_tab_assets_fill');
      case 'ic_tab_profile_line': return $r('app.media.ic_tab_profile_line');
      case 'ic_tab_profile_fill': return $r('app.media.ic_tab_profile_fill');

      // 分类图标（25 枚）
      case 'ic_cat_food': return $r('app.media.ic_cat_food');
      case 'ic_cat_drink': return $r('app.media.ic_cat_drink');
      case 'ic_cat_shopping': return $r('app.media.ic_cat_shopping');
      case 'ic_cat_transport': return $r('app.media.ic_cat_transport');
      case 'ic_cat_home': return $r('app.media.ic_cat_home');
      case 'ic_cat_clothing': return $r('app.media.ic_cat_clothing');
      case 'ic_cat_movie': return $r('app.media.ic_cat_movie');
      case 'ic_cat_medical': return $r('app.media.ic_cat_medical');
      case 'ic_cat_study': return $r('app.media.ic_cat_study');
      case 'ic_cat_gift': return $r('app.media.ic_cat_gift');
      case 'ic_cat_travel': return $r('app.media.ic_cat_travel');
      case 'ic_cat_pet': return $r('app.media.ic_cat_pet');
      case 'ic_cat_digital': return $r('app.media.ic_cat_digital');
      case 'ic_cat_utility': return $r('app.media.ic_cat_utility');
      case 'ic_cat_fitness': return $r('app.media.ic_cat_fitness');
      case 'ic_cat_beauty': return $r('app.media.ic_cat_beauty');
      case 'ic_cat_salary': return $r('app.media.ic_cat_salary');
      case 'ic_cat_parttime': return $r('app.media.ic_cat_parttime');
      case 'ic_cat_invest': return $r('app.media.ic_cat_invest');
      case 'ic_cat_bonus': return $r('app.media.ic_cat_bonus');
      case 'ic_cat_refund': return $r('app.media.ic_cat_refund');
      case 'ic_cat_bank': return $r('app.media.ic_cat_bank');
      case 'ic_cat_card': return $r('app.media.ic_cat_card');
      case 'ic_cat_bill': return $r('app.media.ic_cat_bill');
      case 'ic_cat_star': return $r('app.media.ic_cat_star');

      // 账户图标（8 枚）
      case 'ic_acc_cash': return $r('app.media.ic_acc_cash');
      case 'ic_acc_wechat': return $r('app.media.ic_acc_wechat');
      case 'ic_acc_alipay': return $r('app.media.ic_acc_alipay');
      case 'ic_acc_bank': return $r('app.media.ic_acc_bank');
      case 'ic_acc_credit': return $r('app.media.ic_acc_credit');
      case 'ic_acc_invest': return $r('app.media.ic_acc_invest');
      case 'ic_acc_wallet': return $r('app.media.ic_acc_wallet');
      case 'ic_acc_coin': return $r('app.media.ic_acc_coin');

      // UI 交互与主题图标
      case 'ic_ui_add': return $r('app.media.ic_ui_add');
      case 'ic_ui_calendar': return $r('app.media.ic_ui_calendar');
      case 'ic_ui_list': return $r('app.media.ic_ui_list');
      case 'ic_ui_search': return $r('app.media.ic_ui_search');
      case 'ic_ui_eye_on': return $r('app.media.ic_ui_eye_on');
      case 'ic_ui_eye_off': return $r('app.media.ic_ui_eye_off');
      case 'ic_ui_lock': return $r('app.media.ic_ui_lock');
      case 'ic_ui_shield': return $r('app.media.ic_ui_shield');
      case 'ic_ui_settings': return $r('app.media.ic_ui_settings');
      case 'ic_ui_palette': return $r('app.media.ic_ui_palette');
      case 'ic_ui_sun': return $r('app.media.ic_ui_sun');
      case 'ic_ui_moon': return $r('app.media.ic_ui_moon');
      case 'ic_ui_sunrise': return $r('app.media.ic_ui_sunrise');
      case 'ic_ui_sunset': return $r('app.media.ic_ui_sunset');
      case 'ic_ui_time': return $r('app.media.ic_ui_time');
      case 'ic_ui_smartphone': return $r('app.media.ic_ui_smartphone');
      case 'ic_ui_budget': return $r('app.media.ic_ui_budget');
      case 'ic_ui_recurring': return $r('app.media.ic_ui_recurring');
      case 'ic_ui_backup': return $r('app.media.ic_ui_backup');
      case 'ic_ui_restore': return $r('app.media.ic_ui_restore');
      case 'ic_ui_import': return $r('app.media.ic_ui_import');
      case 'ic_ui_export': return $r('app.media.ic_ui_export');
      case 'ic_ui_sparkles': return $r('app.media.ic_ui_sparkles');
      case 'ic_ui_trash': return $r('app.media.ic_ui_trash');
      case 'ic_ui_transfer': return $r('app.media.ic_ui_transfer');
      case 'ic_ui_widget': return $r('app.media.ic_ui_widget');
      case 'ic_ui_currency': return $r('app.media.ic_ui_currency');
      case 'ic_ui_check': return $r('app.media.ic_ui_check');
      case 'ic_ui_edit': return $r('app.media.ic_ui_edit');
      case 'ic_ui_close': return $r('app.media.ic_ui_close');
      case 'ic_ui_arrow_left': return $r('app.media.ic_ui_arrow_left');
      case 'ic_ui_arrow_right': return $r('app.media.ic_ui_arrow_right');
      case 'ic_ui_arrow_down': return $r('app.media.ic_ui_arrow_down');
      case 'ic_ui_update': return $r('app.media.ic_ui_update');
      case 'ic_ui_feedback': return $r('app.media.ic_ui_feedback');
      case 'ic_ui_cloud': return $r('app.media.ic_ui_cloud');
      case 'ic_ui_share': return $r('app.media.ic_ui_share');
      default: return $r('app.media.ic_cat_bill');
    }
  }
}
