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

/**
 * 轻量偏好设置管理（基于 @kit.ArkData preferences）
 */
export class PreferencesManager {
  private static instance: PreferencesManager = new PreferencesManager();
  private pref: preferences.Preferences | null = null;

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
      AppStorage.setOrCreate<boolean>(AppConstants.KEY_HIDE_AMOUNT, hideAmount);
      AppStorage.setOrCreate<string>(AppConstants.KEY_CURRENCY_SYMBOL, currencySymbol);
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
}
