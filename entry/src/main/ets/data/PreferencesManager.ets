import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';
import { AppConstants } from '../common/constants/AppConstants';
import { Logger } from '../common/utils/Logger';

const PREFS_NAME: string = 'jiyibi_ledger_prefs';
const KEY_HIDE_AMOUNT: string = 'hide_amount';
const KEY_CURRENCY_SYMBOL: string = 'currency_symbol';
const KEY_DEFAULT_ACCOUNT_ID: string = 'default_account_id';
const KEY_DEMO_SEEDED: string = 'demo_seeded';
const KEY_APP_LOCK_PREF: string = 'app_lock_enabled';
const KEY_ACTIVE_FORM_IDS: string = 'active_form_ids';
const KEY_WIDGET_SNAPSHOT: string = 'widget_snapshot_json';

/**
 * 轻量偏好设置管理（基于 @kit.ArkData preferences）
 */
export class PreferencesManager {
  private static instance: PreferencesManager = new PreferencesManager();
  private pref: preferences.Preferences | null = null;
  private formIdsQueue: Promise<void> = Promise.resolve();

  private constructor() {}

  public static getInstance(): PreferencesManager {
    return PreferencesManager.instance;
  }

  public async init(context: common.Context): Promise<void> {
    if (this.pref !== null) {
      return;
    }
    try {
      this.pref = await preferences.getPreferences(context, PREFS_NAME);
      const hideAmount: boolean = await this.getHideAmount();
      const currencySymbol: string = await this.getCurrencySymbol();
      const appLockEnabled: boolean = await this.getAppLockEnabled();
      AppStorage.setOrCreate<boolean>(AppConstants.KEY_HIDE_AMOUNT, hideAmount);
      AppStorage.setOrCreate<string>(AppConstants.KEY_CURRENCY_SYMBOL, currencySymbol);
      AppStorage.setOrCreate<boolean>(AppConstants.KEY_APP_LOCK_ENABLED, appLockEnabled);
      Logger.info('PreferencesManager', 'Preferences initialized');
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.error('PreferencesManager', `Init failed: code=${error.code}, msg=${error.message}`);
    }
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

  public async hasSeededDemo(): Promise<boolean> {
    if (this.pref === null) {
      return false;
    }
    const val: preferences.ValueType = await this.pref.get(KEY_DEMO_SEEDED, false);
    return typeof val === 'boolean' ? val : false;
  }

  public async setSeededDemo(seeded: boolean): Promise<void> {
    if (this.pref === null) {
      return;
    }
    await this.pref.put(KEY_DEMO_SEEDED, seeded);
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

  public async getWidgetSnapshotJson(): Promise<string> {
    if (this.pref === null) {
      return '';
    }
    const val: preferences.ValueType = await this.pref.get(KEY_WIDGET_SNAPSHOT, '');
    return typeof val === 'string' ? val : '';
  }

  public async setWidgetSnapshotJson(json: string): Promise<void> {
    if (this.pref === null) {
      return;
    }
    await this.pref.put(KEY_WIDGET_SNAPSHOT, json);
    await this.pref.flush();
  }
}
