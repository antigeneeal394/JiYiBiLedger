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
        balance: FormatUtils.roundCurrency(BackupUtils.safeFiniteNumber(a.balance, 0)),
        icon: a.icon,
        color: a.color,
        includeInNetWorth: a.includeInNetWorth,
        note: a.note,
        sortOrder: BackupUtils.safeFiniteNumber(a.sortOrder, i + 1),
        createdAt: BackupUtils.safeFiniteNumber(a.createdAt, exportedAt)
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
        sortOrder: BackupUtils.safeFiniteNumber(c.sortOrder, i + 1)
      });
    }

    const budgetRecords: BackupBudgetRecord[] = [];
    for (let i: number = 0; i < budgets.length; i++) {
      const b: BudgetItem = budgets[i];
      budgetRecords.push({
        id: b.id,
        yearMonth: b.yearMonth,
        categoryId: b.categoryId,
        amount: FormatUtils.roundCurrency(BackupUtils.safeFiniteNumber(b.amount, 0)),
        updatedAt: BackupUtils.safeFiniteNumber(b.updatedAt, exportedAt)
      });
    }

    const txRecords: BackupTransactionRecord[] = [];
    for (let i: number = 0; i < transactions.length; i++) {
      const t: TransactionItem = transactions[i];
      txRecords.push({
        id: t.id,
        transactionType: t.transactionType,
        amount: FormatUtils.roundCurrency(BackupUtils.safeFiniteNumber(t.amount, 0)),
        categoryId: t.categoryId,
        accountId: t.accountId,
        toAccountId: t.toAccountId,
        note: t.note,
        occurredAt: BackupUtils.safeFiniteNumber(t.occurredAt, exportedAt),
        createdAt: BackupUtils.safeFiniteNumber(t.createdAt, exportedAt),
        updatedAt: BackupUtils.safeFiniteNumber(t.updatedAt, exportedAt)
      });
    }

    const ruleRecords: BackupRecurringRecord[] = [];
    for (let i: number = 0; i < recurringRules.length; i++) {
      const r: RecurringRuleItem = recurringRules[i];
      ruleRecords.push({
        id: r.id,
        title: r.title,
        transactionType: r.transactionType,
        amount: FormatUtils.roundCurrency(BackupUtils.safeFiniteNumber(r.amount, 0)),
        amountStep: FormatUtils.roundCurrency(Math.max(0, BackupUtils.safeFiniteNumber(r.amountStep, 0))),
        totalCount: Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(r.totalCount, 0))),
        remainingCount: Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(r.remainingCount, 0))),
        categoryId: r.categoryId,
        accountId: r.accountId,
        toAccountId: r.toAccountId,
        note: r.note,
        frequency: r.frequency,
        dayOfPeriod: r.dayOfPeriod,
        nextRunAt: BackupUtils.safeFiniteNumber(r.nextRunAt, exportedAt),
        enabled: r.enabled,
        createdAt: BackupUtils.safeFiniteNumber(r.createdAt, exportedAt)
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
    const rawSchemaVer: number = BackupUtils.safeFiniteNumber(rawObj.schemaVersion, 1);
    if (rawSchemaVer > BackupUtils.CURRENT_SCHEMA_VERSION) {
      throw new Error(`备份版本过新（v${rawSchemaVer}），请先升级应用后再恢复`);
    }
    if (!Array.isArray(rawObj.accounts) || !Array.isArray(rawObj.categories) ||
      !Array.isArray(rawObj.budgets) || !Array.isArray(rawObj.transactions)) {
      throw new Error('备份文件缺少必需的账户、分类、预算或账单数据表');
    }
    if (rawObj.accounts.length === 0 || rawObj.categories.length === 0) {
      throw new Error('备份文件中账户或分类列表为空，拒绝覆盖当前账本');
    }

    const accountIds: Set<number> = new Set<number>();
    const accounts: BackupAccountRecord[] = [];
    for (let i: number = 0; i < rawObj.accounts.length; i++) {
      const a: BackupAccountRecord = rawObj.accounts[i];
      if (a === null || typeof a !== 'object' || typeof a.name !== 'string' || a.name.trim().length === 0) {
        throw new Error(`备份账户第 ${i + 1} 条数据格式错误`);
      }
      const id: number = BackupUtils.safePositiveInt(a.id, i + 1);
      if (accountIds.has(id)) {
        throw new Error(`备份账户存在重复 ID：${id}`);
      }
      accountIds.add(id);
      const rawBal: number = BackupUtils.safeBoundedAmount(a.balance, 0, true);
      accounts.push({
        id: id,
        name: BackupUtils.cleanText(a.name, 40),
        accountType: BackupUtils.safeIntRange(a.accountType, AccountType.CASH, AccountType.OTHER, AccountType.OTHER),
        balance: FormatUtils.roundCurrency(rawBal),
        icon: typeof a.icon === 'string' && a.icon.trim().length > 0 ? a.icon.trim() : 'ic_acc_wallet',
        color: typeof a.color === 'string' && /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(a.color.trim())
          ? a.color.trim()
          : '#12B896',
        includeInNetWorth: typeof a.includeInNetWorth === 'boolean' ? a.includeInNetWorth : true,
        note: typeof a.note === 'string' ? BackupUtils.cleanText(a.note, 200) : '',
        sortOrder: BackupUtils.safeFiniteNumber(a.sortOrder, i + 1),
        createdAt: BackupUtils.safeFiniteNumber(a.createdAt, Date.now())
      });
    }

    const categoryIds: Set<number> = new Set<number>();
    const categories: BackupCategoryRecord[] = [];
    for (let i: number = 0; i < rawObj.categories.length; i++) {
      const c: BackupCategoryRecord = rawObj.categories[i];
      if (c === null || typeof c !== 'object' || typeof c.name !== 'string' || c.name.trim().length === 0) {
        throw new Error(`备份分类第 ${i + 1} 条数据格式错误`);
      }
      const id: number = BackupUtils.safePositiveInt(c.id, i + 1);
      if (categoryIds.has(id)) {
        throw new Error(`备份分类存在重复 ID：${id}`);
      }
      categoryIds.add(id);
      categories.push({
        id: id,
        name: BackupUtils.cleanText(c.name, 40),
        transactionType: BackupUtils.safeIntRange(
          c.transactionType,
          TransactionType.EXPENSE,
          TransactionType.INCOME,
          TransactionType.EXPENSE
        ),
        icon: typeof c.icon === 'string' && c.icon.trim().length > 0 ? c.icon.trim() : 'ic_cat_bill',
        color: typeof c.color === 'string' && /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(c.color.trim())
          ? c.color.trim()
          : '#12B896',
        isPreset: typeof c.isPreset === 'boolean' ? c.isPreset : false,
        sortOrder: BackupUtils.safeFiniteNumber(c.sortOrder, i + 1)
      });
    }

    const budgetIds: Set<number> = new Set<number>();
    const budgetKeys: Set<string> = new Set<string>();
    const budgets: BackupBudgetRecord[] = [];
    for (let i: number = 0; i < rawObj.budgets.length; i++) {
      const b: BackupBudgetRecord = rawObj.budgets[i];
      if (b === null || typeof b !== 'object' || Array.isArray(b) || typeof b.yearMonth !== 'string') {
        continue;
      }
      const ym: string = b.yearMonth.trim();
      if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(ym)) {
        continue;
      }
      const catId: number = Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(b.categoryId, 0)));
      if (catId > 0 && !categoryIds.has(catId)) {
        continue;
      }
      const amt: number = BackupUtils.safeBoundedAmount(b.amount, -1, false);
      // 总预算支持显式 0，分类预算仅保留 > 0
      if (amt < 0 || (catId > 0 && amt === 0)) {
        continue;
      }
      const uniqueKey: string = `${ym}|${catId}`;
      if (budgetKeys.has(uniqueKey)) {
        throw new Error(`备份预算存在重复记录：${ym} (分类 ${catId})`);
      }
      const id: number = BackupUtils.safePositiveInt(b.id, i + 1);
      if (budgetIds.has(id)) {
        throw new Error(`备份预算存在重复 ID：${id}`);
      }
      budgetIds.add(id);
      budgetKeys.add(uniqueKey);
      budgets.push({
        id: id,
        yearMonth: ym,
        categoryId: catId,
        amount: FormatUtils.roundCurrency(amt),
        updatedAt: BackupUtils.safeTimestamp(b.updatedAt, Date.now())
      });
    }

    const txIds: Set<number> = new Set<number>();
    const transactions: BackupTransactionRecord[] = [];
    for (let i: number = 0; i < rawObj.transactions.length; i++) {
      const t: BackupTransactionRecord = rawObj.transactions[i];
      if (t === null || typeof t !== 'object' || Array.isArray(t)) {
        continue;
      }
      const amt: number = FormatUtils.roundCurrency(BackupUtils.safeBoundedAmount(t.amount, 0, false));
      if (amt <= 0) {
        continue;
      }
      const txType: number = BackupUtils.safeIntRange(
        t.transactionType,
        TransactionType.EXPENSE,
        TransactionType.TRANSFER,
        TransactionType.EXPENSE
      );
      const accId: number = Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(t.accountId, 0)));
      const toAccId: number = Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(t.toAccountId, 0)));
      if (!accountIds.has(accId)) {
        continue;
      }
      if (txType === TransactionType.TRANSFER && (!accountIds.has(toAccId) || toAccId === accId)) {
        continue;
      }
      const rawCatId: number = txType === TransactionType.TRANSFER
        ? 0
        : Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(t.categoryId, 0)));
      const safeCatId: number = rawCatId > 0 && categoryIds.has(rawCatId) ? rawCatId : 0;
      const id: number = BackupUtils.safePositiveInt(t.id, i + 1);
      if (txIds.has(id)) {
        throw new Error(`备份账单存在重复 ID：${id}`);
      }
      txIds.add(id);
      const now: number = Date.now();
      transactions.push({
        id: id,
        transactionType: txType,
        amount: amt,
        categoryId: safeCatId,
        accountId: accId,
        toAccountId: txType === TransactionType.TRANSFER ? toAccId : 0,
        note: typeof t.note === 'string' ? BackupUtils.cleanText(t.note, 200) : '',
        occurredAt: BackupUtils.safeTimestamp(t.occurredAt, now),
        createdAt: BackupUtils.safeTimestamp(t.createdAt, now),
        updatedAt: BackupUtils.safeTimestamp(t.updatedAt, now)
      });
    }

    const ruleIds: Set<number> = new Set<number>();
    const recurringRules: BackupRecurringRecord[] = [];
    if (Array.isArray(rawObj.recurringRules)) {
      for (let i: number = 0; i < rawObj.recurringRules.length; i++) {
        const r: BackupRecurringRecord = rawObj.recurringRules[i];
        if (r === null || typeof r !== 'object' || Array.isArray(r) || typeof r.title !== 'string' || r.title.trim().length === 0) {
          continue;
        }
        const amt: number = FormatUtils.roundCurrency(BackupUtils.safeBoundedAmount(r.amount, 0, false));
        if (amt <= 0) {
          continue;
        }
        const rType: number = BackupUtils.safeIntRange(
          r.transactionType,
          TransactionType.EXPENSE,
          TransactionType.TRANSFER,
          TransactionType.EXPENSE
        );
        const accId: number = Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(r.accountId, 0)));
        const toAccId: number = Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(r.toAccountId, 0)));
        if (!accountIds.has(accId)) {
          continue;
        }
        if (rType === TransactionType.TRANSFER && (!accountIds.has(toAccId) || toAccId === accId)) {
          continue;
        }
        const rawRuleCatId: number = rType === TransactionType.TRANSFER
          ? 0
          : Math.max(0, Math.floor(BackupUtils.safeFiniteNumber(r.categoryId, 0)));
        if (rType !== TransactionType.TRANSFER && rawRuleCatId > 0 && !categoryIds.has(rawRuleCatId)) {
          continue;
        }
        const id: number = BackupUtils.safePositiveInt(r.id, i + 1);
        if (ruleIds.has(id)) {
          throw new Error(`备份周期账单存在重复 ID：${id}`);
        }
        ruleIds.add(id);
        const freq: number = BackupUtils.safeIntRange(
          r.frequency,
          RecurringFrequency.DAILY,
          RecurringFrequency.MONTHLY,
          RecurringFrequency.MONTHLY
        );
        const safeDay: number = freq === RecurringFrequency.DAILY
          ? 0
          : (freq === RecurringFrequency.WEEKLY
            ? BackupUtils.safeIntRange(r.dayOfPeriod, 0, 6, 1)
            : BackupUtils.safeIntRange(r.dayOfPeriod, 1, 28, 1));
        const parsedRem: number = Math.max(0, Math.min(600, Math.floor(BackupUtils.safeFiniteNumber(r.remainingCount, 0))));
        const rawTotal: number = Math.max(0, Math.min(600, Math.floor(BackupUtils.safeFiniteNumber(r.totalCount, 0))));
        const parsedTotal: number = parsedRem > 0 && rawTotal < parsedRem ? parsedRem : rawTotal;
        const isPaidOff: boolean = parsedTotal > 0 && parsedRem === 0;
        recurringRules.push({
          id: id,
          title: BackupUtils.cleanText(r.title, 60),
          transactionType: rType,
          amount: amt,
          amountStep: FormatUtils.roundCurrency(Math.max(0, BackupUtils.safeBoundedAmount(r.amountStep, 0, false))),
          totalCount: parsedTotal,
          remainingCount: parsedRem,
          categoryId: rawRuleCatId,
          accountId: accId,
          toAccountId: rType === TransactionType.TRANSFER ? toAccId : 0,
          note: typeof r.note === 'string' ? BackupUtils.cleanText(r.note, 200) : '',
          frequency: freq,
          dayOfPeriod: safeDay,
          nextRunAt: BackupUtils.safeTimestamp(r.nextRunAt, Date.now()),
          enabled: isPaidOff ? false : (typeof r.enabled === 'boolean' ? r.enabled : true),
          createdAt: BackupUtils.safeTimestamp(r.createdAt, Date.now())
        });
      }
    }

    const result: BackupSnapshot = {
      appName: typeof rawObj.appName === 'string' ? BackupUtils.cleanText(rawObj.appName, 40) : AppConstants.APP_NAME,
      schemaVersion: rawSchemaVer,
      appVersion: typeof rawObj.appVersion === 'string' ? BackupUtils.cleanText(rawObj.appVersion, 24) : '1.0.0',
      exportedAt: BackupUtils.safeTimestamp(rawObj.exportedAt, Date.now()),
      accounts: accounts,
      categories: categories,
      budgets: budgets,
      transactions: transactions,
      recurringRules: recurringRules
    };
    return result;
  }

  private static cleanText(raw: string, maxLen: number): string {
    const cleaned: string = raw.replace(/[\u0000-\u001F\u007F]/g, '').trim();
    return Array.from(cleaned).slice(0, maxLen).join('');
  }

  private static safeBoundedAmount(value: number, fallback: number, allowNegative: boolean): number {
    if (typeof value !== 'number' || !Number.isFinite(value)) {
      return fallback;
    }
    if (Math.abs(value) > 1e12) {
      return fallback;
    }
    if (!allowNegative && value < 0) {
      return fallback;
    }
    return value;
  }

  private static safeFiniteNumber(value: number, fallback: number): number {
    return typeof value === 'number' && Number.isFinite(value) ? value : fallback;
  }

  private static safeTimestamp(value: number, fallback: number): number {
    if (typeof value === 'number' && Number.isFinite(value) && Math.abs(value) <= 8640000000000000) {
      return Math.floor(value);
    }
    return fallback;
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
