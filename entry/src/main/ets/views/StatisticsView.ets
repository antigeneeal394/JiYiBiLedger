import { AppConstants } from '../common/constants/AppConstants';
import { FormatUtils } from '../common/utils/FormatUtils';
import { PeriodPickerHelper } from '../common/utils/PeriodPickerHelper';
import { CategoryTransactionsSheet } from '../components/CategoryTransactionsSheet';
import { DonutChartCanvas } from '../components/DonutChartCanvas';
import { TrendBarChartCanvas } from '../components/TrendBarChartCanvas';
import { LedgerRepository } from '../data/LedgerRepository';
import { RdbHelper } from '../data/RdbHelper';
import { CategoryStatItem, PeriodStatistics } from '../model/StatisticsModel';
import { TransactionItem, TransactionType } from '../model/TransactionModel';

/**
 * 统计页：月度/年度切换、任意年月滚轮选择、支出/收入切换、流畅动效图表与可下钻分类排行榜
 */
@Component
export struct StatisticsView {
  @Prop topSafeVp: number = 0;
  @Prop @Watch('onActiveTabChange') isActiveTab: boolean = true;
  onRequestEditTransaction: (tx: TransactionItem) => void = () => {};

  @StorageProp(AppConstants.KEY_DATA_VERSION) @Watch('onDataVersionChange') dataVersion: number = 0;
  @StorageProp(AppConstants.KEY_HIDE_AMOUNT) hideAmount: boolean = false;
  @StorageProp(AppConstants.KEY_CURRENCY_SYMBOL) currencySymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;

  @State isYearly: boolean = false;
  @State activeType: TransactionType = TransactionType.EXPENSE;
  @State currentYear: number = new Date().getFullYear();
  @State currentMonth: number = new Date().getMonth() + 1;
  @State stats: PeriodStatistics = new PeriodStatistics();
  @State showCategoryDetailSheet: boolean = false;
  @State drillCategory: CategoryStatItem = new CategoryStatItem();

  private repo: LedgerRepository = LedgerRepository.getInstance();
  private hasLoadedOnce: boolean = false;
  private isDirty: boolean = true;
  private loadSeq: number = 0;

  aboutToAppear(): void {
    if (this.isActiveTab) {
      this.reloadStats();
    }
  }

  onActiveTabChange(): void {
    if (this.isActiveTab && (this.isDirty || !this.hasLoadedOnce)) {
      this.reloadStats();
    }
  }

  onDataVersionChange(): void {
    if (this.isActiveTab) {
      this.reloadStats();
    } else {
      this.isDirty = true;
    }
  }

  private openCategoryDetail(cat: CategoryStatItem): void {
    const copy: CategoryStatItem = new CategoryStatItem();
    copy.categoryId = cat.categoryId;
    copy.categoryName = cat.categoryName;
    copy.categoryIcon = cat.categoryIcon;
    copy.categoryColor = cat.categoryColor;
    copy.totalAmount = cat.totalAmount;
    copy.count = cat.count;
    copy.ratio = cat.ratio;
    this.drillCategory = copy;
    this.showCategoryDetailSheet = true;
  }

  @Builder
  private buildCategoryDetailSheetContent() {
    CategoryTransactionsSheet({
      categoryStat: this.drillCategory,
      isYearly: this.isYearly,
      year: this.currentYear,
      month: this.currentMonth,
      targetType: this.activeType,
      periodLabel: this.stats.periodLabel.length > 0
        ? this.stats.periodLabel
        : `${this.currentYear}年${this.currentMonth}月`,
      onDismiss: () => {
        this.showCategoryDetailSheet = false;
      },
      onRequestEditTransaction: (tx: TransactionItem) => {
        this.onRequestEditTransaction(tx);
      }
    })
  }

  private async reloadStats(): Promise<void> {
    if (!RdbHelper.getInstance().isReady()) {
      return;
    }
    const seq: number = ++this.loadSeq;
    const nextStats: PeriodStatistics = await this.repo.getPeriodStatistics(
      this.isYearly,
      this.currentYear,
      this.currentMonth,
      this.activeType
    );
    if (seq !== this.loadSeq) {
      return;
    }
    this.isDirty = false;
    this.hasLoadedOnce = true;
    this.stats = nextStats;
  }

  private shiftPeriod(delta: number): void {
    if (this.isYearly) {
      this.currentYear += delta;
    } else {
      let targetMonth: number = this.currentMonth + delta;
      let targetYear: number = this.currentYear;
      if (targetMonth < 1) {
        targetMonth = 12;
        targetYear -= 1;
      } else if (targetMonth > 12) {
        targetMonth = 1;
        targetYear += 1;
      }
      this.currentYear = targetYear;
      this.currentMonth = targetMonth;
    }
    this.reloadStats();
  }

  private openPeriodPicker(): void {
    if (this.isYearly) {
      PeriodPickerHelper.showYearPicker(this.getUIContext(), this.currentYear, (pickedYear: number) => {
        if (pickedYear !== this.currentYear) {
          this.currentYear = pickedYear;
          this.reloadStats();
        }
      });
    } else {
      PeriodPickerHelper.showYearMonthPicker(
        this.getUIContext(),
        this.currentYear,
        this.currentMonth,
        (pickedYear: number, pickedMonth: number) => {
          if (pickedYear !== this.currentYear || pickedMonth !== this.currentMonth) {
            this.currentYear = pickedYear;
            this.currentMonth = pickedMonth;
            this.reloadStats();
          }
        }
      );
    }
  }

  private isCurrentPeriod(): boolean {
    const now: Date = new Date();
    if (this.isYearly) {
      return this.currentYear === now.getFullYear();
    }
    return this.currentYear === now.getFullYear() && this.currentMonth === (now.getMonth() + 1);
  }

  private jumpToCurrentPeriod(): void {
    const now: Date = new Date();
    this.currentYear = now.getFullYear();
    this.currentMonth = now.getMonth() + 1;
    this.reloadStats();
  }

  private getTopLegendItems(): CategoryStatItem[] {
    const maxLen: number = Math.min(4, this.stats.categoryStats.length);
    const top: CategoryStatItem[] = [];
    for (let i: number = 0; i < maxLen; i++) {
      top.push(this.stats.categoryStats[i]);
    }
    return top;
  }

  build() {
    Column() {
      // 顶部标题与维度控制栏
      Column({ space: 12 }) {
        Row() {
          Text('收支统计')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))

          Row({ space: 4 }) {
            Text('月度')
              .fontSize(12)
              .fontWeight(!this.isYearly ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(!this.isYearly ? Color.White : $r('app.color.text_secondary'))
              .padding({ left: 12, right: 12, top: 5, bottom: 5 })
              .borderRadius(14)
              .backgroundColor(!this.isYearly ? $r('app.color.brand_primary') : Color.Transparent)
              .animation({ duration: 180, curve: Curve.EaseOut })
              .onClick(() => {
                if (this.isYearly) {
                  this.getUIContext().animateTo({ duration: 200, curve: Curve.EaseOut }, () => {
                    this.isYearly = false;
                  });
                  this.reloadStats();
                }
              })

            Text('年度')
              .fontSize(12)
              .fontWeight(this.isYearly ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.isYearly ? Color.White : $r('app.color.text_secondary'))
              .padding({ left: 12, right: 12, top: 5, bottom: 5 })
              .borderRadius(14)
              .backgroundColor(this.isYearly ? $r('app.color.brand_primary') : Color.Transparent)
              .animation({ duration: 180, curve: Curve.EaseOut })
              .onClick(() => {
                if (!this.isYearly) {
                  this.getUIContext().animateTo({ duration: 200, curve: Curve.EaseOut }, () => {
                    this.isYearly = true;
                  });
                  this.reloadStats();
                }
              })
          }
          .padding(3)
          .borderRadius(18)
          .backgroundColor($r('app.color.bg_input'))
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceBetween)

        Row() {
          // 周期切换器（左右微调 + 点击年月直接滚轮选择 + 回到当前）
          Row({ space: 6 }) {
            Text('‹')
              .fontSize(22)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width(28)
              .height(30)
              .textAlign(TextAlign.Center)
              .borderRadius(15)
              .backgroundColor($r('app.color.bg_input'))
              .onClick(() => this.shiftPeriod(-1))

            Row({ space: 4 }) {
              Text(
                this.isYearly
                  ? `${this.currentYear}年`
                  : `${this.currentYear}年${this.currentMonth}月`
              )
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Text('▾')
                .fontSize(11)
                .fontColor($r('app.color.brand_primary'))
            }
            .height(30)
            .padding({ left: 10, right: 10 })
            .borderRadius(15)
            .backgroundColor($r('app.color.bg_input'))
            .alignItems(VerticalAlign.Center)
            .onClick(() => this.openPeriodPicker())

            Text('›')
              .fontSize(22)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width(28)
              .height(30)
              .textAlign(TextAlign.Center)
              .borderRadius(15)
              .backgroundColor($r('app.color.bg_input'))
              .onClick(() => this.shiftPeriod(1))

            if (!this.isCurrentPeriod()) {
              Text(this.isYearly ? '今年' : '本月')
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.brand_primary'))
                .padding({ left: 8, right: 8, top: 5, bottom: 5 })
                .borderRadius(12)
                .backgroundColor($r('app.color.brand_primary_soft'))
                .onClick(() => this.jumpToCurrentPeriod())
            }
          }
          .alignItems(VerticalAlign.Center)

          // 支出 / 收入切换
          Row({ space: 6 }) {
            Text('支出')
              .fontSize(13)
              .fontWeight(this.activeType === TransactionType.EXPENSE ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.activeType === TransactionType.EXPENSE ? Color.White : $r('app.color.text_secondary'))
              .padding({ left: 13, right: 13, top: 6, bottom: 6 })
              .borderRadius(15)
              .backgroundColor(
                this.activeType === TransactionType.EXPENSE ? $r('app.color.expense_color') : $r('app.color.bg_input')
              )
              .animation({ duration: 180, curve: Curve.EaseOut })
              .onClick(() => {
                if (this.activeType !== TransactionType.EXPENSE) {
                  this.getUIContext().animateTo({ duration: 180, curve: Curve.EaseOut }, () => {
                    this.activeType = TransactionType.EXPENSE;
                  });
                  this.reloadStats();
                }
              })

            Text('收入')
              .fontSize(13)
              .fontWeight(this.activeType === TransactionType.INCOME ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.activeType === TransactionType.INCOME ? Color.White : $r('app.color.text_secondary'))
              .padding({ left: 13, right: 13, top: 6, bottom: 6 })
              .borderRadius(15)
              .backgroundColor(
                this.activeType === TransactionType.INCOME ? $r('app.color.income_color') : $r('app.color.bg_input')
              )
              .animation({ duration: 180, curve: Curve.EaseOut })
              .onClick(() => {
                if (this.activeType !== TransactionType.INCOME) {
                  this.getUIContext().animateTo({ duration: 180, curve: Curve.EaseOut }, () => {
                    this.activeType = TransactionType.INCOME;
                  });
                  this.reloadStats();
                }
              })
          }
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceBetween)
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: this.topSafeVp + 12, bottom: 12 })
      .backgroundColor($r('app.color.bg_card'))

      Scroll() {
        Column({ space: 14 }) {
          // 核心指标三联卡片
          Row({ space: 10 }) {
            Column({ space: 4 }) {
              Text(this.activeType === TransactionType.EXPENSE ? '累计支出' : '累计收入')
                .fontSize(11)
                .fontColor($r('app.color.text_secondary'))
              Text(FormatUtils.formatCurrency(this.stats.activeTotal, this.currencySymbol, this.hideAmount))
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(
                  this.activeType === TransactionType.EXPENSE
                    ? $r('app.color.expense_color')
                    : $r('app.color.income_color')
                )
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(`共 ${this.stats.transactionCount} 笔`)
                .fontSize(10)
                .fontColor($r('app.color.text_tertiary'))
            }
            .layoutWeight(1)
            .padding(12)
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_card'))
            .alignItems(HorizontalAlign.Start)

            Column({ space: 4 }) {
              Text(this.isYearly ? '月均金额' : '日均金额')
                .fontSize(11)
                .fontColor($r('app.color.text_secondary'))
              Text(FormatUtils.formatCurrency(this.stats.averageAmount, this.currencySymbol, this.hideAmount))
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(
                this.hideAmount
                  ? '单笔最高 ****'
                  : `单笔最高 ${FormatUtils.formatCompact(this.stats.maxSingleAmount)}`
              )
                .fontSize(10)
                .fontColor($r('app.color.text_tertiary'))
            }
            .layoutWeight(1)
            .padding(12)
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_card'))
            .alignItems(HorizontalAlign.Start)

            Column({ space: 4 }) {
              Text('期间结余')
                .fontSize(11)
                .fontColor($r('app.color.text_secondary'))
              Text(FormatUtils.formatCurrency(this.stats.balance, this.currencySymbol, this.hideAmount))
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.stats.balance >= 0 ? $r('app.color.income_color') : $r('app.color.expense_color'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(this.stats.balance >= 0 ? '收支健康' : '入不敷出')
                .fontSize(10)
                .fontColor($r('app.color.text_tertiary'))
            }
            .layoutWeight(1)
            .padding(12)
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_card'))
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')

          // 分类占比环形图卡片
          Column({ space: 12 }) {
            Text(this.activeType === TransactionType.EXPENSE ? '支出分类构成' : '收入来源构成')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .width('100%')

            Row({ space: 12 }) {
              DonutChartCanvas({
                items: this.stats.categoryStats,
                totalAmount: this.stats.activeTotal,
                centerTitle: this.activeType === TransactionType.EXPENSE ? '总支出' : '总收入',
                currencySymbol: this.currencySymbol,
                hideAmount: this.hideAmount
              })

              Column({ space: 10 }) {
                if (this.stats.categoryStats.length === 0) {
                  Text('当前周期暂无统计数据')
                    .fontSize(13)
                    .fontColor($r('app.color.text_tertiary'))
                } else {
                  ForEach(this.getTopLegendItems(), (cat: CategoryStatItem) => {
                    Row({ space: 6 }) {
                      Circle().width(9).height(9).fill(cat.categoryColor)
                      Text(cat.categoryName)
                        .fontSize(12)
                        .fontColor($r('app.color.text_primary'))
                        .layoutWeight(1)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      Text(FormatUtils.formatPercent(cat.ratio))
                        .fontSize(12)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.text_secondary'))
                    }
                    .width('100%')
                    .alignItems(VerticalAlign.Center)
                    .onClick(() => this.openCategoryDetail(cat))
                  }, (cat: CategoryStatItem) =>
                    `leg_${cat.categoryId}_${cat.totalAmount}_${cat.ratio.toFixed(4)}_${cat.categoryName}`
                  )
                }
              }
              .layoutWeight(1)
              .justifyContent(FlexAlign.Center)
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .padding(16)
          .borderRadius(16)
          .backgroundColor($r('app.color.bg_card'))

          // 趋势柱状图卡片
          Column({ space: 10 }) {
            Row() {
              Text(this.isYearly ? '月度收支走势' : '每日收支走势')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Text('峰值高亮标注')
                .fontSize(11)
                .fontColor($r('app.color.text_tertiary'))
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)

            TrendBarChartCanvas({
              points: this.stats.trendPoints,
              barColor: this.activeType === TransactionType.EXPENSE ? '#0F9D7A' : '#2563EB',
              highlightColor: this.activeType === TransactionType.EXPENSE ? '#E5484D' : '#0F9D7A',
              hideAmount: this.hideAmount
            })
          }
          .width('100%')
          .padding(16)
          .borderRadius(16)
          .backgroundColor($r('app.color.bg_card'))

          // 分类排行明细卡片
          Column({ space: 12 }) {
            Row() {
              Text(this.activeType === TransactionType.EXPENSE ? '支出分类排行' : '收入分类排行')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              if (this.stats.categoryStats.length > 0) {
                Text('点击下钻查看明细 ›')
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
              }
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            .alignItems(VerticalAlign.Center)

            if (this.stats.categoryStats.length === 0) {
              Column({ space: 6 }) {
                Text('📊').fontSize(36)
                Text('记上一笔后，这里会自动生成分类排行')
                  .fontSize(13)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .width('100%')
              .padding({ top: 18, bottom: 18 })
              .alignItems(HorizontalAlign.Center)
            } else {
              ForEach(this.stats.categoryStats, (cat: CategoryStatItem) => {
                Column({ space: 6 }) {
                  Row({ space: 10 }) {
                    Stack({ alignContent: Alignment.Center }) {
                      Circle()
                        .width(34)
                        .height(34)
                        .fill(cat.categoryColor)
                        .opacity(0.16)
                      Text(cat.categoryIcon).fontSize(16)
                    }

                    Column({ space: 2 }) {
                      Row() {
                        Text(cat.categoryName)
                          .fontSize(14)
                          .fontWeight(FontWeight.Medium)
                          .fontColor($r('app.color.text_primary'))
                        Text(`  ${cat.count} 笔 · ${FormatUtils.formatPercent(cat.ratio)}`)
                          .fontSize(11)
                          .fontColor($r('app.color.text_tertiary'))
                      }

                      Progress({
                        value: Math.max(2, Math.round(cat.ratio * 100)),
                        total: 100,
                        type: ProgressType.Linear
                      })
                        .width('100%')
                        .height(5)
                        .color(cat.categoryColor)
                        .backgroundColor($r('app.color.divider'))
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    Row({ space: 4 }) {
                      Text(FormatUtils.formatCurrency(cat.totalAmount, this.currencySymbol, this.hideAmount))
                        .fontSize(14)
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.text_primary'))
                      Text('›')
                        .fontSize(16)
                        .fontColor($r('app.color.text_tertiary'))
                    }
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)
                }
                .padding({ top: 4, bottom: 4 })
                .onClick(() => this.openCategoryDetail(cat))
              }, (cat: CategoryStatItem) =>
                `rank_${cat.categoryId}_${cat.totalAmount}_${cat.ratio.toFixed(4)}_${cat.count}_${cat.categoryName}_${this.hideAmount}_${this.currencySymbol}`
              )
            }
          }
          .width('100%')
          .padding(16)
          .borderRadius(16)
          .backgroundColor($r('app.color.bg_card'))
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 24 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_page'))
    .bindSheet($$this.showCategoryDetailSheet, this.buildCategoryDetailSheetContent(), {
      height: SheetSize.LARGE,
      showClose: false,
      dragBar: true,
      backgroundColor: $r('app.color.bg_card')
    })
  }
}
