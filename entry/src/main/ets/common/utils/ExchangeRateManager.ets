import { FormatUtils } from './FormatUtils';

/**
 * 币种与离线参考汇率元数据
 * - defaultRateToCny 表示 1 单位该币种折合人民币（CNY）的参考汇率
 * - unitScale 表示展示与编辑牌价时采用的常用标价单位（日元按 100 JPY、韩元按 1000 KRW，其余按 1 单位）
 */
export interface CurrencyOptionMeta {
  symbol: string;
  name: string;
  code: string;
  defaultRateToCny: number;
  unitScale: number;
  sample: string;
}

interface CustomRateEntry {
  code: string;
  rateToCny: number;
}

export const CURRENCY_OPTIONS: CurrencyOptionMeta[] = [
  { symbol: '¥', name: '人民币', code: 'CNY', defaultRateToCny: 1.0, unitScale: 1, sample: '¥128.00' },
  { symbol: 'HK$', name: '港币', code: 'HKD', defaultRateToCny: 0.93, unitScale: 1, sample: 'HK$128.00' },
  { symbol: 'NT$', name: '新台币', code: 'TWD', defaultRateToCny: 0.223, unitScale: 1, sample: 'NT$128.00' },
  { symbol: '$', name: '美元', code: 'USD', defaultRateToCny: 7.25, unitScale: 1, sample: '$128.00' },
  { symbol: '€', name: '欧元', code: 'EUR', defaultRateToCny: 7.85, unitScale: 1, sample: '€128.00' },
  { symbol: '£', name: '英镑', code: 'GBP', defaultRateToCny: 9.15, unitScale: 1, sample: '£128.00' },
  { symbol: 'JP¥', name: '日元', code: 'JPY', defaultRateToCny: 0.0472, unitScale: 100, sample: 'JP¥1280' },
  { symbol: '₩', name: '韩元', code: 'KRW', defaultRateToCny: 0.0051, unitScale: 1000, sample: '₩12800' }
];

const MAX_VALID_RATE_TO_CNY: number = 100000;
const MIN_VALID_RATE_TO_CNY: number = 0.00001;

/**
 * 离线汇率管理与多币种换算引擎（纯 ArkTS，无系统 Kit 依赖，支持独立单测）
 * - 默认内置 8 种常用币种对人民币的离线参考汇率，零联网权限即可随时换算
 * - 支持用户按实时银行牌价自定义修改并持久化保存，支持一键恢复默认参考汇率
 */
export class ExchangeRateManager {
  public static getBySymbol(symbol: string): CurrencyOptionMeta {
    const trimmed: string = symbol.trim();
    for (let i: number = 0; i < CURRENCY_OPTIONS.length; i++) {
      if (CURRENCY_OPTIONS[i].symbol === trimmed) {
        return CURRENCY_OPTIONS[i];
      }
    }
    return CURRENCY_OPTIONS[0];
  }

  public static getByCode(code: string): CurrencyOptionMeta {
    const upper: string = code.trim().toUpperCase();
    for (let i: number = 0; i < CURRENCY_OPTIONS.length; i++) {
      if (CURRENCY_OPTIONS[i].code === upper) {
        return CURRENCY_OPTIONS[i];
      }
    }
    return CURRENCY_OPTIONS[0];
  }

  public static getDisplayText(symbol: string): string {
    const trimmed: string = symbol.trim();
    for (let i: number = 0; i < CURRENCY_OPTIONS.length; i++) {
      if (CURRENCY_OPTIONS[i].symbol === trimmed) {
        return `${CURRENCY_OPTIONS[i].symbol} ${CURRENCY_OPTIONS[i].name}`;
      }
    }
    return trimmed;
  }

  public static getEditableForeignCurrencies(): CurrencyOptionMeta[] {
    const list: CurrencyOptionMeta[] = [];
    for (let i: number = 0; i < CURRENCY_OPTIONS.length; i++) {
      if (CURRENCY_OPTIONS[i].code !== 'CNY') {
        list.push(CURRENCY_OPTIONS[i]);
      }
    }
    return list;
  }

  public static isValidRate(rateToCny: number): boolean {
    return Number.isFinite(rateToCny) &&
      rateToCny >= MIN_VALID_RATE_TO_CNY &&
      rateToCny <= MAX_VALID_RATE_TO_CNY;
  }

  public static parseCustomRatesJson(rawJson: string): Map<string, number> {
    const map: Map<string, number> = new Map<string, number>();
    if (rawJson.trim().length === 0) {
      return map;
    }
    try {
      const parsed: CustomRateEntry[] = JSON.parse(rawJson) as CustomRateEntry[];
      if (!Array.isArray(parsed)) {
        return map;
      }
      for (let i: number = 0; i < parsed.length; i++) {
        const entry: CustomRateEntry = parsed[i];
        if (entry !== undefined && entry !== null &&
          typeof entry.code === 'string' &&
          typeof entry.rateToCny === 'number') {
          const upper: string = entry.code.trim().toUpperCase();
          if (upper !== 'CNY' && ExchangeRateManager.hasCurrencyCode(upper) &&
            ExchangeRateManager.isValidRate(entry.rateToCny)) {
            map.set(upper, entry.rateToCny);
          }
        }
      }
    } catch (_err) {
      return new Map<string, number>();
    }
    return map;
  }

  public static serializeCustomRates(ratesMap: Map<string, number>): string {
    const entries: CustomRateEntry[] = [];
    for (let i: number = 0; i < CURRENCY_OPTIONS.length; i++) {
      const code: string = CURRENCY_OPTIONS[i].code;
      if (code === 'CNY') {
        continue;
      }
      const customVal: number | undefined = ratesMap.get(code);
      if (customVal !== undefined && ExchangeRateManager.isValidRate(customVal)) {
        entries.push({ code: code, rateToCny: customVal });
      }
    }
    return entries.length > 0 ? JSON.stringify(entries) : '';
  }

  private static hasCurrencyCode(code: string): boolean {
    for (let i: number = 0; i < CURRENCY_OPTIONS.length; i++) {
      if (CURRENCY_OPTIONS[i].code === code) {
        return true;
      }
    }
    return false;
  }

  public static getRateToCny(code: string, customRates?: Map<string, number>): number {
    const upper: string = code.trim().toUpperCase();
    if (upper === 'CNY') {
      return 1.0;
    }
    if (customRates !== undefined) {
      const customVal: number | undefined = customRates.get(upper);
      if (customVal !== undefined && ExchangeRateManager.isValidRate(customVal)) {
        return customVal;
      }
    }
    const meta: CurrencyOptionMeta = ExchangeRateManager.getByCode(upper);
    return meta.defaultRateToCny;
  }

  public static isCustomRateSet(code: string, customRates?: Map<string, number>): boolean {
    if (customRates === undefined) {
      return false;
    }
    const upper: string = code.trim().toUpperCase();
    if (upper === 'CNY') {
      return false;
    }
    const customVal: number | undefined = customRates.get(upper);
    if (customVal === undefined || !ExchangeRateManager.isValidRate(customVal)) {
      return false;
    }
    const defVal: number = ExchangeRateManager.getByCode(upper).defaultRateToCny;
    return Math.abs(customVal - defVal) > 0.000001;
  }

  /**
   * 返回按常用标价单位放大后的对人民币牌价（例如 1 USD = 7.25，100 JPY = 4.72，1000 KRW = 5.10）
   */
  public static getScaledRateToCny(option: CurrencyOptionMeta, customRates?: Map<string, number>): number {
    const unitRate: number = ExchangeRateManager.getRateToCny(option.code, customRates);
    return unitRate * option.unitScale;
  }

  /**
   * 返回用于编辑输入框的高精度牌价文本（保留最多 6 位有效小数，去除多余尾零）
   */
  public static formatEditScaledRate(option: CurrencyOptionMeta, customRates?: Map<string, number>): string {
    const scaled: number = ExchangeRateManager.getScaledRateToCny(option, customRates);
    if (!Number.isFinite(scaled) || scaled <= 0) {
      return '';
    }
    return scaled.toFixed(6).replace(/\.?0+$/, '');
  }

  /**
   * 将用户输入的价格文本（按 option.unitScale 计价）换算为 1 单位外币对 CNY 的汇率；非法输入返回 0
   */
  public static parseScaledInputToUnitRate(option: CurrencyOptionMeta, rawInput: string): number {
    const cleaned: string = rawInput.trim().replace(/,/g, '');
    if (cleaned.length === 0 || !/^\d+(?:\.\d+)?$/.test(cleaned)) {
      return 0;
    }
    const val: number = Number(cleaned);
    if (!Number.isFinite(val) || val <= 0) {
      return 0;
    }
    const unitRate: number = val / option.unitScale;
    return ExchangeRateManager.isValidRate(unitRate) ? unitRate : 0;
  }

  /**
   * 计算交叉汇率：1 fromCode 折合多少 toCode
   */
  public static getCrossRate(
    fromCode: string,
    toCode: string,
    customRates?: Map<string, number>
  ): number {
    const fromUpper: string = fromCode.trim().toUpperCase();
    const toUpper: string = toCode.trim().toUpperCase();
    if (fromUpper === toUpper) {
      return 1.0;
    }
    const fromCny: number = ExchangeRateManager.getRateToCny(fromUpper, customRates);
    const toCny: number = ExchangeRateManager.getRateToCny(toUpper, customRates);
    if (toCny <= 0) {
      return 1.0;
    }
    return fromCny / toCny;
  }

  /**
   * 将金额从 fromCode 按当前汇率折算为 toCode（精确到分）
   */
  public static convertAmount(
    amount: number,
    fromCode: string,
    toCode: string,
    customRates?: Map<string, number>
  ): number {
    if (!Number.isFinite(amount) || amount === 0) {
      return 0;
    }
    const fromUpper: string = fromCode.trim().toUpperCase();
    const toUpper: string = toCode.trim().toUpperCase();
    if (!ExchangeRateManager.hasCurrencyCode(fromUpper) || !ExchangeRateManager.hasCurrencyCode(toUpper)) {
      return 0;
    }
    const rate: number = ExchangeRateManager.getCrossRate(fromUpper, toUpper, customRates);
    return FormatUtils.roundCurrency(amount * rate);
  }

  /**
   * 紧凑汇率数值格式化（短小清晰、绝不在卡片中发生文本截断）
   */
  public static formatCompactRate(value: number): string {
    if (!Number.isFinite(value) || value <= 0) {
      return '0.00';
    }
    if (value >= 100) {
      return value.toFixed(1);
    }
    if (value >= 1) {
      return value.toFixed(2);
    }
    if (value >= 0.01) {
      const fixed3: string = value.toFixed(3);
      return fixed3.endsWith('0') ? fixed3.slice(0, -1) : fixed3;
    }
    return value.toFixed(4);
  }

  /**
   * 生成币种卡片副标题汇率文案，例如：
   * - 当前主币种：「当前主币种 · 1:1」
   * - 其他币种：「1 USD ≈ ¥7.25」「100 JPY ≈ ¥4.72」「1000 KRW ≈ ¥5.10」
   */
  public static formatCardRateHint(
    option: CurrencyOptionMeta,
    baseCode: string,
    customRates?: Map<string, number>
  ): string {
    const baseMeta: CurrencyOptionMeta = ExchangeRateManager.getByCode(baseCode);
    if (option.code === baseMeta.code) {
      return '当前主币种 · 1:1';
    }
    const scaled: number = ExchangeRateManager.getCrossRate(option.code, baseMeta.code, customRates) * option.unitScale;
    return `${option.unitScale} ${option.code} ≈ ${baseMeta.symbol}${ExchangeRateManager.formatCompactRate(scaled)}`;
  }

  /**
   * 剥离备注末尾已有的「原币 ...」自动标记，避免编辑外币金额时重复拼接
   */
  public static stripForeignAmountTag(existingNote: string): string {
    return existingNote
      .replace(/\s*·\s*原币\s+[^\s·]+/g, '')
      .replace(/^原币\s+[^\s·]+\s*(?:·\s*)?/g, '')
      .replace(/^\s*·\s*|\s*·\s*$/g, '')
      .trim();
  }

  /**
   * 生成外币入账自动备注后缀，保留原始外币消费金额
   */
  public static appendForeignAmountToNote(
    existingNote: string,
    foreignAmount: number,
    fromOption: CurrencyOptionMeta
  ): string {
    const rounded: number = FormatUtils.roundCurrency(foreignAmount);
    const cleanedBase: string = ExchangeRateManager.stripForeignAmountTag(existingNote);
    if (!Number.isFinite(rounded) || rounded <= 0) {
      return cleanedBase;
    }
    const amountText: string = Number.isInteger(rounded) ? `${rounded}` : rounded.toFixed(2);
    const tag: string = `原币 ${fromOption.symbol}${amountText}`;
    if (cleanedBase.length === 0) {
      return tag;
    }
    return `${cleanedBase} · ${tag}`;
  }
}
