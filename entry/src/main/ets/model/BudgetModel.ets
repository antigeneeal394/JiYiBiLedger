/**
 * 月度预算记录（categoryId = 0 代表当月总预算，> 0 代表分类预算）
 */
export class BudgetItem {
  public id: number = 0;
  public yearMonth: string = '';
  public categoryId: number = 0;
  public amount: number = 0;
  public updatedAt: number = 0;
}

/**
 * 预算执行进度视图模型
 */
export class BudgetProgress {
  public yearMonth: string = '';
  public categoryId: number = 0;
  public categoryName: string = '月度总预算';
  public categoryIcon: string = 'ic_ui_budget';
  public categoryColor: string = '#12B896';
  public budgetAmount: number = 0;
  public spentAmount: number = 0;
  public remainingAmount: number = 0;
  public usageRatio: number = 0;
  public dailyAllowance: number = 0;
  public isOverBudget: boolean = false;
  public isWarning: boolean = false;
}
