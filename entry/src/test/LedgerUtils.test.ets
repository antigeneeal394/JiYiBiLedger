import { describe, it, expect } from '@ohos/hypium';
import { CalculatorUtils } from '../main/ets/common/utils/CalculatorUtils';
import { CsvFormatter, CsvTransactionRow } from '../main/ets/common/utils/CsvFormatter';
import { DateUtils, TimeRange } from '../main/ets/common/utils/DateUtils';
import { FormatUtils } from '../main/ets/common/utils/FormatUtils';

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
  });
}
