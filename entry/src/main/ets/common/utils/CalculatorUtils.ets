import { FormatUtils } from './FormatUtils';

/**
 * 记账专用加减法计算器键盘工具
 * 支持形如 "35.5+12.8-5" 的安全求值（不依赖 eval），兼容快速连续记账
 */
export class CalculatorUtils {
  private static readonly MAX_EXPR_LENGTH: number = 24;
  private static readonly MAX_INT_DIGITS: number = 12;
  private static readonly MAX_AMOUNT: number = 999999999999.99;

  /**
   * 检查表达式中是否包含待计算的加减运算符（不含首位负号）
   */
  public static hasPendingOperator(expression: string): boolean {
    if (expression.length <= 1) {
      return false;
    }
    for (let i: number = 1; i < expression.length; i++) {
      const ch: string = expression.charAt(i);
      if (ch === '+' || ch === '-') {
        return true;
      }
    }
    return false;
  }

  /**
   * 向当前输入表达式追加按键字符（数字、小数点、'+' 或 '-'）
   */
  public static appendKey(current: string, key: string): string {
    const expr: string = current.trim();

    if (key === 'AC' || key === 'C') {
      return '0';
    }

    if (key === 'BACKSPACE') {
      if (expr.length <= 1) {
        return '0';
      }
      return expr.substring(0, expr.length - 1);
    }

    if (key === '+' || key === '-') {
      if (expr.length === 0 || expr === '0') {
        return '0';
      }
      const lastChar: string = expr.charAt(expr.length - 1);
      if (lastChar === '+' || lastChar === '-') {
        return expr.substring(0, expr.length - 1) + key;
      }
      if (lastChar === '.') {
        return expr.substring(0, expr.length - 1) + key;
      }
      if (expr.length >= CalculatorUtils.MAX_EXPR_LENGTH) {
        return expr;
      }
      return expr + key;
    }

    if (key === '.') {
      const currentSegment: string = CalculatorUtils.getLastNumberSegment(expr);
      if (currentSegment.indexOf('.') >= 0) {
        return expr;
      }
      const lastChar: string = expr.length > 0 ? expr.charAt(expr.length - 1) : '';
      if (lastChar === '+' || lastChar === '-' || expr.length === 0) {
        if (expr.length + 2 > CalculatorUtils.MAX_EXPR_LENGTH) {
          return expr;
        }
        return expr + '0.';
      }
      if (expr.length >= CalculatorUtils.MAX_EXPR_LENGTH) {
        return expr;
      }
      return expr + '.';
    }

    // 数字键 0-9
    if (key.length === 1 && key >= '0' && key <= '9') {
      if (expr === '0') {
        return key;
      }
      const segment: string = CalculatorUtils.getLastNumberSegment(expr);
      const dotIndex: number = segment.indexOf('.');
      // 小数位最多保留两位（分）
      if (dotIndex >= 0 && segment.length - dotIndex - 1 >= 2) {
        return expr;
      }
      // 限制单段整数位数防止超过安全金额上限及产生科学计数法
      if (dotIndex < 0 && segment !== '0' && segment.length >= CalculatorUtils.MAX_INT_DIGITS) {
        return expr;
      }
      // 防止段内前导零（如 "+05" -> "+5"）
      if (segment === '0') {
        return expr.substring(0, expr.length - 1) + key;
      }
      if (expr.length >= CalculatorUtils.MAX_EXPR_LENGTH) {
        return expr;
      }
      return expr + key;
    }

    return expr;
  }

  /**
   * 安全求值加减表达式，结果精确到两位小数且限制在 [0, 999999999999.99]
   */
  public static evaluate(expression: string): number {
    const cleaned: string = expression.replace(/\s+/g, '');
    if (cleaned.length === 0) {
      return 0;
    }
    if (!/^[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[+-](?:\d+(?:\.\d*)?|\.\d+))*[+-]?$/.test(cleaned)) {
      return 0;
    }

    let total: number = 0;
    let currentSign: number = 1;
    let token: string = '';

    for (let i: number = 0; i < cleaned.length; i++) {
      const ch: string = cleaned.charAt(i);
      if ((ch === '+' || ch === '-') && i > 0) {
        if (token.length > 0) {
          const val: number = Number(token);
          if (Number.isFinite(val)) {
            total += currentSign * val;
          }
          token = '';
        }
        currentSign = ch === '+' ? 1 : -1;
      } else if (ch === '-' && i === 0) {
        currentSign = -1;
      } else if (ch === '+' && i === 0) {
        currentSign = 1;
      } else if ((ch >= '0' && ch <= '9') || ch === '.') {
        token += ch;
      }
    }

    if (token.length > 0) {
      const val: number = Number(token);
      if (Number.isFinite(val)) {
        total += currentSign * val;
      }
    }

    if (!Number.isFinite(total)) {
      return 0;
    }
    const clamped: number = Math.min(CalculatorUtils.MAX_AMOUNT, total);
    const rounded: number = FormatUtils.roundCurrency(clamped);
    return rounded > 0 ? rounded : 0;
  }

  /**
   * 求值并格式化为输入框回显字符串
   */
  public static evaluateToString(expression: string): string {
    const result: number = CalculatorUtils.evaluate(expression);
    if (result <= 0) {
      return '0';
    }
    const fixed: string = result.toFixed(2);
    if (fixed.endsWith('.00')) {
      return fixed.substring(0, fixed.length - 3);
    }
    if (fixed.endsWith('0')) {
      return fixed.substring(0, fixed.length - 1);
    }
    return fixed;
  }

  /**
   * 格式化金额展示文本：
   * - 默认/清零状态始终展示 "0.00"（保留两位小数）
   * - 处于编辑回显或刚完成等号求值（padToTwoDecimals = true）且不含加减运算符时，补齐两位小数（如 "50" -> "50.00"）
   * - 用户正在逐位录入数字、小数点或加减算式时原样展示，确保输入流畅不干扰
   */
  public static formatDisplayExpression(expression: string, padToTwoDecimals: boolean = false): string {
    const cleaned: string = expression.trim();
    if (cleaned.length === 0 || cleaned === '0') {
      return '0.00';
    }
    if (!padToTwoDecimals || CalculatorUtils.hasPendingOperator(cleaned) || cleaned.endsWith('.')) {
      return cleaned;
    }
    const val: number = CalculatorUtils.evaluate(cleaned);
    return val.toFixed(2);
  }

  private static getLastNumberSegment(expression: string): string {
    let lastOpIdx: number = -1;
    for (let i: number = expression.length - 1; i >= 0; i--) {
      const ch: string = expression.charAt(i);
      if (ch === '+' || ch === '-') {
        lastOpIdx = i;
        break;
      }
    }
    return expression.substring(lastOpIdx + 1);
  }
}
