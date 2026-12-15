/**
 * 单分类统计条目（用于环形图与排行榜）
 */
export class CategoryStatItem {
  public categoryId: number = 0;
  public categoryName: string = '';
  public categoryIcon: string = '🧾';
  public categoryColor: string = '#0F9D7A';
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
