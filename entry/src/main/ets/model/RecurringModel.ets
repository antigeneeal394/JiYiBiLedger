import { TransactionType } from './TransactionModel';

/**
 * 周期固定账单重复频率
 */
export enum RecurringFrequency {
  DAILY = 0,
  WEEKLY = 1,
  MONTHLY = 2
}

const WEEKDAY_NAMES: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];

export function getFrequencyLabel(frequency: RecurringFrequency, dayOfPeriod: number): string {
  if (frequency === RecurringFrequency.DAILY) {
    return '每天';
  }
  if (frequency === RecurringFrequency.WEEKLY) {
    const idx: number = dayOfPeriod >= 0 && dayOfPeriod <= 6 ? dayOfPeriod : 1;
    return `每${WEEKDAY_NAMES[idx]}`;
  }
  const day: number = Math.max(1, Math.min(28, dayOfPeriod));
  return `每月 ${day} 日`;
}

/**
 * 周期固定账单规则模型
 */
export class RecurringRuleItem {
  public id: number = 0;
  public title: string = '';
  public transactionType: TransactionType = TransactionType.EXPENSE;
  public amount: number = 0;
  public categoryId: number = 0;
  public accountId: number = 0;
  public toAccountId: number = 0;
  public note: string = '';
  public frequency: RecurringFrequency = RecurringFrequency.MONTHLY;
  public dayOfPeriod: number = 1;
  public nextRunAt: number = 0;
  public enabled: boolean = true;
  public createdAt: number = 0;

  // 关联展示字段
  public categoryName: string = '未分类';
  public categoryIcon: string = '🔁';
  public categoryColor: string = '#0F9D7A';
  public accountName: string = '默认账户';
  public toAccountName: string = '';
}

/**
 * 记账日历单元格模型
 */
export class CalendarDayCell {
  public dateKey: string = '';
  public dayOfMonth: number = 0; // 0 表示前后占位空格
  public expense: number = 0;
  public income: number = 0;
  public count: number = 0;
  public isToday: boolean = false;
}

/**
 * CSV 导入执行结果摘要
 */
export class CsvImportResult {
  public detectedSource: string = '标准账单';
  public importedCount: number = 0;
  public skippedDuplicateCount: number = 0;
  public skippedInvalidCount: number = 0;
}

/**
 * 桌面服务卡片数据快照模型
 */
export class WidgetSummaryData {
  public monthLabel: string = '';
  public monthExpenseText: string = '¥0.00';
  public todayExpenseText: string = '¥0.00';
  public budgetRemainingText: string = '未设预算';
  public budgetPercent: number = 0;
  public isOverBudget: boolean = false;
  public recordCount: number = 0;
  public updatedTime: string = '';
}
