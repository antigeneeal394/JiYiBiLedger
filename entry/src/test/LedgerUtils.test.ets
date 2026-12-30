import { describe, it, expect } from '@ohos/hypium';
import {
  AppearanceMode,
  ResolvedThemeTokens,
  ThemeManager,
  ThemePaletteId,
  TimeSlotInfo
} from '../main/ets/common/theme/ThemeManager';
import { BackupSnapshot, BackupUtils } from '../main/ets/common/utils/BackupUtils';
import { CalculatorUtils } from '../main/ets/common/utils/CalculatorUtils';
import { CsvFormatter, CsvTransactionRow } from '../main/ets/common/utils/CsvFormatter';
import { CsvImportParser, ParsedCsvBatch } from '../main/ets/common/utils/CsvImportParser';
import { DateUtils, TimeRange } from '../main/ets/common/utils/DateUtils';
import { CurrencyOptionMeta, ExchangeRateManager } from '../main/ets/common/utils/ExchangeRateManager';
import { FeedbackHelper } from '../main/ets/common/utils/FeedbackHelper';
import { FormatUtils } from '../main/ets/common/utils/FormatUtils';
import { IconRegistry } from '../main/ets/common/utils/IconRegistry';
import { AccountItem, AccountType } from '../main/ets/model/AccountModel';
import { BudgetItem } from '../main/ets/model/BudgetModel';
import { CategoryItem } from '../main/ets/model/CategoryModel';
import {
  calculateEqualPrincipal,
  CalendarDayCell,
  EqualPrincipalCalcResult,
  RecurringFrequency,
  RecurringRuleItem
} from '../main/ets/model/RecurringModel';
import { getTransactionTypeLabel, TransactionItem, TransactionType } from '../main/ets/model/TransactionModel';

export default function ledgerUtilsTest(): void {
  describe('JiYiBiLedgerCoreUtilsTest', () => {
    it('calculator_evaluates_addition_subtraction_and_float_precision', 0, () => {
      expect(CalculatorUtils.evaluate('0.1+0.2')).assertEqual(0.3);
      expect(CalculatorUtils.evaluate('35.5+12.8-5.3')).assertEqual(43);
      expect(CalculatorUtils.evaluate('10-99')).assertEqual(0);
      expect(CalculatorUtils.evaluateToString('12.50+7.50')).assertEqual('20');
      expect(CalculatorUtils.evaluateToString('10+2.35')).assertEqual('12.35');
      expect(CalculatorUtils.hasPendingOperator('12+3')).assertTrue();
      expect(CalculatorUtils.hasPendingOperator('12.34')).assertFalse();
      expect(CalculatorUtils.hasPendingOperator('-12')).assertFalse();
    });

    it('calculator_key_append_prevents_invalid_decimals_and_ops', 0, () => {
      let expr: string = '0';
      expr = CalculatorUtils.appendKey(expr, '1');
      expr = CalculatorUtils.appendKey(expr, '2');
      expr = CalculatorUtils.appendKey(expr, '.');
      expr = CalculatorUtils.appendKey(expr, '3');
      expr = CalculatorUtils.appendKey(expr, '4');
      // 超过两位小数会被忽略
      expr = CalculatorUtils.appendKey(expr, '5');
      expect(expr).assertEqual('12.34');

      // 连续切换运算符覆盖最后一个运算符
      expr = CalculatorUtils.appendKey(expr, '+');
      expr = CalculatorUtils.appendKey(expr, '-');
      expect(expr).assertEqual('12.34-');

      // 运算符后输入小数点自动补零
      expect(CalculatorUtils.appendKey('12+', '.')).assertEqual('12+0.');
      // 段内前导零替换
      expect(CalculatorUtils.appendKey('12+0', '5')).assertEqual('12+5');

      expr = CalculatorUtils.appendKey(expr, 'BACKSPACE');
      expect(expr).assertEqual('12.34');
      expect(CalculatorUtils.appendKey(expr, 'AC')).assertEqual('0');
    });

    it('calculator_formats_default_two_decimals_and_active_input', 0, () => {
      // 默认与清零状态固定显示两位小数 0.00
      expect(CalculatorUtils.formatDisplayExpression('0', true)).assertEqual('0.00');
      expect(CalculatorUtils.formatDisplayExpression('0', false)).assertEqual('0.00');
      expect(CalculatorUtils.formatDisplayExpression('', true)).assertEqual('0.00');
      // 编辑回显与等号求值完成态补齐两位小数
      expect(CalculatorUtils.formatDisplayExpression('50', true)).assertEqual('50.00');
      expect(CalculatorUtils.formatDisplayExpression('12.5', true)).assertEqual('12.50');
      expect(CalculatorUtils.formatDisplayExpression('12.34', true)).assertEqual('12.34');
      // 主动录入过程中保持原样回显，确保小数点与加减算式清晰可见
      expect(CalculatorUtils.formatDisplayExpression('65', false)).assertEqual('65');
      expect(CalculatorUtils.formatDisplayExpression('65.', false)).assertEqual('65.');
      expect(CalculatorUtils.formatDisplayExpression('65.5', false)).assertEqual('65.5');
      expect(CalculatorUtils.formatDisplayExpression('12+8', false)).assertEqual('12+8');
      expect(CalculatorUtils.formatDisplayExpression('12+8', true)).assertEqual('12+8');
    });

    it('format_currency_rounding_and_masking', 0, () => {
      expect(FormatUtils.roundCurrency(680.555)).assertEqual(680.56);
      expect(FormatUtils.roundCurrency(-680.555)).assertEqual(-680.56);
      expect(FormatUtils.roundCurrency(NaN)).assertEqual(0);
      expect(FormatUtils.formatNumber(12345.6)).assertEqual('12,345.60');
      expect(FormatUtils.formatCurrency(98.5, '¥', false)).assertEqual('¥98.50');
      expect(FormatUtils.formatCurrency(-680, '¥', false)).assertEqual('-¥680.00');
      expect(FormatUtils.formatCurrency(9999, '¥', true)).assertEqual('¥****');
      expect(FormatUtils.formatCompact(12500)).assertEqual('1.3万');
      expect(FormatUtils.formatPercent(0.256)).assertEqual('25.6%');
      expect(FormatUtils.parseAmount(' 1,234.567 ')).assertEqual(1234.57);
      expect(FormatUtils.parseAmount('-1,200.50')).assertEqual(-1200.5);
    });

    it('date_utils_month_ranges_leap_years_and_remaining_days', 0, () => {
      expect(DateUtils.formatYearMonth(2026, 3)).assertEqual('2026-03');
      expect(DateUtils.getDaysInMonth(2024, 2)).assertEqual(29);
      expect(DateUtils.getDaysInMonth(2026, 2)).assertEqual(28);
      const range: TimeRange = DateUtils.getMonthRange(2026, 12);
      expect(range.endMs > range.startMs).assertTrue();
      const midMonth: number = new Date(2026, 11, 20, 10, 0, 0).getTime();
      expect(DateUtils.getRemainingDaysInMonth(2026, 12, midMonth)).assertEqual(12);
      expect(DateUtils.getRemainingDaysInMonth(2026, 11, midMonth)).assertEqual(0);
      expect(DateUtils.getRemainingDaysInMonth(2027, 1, midMonth)).assertEqual(31);
    });

    it('date_utils_calendar_recurring_and_flexible_parse', 0, () => {
      const refMs: number = new Date(2026, 11, 15, 10, 30, 0).getTime();

      // 周期账单跨年推进（12月15日后，每月5日应推到次年1月5日）
      const nextMonthly: number = DateUtils.computeNextRecurringRun(RecurringFrequency.MONTHLY, 5, refMs, false);
      expect(DateUtils.formatDateKey(nextMonthly)).assertEqual('2027-01-05');

      const nextDaily: number = DateUtils.computeNextRecurringRun(RecurringFrequency.DAILY, 1, refMs, false);
      expect(DateUtils.formatDateKey(nextDaily)).assertEqual('2026-12-16');

      // 月历网格应为 7 的整数倍并准确填充当日金额
      const expMap: Map<string, number> = new Map<string, number>();
      expMap.set('2026-12-15', 88.5);
      const incMap: Map<string, number> = new Map<string, number>();
      incMap.set('2026-12-15', 5000);
      const cntMap: Map<string, number> = new Map<string, number>();
      cntMap.set('2026-12-15', 2);
      const cells: CalendarDayCell[] = DateUtils.buildMonthCalendarCells(2026, 12, expMap, incMap, cntMap, '2026-12-15');
      expect(cells.length % 7).assertEqual(0);
      let foundToday: boolean = false;
      for (let i: number = 0; i < cells.length; i++) {
        if (cells[i].dateKey === '2026-12-15') {
          foundToday = true;
          expect(cells[i].isToday).assertTrue();
          expect(cells[i].expense).assertEqual(88.5);
          expect(cells[i].income).assertEqual(5000);
          expect(cells[i].count).assertEqual(2);
        }
      }
      expect(foundToday).assertTrue();

      // 宽松日期解析
      expect(DateUtils.formatFullDateTime(DateUtils.parseFlexibleDateTime('2026-12-14 09:05:33'))).assertEqual('2026-12-14 09:05');
      expect(DateUtils.formatDateKey(DateUtils.parseFlexibleDateTime('2026/12/01'))).assertEqual('2026-12-01');
      expect(DateUtils.formatDateKey(DateUtils.parseFlexibleDateTime('2024-02-29'))).assertEqual('2024-02-29');
      expect(DateUtils.parseFlexibleDateTime('2026-02-31')).assertEqual(0);
      expect(DateUtils.parseFlexibleDateTime('2026-04-31')).assertEqual(0);
      expect(DateUtils.parseFlexibleDateTime('invalid-date')).assertEqual(0);
    });

    it('csv_formatter_escapes_commas_quotes_and_newlines_with_bom', 0, () => {
      const rows: CsvTransactionRow[] = [
        {
          dateTime: '2026-12-14 12:30',
          typeLabel: '支出',
          categoryName: '餐饮',
          accountName: '微信零钱',
          toAccountName: '',
          amount: '38.50',
          note: '午餐, "特惠套餐"'
        },
        {
          dateTime: '2026-12-14 14:00',
          typeLabel: '转账',
          categoryName: '账户互转',
          accountName: '工资储蓄卡',
          toAccountName: '支付宝',
          amount: '1000.00',
          note: '第一行\n第二行'
        }
      ];
      const csv: string = CsvFormatter.buildCsvContent(rows);
      expect(csv.startsWith('\uFEFF日期时间,类型,分类,账户,转入账户,金额,备注')).assertTrue();
      expect(csv.indexOf('"午餐, ""特惠套餐"""') > 0).assertTrue();
      expect(csv.indexOf('"第一行\n第二行"') > 0).assertTrue();
    });

    it('backup_utils_roundtrip_and_strict_validation', 0, () => {
      const acc: AccountItem = new AccountItem();
      acc.id = 1;
      acc.name = '微信零钱';
      acc.accountType = AccountType.WECHAT;
      acc.balance = 1234.56;

      const cat: CategoryItem = new CategoryItem();
      cat.id = 1;
      cat.name = '餐饮';
      cat.transactionType = TransactionType.EXPENSE;
      cat.isPreset = true;

      const budget: BudgetItem = new BudgetItem();
      budget.id = 1;
      budget.yearMonth = '2026-12';
      budget.categoryId = 0;
      budget.amount = 3000;

      const tx: TransactionItem = new TransactionItem();
      tx.id = 10;
      tx.transactionType = TransactionType.EXPENSE;
      tx.amount = 42.5;
      tx.categoryId = 1;
      tx.accountId = 1;
      tx.note = '拉面';
      tx.occurredAt = 1765700000000;

      const rule: RecurringRuleItem = new RecurringRuleItem();
      rule.id = 3;
      rule.title = '等额本金房贷';
      rule.amount = 5416.67;
      rule.amountStep = 10.42;
      rule.totalCount = 240;
      rule.remainingCount = 180;
      rule.categoryId = 1;
      rule.accountId = 1;
      rule.frequency = RecurringFrequency.MONTHLY;
      rule.dayOfPeriod = 5;
      rule.nextRunAt = 1767574800000;

      const snapshot: BackupSnapshot = BackupUtils.createSnapshot([acc], [cat], [budget], [tx], [rule], 1765700100000);
      const serialized: string = BackupUtils.serializeBackup(snapshot);
      const parsed: BackupSnapshot = BackupUtils.parseBackup(serialized);

      expect(parsed.schemaVersion).assertEqual(3);
      expect(parsed.accounts.length).assertEqual(1);
      expect(parsed.accounts[0].balance).assertEqual(1234.56);
      expect(parsed.transactions.length).assertEqual(1);
      expect(parsed.transactions[0].note).assertEqual('拉面');
      expect(parsed.recurringRules.length).assertEqual(1);
      expect(parsed.recurringRules[0].title).assertEqual('等额本金房贷');
      expect(parsed.recurringRules[0].amountStep).assertEqual(10.42);
      expect(parsed.recurringRules[0].totalCount).assertEqual(240);
      expect(parsed.recurringRules[0].remainingCount).assertEqual(180);

      let threwMalformed: boolean = false;
      try {
        BackupUtils.parseBackup('{not valid json');
      } catch (_err) {
        threwMalformed = true;
      }
      expect(threwMalformed).assertTrue();

      let threwEmptyAccounts: boolean = false;
      try {
        BackupUtils.parseBackup('{"accounts":[],"categories":[{"id":1,"name":"餐饮"}],"budgets":[],"transactions":[]}');
      } catch (_err) {
        threwEmptyAccounts = true;
      }
      expect(threwEmptyAccounts).assertTrue();
    });

    it('csv_import_parser_supports_standard_wechat_and_alipay_statements', 0, () => {
      // 1. 记一笔账标准 CSV（含引号与换行）
      const standardCsv: string = '\uFEFF日期时间,类型,分类,账户,转入账户,金额,备注\n' +
        '2026-12-14 12:30,支出,餐饮,微信零钱,,38.50,"午餐, ""特惠"""\n' +
        '2026-12-14 14:00,转账,账户互转,工资储蓄卡,支付宝,500.00,"备注\n换行的"';
      const stdBatch: ParsedCsvBatch = CsvImportParser.parseStatement(standardCsv);
      expect(stdBatch.detectedSource).assertEqual('记一笔账标准 CSV');
      expect(stdBatch.rows.length).assertEqual(2);
      expect(stdBatch.rows[0].amount).assertEqual(38.5);
      expect(stdBatch.rows[0].note).assertEqual('午餐, "特惠"');
      expect(stdBatch.rows[1].transactionType).assertEqual(TransactionType.TRANSFER);

      // 2. 微信支付账单（含顶部说明行、¥ 符号、退款过滤）
      const wechatCsv: string =
        '微信支付账单明细,,,,,,,,\n' +
        '----------------------微信支付账单明细列表--------------------\n' +
        '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注\n' +
        '2026-12-14 08:45:12,商户消费,瑞幸咖啡,生椰拿铁,支出,¥18.90,零钱,支付成功,1001,2001,/\n' +
        '2026-12-14 09:00:00,商户消费,测试商家,已退订单,支出,¥99.00,零钱,已全额退款,1002,2002,/\n' +
        '2026-12-14 10:15:00,微信红包,好友A,/,收入,¥66.00,/,已存入零钱,1003,2003,/';
      const wxBatch: ParsedCsvBatch = CsvImportParser.parseStatement(wechatCsv);
      expect(wxBatch.detectedSource).assertEqual('微信支付账单');
      expect(wxBatch.rows.length).assertEqual(2);
      expect(wxBatch.skippedInvalidCount).assertEqual(1);
      expect(wxBatch.rows[0].amount).assertEqual(18.9);
      expect(CsvImportParser.inferCategoryName(TransactionType.EXPENSE, '', wxBatch.rows[0].note)).assertEqual('饮品零食');
      expect(wxBatch.rows[1].transactionType).assertEqual(TransactionType.INCOME);

      // 3. 支付宝账单（含不计收支与交易关闭过滤）
      const alipayCsv: string =
        '支付宝交易记录明细查询\n' +
        '交易时间,交易分类,交易对方,对方账号,商品说明,收/支,金额,收/付款方式,交易状态,交易订单号,商家订单号,备注\n' +
        '2026-12-14 19:20:05,交通出行,滴滴出行,didi,快车行程,支出,24.60,余额宝,交易成功,A1,B1,\n' +
        '2026-12-14 19:25:00,投资理财,余额宝,yeb,转入,不计收支,1000.00,银行卡,交易成功,A2,B2,\n' +
        '2026-12-14 19:30:00,日用百货,淘宝,tb,未付款,支出,50.00,支付宝,交易关闭,A3,B3,';
      const aliBatch: ParsedCsvBatch = CsvImportParser.parseStatement(alipayCsv);
      expect(aliBatch.detectedSource).assertEqual('支付宝账单');
      expect(aliBatch.rows.length).assertEqual(1);
      expect(aliBatch.skippedInvalidCount).assertEqual(2);
      expect(CsvImportParser.inferCategoryName(TransactionType.EXPENSE, aliBatch.rows[0].categoryHint, aliBatch.rows[0].note))
        .assertEqual('交通出行');

      // 4. 分钟级去重指纹
      const fp1: string = CsvImportParser.buildFingerprint(
        DateUtils.parseFlexibleDateTime('2026-12-14 12:30:00'),
        TransactionType.EXPENSE,
        38.5,
        '午餐'
      );
      const fp2: string = CsvImportParser.buildFingerprint(
        DateUtils.parseFlexibleDateTime('2026-12-14 12:30:45'),
        TransactionType.EXPENSE,
        38.50,
        ' 午餐 '
      );
      expect(fp1).assertEqual(fp2);
    });

    it('icon_registry_normalizes_canonical_keys_and_legacy_emojis', 0, () => {
      // 标准矢量图标键原样保留
      expect(IconRegistry.normalizeKey('ic_cat_food')).assertEqual('ic_cat_food');
      expect(IconRegistry.normalizeKey('ic_acc_wechat')).assertEqual('ic_acc_wechat');
      expect(IconRegistry.normalizeKey('ic_ui_palette')).assertEqual('ic_ui_palette');

      // 历史数据库与备份 Emoji 自动无损兼容映射
      expect(IconRegistry.normalizeKey('🍜')).assertEqual('ic_cat_food');
      expect(IconRegistry.normalizeKey('☕')).assertEqual('ic_cat_drink');
      expect(IconRegistry.normalizeKey('🚇')).assertEqual('ic_cat_transport');
      expect(IconRegistry.normalizeKey('💚')).assertEqual('ic_acc_wechat');
      expect(IconRegistry.normalizeKey('💙')).assertEqual('ic_acc_alipay');
      expect(IconRegistry.normalizeKey('💳')).assertEqual('ic_acc_credit');
      expect(IconRegistry.normalizeKey('🎯')).assertEqual('ic_ui_budget');
      expect(IconRegistry.normalizeKey('🔁')).assertEqual('ic_ui_transfer');
      expect(IconRegistry.normalizeKey('⇄')).assertEqual('ic_ui_transfer');

      // 空串与未知输入安全降级
      expect(IconRegistry.normalizeKey('')).assertEqual('ic_cat_bill');
      expect(IconRegistry.normalizeKey('   ')).assertEqual('ic_cat_bill');
      expect(IconRegistry.normalizeKey('unknown_emoji')).assertEqual('ic_cat_bill');
    });

    it('theme_manager_resolves_palettes_time_slots_and_appearance_modes', 0, () => {
      // 1. 四时段划分验证（晨曦 05-09 / 晴昼 10-16 / 暮霞 17-20 / 星夜 21-04）
      const dawnSlot: TimeSlotInfo = ThemeManager.getTimeSlotForHour(7);
      const daySlot: TimeSlotInfo = ThemeManager.getTimeSlotForHour(13);
      const duskSlot: TimeSlotInfo = ThemeManager.getTimeSlotForHour(18);
      const nightSlot: TimeSlotInfo = ThemeManager.getTimeSlotForHour(23);
      const lateNightSlot: TimeSlotInfo = ThemeManager.getTimeSlotForHour(3);
      expect(dawnSlot.slotId).assertEqual('dawn');
      expect(daySlot.slotId).assertEqual('day');
      expect(duskSlot.slotId).assertEqual('dusk');
      expect(nightSlot.slotId).assertEqual('night');
      expect(lateNightSlot.slotId).assertEqual('night');

      // 2. 跟随时间深浅色边界验证（06:00-18:59 浅色，19:00-05:59 深色）
      expect(ThemeManager.isNightHourForDarkMode(5)).assertTrue();
      expect(ThemeManager.isNightHourForDarkMode(6)).assertFalse();
      expect(ThemeManager.isNightHourForDarkMode(18)).assertFalse();
      expect(ThemeManager.isNightHourForDarkMode(19)).assertTrue();

      // 3. 随时间流转动态配色在四个时段生成不同主色
      const tDawn: number = new Date(2026, 11, 15, 7, 30, 0).getTime();
      const tDay: number = new Date(2026, 11, 15, 14, 0, 0).getTime();
      const tDusk: number = new Date(2026, 11, 15, 18, 30, 0).getTime();
      const tNight: number = new Date(2026, 11, 15, 22, 0, 0).getTime();

      const tokDawn: ResolvedThemeTokens = ThemeManager.resolve(ThemePaletteId.AUTO_TIME, AppearanceMode.AUTO_TIME, false, tDawn);
      const tokDay: ResolvedThemeTokens = ThemeManager.resolve(ThemePaletteId.AUTO_TIME, AppearanceMode.AUTO_TIME, false, tDay);
      const tokDusk: ResolvedThemeTokens = ThemeManager.resolve(ThemePaletteId.AUTO_TIME, AppearanceMode.AUTO_TIME, false, tDusk);
      const tokNight: ResolvedThemeTokens = ThemeManager.resolve(ThemePaletteId.AUTO_TIME, AppearanceMode.AUTO_TIME, false, tNight);

      expect(tokDawn.isDark).assertFalse();
      expect(tokDawn.effectivePaletteKey).assertEqual('dawn');
      expect(tokDay.effectivePaletteKey).assertEqual(ThemePaletteId.OCEAN);
      expect(tokDusk.effectivePaletteKey).assertEqual(ThemePaletteId.SUNSET);
      expect(tokNight.isDark).assertTrue();
      expect(tokNight.effectivePaletteKey).assertEqual('night');
      expect(tokDawn.primary !== tokDay.primary).assertTrue();
      expect(tokDay.primary !== tokDusk.primary).assertTrue();
      expect(tokDusk.primary !== tokNight.primary).assertTrue();

      // 4. 固定配色在浅色/深色模式下具备独立对比度色阶，且外观模式优先级准确
      const oceanLight: ResolvedThemeTokens = ThemeManager.resolve(ThemePaletteId.OCEAN, AppearanceMode.LIGHT, true, tNight);
      const oceanDark: ResolvedThemeTokens = ThemeManager.resolve(ThemePaletteId.OCEAN, AppearanceMode.DARK, false, tDay);
      const oceanSysDark: ResolvedThemeTokens = ThemeManager.resolve(ThemePaletteId.OCEAN, AppearanceMode.SYSTEM, true, tDay);
      expect(oceanLight.isDark).assertFalse();
      expect(oceanDark.isDark).assertTrue();
      expect(oceanSysDark.isDark).assertTrue();
      expect(oceanLight.primary !== oceanDark.primary).assertTrue();
      expect(oceanLight.primarySoft !== oceanDark.primarySoft).assertTrue();
    });

    it('equal_principal_loan_calculator_computes_accurate_payments', 0, () => {
      // 120万、年利率 3.6%（月利率 0.3%）、240 期（20年）等额本金：
      // 月还本金 = 5000.00，首期利息 = 3600.00 -> 首期应还 = 8600.00
      // 每月递减 = 5000 * 0.003 = 15.00
      // 总利息 = (240 + 1) * 1200000 * 0.003 / 2 = 433800.00
      const res: EqualPrincipalCalcResult | null = calculateEqualPrincipal(1200000, 3.6, 240);
      expect(res !== null).assertTrue();
      if (res !== null) {
        expect(res.monthlyPrincipal).assertEqual(5000);
        expect(res.firstPayment).assertEqual(8600);
        expect(res.monthlyDecrease).assertEqual(15);
        expect(res.totalInterest).assertEqual(433800);
      }

      // 0% 免息分期：12000 元分 12 期 -> 首期 1000，递减 0，总息 0
      const zeroRate: EqualPrincipalCalcResult | null = calculateEqualPrincipal(12000, 0, 12);
      expect(zeroRate !== null).assertTrue();
      if (zeroRate !== null) {
        expect(zeroRate.firstPayment).assertEqual(1000);
        expect(zeroRate.monthlyDecrease).assertEqual(0);
        expect(zeroRate.totalInterest).assertEqual(0);
      }

      // 非法输入拦截
      expect(calculateEqualPrincipal(0, 3.6, 240) === null).assertTrue();
      expect(calculateEqualPrincipal(100000, -1, 12) === null).assertTrue();
      expect(calculateEqualPrincipal(100000, 3.6, 0) === null).assertTrue();
    });

    it('third_pass_audit_edge_cases', 0, () => {
      // 1. 财务浮点半入精确度
      expect(FormatUtils.roundCurrency(35.855)).assertEqual(35.86);

      // 2. CalculatorUtils 非法运算符拦截与超限数字钳制
      expect(CalculatorUtils.evaluate('10*5')).assertEqual(0);
      expect(CalculatorUtils.evaluate('9999999999999')).assertEqual(999999999999.99);

      // 3. DateUtils 非法时间拦截、UTC Z 与 ISO 时区偏移解析
      expect(DateUtils.parseFlexibleDateTime('2026-12-25 25:00') === 0).assertTrue();
      expect(DateUtils.parseFlexibleDateTime('2026-12-25T08:30:00Z')).assertEqual(Date.UTC(2026, 11, 25, 8, 30, 0));
      expect(DateUtils.parseFlexibleDateTime('2026-12-25T16:30:00+08:00')).assertEqual(Date.UTC(2026, 11, 25, 8, 30, 0));

      // 4. CsvImportParser：天猫归类日用购物、旧版支付宝表头、微信部分退款保留、JP¥/₩、热狗与未闭合引号抛错
      expect(CsvImportParser.inferCategoryName(TransactionType.EXPENSE, '', '天猫超市订单')).assertEqual('日用购物');
      expect(CsvImportParser.inferCategoryName(TransactionType.EXPENSE, '', '热狗面包')).assertEqual('餐饮');
      const oldAlipayCsv: string =
        '支付宝交易记录明细查询\n' +
        '交易创建时间,交易分类,交易对方,对方账号,商品说明,收/支,金额（元）,收/付款方式,交易状态,交易号,商家订单号,备注\n' +
        '2026-12-14 11:20:00,日用百货,天猫,tmall,纸巾,支出,29.90,支付宝,交易成功,OLD1,B1,';
      const oldAliBatch: ParsedCsvBatch = CsvImportParser.parseStatement(oldAlipayCsv);
      expect(oldAliBatch.detectedSource).assertEqual('支付宝账单');
      expect(oldAliBatch.rows.length).assertEqual(1);
      expect(oldAliBatch.rows[0].amount).assertEqual(29.9);
      const partialRefundWx: string =
        '微信支付账单明细,,,,,,,,\n' +
        '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注\n' +
        '2026-12-14 10:00:00,商户消费,测试店,零食,支出,JP¥1280,零钱,已退款(￥20.00),W1,M1,';
      expect(CsvImportParser.parseStatement(partialRefundWx).rows.length).assertEqual(1);

      let threwUnclosedQuote: boolean = false;
      try {
        CsvImportParser.parseCsvRows('a,b\n"unclosed,value');
      } catch (_err) {
        threwUnclosedQuote = true;
      }
      expect(threwUnclosedQuote).assertTrue();

      // 5. FeedbackHelper emoji 代理对安全截断与离线反馈导出文件名生成
      const emojiTitle: string = FeedbackHelper.buildIssueTitle('问题', '😀'.repeat(60));
      expect(emojiTitle.length > 0).assertTrue();
      expect(/[\uD800-\uDBFF](?![\uDC00-\uDFFF])/.test(emojiTitle)).assertFalse();
      const exportName: string = FeedbackHelper.buildExportFileName(new Date(2026, 11, 30, 9, 0, 0).getTime());
      expect(exportName).assertEqual('记一笔账_反馈报告_20261230.txt');

      // 6. BackupUtils 拒绝重复 ID 与未来 schemaVersion（避免 ArkTS 无类型对象字面量）
      let threwDupId: boolean = false;
      try {
        BackupUtils.parseBackup(
          '{"schemaVersion":3,"accounts":[{"id":1,"name":"A","balance":0},{"id":1,"name":"B","balance":0}],"categories":[{"id":1,"name":"餐饮"}],"budgets":[],"transactions":[]}'
        );
      } catch (_err) {
        threwDupId = true;
      }
      expect(threwDupId).assertTrue();

      let threwFutureSchema: boolean = false;
      try {
        BackupUtils.parseBackup(
          '{"schemaVersion":99,"accounts":[{"id":1,"name":"A","balance":0}],"categories":[{"id":1,"name":"餐饮"}],"budgets":[],"transactions":[]}'
        );
      } catch (_err) {
        threwFutureSchema = true;
      }
      expect(threwFutureSchema).assertTrue();

      // 7. ExchangeRateManager 外币标签替换、剥离与未知币种归零
      const usdMeta: CurrencyOptionMeta = ExchangeRateManager.getByCode('USD');
      const replacedNote: string = ExchangeRateManager.appendForeignAmountToNote('午餐 · 原币 $10', 100, usdMeta);
      expect(replacedNote).assertEqual('午餐 · 原币 $100');
      expect(ExchangeRateManager.stripForeignAmountTag(replacedNote)).assertEqual('午餐');
      expect(ExchangeRateManager.stripForeignAmountTag('午餐 · 原币 $10 · 报销')).assertEqual('午餐 · 报销');
      expect(ExchangeRateManager.stripForeignAmountTag('原币 $10')).assertEqual('');
      expect(ExchangeRateManager.convertAmount(100, 'XYZ', 'CNY')).assertEqual(0);
      expect(FormatUtils.parseAmount('1,2,3')).assertEqual(0);
      expect(FormatUtils.parseAmount('1,234.56')).assertEqual(1234.56);

      // 8. 第四轮边界断言：ThemeManager NaN 时段、IconRegistry 未知 ic_* 兜底与未知账单类型文案
      const nanSlot: TimeSlotInfo = ThemeManager.getTimeSlotForHour(Number.NaN);
      expect(nanSlot.slotId.length > 0).assertTrue();
      const nanTokens: ResolvedThemeTokens = ThemeManager.resolve(
        ThemePaletteId.AUTO_TIME,
        AppearanceMode.AUTO_TIME,
        false,
        Number.NaN
      );
      expect(nanTokens.primary.startsWith('#')).assertTrue();
      expect(IconRegistry.normalizeKey('ic_not_exists')).assertEqual('ic_cat_bill');
      expect(getTransactionTypeLabel(99)).assertEqual('未知');
      expect(getTransactionTypeLabel(TransactionType.TRANSFER)).assertEqual('转账');
    });
  });
}

