import { relationalStore } from '@kit.ArkData';
import { DatabaseSchema } from '../common/constants/DatabaseSchema';
import { FormatUtils } from '../common/utils/FormatUtils';
import { TransactionItem, TransactionType } from '../model/TransactionModel';
import { AccountDao } from './AccountDao';
import { RdbHelper } from './RdbHelper';

/**
 * 账单交易数据访问对象（所有写操作均在同一 SQLite 事务内同步更新账户余额）
 */
export class TransactionDao {
  private accountDao: AccountDao = new AccountDao();

  private getStore(): relationalStore.RdbStore {
    return RdbHelper.getInstance().getStore();
  }

  public async getById(id: number): Promise<TransactionItem | null> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_TRANSACTIONS);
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

  public async queryByRange(startMs: number, endMs: number): Promise<TransactionItem[]> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_TRANSACTIONS);
    predicates
      .greaterThanOrEqualTo('occurred_at', startMs)
      .and()
      .lessThan('occurred_at', endMs)
      .orderByDesc('occurred_at')
      .orderByDesc('id');

    const resultSet: relationalStore.ResultSet = await store.query(predicates);
    const list: TransactionItem[] = [];
    try {
      while (resultSet.goToNextRow()) {
        list.push(this.parseRow(resultSet));
      }
    } finally {
      resultSet.close();
    }
    return list;
  }

  public async getAllTransactions(): Promise<TransactionItem[]> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_TRANSACTIONS);
    predicates.orderByDesc('occurred_at').orderByDesc('id');

    const resultSet: relationalStore.ResultSet = await store.query(predicates);
    const list: TransactionItem[] = [];
    try {
      while (resultSet.goToNextRow()) {
        list.push(this.parseRow(resultSet));
      }
    } finally {
      resultSet.close();
    }
    return list;
  }

  /**
   * 按单个账户（含转出或转入）查询关联流水，避免全表扫描加载无关账单
   */
  public async queryByAccountId(accountId: number): Promise<TransactionItem[]> {
    if (accountId <= 0) {
      return [];
    }
    const store: relationalStore.RdbStore = this.getStore();
    const resultSet: relationalStore.ResultSet = await store.querySql(
      `SELECT * FROM ${DatabaseSchema.TABLE_TRANSACTIONS} ` +
      `WHERE account_id = ? OR to_account_id = ? ORDER BY occurred_at DESC, id DESC`,
      [accountId, accountId]
    );
    const list: TransactionItem[] = [];
    try {
      while (resultSet.goToNextRow()) {
        list.push(this.parseRow(resultSet));
      }
    } finally {
      resultSet.close();
    }
    return list;
  }

  /**
   * 仅读取全部账单的时间戳列，供总览页高速统计笔数与记账天数
   */
  public async queryAllOccurredTimestamps(): Promise<number[]> {
    const store: relationalStore.RdbStore = this.getStore();
    const resultSet: relationalStore.ResultSet = await store.querySql(
      `SELECT occurred_at FROM ${DatabaseSchema.TABLE_TRANSACTIONS}`
    );
    const timestamps: number[] = [];
    try {
      while (resultSet.goToNextRow()) {
        timestamps.push(resultSet.getLong(0));
      }
    } finally {
      resultSet.close();
    }
    return timestamps;
  }

  public async queryRecent(limit: number): Promise<TransactionItem[]> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_TRANSACTIONS);
    predicates.orderByDesc('occurred_at').orderByDesc('id').limitAs(limit);

    const resultSet: relationalStore.ResultSet = await store.query(predicates);
    const list: TransactionItem[] = [];
    try {
      while (resultSet.goToNextRow()) {
        list.push(this.parseRow(resultSet));
      }
    } finally {
      resultSet.close();
    }
    return list;
  }

  /**
   * 按指定分类（或转账 categoryId === 0）查询历史填写过的去重备注，不受总账单笔数截断
   */
  public async queryNotesByCategory(categoryId: number, limit: number = 8): Promise<string[]> {
    const store: relationalStore.RdbStore = this.getStore();
    const sql: string = categoryId > 0
      ? `SELECT note FROM ${DatabaseSchema.TABLE_TRANSACTIONS} ` +
        `WHERE category_id = ? AND TRIM(note) != '' ORDER BY occurred_at DESC, id DESC`
      : `SELECT note FROM ${DatabaseSchema.TABLE_TRANSACTIONS} ` +
        `WHERE transaction_type = ? AND TRIM(note) != '' ORDER BY occurred_at DESC, id DESC`;
    const arg: number = categoryId > 0 ? categoryId : TransactionType.TRANSFER;
    const resultSet: relationalStore.ResultSet = await store.querySql(sql, [arg]);
    const notes: string[] = [];
    const seen: Set<string> = new Set<string>();
    try {
      while (notes.length < limit && resultSet.goToNextRow()) {
        const raw: string = resultSet.getString(0);
        const trimmed: string = raw.trim();
        if (trimmed.length > 0 && !seen.has(trimmed)) {
          seen.add(trimmed);
          notes.push(trimmed);
        }
      }
    } finally {
      resultSet.close();
    }
    return notes;
  }

  /**
   * 单次轻量 SQL 聚合全历史各分类（含转账 key=0）填写过的历史去重备注映射，切换分类 0ms 瞬时读取
   */
  public async queryCategoryNotesMap(perCategoryLimit: number = 8): Promise<Map<number, string[]>> {
    const store: relationalStore.RdbStore = this.getStore();
    const sql: string =
      `SELECT category_id, transaction_type, note FROM ${DatabaseSchema.TABLE_TRANSACTIONS} ` +
      `WHERE TRIM(note) != '' ORDER BY occurred_at DESC, id DESC`;
    const resultSet: relationalStore.ResultSet = await store.querySql(sql);
    const noteMap: Map<number, string[]> = new Map<number, string[]>();
    const seenMap: Map<number, Set<string>> = new Map<number, Set<string>>();
    try {
      while (resultSet.goToNextRow()) {
        const catId: number = resultSet.getLong(0);
        const txType: number = resultSet.getLong(1);
        const trimmed: string = resultSet.getString(2).trim();
        if (trimmed.length === 0) {
          continue;
        }
        const key: number = txType === TransactionType.TRANSFER ? 0 : catId;
        if (txType !== TransactionType.TRANSFER && key <= 0) {
          continue;
        }
        let list: string[] | undefined = noteMap.get(key);
        let seen: Set<string> | undefined = seenMap.get(key);
        if (list === undefined || seen === undefined) {
          list = [];
          seen = new Set<string>();
          noteMap.set(key, list);
          seenMap.set(key, seen);
        }
        if (list.length < perCategoryLimit && !seen.has(trimmed)) {
          seen.add(trimmed);
          list.push(trimmed);
        }
      }
    } finally {
      resultSet.close();
    }
    return noteMap;
  }

  /**
   * 原子插入账单并联动调整对应账户余额
   */
  public async insertWithBalanceSync(tx: TransactionItem): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const now: number = Date.now();
    const roundedAmount: number = FormatUtils.roundCurrency(tx.amount);

    store.beginTransaction();
    try {
      const bucket: relationalStore.ValuesBucket = {
        'transaction_type': tx.transactionType,
        'amount': roundedAmount,
        'category_id': tx.categoryId,
        'account_id': tx.accountId,
        'to_account_id': tx.toAccountId,
        'note': tx.note.trim(),
        'occurred_at': tx.occurredAt > 0 ? tx.occurredAt : now,
        'created_at': tx.createdAt > 0 ? tx.createdAt : now,
        'updated_at': now
      };
      const rowId: number = await store.insert(DatabaseSchema.TABLE_TRANSACTIONS, bucket);
      await this.applyBalanceEffect(tx.transactionType, roundedAmount, tx.accountId, tx.toAccountId, 1);
      store.commit();
      return rowId;
    } catch (err) {
      store.rollBack();
      throw new Error(err instanceof Error ? err.message : '保存账单失败');
    }
  }

  /**
   * 原子更新账单：先回滚旧账单余额影响，再应用新账单余额影响
   */
  public async updateWithBalanceSync(tx: TransactionItem): Promise<void> {
    const store: relationalStore.RdbStore = this.getStore();
    const oldTx: TransactionItem | null = await this.getById(tx.id);
    if (oldTx === null) {
      throw new Error('待更新的账单不存在');
    }

    const now: number = Date.now();
    const roundedAmount: number = FormatUtils.roundCurrency(tx.amount);

    store.beginTransaction();
    try {
      // 撤销旧账单对账户余额的影响
      await this.applyBalanceEffect(oldTx.transactionType, oldTx.amount, oldTx.accountId, oldTx.toAccountId, -1);

      const predicates: relationalStore.RdbPredicates =
        new relationalStore.RdbPredicates(DatabaseSchema.TABLE_TRANSACTIONS);
      predicates.equalTo('id', tx.id);

      const bucket: relationalStore.ValuesBucket = {
        'transaction_type': tx.transactionType,
        'amount': roundedAmount,
        'category_id': tx.categoryId,
        'account_id': tx.accountId,
        'to_account_id': tx.toAccountId,
        'note': tx.note.trim(),
        'occurred_at': tx.occurredAt > 0 ? tx.occurredAt : oldTx.occurredAt,
        'updated_at': now
      };
      await store.update(bucket, predicates);

      // 应用新账单对账户余额的影响
      await this.applyBalanceEffect(tx.transactionType, roundedAmount, tx.accountId, tx.toAccountId, 1);
      store.commit();
    } catch (err) {
      store.rollBack();
      throw new Error(err instanceof Error ? err.message : '更新账单失败');
    }
  }

  /**
   * 原子删除账单并回滚账户余额
   */
  public async deleteWithBalanceSync(id: number): Promise<void> {
    const store: relationalStore.RdbStore = this.getStore();
    const existing: TransactionItem | null = await this.getById(id);
    if (existing === null) {
      return;
    }

    store.beginTransaction();
    try {
      await this.applyBalanceEffect(
        existing.transactionType,
        existing.amount,
        existing.accountId,
        existing.toAccountId,
        -1
      );
      const predicates: relationalStore.RdbPredicates =
        new relationalStore.RdbPredicates(DatabaseSchema.TABLE_TRANSACTIONS);
      predicates.equalTo('id', id);
      await store.delete(predicates);
      store.commit();
    } catch (err) {
      store.rollBack();
      throw new Error(err instanceof Error ? err.message : '删除账单失败');
    }
  }

  /**
   * 清空全部账单（先按账户聚合净回滚差额再单次更新，避免 N 次 SQL 往返与逐笔舍入误差）
   */
  public async clearAllWithBalanceRollback(): Promise<void> {
    const store: relationalStore.RdbStore = this.getStore();
    const allTx: TransactionItem[] = await this.getAllTransactions();
    const deltaByAccount: Map<number, number> = new Map<number, number>();

    for (let i: number = 0; i < allTx.length; i++) {
      const tx: TransactionItem = allTx[i];
      if (tx.transactionType === TransactionType.EXPENSE) {
        if (tx.accountId > 0) {
          deltaByAccount.set(tx.accountId, FormatUtils.roundCurrency((deltaByAccount.get(tx.accountId) ?? 0) + tx.amount));
        }
      } else if (tx.transactionType === TransactionType.INCOME) {
        if (tx.accountId > 0) {
          deltaByAccount.set(tx.accountId, FormatUtils.roundCurrency((deltaByAccount.get(tx.accountId) ?? 0) - tx.amount));
        }
      } else if (tx.transactionType === TransactionType.TRANSFER) {
        if (tx.accountId > 0) {
          deltaByAccount.set(tx.accountId, FormatUtils.roundCurrency((deltaByAccount.get(tx.accountId) ?? 0) + tx.amount));
        }
        if (tx.toAccountId > 0) {
          deltaByAccount.set(tx.toAccountId, FormatUtils.roundCurrency((deltaByAccount.get(tx.toAccountId) ?? 0) - tx.amount));
        }
      }
    }

    const accountIds: number[] = Array.from(deltaByAccount.keys());
    store.beginTransaction();
    try {
      for (let i: number = 0; i < accountIds.length; i++) {
        const accId: number = accountIds[i];
        const delta: number = deltaByAccount.get(accId) ?? 0;
        if (Math.abs(delta) >= 0.005) {
          await this.accountDao.adjustBalance(accId, delta);
        }
      }
      await store.executeSql('DELETE FROM transactions');
      store.commit();
    } catch (err) {
      store.rollBack();
      throw new Error(err instanceof Error ? err.message : '清空账单失败');
    }
  }

  public async countByCategoryId(categoryId: number): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const resultSet: relationalStore.ResultSet = await store.querySql(
      'SELECT COUNT(*) AS cnt FROM transactions WHERE category_id = ?',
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

  public async getCategoryRecordCounts(): Promise<Map<number, number>> {
    const store: relationalStore.RdbStore = this.getStore();
    const resultSet: relationalStore.ResultSet = await store.querySql(
      'SELECT category_id, COUNT(*) AS cnt FROM transactions WHERE category_id > 0 GROUP BY category_id'
    );
    const counts: Map<number, number> = new Map<number, number>();
    try {
      while (resultSet.goToNextRow()) {
        const catId: number = resultSet.getLong(resultSet.getColumnIndex('category_id'));
        const cnt: number = resultSet.getLong(resultSet.getColumnIndex('cnt'));
        counts.set(catId, cnt);
      }
    } finally {
      resultSet.close();
    }
    return counts;
  }

  public async reassignCategory(fromCategoryId: number, toCategoryId: number): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_TRANSACTIONS);
    predicates.equalTo('category_id', fromCategoryId);
    const bucket: relationalStore.ValuesBucket = {
      'category_id': toCategoryId,
      'updated_at': Date.now()
    };
    return await store.update(bucket, predicates);
  }

  /**
   * direction = 1 表示正向记账生效，-1 表示撤销/回滚
   */
  private async applyBalanceEffect(
    type: TransactionType,
    amount: number,
    accountId: number,
    toAccountId: number,
    direction: number
  ): Promise<void> {
    if (type === TransactionType.EXPENSE) {
      await this.accountDao.adjustBalance(accountId, -amount * direction);
    } else if (type === TransactionType.INCOME) {
      await this.accountDao.adjustBalance(accountId, amount * direction);
    } else if (type === TransactionType.TRANSFER) {
      await this.accountDao.adjustBalance(accountId, -amount * direction);
      if (toAccountId > 0) {
        await this.accountDao.adjustBalance(toAccountId, amount * direction);
      }
    }
  }

  private parseRow(rs: relationalStore.ResultSet): TransactionItem {
    const item: TransactionItem = new TransactionItem();
    item.id = rs.getLong(rs.getColumnIndex('id'));
    item.transactionType = rs.getLong(rs.getColumnIndex('transaction_type')) as TransactionType;
    item.amount = FormatUtils.roundCurrency(rs.getDouble(rs.getColumnIndex('amount')));
    item.categoryId = rs.getLong(rs.getColumnIndex('category_id'));
    item.accountId = rs.getLong(rs.getColumnIndex('account_id'));
    item.toAccountId = rs.getLong(rs.getColumnIndex('to_account_id'));
    item.note = rs.getString(rs.getColumnIndex('note'));
    item.occurredAt = rs.getLong(rs.getColumnIndex('occurred_at'));
    item.createdAt = rs.getLong(rs.getColumnIndex('created_at'));
    item.updatedAt = rs.getLong(rs.getColumnIndex('updated_at'));
    return item;
  }
}
