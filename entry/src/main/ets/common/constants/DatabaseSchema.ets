/**
 * RelationalStore (SQLite) 数据库架构定义（v3：周期固定账单支持每期递减金额与剩余期数）
 */
export class DatabaseSchema {
  public static readonly DB_NAME: string = 'jiyibi_ledger.db';
  public static readonly DB_VERSION: number = 3;

  public static readonly TABLE_ACCOUNTS: string = 'accounts';
  public static readonly TABLE_CATEGORIES: string = 'categories';
  public static readonly TABLE_TRANSACTIONS: string = 'transactions';
  public static readonly TABLE_BUDGETS: string = 'budgets';
  public static readonly TABLE_RECURRING_RULES: string = 'recurring_rules';

  public static readonly SQL_CREATE_ACCOUNTS: string = `
    CREATE TABLE IF NOT EXISTS accounts (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      account_type INTEGER NOT NULL DEFAULT 0,
      balance REAL NOT NULL DEFAULT 0,
      icon TEXT NOT NULL DEFAULT 'ic_acc_credit',
      color TEXT NOT NULL DEFAULT '#12B896',
      include_in_net_worth INTEGER NOT NULL DEFAULT 1,
      note TEXT NOT NULL DEFAULT '',
      sort_order INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL DEFAULT 0
    )
  `;

  public static readonly SQL_CREATE_CATEGORIES: string = `
    CREATE TABLE IF NOT EXISTS categories (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      transaction_type INTEGER NOT NULL DEFAULT 0,
      icon TEXT NOT NULL DEFAULT 'ic_cat_bill',
      color TEXT NOT NULL DEFAULT '#12B896',
      is_preset INTEGER NOT NULL DEFAULT 0,
      sort_order INTEGER NOT NULL DEFAULT 0
    )
  `;

  public static readonly SQL_CREATE_TRANSACTIONS: string = `
    CREATE TABLE IF NOT EXISTS transactions (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      transaction_type INTEGER NOT NULL DEFAULT 0,
      amount REAL NOT NULL DEFAULT 0,
      category_id INTEGER NOT NULL DEFAULT 0,
      account_id INTEGER NOT NULL DEFAULT 0,
      to_account_id INTEGER NOT NULL DEFAULT 0,
      note TEXT NOT NULL DEFAULT '',
      occurred_at INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL DEFAULT 0,
      updated_at INTEGER NOT NULL DEFAULT 0
    )
  `;

  public static readonly SQL_CREATE_BUDGETS: string = `
    CREATE TABLE IF NOT EXISTS budgets (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      year_month TEXT NOT NULL,
      category_id INTEGER NOT NULL DEFAULT 0,
      amount REAL NOT NULL DEFAULT 0,
      updated_at INTEGER NOT NULL DEFAULT 0,
      UNIQUE(year_month, category_id)
    )
  `;

  public static readonly SQL_CREATE_RECURRING_RULES: string = `
    CREATE TABLE IF NOT EXISTS recurring_rules (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL,
      transaction_type INTEGER NOT NULL DEFAULT 0,
      amount REAL NOT NULL DEFAULT 0,
      category_id INTEGER NOT NULL DEFAULT 0,
      account_id INTEGER NOT NULL DEFAULT 0,
      to_account_id INTEGER NOT NULL DEFAULT 0,
      note TEXT NOT NULL DEFAULT '',
      frequency INTEGER NOT NULL DEFAULT 2,
      day_of_period INTEGER NOT NULL DEFAULT 1,
      next_run_at INTEGER NOT NULL DEFAULT 0,
      enabled INTEGER NOT NULL DEFAULT 1,
      created_at INTEGER NOT NULL DEFAULT 0,
      amount_step REAL NOT NULL DEFAULT 0,
      total_count INTEGER NOT NULL DEFAULT 0,
      remaining_count INTEGER NOT NULL DEFAULT 0
    )
  `;

  public static readonly SQL_INDEX_TX_OCCURRED: string =
    'CREATE INDEX IF NOT EXISTS idx_tx_occurred_at ON transactions(occurred_at DESC)';

  public static readonly SQL_INDEX_TX_CATEGORY: string =
    'CREATE INDEX IF NOT EXISTS idx_tx_category_id ON transactions(category_id)';

  public static readonly SQL_INDEX_TX_ACCOUNT: string =
    'CREATE INDEX IF NOT EXISTS idx_tx_account_id ON transactions(account_id)';

  public static readonly SQL_INDEX_TX_TO_ACCOUNT: string =
    'CREATE INDEX IF NOT EXISTS idx_tx_to_account_id ON transactions(to_account_id)';

  public static readonly SQL_INDEX_BUDGET_YM: string =
    'CREATE INDEX IF NOT EXISTS idx_budget_year_month ON budgets(year_month)';

  public static readonly SQL_INDEX_BUDGET_CATEGORY: string =
    'CREATE INDEX IF NOT EXISTS idx_budget_category_id ON budgets(category_id)';

  public static readonly SQL_INDEX_RECURRING_NEXT: string =
    'CREATE INDEX IF NOT EXISTS idx_recurring_next_run ON recurring_rules(enabled, next_run_at)';

  public static readonly SQL_INDEX_RECURRING_CATEGORY: string =
    'CREATE INDEX IF NOT EXISTS idx_recurring_category_id ON recurring_rules(category_id)';
}
