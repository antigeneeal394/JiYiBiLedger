import { AccountItem, AccountType } from '../../model/AccountModel';
import { BudgetItem } from '../../model/BudgetModel';
import { CategoryItem } from '../../model/CategoryModel';
import { RecurringFrequency, RecurringRuleItem } from '../../model/RecurringModel';
import { TransactionItem, TransactionType } from '../../model/TransactionModel';
import { AppConstants } from '../constants/AppConstants';
import { FormatUtils } from './FormatUtils';

export interface BackupAccountRecord {
  id: number;
  name: string;
  accountType: number;
  balance: number;
  icon: string;
  color: string;
  includeInNetWorth: boolean;
  note: string;
  sortOrder: number;
  createdAt: number;
}

export interface BackupCategoryRecord {
  id: number;
  name: string;
  transactionType: number;
  icon: string;
  color: string;
  isPreset: boolean;
  sortOrder: number;
}

export interface BackupBudgetRecord {
  id: number;
  yearMonth: string;
  categoryId: number;
  amount: number;
  updatedAt: number;
}

export interface BackupTransactionRecord {
  id: number;
  transactionType: number;
  amount: number;
  categoryId: number;
  accountId: number;
  toAccountId: number;
  note: string;
  occurredAt: number;
  createdAt: number;
  updatedAt: number;
}

export interface BackupRecurringRecord {
  id: number;
  title: string;
  transactionType: number;
  amount: number;
  amountStep: number;
  totalCount: number;
  remainingCount: number;
  categoryId: number;
  accountId: number;
  toAccountId: number;
  note: string;
  frequency: number;
  dayOfPeriod: number;
  nextRunAt: number;
  enabled: boolean;
  createdAt: number;
}

export interface BackupSnapshot {
  appName: string;
  schemaVersion: number;
  appVersion: string;
  exportedAt: number;
  accounts: BackupAccountRecord[];
  categories: BackupCategoryRecord[];
  budgets: BackupBudgetRecord[];
  transactions: BackupTransactionRecord[];
  recurringRules: BackupRecurringRecord[];
}

/**
 * 全量 JSON 账本备份序列化与严格校验解析工具（纯 ArkTS，无系统 Kit 依赖）
 */
export class BackupUtils {
  public static readonly CURRENT_SCHEMA_VERSION: number = 3;

  public static createSnapshot(
    accounts: AccountItem[],
    categories: CategoryItem[],
    budgets: BudgetItem[],
    transactions: TransactionItem[],
    recurringRules: RecurringRuleItem[],
    exportedAt: number = Date.now()
  ): BackupSnapshot {
    const accRecords: BackupAccountRecord[] = [];
    for (let i: number = 0; i < accounts.length; i++) {
      const a: AccountItem = accounts[i];
      accRecords.push({
        id: a.id,
        name: a.name,
        accountType: a.accountType,
        balance: FormatUtils.roundCurrency(a.balance),
        icon: a.icon,
        color: a.color,
        includeInNetWorth: a.includeInNetWorth,
        note: a.note,
        sortOrder: a.sortOrder,
        createdAt: a.createdAt
      });
    }

    const catRecords: BackupCategoryRecord[] = [];
    for (let i: number = 0; i < categories.length; i++) {
      const c: CategoryItem = categories[i];
      catRecords.push({
        id: c.id,
        name: c.name,
        transactionType: c.transactionType,
        icon: c.icon,
        color: c.color,
        isPreset: c.isPreset,
        sortOrder: c.sortOrder
      });
    }

    const budgetRecords: BackupBudgetRecord[] = [];
    for (let i: number = 0; i < budgets.length; i++) {
      const b: BudgetItem = budgets[i];
      budgetRecords.push({
        id: b.id,
        yearMonth: b.yearMonth,
        categoryId: b.categoryId,
        amount: FormatUtils.roundCurrency(b.amount),
        updatedAt: b.updatedAt
      });
    }

    const txRecords: BackupTransactionRecord[] = [];
    for (let i: number = 0; i < transactions.length; i++) {
      const t: TransactionItem = transactions[i];
      txRecords.push({
        id: t.id,
        transactionType: t.transactionType,
        amount: FormatUtils.roundCurrency(t.amount),
        categoryId: t.categoryId,
        accountId: t.accountId,
        toAccountId: t.toAccountId,
        note: t.note,
        occurredAt: t.occurredAt,
        createdAt: t.createdAt,
        updatedAt: t.updatedAt
      });
    }

    const ruleRecords: BackupRecurringRecord[] = [];
    for (let i: number = 0; i < recurringRules.length; i++) {
      const r: RecurringRuleItem = recurringRules[i];
      ruleRecords.push({
        id: r.id,
        title: r.title,
        transactionType: r.transactionType,
        amount: FormatUtils.roundCurrency(r.amount),
        amountStep: FormatUtils.roundCurrency(Math.max(0, r.amountStep)),
        totalCount: Math.max(0, Math.floor(r.totalCount)),
        remainingCount: Math.max(0, Math.floor(r.remainingCount)),
        categoryId: r.categoryId,
        accountId: r.accountId,
        toAccountId: r.toAccountId,
        note: r.note,
        frequency: r.frequency,
        dayOfPeriod: r.dayOfPeriod,
        nextRunAt: r.nextRunAt,
        enabled: r.enabled,
        createdAt: r.createdAt
      });
    }

    const snapshot: BackupSnapshot = {
      appName: AppConstants.APP_NAME,
      schemaVersion: BackupUtils.CURRENT_SCHEMA_VERSION,
      appVersion: AppConstants.APP_VERSION,
      exportedAt: exportedAt,
      accounts: accRecords,
      categories: catRecords,
      budgets: budgetRecords,
      transactions: txRecords,
      recurringRules: ruleRecords
    };
    return snapshot;
  }

  public static serializeBackup(snapshot: BackupSnapshot): string {
    return JSON.stringify(snapshot, null, 2);
  }

  public static parseBackup(jsonText: string): BackupSnapshot {
    const cleaned: string = jsonText.replace(/^\uFEFF/, '').trim();
    if (cleaned.length === 0) {
      throw new Error('备份文件内容为空');
    }

    let rawObj: BackupSnapshot;
    try {
      rawObj = JSON.parse(cleaned) as BackupSnapshot;
    } catch (_err) {
      throw new Error('备份文件不是合法的 JSON 格式');
    }

    if (rawObj === null || typeof rawObj !== 'object') {
      throw new Error('备份数据结构无效');
    }
    if (!Array.isArray(rawObj.accounts) || !Array.isArray(rawObj.categories) ||
      !Array.isArray(rawObj.budgets) || !Array.isArray(rawObj.transactions)) {
      throw new Error('备份文件缺少必需的账户、分类、预算或账单数据表');
    }
    if (rawObj.accounts.length === 0 || rawObj.categories.length === 0) {
      throw new Error('备份文件中账户或分类列表为空，拒绝覆盖当前账本');
    }

    const accounts: BackupAccountRecord[] = [];
    for (let i: number = 0; i < rawObj.accounts.length; i++) {
      const a: BackupAccountRecord = rawObj.accounts[i];
      if (a === null || typeof a !== 'object' || typeof a.name !== 'string' || a.name.trim().length === 0) {
        throw new Error(`备份账户第 ${i + 1} 条数据格式错误`);
      }
      accounts.push({
        id: BackupUtils.safePositiveInt(a.id, i + 1),
        name: a.name.trim(),
        accountType: BackupUtils.safeIntRange(a.accountType, AccountType.CASH, AccountType.OTHER, AccountType.OTHER),
        balance: BackupUtils.safeFiniteNumber(a.balance, 0),
        icon: typeof a.icon === 'string' && a.icon.length > 0 ? a.icon : 'ic_acc_credit',
        color: typeof a.color === 'string' && a.color.length > 0 ? a.color : '#12B896',
        includeInNetWorth: typeof a.includeInNetWorth === 'boolean' ? a.includeInNetWorth : true,
        note: typeof a.note === 'string' ? a.note : '',
        sortOrder: BackupUtils.safeFiniteNumber(a.sortOrder, i + 1),
        createdAt: BackupUtils.safeFiniteNumber(a.createdAt, Date.now())
      });
    }

    const categories: BackupCategoryRecord[] = [];
    for (let i: number = 0; i < rawObj.categories.length; i++) {
      const c: BackupCategoryRecord = rawObj.categories[i];
      if (c === null || typeof c !== 'object' || typeof c.name !== 'string' || c.name.trim().length === 0) {
        throw new Error(`备份分类第 ${i + 1} 条数据格式错误`);
      }
      categories.push({
        id: BackupUtils.safePositiveInt(c.id, i + 1),
        name: c.name.trim(),
        transactionType: BackupUtils.safeIntRange(
          c.transactionType,
          TransactionType.EXPENSE,
          TransactionType.INCOME,
          TransactionType.EXPENSE
        ),
        icon: typeof c.icon === 'string' && c.icon.length > 0 ? c.icon : 'ic_cat_bill',
        color: typeof c.color === 'string' && c.color.length > 0 ? c.color : '#12B896',
        isPreset: typeof c.isPreset === 'boolean' ? c.isPreset : false,
        sortOrder: BackupUtils.safeFiniteNumber(c.sortOrder, i + 1)
      });
    }

    const budgets: BackupBudgetRecord[] = [];
    for (let i: number = 0; i < rawObj.budgets.length; i++) {
      const b: BackupBudgetRecord = rawObj.budgets[i];
      if (b === null || typeof b !== 'object' || typeof b.yearMonth !== 'string' || b.yearMonth.trim().length < 7) {
        continue;
      }
      const amt: number = BackupUtils.safeFiniteNumber(b.amount, 0);
      if (amt <= 0) {
        continue;
      }
      budgets.push({
        id: BackupUtils.safePositiveInt(b.id, i + 1),
        yearMonth: b.yearMonth.trim(),
        categoryId: Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(b.categoryId, 0))),
        amount: FormatUtils.roundCurrency(amt),
        updatedAt: BackupUtils.safeFiniteNumber(b.updatedAt, Date.now())
      });
    }

    const transactions: BackupTransactionRecord[] = [];
    for (let i: number = 0; i < rawObj.transactions.length; i++) {
      const t: BackupTransactionRecord = rawObj.transactions[i];
      if (t === null || typeof t !== 'object') {
        continue;
      }
      const amt: number = BackupUtils.safeFiniteNumber(t.amount, 0);
      if (amt <= 0) {
        continue;
      }
      const now: number = Date.now();
      transactions.push({
        id: BackupUtils.safePositiveInt(t.id, i + 1),
        transactionType: BackupUtils.safeIntRange(
          t.transactionType,
          TransactionType.EXPENSE,
          TransactionType.TRANSFER,
          TransactionType.EXPENSE
        ),
        amount: FormatUtils.roundCurrency(amt),
        categoryId: Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(t.categoryId, 0))),
        accountId: Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(t.accountId, 0))),
        toAccountId: Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(t.toAccountId, 0))),
        note: typeof t.note === 'string' ? t.note : '',
        occurredAt: BackupUtils.safeFiniteNumber(t.occurredAt, now),
        createdAt: BackupUtils.safeFiniteNumber(t.createdAt, now),
        updatedAt: BackupUtils.safeFiniteNumber(t.updatedAt, now)
      });
    }

    const recurringRules: BackupRecurringRecord[] = [];
    if (Array.isArray(rawObj.recurringRules)) {
      for (let i: number = 0; i < rawObj.recurringRules.length; i++) {
        const r: BackupRecurringRecord = rawObj.recurringRules[i];
        if (r === null || typeof r !== 'object' || typeof r.title !== 'string' || r.title.trim().length === 0) {
          continue;
        }
        const amt: number = BackupUtils.safeFiniteNumber(r.amount, 0);
        if (amt <= 0) {
          continue;
        }
        const parsedRem: number = Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(r.remainingCount, 0)));
        const rawTotal: number = Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(r.totalCount, 0)));
        const parsedTotal: number = parsedRem > 0 && rawTotal < parsedRem ? parsedRem : rawTotal;
        recurringRules.push({
          id: BackupUtils.safePositiveInt(r.id, i + 1),
          title: r.title.trim(),
          transactionType: BackupUtils.safeIntRange(
            r.transactionType,
            TransactionType.EXPENSE,
            TransactionType.INCOME,
            TransactionType.EXPENSE
          ),
          amount: FormatUtils.roundCurrency(amt),
          amountStep: FormatUtils.roundCurrency(Math.max(0, BackupUtils.safeFiniteNumber(r.amountStep, 0))),
          totalCount: parsedTotal,
          remainingCount: parsedRem,
          categoryId: Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(r.categoryId, 0))),
          accountId: Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(r.accountId, 0))),
          toAccountId: Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(r.toAccountId, 0))),
          note: typeof r.note === 'string' ? r.note : '',
          frequency: BackupUtils.safeIntRange(
            r.frequency,
            RecurringFrequency.DAILY,
            RecurringFrequency.MONTHLY,
            RecurringFrequency.MONTHLY
          ),
          dayOfPeriod: Math.max(0, Math.min(28, Math.floor(BackupUtils.safeFiniteNumber(r.dayOfPeriod, 1)))),
          nextRunAt: BackupUtils.safeFiniteNumber(r.nextRunAt, Date.now()),
          enabled: typeof r.enabled === 'boolean' ? r.enabled : true,
          createdAt: BackupUtils.safeFiniteNumber(r.createdAt, Date.now())
        });
      }
    }

    const result: BackupSnapshot = {
      appName: typeof rawObj.appName === 'string' ? rawObj.appName : AppConstants.APP_NAME,
      schemaVersion: BackupUtils.safeFiniteNumber(rawObj.schemaVersion, 1),
      appVersion: typeof rawObj.appVersion === 'string' ? rawObj.appVersion : '1.0.0',
      exportedAt: BackupUtils.safeFiniteNumber(rawObj.exportedAt, Date.now()),
      accounts: accounts,
      categories: categories,
      budgets: budgets,
      transactions: transactions,
      recurringRules: recurringRules
    };
    return result;
  }

  private static safeFiniteNumber(value: number, fallback: number): number {
    return typeof value === 'number' && Number.isFinite(value) ? value : fallback;
  }

  private static safePositiveInt(value: number, fallback: number): number {
    if (typeof value === 'number' && Number.isFinite(value) && value >= 1) {
      return Math.floor(value);
    }
    return fallback;
  }

  private static safeIntRange(value: number, min: number, max: number, fallback: number): number {
    if (typeof value === 'number' && Number.isFinite(value)) {
      const n: number = Math.floor(value);
      if (n >= min && n <= max) {
        return n;
      }
    }
    return fallback;
  }
}
