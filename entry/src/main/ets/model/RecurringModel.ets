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
  public categoryIcon: string = 'ic_ui_recurring';
  public categoryColor: string = '#12B896';
  public accountName: string = '默认账户';
  public toAccountName: string = '';

  public clone(): RecurringRuleItem {
    const copy: RecurringRuleItem = new RecurringRuleItem();
    copy.id = this.id;
    copy.title = this.title;
    copy.transactionType = this.transactionType;
    copy.amount = this.amount;
    copy.categoryId = this.categoryId;
    copy.accountId = this.accountId;
    copy.toAccountId = this.toAccountId;
    copy.note = this.note;
    copy.frequency = this.frequency;
    copy.dayOfPeriod = this.dayOfPeriod;
    copy.nextRunAt = this.nextRunAt;
    copy.enabled = this.enabled;
    copy.createdAt = this.createdAt;
    copy.categoryName = this.categoryName;
    copy.categoryIcon = this.categoryIcon;
    copy.categoryColor = this.categoryColor;
    copy.accountName = this.accountName;
    copy.toAccountName = this.toAccountName;
    return copy;
  }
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
 * 桌面服务卡片全量数据快照模型（统一供月度预算、快捷记账、资产总览、统计排行 4 类卡片消费）
 */
export class WidgetSummaryData {
  public monthLabel: string = '';
  public monthExpenseText: string = '¥0.00';
  public monthIncomeText: string = '¥0.00';
  public monthBalanceText: string = '¥0.00';
  public todayExpenseText: string = '¥0.00';
  public budgetRemainingText: string = '未设预算';
  public budgetPercent: number = 0;
  public isOverBudget: boolean = false;
  public recordCount: number = 0;
  public updatedTime: string = '';

  // 资产卡片字段
  public netWorthText: string = '¥0.00';
  public totalAssetsText: string = '¥0.00';
  public totalLiabilitiesText: string = '¥0.00';
  public accountCount: number = 0;
  public acc1Name: string = '';
  public acc1Icon: string = 'ic_acc_credit';
  public acc1Balance: string = '';
  public acc2Name: string = '';
  public acc2Icon: string = 'ic_acc_credit';
  public acc2Balance: string = '';
  public acc3Name: string = '';
  public acc3Icon: string = 'ic_acc_credit';
  public acc3Balance: string = '';

  // 统计 Top 3 消费分类卡片字段
  public top1Name: string = '';
  public top1Icon: string = 'ic_cat_food';
  public top1Color: string = '#12B896';
  public top1Amount: string = '';
  public top1Percent: number = 0;
  public top2Name: string = '';
  public top2Icon: string = 'ic_cat_transport';
  public top2Color: string = '#3B9EFF';
  public top2Amount: string = '';
  public top2Percent: number = 0;
  public top3Name: string = '';
  public top3Icon: string = 'ic_cat_shopping';
  public top3Color: string = '#F45B84';
  public top3Amount: string = '';
  public top3Percent: number = 0;

  // 日历卡片字段（4x4 整月日历网格 + 2x4 本周日历条）
  public calMonthTitle: string = '';
  public calActiveDays: number = 0;
  public calCells: string[] = [];
  public calWeekCells: string[] = [];

  // 动态主题配色同步字段（随用户主题与系统时间/深浅色联动）
  public themePrimary: string = '#12B896';
  public themePrimarySoft: string = '#E4FAF4';
  public themeGradStart: string = '#10B290';
  public themeGradMid: string = '#1AC4A4';
  public themeGradEnd: string = '#32D4C6';
  public themeTimeSlotLabel: string = '';
}
