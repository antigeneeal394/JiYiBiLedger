import { relationalStore } from '@kit.ArkData';
import { DatabaseSchema } from '../common/constants/DatabaseSchema';
import { FormatUtils } from '../common/utils/FormatUtils';
import { BudgetItem } from '../model/BudgetModel';
import { RdbHelper } from './RdbHelper';

/**
 * 月度预算数据访问对象（支持总预算 category_id = 0 与分类预算 category_id > 0）
 */
export class BudgetDao {
  private getStore(): relationalStore.RdbStore {
    return RdbHelper.getInstance().getStore();
  }

  public async getAllBudgets(): Promise<BudgetItem[]> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_BUDGETS);
    predicates.orderByAsc('year_month').orderByAsc('category_id');

    const resultSet: relationalStore.ResultSet = await store.query(predicates);
    const list: BudgetItem[] = [];
    try {
      while (resultSet.goToNextRow()) {
        list.push(this.parseRow(resultSet));
      }
    } finally {
      resultSet.close();
    }
    return list;
  }

  public async getBudgetsForMonth(yearMonth: string): Promise<BudgetItem[]> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_BUDGETS);
    predicates.equalTo('year_month', yearMonth).orderByAsc('category_id');

    const resultSet: relationalStore.ResultSet = await store.query(predicates);
    const list: BudgetItem[] = [];
    try {
      while (resultSet.goToNextRow()) {
        list.push(this.parseRow(resultSet));
      }
    } finally {
      resultSet.close();
    }
    return list;
  }

  public async getBudget(yearMonth: string, categoryId: number): Promise<BudgetItem | null> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_BUDGETS);
    predicates.equalTo('year_month', yearMonth).and().equalTo('category_id', categoryId);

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

  /**
   * 获取指定月份及之前最近一次设置的月度总预算（当新月份尚未单独配置时回退沿用）
   */
  public async getLatestTotalBudgetAmount(upToYearMonth?: string): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_BUDGETS);
    predicates.equalTo('category_id', 0);
    if (upToYearMonth !== undefined && upToYearMonth.trim().length >= 7) {
      predicates.and().lessThanOrEqualTo('year_month', upToYearMonth.trim());
    }
    predicates.orderByDesc('year_month').limitAs(1);

    const resultSet: relationalStore.ResultSet = await store.query(predicates);
    try {
      if (resultSet.goToFirstRow()) {
        return FormatUtils.roundCurrency(resultSet.getDouble(resultSet.getColumnIndex('amount')));
      }
      return 0;
    } finally {
      resultSet.close();
    }
  }

  public async upsertBudget(yearMonth: string, categoryId: number, amount: number): Promise<void> {
    const store: relationalStore.RdbStore = this.getStore();
    const rounded: number = Math.max(0, FormatUtils.roundCurrency(amount));
    if (rounded <= 0 && categoryId > 0) {
      await this.deleteBudget(yearMonth, categoryId);
      return;
    }
    const existing: BudgetItem | null = await this.getBudget(yearMonth, categoryId);
    const now: number = Date.now();
    if (existing !== null) {
      const predicates: relationalStore.RdbPredicates =
        new relationalStore.RdbPredicates(DatabaseSchema.TABLE_BUDGETS);
      predicates.equalTo('id', existing.id);
      const bucket: relationalStore.ValuesBucket = {
        'amount': rounded,
        'updated_at': now
      };
      await store.update(bucket, predicates);
    } else {
      const bucket: relationalStore.ValuesBucket = {
        'year_month': yearMonth,
        'category_id': categoryId,
        'amount': rounded,
        'updated_at': now
      };
      await store.insert(DatabaseSchema.TABLE_BUDGETS, bucket);
    }
  }

  public async deleteBudget(yearMonth: string, categoryId: number): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_BUDGETS);
    predicates.equalTo('year_month', yearMonth).and().equalTo('category_id', categoryId);
    return await store.delete(predicates);
  }

  public async getByCategoryId(categoryId: number): Promise<BudgetItem[]> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_BUDGETS);
    predicates.equalTo('category_id', categoryId);
    const resultSet: relationalStore.ResultSet = await store.query(predicates);
    const list: BudgetItem[] = [];
    try {
      while (resultSet.goToNextRow()) {
        list.push(this.parseRow(resultSet));
      }
    } finally {
      resultSet.close();
    }
    return list;
  }

  public async countByCategoryId(categoryId: number): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const resultSet: relationalStore.ResultSet = await store.querySql(
      'SELECT COUNT(*) AS cnt FROM budgets WHERE category_id = ?',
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

  /**
   * 迁移分类预算：若目标分类在同一月份已有预算则累加合并，避免触发 UNIQUE(year_month, category_id) 冲突
   */
  public async reassignOrMergeCategory(fromCategoryId: number, toCategoryId: number): Promise<void> {
    const store: relationalStore.RdbStore = this.getStore();
    const sourceBudgets: BudgetItem[] = await this.getByCategoryId(fromCategoryId);
    const now: number = Date.now();

    for (let i: number = 0; i < sourceBudgets.length; i++) {
      const src: BudgetItem = sourceBudgets[i];
      const existingTarget: BudgetItem | null = await this.getBudget(src.yearMonth, toCategoryId);
      if (existingTarget !== null) {
        const mergedAmount: number = FormatUtils.roundCurrency(existingTarget.amount + src.amount);
        const updPred: relationalStore.RdbPredicates =
          new relationalStore.RdbPredicates(DatabaseSchema.TABLE_BUDGETS);
        updPred.equalTo('id', existingTarget.id);
        const updBucket: relationalStore.ValuesBucket = {
          'amount': mergedAmount,
          'updated_at': now
        };
        await store.update(updBucket, updPred);

        const delPred: relationalStore.RdbPredicates =
          new relationalStore.RdbPredicates(DatabaseSchema.TABLE_BUDGETS);
        delPred.equalTo('id', src.id);
        await store.delete(delPred);
      } else {
        const movePred: relationalStore.RdbPredicates =
          new relationalStore.RdbPredicates(DatabaseSchema.TABLE_BUDGETS);
        movePred.equalTo('id', src.id);
        const moveBucket: relationalStore.ValuesBucket = {
          'category_id': toCategoryId,
          'updated_at': now
        };
        await store.update(moveBucket, movePred);
      }
    }
  }

  public async deleteByCategoryId(categoryId: number): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_BUDGETS);
    predicates.equalTo('category_id', categoryId);
    return await store.delete(predicates);
  }

  private parseRow(rs: relationalStore.ResultSet): BudgetItem {
    const item: BudgetItem = new BudgetItem();
    item.id = rs.getLong(rs.getColumnIndex('id'));
    item.yearMonth = rs.getString(rs.getColumnIndex('year_month'));
    item.categoryId = rs.getLong(rs.getColumnIndex('category_id'));
    item.amount = FormatUtils.roundCurrency(rs.getDouble(rs.getColumnIndex('amount')));
    item.updatedAt = rs.getLong(rs.getColumnIndex('updated_at'));
    return item;
  }
}
