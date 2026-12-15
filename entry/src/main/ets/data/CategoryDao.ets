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

  public async deleteCustomCategory(id: number): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_CATEGORIES);
    predicates.equalTo('id', id).and().equalTo('is_preset', 0);
    return await store.delete(predicates);
  }

  private parseRow(rs: relationalStore.ResultSet): CategoryItem {
    const item: CategoryItem = new CategoryItem();
    item.id = rs.getLong(rs.getColumnIndex('id'));
    item.name = rs.getString(rs.getColumnIndex('name'));
    item.transactionType = rs.getLong(rs.getColumnIndex('transaction_type')) as TransactionType;
    item.icon = rs.getString(rs.getColumnIndex('icon'));
    item.color = rs.getString(rs.getColumnIndex('color'));
    item.isPreset = rs.getLong(rs.getColumnIndex('is_preset')) === 1;
    item.sortOrder = rs.getLong(rs.getColumnIndex('sort_order'));
    return item;
  }
}
