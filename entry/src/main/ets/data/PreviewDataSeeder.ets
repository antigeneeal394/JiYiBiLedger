import { DateUtils } from '../common/utils/DateUtils';
import { FormatUtils } from '../common/utils/FormatUtils';
import { AccountItem } from '../model/AccountModel';
import { CategoryItem } from '../model/CategoryModel';
import { RecurringFrequency, RecurringRuleItem } from '../model/RecurringModel';
import { LedgerOverview } from '../model/StatisticsModel';
import { TransactionItem, TransactionType } from '../model/TransactionModel';
import { LedgerRepository } from './LedgerRepository';

// [PREVIEW_ONLY_DATA] 临时随机测试数据生成器：仅用于开发/预览测试阶段，正式打包上架前整文件删除

interface ExpenseSampleTemplate {
  categoryKeyword: string;
  notes: string[];
  minAmount: number;
  maxAmount: number;
}

interface IncomeSampleTemplate {
  categoryKeyword: string;
  notes: string[];
  minAmount: number;
  maxAmount: number;
}

interface BranchBudgetSpec {
  keyword: string;
  amount: number;
}

export interface PreviewSeedSummary {
  transactionCount: number;
  budgetCount: number;
  recurringCount: number;
}

const EXPENSE_TEMPLATES: ExpenseSampleTemplate[] = [
  { categoryKeyword: '餐饮', notes: ['午餐工作餐', '牛肉面加蛋', '朋友聚餐火锅', '轻食沙拉', '晚间烧烤'], minAmount: 18, maxAmount: 168 },
  { categoryKeyword: '饮品', notes: ['生椰拿铁', '霸王茶姬奶茶', '便利店矿泉水与零食', '水果切盒'], minAmount: 9, maxAmount: 48 },
  { categoryKeyword: '交通', notes: ['地铁通勤', '晚归打车', '公交刷卡', '周末高速过路费'], minAmount: 4, maxAmount: 65 },
  { categoryKeyword: '购物', notes: ['超市日用品补货', '纸巾洗护用品', '家居收纳盒', '电商生活百货'], minAmount: 29, maxAmount: 280 },
  { categoryKeyword: '居住', notes: ['电费充值', '燃气水费', '宽带物业费'], minAmount: 68, maxAmount: 360 },
  { categoryKeyword: '服饰', notes: ['换季卫衣', '运动跑鞋', '护肤保湿霜', '理发造型'], minAmount: 55, maxAmount: 420 },
  { categoryKeyword: '娱乐', notes: ['周末电影票', '羽毛球场地费', '音乐演出门票', '桌游聚会'], minAmount: 38, maxAmount: 240 },
  { categoryKeyword: '医疗', notes: ['药店常备感冒药', '体检复查挂号', '护眼滴眼液'], minAmount: 24, maxAmount: 220 },
  { categoryKeyword: '学习', notes: ['技术书籍购买', '效率软件会员', '办公文具耗材'], minAmount: 32, maxAmount: 198 },
  { categoryKeyword: '通讯', notes: ['手机话费充值', '数据线配件', '云盘空间续费'], minAmount: 19, maxAmount: 128 },
  { categoryKeyword: '宠物', notes: ['进口猫粮补货', '猫砂零食', '宠物驱虫洗护'], minAmount: 45, maxAmount: 260 }
];

const INCOME_TEMPLATES: IncomeSampleTemplate[] = [
  { categoryKeyword: '工资', notes: ['月度薪资发放', '当月工资结算'], minAmount: 11800, maxAmount: 15800 },
  { categoryKeyword: '奖金', notes: ['季度绩效奖金', '项目达成激励', '交通餐补'], minAmount: 800, maxAmount: 2600 },
  { categoryKeyword: '理财', notes: ['货币基金收益', '定期理财分红', '国债逆回购利息'], minAmount: 120, maxAmount: 580 },
  { categoryKeyword: '兼职', notes: ['设计咨询外包', '周末技术分享稿费'], minAmount: 450, maxAmount: 1600 }
];

const BRANCH_BUDGET_SPECS: BranchBudgetSpec[] = [
  { keyword: '餐饮', amount: 950 },
  { keyword: '饮品', amount: 280 },
  { keyword: '交通', amount: 400 },
  { keyword: '购物', amount: 1100 }
];

export class PreviewDataSeeder {
  public static enabledForStartup: boolean = true;

  private static randomInt(min: number, max: number): number {
    if (max <= min) {
      return min;
    }
    return min + Math.floor(Math.random() * (max - min + 1));
  }

  private static randomMoney(min: number, max: number): number {
    const raw: number = min + Math.random() * (max - min);
    return FormatUtils.roundCurrency(raw);
  }

  private static pickOne(items: string[]): string {
    if (items.length === 0) {
      return '';
    }
    return items[PreviewDataSeeder.randomInt(0, items.length - 1)];
  }

  private static findAccountId(accounts: AccountItem[], keyword: string, fallbackIndex: number): number {
    for (let i: number = 0; i < accounts.length; i++) {
      if (accounts[i].name.indexOf(keyword) >= 0) {
        return accounts[i].id;
      }
    }
    if (accounts.length === 0) {
      return 0;
    }
    const safeIdx: number = fallbackIndex >= 0 && fallbackIndex < accounts.length ? fallbackIndex : 0;
    return accounts[safeIdx].id;
  }

  private static findCategoryId(categories: CategoryItem[], keyword: string, fallbackIndex: number): number {
    for (let i: number = 0; i < categories.length; i++) {
      if (categories[i].name.indexOf(keyword) >= 0) {
        return categories[i].id;
      }
    }
    if (categories.length === 0) {
      return 0;
    }
    const safeIdx: number = fallbackIndex >= 0 && fallbackIndex < categories.length ? fallbackIndex : 0;
    return categories[safeIdx].id;
  }

  private static buildTimestamp(year: number, month: number, day: number): number {
    const maxDay: number = DateUtils.getDaysInMonth(year, month);
    const safeDay: number = Math.max(1, Math.min(day, maxDay));
    const hour: number = PreviewDataSeeder.randomInt(8, 21);
    const minute: number = PreviewDataSeeder.randomInt(0, 59);
    const candidate: number = new Date(year, month - 1, safeDay, hour, minute, 0, 0).getTime();
    const nowMs: number = Date.now();
    // 防止在当日早间生成晚于当前时刻的“未来账单”
    if (candidate > nowMs) {
      return Math.max(new Date(year, month - 1, safeDay, 0, 1, 0, 0).getTime(), nowMs - 60000);
    }
    return candidate;
  }

  /**
   * 仅在预览模式下、且为全新空白安装（非升级、无历史账单、无周期规则、无非零账户余额）时自动注入随机测试数据，
   * 绝不覆盖或干扰已有用户账本或版本升级用户的数据
   */
  public static async seedOnStartupIfSparse(isExistingOrUpgrade: boolean = false): Promise<PreviewSeedSummary | null> {
    if (!PreviewDataSeeder.enabledForStartup || isExistingOrUpgrade) {
      return null;
    }
    const repo: LedgerRepository = LedgerRepository.getInstance();
    const overview: LedgerOverview = await repo.getLedgerOverview();
    if (overview.totalRecordCount > 0) {
      return null;
    }
    const rules: RecurringRuleItem[] = await repo.getRecurringRules();
    if (rules.length > 0) {
      return null;
    }
    const accounts: AccountItem[] = await repo.getAccounts();
    for (let i: number = 0; i < accounts.length; i++) {
      if (Math.abs(accounts[i].balance) > 0.005) {
        return null;
      }
    }
    return await PreviewDataSeeder.generateRandomPreviewData(false);
  }

  /**
   * 随机生成跨年/跨月多维测试数据：
   * - 账户初始余额（仅全为 0 时赋值，含信用卡负债）
   * - 当月/上月/本年早月/去年多月收支与转账账单（覆盖日历、榜单、对比、海报脱敏开关）
   * - 当月总预算 + 4 项分类专项预算
   * - 4 条周期固定账单（含 1 条等额本金逐期递减房贷规则）
   */
  public static async generateRandomPreviewData(resetExistingBills: boolean = false): Promise<PreviewSeedSummary> {
    const repo: LedgerRepository = LedgerRepository.getInstance();
    if (resetExistingBills) {
      await repo.clearAllTransactions();
    }

    const accounts: AccountItem[] = await repo.getAccounts();
    const expenseCats: CategoryItem[] = await repo.getCategoriesByType(TransactionType.EXPENSE);
    const incomeCats: CategoryItem[] = await repo.getCategoriesByType(TransactionType.INCOME);
    if (accounts.length === 0 || expenseCats.length === 0 || incomeCats.length === 0) {
      return { transactionCount: 0, budgetCount: 0, recurringCount: 0 };
    }

    // 1) 若各账户余额均为 0，赋予贴近真实日常的随机初始余额（含信用卡轻微欠款）
    let allZeroBalance: boolean = true;
    for (let i: number = 0; i < accounts.length; i++) {
      if (Math.abs(accounts[i].balance) > 0.01) {
        allZeroBalance = false;
        break;
      }
    }
    if (allZeroBalance) {
      for (let i: number = 0; i < accounts.length; i++) {
        const acc: AccountItem = accounts[i].clone();
        if (acc.name.indexOf('储蓄') >= 0 || acc.name.indexOf('银行') >= 0) {
          acc.balance = PreviewDataSeeder.randomMoney(24000, 38000);
        } else if (acc.name.indexOf('微信') >= 0) {
          acc.balance = PreviewDataSeeder.randomMoney(2200, 4800);
        } else if (acc.name.indexOf('支付宝') >= 0) {
          acc.balance = PreviewDataSeeder.randomMoney(3600, 7200);
        } else if (acc.name.indexOf('信用') >= 0) {
          acc.balance = -PreviewDataSeeder.randomMoney(650, 1850);
        } else {
          acc.balance = PreviewDataSeeder.randomMoney(380, 920);
        }
        await repo.saveAccount(acc);
      }
    }

    const wechatId: number = PreviewDataSeeder.findAccountId(accounts, '微信', 0);
    const alipayId: number = PreviewDataSeeder.findAccountId(accounts, '支付宝', 1);
    const bankId: number = PreviewDataSeeder.findAccountId(accounts, '储蓄', 2);
    const cashId: number = PreviewDataSeeder.findAccountId(accounts, '现金', 3);
    const creditId: number = PreviewDataSeeder.findAccountId(accounts, '信用', 4);
    const dailySpendAccounts: number[] = [wechatId, alipayId, creditId, cashId];

    const now: Date = new Date();
    const curYear: number = now.getFullYear();
    const curMonth: number = now.getMonth() + 1;
    const curDay: number = Math.max(1, now.getDate());
    let insertedTxCount: number = 0;

    // 2) 当月随机明细（覆盖多天与当日，便于测试首页日历、分组、分支预算与每日收支列表）
    const curMonthExpenseCount: number = 22;
    for (let i: number = 0; i < curMonthExpenseCount; i++) {
      const tpl: ExpenseSampleTemplate = EXPENSE_TEMPLATES[i % EXPENSE_TEMPLATES.length];
      const tx: TransactionItem = new TransactionItem();
      tx.transactionType = TransactionType.EXPENSE;
      tx.categoryId = PreviewDataSeeder.findCategoryId(expenseCats, tpl.categoryKeyword, i % expenseCats.length);
      tx.accountId = dailySpendAccounts[PreviewDataSeeder.randomInt(0, dailySpendAccounts.length - 1)];
      tx.amount = PreviewDataSeeder.randomMoney(tpl.minAmount, tpl.maxAmount);
      tx.note = PreviewDataSeeder.pickOne(tpl.notes);
      const day: number = i < 4 ? curDay : PreviewDataSeeder.randomInt(1, curDay);
      tx.occurredAt = PreviewDataSeeder.buildTimestamp(curYear, curMonth, day);
      await repo.saveTransaction(tx);
      insertedTxCount++;
    }

    // 额外追加 2 笔较高额餐饮/饮品消费，便于预览分支预算「正常 / 预警 / 超支」多态进度
    const diningHighlight: TransactionItem = new TransactionItem();
    diningHighlight.transactionType = TransactionType.EXPENSE;
    diningHighlight.categoryId = PreviewDataSeeder.findCategoryId(expenseCats, '餐饮', 0);
    diningHighlight.accountId = wechatId;
    diningHighlight.amount = PreviewDataSeeder.randomMoney(580, 760);
    diningHighlight.note = '周末家庭聚餐';
    diningHighlight.occurredAt = PreviewDataSeeder.buildTimestamp(curYear, curMonth, Math.max(1, curDay - 2));
    await repo.saveTransaction(diningHighlight);
    insertedTxCount++;

    const drinkHighlight: TransactionItem = new TransactionItem();
    drinkHighlight.transactionType = TransactionType.EXPENSE;
    drinkHighlight.categoryId = PreviewDataSeeder.findCategoryId(expenseCats, '饮品', 1);
    drinkHighlight.accountId = alipayId;
    drinkHighlight.amount = PreviewDataSeeder.randomMoney(240, 320);
    drinkHighlight.note = '办公室下午茶拼单';
    drinkHighlight.occurredAt = PreviewDataSeeder.buildTimestamp(curYear, curMonth, Math.max(1, curDay - 1));
    await repo.saveTransaction(drinkHighlight);
    insertedTxCount++;

    // 当月收入（3 笔）
    for (let i: number = 0; i < 3; i++) {
      const incTpl: IncomeSampleTemplate = INCOME_TEMPLATES[i % INCOME_TEMPLATES.length];
      const tx: TransactionItem = new TransactionItem();
      tx.transactionType = TransactionType.INCOME;
      tx.categoryId = PreviewDataSeeder.findCategoryId(incomeCats, incTpl.categoryKeyword, i % incomeCats.length);
      tx.accountId = i === 0 ? bankId : alipayId;
      tx.amount = PreviewDataSeeder.randomMoney(incTpl.minAmount, incTpl.maxAmount);
      tx.note = PreviewDataSeeder.pickOne(incTpl.notes);
      const day: number = i === 0 ? Math.min(15, curDay) : PreviewDataSeeder.randomInt(1, curDay);
      tx.occurredAt = PreviewDataSeeder.buildTimestamp(curYear, curMonth, day);
      await repo.saveTransaction(tx);
      insertedTxCount++;
    }

    // 当月跨账户转账（2 笔：储蓄卡 -> 微信零钱、支付宝 -> 信用卡还款）
    if (bankId !== wechatId) {
      const tr1: TransactionItem = new TransactionItem();
      tr1.transactionType = TransactionType.TRANSFER;
      tr1.accountId = bankId;
      tr1.toAccountId = wechatId;
      tr1.amount = PreviewDataSeeder.randomMoney(1000, 2000);
      tr1.note = '日常零花充值';
      tr1.occurredAt = PreviewDataSeeder.buildTimestamp(curYear, curMonth, Math.max(1, curDay - 3));
      await repo.saveTransaction(tr1);
      insertedTxCount++;
    }
    if (alipayId !== creditId) {
      const tr2: TransactionItem = new TransactionItem();
      tr2.transactionType = TransactionType.TRANSFER;
      tr2.accountId = alipayId;
      tr2.toAccountId = creditId;
      tr2.amount = PreviewDataSeeder.randomMoney(600, 1200);
      tr2.note = '信用卡账单还款';
      tr2.occurredAt = PreviewDataSeeder.buildTimestamp(curYear, curMonth, Math.max(1, curDay - 1));
      await repo.saveTransaction(tr2);
      insertedTxCount++;
    }

    // 3) 上月随机明细（用于「月度对比 / 环比」图表）
    const prevMonthYear: number = curMonth === 1 ? curYear - 1 : curYear;
    const prevMonth: number = curMonth === 1 ? 12 : curMonth - 1;
    for (let i: number = 0; i < 10; i++) {
      const tpl: ExpenseSampleTemplate = EXPENSE_TEMPLATES[i % EXPENSE_TEMPLATES.length];
      const tx: TransactionItem = new TransactionItem();
      tx.transactionType = TransactionType.EXPENSE;
      tx.categoryId = PreviewDataSeeder.findCategoryId(expenseCats, tpl.categoryKeyword, i % expenseCats.length);
      tx.accountId = dailySpendAccounts[i % dailySpendAccounts.length];
      tx.amount = PreviewDataSeeder.randomMoney(tpl.minAmount * 1.1, tpl.maxAmount * 1.2);
      tx.note = PreviewDataSeeder.pickOne(tpl.notes);
      tx.occurredAt = PreviewDataSeeder.buildTimestamp(prevMonthYear, prevMonth, PreviewDataSeeder.randomInt(2, 27));
      await repo.saveTransaction(tx);
      insertedTxCount++;
    }
    for (let i: number = 0; i < 2; i++) {
      const incTpl: IncomeSampleTemplate = INCOME_TEMPLATES[i % INCOME_TEMPLATES.length];
      const tx: TransactionItem = new TransactionItem();
      tx.transactionType = TransactionType.INCOME;
      tx.categoryId = PreviewDataSeeder.findCategoryId(incomeCats, incTpl.categoryKeyword, i % incomeCats.length);
      tx.accountId = i === 0 ? bankId : alipayId;
      tx.amount = PreviewDataSeeder.randomMoney(incTpl.minAmount, incTpl.maxAmount);
      tx.note = PreviewDataSeeder.pickOne(incTpl.notes);
      tx.occurredAt = PreviewDataSeeder.buildTimestamp(prevMonthYear, prevMonth, i === 0 ? 15 : 22);
      await repo.saveTransaction(tx);
      insertedTxCount++;
    }

    // 4) 本年更早月份 + 去年同月及多月样本（用于「年度统计 12 月走势」与「年度对比」双柱图）
    const earlierMonths: number[] = [2, 4, 6, 8, 10];
    for (let i: number = 0; i < earlierMonths.length; i++) {
      const m: number = earlierMonths[i];
      if (m < curMonth && m !== prevMonth) {
        const expTx: TransactionItem = new TransactionItem();
        const tpl: ExpenseSampleTemplate = EXPENSE_TEMPLATES[(i * 2) % EXPENSE_TEMPLATES.length];
        expTx.transactionType = TransactionType.EXPENSE;
        expTx.categoryId = PreviewDataSeeder.findCategoryId(expenseCats, tpl.categoryKeyword, i % expenseCats.length);
        expTx.accountId = bankId;
        expTx.amount = PreviewDataSeeder.randomMoney(1200, 3200);
        expTx.note = `${m}月日常综合支出`;
        expTx.occurredAt = PreviewDataSeeder.buildTimestamp(curYear, m, PreviewDataSeeder.randomInt(5, 22));
        await repo.saveTransaction(expTx);
        insertedTxCount++;

        const incTx: TransactionItem = new TransactionItem();
        incTx.transactionType = TransactionType.INCOME;
        incTx.categoryId = PreviewDataSeeder.findCategoryId(incomeCats, '工资', 0);
        incTx.accountId = bankId;
        incTx.amount = PreviewDataSeeder.randomMoney(11500, 14800);
        incTx.note = `${m}月薪资发放`;
        incTx.occurredAt = PreviewDataSeeder.buildTimestamp(curYear, m, 15);
        await repo.saveTransaction(incTx);
        insertedTxCount++;
      }
    }

    const lastYear: number = curYear - 1;
    const lastYearMonths: number[] = [3, 6, 9, curMonth];
    for (let i: number = 0; i < lastYearMonths.length; i++) {
      const m: number = lastYearMonths[i];
      const expTx: TransactionItem = new TransactionItem();
      const tpl: ExpenseSampleTemplate = EXPENSE_TEMPLATES[(i + 3) % EXPENSE_TEMPLATES.length];
      expTx.transactionType = TransactionType.EXPENSE;
      expTx.categoryId = PreviewDataSeeder.findCategoryId(expenseCats, tpl.categoryKeyword, i % expenseCats.length);
      expTx.accountId = bankId;
      expTx.amount = PreviewDataSeeder.randomMoney(1400, 3500);
      expTx.note = `${lastYear}年${m}月消费记录`;
      expTx.occurredAt = PreviewDataSeeder.buildTimestamp(lastYear, m, PreviewDataSeeder.randomInt(6, 24));
      await repo.saveTransaction(expTx);
      insertedTxCount++;

      const incTx: TransactionItem = new TransactionItem();
      incTx.transactionType = TransactionType.INCOME;
      incTx.categoryId = PreviewDataSeeder.findCategoryId(incomeCats, '工资', 0);
      incTx.accountId = bankId;
      incTx.amount = PreviewDataSeeder.randomMoney(10500, 13600);
      incTx.note = `${lastYear}年${m}月薪资`;
      incTx.occurredAt = PreviewDataSeeder.buildTimestamp(lastYear, m, 15);
      await repo.saveTransaction(incTx);
      insertedTxCount++;
    }

    // 5) 设置当月总预算 + 4 项分类专项预算
    await repo.saveBudget(curYear, curMonth, 0, 6000);
    let savedBudgetCount: number = 1;
    for (let i: number = 0; i < BRANCH_BUDGET_SPECS.length; i++) {
      const spec: BranchBudgetSpec = BRANCH_BUDGET_SPECS[i];
      const catId: number = PreviewDataSeeder.findCategoryId(expenseCats, spec.keyword, i);
      await repo.saveBudget(curYear, curMonth, catId, spec.amount);
      savedBudgetCount++;
    }

    // 6) 若尚无周期固定账单，补充 4 条代表性规则（含等额本金逐期递减房贷）
    const existingRules: RecurringRuleItem[] = await repo.getRecurringRules();
    let savedRecurringCount: number = 0;
    if (existingRules.length === 0) {
      const rentRule: RecurringRuleItem = new RecurringRuleItem();
      rentRule.title = '房租水电';
      rentRule.transactionType = TransactionType.EXPENSE;
      rentRule.amount = 2600;
      rentRule.categoryId = PreviewDataSeeder.findCategoryId(expenseCats, '居住', 4);
      rentRule.accountId = bankId;
      rentRule.note = '每月固定房租';
      rentRule.frequency = RecurringFrequency.MONTHLY;
      rentRule.dayOfPeriod = 10;
      rentRule.enabled = true;
      rentRule.nextRunAt = DateUtils.computeNextRecurringRun(RecurringFrequency.MONTHLY, 10, Date.now(), false);
      await repo.saveRecurringRule(rentRule);
      savedRecurringCount++;

      const salaryRule: RecurringRuleItem = new RecurringRuleItem();
      salaryRule.title = '月薪发放';
      salaryRule.transactionType = TransactionType.INCOME;
      salaryRule.amount = 14200;
      salaryRule.categoryId = PreviewDataSeeder.findCategoryId(incomeCats, '工资', 0);
      salaryRule.accountId = bankId;
      salaryRule.note = '公司固定月薪';
      salaryRule.frequency = RecurringFrequency.MONTHLY;
      salaryRule.dayOfPeriod = 15;
      salaryRule.enabled = true;
      salaryRule.nextRunAt = DateUtils.computeNextRecurringRun(RecurringFrequency.MONTHLY, 15, Date.now(), false);
      await repo.saveRecurringRule(salaryRule);
      savedRecurringCount++;

      const subRule: RecurringRuleItem = new RecurringRuleItem();
      subRule.title = '影音会员订阅';
      subRule.transactionType = TransactionType.EXPENSE;
      subRule.amount = 38;
      subRule.categoryId = PreviewDataSeeder.findCategoryId(expenseCats, '娱乐', 6);
      subRule.accountId = alipayId;
      subRule.note = '连续包月会员';
      subRule.frequency = RecurringFrequency.MONTHLY;
      subRule.dayOfPeriod = 25;
      subRule.enabled = true;
      subRule.nextRunAt = DateUtils.computeNextRecurringRun(RecurringFrequency.MONTHLY, 25, Date.now(), false);
      await repo.saveRecurringRule(subRule);
      savedRecurringCount++;

      const loanRule: RecurringRuleItem = new RecurringRuleItem();
      loanRule.title = '房贷等额本金';
      loanRule.transactionType = TransactionType.EXPENSE;
      loanRule.amount = 4860;
      loanRule.amountStep = 12.5;
      loanRule.totalCount = 240;
      loanRule.remainingCount = 198;
      loanRule.categoryId = PreviewDataSeeder.findCategoryId(expenseCats, '居住', 4);
      loanRule.accountId = bankId;
      loanRule.note = '示例等额本金房贷（可测试编辑与期数递减）';
      loanRule.frequency = RecurringFrequency.MONTHLY;
      loanRule.dayOfPeriod = 20;
      loanRule.enabled = true;
      loanRule.nextRunAt = DateUtils.computeNextRecurringRun(RecurringFrequency.MONTHLY, 20, Date.now(), false);
      await repo.saveRecurringRule(loanRule);
      savedRecurringCount++;
    }

    return {
      transactionCount: insertedTxCount,
      budgetCount: savedBudgetCount,
      recurringCount: savedRecurringCount
    };
  }
}
