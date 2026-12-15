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
   * 清空全部账单（按每条账单回滚余额后删除，保证账户余额准确一致）
   */
  public async clearAllWithBalanceRollback(): Promise<void> {
    const store: relationalStore.RdbStore = this.getStore();
    const allTx: TransactionItem[] = await this.getAllTransactions();

    store.beginTransaction();
    try {
      for (let i: number = 0; i < allTx.length; i++) {
        const tx: TransactionItem = allTx[i];
        await this.applyBalanceEffect(tx.transactionType, tx.amount, tx.accountId, tx.toAccountId, -1);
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
