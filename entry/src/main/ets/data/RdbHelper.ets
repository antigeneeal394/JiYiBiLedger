import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';
import { DatabaseSchema } from '../common/constants/DatabaseSchema';
import { AppConstants } from '../common/constants/AppConstants';
import { DateUtils } from '../common/utils/DateUtils';
import { Logger } from '../common/utils/Logger';
import { AccountType } from '../model/AccountModel';
import { PRESET_CATEGORIES, PresetCategorySpec } from '../model/CategoryModel';

interface PresetAccountSeed {
  name: string;
  accountType: AccountType;
  balance: number;
  icon: string;
  color: string;
  includeInNetWorth: number;
  note: string;
  sortOrder: number;
}

const PRESET_ACCOUNTS: PresetAccountSeed[] = [
  {
    name: '微信零钱',
    accountType: AccountType.WECHAT,
    balance: 1850.00,
    icon: 'ic_acc_wechat',
    color: '#10C469',
    includeInNetWorth: 1,
    note: '日常扫码消费',
    sortOrder: 1
  },
  {
    name: '支付宝',
    accountType: AccountType.ALIPAY,
    balance: 2680.50,
    icon: 'ic_acc_alipay',
    color: '#3BA3F6',
    includeInNetWorth: 1,
    note: '余额与余额宝',
    sortOrder: 2
  },
  {
    name: '工资储蓄卡',
    accountType: AccountType.BANK_CARD,
    balance: 18500.00,
    icon: 'ic_acc_bank',
    color: '#12B896',
    includeInNetWorth: 1,
    note: '工资代发与储蓄',
    sortOrder: 3
  },
  {
    name: '现金钱包',
    accountType: AccountType.CASH,
    balance: 420.00,
    icon: 'ic_acc_cash',
    color: '#F5B727',
    includeInNetWorth: 1,
    note: '随身备用现金',
    sortOrder: 4
  },
  {
    name: '信用卡',
    accountType: AccountType.CREDIT_CARD,
    balance: -680.00,
    icon: 'ic_acc_credit',
    color: '#F25C69',
    includeInNetWorth: 1,
    note: '每月10日还款',
    sortOrder: 5
  }
];

/**
 * RelationalStore 单例管理类：负责建库、建表、版本迁移与首次预设数据初始化
 */
export class RdbHelper {
  private static instance: RdbHelper = new RdbHelper();
  private rdbStore: relationalStore.RdbStore | null = null;
  private initPromise: Promise<void> | null = null;

  private constructor() {}

  public static getInstance(): RdbHelper {
    return RdbHelper.instance;
  }

  public async init(context: common.Context): Promise<void> {
    if (this.rdbStore !== null) {
      return;
    }
    if (this.initPromise !== null) {
      await this.initPromise;
      return;
    }
    this.initPromise = this.doInit(context);
    try {
      await this.initPromise;
    } finally {
      this.initPromise = null;
    }
  }

  private async doInit(context: common.Context): Promise<void> {
    const config: relationalStore.StoreConfig = {
      name: DatabaseSchema.DB_NAME,
      securityLevel: relationalStore.SecurityLevel.S1
    };

    try {
      const store: relationalStore.RdbStore = await relationalStore.getRdbStore(context, config);
      this.rdbStore = store;

      await this.createSchema(store);
      if (store.version < DatabaseSchema.DB_VERSION) {
        await this.migrate(store, store.version, DatabaseSchema.DB_VERSION);
        store.version = DatabaseSchema.DB_VERSION;
      }

      await this.seedInitialPresetsIfNeeded(store);
      AppStorage.setOrCreate<boolean>(AppConstants.KEY_DB_READY, true);
      Logger.info('RdbHelper', `Database ready: ${DatabaseSchema.DB_NAME} (v${store.version})`);
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.error('RdbHelper', `Database init failed: code=${error.code}, msg=${error.message}`);
      throw new Error(error.message || '数据库初始化失败');
    }
  }

  public getStore(): relationalStore.RdbStore {
    if (this.rdbStore === null) {
      throw new Error('RdbStore 尚未初始化，请先调用 RdbHelper.getInstance().init(context)');
    }
    return this.rdbStore;
  }

  public isReady(): boolean {
    return this.rdbStore !== null;
  }

  private async createSchema(store: relationalStore.RdbStore): Promise<void> {
    await store.executeSql(DatabaseSchema.SQL_CREATE_ACCOUNTS);
    await store.executeSql(DatabaseSchema.SQL_CREATE_CATEGORIES);
    await store.executeSql(DatabaseSchema.SQL_CREATE_TRANSACTIONS);
    await store.executeSql(DatabaseSchema.SQL_CREATE_BUDGETS);
    await store.executeSql(DatabaseSchema.SQL_CREATE_RECURRING_RULES);
    await store.executeSql(DatabaseSchema.SQL_INDEX_TX_OCCURRED);
    await store.executeSql(DatabaseSchema.SQL_INDEX_TX_CATEGORY);
    await store.executeSql(DatabaseSchema.SQL_INDEX_TX_ACCOUNT);
    await store.executeSql(DatabaseSchema.SQL_INDEX_BUDGET_YM);
    await store.executeSql(DatabaseSchema.SQL_INDEX_RECURRING_NEXT);
  }

  private async migrate(store: relationalStore.RdbStore, oldVersion: number, newVersion: number): Promise<void> {
    Logger.info('RdbHelper', `Migrating database from v${oldVersion} to v${newVersion}`);
    if (oldVersion < 1 && newVersion >= 1) {
      await this.createSchema(store);
    }
    if (oldVersion < 2 && newVersion >= 2) {
      await store.executeSql(DatabaseSchema.SQL_CREATE_RECURRING_RULES);
      await store.executeSql(DatabaseSchema.SQL_INDEX_RECURRING_NEXT);
      Logger.info('RdbHelper', 'Migrated schema to v2 (recurring_rules)');
    }
  }

  private async queryRowCount(store: relationalStore.RdbStore, tableName: string): Promise<number> {
    const resultSet: relationalStore.ResultSet = await store.querySql(`SELECT COUNT(*) AS cnt FROM ${tableName}`);
    try {
      if (resultSet.goToFirstRow()) {
        return resultSet.getLong(0);
      }
      return 0;
    } finally {
      resultSet.close();
    }
  }

  private async seedInitialPresetsIfNeeded(store: relationalStore.RdbStore): Promise<void> {
    const now: number = Date.now();

    const categoryCount: number = await this.queryRowCount(store, DatabaseSchema.TABLE_CATEGORIES);
    if (categoryCount === 0) {
      store.beginTransaction();
      try {
        for (let i: number = 0; i < PRESET_CATEGORIES.length; i++) {
          const spec: PresetCategorySpec = PRESET_CATEGORIES[i];
          const bucket: relationalStore.ValuesBucket = {
            'name': spec.name,
            'transaction_type': spec.transactionType,
            'icon': spec.icon,
            'color': spec.color,
            'is_preset': 1,
            'sort_order': spec.sortOrder
          };
          await store.insert(DatabaseSchema.TABLE_CATEGORIES, bucket);
        }
        store.commit();
        Logger.info('RdbHelper', `Seeded ${PRESET_CATEGORIES.length} preset categories`);
      } catch (err) {
        store.rollBack();
        const error: BusinessError = err as BusinessError;
        Logger.error('RdbHelper', `Seed categories failed: ${error.message}`);
      }
    }

    const accountCount: number = await this.queryRowCount(store, DatabaseSchema.TABLE_ACCOUNTS);
    if (accountCount === 0) {
      store.beginTransaction();
      try {
        for (let i: number = 0; i < PRESET_ACCOUNTS.length; i++) {
          const acc: PresetAccountSeed = PRESET_ACCOUNTS[i];
          const bucket: relationalStore.ValuesBucket = {
            'name': acc.name,
            'account_type': acc.accountType,
            'balance': acc.balance,
            'icon': acc.icon,
            'color': acc.color,
            'include_in_net_worth': acc.includeInNetWorth,
            'note': acc.note,
            'sort_order': acc.sortOrder,
            'created_at': now
          };
          await store.insert(DatabaseSchema.TABLE_ACCOUNTS, bucket);
        }
        store.commit();
        Logger.info('RdbHelper', `Seeded ${PRESET_ACCOUNTS.length} preset accounts`);
      } catch (err) {
        store.rollBack();
        const error: BusinessError = err as BusinessError;
        Logger.error('RdbHelper', `Seed accounts failed: ${error.message}`);
      }
    }

    const budgetCount: number = await this.queryRowCount(store, DatabaseSchema.TABLE_BUDGETS);
    if (budgetCount === 0) {
      const today: Date = new Date(now);
      const currentYm: string = DateUtils.formatYearMonth(today.getFullYear(), today.getMonth() + 1);
      const bucket: relationalStore.ValuesBucket = {
        'year_month': currentYm,
        'category_id': 0,
        'amount': AppConstants.DEFAULT_MONTHLY_BUDGET,
        'updated_at': now
      };
      await store.insert(DatabaseSchema.TABLE_BUDGETS, bucket);
    }
  }
}
