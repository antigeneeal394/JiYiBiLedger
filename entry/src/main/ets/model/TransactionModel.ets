/**
 * 记账交易类型
 */
export enum TransactionType {
  EXPENSE = 0,   // 支出
  INCOME = 1,    // 收入
  TRANSFER = 2   // 账户转账
}

export function getTransactionTypeLabel(type: TransactionType): string {
  if (type === TransactionType.EXPENSE) {
    return '支出';
  }
  if (type === TransactionType.INCOME) {
    return '收入';
  }
  return '转账';
}

/**
 * 账单记录实体（含展示所需的分类与账户冗余字段）
 */
export class TransactionItem {
  public id: number = 0;
  public transactionType: TransactionType = TransactionType.EXPENSE;
  public amount: number = 0;
  public categoryId: number = 0;
  public accountId: number = 0;
  public toAccountId: number = 0;
  public note: string = '';
  public occurredAt: number = 0;
  public createdAt: number = 0;
  public updatedAt: number = 0;

  // 关联展示字段（由 Repository 填充）
  public categoryName: string = '未分类';
  public categoryIcon: string = 'ic_cat_bill';
  public categoryColor: string = '#64748B';
  public accountName: string = '默认账户';
  public toAccountName: string = '';

  public clone(): TransactionItem {
    const copy: TransactionItem = new TransactionItem();
    copy.id = this.id;
    copy.transactionType = this.transactionType;
    copy.amount = this.amount;
    copy.categoryId = this.categoryId;
    copy.accountId = this.accountId;
    copy.toAccountId = this.toAccountId;
    copy.note = this.note;
    copy.occurredAt = this.occurredAt;
    copy.createdAt = this.createdAt;
    copy.updatedAt = this.updatedAt;
    copy.categoryName = this.categoryName;
    copy.categoryIcon = this.categoryIcon;
    copy.categoryColor = this.categoryColor;
    copy.accountName = this.accountName;
    copy.toAccountName = this.toAccountName;
    return copy;
  }
}

/**
 * 按日聚合的账单分组
 */
export class DailyTransactionGroup {
  public dateKey: string = '';
  public dateLabel: string = '';
  public dayExpense: number = 0;
  public dayIncome: number = 0;
  public items: TransactionItem[] = [];
}

/**
 * 账单列表筛选条件
 */
export class TransactionFilter {
  public year: number = new Date().getFullYear();
  public month: number = new Date().getMonth() + 1;
  // -1 表示全部类型
  public transactionType: number = -1;
  // 0 表示全部分类
  public categoryId: number = 0;
  // 0 表示全部账户
  public accountId: number = 0;
  public keyword: string = '';
}
