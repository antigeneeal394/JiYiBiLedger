import { AppConstants } from '../common/constants/AppConstants';
import { CsvFormatter, CsvTransactionRow } from '../common/utils/CsvFormatter';
import { DateUtils, TimeRange } from '../common/utils/DateUtils';
import { FormatUtils } from '../common/utils/FormatUtils';
import { Logger } from '../common/utils/Logger';
import { AccountItem, AccountSummary } from '../model/AccountModel';
import { BudgetItem, BudgetProgress } from '../model/BudgetModel';
import { CategoryItem } from '../model/CategoryModel';
import { CategoryStatItem, LedgerOverview, PeriodStatistics, TrendPoint } from '../model/StatisticsModel';
import {
  DailyTransactionGroup,
  getTransactionTypeLabel,
  TransactionFilter,
  TransactionItem,
  TransactionType
} from '../model/TransactionModel';
import { AccountDao } from './AccountDao';
import { BudgetDao } from './BudgetDao';
import { CategoryDao } from './CategoryDao';
import { PreferencesManager } from './PreferencesManager';
import { TransactionDao } from './TransactionDao';

interface SampleBillSpec {
  daysAgo: number;
  hour: number;
  minute: number;
  type: TransactionType;
  categoryName: string;
  accountIndex: number;
  toAccountIndex: number;
  amount: number;
  note: string;
}

/**
 * 账本业务仓库门面：封装全部读写、分组聚合、预算计算、图表统计与 CSV 导出
 */
export class LedgerRepository {
  private static instance: LedgerRepository = new LedgerRepository();
  private accountDao: AccountDao = new AccountDao();
  private categoryDao: CategoryDao = new CategoryDao();
  private budgetDao: BudgetDao = new BudgetDao();
  private transactionDao: TransactionDao = new TransactionDao();

  private constructor() {}

  public static getInstance(): LedgerRepository {
    return LedgerRepository.instance;
  }

  /**
   * 触发全局数据版本号递增，驱动所有活跃视图响应式刷新
   */
  public notifyDataChanged(): void {
    const current: number = AppStorage.get<number>(AppConstants.KEY_DATA_VERSION) ?? 0;
    AppStorage.setOrCreate<number>(AppConstants.KEY_DATA_VERSION, current + 1);
  }

  // ==================== 账户管理 ====================

  public async getAccounts(): Promise<AccountItem[]> {
    return await this.accountDao.getAllAccounts();
  }

  public async getAccountSummary(): Promise<AccountSummary> {
    return await this.accountDao.getSummary();
  }

  public async saveAccount(account: AccountItem): Promise<number> {
    let resultId: number = account.id;
    if (account.id > 0) {
      await this.accountDao.updateAccount(account);
    } else {
      resultId = await this.accountDao.insertAccount(account);
    }
    this.notifyDataChanged();
    return resultId;
  }

  public async deleteAccount(accountId: number): Promise<void> {
    await this.accountDao.deleteAccount(accountId);
    this.notifyDataChanged();
  }

  // ==================== 分类管理 ====================

  public async getAllCategories(): Promise<CategoryItem[]> {
    return await this.categoryDao.getAllCategories();
  }

  public async getCategoriesByType(type: TransactionType): Promise<CategoryItem[]> {
    return await this.categoryDao.getCategoriesByType(type);
  }

  public async saveCategory(category: CategoryItem): Promise<number> {
    let resultId: number = category.id;
    if (category.id > 0) {
      await this.categoryDao.updateCategory(category);
    } else {
      resultId = await this.categoryDao.insertCategory(category);
    }
    this.notifyDataChanged();
    return resultId;
  }

  public async deleteCustomCategory(categoryId: number): Promise<boolean> {
    const rows: number = await this.categoryDao.deleteCustomCategory(categoryId);
    if (rows > 0) {
      this.notifyDataChanged();
      return true;
    }
    return false;
  }

  // ==================== 账单明细 ====================

  public async saveTransaction(tx: TransactionItem): Promise<number> {
    if (!Number.isFinite(tx.amount) || tx.amount <= 0) {
      throw new Error('记账金额必须大于 0');
    }
    if (tx.accountId <= 0) {
      throw new Error('请选择有效的记账账户');
    }
    if (tx.transactionType === TransactionType.TRANSFER) {
      if (tx.toAccountId <= 0 || tx.toAccountId === tx.accountId) {
        throw new Error('转账的转出与转入账户不能相同');
      }
      tx.categoryId = 0;
    }

    let id: number = tx.id;
    if (tx.id > 0) {
      await this.transactionDao.updateWithBalanceSync(tx);
    } else {
      id = await this.transactionDao.insertWithBalanceSync(tx);
    }
    if (tx.accountId > 0) {
      await PreferencesManager.getInstance().setDefaultAccountId(tx.accountId);
    }
    this.notifyDataChanged();
    return id;
  }

  public async deleteTransaction(txId: number): Promise<void> {
    await this.transactionDao.deleteWithBalanceSync(txId);
    this.notifyDataChanged();
  }

  public async getMonthlyTransactions(filter: TransactionFilter): Promise<TransactionItem[]> {
    const range: TimeRange = DateUtils.getMonthRange(filter.year, filter.month);
    const rawList: TransactionItem[] = await this.transactionDao.queryByRange(range.startMs, range.endMs);
    const enriched: TransactionItem[] = await this.enrichTransactions(rawList);
    const keywordLower: string = filter.keyword.trim().toLowerCase();

    const filtered: TransactionItem[] = [];
    for (let i: number = 0; i < enriched.length; i++) {
      const item: TransactionItem = enriched[i];
      if (filter.transactionType >= 0 && item.transactionType !== filter.transactionType) {
        continue;
      }
      if (filter.categoryId > 0 && item.categoryId !== filter.categoryId) {
        continue;
      }
      if (filter.accountId > 0 && item.accountId !== filter.accountId && item.toAccountId !== filter.accountId) {
        continue;
      }
      if (keywordLower.length > 0) {
        const hitNote: boolean = item.note.toLowerCase().indexOf(keywordLower) >= 0;
        const hitCat: boolean = item.categoryName.toLowerCase().indexOf(keywordLower) >= 0;
        const hitAcc: boolean = item.accountName.toLowerCase().indexOf(keywordLower) >= 0;
        if (!hitNote && !hitCat && !hitAcc) {
          continue;
        }
      }
      filtered.push(item);
    }
    return filtered;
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
    let budgetAmount: number = totalBudgetItem !== null ? totalBudgetItem.amount : 0;
    if (budgetAmount <= 0) {
      budgetAmount = await this.budgetDao.getLatestTotalBudgetAmount();
    }

    const range: TimeRange = DateUtils.getMonthRange(year, month);
    const txs: TransactionItem[] = await this.transactionDao.queryByRange(range.startMs, range.endMs);
    let spent: number = 0;
    for (let i: number = 0; i < txs.length; i++) {
      if (txs[i].transactionType === TransactionType.EXPENSE) {
        spent += txs[i].amount;
      }
    }

    const progress: BudgetProgress = new BudgetProgress();
    progress.yearMonth = ym;
    progress.categoryId = 0;
    progress.categoryName = '月度总预算';
    progress.categoryIcon = '🎯';
    progress.categoryColor = '#0F9D7A';
    progress.budgetAmount = FormatUtils.roundCurrency(budgetAmount);
    progress.spentAmount = FormatUtils.roundCurrency(spent);
    progress.remainingAmount = FormatUtils.roundCurrency(budgetAmount - spent);
    progress.usageRatio = budgetAmount > 0 ? spent / budgetAmount : 0;
    progress.isOverBudget = budgetAmount > 0 && spent > budgetAmount;
    progress.isWarning = budgetAmount > 0 && progress.usageRatio >= 0.8 && !progress.isOverBudget;

    const remainingDays: number = DateUtils.getRemainingDaysInMonth(year, month);
    if (remainingDays > 0 && progress.remainingAmount > 0) {
      progress.dailyAllowance = FormatUtils.roundCurrency(progress.remainingAmount / remainingDays);
    } else {
      progress.dailyAllowance = 0;
    }
    return progress;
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
      const item: BudgetProgress = new BudgetProgress();
      item.yearMonth = ym;
      item.categoryId = b.categoryId;
      item.categoryName = cat !== undefined ? cat.name : '已删除分类';
      item.categoryIcon = cat !== undefined ? cat.icon : '🧾';
      item.categoryColor = cat !== undefined ? cat.color : '#64748B';
      item.budgetAmount = b.amount;
      item.spentAmount = spent;
      item.remainingAmount = FormatUtils.roundCurrency(b.amount - spent);
      item.usageRatio = b.amount > 0 ? spent / b.amount : 0;
      item.isOverBudget = b.amount > 0 && spent > b.amount;
      item.isWarning = b.amount > 0 && item.usageRatio >= 0.8 && !item.isOverBudget;
      item.dailyAllowance = remainingDays > 0 && item.remainingAmount > 0
        ? FormatUtils.roundCurrency(item.remainingAmount / remainingDays)
        : 0;
      list.push(item);
    }
    return list;
  }

  public async saveBudget(year: number, month: number, categoryId: number, amount: number): Promise<void> {
    const ym: string = DateUtils.formatYearMonth(year, month);
    await this.budgetDao.upsertBudget(ym, categoryId, amount);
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
    for (let i: number = 0; i < bucketCount; i++) {
      trendValues.push(0);
    }

    let expenseSum: number = 0;
    let incomeSum: number = 0;
    let activeSum: number = 0;
    let activeCount: number = 0;
    let maxSingle: number = 0;

    for (let i: number = 0; i < txs.length; i++) {
      const tx: TransactionItem = txs[i];
      if (tx.transactionType === TransactionType.EXPENSE) {
        expenseSum += tx.amount;
      } else if (tx.transactionType === TransactionType.INCOME) {
        incomeSum += tx.amount;
      }

      if (tx.transactionType !== targetType) {
        continue;
      }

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

      const d: Date = new Date(tx.occurredAt);
      const bucketIdx: number = isYearly ? d.getMonth() : d.getDate() - 1;
      if (bucketIdx >= 0 && bucketIdx < trendValues.length) {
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

  // ==================== 账本总览 / 导出 / 示例数据 ====================

  public async getLedgerOverview(): Promise<LedgerOverview> {
    const txs: TransactionItem[] = await this.transactionDao.getAllTransactions();
    const accounts: AccountItem[] = await this.accountDao.getAllAccounts();
    const categories: CategoryItem[] = await this.categoryDao.getAllCategories();

    const daySet: Set<string> = new Set<string>();
    for (let i: number = 0; i < txs.length; i++) {
      daySet.add(DateUtils.formatDateKey(txs[i].occurredAt));
    }

    const overview: LedgerOverview = new LedgerOverview();
    overview.totalRecordCount = txs.length;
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
        categoryName: tx.transactionType === TransactionType.TRANSFER ? '账户互转' : tx.categoryName,
        accountName: tx.accountName,
        toAccountName: tx.toAccountName,
        amount: tx.amount.toFixed(2),
        note: tx.note
      };
      rows.push(row);
    }
    return CsvFormatter.buildCsvContent(rows);
  }

  /**
   * 写入一批当月演示账单，便于首次打开体验明细、预算与统计图表
   */
  public async seedSampleTransactions(): Promise<number> {
    const accounts: AccountItem[] = await this.accountDao.getAllAccounts();
    const categories: CategoryItem[] = await this.categoryDao.getAllCategories();
    if (accounts.length === 0 || categories.length === 0) {
      return 0;
    }

    const catByName: Map<string, number> = new Map<string, number>();
    for (let i: number = 0; i < categories.length; i++) {
      catByName.set(categories[i].name, categories[i].id);
    }

    const fallbackExpenseCat: number = categories[0].id;
    let fallbackIncomeCat: number = categories[0].id;
    for (let i: number = 0; i < categories.length; i++) {
      if (categories[i].transactionType === TransactionType.INCOME) {
        fallbackIncomeCat = categories[i].id;
        break;
      }
    }

    const sampleSpecs: SampleBillSpec[] = [
      { daysAgo: 0, hour: 12, minute: 25, type: TransactionType.EXPENSE, categoryName: '餐饮', accountIndex: 0, toAccountIndex: -1, amount: 36.50, note: '工作餐 · 轻食沙拉' },
      { daysAgo: 0, hour: 9, minute: 10, type: TransactionType.EXPENSE, categoryName: '饮品零食', accountIndex: 1, toAccountIndex: -1, amount: 18.00, note: '美式咖啡' },
      { daysAgo: 1, hour: 19, minute: 40, type: TransactionType.EXPENSE, categoryName: '日用购物', accountIndex: 1, toAccountIndex: -1, amount: 129.80, note: '超市采购水果日用品' },
      { daysAgo: 1, hour: 8, minute: 30, type: TransactionType.EXPENSE, categoryName: '交通出行', accountIndex: 0, toAccountIndex: -1, amount: 8.00, note: '地铁通勤往返' },
      { daysAgo: 2, hour: 20, minute: 15, type: TransactionType.EXPENSE, categoryName: '休闲娱乐', accountIndex: 4, toAccountIndex: -1, amount: 96.00, note: '周末电影票 2 张' },
      { daysAgo: 3, hour: 18, minute: 50, type: TransactionType.EXPENSE, categoryName: '餐饮', accountIndex: 0, toAccountIndex: -1, amount: 168.00, note: '朋友聚餐火锅' },
      { daysAgo: 4, hour: 10, minute: 0, type: TransactionType.INCOME, categoryName: '工资薪金', accountIndex: 2, toAccountIndex: -1, amount: 12500.00, note: '本月工资到账' },
      { daysAgo: 4, hour: 10, minute: 30, type: TransactionType.TRANSFER, categoryName: '', accountIndex: 2, toAccountIndex: 1, amount: 1000.00, note: '转入支付宝日常开销' },
      { daysAgo: 5, hour: 15, minute: 20, type: TransactionType.EXPENSE, categoryName: '居住水电', accountIndex: 1, toAccountIndex: -1, amount: 245.60, note: '本月电费与宽带' },
      { daysAgo: 6, hour: 14, minute: 0, type: TransactionType.EXPENSE, categoryName: '学习办公', accountIndex: 4, toAccountIndex: -1, amount: 89.00, note: '鸿蒙开发技术书籍' },
      { daysAgo: 7, hour: 16, minute: 45, type: TransactionType.INCOME, categoryName: '理财收益', accountIndex: 1, toAccountIndex: -1, amount: 186.40, note: '货币基金分红' },
      { daysAgo: 8, hour: 11, minute: 15, type: TransactionType.EXPENSE, categoryName: '医疗健康', accountIndex: 0, toAccountIndex: -1, amount: 64.50, note: '药店常备药' }
    ];

    const now: Date = new Date();
    let insertedCount: number = 0;

    for (let i: number = 0; i < sampleSpecs.length; i++) {
      const spec: SampleBillSpec = sampleSpecs[i];
      const targetDay: number = Math.max(1, now.getDate() - spec.daysAgo);
      const txDate: Date = new Date(
        now.getFullYear(),
        now.getMonth(),
        targetDay,
        spec.hour,
        spec.minute,
        0,
        0
      );

      const tx: TransactionItem = new TransactionItem();
      tx.transactionType = spec.type;
      tx.amount = spec.amount;
      tx.occurredAt = txDate.getTime();
      tx.note = spec.note;

      const srcAccIdx: number = spec.accountIndex < accounts.length ? spec.accountIndex : 0;
      tx.accountId = accounts[srcAccIdx].id;

      if (spec.type === TransactionType.TRANSFER) {
        const dstIdx: number = spec.toAccountIndex >= 0 && spec.toAccountIndex < accounts.length
          ? spec.toAccountIndex
          : (accounts.length > 1 ? 1 : 0);
        tx.toAccountId = accounts[dstIdx].id;
        tx.categoryId = 0;
      } else {
        const fallbackCat: number = spec.type === TransactionType.INCOME ? fallbackIncomeCat : fallbackExpenseCat;
        tx.categoryId = catByName.get(spec.categoryName) ?? fallbackCat;
      }

      await this.transactionDao.insertWithBalanceSync(tx);
      insertedCount++;
    }

    await PreferencesManager.getInstance().setSeededDemo(true);
    this.notifyDataChanged();
    Logger.info('LedgerRepository', `Seeded ${insertedCount} sample transactions`);
    return insertedCount;
  }

  public async clearAllTransactions(): Promise<void> {
    await this.transactionDao.clearAllWithBalanceRollback();
    this.notifyDataChanged();
  }

  private async enrichTransactions(list: TransactionItem[]): Promise<TransactionItem[]> {
    const categories: CategoryItem[] = await this.categoryDao.getAllCategories();
    const accounts: AccountItem[] = await this.accountDao.getAllAccounts();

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
        tx.categoryIcon = '🔁';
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
