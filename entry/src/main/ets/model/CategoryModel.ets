import { TransactionType } from './TransactionModel';

/**
 * 账单分类实体模型
 */
export class CategoryItem {
  public id: number = 0;
  public name: string = '';
  public transactionType: TransactionType = TransactionType.EXPENSE;
  public icon: string = 'ic_cat_bill';
  public color: string = '#0F9D7A';
  public isPreset: boolean = false;
  public sortOrder: number = 0;

  public clone(): CategoryItem {
    const copy: CategoryItem = new CategoryItem();
    copy.id = this.id;
    copy.name = this.name;
    copy.transactionType = this.transactionType;
    copy.icon = this.icon;
    copy.color = this.color;
    copy.isPreset = this.isPreset;
    copy.sortOrder = this.sortOrder;
    return copy;
  }
}

/**
 * 分类关联记录统计（删除分类前用于判断是否需要询问用户迁移）
 */
export class CategoryUsageSummary {
  public transactionCount: number = 0;
  public recurringCount: number = 0;
  public budgetCount: number = 0;

  public getTotalCount(): number {
    return this.transactionCount + this.recurringCount + this.budgetCount;
  }

  public hasRelatedRecords(): boolean {
    return this.getTotalCount() > 0;
  }
}

/**
 * 预置分类种子配置
 */
export interface PresetCategorySpec {
  name: string;
  transactionType: TransactionType;
  icon: string;
  color: string;
  sortOrder: number;
}

export const PRESET_CATEGORIES: PresetCategorySpec[] = [
  // 支出分类
  { name: '餐饮', transactionType: TransactionType.EXPENSE, icon: 'ic_cat_food', color: '#F97316', sortOrder: 1 },
  { name: '饮品零食', transactionType: TransactionType.EXPENSE, icon: 'ic_cat_drink', color: '#D97706', sortOrder: 2 },
  { name: '交通出行', transactionType: TransactionType.EXPENSE, icon: 'ic_cat_transport', color: '#2563EB', sortOrder: 3 },
  { name: '日用购物', transactionType: TransactionType.EXPENSE, icon: 'ic_cat_shopping', color: '#EC4899', sortOrder: 4 },
  { name: '居住水电', transactionType: TransactionType.EXPENSE, icon: 'ic_cat_home', color: '#0F9D7A', sortOrder: 5 },
  { name: '服饰美容', transactionType: TransactionType.EXPENSE, icon: 'ic_cat_clothing', color: '#A855F7', sortOrder: 6 },
  { name: '休闲娱乐', transactionType: TransactionType.EXPENSE, icon: 'ic_cat_movie', color: '#6366F1', sortOrder: 7 },
  { name: '医疗健康', transactionType: TransactionType.EXPENSE, icon: 'ic_cat_medical', color: '#EF4444', sortOrder: 8 },
  { name: '学习办公', transactionType: TransactionType.EXPENSE, icon: 'ic_cat_study', color: '#0EA5E9', sortOrder: 9 },
  { name: '通讯数码', transactionType: TransactionType.EXPENSE, icon: 'ic_cat_digital', color: '#14B8A6', sortOrder: 10 },
  { name: '人情往来', transactionType: TransactionType.EXPENSE, icon: 'ic_cat_gift', color: '#E11D48', sortOrder: 11 },
  { name: '旅行度假', transactionType: TransactionType.EXPENSE, icon: 'ic_cat_travel', color: '#0284C7', sortOrder: 12 },
  { name: '宠物爱宠', transactionType: TransactionType.EXPENSE, icon: 'ic_cat_pet', color: '#EA580C', sortOrder: 13 },
  { name: '其他支出', transactionType: TransactionType.EXPENSE, icon: 'ic_cat_bill', color: '#64748B', sortOrder: 14 },

  // 收入分类
  { name: '工资薪金', transactionType: TransactionType.INCOME, icon: 'ic_cat_salary', color: '#0F9D7A', sortOrder: 1 },
  { name: '奖金补贴', transactionType: TransactionType.INCOME, icon: 'ic_cat_bonus', color: '#E5484D', sortOrder: 2 },
  { name: '理财收益', transactionType: TransactionType.INCOME, icon: 'ic_cat_invest', color: '#7C3AED', sortOrder: 3 },
  { name: '兼职副业', transactionType: TransactionType.INCOME, icon: 'ic_cat_parttime', color: '#2563EB', sortOrder: 4 },
  { name: '报销退款', transactionType: TransactionType.INCOME, icon: 'ic_cat_refund', color: '#0EA5E9', sortOrder: 5 },
  { name: '其他收入', transactionType: TransactionType.INCOME, icon: 'ic_cat_star', color: '#F59E0B', sortOrder: 6 }
];
