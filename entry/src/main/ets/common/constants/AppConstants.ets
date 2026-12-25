/**
 * 《记一笔账》全局常量、AppStorage 键名与预设配色方案
 */
export class AppConstants {
  public static readonly APP_NAME: string = '记一笔账';
  public static readonly APP_VERSION: string = '1.3.0';
  public static readonly APP_VERSION_CODE: number = 1030000;
  public static readonly BUNDLE_NAME: string = 'com.jiyibi.ledger';

  // 跨 Ability 共享的 Preferences 存储名与键名（PreferencesManager 与 EntryBackupAbility 单一真源）
  public static readonly PREFS_STORE_NAME: string = 'jiyibi_ledger_prefs';
  public static readonly PREF_KEY_ACTIVE_FORM_IDS: string = 'active_form_ids';
  public static readonly PREF_KEY_WIDGET_SNAPSHOT: string = 'widget_snapshot_json';
  public static readonly PREF_KEY_LAST_BACKUP_AT: string = 'last_backup_at_ms';

  // AppStorage 同步键名
  public static readonly KEY_DATA_VERSION: string = 'ledgerDataVersion';
  public static readonly KEY_TOP_AVOID_PX: string = 'topAvoidAreaPx';
  public static readonly KEY_BOTTOM_AVOID_PX: string = 'bottomAvoidAreaPx';
  public static readonly KEY_HIDE_AMOUNT: string = 'hideAmountEnabled';
  public static readonly KEY_CURRENCY_SYMBOL: string = 'currencySymbol';
  public static readonly KEY_EXCHANGE_RATES_JSON: string = 'customExchangeRatesJson';
  public static readonly KEY_LAST_BACKUP_AT: string = 'lastBackupAtMs';
  public static readonly KEY_UPGRADE_BACKUP_AT: string = 'lastUpgradeBackupAtMs';
  public static readonly KEY_DB_READY: string = 'rdbInitialized';
  public static readonly KEY_APP_LOCK_ENABLED: string = 'appLockEnabled';
  public static readonly KEY_APP_LOCKED: string = 'appLocked';
  public static readonly KEY_SUPPRESS_NEXT_LOCK: string = 'suppressNextLock';
  public static readonly KEY_SUPPRESS_NEXT_LOCK_UNTIL: string = 'suppressNextLockUntilMs';
  public static readonly KEY_QUICK_RECORD_TRIGGER: string = 'quickRecordTrigger';
  public static readonly KEY_QUICK_RECORD_TYPE: string = 'quickRecordPresetType';
  public static readonly KEY_QUICK_RECORD_CATEGORY: string = 'quickRecordPresetCategory';
  public static readonly KEY_TARGET_TAB_TRIGGER: string = 'targetTabTrigger';
  public static readonly KEY_TARGET_TAB_INDEX: string = 'targetTabIndex';
  public static readonly KEY_OPEN_CALENDAR_TRIGGER: string = 'openCalendarTrigger';
  public static readonly KEY_OPEN_CALENDAR_DATE: string = 'openCalendarDate';
  public static readonly KEY_PRIVACY_AGREED: string = 'privacyPolicyAgreed';
  public static readonly KEY_PRIVACY_LOADED: string = 'privacyPolicyLoaded';

  // 隐私合规文档、版本发布与问题反馈入口网址（纯离线应用，仅在用户主动点击外链时唤起系统浏览器或应用市场）
  public static readonly PRIVACY_POLICY_VERSION: string = '2026年12月25日';
  public static readonly PRIVACY_POLICY_URL: string = 'https://antigeneeal394.github.io/JiYiBiLedger/privacy.html';
  public static readonly REPO_RELEASES_URL: string = 'https://github.com/antigeneeal394/JiYiBiLedger/releases';
  public static readonly FEEDBACK_ISSUES_URL: string = 'https://github.com/antigeneeal394/JiYiBiLedger/issues/new';
  public static readonly FEEDBACK_EMAIL: string = 'jiyibiledger@users.noreply.github.com';

  // 动态主题配色与外观模式 AppStorage 同步键名
  public static readonly KEY_SYSTEM_IS_DARK: string = 'systemIsDarkMode';
  public static readonly KEY_THEME_PALETTE: string = 'themePaletteId';
  public static readonly KEY_THEME_APPEARANCE: string = 'themeAppearanceMode';
  public static readonly KEY_THEME_IS_DARK: string = 'themeEffectiveIsDark';
  public static readonly KEY_THEME_PRIMARY: string = 'themePrimaryColor';
  public static readonly KEY_THEME_PRIMARY_DARK: string = 'themePrimaryDarkColor';
  public static readonly KEY_THEME_PRIMARY_SOFT: string = 'themePrimarySoftColor';
  public static readonly KEY_THEME_PRIMARY_SHADOW: string = 'themePrimaryShadowColor';
  public static readonly KEY_THEME_GRAD_START: string = 'themeGradStartColor';
  public static readonly KEY_THEME_GRAD_MID: string = 'themeGradMidColor';
  public static readonly KEY_THEME_GRAD_END: string = 'themeGradEndColor';
  public static readonly KEY_THEME_TIME_SLOT_LABEL: string = 'themeTimeSlotLabel';
  public static readonly KEY_THEME_TIME_SLOT_ICON: string = 'themeTimeSlotIcon';

  // 默认配置
  public static readonly DEFAULT_CURRENCY_SYMBOL: string = '¥';

  // 预设主题色板（年轻化薄荷马卡龙色系，用于新建账户与自定义分类）
  public static readonly COLOR_PALETTE: string[] = [
    '#12B896',
    '#FF6B74',
    '#F5B727',
    '#3B9EFF',
    '#8B6EFF',
    '#F45B84',
    '#1ECAD3',
    '#FF8547',
    '#2CC978',
    '#6B8299'
  ];

  // 自定义分类可选矢量图标（RemixIcon SVG，高分屏矢量清晰并支持动态染色）
  public static readonly CATEGORY_ICONS: string[] = [
    'ic_cat_food', 'ic_cat_drink', 'ic_cat_shopping', 'ic_cat_transport',
    'ic_cat_home', 'ic_cat_clothing', 'ic_cat_movie', 'ic_cat_medical',
    'ic_cat_study', 'ic_cat_gift', 'ic_cat_travel', 'ic_cat_pet',
    'ic_cat_digital', 'ic_cat_utility', 'ic_cat_fitness', 'ic_cat_beauty',
    'ic_cat_salary', 'ic_cat_parttime', 'ic_cat_invest', 'ic_cat_bonus',
    'ic_cat_refund', 'ic_cat_bank', 'ic_cat_card', 'ic_cat_bill', 'ic_cat_star'
  ];

  // 账户可选矢量图标（RemixIcon SVG）
  public static readonly ACCOUNT_ICONS: string[] = [
    'ic_acc_cash', 'ic_acc_wechat', 'ic_acc_alipay', 'ic_acc_bank',
    'ic_acc_credit', 'ic_acc_invest', 'ic_acc_wallet', 'ic_acc_coin'
  ];
}
