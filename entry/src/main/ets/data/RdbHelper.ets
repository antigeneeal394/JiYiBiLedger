import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { DatabaseSchema } from '../common/constants/DatabaseSchema';
import { AppConstants } from '../common/constants/AppConstants';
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
    balance: 0,
    icon: 'ic_acc_wechat',
    color: '#10C469',
    includeInNetWorth: 1,
    note: '日常扫码消费',
    sortOrder: 1
  },
  {
    name: '支付宝',
    accountType: AccountType.ALIPAY,
    balance: 0,
    icon: 'ic_acc_alipay',
    color: '#3BA3F6',
    includeInNetWorth: 1,
    note: '余额与余额宝',
    sortOrder: 2
  },
  {
    name: '工资储蓄卡',
    accountType: AccountType.BANK_CARD,
    balance: 0,
    icon: 'ic_acc_bank',
    color: '#12B896',
    includeInNetWorth: 1,
    note: '工资代发与储蓄',
    sortOrder: 3
  },
  {
    name: '现金钱包',
    accountType: AccountType.CASH,
    balance: 0,
    icon: 'ic_acc_cash',
    color: '#F5B727',
    includeInNetWorth: 1,
    note: '随身备用现金',
    sortOrder: 4
  },
  {
    name: '信用卡',
    accountType: AccountType.CREDIT_CARD,
    balance: 0,
    icon: 'ic_acc_credit',
    color: '#F25C69',
    includeInNetWorth: 1,
    note: '信用卡消费与还款',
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
  private txQueue: Promise<void> = Promise.resolve();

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

      const currentVersion: number = store.version;
      if (currentVersion === 0) {
        await this.createSchema(store);
        store.version = DatabaseSchema.DB_VERSION;
      } else if (currentVersion < DatabaseSchema.DB_VERSION) {
        await this.backupBeforeMigrationSafely(store, currentVersion);
        try {
          await this.runWithStoreTransaction(store, async () => {
            await this.migrate(store, currentVersion, DatabaseSchema.DB_VERSION);
          }, 'RdbHelper');
        } catch (migrateErr) {
          const msg: string = Logger.extractErrorMessage(migrateErr as Object, '数据库升级迁移失败，已自动回滚保留原数据');
          Logger.error(
            'RdbHelper',
            `Migration v${currentVersion}->v${DatabaseSchema.DB_VERSION} rolled back: ${msg}`
          );
          throw new Error(msg);
        }
        store.version = DatabaseSchema.DB_VERSION;
        await this.createSchema(store);
      } else if (currentVersion > DatabaseSchema.DB_VERSION) {
        // 降级保护：绝不回退版本号、绝不删表清库，仅以兼容模式保留现有数据
        Logger.warn(
          'RdbHelper',
          `Database v${currentVersion} is newer than app schema v${DatabaseSchema.DB_VERSION}; preserving data without downgrade`
        );
        await this.createSchema(store);
      } else {
        await this.createSchema(store);
      }

      await this.seedInitialPresetsIfNeeded(store);
      this.rdbStore = store;
      AppStorage.setOrCreate<boolean>(AppConstants.KEY_DB_READY, true);
      Logger.info('RdbHelper', `Database ready: ${DatabaseSchema.DB_NAME} (v${store.version})`);
    } catch (err) {
      const msg: string = Logger.extractErrorMessage(err as Object, '数据库初始化失败');
      Logger.error('RdbHelper', `Database init failed: ${msg}`);
      throw new Error(msg);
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

  /**
   * 串行化执行数据库写事务，防止并发异步 beginTransaction()/commit() 交错导致事务损坏
   */
  public async runInTransaction<T>(fn: () => Promise<T>, moduleTag: string = 'RdbHelper'): Promise<T> {
    const store: relationalStore.RdbStore = this.getStore();
    return await this.runWithStoreTransaction(store, fn, moduleTag);
  }

  private async runWithStoreTransaction<T>(
    store: relationalStore.RdbStore,
    fn: () => Promise<T>,
    moduleTag: string
  ): Promise<T> {
    const prev: Promise<void> = this.txQueue;
    let release: (() => void) | null = null;
    this.txQueue = new Promise<void>((resolve: () => void) => {
      release = resolve;
    });
    await prev;
    let began: boolean = false;
    try {
      store.beginTransaction();
      began = true;
      const result: T = await fn();
      store.commit();
      began = false;
      return result;
    } catch (err) {
      if (began) {
        RdbHelper.rollBackSafely(store, moduleTag);
      }
      throw err instanceof Error ? err : new Error(Logger.extractErrorMessage(err as Object, '数据库事务执行失败'));
    } finally {
      if (release !== null) {
        release();
      }
    }
  }

  /**
   * 安全回滚数据库事务，避免回滚二次异常掩盖原始错误
   */
  public static rollBackSafely(store: relationalStore.RdbStore, moduleTag: string = 'RdbHelper'): void {
    try {
      store.rollBack();
    } catch (rollbackErr) {
      const msg: string = Logger.extractErrorMessage(rollbackErr as Object, 'rollBack error');
      Logger.warn(moduleTag, `rollBack skipped: ${msg}`);
    }
  }

  /**
   * 主动将 SQLite WAL 日志合并回主库文件，防止退后台或覆盖更新前尚有未落盘事务
   */
  public async checkpointSafely(truncate: boolean = false): Promise<boolean> {
    if (this.rdbStore === null) {
      return false;
    }
    const mode: string = truncate ? 'TRUNCATE' : 'PASSIVE';
    try {
      const rs: relationalStore.ResultSet = await this.rdbStore.querySql(`PRAGMA wal_checkpoint(${mode})`);
      try {
        if (rs.goToFirstRow()) {
          const busy: number = rs.getLong(0);
          const logPages: number = rs.getLong(1);
          const checkpointed: number = rs.getLong(2);
          Logger.info(
            'RdbHelper',
            `WAL checkpoint(${mode}): busy=${busy}, log=${logPages}, checkpointed=${checkpointed}`
          );
          return busy === 0;
        }
        return false;
      } finally {
        rs.close();
      }
    } catch (err) {
      const msg: string = Logger.extractErrorMessage(err as Object, 'checkpoint error');
      Logger.warn('RdbHelper', `WAL checkpoint(${mode}) skipped: ${msg}`);
      return false;
    }
  }

  /**
   * 校验当前 SQLite 数据库物理完整性（遍历全部返回行）
   */
  public async verifyIntegrity(): Promise<boolean> {
    if (this.rdbStore === null) {
      return false;
    }
    try {
      const rs: relationalStore.ResultSet = await this.rdbStore.querySql('PRAGMA integrity_check');
      try {
        let rowCount: number = 0;
        let allOk: boolean = true;
        while (rs.goToNextRow()) {
          rowCount += 1;
          const val: string = rs.getString(0).trim().toLowerCase();
          if (val !== 'ok') {
            allOk = false;
            Logger.error('RdbHelper', `integrity_check issue: ${val}`);
          }
        }
        return rowCount > 0 && allOk;
      } finally {
        rs.close();
      }
    } catch (err) {
      const msg: string = Logger.extractErrorMessage(err as Object, 'integrity error');
      Logger.warn('RdbHelper', `verifyIntegrity skipped: ${msg}`);
      return false;
    }
  }

  private async backupBeforeMigrationSafely(store: relationalStore.RdbStore, fromVersion: number): Promise<void> {
    const backupName: string = `jiyibi_ledger_pre_v${fromVersion}.db`;
    try {
      await store.backup(backupName);
      Logger.info('RdbHelper', `Created pre-migration SQLite backup: ${backupName}`);
    } catch (err) {
      const msg: string = Logger.extractErrorMessage(err as Object, 'backup error');
      Logger.warn('RdbHelper', `Pre-migration backup (${backupName}) skipped: ${msg}`);
    }
  }

  private isSafeSqlIdentifier(identifier: string): boolean {
    return /^[a-zA-Z_][a-zA-Z0-9_]*$/.test(identifier);
  }

  /**
   * 检查数据表是否已存在指定列（用于未来 v3+ 版本幂等增列迁移，避免重复 ALTER TABLE 失败）
   */
  private async hasColumn(store: relationalStore.RdbStore, tableName: string, columnName: string): Promise<boolean> {
    if (!this.isSafeSqlIdentifier(tableName) || !this.isSafeSqlIdentifier(columnName)) {
      return false;
    }
    const rs: relationalStore.ResultSet = await store.querySql(`PRAGMA table_info(${tableName})`);
    try {
      let hasRow: boolean = rs.goToFirstRow();
      while (hasRow) {
        const nameIdx: number = rs.getColumnIndex('name');
        if (rs.getString(nameIdx) === columnName) {
          return true;
        }
        hasRow = rs.goToNextRow();
      }
      return false;
    } finally {
      rs.close();
    }
  }

  /**
   * 幂等新增列工具方法（未来 schema v3+ 扩展字段时调用，绝不丢弃旧版本数据）
   */
  public async addColumnIfMissing(
    store: relationalStore.RdbStore,
    tableName: string,
    columnName: string,
    columnDefinition: string
  ): Promise<boolean> {
    if (!this.isSafeSqlIdentifier(tableName) || !this.isSafeSqlIdentifier(columnName)) {
      throw new Error('非法的数据库表名或列名');
    }
    const exists: boolean = await this.hasColumn(store, tableName, columnName);
    if (exists) {
      return false;
    }
    await store.executeSql(`ALTER TABLE ${tableName} ADD COLUMN ${columnName} ${columnDefinition}`);
    Logger.info('RdbHelper', `Added column ${tableName}.${columnName}`);
    return true;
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
    await store.executeSql(DatabaseSchema.SQL_INDEX_TX_TO_ACCOUNT);
    await store.executeSql(DatabaseSchema.SQL_INDEX_BUDGET_YM);
    await store.executeSql(DatabaseSchema.SQL_INDEX_BUDGET_CATEGORY);
    await store.executeSql(DatabaseSchema.SQL_INDEX_RECURRING_NEXT);
    await store.executeSql(DatabaseSchema.SQL_INDEX_RECURRING_CATEGORY);
  }

  /**
   * 增量无损版本迁移：
   * 严格遵循「只增不删、幂等可重入、事务原子提交」原则，确保任意历史版本升级不丢用户数据
   */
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
    if (oldVersion < 3 && newVersion >= 3) {
      await this.addColumnIfMissing(
        store,
        DatabaseSchema.TABLE_RECURRING_RULES,
        'amount_step',
        'REAL NOT NULL DEFAULT 0'
      );
      await this.addColumnIfMissing(
        store,
        DatabaseSchema.TABLE_RECURRING_RULES,
        'total_count',
        'INTEGER NOT NULL DEFAULT 0'
      );
      await this.addColumnIfMissing(
        store,
        DatabaseSchema.TABLE_RECURRING_RULES,
        'remaining_count',
        'INTEGER NOT NULL DEFAULT 0'
      );
      Logger.info('RdbHelper', 'Migrated schema to v3 (recurring decreasing amount & installments)');
    }
  }

  private async queryRowCount(store: relationalStore.RdbStore, tableName: string): Promise<number> {
    if (!this.isSafeSqlIdentifier(tableName)) {
      throw new Error(`Unsafe SQL table identifier: ${tableName}`);
    }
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
    await this.runWithStoreTransaction(store, async () => {
      const categoryCount: number = await this.queryRowCount(store, DatabaseSchema.TABLE_CATEGORIES);
      if (categoryCount === 0) {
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
        Logger.info('RdbHelper', `Seeded ${PRESET_CATEGORIES.length} preset categories`);
      }

      const accountCount: number = await this.queryRowCount(store, DatabaseSchema.TABLE_ACCOUNTS);
      if (accountCount === 0) {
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
        Logger.info('RdbHelper', `Seeded ${PRESET_ACCOUNTS.length} preset accounts`);
      }
    }, 'RdbHelper');
  }
}
