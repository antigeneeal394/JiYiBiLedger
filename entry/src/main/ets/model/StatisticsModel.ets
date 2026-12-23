import { TransactionItem } from './TransactionModel';

/**
 * 单分类统计条目（用于环形图与排行榜）
 */
export class CategoryStatItem {
  public categoryId: number = 0;
  public categoryName: string = '';
  public categoryIcon: string = 'ic_cat_bill';
  public categoryColor: string = '#12B896';
  public totalAmount: number = 0;
  public ratio: number = 0;
  public count: number = 0;
}

/**
 * 趋势柱状图数据点（按日或按月）
 */
export class TrendPoint {
  public label: string = '';
  public amount: number = 0;
  public isHighlight: boolean = false;
}

/**
 * 分时段收支汇总列表行（月度统计按「每日」展示收入/支出/余额；年度统计按「每月」展示收入/支出/剩余）
 */
export class PeriodBreakdownItem {
  public key: string = '';
  public label: string = '';
  public subLabel: string = '';
  public periodIndex: number = 0;
  public income: number = 0;
  public expense: number = 0;
  public balance: number = 0;
  public count: number = 0;
}

/**
 * 周期统计总览（月度或年度）
 */
export class PeriodStatistics {
  public periodLabel: string = '';
  public totalExpense: number = 0;
  public totalIncome: number = 0;
  public balance: number = 0;
  public activeTotal: number = 0;
  public averageAmount: number = 0;
  public maxSingleAmount: number = 0;
  public transactionCount: number = 0;
  public categoryStats: CategoryStatItem[] = [];
  public topTransactions: TransactionItem[] = [];
  public periodBreakdowns: PeriodBreakdownItem[] = [];
  public trendPoints: TrendPoint[] = [];
}

/**
 * 账本全局概况（用于“我的”页展示）
 */
export class LedgerOverview {
  public totalRecordCount: number = 0;
  public activeDaysCount: number = 0;
  public accountCount: number = 0;
  public categoryCount: number = 0;
}

/**
 * 分类对比条目（用于月度对比 / 年度对比的分类增减排行）
 */
export class CategoryComparisonItem {
  public categoryId: number = 0;
  public categoryName: string = '';
  public categoryIcon: string = 'ic_cat_bill';
  public categoryColor: string = '#12B896';
  public currentAmount: number = 0;
  public compareAmount: number = 0;
  public diffAmount: number = 0;
  public diffRatio: number = 0;
  public hasCompareBase: boolean = false;
  public currentCount: number = 0;
  public compareCount: number = 0;
}

/**
 * 双柱对比走势图数据点（用于年度 12 月对比或月度 6 旬段对比）
 */
export class ComparisonBarPoint {
  public label: string = '';
  public currentAmount: number = 0;
  public compareAmount: number = 0;
}

/**
 * 周期对比结果（支持任意两个月份的月度对比或任意两个年份的年度对比）
 */
export class PeriodComparisonResult {
  public isYearly: boolean = false;
  public currentLabel: string = '';
  public compareLabel: string = '';

  public currentExpense: number = 0;
  public compareExpense: number = 0;
  public expenseDiff: number = 0;
  public expenseDiffRatio: number = 0;
  public hasExpenseBase: boolean = false;

  public currentIncome: number = 0;
  public compareIncome: number = 0;
  public incomeDiff: number = 0;
  public incomeDiffRatio: number = 0;
  public hasIncomeBase: boolean = false;

  public currentBalance: number = 0;
  public compareBalance: number = 0;
  public balanceDiff: number = 0;

  public currentActiveTotal: number = 0;
  public compareActiveTotal: number = 0;
  public activeDiff: number = 0;
  public activeDiffRatio: number = 0;
  public hasActiveBase: boolean = false;

  public currentCount: number = 0;
  public compareCount: number = 0;

  public barPoints: ComparisonBarPoint[] = [];
  public categoryComparisons: CategoryComparisonItem[] = [];
}
