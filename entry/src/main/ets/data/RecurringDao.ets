import { relationalStore } from '@kit.ArkData';
import { DatabaseSchema } from '../common/constants/DatabaseSchema';
import { FormatUtils } from '../common/utils/FormatUtils';
import { RecurringFrequency, RecurringRuleItem } from '../model/RecurringModel';
import { TransactionType } from '../model/TransactionModel';
import { RdbHelper } from './RdbHelper';

/**
 * 周期固定账单数据访问对象
 */
export class RecurringDao {
  private getStore(): relationalStore.RdbStore {
    return RdbHelper.getInstance().getStore();
  }

  public async getAllRules(): Promise<RecurringRuleItem[]> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_RECURRING_RULES);
    predicates.orderByDesc('enabled').orderByAsc('next_run_at').orderByDesc('id');

    const resultSet: relationalStore.ResultSet = await store.query(predicates);
    const list: RecurringRuleItem[] = [];
    try {
      while (resultSet.goToNextRow()) {
        list.push(this.parseRow(resultSet));
      }
    } finally {
      resultSet.close();
    }
    return list;
  }

  public async getById(id: number): Promise<RecurringRuleItem | null> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_RECURRING_RULES);
    predicates.equalTo('id', id);

    const resultSet: relationalStore.ResultSet = await store.query(predicates);
    try {
      if (resultSet.goToFirstRow()) {
        return this.parseRow(resultSet);
      }
      return null;
    } finally {
      resultSet.close();
    }
  }

  public async queryDueRules(nowMs: number): Promise<RecurringRuleItem[]> {
    if (!Number.isFinite(nowMs) || nowMs <= 0) {
      return [];
    }
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_RECURRING_RULES);
    predicates
      .equalTo('enabled', 1)
      .and()
      .greaterThan('next_run_at', 0)
      .and()
      .lessThanOrEqualTo('next_run_at', nowMs)
      .orderByAsc('next_run_at');

    const resultSet: relationalStore.ResultSet = await store.query(predicates);
    const list: RecurringRuleItem[] = [];
    try {
      while (resultSet.goToNextRow()) {
        list.push(this.parseRow(resultSet));
      }
    } finally {
      this.safeClose(resultSet);
    }
    return list;
  }

  public async insertRule(rule: RecurringRuleItem): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const bucket: relationalStore.ValuesBucket = this.buildRuleBucket(rule, true);
    return await store.insert(DatabaseSchema.TABLE_RECURRING_RULES, bucket);
  }

  public async updateRule(rule: RecurringRuleItem): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_RECURRING_RULES);
    predicates.equalTo('id', rule.id);
    const bucket: relationalStore.ValuesBucket = this.buildRuleBucket(rule, false);
    return await store.update(bucket, predicates);
  }

  public async setEnabled(id: number, enabled: boolean, nextRunAt?: number): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_RECURRING_RULES);
    predicates.equalTo('id', id);
    const hasValidNext: boolean = nextRunAt !== undefined && Number.isFinite(nextRunAt) && nextRunAt > 0;
    const bucket: relationalStore.ValuesBucket = hasValidNext
      ? {
        'enabled': enabled ? 1 : 0,
        'next_run_at': Math.floor(nextRunAt as number)
      }
      : {
        'enabled': enabled ? 1 : 0
      };
    return await store.update(bucket, predicates);
  }

  /**
   * 单次原子更新周期规则执行后的推进状态（下次执行时间、递减后下期金额、剩余期数与启停状态）
   */
  public async updateExecutionState(
    id: number,
    nextRunAt: number,
    nextAmount: number,
    remainingCount: number,
    enabled: boolean
  ): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_RECURRING_RULES);
    predicates.equalTo('id', id);
    const bucket: relationalStore.ValuesBucket = {
      'next_run_at': Number.isFinite(nextRunAt) && nextRunAt > 0 ? Math.floor(nextRunAt) : 0,
      'amount': FormatUtils.roundCurrency(Math.max(0, Number.isFinite(nextAmount) ? nextAmount : 0)),
      'remaining_count': RecurringDao.toNonNegativeInt(remainingCount),
      'enabled': enabled ? 1 : 0
    };
    return await store.update(bucket, predicates);
  }

  public async deleteRule(id: number): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_RECURRING_RULES);
    predicates.equalTo('id', id);
    return await store.delete(predicates);
  }

  public async countByCategoryId(categoryId: number): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const resultSet: relationalStore.ResultSet = await store.querySql(
      `SELECT COUNT(*) AS cnt FROM ${DatabaseSchema.TABLE_RECURRING_RULES} WHERE category_id = ?`,
      [categoryId]
    );
    try {
      if (resultSet.goToFirstRow()) {
        const cntIdx: number = resultSet.getColumnIndex('cnt');
        return cntIdx >= 0 ? resultSet.getLong(cntIdx) : resultSet.getLong(0);
      }
      return 0;
    } finally {
      this.safeClose(resultSet);
    }
  }

  public async reassignCategory(fromCategoryId: number, toCategoryId: number): Promise<number> {
    if (fromCategoryId <= 0 || toCategoryId <= 0 || fromCategoryId === toCategoryId) {
      return 0;
    }
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_RECURRING_RULES);
    predicates.equalTo('category_id', fromCategoryId);
    const bucket: relationalStore.ValuesBucket = {
      'category_id': toCategoryId
    };
    return await store.update(bucket, predicates);
  }

  private static toNonNegativeInt(v: number): number {
    return Number.isFinite(v) ? Math.max(0, Math.floor(v)) : 0;
  }

  private buildRuleBucket(rule: RecurringRuleItem, includeCreatedAt: boolean): relationalStore.ValuesBucket {
    const bucket: relationalStore.ValuesBucket = {
      'title': rule.title.trim(),
      'transaction_type': rule.transactionType,
      'amount': FormatUtils.roundCurrency(Math.max(0, Number.isFinite(rule.amount) ? rule.amount : 0)),
      'amount_step': FormatUtils.roundCurrency(Math.max(0, Number.isFinite(rule.amountStep) ? rule.amountStep : 0)),
      'total_count': RecurringDao.toNonNegativeInt(rule.totalCount),
      'remaining_count': RecurringDao.toNonNegativeInt(rule.remainingCount),
      'category_id': rule.categoryId,
      'account_id': rule.accountId,
      'to_account_id': rule.toAccountId,
      'note': rule.note.trim(),
      'frequency': rule.frequency,
      'day_of_period': RecurringDao.toNonNegativeInt(rule.dayOfPeriod),
      'next_run_at': Number.isFinite(rule.nextRunAt) && rule.nextRunAt > 0 ? Math.floor(rule.nextRunAt) : 0,
      'enabled': rule.enabled ? 1 : 0
    };
    if (includeCreatedAt) {
      bucket['created_at'] = rule.createdAt > 0 ? rule.createdAt : Date.now();
    }
    return bucket;
  }

  private safeClose(rs: relationalStore.ResultSet): void {
    try {
      rs.close();
    } catch (_err) {
      // 忽略关闭异常，防止掩盖主异常
    }
  }

  private parseRow(rs: relationalStore.ResultSet): RecurringRuleItem {
    const item: RecurringRuleItem = new RecurringRuleItem();
    const idIdx: number = rs.getColumnIndex('id');
    const titleIdx: number = rs.getColumnIndex('title');
    const typeIdx: number = rs.getColumnIndex('transaction_type');
    const amtIdx: number = rs.getColumnIndex('amount');
    const stepIdx: number = rs.getColumnIndex('amount_step');
    const totalIdx: number = rs.getColumnIndex('total_count');
    const remIdx: number = rs.getColumnIndex('remaining_count');
    const catIdx: number = rs.getColumnIndex('category_id');
    const accIdx: number = rs.getColumnIndex('account_id');
    const toAccIdx: number = rs.getColumnIndex('to_account_id');
    const noteIdx: number = rs.getColumnIndex('note');
    const freqIdx: number = rs.getColumnIndex('frequency');
    const dayIdx: number = rs.getColumnIndex('day_of_period');
    const nextIdx: number = rs.getColumnIndex('next_run_at');
    const enIdx: number = rs.getColumnIndex('enabled');
    const crIdx: number = rs.getColumnIndex('created_at');

    item.id = idIdx >= 0 ? rs.getLong(idIdx) : 0;
    item.title = titleIdx >= 0 ? rs.getString(titleIdx) : '';
    const rawType: number = typeIdx >= 0 ? rs.getLong(typeIdx) : TransactionType.EXPENSE;
    item.transactionType = rawType === TransactionType.INCOME
      ? TransactionType.INCOME
      : (rawType === TransactionType.TRANSFER ? TransactionType.TRANSFER : TransactionType.EXPENSE);
    item.amount = amtIdx >= 0 ? FormatUtils.roundCurrency(rs.getDouble(amtIdx)) : 0;
    item.amountStep = stepIdx >= 0 ? FormatUtils.roundCurrency(Math.max(0, rs.getDouble(stepIdx))) : 0;
    item.totalCount = totalIdx >= 0 ? Math.max(0, rs.getLong(totalIdx)) : 0;
    item.remainingCount = remIdx >= 0 ? Math.max(0, rs.getLong(remIdx)) : 0;
    item.categoryId = catIdx >= 0 ? rs.getLong(catIdx) : 0;
    item.accountId = accIdx >= 0 ? rs.getLong(accIdx) : 0;
    item.toAccountId = toAccIdx >= 0 ? rs.getLong(toAccIdx) : 0;
    item.note = noteIdx >= 0 ? rs.getString(noteIdx) : '';
    const rawFreq: number = freqIdx >= 0 ? rs.getLong(freqIdx) : RecurringFrequency.MONTHLY;
    item.frequency = rawFreq === RecurringFrequency.DAILY
      ? RecurringFrequency.DAILY
      : (rawFreq === RecurringFrequency.WEEKLY ? RecurringFrequency.WEEKLY : RecurringFrequency.MONTHLY);
    item.dayOfPeriod = dayIdx >= 0 ? rs.getLong(dayIdx) : 1;
    item.nextRunAt = nextIdx >= 0 ? rs.getLong(nextIdx) : 0;
    item.enabled = enIdx >= 0 && rs.getLong(enIdx) === 1;
    item.createdAt = crIdx >= 0 ? rs.getLong(crIdx) : 0;
    return item;
  }
}
