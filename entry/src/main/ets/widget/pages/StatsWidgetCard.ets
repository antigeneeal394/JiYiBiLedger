import { IconRegistry } from '../../common/utils/IconRegistry';

const statsWidgetStorage: LocalStorage = new LocalStorage();

/**
 * 桌面服务卡片：月度收支结余与 Top 消费分类排行（支持 2×4 与 4×4）
 * 点击卡片直达 App「统计」页，点击按钮可快速记一笔
 */
@Entry(statsWidgetStorage)
@Component
struct StatsWidgetCard {
  @LocalStorageProp('monthLabel') monthLabel: string = '本月收支';
  @LocalStorageProp('monthExpenseText') monthExpenseText: string = '¥0.00';
  @LocalStorageProp('monthIncomeText') monthIncomeText: string = '¥0.00';
  @LocalStorageProp('monthBalanceText') monthBalanceText: string = '¥0.00';
  @LocalStorageProp('budgetRemainingText') budgetRemainingText: string = '未设预算';
  @LocalStorageProp('isOverBudget') isOverBudget: boolean = false;
  @LocalStorageProp('top1Name') top1Name: string = '';
  @LocalStorageProp('top1Icon') top1Icon: string = 'ic_cat_food';
  @LocalStorageProp('top1Color') top1Color: string = '#12B896';
  @LocalStorageProp('top1Amount') top1Amount: string = '';
  @LocalStorageProp('top1Percent') top1Percent: number = 0;
  @LocalStorageProp('top2Name') top2Name: string = '';
  @LocalStorageProp('top2Icon') top2Icon: string = 'ic_cat_transport';
  @LocalStorageProp('top2Color') top2Color: string = '#3B9EFF';
  @LocalStorageProp('top2Amount') top2Amount: string = '';
  @LocalStorageProp('top2Percent') top2Percent: number = 0;
  @LocalStorageProp('top3Name') top3Name: string = '';
  @LocalStorageProp('top3Icon') top3Icon: string = 'ic_cat_shopping';
  @LocalStorageProp('top3Color') top3Color: string = '#F45B84';
  @LocalStorageProp('top3Amount') top3Amount: string = '';
  @LocalStorageProp('top3Percent') top3Percent: number = 0;
  @LocalStorageProp('themePrimary') themePrimary: string = '#12B896';
  @LocalStorageProp('isLarge') isLarge: boolean = true;

  private openStatsTab(): void {
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: {
        targetAction: 'open_tab',
        tabIndex: 1
      }
    });
  }

  private openQuickRecord(): void {
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: {
        targetAction: 'quick_record',
        presetType: 0,
        presetCategoryName: ''
      }
    });
  }

  private getTopIcon(slot: number): string {
    if (slot === 1) {
      return this.top1Icon;
    }
    return slot === 2 ? this.top2Icon : this.top3Icon;
  }

  private getTopName(slot: number): string {
    if (slot === 1) {
      return this.top1Name;
    }
    return slot === 2 ? this.top2Name : this.top3Name;
  }

  private getTopColor(slot: number): string {
    if (slot === 1) {
      return this.top1Color;
    }
    return slot === 2 ? this.top2Color : this.top3Color;
  }

  private getTopAmount(slot: number): string {
    if (slot === 1) {
      return this.top1Amount;
    }
    return slot === 2 ? this.top2Amount : this.top3Amount;
  }

  private getTopPercent(slot: number): number {
    if (slot === 1) {
      return this.top1Percent;
    }
    return slot === 2 ? this.top2Percent : this.top3Percent;
  }

  @Builder
  private buildTopCategoryBar(slot: number) {
    Column({ space: 4 }) {
      Row({ space: 6 }) {
        Image(IconRegistry.resolveMedia(this.getTopIcon(slot)))
          .width(14)
          .height(14)
          .objectFit(ImageFit.Contain)
          .fillColor(this.getTopColor(slot))
        Text(this.getTopName(slot))
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(
          this.getTopAmount(slot).endsWith('****')
            ? this.getTopAmount(slot)
            : `${this.getTopAmount(slot)} (${this.getTopPercent(slot)}%)`
        )
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Progress({
        value: this.getTopPercent(slot) > 0 ? Math.max(2, Math.min(100, this.getTopPercent(slot))) : 0,
        total: 100,
        type: ProgressType.Linear
      })
        .width('100%')
        .height(5)
        .color(this.getTopColor(slot))
        .backgroundColor($r('app.color.divider'))
    }
    .width('100%')
  }

  build() {
    Column({ space: 10 }) {
      // 头部
      Row({ space: 8 }) {
        Row({ space: 5 }) {
          Image(IconRegistry.resolveMedia(IconRegistry.TAB_STATS_FILL))
            .width(15)
            .height(15)
            .objectFit(ImageFit.Contain)
            .fillColor(this.themePrimary)
          Text(`${this.monthLabel.replace('支出', '')}收支概览`)
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .flexShrink(1)
        }
        .layoutWeight(1)
        .alignItems(VerticalAlign.Center)

        Button('+ 记一笔')
          .height(24)
          .padding({ left: 10, right: 10 })
          .borderRadius(12)
          .fontSize(11)
          .fontWeight(FontWeight.Medium)
          .fontColor(Color.White)
          .backgroundColor(this.themePrimary)
          .onClick(() => this.openQuickRecord())
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .alignItems(VerticalAlign.Center)

      // 三栏核心数据：支出 / 收入 / 结余
      Row({ space: 8 }) {
        Column({ space: 2 }) {
          Text('支出').fontSize(10).fontColor($r('app.color.text_secondary'))
          Text(this.monthExpenseText)
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.expense_color'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .padding({ left: 8, right: 8, top: 6, bottom: 6 })
        .borderRadius(10)
        .backgroundColor($r('app.color.danger_soft'))
        .alignItems(HorizontalAlign.Start)

        Column({ space: 2 }) {
          Text('收入').fontSize(10).fontColor($r('app.color.text_secondary'))
          Text(this.monthIncomeText)
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.income_color'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .padding({ left: 8, right: 8, top: 6, bottom: 6 })
        .borderRadius(10)
        .backgroundColor($r('app.color.income_soft_bg'))
        .alignItems(HorizontalAlign.Start)

        Column({ space: 2 }) {
          Text('结余').fontSize(10).fontColor($r('app.color.text_secondary'))
          Text(this.monthBalanceText)
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.monthBalanceText.startsWith('-') ? $r('app.color.expense_color') : $r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .padding({ left: 8, right: 8, top: 6, bottom: 6 })
        .borderRadius(10)
        .backgroundColor($r('app.color.bg_input'))
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')

      // Top 消费分类（4x4 显示 Top 3 + 进度条；2x4 显示精简一行 Top 2 标签）
      if (this.isLarge) {
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            Text('本月消费 Top 3')
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Text(this.budgetRemainingText)
              .fontSize(11)
              .fontColor(this.isOverBudget ? $r('app.color.expense_color') : this.themePrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .flexShrink(1)
          }
          .width('100%')
          .justifyContent(FlexAlign.SpaceBetween)

          if (this.top1Name.length === 0) {
            Text('本月暂无支出记录，点击右上角记一笔')
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
              .margin({ top: 18 })
          } else {
            this.buildTopCategoryBar(1)
            if (this.top2Name.length > 0) {
              this.buildTopCategoryBar(2)
            }
            if (this.top3Name.length > 0) {
              this.buildTopCategoryBar(3)
            }
          }
        }
        .width('100%')
        .layoutWeight(1)
      } else if (this.top1Name.length > 0) {
        Row({ space: 8 }) {
          Row({ space: 4 }) {
            Image(IconRegistry.resolveMedia(this.top1Icon))
              .width(12)
              .height(12)
              .objectFit(ImageFit.Contain)
              .fillColor(this.top1Color)
            Text(
              this.top1Amount.endsWith('****')
                ? `TOP1 ${this.top1Name}`
                : `TOP1 ${this.top1Name} ${this.top1Percent}%`
            )
              .fontSize(11)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .layoutWeight(1)
          .alignItems(VerticalAlign.Center)

          if (this.top2Name.length > 0) {
            Row({ space: 4 }) {
              Image(IconRegistry.resolveMedia(this.top2Icon))
                .width(12)
                .height(12)
                .objectFit(ImageFit.Contain)
                .fillColor(this.top2Color)
              Text(
                this.top2Amount.endsWith('****')
                  ? `TOP2 ${this.top2Name}`
                  : `TOP2 ${this.top2Name} ${this.top2Percent}%`
              )
                .fontSize(11)
                .fontColor($r('app.color.text_secondary'))
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .alignItems(VerticalAlign.Center)
          }
        }
        .width('100%')
      }
    }
    .width('100%')
    .height('100%')
    .padding(14)
    .backgroundColor($r('app.color.bg_card'))
    .onClick(() => this.openStatsTab())
  }
}
