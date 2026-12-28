import { CategoryStatItem, PeriodComparisonResult, PeriodStatistics } from './StatisticsModel';
import { DailyTransactionGroup, TransactionItem, TransactionType } from './TransactionModel';

/**
 * 账单分享海报类型
 */
export enum SharePosterKind {
  TRANSACTION = 0,       // 单笔账单小票海报
  PERIOD_REPORT = 1,     // 统计页月度 / 年度报告海报
  COMPARISON_REPORT = 2, // 统计页月度 / 年度对比战报海报
  CATEGORY_LIST = 3,     // 分类下钻明细清单海报
  HOME_SUMMARY = 4       // 首页汇总 / 筛选结果清单海报
}

/**
 * 海报上的单条明细或摘要指标
 */
export class SharePosterRow {
  public key: string = '';
  public label: string = '';
  public subLabel: string = '';
  public valueText: string = '';
  public valueColorHex: string = '#16262E';
  public dotColorHex: string = '#12B896';
  public ratio: number = -1; // >= 0 时显示占比进度条
}

/**
 * 海报渲染隐私选项
 */
export class SharePrivacyOptions {
  public hideAmount: boolean = false;
  public hideAccount: boolean = false;
  public hideNote: boolean = false;

  public static create(hideAmount: boolean, hideAccount: boolean, hideNote: boolean): SharePrivacyOptions {
    const opts: SharePrivacyOptions = new SharePrivacyOptions();
    opts.hideAmount = hideAmount;
    opts.hideAccount = hideAccount;
    opts.hideNote = hideNote;
    return opts;
  }
}

/**
 * 海报生成请求（由各页面/半模态传给 BillShareModal，隐私开关变化时在弹窗内实时重算海报）
 */
export class SharePosterRequest {
  public kind: SharePosterKind = SharePosterKind.TRANSACTION;

  // 单笔账单模式
  public transaction: TransactionItem = new TransactionItem();

  // 统计页单周期报告模式
  public periodStats: PeriodStatistics = new PeriodStatistics();
  public isYearly: boolean = false;
  public year: number = 0;
  public month: number = 0;
  public activeType: TransactionType = TransactionType.EXPENSE;

  // 统计页对比报告模式
  public comparison: PeriodComparisonResult = new PeriodComparisonResult();

  // 分类下钻明细模式
  public categoryStat: CategoryStatItem = new CategoryStatItem();
  public periodLabel: string = '';
  public transactions: TransactionItem[] = [];

  // 首页汇总 / 筛选清单模式
  public homeTitle: string = '';
  public homeSubtitle: string = '';
  public homeIncome: number = 0;
  public homeExpense: number = 0;
  public homeGroups: DailyTransactionGroup[] = [];
  public selectedTypeFilter: number = -1;
  public searchKeyword: string = '';
  public selectedDateKey: string = '';

  public hasAccountInfo(): boolean {
    if (this.kind === SharePosterKind.TRANSACTION) {
      return this.transaction.accountName.trim().length > 0 || this.transaction.toAccountName.trim().length > 0;
    }
    if (this.kind === SharePosterKind.CATEGORY_LIST) {
      return this.transactions.length > 0;
    }
    if (this.kind === SharePosterKind.HOME_SUMMARY) {
      for (let i: number = 0; i < this.homeGroups.length; i++) {
        if (this.homeGroups[i].items.length > 0) {
          return true;
        }
      }
      return false;
    }
    return false;
  }

  public hasNoteInfo(): boolean {
    if (this.kind === SharePosterKind.TRANSACTION) {
      return this.transaction.note.trim().length > 0;
    }
    if (this.kind === SharePosterKind.CATEGORY_LIST) {
      for (let i: number = 0; i < this.transactions.length; i++) {
        if (this.transactions[i].note.trim().length > 0) {
          return true;
        }
      }
      return false;
    }
    if (this.kind === SharePosterKind.HOME_SUMMARY) {
      for (let i: number = 0; i < this.homeGroups.length; i++) {
        const items: TransactionItem[] = this.homeGroups[i].items;
        for (let j: number = 0; j < items.length; j++) {
          if (items[j].note.trim().length > 0) {
            return true;
          }
        }
      }
      return false;
    }
    return false;
  }
}

/**
 * 供 BillShareModal 渲染的最终只读海报数据
 */
export class SharePosterData {
  public kind: SharePosterKind = SharePosterKind.TRANSACTION;
  public badgeLabel: string = '账单海报';
  public title: string = '';
  public subtitle: string = '';
  public heroIcon: string = '';
  public heroIconBgHex: string = '#12B896';
  public heroLabel: string = '';
  public heroValueText: string = '';
  public heroValueColorHex: string = '#16262E';
  public summaryItems: SharePosterRow[] = [];
  public rowsTitle: string = '';
  public rows: SharePosterRow[] = [];
  public omittedCount: number = 0;
  public totalRecordCount: number = 0;
  public generatedAtText: string = '';
  public footerTagline: string = '记一笔账 · 纯本地隐私记账';
  public fileNameStem: string = 'jiyibi_poster';
}
