import {
  CategoryComparisonItem,
  CategoryStatItem,
  PeriodComparisonResult,
  PeriodStatistics
} from '../../model/StatisticsModel';
import {
  SharePosterData,
  SharePosterKind,
  SharePosterRequest,
  SharePosterRow,
  SharePrivacyOptions
} from '../../model/SharePosterModel';
import {
  DailyTransactionGroup,
  getTransactionTypeLabel,
  TransactionItem,
  TransactionType
} from '../../model/TransactionModel';
import { DateUtils } from './DateUtils';
import { FormatUtils } from './FormatUtils';

const COLOR_TEXT_PRIMARY: string = '#1C272E';
const COLOR_TEXT_SECONDARY: string = '#5F717A';
const COLOR_EXPENSE: string = '#F25C69';
const COLOR_INCOME: string = '#10B981';
const COLOR_TRANSFER: string = '#3BA3F6';
const COLOR_MINT: string = '#12B896';

const MAX_POSTER_ROWS: number = 8;

/**
 * 纯逻辑海报数据构建器（零 @kit.* 依赖，便于单元测试与多端一致脱敏）：
 * 统一把单笔账单、统计周期报告、周期对比报告、分类明细及首页汇总转换为海报视图数据，
 * 严格遵循隐藏金额 / 隐藏账户 / 隐藏备注三项隐私开关。
 */
export class SharePosterBuilder {
  public static buildFromRequest(
    request: SharePosterRequest,
    currencySymbol: string,
    options: SharePrivacyOptions,
    nowMs: number = Date.now()
  ): SharePosterData {
    if (request.kind === SharePosterKind.TRANSACTION) {
      return SharePosterBuilder.buildTransactionPoster(request.transaction, currencySymbol, options, nowMs);
    }
    if (request.kind === SharePosterKind.PERIOD_REPORT) {
      return SharePosterBuilder.buildPeriodReportPoster(
        request.periodStats,
        request.isYearly,
        request.year,
        request.month,
        request.activeType,
        currencySymbol,
        options,
        nowMs
      );
    }
    if (request.kind === SharePosterKind.COMPARISON_REPORT) {
      return SharePosterBuilder.buildComparisonPoster(
        request.comparison,
        request.activeType,
        currencySymbol,
        options,
        nowMs
      );
    }
    if (request.kind === SharePosterKind.CATEGORY_LIST) {
      return SharePosterBuilder.buildCategoryListPoster(
        request.categoryStat,
        request.periodLabel,
        request.activeType,
        request.transactions,
        currencySymbol,
        options,
        nowMs
      );
    }
    return SharePosterBuilder.buildHomeSummaryPoster(
      request.homeTitle,
      request.homeSubtitle,
      request.homeIncome,
      request.homeExpense,
      request.homeGroups,
      request.selectedTypeFilter,
      request.searchKeyword,
      request.selectedDateKey,
      currencySymbol,
      options,
      nowMs
    );
  }

  public static buildTransactionPoster(
    tx: TransactionItem,
    currencySymbol: string,
    options: SharePrivacyOptions,
    nowMs: number = Date.now()
  ): SharePosterData {
    const poster: SharePosterData = new SharePosterData();
    poster.kind = SharePosterKind.TRANSACTION;
    poster.badgeLabel = '单笔小票';
    poster.title = tx.categoryName.trim().length > 0 ? tx.categoryName.trim() : '账单记录';
    poster.subtitle = DateUtils.formatFullDateTime(tx.occurredAt > 0 ? tx.occurredAt : nowMs);
    poster.heroIcon = tx.categoryIcon.length > 0 ? tx.categoryIcon : 'ic_cat_bill';
    poster.heroIconBgHex = tx.categoryColor.length > 0 ? tx.categoryColor : COLOR_MINT;
    poster.heroLabel = `${getTransactionTypeLabel(tx.transactionType)}金额`;

    const prefix: string = tx.transactionType === TransactionType.EXPENSE
      ? '-'
      : (tx.transactionType === TransactionType.INCOME ? '+' : '');
    poster.heroValueText = `${prefix}${FormatUtils.formatCurrency(tx.amount, currencySymbol, options.hideAmount)}`;
    poster.heroValueColorHex = SharePosterBuilder.getAmountColorHex(tx.transactionType);

    poster.rowsTitle = '账单详情';
    const rows: SharePosterRow[] = [];

    rows.push(SharePosterBuilder.makeRow(
      'tx_type',
      '账单类型',
      '',
      getTransactionTypeLabel(tx.transactionType),
      COLOR_TEXT_PRIMARY,
      poster.heroIconBgHex,
      -1
    ));

    const accountLabel: string = tx.transactionType === TransactionType.TRANSFER ? '资金流向' : '记账账户';
    let accountValue: string = '未指定';
    if (options.hideAccount) {
      accountValue = '已隐藏账户';
    } else if (tx.transactionType === TransactionType.TRANSFER) {
      const fromAcc: string = tx.accountName.trim().length > 0 ? tx.accountName.trim() : '转出账户';
      const toAcc: string = tx.toAccountName.trim().length > 0 ? tx.toAccountName.trim() : '转入账户';
      accountValue = `${fromAcc} → ${toAcc}`;
    } else if (tx.accountName.trim().length > 0) {
      accountValue = tx.accountName.trim();
    }
    rows.push(SharePosterBuilder.makeRow(
      'tx_account',
      accountLabel,
      '',
      accountValue,
      tx.transactionType === TransactionType.TRANSFER && !options.hideAccount ? COLOR_TRANSFER : COLOR_TEXT_PRIMARY,
      COLOR_TRANSFER,
      -1
    ));

    rows.push(SharePosterBuilder.makeRow(
      'tx_time',
      '记账时间',
      '',
      DateUtils.formatFullDateTime(tx.occurredAt > 0 ? tx.occurredAt : nowMs),
      COLOR_TEXT_PRIMARY,
      COLOR_MINT,
      -1
    ));

    if (tx.note.trim().length > 0) {
      rows.push(SharePosterBuilder.makeRow(
        'tx_note',
        '备注说明',
        '',
        options.hideNote ? '已隐藏备注' : SharePosterBuilder.truncate(tx.note.trim(), 48),
        options.hideNote ? COLOR_TEXT_SECONDARY : COLOR_TEXT_PRIMARY,
        COLOR_MINT,
        -1
      ));
    }

    poster.rows = rows;
    poster.totalRecordCount = 1;
    poster.generatedAtText = `生成于 ${DateUtils.formatFullDateTime(nowMs)}`;
    const dateStamp: string = SharePosterBuilder.buildDateStamp(tx.occurredAt > 0 ? tx.occurredAt : nowMs);
    poster.fileNameStem = SharePosterBuilder.sanitizeFileNameStem(`jiyibi_bill_${dateStamp}`);
    return poster;
  }

  public static buildPeriodReportPoster(
    stats: PeriodStatistics,
    isYearly: boolean,
    year: number,
    month: number,
    activeType: TransactionType,
    currencySymbol: string,
    options: SharePrivacyOptions,
    nowMs: number = Date.now()
  ): SharePosterData {
    const poster: SharePosterData = new SharePosterData();
    poster.kind = SharePosterKind.PERIOD_REPORT;
    const isExpense: boolean = activeType === TransactionType.EXPENSE;
    const periodText: string = stats.periodLabel.trim().length > 0
      ? stats.periodLabel.trim()
      : (isYearly ? `${year}年` : DateUtils.formatYearMonthLabel(year, month));

    poster.badgeLabel = isYearly ? '年度账单报告' : '月度账单报告';
    poster.title = `${periodText} ${isExpense ? '支出' : '收入'}报告`;
    poster.subtitle = `共 ${stats.transactionCount} 笔${isExpense ? '支出' : '收入'}记录`;
    poster.heroLabel = isExpense ? `${isYearly ? '本年' : '本月'}总支出` : `${isYearly ? '本年' : '本月'}总收入`;
    poster.heroValueText = FormatUtils.formatCurrency(stats.activeTotal, currencySymbol, options.hideAmount);
    poster.heroValueColorHex = isExpense ? COLOR_EXPENSE : COLOR_INCOME;

    poster.summaryItems = [
      SharePosterBuilder.makeRow(
        'sum_exp',
        '总支出',
        '',
        FormatUtils.formatCurrency(stats.totalExpense, currencySymbol, options.hideAmount),
        COLOR_EXPENSE,
        COLOR_EXPENSE,
        -1
      ),
      SharePosterBuilder.makeRow(
        'sum_inc',
        '总收入',
        '',
        FormatUtils.formatCurrency(stats.totalIncome, currencySymbol, options.hideAmount),
        COLOR_INCOME,
        COLOR_INCOME,
        -1
      ),
      SharePosterBuilder.makeRow(
        'sum_bal',
        '结余',
        '',
        FormatUtils.formatCurrency(stats.balance, currencySymbol, options.hideAmount),
        stats.balance >= 0 ? COLOR_INCOME : COLOR_EXPENSE,
        COLOR_MINT,
        -1
      )
    ];

    poster.rowsTitle = `分类排行（${isExpense ? '支出' : '收入'}）`;
    const rows: SharePosterRow[] = [];
    const totalCats: number = stats.categoryStats.length;
    const limit: number = Math.min(totalCats, MAX_POSTER_ROWS);
    for (let i: number = 0; i < limit; i++) {
      const cat: CategoryStatItem = stats.categoryStats[i];
      const clampedRatio: number = Math.max(0, Math.min(1, Number.isFinite(cat.ratio) ? cat.ratio : 0));
      rows.push(SharePosterBuilder.makeRow(
        `cat_${i}_${cat.categoryId}`,
        `${i + 1}. ${cat.categoryName}`,
        `${cat.count} 笔 · ${FormatUtils.formatPercent(clampedRatio)}`,
        FormatUtils.formatCurrency(cat.totalAmount, currencySymbol, options.hideAmount),
        isExpense ? COLOR_EXPENSE : COLOR_INCOME,
        cat.categoryColor.length > 0 ? cat.categoryColor : COLOR_MINT,
        clampedRatio
      ));
    }
    poster.rows = rows;
    poster.omittedCount = totalCats > limit ? totalCats - limit : 0;
    poster.totalRecordCount = stats.transactionCount;
    poster.generatedAtText = `生成于 ${DateUtils.formatFullDateTime(nowMs)}`;
    const tag: string = isYearly ? `${year}` : `${year}${DateUtils.pad2(month)}`;
    poster.fileNameStem = SharePosterBuilder.sanitizeFileNameStem(`jiyibi_report_${tag}`);
    return poster;
  }

  public static buildComparisonPoster(
    cmp: PeriodComparisonResult,
    activeType: TransactionType,
    currencySymbol: string,
    options: SharePrivacyOptions,
    nowMs: number = Date.now()
  ): SharePosterData {
    const poster: SharePosterData = new SharePosterData();
    poster.kind = SharePosterKind.COMPARISON_REPORT;
    const isExpense: boolean = activeType === TransactionType.EXPENSE;
    const labelA: string = cmp.currentLabel.trim().length > 0 ? cmp.currentLabel.trim() : '期A';
    const labelB: string = cmp.compareLabel.trim().length > 0 ? cmp.compareLabel.trim() : '期B';

    poster.badgeLabel = cmp.isYearly ? '年度对比报告' : '月度对比报告';
    poster.title = `${labelA} vs ${labelB}`;
    poster.subtitle = `${isExpense ? '支出' : '收入'}维度对比 · 共 ${cmp.currentCount} / ${cmp.compareCount} 笔`;
    poster.heroLabel = `${labelA} 较 ${labelB} ${isExpense ? '支出变化' : '收入变化'}`;
    poster.heroValueText = SharePosterBuilder.formatSignedDelta(
      cmp.activeDiff,
      cmp.activeDiffRatio,
      cmp.hasActiveBase,
      cmp.currentActiveTotal,
      currencySymbol,
      options.hideAmount
    );
    if (cmp.activeDiff === 0) {
      poster.heroValueColorHex = COLOR_TEXT_PRIMARY;
    } else if (isExpense) {
      poster.heroValueColorHex = cmp.activeDiff > 0 ? COLOR_EXPENSE : COLOR_INCOME;
    } else {
      poster.heroValueColorHex = cmp.activeDiff > 0 ? COLOR_INCOME : COLOR_EXPENSE;
    }

    poster.summaryItems = [
      SharePosterBuilder.makeRow(
        'cmp_a',
        labelA,
        `${cmp.currentCount} 笔`,
        FormatUtils.formatCurrency(cmp.currentActiveTotal, currencySymbol, options.hideAmount),
        COLOR_TEXT_PRIMARY,
        COLOR_MINT,
        -1
      ),
      SharePosterBuilder.makeRow(
        'cmp_b',
        labelB,
        `${cmp.compareCount} 笔`,
        FormatUtils.formatCurrency(cmp.compareActiveTotal, currencySymbol, options.hideAmount),
        COLOR_TEXT_SECONDARY,
        '#3BA3F6',
        -1
      ),
      SharePosterBuilder.makeRow(
        'cmp_bal',
        '结余差值',
        '',
        SharePosterBuilder.formatSignedCurrencyOnly(cmp.balanceDiff, currencySymbol, options.hideAmount),
        cmp.balanceDiff >= 0 ? COLOR_INCOME : COLOR_EXPENSE,
        COLOR_MINT,
        -1
      )
    ];

    poster.rowsTitle = '分类变化排行';
    const rows: SharePosterRow[] = [];
    const totalCats: number = cmp.categoryComparisons.length;
    const limit: number = Math.min(totalCats, MAX_POSTER_ROWS);
    for (let i: number = 0; i < limit; i++) {
      const item: CategoryComparisonItem = cmp.categoryComparisons[i];
      const deltaColor: string = item.diffAmount === 0
        ? COLOR_TEXT_SECONDARY
        : (isExpense
          ? (item.diffAmount > 0 ? COLOR_EXPENSE : COLOR_INCOME)
          : (item.diffAmount > 0 ? COLOR_INCOME : COLOR_EXPENSE));
      rows.push(SharePosterBuilder.makeRow(
        `ccmp_${i}_${item.categoryId}`,
        item.categoryName,
        `${FormatUtils.formatCurrency(item.compareAmount, currencySymbol, options.hideAmount)} → ${FormatUtils.formatCurrency(item.currentAmount, currencySymbol, options.hideAmount)}`,
        SharePosterBuilder.formatSignedCurrencyOnly(item.diffAmount, currencySymbol, options.hideAmount),
        deltaColor,
        item.categoryColor.length > 0 ? item.categoryColor : COLOR_MINT,
        -1
      ));
    }
    poster.rows = rows;
    poster.omittedCount = totalCats > limit ? totalCats - limit : 0;
    poster.totalRecordCount = cmp.currentCount;
    poster.generatedAtText = `生成于 ${DateUtils.formatFullDateTime(nowMs)}`;
    poster.fileNameStem = SharePosterBuilder.sanitizeFileNameStem(
      `jiyibi_compare_${SharePosterBuilder.buildDateStamp(nowMs)}`
    );
    return poster;
  }

  public static buildCategoryListPoster(
    catStat: CategoryStatItem,
    periodLabel: string,
    targetType: TransactionType,
    transactions: TransactionItem[],
    currencySymbol: string,
    options: SharePrivacyOptions,
    nowMs: number = Date.now()
  ): SharePosterData {
    const poster: SharePosterData = new SharePosterData();
    poster.kind = SharePosterKind.CATEGORY_LIST;
    const isExpense: boolean = targetType === TransactionType.EXPENSE;
    const cleanPeriod: string = periodLabel.trim().length > 0 ? periodLabel.trim() : '当前周期';

    poster.badgeLabel = '分类明细清单';
    poster.title = `${catStat.categoryName} · ${isExpense ? '支出' : '收入'}明细`;
    poster.subtitle = `${cleanPeriod} · 共 ${transactions.length} 笔`;
    poster.heroIcon = catStat.categoryIcon.length > 0 ? catStat.categoryIcon : 'ic_cat_bill';
    poster.heroIconBgHex = catStat.categoryColor.length > 0 ? catStat.categoryColor : COLOR_MINT;
    poster.heroLabel = `${catStat.categoryName}合计`;

    let total: number = 0;
    for (let i: number = 0; i < transactions.length; i++) {
      total = FormatUtils.roundCurrency(total + transactions[i].amount);
    }
    poster.heroValueText = FormatUtils.formatCurrency(total, currencySymbol, options.hideAmount);
    poster.heroValueColorHex = isExpense ? COLOR_EXPENSE : COLOR_INCOME;

    const avg: number = transactions.length > 0 ? FormatUtils.roundCurrency(total / transactions.length) : 0;
    poster.summaryItems = [
      SharePosterBuilder.makeRow('cl_cnt', '笔数', '', `${transactions.length} 笔`, COLOR_TEXT_PRIMARY, poster.heroIconBgHex, -1),
      SharePosterBuilder.makeRow('cl_avg', '单笔均值', '', FormatUtils.formatCurrency(avg, currencySymbol, options.hideAmount), COLOR_TEXT_PRIMARY, COLOR_MINT, -1),
      SharePosterBuilder.makeRow('cl_ratio', '周期占比', '', FormatUtils.formatPercent(catStat.ratio), COLOR_TEXT_PRIMARY, poster.heroIconBgHex, -1)
    ];

    poster.rowsTitle = '明细列表';
    const rows: SharePosterRow[] = [];
    const limit: number = Math.min(transactions.length, MAX_POSTER_ROWS);
    for (let i: number = 0; i < limit; i++) {
      const tx: TransactionItem = transactions[i];
      const titleText: string = !options.hideNote && tx.note.trim().length > 0
        ? SharePosterBuilder.truncate(tx.note.trim(), 20)
        : tx.categoryName;
      const accPart: string = options.hideAccount ? '' : (tx.accountName.trim().length > 0 ? ` · ${tx.accountName.trim()}` : '');
      rows.push(SharePosterBuilder.makeRow(
        `cl_${tx.id}_${i}`,
        titleText,
        `${DateUtils.formatShortDate(tx.occurredAt)}${accPart}`,
        `${isExpense ? '-' : '+'}${FormatUtils.formatCurrency(tx.amount, currencySymbol, options.hideAmount)}`,
        isExpense ? COLOR_EXPENSE : COLOR_INCOME,
        tx.categoryColor.length > 0 ? tx.categoryColor : poster.heroIconBgHex,
        -1
      ));
    }
    poster.rows = rows;
    poster.omittedCount = transactions.length > limit ? transactions.length - limit : 0;
    poster.totalRecordCount = transactions.length;
    poster.generatedAtText = `生成于 ${DateUtils.formatFullDateTime(nowMs)}`;
    poster.fileNameStem = SharePosterBuilder.sanitizeFileNameStem(
      `jiyibi_category_${SharePosterBuilder.buildDateStamp(nowMs)}`
    );
    return poster;
  }

  public static buildHomeSummaryPoster(
    title: string,
    subtitle: string,
    income: number,
    expense: number,
    groups: DailyTransactionGroup[],
    selectedTypeFilter: number,
    searchKeyword: string,
    selectedDateKey: string,
    currencySymbol: string,
    options: SharePrivacyOptions,
    nowMs: number = Date.now()
  ): SharePosterData {
    const poster: SharePosterData = new SharePosterData();
    poster.kind = SharePosterKind.HOME_SUMMARY;
    const isFiltered: boolean =
      selectedTypeFilter !== -1 || searchKeyword.trim().length > 0 || selectedDateKey.trim().length > 0;
    poster.badgeLabel = isFiltered ? '筛选汇总清单' : '账单汇总清单';
    poster.title = title.trim().length > 0 ? title.trim() : '账单汇总';

    const flatItems: TransactionItem[] = [];
    let filteredExpense: number = 0;
    let filteredIncome: number = 0;
    for (let i: number = 0; i < groups.length; i++) {
      const items: TransactionItem[] = groups[i].items;
      for (let j: number = 0; j < items.length; j++) {
        const tx: TransactionItem = items[j];
        flatItems.push(tx);
        if (tx.transactionType === TransactionType.EXPENSE) {
          filteredExpense = FormatUtils.roundCurrency(filteredExpense + tx.amount);
        } else if (tx.transactionType === TransactionType.INCOME) {
          filteredIncome = FormatUtils.roundCurrency(filteredIncome + tx.amount);
        }
      }
    }

    const effectiveExpense: number = isFiltered ? filteredExpense : expense;
    const effectiveIncome: number = isFiltered ? filteredIncome : income;
    const balance: number = FormatUtils.roundCurrency(effectiveIncome - effectiveExpense);

    const subParts: string[] = [];
    if (subtitle.trim().length > 0) {
      subParts.push(subtitle.trim());
    }
    subParts.push(`共 ${flatItems.length} 笔`);
    poster.subtitle = subParts.join(' · ');

    if (selectedTypeFilter === TransactionType.INCOME) {
      poster.heroLabel = '筛选收入合计';
      poster.heroValueText = FormatUtils.formatCurrency(effectiveIncome, currencySymbol, options.hideAmount);
      poster.heroValueColorHex = COLOR_INCOME;
    } else if (selectedTypeFilter === TransactionType.TRANSFER) {
      let transferSum: number = 0;
      for (let i: number = 0; i < flatItems.length; i++) {
        transferSum = FormatUtils.roundCurrency(transferSum + flatItems[i].amount);
      }
      poster.heroLabel = '筛选转账合计';
      poster.heroValueText = FormatUtils.formatCurrency(transferSum, currencySymbol, options.hideAmount);
      poster.heroValueColorHex = COLOR_TRANSFER;
    } else {
      poster.heroLabel = isFiltered ? '筛选支出合计' : '账期总支出';
      poster.heroValueText = FormatUtils.formatCurrency(effectiveExpense, currencySymbol, options.hideAmount);
      poster.heroValueColorHex = COLOR_EXPENSE;
    }

    poster.summaryItems = [
      SharePosterBuilder.makeRow('hs_exp', '支出', '', FormatUtils.formatCurrency(effectiveExpense, currencySymbol, options.hideAmount), COLOR_EXPENSE, COLOR_EXPENSE, -1),
      SharePosterBuilder.makeRow('hs_inc', '收入', '', FormatUtils.formatCurrency(effectiveIncome, currencySymbol, options.hideAmount), COLOR_INCOME, COLOR_INCOME, -1),
      SharePosterBuilder.makeRow('hs_bal', '结余', '', FormatUtils.formatCurrency(balance, currencySymbol, options.hideAmount), balance >= 0 ? COLOR_INCOME : COLOR_EXPENSE, COLOR_MINT, -1)
    ];

    poster.rowsTitle = '近期明细';
    const rows: SharePosterRow[] = [];
    const limit: number = Math.min(flatItems.length, MAX_POSTER_ROWS);
    for (let i: number = 0; i < limit; i++) {
      const tx: TransactionItem = flatItems[i];
      const prefix: string = tx.transactionType === TransactionType.EXPENSE
        ? '-'
        : (tx.transactionType === TransactionType.INCOME ? '+' : '');
      const titleText: string = !options.hideNote && tx.note.trim().length > 0
        ? `${tx.categoryName} · ${SharePosterBuilder.truncate(tx.note.trim(), 14)}`
        : tx.categoryName;
      let accPart: string = '';
      if (!options.hideAccount) {
        if (tx.transactionType === TransactionType.TRANSFER) {
          accPart = ` · ${tx.accountName}→${tx.toAccountName}`;
        } else if (tx.accountName.trim().length > 0) {
          accPart = ` · ${tx.accountName.trim()}`;
        }
      }
      rows.push(SharePosterBuilder.makeRow(
        `hs_${tx.id}_${i}`,
        titleText,
        `${DateUtils.formatShortDate(tx.occurredAt)}${accPart}`,
        `${prefix}${FormatUtils.formatCurrency(tx.amount, currencySymbol, options.hideAmount)}`,
        SharePosterBuilder.getAmountColorHex(tx.transactionType),
        tx.categoryColor.length > 0 ? tx.categoryColor : COLOR_MINT,
        -1
      ));
    }
    poster.rows = rows;
    poster.omittedCount = flatItems.length > limit ? flatItems.length - limit : 0;
    poster.totalRecordCount = flatItems.length;
    poster.generatedAtText = `生成于 ${DateUtils.formatFullDateTime(nowMs)}`;
    poster.fileNameStem = SharePosterBuilder.sanitizeFileNameStem(
      `jiyibi_summary_${SharePosterBuilder.buildDateStamp(nowMs)}`
    );
    return poster;
  }

  public static sanitizeFileNameStem(raw: string): string {
    const cleaned: string = raw.replace(/[^a-zA-Z0-9_-]/g, '_').replace(/_+/g, '_').slice(0, 48);
    if (cleaned.length === 0) {
      return 'jiyibi_poster';
    }
    return cleaned;
  }

  private static makeRow(
    key: string,
    label: string,
    subLabel: string,
    valueText: string,
    valueColorHex: string,
    dotColorHex: string,
    ratio: number
  ): SharePosterRow {
    const row: SharePosterRow = new SharePosterRow();
    row.key = key;
    row.label = label;
    row.subLabel = subLabel;
    row.valueText = valueText;
    row.valueColorHex = valueColorHex;
    row.dotColorHex = dotColorHex;
    row.ratio = ratio;
    return row;
  }

  private static getAmountColorHex(type: TransactionType): string {
    if (type === TransactionType.EXPENSE) {
      return COLOR_EXPENSE;
    }
    if (type === TransactionType.INCOME) {
      return COLOR_INCOME;
    }
    return COLOR_TRANSFER;
  }

  private static formatSignedCurrencyOnly(diff: number, symbol: string, hideAmount: boolean): string {
    if (hideAmount) {
      return `${symbol}****`;
    }
    const rounded: number = FormatUtils.roundCurrency(diff);
    if (rounded === 0) {
      return `${symbol}0.00`;
    }
    if (rounded > 0) {
      return `+${symbol}${FormatUtils.formatNumber(rounded)}`;
    }
    return `-${symbol}${FormatUtils.formatNumber(Math.abs(rounded))}`;
  }

  private static formatSignedDelta(
    diff: number,
    ratio: number,
    hasBase: boolean,
    currentVal: number,
    symbol: string,
    hideAmount: boolean
  ): string {
    const amountPart: string = SharePosterBuilder.formatSignedCurrencyOnly(diff, symbol, hideAmount);
    if (diff === 0) {
      return `${amountPart} (持平)`;
    }
    if (!hasBase) {
      return currentVal > 0 ? `${amountPart} (新增)` : amountPart;
    }
    const pct: string = `${Math.abs(ratio * 100).toFixed(1)}%`;
    return `${amountPart} (${diff > 0 ? '↑' : '↓'}${pct})`;
  }

  private static truncate(raw: string, maxLen: number): string {
    if (raw.length <= maxLen) {
      return raw;
    }
    return `${raw.slice(0, maxLen)}...`;
  }

  private static buildDateStamp(timestampMs: number): string {
    const d: Date = new Date(timestampMs > 0 ? timestampMs : Date.now());
    return `${d.getFullYear()}${DateUtils.pad2(d.getMonth() + 1)}${DateUtils.pad2(d.getDate())}_` +
      `${DateUtils.pad2(d.getHours())}${DateUtils.pad2(d.getMinutes())}${DateUtils.pad2(d.getSeconds())}`;
  }
}
