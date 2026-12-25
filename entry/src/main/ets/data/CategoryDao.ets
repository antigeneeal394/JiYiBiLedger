import { relationalStore } from '@kit.ArkData';
import { DatabaseSchema } from '../common/constants/DatabaseSchema';
import { CategoryItem } from '../model/CategoryModel';
import { TransactionType } from '../model/TransactionModel';
import { RdbHelper } from './RdbHelper';

/**
 * 收支分类数据访问对象
 */
export class CategoryDao {
  private getStore(): relationalStore.RdbStore {
    return RdbHelper.getInstance().getStore();
  }

  public async getAllCategories(): Promise<CategoryItem[]> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_CATEGORIES);
    predicates.orderByAsc('transaction_type').orderByAsc('sort_order').orderByAsc('id');

    const resultSet: relationalStore.ResultSet = await store.query(predicates);
    const list: CategoryItem[] = [];
    try {
      while (resultSet.goToNextRow()) {
        list.push(this.parseRow(resultSet));
      }
    } finally {
      resultSet.close();
    }
    return list;
  }

  public async getCategoriesByType(type: TransactionType): Promise<CategoryItem[]> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_CATEGORIES);
    predicates.equalTo('transaction_type', type).orderByAsc('sort_order').orderByAsc('id');

    const resultSet: relationalStore.ResultSet = await store.query(predicates);
    const list: CategoryItem[] = [];
    try {
      while (resultSet.goToNextRow()) {
        list.push(this.parseRow(resultSet));
      }
    } finally {
      resultSet.close();
    }
    return list;
  }

  public async insertCategory(category: CategoryItem): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const bucket: relationalStore.ValuesBucket = {
      'name': category.name.trim(),
      'transaction_type': category.transactionType,
      'icon': category.icon,
      'color': category.color,
      'is_preset': category.isPreset ? 1 : 0,
      'sort_order': category.sortOrder
    };
    return await store.insert(DatabaseSchema.TABLE_CATEGORIES, bucket);
  }

  public async updateCategory(category: CategoryItem): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_CATEGORIES);
    predicates.equalTo('id', category.id);

    const bucket: relationalStore.ValuesBucket = {
      'name': category.name.trim(),
      'icon': category.icon,
      'color': category.color,
      'sort_order': category.sortOrder
    };
    return await store.update(bucket, predicates);
  }

  public async getById(id: number): Promise<CategoryItem | null> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_CATEGORIES);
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

  public async countByType(type: TransactionType): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const resultSet: relationalStore.ResultSet = await store.querySql(
      `SELECT COUNT(*) AS cnt FROM ${DatabaseSchema.TABLE_CATEGORIES} WHERE transaction_type = ?`,
      [type]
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

  public async deleteById(id: number): Promise<number> {
    if (id <= 0) {
      return 0;
    }
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_CATEGORIES);
    predicates.equalTo('id', id);
    return await store.delete(predicates);
  }

  private safeClose(rs: relationalStore.ResultSet): void {
    try {
      rs.close();
    } catch (_err) {
      // 忽略关闭异常，防止掩盖主异常
    }
  }

  private parseRow(rs: relationalStore.ResultSet): CategoryItem {
    const item: CategoryItem = new CategoryItem();
    const idIdx: number = rs.getColumnIndex('id');
    const nameIdx: number = rs.getColumnIndex('name');
    const typeIdx: number = rs.getColumnIndex('transaction_type');
    const iconIdx: number = rs.getColumnIndex('icon');
    const colorIdx: number = rs.getColumnIndex('color');
    const presetIdx: number = rs.getColumnIndex('is_preset');
    const sortIdx: number = rs.getColumnIndex('sort_order');
    item.id = idIdx >= 0 ? rs.getLong(idIdx) : 0;
    item.name = nameIdx >= 0 ? rs.getString(nameIdx) : '';
    const rawType: number = typeIdx >= 0 ? rs.getLong(typeIdx) : TransactionType.EXPENSE;
    item.transactionType = rawType === TransactionType.INCOME ? TransactionType.INCOME : TransactionType.EXPENSE;
    item.icon = iconIdx >= 0 ? rs.getString(iconIdx) : 'ic_cat_bill';
    item.color = colorIdx >= 0 ? rs.getString(colorIdx) : '#12B896';
    item.isPreset = presetIdx >= 0 && rs.getLong(presetIdx) === 1;
    item.sortOrder = sortIdx >= 0 ? rs.getLong(sortIdx) : 0;
    return item;
  }
}
