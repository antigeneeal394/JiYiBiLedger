import { relationalStore } from '@kit.ArkData';
import { DatabaseSchema } from '../common/constants/DatabaseSchema';
import { FormatUtils } from '../common/utils/FormatUtils';
import { AccountItem, AccountSummary, AccountType } from '../model/AccountModel';
import { RdbHelper } from './RdbHelper';

/**
 * 账户数据访问对象
 */
export class AccountDao {
  private getStore(): relationalStore.RdbStore {
    return RdbHelper.getInstance().getStore();
  }

  public async getAllAccounts(): Promise<AccountItem[]> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_ACCOUNTS);
    predicates.orderByAsc('sort_order').orderByAsc('id');

    const resultSet: relationalStore.ResultSet = await store.query(predicates);
    const list: AccountItem[] = [];
    try {
      while (resultSet.goToNextRow()) {
        list.push(this.parseRow(resultSet));
      }
    } finally {
      resultSet.close();
    }
    return list;
  }

  public async getAccountById(id: number): Promise<AccountItem | null> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_ACCOUNTS);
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

  public async insertAccount(account: AccountItem): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const bucket: relationalStore.ValuesBucket = {
      'name': account.name.trim(),
      'account_type': account.accountType,
      'balance': FormatUtils.roundCurrency(account.balance),
      'icon': account.icon,
      'color': account.color,
      'include_in_net_worth': account.includeInNetWorth ? 1 : 0,
      'note': account.note.trim(),
      'sort_order': account.sortOrder,
      'created_at': account.createdAt > 0 ? account.createdAt : Date.now()
    };
    return await store.insert(DatabaseSchema.TABLE_ACCOUNTS, bucket);
  }

  public async updateAccount(account: AccountItem): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_ACCOUNTS);
    predicates.equalTo('id', account.id);

    const bucket: relationalStore.ValuesBucket = {
      'name': account.name.trim(),
      'account_type': account.accountType,
      'balance': FormatUtils.roundCurrency(account.balance),
      'icon': account.icon,
      'color': account.color,
      'include_in_net_worth': account.includeInNetWorth ? 1 : 0,
      'note': account.note.trim(),
      'sort_order': account.sortOrder
    };
    return await store.update(bucket, predicates);
  }

  public async adjustBalance(accountId: number, delta: number): Promise<void> {
    if (accountId <= 0 || delta === 0) {
      return;
    }
    const store: relationalStore.RdbStore = this.getStore();
    const roundedDelta: number = FormatUtils.roundCurrency(delta);
    const args: Array<relationalStore.ValueType> = [roundedDelta, accountId];
    await store.executeSql(
      'UPDATE accounts SET balance = ROUND(balance + ?, 2) WHERE id = ?',
      args
    );
  }

  public async deleteAccount(id: number): Promise<number> {
    const store: relationalStore.RdbStore = this.getStore();
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(DatabaseSchema.TABLE_ACCOUNTS);
    predicates.equalTo('id', id);
    return await store.delete(predicates);
  }

  public async getSummary(): Promise<AccountSummary> {
    const accounts: AccountItem[] = await this.getAllAccounts();
    const summary: AccountSummary = new AccountSummary();
    summary.accountCount = accounts.length;
    let assets: number = 0;
    let liabilities: number = 0;

    for (let i: number = 0; i < accounts.length; i++) {
      const acc: AccountItem = accounts[i];
      if (!acc.includeInNetWorth) {
        continue;
      }
      if (acc.balance >= 0) {
        assets += acc.balance;
      } else {
        liabilities += Math.abs(acc.balance);
      }
    }

    summary.totalAssets = FormatUtils.roundCurrency(assets);
    summary.totalLiabilities = FormatUtils.roundCurrency(liabilities);
    summary.netWorth = FormatUtils.roundCurrency(assets - liabilities);
    return summary;
  }

  private parseRow(rs: relationalStore.ResultSet): AccountItem {
    const item: AccountItem = new AccountItem();
    item.id = rs.getLong(rs.getColumnIndex('id'));
    item.name = rs.getString(rs.getColumnIndex('name'));
    item.accountType = rs.getLong(rs.getColumnIndex('account_type')) as AccountType;
    item.balance = FormatUtils.roundCurrency(rs.getDouble(rs.getColumnIndex('balance')));
    item.icon = rs.getString(rs.getColumnIndex('icon'));
    item.color = rs.getString(rs.getColumnIndex('color'));
    item.includeInNetWorth = rs.getLong(rs.getColumnIndex('include_in_net_worth')) === 1;
    item.note = rs.getString(rs.getColumnIndex('note'));
    item.sortOrder = rs.getLong(rs.getColumnIndex('sort_order'));
    item.createdAt = rs.getLong(rs.getColumnIndex('created_at'));
    return item;
  }
}
