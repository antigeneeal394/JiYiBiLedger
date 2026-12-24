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
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_RECURRING_RULES);
    predicates
      .equalTo('enabled', 1)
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
      resultSet.close();
    }
    return list;
  }

  public async insertRule(rule: RecurringRuleItem): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const bucket: relationalStore.ValuesBucket = {
      'title': rule.title.trim(),
      'transaction_type': rule.transactionType,
      'amount': FormatUtils.roundCurrency(rule.amount),
      'amount_step': FormatUtils.roundCurrency(Math.max(0, rule.amountStep)),
      'total_count': Math.max(0, Math.floor(rule.totalCount)),
      'remaining_count': Math.max(0, Math.floor(rule.remainingCount)),
      'category_id': rule.categoryId,
      'account_id': rule.accountId,
      'to_account_id': rule.toAccountId,
      'note': rule.note.trim(),
      'frequency': rule.frequency,
      'day_of_period': rule.dayOfPeriod,
      'next_run_at': rule.nextRunAt,
      'enabled': rule.enabled ? 1 : 0,
      'created_at': rule.createdAt > 0 ? rule.createdAt : Date.now()
    };
    return await store.insert(DatabaseSchema.TABLE_RECURRING_RULES, bucket);
  }

  public async updateRule(rule: RecurringRuleItem): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_RECURRING_RULES);
    predicates.equalTo('id', rule.id);
    const bucket: relationalStore.ValuesBucket = {
      'title': rule.title.trim(),
      'transaction_type': rule.transactionType,
      'amount': FormatUtils.roundCurrency(rule.amount),
      'amount_step': FormatUtils.roundCurrency(Math.max(0, rule.amountStep)),
      'total_count': Math.max(0, Math.floor(rule.totalCount)),
      'remaining_count': Math.max(0, Math.floor(rule.remainingCount)),
      'category_id': rule.categoryId,
      'account_id': rule.accountId,
      'to_account_id': rule.toAccountId,
      'note': rule.note.trim(),
      'frequency': rule.frequency,
      'day_of_period': rule.dayOfPeriod,
      'next_run_at': rule.nextRunAt,
      'enabled': rule.enabled ? 1 : 0
    };
    return await store.update(bucket, predicates);
  }

  public async setEnabled(id: number, enabled: boolean, nextRunAt?: number): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_RECURRING_RULES);
    predicates.equalTo('id', id);
    const bucket: relationalStore.ValuesBucket = nextRunAt !== undefined
      ? {
        'enabled': enabled ? 1 : 0,
        'next_run_at': nextRunAt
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
      'next_run_at': nextRunAt,
      'amount': FormatUtils.roundCurrency(nextAmount),
      'remaining_count': Math.max(0, Math.floor(remainingCount)),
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
      'SELECT COUNT(*) AS cnt FROM recurring_rules WHERE category_id = ?',
      [categoryId]
    );
    try {
      if (resultSet.goToFirstRow()) {
        return resultSet.getLong(resultSet.getColumnIndex('cnt'));
      }
      return 0;
    } finally {
      resultSet.close();
    }
  }

  public async reassignCategory(fromCategoryId: number, toCategoryId: number): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_RECURRING_RULES);
    predicates.equalTo('category_id', fromCategoryId);
    const bucket: relationalStore.ValuesBucket = {
      'category_id': toCategoryId
    };
    return await store.update(bucket, predicates);
  }

  private parseRow(rs: relationalStore.ResultSet): RecurringRuleItem {
    const item: RecurringRuleItem = new RecurringRuleItem();
    item.id = rs.getLong(rs.getColumnIndex('id'));
    item.title = rs.getString(rs.getColumnIndex('title'));
    item.transactionType = rs.getLong(rs.getColumnIndex('transaction_type')) as TransactionType;
    item.amount = FormatUtils.roundCurrency(rs.getDouble(rs.getColumnIndex('amount')));
    const stepIdx: number = rs.getColumnIndex('amount_step');
    item.amountStep = stepIdx >= 0 ? FormatUtils.roundCurrency(Math.max(0, rs.getDouble(stepIdx))) : 0;
    const totalIdx: number = rs.getColumnIndex('total_count');
    item.totalCount = totalIdx >= 0 ? Math.max(0, rs.getLong(totalIdx)) : 0;
    const remIdx: number = rs.getColumnIndex('remaining_count');
    item.remainingCount = remIdx >= 0 ? Math.max(0, rs.getLong(remIdx)) : 0;
    item.categoryId = rs.getLong(rs.getColumnIndex('category_id'));
    item.accountId = rs.getLong(rs.getColumnIndex('account_id'));
    item.toAccountId = rs.getLong(rs.getColumnIndex('to_account_id'));
    item.note = rs.getString(rs.getColumnIndex('note'));
    item.frequency = rs.getLong(rs.getColumnIndex('frequency')) as RecurringFrequency;
    item.dayOfPeriod = rs.getLong(rs.getColumnIndex('day_of_period'));
    item.nextRunAt = rs.getLong(rs.getColumnIndex('next_run_at'));
    item.enabled = rs.getLong(rs.getColumnIndex('enabled')) === 1;
    item.createdAt = rs.getLong(rs.getColumnIndex('created_at'));
    return item;
  }
}
