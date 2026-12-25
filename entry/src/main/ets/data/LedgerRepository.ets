import { relationalStore } from '@kit.ArkData';
import { AppConstants } from '../common/constants/AppConstants';
import { DatabaseSchema } from '../common/constants/DatabaseSchema';
import { ResolvedThemeTokens, ThemeManager } from '../common/theme/ThemeManager';
import {
  BackupAccountRecord,
  BackupBudgetRecord,
  BackupCategoryRecord,
  BackupRecurringRecord,
  BackupSnapshot,
  BackupTransactionRecord,
  BackupUtils
} from '../common/utils/BackupUtils';
import { CsvFormatter, CsvTransactionRow } from '../common/utils/CsvFormatter';
import { CsvImportParser, ParsedCsvBatch, ParsedCsvTransaction } from '../common/utils/CsvImportParser';
import { DateUtils, TimeRange } from '../common/utils/DateUtils';
import { FormatUtils } from '../common/utils/FormatUtils';
import { Logger } from '../common/utils/Logger';
import { AccountItem, AccountSummary, AccountType } from '../model/AccountModel';
import { BudgetItem, BudgetProgress } from '../model/BudgetModel';
import { CategoryItem, CategoryUsageSummary } from '../model/CategoryModel';
import {
  CalendarDayCell,
  CsvImportResult,
  RecurringFrequency,
  RecurringRuleItem,
  WidgetSummaryData
} from '../model/RecurringModel';
import {
  CategoryComparisonItem,
  CategoryStatItem,
  ComparisonBarPoint,
  LedgerOverview,
  PeriodBreakdownItem,
  PeriodComparisonResult,
  PeriodStatistics,
  TrendPoint
} from '../model/StatisticsModel';
import {
  DailyTransactionGroup,
  getTransactionTypeLabel,
  TransactionItem,
  TransactionType
} from '../model/TransactionModel';
import { AccountDao } from './AccountDao';
import { BudgetDao } from './BudgetDao';
import { CategoryDao } from './CategoryDao';
import { PreferencesManager } from './PreferencesManager';
import { RdbHelper } from './RdbHelper';
import { RecurringDao } from './RecurringDao';
import { TransactionDao } from './TransactionDao';

export class MonthHomeSnapshot {
  public monthlyExpense: number = 0;
  public monthlyIncome: number = 0;
  public dailyGroups: DailyTransactionGroup[] = [];
  public calendarCells: CalendarDayCell[] = [];
  public budgetProgress: BudgetProgress = new BudgetProgress();
  public categoryBudgets: BudgetProgress[] = [];
}

/**
 * 账本业务仓库门面：封装全部读写、缓存加速、单次快照聚合、预算计算、图表统计、周期账单、备份恢复与 CSV 导入导出
 */
export class LedgerRepository {
  private static instance: LedgerRepository = new LedgerRepository();
  private accountDao: AccountDao = new AccountDao();
  private categoryDao: CategoryDao = new CategoryDao();
  private budgetDao: BudgetDao = new BudgetDao();
  private transactionDao: TransactionDao = new TransactionDao();
  private recurringDao: RecurringDao = new RecurringDao();
  private onDataChangedHook: (() => void) | null = null;
  private cachedAccounts: AccountItem[] | null = null;
  private cachedCategories: CategoryItem[] | null = null;
  private cachedRecurringRules: RecurringRuleItem[] | null = null;
  private metaCacheVersion: number = 0;
  private recurringSyncInFlight: Promise<number> | null = null;

  private constructor() {}

  public static getInstance(): LedgerRepository {
    return LedgerRepository.instance;
  }

  public setOnDataChangedHook(hook: (() => void) | null): void {
    this.onDataChangedHook = hook;
  }

  public invalidateMetaCache(): void {
    this.metaCacheVersion++;
    this.cachedAccounts = null;
    this.cachedCategories = null;
    this.cachedRecurringRules = null;
  }

  /**
   * 触发全局数据版本号递增，清理元数据缓存并通知外部同步钩子（如桌面卡片）
   */
  public notifyDataChanged(): void {
    this.invalidateMetaCache();
    const current: number = AppStorage.get<number>(AppConstants.KEY_DATA_VERSION) ?? 0;
    AppStorage.setOrCreate<number>(AppConstants.KEY_DATA_VERSION, current + 1);
    if (this.onDataChangedHook !== null) {
      try {
        this.onDataChangedHook();
      } catch (err) {
        Logger.warn(
          'LedgerRepository',
          `onDataChangedHook failed: ${Logger.extractErrorMessage(err as Object, 'hook error')}`
        );
      }
    }
  }

  public async hasBudgetsOrCustomCategories(): Promise<boolean> {
    const budgets: BudgetItem[] = await this.budgetDao.getAllBudgets();
    if (budgets.length > 0) {
      return true;
    }
    const categories: CategoryItem[] = await this.getCategoriesInternal();
    for (let i: number = 0; i < categories.length; i++) {
      if (!categories[i].isPreset) {
        return true;
      }
    }
    return false;
  }

  // ==================== 账户管理 ====================

  public async getAccounts(): Promise<AccountItem[]> {
    const raw: AccountItem[] = await this.getAccountsInternal();
    const result: AccountItem[] = [];
    for (let i: number = 0; i < raw.length; i++) {
      result.push(raw[i].clone());
    }
    return result;
  }

  private async getAccountsInternal(): Promise<AccountItem[]> {
    if (this.cachedAccounts === null) {
      const ver: number = this.metaCacheVersion;
      const loaded: AccountItem[] = await this.accountDao.getAllAccounts();
      if (ver === this.metaCacheVersion) {
        this.cachedAccounts = loaded;
      }
      return loaded;
    }
    return this.cachedAccounts;
  }

  public async getAccountSummary(): Promise<AccountSummary> {
    const accounts: AccountItem[] = await this.getAccountsInternal();
    const summary: AccountSummary = new AccountSummary();
    summary.accountCount = accounts.length;
    let assets: number = 0;
    let liabilities: number = 0;
    for (let i: number = 0; i < accounts.length; i++) {
      const acc: AccountItem = accounts[i];
      if (!acc.includeInNetWorth) {
        continue;
      }
      if (acc.balance >= 0) {
        assets += acc.balance;
      } else {
        liabilities += Math.abs(acc.balance);
      }
    }
    summary.totalAssets = FormatUtils.roundCurrency(assets);
    summary.totalLiabilities = FormatUtils.roundCurrency(liabilities);
    summary.netWorth = FormatUtils.roundCurrency(assets - liabilities);
    return summary;
  }

  public async saveAccount(account: AccountItem): Promise<number> {
    const trimmedName: string = account.name.trim();
    if (trimmedName.length === 0) {
      throw new Error('账户名称不能为空');
    }
    if (!Number.isFinite(account.balance) || Math.abs(account.balance) > 1e12) {
      throw new Error('账户余额格式无效');
    }
    account.name = trimmedName;
    let resultId: number = account.id;
    await RdbHelper.getInstance().runInTransaction(async () => {
      if (account.id > 0) {
        const updatedRows: number = await this.accountDao.updateAccount(account);
        if (updatedRows <= 0) {
          throw new Error('待更新的账户不存在');
        }
      } else {
        resultId = await this.accountDao.insertAccount(account);
      }
    }, 'LedgerRepository');
    this.notifyDataChanged();
    return resultId;
  }

  public async deleteAccount(accountId: number): Promise<void> {
    await RdbHelper.getInstance().runInTransaction(async () => {
      const accounts: AccountItem[] = await this.accountDao.getAllAccounts();
      if (accounts.length <= 1) {
        throw new Error('至少需要保留 1 个记账账户');
      }
      const allRules: RecurringRuleItem[] = await this.recurringDao.getAllRules();
      for (let i: number = 0; i < allRules.length; i++) {
        if (allRules[i].accountId === accountId || allRules[i].toAccountId === accountId) {
          throw new Error('该账户仍被周期固定账单引用，请先修改或删除对应规则');
        }
      }
      const deletedRows: number = await this.accountDao.deleteAccount(accountId);
      if (deletedRows <= 0) {
        throw new Error('待删除的账户不存在');
      }
    }, 'LedgerRepository');

    this.notifyDataChanged();
    try {
      const defaultId: number = await PreferencesManager.getInstance().getDefaultAccountId();
      if (defaultId === accountId) {
        await PreferencesManager.getInstance().setDefaultAccountId(0);
      }
    } catch (err) {
      Logger.warn(
        'LedgerRepository',
        `clear defaultAccountId skipped: ${Logger.extractErrorMessage(err as Object, 'pref error')}`
      );
    }
  }

  // ==================== 分类管理 ====================

  public async getAllCategories(): Promise<CategoryItem[]> {
    const raw: CategoryItem[] = await this.getCategoriesInternal();
    const result: CategoryItem[] = [];
    for (let i: number = 0; i < raw.length; i++) {
      result.push(raw[i].clone());
    }
    return result;
  }

  private async getCategoriesInternal(): Promise<CategoryItem[]> {
    if (this.cachedCategories === null) {
      const ver: number = this.metaCacheVersion;
      const loaded: CategoryItem[] = await this.categoryDao.getAllCategories();
      if (ver === this.metaCacheVersion) {
        this.cachedCategories = loaded;
      }
      return loaded;
    }
    return this.cachedCategories;
  }

  public async getCategoriesByType(type: TransactionType): Promise<CategoryItem[]> {
    const all: CategoryItem[] = await this.getCategoriesInternal();
    const filtered: CategoryItem[] = [];
    for (let i: number = 0; i < all.length; i++) {
      if (all[i].transactionType === type) {
        filtered.push(all[i].clone());
      }
    }
    return filtered;
  }

  public async saveCategory(category: CategoryItem): Promise<number> {
    const trimmedName: string = category.name.trim();
    if (trimmedName.length === 0) {
      throw new Error('分类名称不能为空');
    }
    category.name = trimmedName;

    let resultId: number = category.id;
    await RdbHelper.getInstance().runInTransaction(async () => {
      const existingList: CategoryItem[] = await this.categoryDao.getAllCategories();
      for (let i: number = 0; i < existingList.length; i++) {
        const item: CategoryItem = existingList[i];
        if (item.transactionType === category.transactionType && item.name === trimmedName && item.id !== category.id) {
          throw new Error(`已存在同名分类「${trimmedName}」`);
        }
      }
      if (category.id > 0) {
        const updatedRows: number = await this.categoryDao.updateCategory(category);
        if (updatedRows <= 0) {
          throw new Error('待更新的分类不存在');
        }
      } else {
        resultId = await this.categoryDao.insertCategory(category);
      }
    }, 'LedgerRepository');
    this.notifyDataChanged();
    return resultId;
  }

  public async getCategoryUsageSummary(categoryId: number): Promise<CategoryUsageSummary> {
    const summary: CategoryUsageSummary = new CategoryUsageSummary();
    if (categoryId <= 0) {
      return summary;
    }
    summary.transactionCount = await this.transactionDao.countByCategoryId(categoryId);
    summary.recurringCount = await this.recurringDao.countByCategoryId(categoryId);
    summary.budgetCount = await this.budgetDao.countByCategoryId(categoryId);
    return summary;
  }

  public async getCategoryTransactionCountMap(): Promise<Map<number, number>> {
    return await this.transactionDao.getCategoryRecordCounts();
  }

  /**
   * 删除指定收支分类（预置与自定义均支持，但同类型至少保留 1 个分类）。
   * 当 migrateToCategoryId > 0 时，在同一 SQLite 事务内将该分类关联的账单、周期账单与分类预算原子迁移到目标分类；
   * 当 migrateToCategoryId === 0 时，直接删除分类并清理其专项预算，历史账单保留为“未分类”且不影响账户余额。
   */
  public async deleteCategory(categoryId: number, migrateToCategoryId: number = 0): Promise<boolean> {
    let deleted: boolean = false;
    try {
      deleted = await RdbHelper.getInstance().runInTransaction(async () => {
        const source: CategoryItem | null = await this.categoryDao.getById(categoryId);
        if (source === null) {
          return false;
        }
        const sameTypeCount: number = await this.categoryDao.countByType(source.transactionType);
        if (sameTypeCount <= 1) {
          throw new Error('至少需要保留 1 个该类型分类');
        }
        if (migrateToCategoryId > 0) {
          if (migrateToCategoryId === categoryId) {
            throw new Error('目标分类不能与待删除分类相同');
          }
          const target: CategoryItem | null = await this.categoryDao.getById(migrateToCategoryId);
          if (target === null || target.transactionType !== source.transactionType) {
            throw new Error('请选择同类型的有效目标分类');
          }
          await this.transactionDao.reassignCategory(categoryId, migrateToCategoryId);
          await this.recurringDao.reassignCategory(categoryId, migrateToCategoryId);
          await this.budgetDao.reassignOrMergeCategory(categoryId, migrateToCategoryId);
        } else {
          await this.budgetDao.deleteByCategoryId(categoryId);
        }
        const deletedRows: number = await this.categoryDao.deleteById(categoryId);
        return deletedRows > 0;
      }, 'LedgerRepository');
    } catch (err) {
      throw new Error(Logger.extractErrorMessage(err as Object, '删除分类失败'));
    }

    if (deleted) {
      this.notifyDataChanged();
      try {
        await PreferencesManager.getInstance().migrateOrDeleteUserCategoryNotes(categoryId, migrateToCategoryId);
      } catch (err) {
        Logger.warn(
          'LedgerRepository',
          `migrateOrDeleteUserCategoryNotes skipped: ${Logger.extractErrorMessage(err as Object, 'pref error')}`
        );
      }
      return true;
    }
    return false;
  }

  // ==================== 账单明细 ====================

  public async saveTransaction(tx: TransactionItem): Promise<number> {
    if (tx.transactionType !== TransactionType.EXPENSE &&
      tx.transactionType !== TransactionType.INCOME &&
      tx.transactionType !== TransactionType.TRANSFER) {
      throw new Error('账单类型无效');
    }
    const roundedAmount: number = FormatUtils.roundCurrency(tx.amount);
    if (!Number.isFinite(tx.amount) || roundedAmount <= 0 || roundedAmount > 1e12) {
      throw new Error('记账金额必须大于 0 且不超过 1 万亿');
    }
    if (!Number.isFinite(tx.occurredAt) || tx.occurredAt < 0 || Math.abs(tx.occurredAt) > 8.64e15) {
      throw new Error('记账时间格式无效');
    }
    if (tx.accountId <= 0) {
      throw new Error('请选择有效的记账账户');
    }
    if (tx.transactionType === TransactionType.TRANSFER) {
      if (tx.toAccountId <= 0 || tx.toAccountId === tx.accountId) {
        throw new Error('转账的转出与转入账户不能相同');
      }
    } else if (tx.id <= 0 && tx.categoryId <= 0) {
      throw new Error(tx.transactionType === TransactionType.INCOME ? '请选择收入分类' : '请选择消费分类');
    }

    const sanitizedTx: TransactionItem = new TransactionItem();
    sanitizedTx.id = tx.id;
    sanitizedTx.transactionType = tx.transactionType;
    sanitizedTx.amount = roundedAmount;
    sanitizedTx.categoryId = tx.transactionType === TransactionType.TRANSFER ? 0 : tx.categoryId;
    sanitizedTx.accountId = tx.accountId;
    sanitizedTx.toAccountId = tx.transactionType === TransactionType.TRANSFER ? tx.toAccountId : 0;
    sanitizedTx.note = tx.note;
    sanitizedTx.occurredAt = tx.occurredAt;
    sanitizedTx.createdAt = tx.createdAt;
    sanitizedTx.updatedAt = tx.updatedAt;

    let id: number = sanitizedTx.id;
    await RdbHelper.getInstance().runInTransaction(async () => {
      const accounts: AccountItem[] = await this.accountDao.getAllAccounts();
      const accountIds: Set<number> = new Set<number>();
      for (let i: number = 0; i < accounts.length; i++) {
        accountIds.add(accounts[i].id);
      }
      if (!accountIds.has(sanitizedTx.accountId)) {
        throw new Error('所选记账账户不存在，请重新选择');
      }
      if (sanitizedTx.transactionType === TransactionType.TRANSFER && !accountIds.has(sanitizedTx.toAccountId)) {
        throw new Error('所选转入账户不存在，请重新选择');
      }
      if (sanitizedTx.id > 0) {
        await this.transactionDao.updateWithBalanceSyncInTx(sanitizedTx);
      } else {
        id = await this.transactionDao.insertWithBalanceSyncInTx(sanitizedTx);
      }
    }, 'LedgerRepository');
    tx.amount = roundedAmount;
    tx.categoryId = sanitizedTx.categoryId;
    tx.toAccountId = sanitizedTx.toAccountId;

    this.notifyDataChanged();
    if (sanitizedTx.accountId > 0) {
      try {
        await PreferencesManager.getInstance().setDefaultAccountId(sanitizedTx.accountId);
      } catch (err) {
        Logger.warn(
          'LedgerRepository',
          `setDefaultAccountId skipped: ${Logger.extractErrorMessage(err as Object, 'pref error')}`
        );
      }
    }
    return id;
  }

  public async deleteTransaction(txId: number): Promise<void> {
    await this.transactionDao.deleteWithBalanceSync(txId);
    this.notifyDataChanged();
  }

  public groupTransactionsByDay(items: TransactionItem[]): DailyTransactionGroup[] {
    const groupMap: Map<string, DailyTransactionGroup> = new Map<string, DailyTransactionGroup>();
    const orderedKeys: string[] = [];

    for (let i: number = 0; i < items.length; i++) {
      const tx: TransactionItem = items[i];
      const dateKey: string = DateUtils.formatDateKey(tx.occurredAt);
      let group: DailyTransactionGroup | undefined = groupMap.get(dateKey);
      if (group === undefined) {
        group = new DailyTransactionGroup();
        group.dateKey = dateKey;
        group.dateLabel = DateUtils.formatMonthDayWeekday(tx.occurredAt);
        groupMap.set(dateKey, group);
        orderedKeys.push(dateKey);
      }
      group.items.push(tx);
      if (tx.transactionType === TransactionType.EXPENSE) {
        group.dayExpense = FormatUtils.roundCurrency(group.dayExpense + tx.amount);
      } else if (tx.transactionType === TransactionType.INCOME) {
        group.dayIncome = FormatUtils.roundCurrency(group.dayIncome + tx.amount);
      }
    }

    const result: DailyTransactionGroup[] = [];
    for (let i: number = 0; i < orderedKeys.length; i++) {
      const g: DailyTransactionGroup | undefined = groupMap.get(orderedKeys[i]);
      if (g !== undefined) {
        result.push(g);
      }
    }
    return result;
  }

  // ==================== 预算管理 ====================

  public async getMonthlyBudgetProgress(year: number, month: number): Promise<BudgetProgress> {
    const ym: string = DateUtils.formatYearMonth(year, month);
    const totalBudgetItem: BudgetItem | null = await this.budgetDao.getBudget(ym, 0);
    const budgetAmount: number = totalBudgetItem !== null
      ? totalBudgetItem.amount
      : await this.budgetDao.getLatestTotalBudgetAmount(ym);

    const range: TimeRange = DateUtils.getMonthRange(year, month);
    const txs: TransactionItem[] = await this.transactionDao.queryByRange(range.startMs, range.endMs);
    let spent: number = 0;
    for (let i: number = 0; i < txs.length; i++) {
      if (txs[i].transactionType === TransactionType.EXPENSE) {
        spent += txs[i].amount;
      }
    }

    const remainingDays: number = DateUtils.getRemainingDaysInMonth(year, month);
    return this.createTotalBudgetProgress(ym, budgetAmount, spent, remainingDays);
  }

  public async getCategoryBudgetProgressList(year: number, month: number): Promise<BudgetProgress[]> {
    const ym: string = DateUtils.formatYearMonth(year, month);
    const budgets: BudgetItem[] = await this.budgetDao.getBudgetsForMonth(ym);
    const categories: CategoryItem[] = await this.categoryDao.getCategoriesByType(TransactionType.EXPENSE);
    const catMap: Map<number, CategoryItem> = new Map<number, CategoryItem>();
    for (let i: number = 0; i < categories.length; i++) {
      catMap.set(categories[i].id, categories[i]);
    }

    const range: TimeRange = DateUtils.getMonthRange(year, month);
    const txs: TransactionItem[] = await this.transactionDao.queryByRange(range.startMs, range.endMs);
    const spentMap: Map<number, number> = new Map<number, number>();
    for (let i: number = 0; i < txs.length; i++) {
      if (txs[i].transactionType === TransactionType.EXPENSE) {
        const prev: number = spentMap.get(txs[i].categoryId) ?? 0;
        spentMap.set(txs[i].categoryId, FormatUtils.roundCurrency(prev + txs[i].amount));
      }
    }

    const list: BudgetProgress[] = [];
    const remainingDays: number = DateUtils.getRemainingDaysInMonth(year, month);
    for (let i: number = 0; i < budgets.length; i++) {
      const b: BudgetItem = budgets[i];
      if (b.categoryId <= 0) {
        continue;
      }
      const cat: CategoryItem | undefined = catMap.get(b.categoryId);
      const spent: number = spentMap.get(b.categoryId) ?? 0;
      const budgetRounded: number = FormatUtils.roundCurrency(b.amount);
      const spentRounded: number = FormatUtils.roundCurrency(spent);
      const budgetCents: number = Math.round(budgetRounded * 100);
      const spentCents: number = Math.round(spentRounded * 100);
      const item: BudgetProgress = new BudgetProgress();
      item.yearMonth = ym;
      item.categoryId = b.categoryId;
      item.categoryName = cat !== undefined ? cat.name : '已删除分类';
      item.categoryIcon = cat !== undefined ? cat.icon : 'ic_cat_bill';
      item.categoryColor = cat !== undefined ? cat.color : '#64748B';
      item.budgetAmount = budgetRounded;
      item.spentAmount = spentRounded;
      item.remainingAmount = FormatUtils.roundCurrency((budgetCents - spentCents) / 100);
      item.usageRatio = budgetCents > 0 ? spentCents / budgetCents : 0;
      item.isOverBudget = budgetCents > 0 && spentCents > budgetCents;
      item.isWarning = budgetCents > 0 && !item.isOverBudget && spentCents * 5 >= budgetCents * 4;
      item.dailyAllowance = remainingDays > 0 && item.remainingAmount > 0
        ? FormatUtils.roundCurrency(item.remainingAmount / remainingDays)
        : 0;
      list.push(item);
    }
    return list;
  }

  public async saveBudget(year: number, month: number, categoryId: number, amount: number): Promise<void> {
    if (!Number.isFinite(amount) || amount < 0 || amount > 1e12) {
      throw new Error('预算金额格式无效');
    }
    if (!Number.isInteger(year) || year < 2000 || year > 2100 || !Number.isInteger(month) || month < 1 || month > 12) {
      throw new Error('预算月份无效');
    }
    if (!Number.isInteger(categoryId) || categoryId < 0) {
      throw new Error('预算分类无效');
    }
    const ym: string = DateUtils.formatYearMonth(year, month);
    await RdbHelper.getInstance().runInTransaction(async () => {
      await this.budgetDao.upsertBudget(ym, categoryId, amount);
    }, 'LedgerRepository');
    this.notifyDataChanged();
  }

  // ==================== 统计图表 ====================

  public async getPeriodStatistics(
    isYearly: boolean,
    year: number,
    month: number,
    targetType: TransactionType
  ): Promise<PeriodStatistics> {
    const range: TimeRange = isYearly
      ? DateUtils.getYearRange(year)
      : DateUtils.getMonthRange(year, month);

    const rawTxs: TransactionItem[] = await this.transactionDao.queryByRange(range.startMs, range.endMs);
    const txs: TransactionItem[] = await this.enrichTransactions(rawTxs);

    const stats: PeriodStatistics = new PeriodStatistics();
    stats.periodLabel = isYearly ? `${year}年` : DateUtils.formatYearMonthLabel(year, month);

    const catAggMap: Map<number, CategoryStatItem> = new Map<number, CategoryStatItem>();
    const bucketCount: number = isYearly ? 12 : DateUtils.getDaysInMonth(year, month);
    const trendValues: number[] = [];
    const bucketIncome: number[] = [];
    const bucketExpense: number[] = [];
    const bucketTxCount: number[] = [];
    for (let i: number = 0; i < bucketCount; i++) {
      trendValues.push(0);
      bucketIncome.push(0);
      bucketExpense.push(0);
      bucketTxCount.push(0);
    }

    const rankedTxs: TransactionItem[] = [];
    let expenseSum: number = 0;
    let incomeSum: number = 0;
    let activeSum: number = 0;
    let activeCount: number = 0;
    let maxSingle: number = 0;

    for (let i: number = 0; i < txs.length; i++) {
      const tx: TransactionItem = txs[i];
      const d: Date = new Date(tx.occurredAt);
      const bucketIdx: number = isYearly ? d.getMonth() : d.getDate() - 1;
      const validBucket: boolean = bucketIdx >= 0 && bucketIdx < bucketCount;

      if (tx.transactionType === TransactionType.EXPENSE) {
        expenseSum += tx.amount;
        if (validBucket) {
          bucketExpense[bucketIdx] = FormatUtils.roundCurrency(bucketExpense[bucketIdx] + tx.amount);
          bucketTxCount[bucketIdx] = bucketTxCount[bucketIdx] + 1;
        }
      } else if (tx.transactionType === TransactionType.INCOME) {
        incomeSum += tx.amount;
        if (validBucket) {
          bucketIncome[bucketIdx] = FormatUtils.roundCurrency(bucketIncome[bucketIdx] + tx.amount);
          bucketTxCount[bucketIdx] = bucketTxCount[bucketIdx] + 1;
        }
      }

      if (tx.transactionType !== targetType) {
        continue;
      }

      rankedTxs.push(tx);
      activeSum += tx.amount;
      activeCount++;
      if (tx.amount > maxSingle) {
        maxSingle = tx.amount;
      }

      let catStat: CategoryStatItem | undefined = catAggMap.get(tx.categoryId);
      if (catStat === undefined) {
        catStat = new CategoryStatItem();
        catStat.categoryId = tx.categoryId;
        catStat.categoryName = tx.categoryName;
        catStat.categoryIcon = tx.categoryIcon;
        catStat.categoryColor = tx.categoryColor;
        catAggMap.set(tx.categoryId, catStat);
      }
      catStat.totalAmount = FormatUtils.roundCurrency(catStat.totalAmount + tx.amount);
      catStat.count++;

      if (validBucket) {
        trendValues[bucketIdx] = FormatUtils.roundCurrency(trendValues[bucketIdx] + tx.amount);
      }
    }

    stats.totalExpense = FormatUtils.roundCurrency(expenseSum);
    stats.totalIncome = FormatUtils.roundCurrency(incomeSum);
    stats.balance = FormatUtils.roundCurrency(incomeSum - expenseSum);
    stats.activeTotal = FormatUtils.roundCurrency(activeSum);
    stats.transactionCount = activeCount;
    stats.maxSingleAmount = FormatUtils.roundCurrency(maxSingle);
    stats.averageAmount = bucketCount > 0 ? FormatUtils.roundCurrency(activeSum / bucketCount) : 0;

    // 分类占比排序
    const catList: CategoryStatItem[] = [];
    catAggMap.forEach((value: CategoryStatItem) => {
      value.ratio = activeSum > 0 ? value.totalAmount / activeSum : 0;
      catList.push(value);
    });
    catList.sort((a: CategoryStatItem, b: CategoryStatItem) => b.totalAmount - a.totalAmount);
    stats.categoryStats = catList;

    // 单笔明细排行（按金额降序，同额按时间倒序，最多保留前 50 笔保证大数据顺滑渲染）
    rankedTxs.sort((a: TransactionItem, b: TransactionItem) => {
      if (b.amount !== a.amount) {
        return b.amount - a.amount;
      }
      return b.occurredAt - a.occurredAt;
    });
    const maxRanked: number = Math.min(50, rankedTxs.length);
    const topList: TransactionItem[] = [];
    for (let i: number = 0; i < maxRanked; i++) {
      topList.push(rankedTxs[i]);
    }
    stats.topTransactions = topList;

    // 分时段收支汇总列表：年度按 1~12 月正序展示每月收入/支出/剩余；月度按日倒序展示每日收入/支出/余额
    const breakdowns: PeriodBreakdownItem[] = [];
    if (isYearly) {
      for (let m: number = 1; m <= 12; m++) {
        const idx: number = m - 1;
        const row: PeriodBreakdownItem = new PeriodBreakdownItem();
        row.key = `${year}-${m < 10 ? '0' : ''}${m}`;
        row.label = `${m}月`;
        row.subLabel = bucketTxCount[idx] > 0 ? `${bucketTxCount[idx]}笔` : '';
        row.periodIndex = m;
        row.income = bucketIncome[idx];
        row.expense = bucketExpense[idx];
        row.balance = FormatUtils.roundCurrency(bucketIncome[idx] - bucketExpense[idx]);
        row.count = bucketTxCount[idx];
        breakdowns.push(row);
      }
    } else {
      const weekdayLabels: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
      const ymPrefix: string = DateUtils.formatYearMonth(year, month);
      for (let day: number = bucketCount; day >= 1; day--) {
        const idx: number = day - 1;
        const wk: string = weekdayLabels[new Date(year, month - 1, day).getDay()];
        const row: PeriodBreakdownItem = new PeriodBreakdownItem();
        row.key = `${ymPrefix}-${day < 10 ? '0' : ''}${day}`;
        row.label = `${month}月${day}日`;
        row.subLabel = bucketTxCount[idx] > 0 ? `${wk} · ${bucketTxCount[idx]}笔` : wk;
        row.periodIndex = day;
        row.income = bucketIncome[idx];
        row.expense = bucketExpense[idx];
        row.balance = FormatUtils.roundCurrency(bucketIncome[idx] - bucketExpense[idx]);
        row.count = bucketTxCount[idx];
        breakdowns.push(row);
      }
    }
    stats.periodBreakdowns = breakdowns;

    // 构造趋势柱状图数据点，标注峰值
    let maxBucketVal: number = 0;
    for (let i: number = 0; i < trendValues.length; i++) {
      if (trendValues[i] > maxBucketVal) {
        maxBucketVal = trendValues[i];
      }
    }

    const points: TrendPoint[] = [];
    for (let i: number = 0; i < trendValues.length; i++) {
      const pt: TrendPoint = new TrendPoint();
      pt.label = isYearly ? `${i + 1}月` : `${i + 1}`;
      pt.amount = trendValues[i];
      pt.isHighlight = maxBucketVal > 0 && trendValues[i] === maxBucketVal;
      points.push(pt);
    }
    stats.trendPoints = points;

    return stats;
  }

  /**
   * 周期对比分析：支持任意两个月份（月度对比）或任意两个年份（年度对比）的收支总额、分时段走势与分类增减对比
   */
  public async getPeriodComparison(
    isYearly: boolean,
    currentYear: number,
    currentMonth: number,
    compareYear: number,
    compareMonth: number,
    targetType: TransactionType
  ): Promise<PeriodComparisonResult> {
    const curRange: TimeRange = isYearly
      ? DateUtils.getYearRange(currentYear)
      : DateUtils.getMonthRange(currentYear, currentMonth);
    const cmpRange: TimeRange = isYearly
      ? DateUtils.getYearRange(compareYear)
      : DateUtils.getMonthRange(compareYear, compareMonth);

    const rawCur: TransactionItem[] = await this.transactionDao.queryByRange(curRange.startMs, curRange.endMs);
    const rawCmp: TransactionItem[] = await this.transactionDao.queryByRange(cmpRange.startMs, cmpRange.endMs);
    const curTxs: TransactionItem[] = await this.enrichTransactions(rawCur);
    const cmpTxs: TransactionItem[] = await this.enrichTransactions(rawCmp);

    const res: PeriodComparisonResult = new PeriodComparisonResult();
    res.isYearly = isYearly;
    res.currentLabel = isYearly ? `${currentYear}年` : DateUtils.formatYearMonthLabel(currentYear, currentMonth);
    res.compareLabel = isYearly ? `${compareYear}年` : DateUtils.formatYearMonthLabel(compareYear, compareMonth);

    const bucketLabels: string[] = isYearly
      ? ['1月', '2月', '3月', '4月', '5月', '6月', '7月', '8月', '9月', '10月', '11月', '12月']
      : ['1-5日', '6-10日', '11-15日', '16-20日', '21-25日', '26-月末'];
    const curBuckets: number[] = [];
    const cmpBuckets: number[] = [];
    for (let i: number = 0; i < bucketLabels.length; i++) {
      curBuckets.push(0);
      cmpBuckets.push(0);
    }

    const catMap: Map<number, CategoryComparisonItem> = new Map<number, CategoryComparisonItem>();

    // 汇总本期
    for (let i: number = 0; i < curTxs.length; i++) {
      const tx: TransactionItem = curTxs[i];
      if (tx.transactionType === TransactionType.EXPENSE) {
        res.currentExpense = FormatUtils.roundCurrency(res.currentExpense + tx.amount);
      } else if (tx.transactionType === TransactionType.INCOME) {
        res.currentIncome = FormatUtils.roundCurrency(res.currentIncome + tx.amount);
      }
      if (tx.transactionType !== targetType) {
        continue;
      }
      res.currentActiveTotal = FormatUtils.roundCurrency(res.currentActiveTotal + tx.amount);
      res.currentCount++;

      const bIdx: number = this.getComparisonBucketIndex(isYearly, tx.occurredAt);
      curBuckets[bIdx] = FormatUtils.roundCurrency(curBuckets[bIdx] + tx.amount);

      let catItem: CategoryComparisonItem | undefined = catMap.get(tx.categoryId);
      if (catItem === undefined) {
        catItem = new CategoryComparisonItem();
        catItem.categoryId = tx.categoryId;
        catItem.categoryName = tx.categoryName;
        catItem.categoryIcon = tx.categoryIcon;
        catItem.categoryColor = tx.categoryColor;
        catMap.set(tx.categoryId, catItem);
      }
      catItem.currentAmount = FormatUtils.roundCurrency(catItem.currentAmount + tx.amount);
      catItem.currentCount++;
    }

    // 汇总对比期
    for (let i: number = 0; i < cmpTxs.length; i++) {
      const tx: TransactionItem = cmpTxs[i];
      if (tx.transactionType === TransactionType.EXPENSE) {
        res.compareExpense = FormatUtils.roundCurrency(res.compareExpense + tx.amount);
      } else if (tx.transactionType === TransactionType.INCOME) {
        res.compareIncome = FormatUtils.roundCurrency(res.compareIncome + tx.amount);
      }
      if (tx.transactionType !== targetType) {
        continue;
      }
      res.compareActiveTotal = FormatUtils.roundCurrency(res.compareActiveTotal + tx.amount);
      res.compareCount++;

      const bIdx: number = this.getComparisonBucketIndex(isYearly, tx.occurredAt);
      cmpBuckets[bIdx] = FormatUtils.roundCurrency(cmpBuckets[bIdx] + tx.amount);

      let catItem: CategoryComparisonItem | undefined = catMap.get(tx.categoryId);
      if (catItem === undefined) {
        catItem = new CategoryComparisonItem();
        catItem.categoryId = tx.categoryId;
        catItem.categoryName = tx.categoryName;
        catItem.categoryIcon = tx.categoryIcon;
        catItem.categoryColor = tx.categoryColor;
        catMap.set(tx.categoryId, catItem);
      }
      catItem.compareAmount = FormatUtils.roundCurrency(catItem.compareAmount + tx.amount);
      catItem.compareCount++;
    }

    res.currentBalance = FormatUtils.roundCurrency(res.currentIncome - res.currentExpense);
    res.compareBalance = FormatUtils.roundCurrency(res.compareIncome - res.compareExpense);
    res.balanceDiff = FormatUtils.roundCurrency(res.currentBalance - res.compareBalance);

    res.expenseDiff = FormatUtils.roundCurrency(res.currentExpense - res.compareExpense);
    res.hasExpenseBase = res.compareExpense > 0;
    res.expenseDiffRatio = res.hasExpenseBase ? res.expenseDiff / res.compareExpense : 0;

    res.incomeDiff = FormatUtils.roundCurrency(res.currentIncome - res.compareIncome);
    res.hasIncomeBase = res.compareIncome > 0;
    res.incomeDiffRatio = res.hasIncomeBase ? res.incomeDiff / res.compareIncome : 0;

    res.activeDiff = FormatUtils.roundCurrency(res.currentActiveTotal - res.compareActiveTotal);
    res.hasActiveBase = res.compareActiveTotal > 0;
    res.activeDiffRatio = res.hasActiveBase ? res.activeDiff / res.compareActiveTotal : 0;

    const bars: ComparisonBarPoint[] = [];
    for (let i: number = 0; i < bucketLabels.length; i++) {
      const pt: ComparisonBarPoint = new ComparisonBarPoint();
      pt.label = bucketLabels[i];
      pt.currentAmount = curBuckets[i];
      pt.compareAmount = cmpBuckets[i];
      bars.push(pt);
    }
    res.barPoints = bars;

    const cats: CategoryComparisonItem[] = [];
    catMap.forEach((item: CategoryComparisonItem) => {
      item.diffAmount = FormatUtils.roundCurrency(item.currentAmount - item.compareAmount);
      item.hasCompareBase = item.compareAmount > 0;
      item.diffRatio = item.hasCompareBase ? item.diffAmount / item.compareAmount : 0;
      cats.push(item);
    });
    cats.sort((a: CategoryComparisonItem, b: CategoryComparisonItem) => {
      const peakDiff: number = Math.max(b.currentAmount, b.compareAmount) - Math.max(a.currentAmount, a.compareAmount);
      if (peakDiff !== 0) {
        return peakDiff;
      }
      return Math.abs(b.diffAmount) - Math.abs(a.diffAmount);
    });
    res.categoryComparisons = cats;
    return res;
  }

  private getComparisonBucketIndex(isYearly: boolean, occurredAt: number): number {
    const d: Date = new Date(occurredAt);
    if (isYearly) {
      return Math.max(0, Math.min(11, d.getMonth()));
    }
    const day: number = d.getDate();
    if (day <= 5) {
      return 0;
    }
    if (day <= 10) {
      return 1;
    }
    if (day <= 15) {
      return 2;
    }
    if (day <= 20) {
      return 3;
    }
    if (day <= 25) {
      return 4;
    }
    return 5;
  }

  // ==================== 账本总览与 CSV 导出 ====================

  public async getLedgerOverview(): Promise<LedgerOverview> {
    const timestamps: number[] = await this.transactionDao.queryAllOccurredTimestamps();
    const accounts: AccountItem[] = await this.getAccountsInternal();
    const categories: CategoryItem[] = await this.getCategoriesInternal();

    const daySet: Set<string> = new Set<string>();
    for (let i: number = 0; i < timestamps.length; i++) {
      daySet.add(DateUtils.formatDateKey(timestamps[i]));
    }

    const overview: LedgerOverview = new LedgerOverview();
    overview.totalRecordCount = timestamps.length;
    overview.activeDaysCount = daySet.size;
    overview.accountCount = accounts.length;
    overview.categoryCount = categories.length;
    return overview;
  }

  public async buildExportCsv(): Promise<string> {
    const rawList: TransactionItem[] = await this.transactionDao.getAllTransactions();
    const enriched: TransactionItem[] = await this.enrichTransactions(rawList);
    const rows: CsvTransactionRow[] = [];

    for (let i: number = 0; i < enriched.length; i++) {
      const tx: TransactionItem = enriched[i];
      const row: CsvTransactionRow = {
        dateTime: DateUtils.formatFullDateTime(tx.occurredAt),
        typeLabel: getTransactionTypeLabel(tx.transactionType),
        categoryName: tx.transactionType === TransactionType.TRANSFER ? '账户转账' : tx.categoryName,
        accountName: tx.accountName,
        toAccountName: tx.toAccountName,
        amount: tx.amount.toFixed(2),
        note: tx.note
      };
      rows.push(row);
    }
    return CsvFormatter.buildCsvContent(rows);
  }

  public async clearAllTransactions(): Promise<void> {
    await this.transactionDao.clearAllWithBalanceRollback();
    this.notifyDataChanged();
  }

  // ==================== 下钻查询、日历聚合与常用备注 ====================

  public async getAccountTransactions(accountId: number): Promise<TransactionItem[]> {
    const matched: TransactionItem[] = await this.transactionDao.queryByAccountId(accountId);
    return await this.enrichTransactions(matched);
  }

  public async getCategoryPeriodTransactions(
    isYearly: boolean,
    year: number,
    month: number,
    targetType: TransactionType,
    categoryId: number
  ): Promise<TransactionItem[]> {
    const range: TimeRange = isYearly
      ? DateUtils.getYearRange(year)
      : DateUtils.getMonthRange(year, month);
    const rawList: TransactionItem[] = await this.transactionDao.queryByRange(range.startMs, range.endMs);
    const matched: TransactionItem[] = [];
    for (let i: number = 0; i < rawList.length; i++) {
      const tx: TransactionItem = rawList[i];
      if (tx.transactionType === targetType && tx.categoryId === categoryId) {
        matched.push(tx);
      }
    }
    return await this.enrichTransactions(matched);
  }

  /**
   * 首页单次快照聚合：仅执行一次当月交易查询与一次当月预算查询，同时产出月收支、筛选明细、月历网格、月度总预算与分类分支预算进度
   */
  public async getMonthHomeSnapshot(
    year: number,
    month: number,
    typeFilter: number,
    keyword: string,
    includeCalendar: boolean,
    selectedDateKey: string
  ): Promise<MonthHomeSnapshot> {
    const range: TimeRange = DateUtils.getMonthRange(year, month);
    const rawTxs: TransactionItem[] = await this.transactionDao.queryByRange(range.startMs, range.endMs);
    const enriched: TransactionItem[] = await this.enrichTransactions(rawTxs);

    let monthExp: number = 0;
    let monthInc: number = 0;
    const spentByCategory: Map<number, number> = new Map<number, number>();
    const expenseByDay: Map<string, number> = new Map<string, number>();
    const incomeByDay: Map<string, number> = new Map<string, number>();
    const countByDay: Map<string, number> = new Map<string, number>();
    const keywordLower: string = keyword.trim().toLowerCase();
    const displayItems: TransactionItem[] = [];

    for (let i: number = 0; i < enriched.length; i++) {
      const tx: TransactionItem = enriched[i];
      const dateKey: string = DateUtils.formatDateKey(tx.occurredAt);
      if (tx.transactionType === TransactionType.EXPENSE) {
        monthExp += tx.amount;
        const prevCatSpent: number = spentByCategory.get(tx.categoryId) ?? 0;
        spentByCategory.set(tx.categoryId, FormatUtils.roundCurrency(prevCatSpent + tx.amount));
        if (includeCalendar) {
          expenseByDay.set(dateKey, FormatUtils.roundCurrency((expenseByDay.get(dateKey) ?? 0) + tx.amount));
        }
      } else if (tx.transactionType === TransactionType.INCOME) {
        monthInc += tx.amount;
        if (includeCalendar) {
          incomeByDay.set(dateKey, FormatUtils.roundCurrency((incomeByDay.get(dateKey) ?? 0) + tx.amount));
        }
      }
      if (includeCalendar) {
        countByDay.set(dateKey, (countByDay.get(dateKey) ?? 0) + 1);
      }

      if (typeFilter >= 0 && tx.transactionType !== typeFilter) {
        continue;
      }
      if (includeCalendar && selectedDateKey.length > 0 && dateKey !== selectedDateKey) {
        continue;
      }
      if (keywordLower.length > 0) {
        const hitNote: boolean = tx.note.toLowerCase().indexOf(keywordLower) >= 0;
        const hitCat: boolean = tx.categoryName.toLowerCase().indexOf(keywordLower) >= 0;
        const hitAcc: boolean = tx.accountName.toLowerCase().indexOf(keywordLower) >= 0;
        const hitToAcc: boolean = tx.toAccountName.length > 0 && tx.toAccountName.toLowerCase().indexOf(keywordLower) >= 0;
        if (!hitNote && !hitCat && !hitAcc && !hitToAcc) {
          continue;
        }
      }
      displayItems.push(tx);
    }

    const snapshot: MonthHomeSnapshot = new MonthHomeSnapshot();
    snapshot.monthlyExpense = FormatUtils.roundCurrency(monthExp);
    snapshot.monthlyIncome = FormatUtils.roundCurrency(monthInc);
    snapshot.dailyGroups = this.groupTransactionsByDay(displayItems);
    if (includeCalendar) {
      snapshot.calendarCells = DateUtils.buildMonthCalendarCells(year, month, expenseByDay, incomeByDay, countByDay);
    }
    await this.populateSnapshotBudgets(snapshot, year, month, spentByCategory);
    return snapshot;
  }

  /**
   * 首页年度明细单次快照聚合：仅执行一次全年交易查询与一次参考月预算查询，
   * 产出年度总收支、全年按日筛选明细，以及参考月份的月度预算与分类分支预算进度
   */
  public async getYearHomeSnapshot(
    year: number,
    budgetMonth: number,
    typeFilter: number,
    keyword: string
  ): Promise<MonthHomeSnapshot> {
    const range: TimeRange = DateUtils.getYearRange(year);
    const rawTxs: TransactionItem[] = await this.transactionDao.queryByRange(range.startMs, range.endMs);
    const enriched: TransactionItem[] = await this.enrichTransactions(rawTxs);

    const safeBudgetMonth: number = Math.max(1, Math.min(12, budgetMonth));
    const budgetYmPrefix: string = DateUtils.formatYearMonth(year, safeBudgetMonth);
    let yearExp: number = 0;
    let yearInc: number = 0;
    let refMonthExp: number = 0;
    const refMonthSpentByCategory: Map<number, number> = new Map<number, number>();
    const keywordLower: string = keyword.trim().toLowerCase();
    const displayItems: TransactionItem[] = [];

    for (let i: number = 0; i < enriched.length; i++) {
      const tx: TransactionItem = enriched[i];
      const dateKey: string = DateUtils.formatDateKey(tx.occurredAt);
      const isRefMonth: boolean = dateKey.startsWith(budgetYmPrefix);
      if (tx.transactionType === TransactionType.EXPENSE) {
        yearExp += tx.amount;
        if (isRefMonth) {
          refMonthExp += tx.amount;
          const prevCatSpent: number = refMonthSpentByCategory.get(tx.categoryId) ?? 0;
          refMonthSpentByCategory.set(tx.categoryId, FormatUtils.roundCurrency(prevCatSpent + tx.amount));
        }
      } else if (tx.transactionType === TransactionType.INCOME) {
        yearInc += tx.amount;
      }

      if (typeFilter >= 0 && tx.transactionType !== typeFilter) {
        continue;
      }
      if (keywordLower.length > 0) {
        const hitNote: boolean = tx.note.toLowerCase().indexOf(keywordLower) >= 0;
        const hitCat: boolean = tx.categoryName.toLowerCase().indexOf(keywordLower) >= 0;
        const hitAcc: boolean = tx.accountName.toLowerCase().indexOf(keywordLower) >= 0;
        const hitToAcc: boolean = tx.toAccountName.length > 0 && tx.toAccountName.toLowerCase().indexOf(keywordLower) >= 0;
        if (!hitNote && !hitCat && !hitAcc && !hitToAcc) {
          continue;
        }
      }
      displayItems.push(tx);
    }

    const snapshot: MonthHomeSnapshot = new MonthHomeSnapshot();
    snapshot.monthlyExpense = FormatUtils.roundCurrency(yearExp);
    snapshot.monthlyIncome = FormatUtils.roundCurrency(yearInc);
    snapshot.dailyGroups = this.groupTransactionsByDay(displayItems);
    await this.populateSnapshotBudgets(
      snapshot,
      year,
      safeBudgetMonth,
      refMonthSpentByCategory,
      FormatUtils.roundCurrency(refMonthExp)
    );
    return snapshot;
  }

  private async populateSnapshotBudgets(
    snapshot: MonthHomeSnapshot,
    year: number,
    month: number,
    spentByCategory: Map<number, number>,
    budgetSpentOverride?: number
  ): Promise<void> {
    const ym: string = DateUtils.formatYearMonth(year, month);
    const monthBudgets: BudgetItem[] = await this.budgetDao.getBudgetsForMonth(ym);
    let hasExplicitTotalBudget: boolean = false;
    let totalBudgetAmount: number = 0;
    const categoryBudgetItems: BudgetItem[] = [];
    for (let i: number = 0; i < monthBudgets.length; i++) {
      const b: BudgetItem = monthBudgets[i];
      if (b.categoryId === 0) {
        hasExplicitTotalBudget = true;
        totalBudgetAmount = b.amount;
      } else if (b.categoryId > 0) {
        categoryBudgetItems.push(b);
      }
    }
    if (!hasExplicitTotalBudget) {
      totalBudgetAmount = await this.budgetDao.getLatestTotalBudgetAmount(ym);
    }

    const remainingDays: number = DateUtils.getRemainingDaysInMonth(year, month);
    const totalSpentForBudget: number = budgetSpentOverride !== undefined
      ? budgetSpentOverride
      : snapshot.monthlyExpense;
    snapshot.budgetProgress = this.createTotalBudgetProgress(
      ym,
      totalBudgetAmount,
      totalSpentForBudget,
      remainingDays
    );

    if (categoryBudgetItems.length === 0) {
      snapshot.categoryBudgets = [];
      return;
    }

    const allCats: CategoryItem[] = await this.getCategoriesInternal();
    const catMap: Map<number, CategoryItem> = new Map<number, CategoryItem>();
    for (let i: number = 0; i < allCats.length; i++) {
      catMap.set(allCats[i].id, allCats[i]);
    }

    const branchList: BudgetProgress[] = [];
    for (let i: number = 0; i < categoryBudgetItems.length; i++) {
      const b: BudgetItem = categoryBudgetItems[i];
      const cat: CategoryItem | undefined = catMap.get(b.categoryId);
      const spent: number = spentByCategory.get(b.categoryId) ?? 0;
      const budgetRounded: number = FormatUtils.roundCurrency(b.amount);
      const spentRounded: number = FormatUtils.roundCurrency(spent);
      const budgetCents: number = Math.round(budgetRounded * 100);
      const spentCents: number = Math.round(spentRounded * 100);
      const item: BudgetProgress = new BudgetProgress();
      item.yearMonth = ym;
      item.categoryId = b.categoryId;
      item.categoryName = cat !== undefined ? cat.name : '已删除分类';
      item.categoryIcon = cat !== undefined ? cat.icon : 'ic_cat_bill';
      item.categoryColor = cat !== undefined ? cat.color : '#64748B';
      item.budgetAmount = budgetRounded;
      item.spentAmount = spentRounded;
      item.remainingAmount = FormatUtils.roundCurrency((budgetCents - spentCents) / 100);
      item.usageRatio = budgetCents > 0 ? spentCents / budgetCents : 0;
      item.isOverBudget = budgetCents > 0 && spentCents > budgetCents;
      item.isWarning = budgetCents > 0 && !item.isOverBudget && spentCents * 5 >= budgetCents * 4;
      item.dailyAllowance = remainingDays > 0 && item.remainingAmount > 0
        ? FormatUtils.roundCurrency(item.remainingAmount / remainingDays)
        : 0;
      branchList.push(item);
    }

    branchList.sort((a: BudgetProgress, b: BudgetProgress) => {
      if (b.usageRatio !== a.usageRatio) {
        return b.usageRatio - a.usageRatio;
      }
      if (b.spentAmount !== a.spentAmount) {
        return b.spentAmount - a.spentAmount;
      }
      return a.categoryId - b.categoryId;
    });
    snapshot.categoryBudgets = branchList;
  }

  private createTotalBudgetProgress(
    ym: string,
    budgetAmount: number,
    spent: number,
    remainingDays: number
  ): BudgetProgress {
    const budgetRounded: number = FormatUtils.roundCurrency(budgetAmount);
    const spentRounded: number = FormatUtils.roundCurrency(spent);
    const budgetCents: number = Math.round(budgetRounded * 100);
    const spentCents: number = Math.round(spentRounded * 100);
    const progress: BudgetProgress = new BudgetProgress();
    progress.yearMonth = ym;
    progress.categoryId = 0;
    progress.categoryName = '月度总预算';
    progress.categoryIcon = 'ic_ui_budget';
    progress.categoryColor = '#12B896';
    progress.budgetAmount = budgetRounded;
    progress.spentAmount = spentRounded;
    progress.remainingAmount = FormatUtils.roundCurrency((budgetCents - spentCents) / 100);
    progress.usageRatio = budgetCents > 0 ? spentCents / budgetCents : 0;
    progress.isOverBudget = budgetCents > 0 && spentCents > budgetCents;
    progress.isWarning = budgetCents > 0 && !progress.isOverBudget && spentCents * 5 >= budgetCents * 4;
    progress.dailyAllowance = remainingDays > 0 && progress.remainingAmount > 0
      ? FormatUtils.roundCurrency(progress.remainingAmount / remainingDays)
      : 0;
    return progress;
  }

  private async buildMonthlyBudgetProgressFromSpent(
    year: number,
    month: number,
    spent: number
  ): Promise<BudgetProgress> {
    const ym: string = DateUtils.formatYearMonth(year, month);
    const totalBudgetItem: BudgetItem | null = await this.budgetDao.getBudget(ym, 0);
    const budgetAmount: number = totalBudgetItem !== null
      ? totalBudgetItem.amount
      : await this.budgetDao.getLatestTotalBudgetAmount(ym);
    const remainingDays: number = DateUtils.getRemainingDaysInMonth(year, month);
    return this.createTotalBudgetProgress(ym, budgetAmount, spent, remainingDays);
  }

  // ==================== 周期固定账单 ====================

  public async getRecurringRules(): Promise<RecurringRuleItem[]> {
    const raw: RecurringRuleItem[] = await this.getRecurringRulesInternal();
    const result: RecurringRuleItem[] = [];
    for (let i: number = 0; i < raw.length; i++) {
      result.push(raw[i].clone());
    }
    return result;
  }

  private async getRecurringRulesInternal(): Promise<RecurringRuleItem[]> {
    if (this.cachedRecurringRules === null) {
      const ver: number = this.metaCacheVersion;
      const rawRules: RecurringRuleItem[] = await this.recurringDao.getAllRules();
      const enriched: RecurringRuleItem[] = await this.enrichRecurringRules(rawRules);
      if (ver === this.metaCacheVersion) {
        this.cachedRecurringRules = enriched;
      }
      return enriched;
    }
    return this.cachedRecurringRules;
  }

  public async saveRecurringRule(rule: RecurringRuleItem): Promise<number> {
    if (rule.title.trim().length === 0) {
      throw new Error('请输入周期账单名称');
    }
    if (!Number.isFinite(rule.amount) || rule.amount <= 0) {
      throw new Error('周期账单金额必须大于 0');
    }
    if (!Number.isFinite(rule.amountStep) || rule.amountStep < 0) {
      throw new Error('每期递减金额不能为负数');
    }
    if (!Number.isFinite(rule.remainingCount) || rule.remainingCount < 0) {
      throw new Error('剩余期数不能为负数');
    }
    if (!Number.isFinite(rule.totalCount) || rule.totalCount < 0) {
      throw new Error('总期数不能为负数');
    }
    rule.amount = FormatUtils.roundCurrency(rule.amount);
    rule.amountStep = FormatUtils.roundCurrency(rule.amountStep);
    rule.remainingCount = Math.floor(rule.remainingCount);
    rule.totalCount = Math.floor(rule.totalCount);
    if (rule.remainingCount > 600 || rule.totalCount > 600) {
      throw new Error('分期期数不能超过 600 期');
    }
    if (rule.remainingCount > 0 && rule.totalCount < rule.remainingCount) {
      rule.totalCount = rule.remainingCount;
    }
    if (rule.amountStep > 0 && rule.amountStep >= rule.amount && rule.remainingCount !== 1) {
      throw new Error('每期递减金额需小于当前期金额');
    }
    if (rule.amountStep > 0 && rule.hasInstallmentLimit() && rule.remainingCount > 1) {
      const lastPeriodAmount: number = FormatUtils.roundCurrency(
        rule.amount - rule.amountStep * (rule.remainingCount - 1)
      );
      if (lastPeriodAmount <= 0) {
        throw new Error('每期递减金额过大，会导致后续期数金额归零或为负');
      }
    }
    rule.dayOfPeriod = Number.isFinite(rule.dayOfPeriod) ? Math.floor(rule.dayOfPeriod) : 1;
    if (rule.frequency === RecurringFrequency.WEEKLY) {
      if (rule.dayOfPeriod < 0 || rule.dayOfPeriod > 6) {
        rule.dayOfPeriod = 1;
      }
    } else if (rule.frequency === RecurringFrequency.MONTHLY) {
      if (rule.dayOfPeriod < 1 || rule.dayOfPeriod > 28) {
        rule.dayOfPeriod = Math.max(1, Math.min(28, rule.dayOfPeriod));
      }
    } else {
      rule.dayOfPeriod = 0;
    }
    if (rule.transactionType !== TransactionType.TRANSFER && rule.categoryId <= 0) {
      throw new Error(rule.transactionType === TransactionType.INCOME ? '请选择收入分类' : '请选择消费分类');
    }
    if (rule.accountId <= 0) {
      throw new Error(rule.transactionType === TransactionType.INCOME ? '请选择收款账户' : '请选择扣款账户');
    }
    if (rule.transactionType === TransactionType.TRANSFER && (rule.toAccountId <= 0 || rule.toAccountId === rule.accountId)) {
      throw new Error('转账的转出与转入账户不能相同');
    }

    const now: number = Date.now();
    let id: number = rule.id;
    await RdbHelper.getInstance().runInTransaction(async () => {
      if (rule.id > 0) {
        const existing: RecurringRuleItem | null = await this.recurringDao.getById(rule.id);
        if (existing === null) {
          throw new Error('未找到对应的周期账单规则');
        }
        // 若原规则已还清，本次编辑重新设置了剩余期数，则自动恢复启用
        if (existing.isPaidOff() && rule.remainingCount > 0) {
          rule.enabled = true;
        }
        const scheduleChanged: boolean =
          existing.frequency !== rule.frequency || existing.dayOfPeriod !== rule.dayOfPeriod;
        if (rule.nextRunAt <= 0) {
          if (!scheduleChanged && existing.nextRunAt > now) {
            rule.nextRunAt = existing.nextRunAt;
          } else {
            rule.nextRunAt = DateUtils.computeNextRecurringRun(
              rule.frequency,
              rule.dayOfPeriod,
              now,
              false
            );
          }
        } else if (scheduleChanged && rule.nextRunAt === existing.nextRunAt) {
          rule.nextRunAt = DateUtils.computeNextRecurringRun(
            rule.frequency,
            rule.dayOfPeriod,
            now,
            false
          );
        }
        await this.recurringDao.updateRule(rule);
      } else {
        if (rule.nextRunAt <= 0) {
          rule.nextRunAt = DateUtils.computeNextRecurringRun(
            rule.frequency,
            rule.dayOfPeriod,
            now,
            false
          );
        }
        id = await this.recurringDao.insertRule(rule);
      }
    }, 'LedgerRepository');
    this.notifyDataChanged();
    return id;
  }

  public async toggleRecurringRule(ruleId: number, enabled: boolean): Promise<void> {
    let mutated: boolean = false;
    await RdbHelper.getInstance().runInTransaction(async () => {
      const existing: RecurringRuleItem | null = await this.recurringDao.getById(ruleId);
      if (existing === null) {
        return;
      }
      if (enabled && existing.isPaidOff()) {
        throw new Error('该规则已还清（剩余 0 期），请先编辑剩余期数后再开启');
      }
      const now: number = Date.now();
      if (enabled && existing.nextRunAt <= now) {
        const freshNext: number = DateUtils.computeNextRecurringRun(
          existing.frequency,
          existing.dayOfPeriod,
          now,
          false
        );
        await this.recurringDao.setEnabled(ruleId, true, freshNext);
      } else {
        await this.recurringDao.setEnabled(ruleId, enabled);
      }
      mutated = true;
    }, 'LedgerRepository');
    if (mutated) {
      this.notifyDataChanged();
    }
  }

  public async deleteRecurringRule(ruleId: number): Promise<void> {
    await RdbHelper.getInstance().runInTransaction(async () => {
      await this.recurringDao.deleteRule(ruleId);
    }, 'LedgerRepository');
    this.notifyDataChanged();
  }

  private buildRecurringTxNote(rule: RecurringRuleItem, isAuto: boolean, nextRemaining: number): string {
    const base: string = rule.note.trim().length > 0
      ? rule.note.trim()
      : `${isAuto ? '[周期自动]' : '[周期]'} ${rule.title}`;
    if (!rule.hasInstallmentLimit()) {
      return base;
    }
    if (nextRemaining <= 0) {
      return `${base}（末期已还清）`;
    }
    return `${base}（剩${nextRemaining}期）`;
  }

  /**
   * 立即手动执行一次指定周期账单记账（事务内原子写入流水、更新余额并推进规则状态）
   */
  public async triggerRecurringRuleNow(ruleId: number): Promise<number> {
    if (this.recurringSyncInFlight !== null) {
      await this.recurringSyncInFlight.catch(() => 0);
    }
    let txId: number = 0;
    try {
      txId = await RdbHelper.getInstance().runInTransaction(async () => {
        const rule: RecurringRuleItem | null = await this.recurringDao.getById(ruleId);
        if (rule === null) {
          throw new Error('未找到对应的周期账单规则');
        }
        if (rule.isPaidOff()) {
          throw new Error('该分期/还贷规则已还清，如需继续请先编辑剩余期数');
        }

        const now: number = Date.now();
        let nextRemaining: number = rule.remainingCount;
        let nextAmount: number = rule.amount;
        let nextEnabled: boolean = rule.enabled;

        if (rule.hasInstallmentLimit()) {
          nextRemaining = Math.max(0, rule.remainingCount - 1);
          if (nextRemaining === 0) {
            nextEnabled = false;
          }
        }
        if (nextEnabled && rule.amountStep > 0) {
          const decreased: number = FormatUtils.roundCurrency(rule.amount - rule.amountStep);
          if (decreased <= 0) {
            nextEnabled = false;
          } else {
            nextAmount = decreased;
          }
        }

        const tx: TransactionItem = new TransactionItem();
        tx.transactionType = rule.transactionType;
        tx.amount = rule.amount;
        tx.categoryId = rule.categoryId;
        tx.accountId = rule.accountId;
        tx.toAccountId = rule.toAccountId;
        tx.note = this.buildRecurringTxNote(rule, false, nextRemaining);
        tx.occurredAt = now;

        const insertedId: number = await this.transactionDao.insertWithBalanceSyncInTx(tx);
        const nextRun: number = rule.nextRunAt <= now
          ? DateUtils.computeNextRecurringRun(rule.frequency, rule.dayOfPeriod, now, false)
          : rule.nextRunAt;
        await this.recurringDao.updateExecutionState(rule.id, nextRun, nextAmount, nextRemaining, nextEnabled);
        return insertedId;
      }, 'LedgerRepository');
    } catch (err) {
      throw new Error(Logger.extractErrorMessage(err as Object, '执行周期账单失败'));
    }
    this.notifyDataChanged();
    return txId;
  }

  /**
   * 检查并自动记账所有已到期的启用周期规则（单飞防重入；每期流水与规则推进同一原子事务提交）
   */
  public async processDueRecurringRules(nowMs: number = Date.now()): Promise<number> {
    if (this.recurringSyncInFlight !== null) {
      await this.recurringSyncInFlight.catch(() => 0);
      return 0;
    }
    const task: Promise<number> = this.doProcessDueRecurringRules(nowMs);
    this.recurringSyncInFlight = task;
    try {
      return await task;
    } finally {
      this.recurringSyncInFlight = null;
    }
  }

  private async doProcessDueRecurringRules(nowMs: number): Promise<number> {
    let postedCount: number = 0;
    const maxCatchUpCycles: number = 12;

    try {
      const dueRules: RecurringRuleItem[] = await this.recurringDao.queryDueRules(nowMs);
      if (dueRules.length === 0) {
        return 0;
      }

      for (let i: number = 0; i < dueRules.length; i++) {
        const rule: RecurringRuleItem = dueRules[i];
        try {
          if (rule.isPaidOff()) {
            await RdbHelper.getInstance().runInTransaction(async () => {
              const freshPaid: RecurringRuleItem | null = await this.recurringDao.getById(rule.id);
              if (freshPaid !== null && freshPaid.isPaidOff() && freshPaid.enabled) {
                await this.recurringDao.updateExecutionState(
                  freshPaid.id,
                  freshPaid.nextRunAt,
                  freshPaid.amount,
                  0,
                  false
                );
              }
            }, 'LedgerRepository');
            continue;
          }

          let scheduledAt: number = rule.nextRunAt;
          let currentAmount: number = rule.amount;
          let currentRemaining: number = rule.remainingCount;
          let currentEnabled: boolean = rule.enabled;
          let cycles: number = 0;

          while (currentEnabled && scheduledAt > 0 && scheduledAt <= nowMs && cycles < maxCatchUpCycles) {
            const nextRemaining: number = rule.hasInstallmentLimit()
              ? Math.max(0, currentRemaining - 1)
              : currentRemaining;
            let nextEnabled: boolean = currentEnabled;
            let nextAmount: number = currentAmount;
            if (rule.hasInstallmentLimit() && nextRemaining <= 0) {
              nextEnabled = false;
            } else if (rule.amountStep > 0) {
              const decreased: number = FormatUtils.roundCurrency(currentAmount - rule.amountStep);
              if (decreased <= 0) {
                nextEnabled = false;
              } else {
                nextAmount = decreased;
              }
            }
            let nextAt: number = DateUtils.computeNextRecurringRun(
              rule.frequency,
              rule.dayOfPeriod,
              scheduledAt,
              false
            );
            let hitGuardBreak: boolean = false;
            if (nextAt <= scheduledAt) {
              nextAt = DateUtils.computeNextRecurringRun(rule.frequency, rule.dayOfPeriod, nowMs, false);
              hitGuardBreak = true;
            }
            const isFinalCycleOfBatch: boolean = !nextEnabled || cycles + 1 >= maxCatchUpCycles || hitGuardBreak;
            const persistedNextRun: number = (isFinalCycleOfBatch && nextEnabled && nextAt <= nowMs)
              ? DateUtils.computeNextRecurringRun(rule.frequency, rule.dayOfPeriod, nowMs, false)
              : nextAt;

            const tx: TransactionItem = new TransactionItem();
            tx.transactionType = rule.transactionType;
            tx.amount = currentAmount;
            tx.categoryId = rule.categoryId;
            tx.accountId = rule.accountId;
            tx.toAccountId = rule.toAccountId;
            tx.note = this.buildRecurringTxNote(rule, true, nextRemaining);
            tx.occurredAt = scheduledAt;

            const executed: boolean = await RdbHelper.getInstance().runInTransaction(async () => {
              const fresh: RecurringRuleItem | null = await this.recurringDao.getById(rule.id);
              if (fresh === null || !fresh.enabled || fresh.nextRunAt !== scheduledAt ||
                fresh.amount !== currentAmount || fresh.remainingCount !== currentRemaining) {
                return false;
              }
              if (fresh.isPaidOff()) {
                await this.recurringDao.updateExecutionState(fresh.id, fresh.nextRunAt, fresh.amount, 0, false);
                return false;
              }
              await this.transactionDao.insertWithBalanceSyncInTx(tx);
              await this.recurringDao.updateExecutionState(
                rule.id,
                persistedNextRun,
                nextAmount,
                nextRemaining,
                nextEnabled
              );
              return true;
            }, 'LedgerRepository');

            if (!executed) {
              break;
            }
            postedCount++;
            cycles++;
            currentRemaining = nextRemaining;
            currentAmount = nextAmount;
            currentEnabled = nextEnabled;
            scheduledAt = persistedNextRun;
            if (hitGuardBreak) {
              break;
            }
          }
        } catch (ruleErr) {
          Logger.warn(
            'LedgerRepository',
            `process recurring rule #${rule.id} skipped: ${Logger.extractErrorMessage(ruleErr as Object, 'rule error')}`
          );
        }
      }
      return postedCount;
    } finally {
      if (postedCount > 0) {
        this.notifyDataChanged();
        Logger.info('LedgerRepository', `Auto-posted ${postedCount} recurring bills`);
      } else {
        this.invalidateMetaCache();
      }
    }
  }

  // ==================== JSON 全量备份与恢复 ====================

  public async exportBackupJson(): Promise<string> {
    const accounts: AccountItem[] = await this.accountDao.getAllAccounts();
    const categories: CategoryItem[] = await this.categoryDao.getAllCategories();
    const budgets: BudgetItem[] = await this.budgetDao.getAllBudgets();
    const transactions: TransactionItem[] = await this.transactionDao.getAllTransactions();
    const recurringRules: RecurringRuleItem[] = await this.recurringDao.getAllRules();

    const snapshot: BackupSnapshot = BackupUtils.createSnapshot(
      accounts,
      categories,
      budgets,
      transactions,
      recurringRules
    );
    return BackupUtils.serializeBackup(snapshot);
  }

  /**
   * 在单个串行 SQLite 事务内原子恢复完整账本快照（失败自动回滚，不破坏原数据）
   */
  public async restoreFromBackupJson(jsonText: string): Promise<number> {
    const snapshot: BackupSnapshot = BackupUtils.parseBackup(jsonText);
    const store: relationalStore.RdbStore = RdbHelper.getInstance().getStore();

    try {
      await RdbHelper.getInstance().runInTransaction(async () => {
        await store.executeSql(`DELETE FROM ${DatabaseSchema.TABLE_TRANSACTIONS}`);
        await store.executeSql(`DELETE FROM ${DatabaseSchema.TABLE_BUDGETS}`);
        await store.executeSql(`DELETE FROM ${DatabaseSchema.TABLE_RECURRING_RULES}`);
        await store.executeSql(`DELETE FROM ${DatabaseSchema.TABLE_CATEGORIES}`);
        await store.executeSql(`DELETE FROM ${DatabaseSchema.TABLE_ACCOUNTS}`);

        for (let i: number = 0; i < snapshot.accounts.length; i++) {
          const a: BackupAccountRecord = snapshot.accounts[i];
          const bucket: relationalStore.ValuesBucket = {
            'id': a.id,
            'name': a.name,
            'account_type': a.accountType,
            'balance': FormatUtils.roundCurrency(a.balance),
            'icon': a.icon,
            'color': a.color,
            'include_in_net_worth': a.includeInNetWorth ? 1 : 0,
            'note': a.note,
            'sort_order': a.sortOrder,
            'created_at': a.createdAt
          };
          await store.insert(DatabaseSchema.TABLE_ACCOUNTS, bucket);
        }

        for (let i: number = 0; i < snapshot.categories.length; i++) {
          const c: BackupCategoryRecord = snapshot.categories[i];
          const bucket: relationalStore.ValuesBucket = {
            'id': c.id,
            'name': c.name,
            'transaction_type': c.transactionType,
            'icon': c.icon,
            'color': c.color,
            'is_preset': c.isPreset ? 1 : 0,
            'sort_order': c.sortOrder
          };
          await store.insert(DatabaseSchema.TABLE_CATEGORIES, bucket);
        }

        for (let i: number = 0; i < snapshot.budgets.length; i++) {
          const b: BackupBudgetRecord = snapshot.budgets[i];
          const bucket: relationalStore.ValuesBucket = {
            'id': b.id,
            'year_month': b.yearMonth,
            'category_id': b.categoryId,
            'amount': FormatUtils.roundCurrency(b.amount),
            'updated_at': b.updatedAt
          };
          await store.insert(DatabaseSchema.TABLE_BUDGETS, bucket);
        }

        for (let i: number = 0; i < snapshot.transactions.length; i++) {
          const t: BackupTransactionRecord = snapshot.transactions[i];
          const bucket: relationalStore.ValuesBucket = {
            'id': t.id,
            'transaction_type': t.transactionType,
            'amount': FormatUtils.roundCurrency(t.amount),
            'category_id': t.categoryId,
            'account_id': t.accountId,
            'to_account_id': t.toAccountId,
            'note': t.note,
            'occurred_at': t.occurredAt,
            'created_at': t.createdAt,
            'updated_at': t.updatedAt
          };
          await store.insert(DatabaseSchema.TABLE_TRANSACTIONS, bucket);
        }

        for (let i: number = 0; i < snapshot.recurringRules.length; i++) {
          const r: BackupRecurringRecord = snapshot.recurringRules[i];
          const bucket: relationalStore.ValuesBucket = {
            'id': r.id,
            'title': r.title,
            'transaction_type': r.transactionType,
            'amount': FormatUtils.roundCurrency(r.amount),
            'amount_step': FormatUtils.roundCurrency(Math.max(0, r.amountStep)),
            'total_count': Math.max(0, Math.floor(r.totalCount)),
            'remaining_count': Math.max(0, Math.floor(r.remainingCount)),
            'category_id': r.categoryId,
            'account_id': r.accountId,
            'to_account_id': r.toAccountId,
            'note': r.note,
            'frequency': r.frequency,
            'day_of_period': r.dayOfPeriod,
            'next_run_at': r.nextRunAt,
            'enabled': r.enabled ? 1 : 0,
            'created_at': r.createdAt
          };
          await store.insert(DatabaseSchema.TABLE_RECURRING_RULES, bucket);
        }
      }, 'LedgerRepository');
    } catch (err) {
      throw new Error(Logger.extractErrorMessage(err as Object, '恢复账本备份失败'));
    }

    this.notifyDataChanged();
    try {
      const prefs: PreferencesManager = PreferencesManager.getInstance();
      await prefs.clearAllUserCategoryNotes();
      const defaultId: number = await prefs.getDefaultAccountId();
      let foundDefault: boolean = false;
      for (let i: number = 0; i < snapshot.accounts.length; i++) {
        if (snapshot.accounts[i].id === defaultId) {
          foundDefault = true;
          break;
        }
      }
      if (!foundDefault) {
        await prefs.setDefaultAccountId(snapshot.accounts.length > 0 ? snapshot.accounts[0].id : 0);
      }
    } catch (err) {
      Logger.warn(
        'LedgerRepository',
        `Post-restore pref reconcile skipped: ${Logger.extractErrorMessage(err as Object, 'pref error')}`
      );
    }
    Logger.info('LedgerRepository', `Restored backup with ${snapshot.transactions.length} transactions`);
    return snapshot.transactions.length;
  }

  // ==================== CSV 账单导入（标准/微信/支付宝） ====================

  public async importFromCsvText(csvText: string): Promise<CsvImportResult> {
    const batch: ParsedCsvBatch = CsvImportParser.parseStatement(csvText);
    const result: CsvImportResult = new CsvImportResult();
    result.detectedSource = batch.detectedSource;
    result.skippedInvalidCount = batch.skippedInvalidCount;

    try {
      await RdbHelper.getInstance().runInTransaction(async () => {
        const accounts: AccountItem[] = await this.accountDao.getAllAccounts();
        const categories: CategoryItem[] = await this.categoryDao.getAllCategories();
        if (accounts.length === 0 || categories.length === 0) {
          throw new Error('请先确保账本内存在可用账户与分类');
        }

        const existingTxs: TransactionItem[] = await this.transactionDao.getAllTransactions();
        const fingerprints: Set<string> = new Set<string>();
        for (let i: number = 0; i < existingTxs.length; i++) {
          const tx: TransactionItem = existingTxs[i];
          fingerprints.add(CsvImportParser.buildFingerprint(tx.occurredAt, tx.transactionType, tx.amount, tx.note));
        }

        for (let i: number = 0; i < batch.rows.length; i++) {
          const row: ParsedCsvTransaction = batch.rows[i];
          const fp: string = CsvImportParser.buildFingerprint(
            row.occurredAt,
            row.transactionType,
            row.amount,
            row.note
          );
          if (fingerprints.has(fp)) {
            result.skippedDuplicateCount++;
            continue;
          }

          const accountId: number = this.matchAccountId(accounts, row.accountHint, batch.detectedSource, -1);
          let toAccountId: number = 0;
          let categoryId: number = 0;

          if (row.transactionType === TransactionType.TRANSFER) {
            toAccountId = this.matchAccountId(accounts, row.toAccountHint, batch.detectedSource, accountId);
            if (toAccountId <= 0 || toAccountId === accountId) {
              result.skippedInvalidCount++;
              continue;
            }
          } else {
            categoryId = this.matchCategoryId(categories, row.transactionType, row.categoryHint, row.note);
          }

          const tx: TransactionItem = new TransactionItem();
          tx.transactionType = row.transactionType;
          tx.amount = row.amount;
          tx.categoryId = categoryId;
          tx.accountId = accountId;
          tx.toAccountId = toAccountId;
          tx.note = row.note;
          tx.occurredAt = row.occurredAt;

          await this.transactionDao.insertWithBalanceSyncInTx(tx);
          fingerprints.add(fp);
          result.importedCount++;
        }
      }, 'LedgerRepository');
    } catch (err) {
      throw new Error(Logger.extractErrorMessage(err as Object, '导入 CSV 账单失败'));
    }

    if (result.importedCount > 0) {
      this.notifyDataChanged();
      Logger.info('LedgerRepository', `Imported ${result.importedCount} bills from ${result.detectedSource}`);
    }
    return result;
  }

  // ==================== 桌面卡片数据快照 ====================

  public async getWidgetSummaryData(nowMs: number = Date.now()): Promise<WidgetSummaryData> {
    const now: Date = new Date(nowMs);
    const year: number = now.getFullYear();
    const month: number = now.getMonth() + 1;
    const todayKey: string = DateUtils.formatDateKey(nowMs);
    const prefs: PreferencesManager = PreferencesManager.getInstance();
    const symbol: string = await prefs.getCurrencySymbol();
    const hideAmount: boolean = await prefs.getHideAmount();

    const range: TimeRange = DateUtils.getMonthRange(year, month);
    const sundayDate: Date = new Date(year, month - 1, now.getDate() - now.getDay());
    const saturdayEnd: Date = new Date(sundayDate.getFullYear(), sundayDate.getMonth(), sundayDate.getDate() + 7, 0, 0, 0, 0);
    const weekStartMs: number = new Date(sundayDate.getFullYear(), sundayDate.getMonth(), sundayDate.getDate(), 0, 0, 0, 0).getTime();
    const queryStartMs: number = Math.min(range.startMs, weekStartMs);
    const queryEndMs: number = Math.max(range.endMs, saturdayEnd.getTime());
    const rawUnionTxs: TransactionItem[] = await this.transactionDao.queryByRange(queryStartMs, queryEndMs);
    const unionTxs: TransactionItem[] = await this.enrichTransactions(rawUnionTxs);

    let monthExpense: number = 0;
    let monthIncome: number = 0;
    let todayExpense: number = 0;
    let monthRecordCount: number = 0;
    const catTotals: Map<number, CategoryStatItem> = new Map<number, CategoryStatItem>();
    const expenseByDay: Map<string, number> = new Map<string, number>();
    const incomeByDay: Map<string, number> = new Map<string, number>();
    const countByDay: Map<string, number> = new Map<string, number>();
    const weekExpenseByDay: Map<string, number> = new Map<string, number>();
    const weekIncomeByDay: Map<string, number> = new Map<string, number>();
    const weekCountByDay: Map<string, number> = new Map<string, number>();

    for (let i: number = 0; i < unionTxs.length; i++) {
      const tx: TransactionItem = unionTxs[i];
      const dKey: string = DateUtils.formatDateKey(tx.occurredAt);
      const inCurrentWeek: boolean = tx.occurredAt >= weekStartMs && tx.occurredAt < saturdayEnd.getTime();
      if (inCurrentWeek) {
        weekCountByDay.set(dKey, (weekCountByDay.get(dKey) ?? 0) + 1);
        if (tx.transactionType === TransactionType.EXPENSE) {
          weekExpenseByDay.set(dKey, FormatUtils.roundCurrency((weekExpenseByDay.get(dKey) ?? 0) + tx.amount));
        } else if (tx.transactionType === TransactionType.INCOME) {
          weekIncomeByDay.set(dKey, FormatUtils.roundCurrency((weekIncomeByDay.get(dKey) ?? 0) + tx.amount));
        }
      }

      if (tx.occurredAt < range.startMs || tx.occurredAt >= range.endMs) {
        continue;
      }
      monthRecordCount++;
      countByDay.set(dKey, (countByDay.get(dKey) ?? 0) + 1);

      if (tx.transactionType === TransactionType.EXPENSE) {
        monthExpense = FormatUtils.roundCurrency(monthExpense + tx.amount);
        expenseByDay.set(dKey, FormatUtils.roundCurrency((expenseByDay.get(dKey) ?? 0) + tx.amount));
        if (dKey === todayKey) {
          todayExpense = FormatUtils.roundCurrency(todayExpense + tx.amount);
        }
        let stat: CategoryStatItem | undefined = catTotals.get(tx.categoryId);
        if (stat === undefined) {
          stat = new CategoryStatItem();
          stat.categoryId = tx.categoryId;
          stat.categoryName = tx.categoryName;
          stat.categoryIcon = tx.categoryIcon;
          stat.categoryColor = tx.categoryColor;
          catTotals.set(tx.categoryId, stat);
        }
        stat.totalAmount = FormatUtils.roundCurrency(stat.totalAmount + tx.amount);
        stat.count++;
      } else if (tx.transactionType === TransactionType.INCOME) {
        monthIncome = FormatUtils.roundCurrency(monthIncome + tx.amount);
        incomeByDay.set(dKey, FormatUtils.roundCurrency((incomeByDay.get(dKey) ?? 0) + tx.amount));
      }
    }

    const budgetProgress: BudgetProgress = await this.buildMonthlyBudgetProgressFromSpent(year, month, monthExpense);
    const data: WidgetSummaryData = new WidgetSummaryData();
    data.monthLabel = `${month}月支出`;
    data.monthExpenseText = FormatUtils.formatCurrency(monthExpense, symbol, hideAmount);
    data.monthIncomeText = FormatUtils.formatCurrency(monthIncome, symbol, hideAmount);
    data.monthBalanceText = FormatUtils.formatCurrency(
      FormatUtils.roundCurrency(monthIncome - monthExpense),
      symbol,
      hideAmount
    );
    data.todayExpenseText = FormatUtils.formatCurrency(todayExpense, symbol, hideAmount);
    data.recordCount = monthRecordCount;
    data.updatedTime = DateUtils.formatTimeHm(nowMs);

    if (budgetProgress.budgetAmount > 0) {
      if (hideAmount) {
        data.budgetPercent = 0;
        data.isOverBudget = false;
        data.budgetRemainingText = '已隐藏';
      } else {
        data.budgetPercent = Math.min(100, Math.round(budgetProgress.usageRatio * 100));
        data.isOverBudget = budgetProgress.isOverBudget;
        data.budgetRemainingText = budgetProgress.isOverBudget
          ? `超支 ${FormatUtils.formatCurrency(Math.abs(budgetProgress.remainingAmount), symbol, false)}`
          : `剩余 ${FormatUtils.formatCurrency(budgetProgress.remainingAmount, symbol, false)}`;
      }
    } else {
      data.budgetPercent = 0;
      data.isOverBudget = false;
      data.budgetRemainingText = '未设月度预算';
    }

    // 资产卡片快照（净资产、总资产、总负债与前 3 个账户）
    const accSummary: AccountSummary = await this.getAccountSummary();
    data.netWorthText = FormatUtils.formatCurrency(accSummary.netWorth, symbol, hideAmount);
    data.totalAssetsText = FormatUtils.formatCurrency(accSummary.totalAssets, symbol, hideAmount);
    data.totalLiabilitiesText = FormatUtils.formatCurrency(accSummary.totalLiabilities, symbol, hideAmount);
    data.accountCount = accSummary.accountCount;

    const accounts: AccountItem[] = await this.getAccountsInternal();
    const sortedAccs: AccountItem[] = [];
    for (let i: number = 0; i < accounts.length; i++) {
      sortedAccs.push(accounts[i]);
    }
    sortedAccs.sort((a: AccountItem, b: AccountItem) => Math.abs(b.balance) - Math.abs(a.balance));
    if (sortedAccs.length > 0) {
      data.acc1Name = sortedAccs[0].name;
      data.acc1Icon = sortedAccs[0].icon;
      data.acc1Balance = FormatUtils.formatCurrency(sortedAccs[0].balance, symbol, hideAmount);
    }
    if (sortedAccs.length > 1) {
      data.acc2Name = sortedAccs[1].name;
      data.acc2Icon = sortedAccs[1].icon;
      data.acc2Balance = FormatUtils.formatCurrency(sortedAccs[1].balance, symbol, hideAmount);
    }
    if (sortedAccs.length > 2) {
      data.acc3Name = sortedAccs[2].name;
      data.acc3Icon = sortedAccs[2].icon;
      data.acc3Balance = FormatUtils.formatCurrency(sortedAccs[2].balance, symbol, hideAmount);
    }

    // 统计 Top 3 消费分类快照（隐藏金额时不泄露占比）
    const topCats: CategoryStatItem[] = [];
    catTotals.forEach((v: CategoryStatItem) => {
      v.ratio = monthExpense > 0 ? v.totalAmount / monthExpense : 0;
      topCats.push(v);
    });
    topCats.sort((a: CategoryStatItem, b: CategoryStatItem) => b.totalAmount - a.totalAmount);
    if (topCats.length > 0) {
      data.top1Name = topCats[0].categoryName;
      data.top1Icon = topCats[0].categoryIcon;
      data.top1Color = topCats[0].categoryColor;
      data.top1Amount = FormatUtils.formatCurrency(topCats[0].totalAmount, symbol, hideAmount);
      data.top1Percent = hideAmount ? 0 : Math.round(topCats[0].ratio * 100);
    }
    if (topCats.length > 1) {
      data.top2Name = topCats[1].categoryName;
      data.top2Icon = topCats[1].categoryIcon;
      data.top2Color = topCats[1].categoryColor;
      data.top2Amount = FormatUtils.formatCurrency(topCats[1].totalAmount, symbol, hideAmount);
      data.top2Percent = hideAmount ? 0 : Math.round(topCats[1].ratio * 100);
    }
    if (topCats.length > 2) {
      data.top3Name = topCats[2].categoryName;
      data.top3Icon = topCats[2].categoryIcon;
      data.top3Color = topCats[2].categoryColor;
      data.top3Amount = FormatUtils.formatCurrency(topCats[2].totalAmount, symbol, hideAmount);
      data.top3Percent = hideAmount ? 0 : Math.round(topCats[2].ratio * 100);
    }

    // 日历卡片快照（4x4 整月热力日历 + 2x4 本周 7 日账历）
    data.calMonthTitle = `${year}年${month}月`;
    data.calActiveDays = countByDay.size;
    let expenseDaysCount: number = 0;
    expenseByDay.forEach((val: number) => {
      if (val > 0) {
        expenseDaysCount++;
      }
    });
    const avgDayExpense: number = expenseDaysCount > 0 ? monthExpense / expenseDaysCount : 0;

    const monthGrid: CalendarDayCell[] = DateUtils.buildMonthCalendarCells(
      year,
      month,
      expenseByDay,
      incomeByDay,
      countByDay,
      todayKey
    );
    const encodedMonthCells: string[] = [];
    for (let i: number = 0; i < monthGrid.length; i++) {
      const cell: CalendarDayCell = monthGrid[i];
      if (cell.dayOfMonth <= 0) {
        encodedMonthCells.push('');
        continue;
      }
      encodedMonthCells.push(
        this.encodeCalendarCell(
          cell.dayOfMonth,
          cell.expense,
          cell.income,
          cell.count,
          cell.isToday,
          cell.dateKey,
          avgDayExpense,
          hideAmount
        )
      );
    }
    data.calCells = encodedMonthCells;

    // 2x4 本周 7 天日历条（周日~周六，跨月日期亦展示真实收支）
    const wkLabels: string[] = ['日', '一', '二', '三', '四', '五', '六'];
    const encodedWeekCells: string[] = [];
    for (let offset: number = 0; offset < 7; offset++) {
      const d: Date = new Date(sundayDate.getFullYear(), sundayDate.getMonth(), sundayDate.getDate() + offset);
      const inMonth: boolean = d.getFullYear() === year && (d.getMonth() + 1) === month;
      const dKey: string = DateUtils.formatDateKey(d.getTime());
      const dExp: number = weekExpenseByDay.get(dKey) ?? 0;
      const dInc: number = weekIncomeByDay.get(dKey) ?? 0;
      const dCnt: number = weekCountByDay.get(dKey) ?? 0;
      const basePart: string = this.encodeCalendarCell(
        d.getDate(),
        dExp,
        dInc,
        dCnt,
        dKey === todayKey,
        dKey,
        avgDayExpense,
        hideAmount
      );
      encodedWeekCells.push(`${wkLabels[offset]}|${basePart}|${inMonth ? '1' : '0'}`);
    }
    data.calWeekCells = encodedWeekCells;

    // 同步当前主题色与时段氛围到全部 5 款桌面卡片
    const tokens: ResolvedThemeTokens = ThemeManager.getCurrentTokens(now.getTime());
    data.themePrimary = tokens.primary;
    data.themePrimarySoft = tokens.primarySoft;
    data.themeGradStart = tokens.gradStart;
    data.themeGradMid = tokens.gradMid;
    data.themeGradEnd = tokens.gradEnd;
    data.themeTimeSlotLabel = tokens.timeSlotLabel;
    return data;
  }

  private encodeCalendarCell(
    day: number,
    expense: number,
    income: number,
    count: number,
    isToday: boolean,
    dateKey: string,
    avgDayExpense: number,
    hideAmount: boolean
  ): string {
    let subText: string = '';
    let kind: string = 'n';
    let heat: number = 0;

    if (hideAmount) {
      if (count > 0) {
        subText = '••';
        kind = 'm';
        heat = 1;
      }
    } else if (expense > 0) {
      subText = `-${FormatUtils.formatCompact(expense)}`;
      kind = 'e';
      if (expense >= Math.max(300, avgDayExpense * 1.8)) {
        heat = 3;
      } else if (expense >= Math.max(80, avgDayExpense * 0.9)) {
        heat = 2;
      } else {
        heat = 1;
      }
    } else if (income > 0) {
      subText = `+${FormatUtils.formatCompact(income)}`;
      kind = 'i';
      heat = 0;
    } else if (count > 0) {
      subText = '转';
      kind = 'm';
      heat = 0;
    }
    return `${day}|${subText}|${kind}|${isToday ? '1' : '0'}|${heat}|${dateKey}`;
  }

  private matchAccountId(
    accounts: AccountItem[],
    hint: string,
    detectedSource: string,
    excludeId: number
  ): number {
    const cleaned: string = hint.trim().toLowerCase();
    if (cleaned.length > 0) {
      for (let i: number = 0; i < accounts.length; i++) {
        if (accounts[i].id !== excludeId && accounts[i].name.toLowerCase() === cleaned) {
          return accounts[i].id;
        }
      }
      for (let i: number = 0; i < accounts.length; i++) {
        const lowerName: string = accounts[i].name.toLowerCase();
        if (accounts[i].id !== excludeId && cleaned.length >= 2 && lowerName.length >= 2 &&
          (lowerName.indexOf(cleaned) >= 0 || cleaned.indexOf(lowerName) >= 0)) {
          return accounts[i].id;
        }
      }
      const targetType: number = this.guessAccountType(cleaned);
      if (targetType >= 0) {
        for (let i: number = 0; i < accounts.length; i++) {
          if (accounts[i].id !== excludeId && accounts[i].accountType === targetType) {
            return accounts[i].id;
          }
        }
      }
    }

    if (detectedSource.indexOf('微信') >= 0) {
      for (let i: number = 0; i < accounts.length; i++) {
        if (accounts[i].id !== excludeId && accounts[i].accountType === AccountType.WECHAT) {
          return accounts[i].id;
        }
      }
    } else if (detectedSource.indexOf('支付宝') >= 0) {
      for (let i: number = 0; i < accounts.length; i++) {
        if (accounts[i].id !== excludeId && accounts[i].accountType === AccountType.ALIPAY) {
          return accounts[i].id;
        }
      }
    }

    for (let i: number = 0; i < accounts.length; i++) {
      if (accounts[i].id !== excludeId) {
        return accounts[i].id;
      }
    }
    return 0;
  }

  private guessAccountType(lowerHint: string): number {
    if (lowerHint.indexOf('微信') >= 0 || lowerHint.indexOf('零钱') >= 0) {
      return AccountType.WECHAT;
    }
    if (lowerHint.indexOf('支付宝') >= 0 || lowerHint.indexOf('余额宝') >= 0) {
      return AccountType.ALIPAY;
    }
    if (lowerHint.indexOf('信用') >= 0 || lowerHint.indexOf('花呗') >= 0 || lowerHint.indexOf('白条') >= 0) {
      return AccountType.CREDIT_CARD;
    }
    if (lowerHint.indexOf('银行') >= 0 || lowerHint.indexOf('储蓄') >= 0) {
      return AccountType.BANK_CARD;
    }
    if (lowerHint.indexOf('现金') >= 0) {
      return AccountType.CASH;
    }
    return -1;
  }

  private matchCategoryId(
    categories: CategoryItem[],
    type: TransactionType,
    categoryHint: string,
    note: string
  ): number {
    const cleanedHint: string = categoryHint.trim();
    if (cleanedHint.length > 0) {
      for (let i: number = 0; i < categories.length; i++) {
        if (categories[i].transactionType === type && categories[i].name === cleanedHint) {
          return categories[i].id;
        }
      }
    }

    const inferredName: string = CsvImportParser.inferCategoryName(type, cleanedHint, note);
    for (let i: number = 0; i < categories.length; i++) {
      if (categories[i].transactionType === type && categories[i].name === inferredName) {
        return categories[i].id;
      }
    }

    const fallbackName: string = type === TransactionType.INCOME ? '其他收入' : '其他支出';
    for (let i: number = 0; i < categories.length; i++) {
      if (categories[i].transactionType === type && categories[i].name === fallbackName) {
        return categories[i].id;
      }
    }
    for (let i: number = 0; i < categories.length; i++) {
      if (categories[i].transactionType === type) {
        return categories[i].id;
      }
    }
    return categories[0].id;
  }

  private async enrichRecurringRules(list: RecurringRuleItem[]): Promise<RecurringRuleItem[]> {
    const categories: CategoryItem[] = await this.getCategoriesInternal();
    const accounts: AccountItem[] = await this.getAccountsInternal();

    const catMap: Map<number, CategoryItem> = new Map<number, CategoryItem>();
    for (let i: number = 0; i < categories.length; i++) {
      catMap.set(categories[i].id, categories[i]);
    }
    const accMap: Map<number, AccountItem> = new Map<number, AccountItem>();
    for (let i: number = 0; i < accounts.length; i++) {
      accMap.set(accounts[i].id, accounts[i]);
    }

    for (let i: number = 0; i < list.length; i++) {
      const rule: RecurringRuleItem = list[i];
      const cat: CategoryItem | undefined = catMap.get(rule.categoryId);
      if (cat !== undefined) {
        rule.categoryName = cat.name;
        rule.categoryIcon = cat.icon;
        rule.categoryColor = cat.color;
      }
      const srcAcc: AccountItem | undefined = accMap.get(rule.accountId);
      rule.accountName = srcAcc !== undefined ? srcAcc.name : '未知账户';
      if (rule.toAccountId > 0) {
        const dstAcc: AccountItem | undefined = accMap.get(rule.toAccountId);
        rule.toAccountName = dstAcc !== undefined ? dstAcc.name : '';
      }
    }
    return list;
  }

  private async enrichTransactions(list: TransactionItem[]): Promise<TransactionItem[]> {
    const categories: CategoryItem[] = await this.getCategoriesInternal();
    const accounts: AccountItem[] = await this.getAccountsInternal();

    const catMap: Map<number, CategoryItem> = new Map<number, CategoryItem>();
    for (let i: number = 0; i < categories.length; i++) {
      catMap.set(categories[i].id, categories[i]);
    }

    const accMap: Map<number, AccountItem> = new Map<number, AccountItem>();
    for (let i: number = 0; i < accounts.length; i++) {
      accMap.set(accounts[i].id, accounts[i]);
    }

    for (let i: number = 0; i < list.length; i++) {
      const tx: TransactionItem = list[i];
      if (tx.transactionType === TransactionType.TRANSFER) {
        tx.categoryName = '账户转账';
        tx.categoryIcon = 'ic_ui_transfer';
        tx.categoryColor = '#2563EB';
      } else {
        const cat: CategoryItem | undefined = catMap.get(tx.categoryId);
        if (cat !== undefined) {
          tx.categoryName = cat.name;
          tx.categoryIcon = cat.icon;
          tx.categoryColor = cat.color;
        }
      }
      const srcAcc: AccountItem | undefined = accMap.get(tx.accountId);
      tx.accountName = srcAcc !== undefined ? srcAcc.name : '未知账户';
      if (tx.toAccountId > 0) {
        const dstAcc: AccountItem | undefined = accMap.get(tx.toAccountId);
        tx.toAccountName = dstAcc !== undefined ? dstAcc.name : '未知账户';
      } else {
        tx.toAccountName = '';
      }
    }
    return list;
  }
}
