/**
 * 账户类型枚举
 */
export enum AccountType {
  CASH = 0,         // 现金
  WECHAT = 1,       // 微信零钱
  ALIPAY = 2,       // 支付宝
  BANK_CARD = 3,    // 储蓄卡
  CREDIT_CARD = 4,  // 信用卡（负余额表示欠款）
  INVESTMENT = 5,   // 理财投资
  OTHER = 6         // 其他账户
}

/**
 * 账户类型展示元数据
 */
export interface AccountTypeMeta {
  type: AccountType;
  label: string;
  defaultIcon: string;
  defaultColor: string;
  isLiabilityType: boolean;
}

export const ACCOUNT_TYPE_LIST: AccountTypeMeta[] = [
  { type: AccountType.WECHAT, label: '微信', defaultIcon: 'ic_acc_wechat', defaultColor: '#10C469', isLiabilityType: false },
  { type: AccountType.ALIPAY, label: '支付宝', defaultIcon: 'ic_acc_alipay', defaultColor: '#3BA3F6', isLiabilityType: false },
  { type: AccountType.BANK_CARD, label: '储蓄卡', defaultIcon: 'ic_acc_bank', defaultColor: '#12B896', isLiabilityType: false },
  { type: AccountType.CASH, label: '现金', defaultIcon: 'ic_acc_cash', defaultColor: '#F5B727', isLiabilityType: false },
  { type: AccountType.CREDIT_CARD, label: '信用卡', defaultIcon: 'ic_acc_credit', defaultColor: '#F25C69', isLiabilityType: true },
  { type: AccountType.INVESTMENT, label: '理财', defaultIcon: 'ic_acc_invest', defaultColor: '#8B6EFF', isLiabilityType: false },
  { type: AccountType.OTHER, label: '其他', defaultIcon: 'ic_acc_wallet', defaultColor: '#6F8598', isLiabilityType: false }
];

export function getAccountTypeLabel(type: AccountType): string {
  for (let i: number = 0; i < ACCOUNT_TYPE_LIST.length; i++) {
    if (ACCOUNT_TYPE_LIST[i].type === type) {
      return ACCOUNT_TYPE_LIST[i].label;
    }
  }
  return '其他';
}

/**
 * 账户实体模型
 */
export class AccountItem {
  public id: number = 0;
  public name: string = '';
  public accountType: AccountType = AccountType.CASH;
  public balance: number = 0;
  public icon: string = 'ic_acc_credit';
  public color: string = '#12B896';
  public includeInNetWorth: boolean = true;
  public note: string = '';
  public sortOrder: number = 0;
  public createdAt: number = 0;

  public clone(): AccountItem {
    const copy: AccountItem = new AccountItem();
    copy.id = this.id;
    copy.name = this.name;
    copy.accountType = this.accountType;
    copy.balance = this.balance;
    copy.icon = this.icon;
    copy.color = this.color;
    copy.includeInNetWorth = this.includeInNetWorth;
    copy.note = this.note;
    copy.sortOrder = this.sortOrder;
    copy.createdAt = this.createdAt;
    return copy;
  }
}

/**
 * 资产总览统计
 */
export class AccountSummary {
  public totalAssets: number = 0;
  public totalLiabilities: number = 0;
  public netWorth: number = 0;
  public accountCount: number = 0;
}
