import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { AppConstants } from '../common/constants/AppConstants';
import { AppearanceMode, ThemeManager, ThemePaletteId } from '../common/theme/ThemeManager';
import { ThemeRuntimeHelper } from '../common/theme/ThemeRuntimeHelper';
import { ExchangeRateManager } from '../common/utils/ExchangeRateManager';
import { FeedbackRecordItem } from '../common/utils/FeedbackHelper';
import { Logger } from '../common/utils/Logger';

const PREFS_NAME: string = AppConstants.PREFS_STORE_NAME;
const KEY_HIDE_AMOUNT: string = 'hide_amount';
const KEY_CURRENCY_SYMBOL: string = 'currency_symbol';
const KEY_EXCHANGE_RATES_PREF: string = 'custom_exchange_rates_json';
const KEY_LAST_BACKUP_AT_PREF: string = AppConstants.PREF_KEY_LAST_BACKUP_AT;
const KEY_DEFAULT_ACCOUNT_ID: string = 'default_account_id';
const KEY_APP_LOCK_PREF: string = 'app_lock_enabled';
const KEY_ACTIVE_FORM_IDS: string = AppConstants.PREF_KEY_ACTIVE_FORM_IDS;
const KEY_USER_CATEGORY_NOTES: string = 'user_category_notes_json';
const KEY_THEME_PALETTE_PREF: string = 'theme_palette_id';
const KEY_THEME_APPEARANCE_PREF: string = 'theme_appearance_mode';
const KEY_PRIVACY_AGREED_PREF: string = 'privacy_policy_agreed';
const KEY_FEEDBACK_HISTORY: string = 'feedback_history_json';
const KEY_LAST_APP_VERSION_CODE: string = 'last_app_version_code';
const KEY_LAST_UPGRADE_BACKUP_AT: string = 'last_upgrade_backup_at_ms';

interface UserCategoryNoteBucket {
  categoryId: number;
  notes: string[];
}

/**
 * 轻量偏好设置管理（基于 @kit.ArkData preferences）
 */
export class PreferencesManager {
  private static instance: PreferencesManager = new PreferencesManager();
  private pref: preferences.Preferences | null = null;
  private isLoaded: boolean = false;
  private initPromise: Promise<void> | null = null;
  private formIdsQueue: Promise<void> = Promise.resolve();
  private noteHistoryQueue: Promise<void> = Promise.resolve();
  private feedbackQueue: Promise<void> = Promise.resolve();
  private exchangeRateQueue: Promise<void> = Promise.resolve();

  private constructor() {}

  public static getInstance(): PreferencesManager {
    return PreferencesManager.instance;
  }

  public async init(context: common.Context, syncSystemColorMode: boolean = true): Promise<void> {
    if (this.isLoaded && this.pref !== null) {
      return;
    }
    if (this.initPromise !== null) {
      await this.initPromise;
      return;
    }
    this.initPromise = this.doInit(context, syncSystemColorMode);
    try {
      await this.initPromise;
    } finally {
      this.initPromise = null;
    }
  }

  private async doInit(context: common.Context, syncSystemColorMode: boolean): Promise<void> {
    try {
      const loadedPref: preferences.Preferences = await preferences.getPreferences(context, PREFS_NAME);
      this.pref = loadedPref;
      await this.syncAllToAppStorage(context, syncSystemColorMode);
      this.isLoaded = true;
      Logger.info('PreferencesManager', 'Preferences initialized');
    } catch (err) {
      const msg: string = Logger.extractErrorMessage(err as Object, 'Preferences init failed');
      AppStorage.setOrCreate<boolean>(AppConstants.KEY_PRIVACY_LOADED, true);
      Logger.error('PreferencesManager', `Init failed: ${msg}`);
    }
  }

  public isReady(): boolean {
    return this.pref !== null;
  }

  /**
   * 跨进程场景（EntryFormAbility 桌面卡片进程）重新从磁盘读取最新偏好设置
   */
  public async refreshFromDisk(context: common.Context, syncSystemColorMode: boolean = false): Promise<void> {
    try {
      await preferences.removePreferencesFromCache(context, { name: PREFS_NAME });
      this.pref = await preferences.getPreferences(context, PREFS_NAME);
      await this.syncAllToAppStorage(context, syncSystemColorMode);
      this.isLoaded = true;
    } catch (err) {
      const msg: string = Logger.extractErrorMessage(err as Object, 'Preferences refresh failed');
      Logger.warn('PreferencesManager', `refreshFromDisk skipped: ${msg}`);
    }
  }

  private async syncAllToAppStorage(context: common.Context, syncSystemColorMode: boolean): Promise<void> {
    const privacyAgreed: boolean = await this.getPrivacyAgreed();
    const hideAmount: boolean = await this.getHideAmount();
    const currencySymbol: string = await this.getCurrencySymbol();
    const exchangeRatesJson: string = await this.getCustomExchangeRatesJson();
    const lastBackupAt: number = await this.getLastBackupAt();
    const lastUpgradeBackupAt: number = await this.getLastUpgradeBackupAt();
    const appLockEnabled: boolean = await this.getAppLockEnabled();
    const themePalette: string = await this.getThemePalette();
    const appearanceMode: string = await this.getAppearanceMode();
    const systemIsDark: boolean = AppStorage.get<boolean>(AppConstants.KEY_SYSTEM_IS_DARK) ?? false;
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_PRIVACY_AGREED, privacyAgreed);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_PRIVACY_LOADED, true);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_HIDE_AMOUNT, hideAmount);
    AppStorage.setOrCreate<string>(AppConstants.KEY_CURRENCY_SYMBOL, currencySymbol);
    AppStorage.setOrCreate<string>(AppConstants.KEY_EXCHANGE_RATES_JSON, exchangeRatesJson);
    AppStorage.setOrCreate<number>(AppConstants.KEY_LAST_BACKUP_AT, lastBackupAt);
    AppStorage.setOrCreate<number>(AppConstants.KEY_UPGRADE_BACKUP_AT, lastUpgradeBackupAt);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_APP_LOCK_ENABLED, appLockEnabled);
    // 冷启动阶段若已同意隐私且开启应用锁，立即置为锁定状态以消除首帧闪露账本
    if (syncSystemColorMode && privacyAgreed && appLockEnabled) {
      AppStorage.setOrCreate<boolean>(AppConstants.KEY_APP_LOCKED, true);
    }
    ThemeRuntimeHelper.applyTheme(context, themePalette, appearanceMode, systemIsDark, Date.now(), syncSystemColorMode);
  }

  public async getPrivacyAgreed(): Promise<boolean> {
    if (this.pref === null) {
      return false;
    }
    const val: preferences.ValueType = await this.pref.get(KEY_PRIVACY_AGREED_PREF, false);
    return typeof val === 'boolean' ? val : false;
  }

  public async setPrivacyAgreed(agreed: boolean): Promise<void> {
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_PRIVACY_AGREED, agreed);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_PRIVACY_LOADED, true);
    if (this.pref === null) {
      return;
    }
    await this.pref.put(KEY_PRIVACY_AGREED_PREF, agreed);
    await this.pref.flush();
  }

  public async getThemePalette(): Promise<string> {
    if (this.pref === null) {
      return ThemePaletteId.EMERALD;
    }
    const val: preferences.ValueType = await this.pref.get(KEY_THEME_PALETTE_PREF, ThemePaletteId.EMERALD);
    return typeof val === 'string' ? ThemeManager.normalizePaletteId(val) : ThemePaletteId.EMERALD;
  }

  public async setThemePalette(paletteId: string, context?: common.Context): Promise<void> {
    const normalized: string = ThemeManager.normalizePaletteId(paletteId);
    const appearanceMode: string = AppStorage.get<string>(AppConstants.KEY_THEME_APPEARANCE) ?? AppearanceMode.SYSTEM;
    const systemIsDark: boolean = AppStorage.get<boolean>(AppConstants.KEY_SYSTEM_IS_DARK) ?? false;
    ThemeRuntimeHelper.applyTheme(context, normalized, appearanceMode, systemIsDark, Date.now(), false);
    if (this.pref === null) {
      return;
    }
    await this.pref.put(KEY_THEME_PALETTE_PREF, normalized);
    await this.pref.flush();
  }

  public async getAppearanceMode(): Promise<string> {
    if (this.pref === null) {
      return AppearanceMode.SYSTEM;
    }
    const val: preferences.ValueType = await this.pref.get(KEY_THEME_APPEARANCE_PREF, AppearanceMode.SYSTEM);
    return typeof val === 'string' ? ThemeManager.normalizeAppearanceMode(val) : AppearanceMode.SYSTEM;
  }

  public async setAppearanceMode(mode: string, context?: common.Context): Promise<void> {
    const normalized: string = ThemeManager.normalizeAppearanceMode(mode);
    const paletteId: string = AppStorage.get<string>(AppConstants.KEY_THEME_PALETTE) ?? ThemePaletteId.EMERALD;
    const systemIsDark: boolean = AppStorage.get<boolean>(AppConstants.KEY_SYSTEM_IS_DARK) ?? false;
    ThemeRuntimeHelper.applyTheme(context, paletteId, normalized, systemIsDark);
    if (this.pref === null) {
      return;
    }
    await this.pref.put(KEY_THEME_APPEARANCE_PREF, normalized);
    await this.pref.flush();
  }

  public async getHideAmount(): Promise<boolean> {
    if (this.pref === null) {
      return false;
    }
    const val: preferences.ValueType = await this.pref.get(KEY_HIDE_AMOUNT, false);
    return typeof val === 'boolean' ? val : false;
  }

  public async setHideAmount(hide: boolean): Promise<void> {
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_HIDE_AMOUNT, hide);
    if (this.pref === null) {
      return;
    }
    await this.pref.put(KEY_HIDE_AMOUNT, hide);
    await this.pref.flush();
  }

  public async getCurrencySymbol(): Promise<string> {
    if (this.pref === null) {
      return AppConstants.DEFAULT_CURRENCY_SYMBOL;
    }
    const val: preferences.ValueType = await this.pref.get(
      KEY_CURRENCY_SYMBOL,
      AppConstants.DEFAULT_CURRENCY_SYMBOL
    );
    return typeof val === 'string' && val.length > 0 ? val : AppConstants.DEFAULT_CURRENCY_SYMBOL;
  }

  public async setCurrencySymbol(symbol: string): Promise<void> {
    const normalized: string = symbol.trim().length > 0 ? symbol.trim() : AppConstants.DEFAULT_CURRENCY_SYMBOL;
    AppStorage.setOrCreate<string>(AppConstants.KEY_CURRENCY_SYMBOL, normalized);
    if (this.pref === null) {
      return;
    }
    await this.pref.put(KEY_CURRENCY_SYMBOL, normalized);
    await this.pref.flush();
  }

  public async getDefaultAccountId(): Promise<number> {
    if (this.pref === null) {
      return 0;
    }
    const val: preferences.ValueType = await this.pref.get(KEY_DEFAULT_ACCOUNT_ID, 0);
    return typeof val === 'number' ? val : 0;
  }

  public async setDefaultAccountId(accountId: number): Promise<void> {
    if (this.pref === null) {
      return;
    }
    await this.pref.put(KEY_DEFAULT_ACCOUNT_ID, accountId);
    await this.pref.flush();
  }

  public async getAppLockEnabled(): Promise<boolean> {
    if (this.pref === null) {
      return false;
    }
    const val: preferences.ValueType = await this.pref.get(KEY_APP_LOCK_PREF, false);
    return typeof val === 'boolean' ? val : false;
  }

  public async setAppLockEnabled(enabled: boolean): Promise<void> {
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_APP_LOCK_ENABLED, enabled);
    if (this.pref === null) {
      return;
    }
    await this.pref.put(KEY_APP_LOCK_PREF, enabled);
    await this.pref.flush();
  }

  public async getActiveFormIds(): Promise<string[]> {
    if (this.pref === null) {
      return [];
    }
    const val: preferences.ValueType = await this.pref.get(KEY_ACTIVE_FORM_IDS, '');
    if (typeof val !== 'string' || val.trim().length === 0) {
      return [];
    }
    const rawParts: string[] = val.split(',');
    const result: string[] = [];
    for (let i: number = 0; i < rawParts.length; i++) {
      const id: string = rawParts[i].trim();
      if (id.length > 0 && result.indexOf(id) < 0) {
        result.push(id);
      }
    }
    return result;
  }

  public async addFormId(formId: string): Promise<void> {
    const trimmed: string = formId.trim();
    if (trimmed.length === 0 || this.pref === null) {
      return;
    }
    const task: Promise<void> = this.formIdsQueue.then(async () => {
      if (this.pref === null) {
        return;
      }
      const current: string[] = await this.getActiveFormIds();
      if (current.indexOf(trimmed) < 0) {
        current.push(trimmed);
        await this.pref.put(KEY_ACTIVE_FORM_IDS, current.join(','));
        await this.pref.flush();
      }
    });
    this.formIdsQueue = task.catch(() => {});
    await task;
  }

  public async removeFormId(formId: string): Promise<void> {
    const trimmed: string = formId.trim();
    if (trimmed.length === 0 || this.pref === null) {
      return;
    }
    const task: Promise<void> = this.formIdsQueue.then(async () => {
      if (this.pref === null) {
        return;
      }
      const current: string[] = await this.getActiveFormIds();
      const filtered: string[] = [];
      for (let i: number = 0; i < current.length; i++) {
        if (current[i] !== trimmed) {
          filtered.push(current[i]);
        }
      }
      await this.pref.put(KEY_ACTIVE_FORM_IDS, filtered.join(','));
      await this.pref.flush();
    });
    this.formIdsQueue = task.catch(() => {});
    await task;
  }

  private parseUserNoteBuckets(rawJson: string): UserCategoryNoteBucket[] {
    if (rawJson.trim().length === 0) {
      return [];
    }
    try {
      const rawArr: UserCategoryNoteBucket[] = JSON.parse(rawJson) as UserCategoryNoteBucket[];
      if (!Array.isArray(rawArr)) {
        return [];
      }
      const buckets: UserCategoryNoteBucket[] = [];
      for (let i: number = 0; i < rawArr.length; i++) {
        const item: UserCategoryNoteBucket = rawArr[i];
        if (item !== undefined && item !== null &&
          typeof item.categoryId === 'number' && Number.isInteger(item.categoryId) && item.categoryId >= 0 &&
          Array.isArray(item.notes)) {
          const cleanNotes: string[] = [];
          for (let j: number = 0; j < item.notes.length; j++) {
            const n: string = typeof item.notes[j] === 'string' ? item.notes[j].trim() : '';
            if (n.length > 0 && cleanNotes.indexOf(n) < 0) {
              cleanNotes.push(n);
            }
          }
          if (cleanNotes.length > 0) {
            buckets.push({ categoryId: item.categoryId, notes: cleanNotes });
          }
        }
      }
      return buckets;
    } catch (_err) {
      return [];
    }
  }

  private bucketsToMap(buckets: UserCategoryNoteBucket[]): Map<number, string[]> {
    const map: Map<number, string[]> = new Map<number, string[]>();
    for (let i: number = 0; i < buckets.length; i++) {
      const copy: string[] = [];
      for (let j: number = 0; j < buckets[i].notes.length; j++) {
        copy.push(buckets[i].notes[j]);
      }
      map.set(buckets[i].categoryId, copy);
    }
    return map;
  }

  private async saveUserNoteBuckets(buckets: UserCategoryNoteBucket[]): Promise<void> {
    if (this.pref === null) {
      return;
    }
    await this.pref.put(KEY_USER_CATEGORY_NOTES, JSON.stringify(buckets));
    await this.pref.flush();
  }

  /**
   * 获取用户在各分类（含转账 key=0）亲手填写保存过的历史备注映射
   */
  public async getUserCategoryNotesMap(): Promise<Map<number, string[]>> {
    if (this.pref === null) {
      return new Map<number, string[]>();
    }
    const val: preferences.ValueType = await this.pref.get(KEY_USER_CATEGORY_NOTES, '');
    const raw: string = typeof val === 'string' ? val : '';
    return this.bucketsToMap(this.parseUserNoteBuckets(raw));
  }

  /**
   * 仅在用户主动填写并保存账单时，将该备注绑定记录到对应分类名下（不记录演示数据）
   */
  public async recordUserCategoryNote(
    categoryId: number,
    note: string,
    maxPerCategory: number = 10
  ): Promise<Map<number, string[]>> {
    const trimmed: string = note.trim();
    if (trimmed.length === 0 || categoryId < 0 || this.pref === null) {
      return await this.getUserCategoryNotesMap();
    }
    const safeMax: number = Math.max(1, Math.floor(maxPerCategory));
    let latestMap: Map<number, string[]> = new Map<number, string[]>();
    const task: Promise<void> = this.noteHistoryQueue.then(async () => {
      if (this.pref === null) {
        return;
      }
      const val: preferences.ValueType = await this.pref.get(KEY_USER_CATEGORY_NOTES, '');
      const buckets: UserCategoryNoteBucket[] = this.parseUserNoteBuckets(typeof val === 'string' ? val : '');
      let found: boolean = false;
      for (let i: number = 0; i < buckets.length; i++) {
        if (buckets[i].categoryId === categoryId) {
          const nextNotes: string[] = [trimmed];
          for (let j: number = 0; j < buckets[i].notes.length && nextNotes.length < safeMax; j++) {
            if (buckets[i].notes[j] !== trimmed) {
              nextNotes.push(buckets[i].notes[j]);
            }
          }
          buckets[i].notes = nextNotes;
          found = true;
          break;
        }
      }
      if (!found) {
        buckets.push({ categoryId: categoryId, notes: [trimmed] });
      }
      await this.saveUserNoteBuckets(buckets);
      latestMap = this.bucketsToMap(buckets);
    });
    this.noteHistoryQueue = task.catch(() => {});
    await task;
    return latestMap;
  }

  /**
   * 删除用户在指定分类下保存的某条历史备注
   */
  public async removeUserCategoryNote(categoryId: number, note: string): Promise<Map<number, string[]>> {
    const trimmed: string = note.trim();
    if (trimmed.length === 0 || this.pref === null) {
      return await this.getUserCategoryNotesMap();
    }
    let latestMap: Map<number, string[]> = new Map<number, string[]>();
    const task: Promise<void> = this.noteHistoryQueue.then(async () => {
      if (this.pref === null) {
        return;
      }
      const val: preferences.ValueType = await this.pref.get(KEY_USER_CATEGORY_NOTES, '');
      const buckets: UserCategoryNoteBucket[] = this.parseUserNoteBuckets(typeof val === 'string' ? val : '');
      const nextBuckets: UserCategoryNoteBucket[] = [];
      for (let i: number = 0; i < buckets.length; i++) {
        if (buckets[i].categoryId !== categoryId) {
          nextBuckets.push(buckets[i]);
          continue;
        }
        const remain: string[] = [];
        for (let j: number = 0; j < buckets[i].notes.length; j++) {
          if (buckets[i].notes[j] !== trimmed) {
            remain.push(buckets[i].notes[j]);
          }
        }
        if (remain.length > 0) {
          nextBuckets.push({ categoryId: categoryId, notes: remain });
        }
      }
      await this.saveUserNoteBuckets(nextBuckets);
      latestMap = this.bucketsToMap(nextBuckets);
    });
    this.noteHistoryQueue = task.catch(() => {});
    await task;
    return latestMap;
  }

  /**
   * 分类删除或迁移时，同步迁移或清理对应的用户备注历史
   */
  public async migrateOrDeleteUserCategoryNotes(
    fromCategoryId: number,
    toCategoryId: number,
    maxPerCategory: number = 10
  ): Promise<void> {
    if (fromCategoryId <= 0 || this.pref === null) {
      return;
    }
    const safeMax: number = Math.max(1, Math.floor(maxPerCategory));
    const task: Promise<void> = this.noteHistoryQueue.then(async () => {
      if (this.pref === null) {
        return;
      }
      const val: preferences.ValueType = await this.pref.get(KEY_USER_CATEGORY_NOTES, '');
      const buckets: UserCategoryNoteBucket[] = this.parseUserNoteBuckets(typeof val === 'string' ? val : '');
      let sourceNotes: string[] = [];
      const nextBuckets: UserCategoryNoteBucket[] = [];
      for (let i: number = 0; i < buckets.length; i++) {
        if (buckets[i].categoryId === fromCategoryId) {
          sourceNotes = buckets[i].notes;
        } else {
          nextBuckets.push(buckets[i]);
        }
      }
      if (sourceNotes.length === 0) {
        return;
      }
      if (toCategoryId > 0 && toCategoryId !== fromCategoryId) {
        let targetBucket: UserCategoryNoteBucket | null = null;
        for (let i: number = 0; i < nextBuckets.length; i++) {
          if (nextBuckets[i].categoryId === toCategoryId) {
            targetBucket = nextBuckets[i];
            break;
          }
        }
        if (targetBucket === null) {
          nextBuckets.push({
            categoryId: toCategoryId,
            notes: sourceNotes.slice(0, safeMax)
          });
        } else {
          for (let j: number = 0; j < sourceNotes.length && targetBucket.notes.length < safeMax; j++) {
            if (targetBucket.notes.indexOf(sourceNotes[j]) < 0) {
              targetBucket.notes.push(sourceNotes[j]);
            }
          }
        }
      }
      await this.saveUserNoteBuckets(nextBuckets);
    });
    this.noteHistoryQueue = task.catch(() => {});
    await task;
  }

  /**
   * 备份恢复后清理旧账本遗留的分类备注历史，避免分类 ID 重映射错位
   */
  public async clearAllUserCategoryNotes(): Promise<void> {
    if (this.pref === null) {
      return;
    }
    const task: Promise<void> = this.noteHistoryQueue.then(async () => {
      if (this.pref === null) {
        return;
      }
      await this.pref.put(KEY_USER_CATEGORY_NOTES, '');
      await this.pref.flush();
    });
    this.noteHistoryQueue = task.catch(() => {});
    await task;
  }

  private parseFeedbackRecords(rawJson: string): FeedbackRecordItem[] {
    if (rawJson.trim().length === 0) {
      return [];
    }
    try {
      const rawArr: FeedbackRecordItem[] = JSON.parse(rawJson) as FeedbackRecordItem[];
      if (!Array.isArray(rawArr)) {
        return [];
      }
      const result: FeedbackRecordItem[] = [];
      for (let i: number = 0; i < rawArr.length; i++) {
        const item: FeedbackRecordItem = rawArr[i];
        if (item !== undefined && item !== null &&
          typeof item.id === 'string' && item.id.trim().length > 0 &&
          typeof item.content === 'string' && item.content.trim().length > 0) {
          result.push({
            id: item.id.trim(),
            category: typeof item.category === 'string' && item.category.trim().length > 0 ? item.category.trim() : '其他反馈',
            content: item.content.trim(),
            contact: typeof item.contact === 'string' ? item.contact.trim() : '',
            includeDiagnostics: typeof item.includeDiagnostics === 'boolean' ? item.includeDiagnostics : true,
            channel: typeof item.channel === 'string' && item.channel.trim().length > 0 ? item.channel.trim() : '已复制',
            createdAt: typeof item.createdAt === 'number' && Number.isFinite(item.createdAt) && item.createdAt > 0 ? item.createdAt : Date.now(),
            fullReport: typeof item.fullReport === 'string' && item.fullReport.length > 0 ? item.fullReport : item.content.trim()
          });
        }
      }
      return result;
    } catch (_err) {
      return [];
    }
  }

  private async saveFeedbackRecords(records: FeedbackRecordItem[]): Promise<void> {
    if (this.pref === null) {
      return;
    }
    await this.pref.put(KEY_FEEDBACK_HISTORY, JSON.stringify(records));
    await this.pref.flush();
  }

  /**
   * 获取本机保存的问题反馈历史记录（按时间倒序）
   */
  public async getFeedbackRecords(): Promise<FeedbackRecordItem[]> {
    if (this.pref === null) {
      return [];
    }
    const val: preferences.ValueType = await this.pref.get(KEY_FEEDBACK_HISTORY, '');
    const raw: string = typeof val === 'string' ? val : '';
    return this.parseFeedbackRecords(raw);
  }

  /**
   * 追加一条问题反馈记录到本地历史（默认最多保留最近 20 条）
   */
  public async addFeedbackRecord(
    record: FeedbackRecordItem,
    maxCount: number = 20
  ): Promise<FeedbackRecordItem[]> {
    if (record.content.trim().length === 0 || this.pref === null) {
      return await this.getFeedbackRecords();
    }
    const safeMax: number = Math.max(1, maxCount);
    let latest: FeedbackRecordItem[] = [];
    const task: Promise<void> = this.feedbackQueue.then(async () => {
      if (this.pref === null) {
        return;
      }
      const val: preferences.ValueType = await this.pref.get(KEY_FEEDBACK_HISTORY, '');
      const current: FeedbackRecordItem[] = this.parseFeedbackRecords(typeof val === 'string' ? val : '');
      const next: FeedbackRecordItem[] = [record];
      for (let i: number = 0; i < current.length && next.length < safeMax; i++) {
        if (current[i].id !== record.id) {
          next.push(current[i]);
        }
      }
      await this.saveFeedbackRecords(next);
      latest = next;
    });
    this.feedbackQueue = task.catch(() => {});
    await task;
    return latest;
  }

  /**
   * 删除本机保存的某条问题反馈历史记录
   */
  public async deleteFeedbackRecord(recordId: string): Promise<FeedbackRecordItem[]> {
    const trimmed: string = recordId.trim();
    if (trimmed.length === 0 || this.pref === null) {
      return await this.getFeedbackRecords();
    }
    let latest: FeedbackRecordItem[] = [];
    const task: Promise<void> = this.feedbackQueue.then(async () => {
      if (this.pref === null) {
        return;
      }
      const val: preferences.ValueType = await this.pref.get(KEY_FEEDBACK_HISTORY, '');
      const current: FeedbackRecordItem[] = this.parseFeedbackRecords(typeof val === 'string' ? val : '');
      const next: FeedbackRecordItem[] = [];
      for (let i: number = 0; i < current.length; i++) {
        if (current[i].id !== trimmed) {
          next.push(current[i]);
        }
      }
      await this.saveFeedbackRecords(next);
      latest = next;
    });
    this.feedbackQueue = task.catch(() => {});
    await task;
    return latest;
  }

  /**
   * 获取自定义离线参考汇率 JSON（空串表示全部使用内置参考汇率）
   */
  public async getCustomExchangeRatesJson(): Promise<string> {
    if (this.pref === null) {
      return '';
    }
    const val: preferences.ValueType = await this.pref.get(KEY_EXCHANGE_RATES_PREF, '');
    return typeof val === 'string' ? val : '';
  }

  /**
   * 修改并持久化单个外币对人民币（CNY）的单位汇率，并实时同步 AppStorage
   */
  public async setCustomExchangeRate(code: string, rateToCny: number): Promise<string> {
    const upper: string = code.trim().toUpperCase();
    if (upper === 'CNY' || !ExchangeRateManager.isValidRate(rateToCny)) {
      return AppStorage.get<string>(AppConstants.KEY_EXCHANGE_RATES_JSON) ?? '';
    }
    let latestJson: string = '';
    const task: Promise<void> = this.exchangeRateQueue.then(async () => {
      const currentRaw: string = this.pref !== null
        ? await this.getCustomExchangeRatesJson()
        : (AppStorage.get<string>(AppConstants.KEY_EXCHANGE_RATES_JSON) ?? '');
      const map: Map<string, number> = ExchangeRateManager.parseCustomRatesJson(currentRaw);
      map.set(upper, rateToCny);
      latestJson = ExchangeRateManager.serializeCustomRates(map);
      AppStorage.setOrCreate<string>(AppConstants.KEY_EXCHANGE_RATES_JSON, latestJson);
      if (this.pref !== null) {
        await this.pref.put(KEY_EXCHANGE_RATES_PREF, latestJson);
        await this.pref.flush();
      }
    });
    this.exchangeRateQueue = task.catch(() => {});
    await task;
    return latestJson;
  }

  /**
   * 一键恢复全部币种为内置默认参考汇率
   */
  public async resetCustomExchangeRates(): Promise<string> {
    const task: Promise<void> = this.exchangeRateQueue.then(async () => {
      AppStorage.setOrCreate<string>(AppConstants.KEY_EXCHANGE_RATES_JSON, '');
      if (this.pref !== null) {
        await this.pref.put(KEY_EXCHANGE_RATES_PREF, '');
        await this.pref.flush();
      }
    });
    this.exchangeRateQueue = task.catch(() => {});
    await task;
    return '';
  }

  public async getLastBackupAt(): Promise<number> {
    if (this.pref === null) {
      return 0;
    }
    const val: preferences.ValueType = await this.pref.get(KEY_LAST_BACKUP_AT_PREF, 0);
    return typeof val === 'number' && Number.isFinite(val) && val > 0 ? Math.floor(val) : 0;
  }

  public async setLastBackupAt(timestampMs: number): Promise<void> {
    const safeTs: number = Number.isFinite(timestampMs) && timestampMs > 0 ? Math.floor(timestampMs) : 0;
    AppStorage.setOrCreate<number>(AppConstants.KEY_LAST_BACKUP_AT, safeTs);
    if (this.pref === null) {
      return;
    }
    await this.pref.put(KEY_LAST_BACKUP_AT_PREF, safeTs);
    await this.pref.flush();
  }

  public async getLastAppVersionCode(): Promise<number> {
    if (this.pref === null) {
      return 0;
    }
    const val: preferences.ValueType = await this.pref.get(KEY_LAST_APP_VERSION_CODE, 0);
    return typeof val === 'number' && Number.isFinite(val) && val > 0 ? Math.floor(val) : 0;
  }

  public async setLastAppVersionCode(versionCode: number): Promise<void> {
    if (this.pref === null || !Number.isFinite(versionCode) || versionCode <= 0) {
      return;
    }
    const safeCode: number = Math.floor(versionCode);
    await this.pref.put(KEY_LAST_APP_VERSION_CODE, safeCode);
    await this.pref.flush();
  }

  public async getLastUpgradeBackupAt(): Promise<number> {
    if (this.pref === null) {
      return 0;
    }
    const val: preferences.ValueType = await this.pref.get(KEY_LAST_UPGRADE_BACKUP_AT, 0);
    return typeof val === 'number' && Number.isFinite(val) && val > 0 ? Math.floor(val) : 0;
  }

  public async setLastUpgradeBackupAt(timestampMs: number): Promise<void> {
    const safeTs: number = Number.isFinite(timestampMs) && timestampMs > 0 ? Math.floor(timestampMs) : 0;
    AppStorage.setOrCreate<number>(AppConstants.KEY_UPGRADE_BACKUP_AT, safeTs);
    if (this.pref === null) {
      return;
    }
    await this.pref.put(KEY_LAST_UPGRADE_BACKUP_AT, safeTs);
    await this.pref.flush();
  }

  /**
   * 退后台或进程销毁前强制将 Preferences 缓存落盘，防止覆盖更新中断丢失最新偏好设置
   */
  public async flushSafely(): Promise<void> {
    if (this.pref === null) {
      return;
    }
    try {
      await this.pref.flush();
    } catch (err) {
      Logger.warn('PreferencesManager', `flushSafely skipped: ${Logger.extractErrorMessage(err as Object, 'flush error')}`);
    }
  }
}
