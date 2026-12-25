import { AppConstants } from '../constants/AppConstants';

/**
 * 金额、百分比与数值格式化工具
 */
export class FormatUtils {
  /**
   * 精确四舍五入至分（两位小数），规避 IEEE 754 浮点误差
   */
  public static roundCurrency(amount: number): number {
    if (!Number.isFinite(amount) || amount === 0) {
      return 0;
    }
    const sign: number = amount < 0 ? -1 : 1;
    const clampedAbs: number = Math.min(Math.abs(amount), 1e13);
    const scaled: number = clampedAbs * 100;
    const rounded: number = Math.floor(scaled + 0.5 + 1e-9) / 100;
    const result: number = sign * rounded;
    return result === 0 ? 0 : result;
  }

  /**
   * 格式化金额为千分位保留两位小数，如 1234.5 -> "1,234.50"
   */
  public static formatNumber(amount: number): string {
    const rounded: number = FormatUtils.roundCurrency(amount);
    const isNegative: boolean = rounded < 0;
    const absVal: number = Math.abs(rounded);
    const fixed: string = absVal.toFixed(2);
    const parts: string[] = fixed.split('.');
    const intPart: string = parts[0];
    const decPart: string = parts.length > 1 ? parts[1] : '00';

    let formattedInt: string = '';
    let count: number = 0;
    for (let i: number = intPart.length - 1; i >= 0; i--) {
      if (count > 0 && count % 3 === 0) {
        formattedInt = ',' + formattedInt;
      }
      formattedInt = intPart.charAt(i) + formattedInt;
      count++;
    }
    return isNegative ? `-${formattedInt}.${decPart}` : `${formattedInt}.${decPart}`;
  }

  /**
   * 格式化带币种符号的金额，支持隐私掩码模式
   */
  public static formatCurrency(
    amount: number,
    symbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL,
    hideAmount: boolean = false
  ): string {
    if (hideAmount) {
      return `${symbol}****`;
    }
    const rounded: number = FormatUtils.roundCurrency(amount);
    if (rounded < 0) {
      return `-${symbol}${FormatUtils.formatNumber(Math.abs(rounded))}`;
    }
    return `${symbol}${FormatUtils.formatNumber(rounded)}`;
  }

  /**
   * 格式化紧凑金额用于图表坐标（如 12500 -> "1.3万"）
   */
  public static formatCompact(amount: number): string {
    if (!Number.isFinite(amount) || amount === 0) {
      return '0';
    }
    const absVal: number = Math.abs(amount);
    const sign: string = amount < 0 ? '-' : '';
    if (absVal >= 10000) {
      return `${sign}${(absVal / 10000).toFixed(1)}万`;
    }
    if (absVal >= 1000) {
      return `${sign}${(absVal / 1000).toFixed(1)}k`;
    }
    return `${sign}${Math.round(absVal)}`;
  }

  /**
   * 格式化百分比（如 0.3456 -> "34.6%"）
   */
  public static formatPercent(ratio: number): string {
    if (!Number.isFinite(ratio) || ratio <= 0) {
      return '0.0%';
    }
    return `${(ratio * 100).toFixed(1)}%`;
  }

  /**
   * 安全解析金额输入（严格十进制校验，支持负余额，如信用卡欠款）
   */
  public static parseAmount(raw: string): number {
    const trimmed: string = raw.trim();
    if (trimmed.length === 0) {
      return 0;
    }
    if (trimmed.indexOf(',') >= 0 && !/^[+-]?\d{1,3}(?:,\d{3})+(?:\.\d+)?$/.test(trimmed)) {
      return 0;
    }
    const cleaned: string = trimmed.replace(/,/g, '');
    if (!/^[+-]?\d+(?:\.\d+)?$/.test(cleaned)) {
      return 0;
    }
    const parsed: number = Number(cleaned);
    if (!Number.isFinite(parsed) || Math.abs(parsed) > 1e12) {
      return 0;
    }
    return FormatUtils.roundCurrency(parsed);
  }
}
