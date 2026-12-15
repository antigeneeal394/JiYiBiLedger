const widgetStorage: LocalStorage = new LocalStorage();

/**
 * 《记一笔账》桌面服务卡片页面（同时适配 2×2 紧凑卡片与 2×4 宽卡片）
 * 点击「+ 记一笔」通过 router 事件直达 EntryAbility 并自动弹出记账键盘
 */
@Entry(widgetStorage)
@Component
struct LedgerWidgetCard {
  @LocalStorageProp('monthLabel') monthLabel: string = '本月支出';
  @LocalStorageProp('monthExpenseText') monthExpenseText: string = '¥0.00';
  @LocalStorageProp('todayExpenseText') todayExpenseText: string = '¥0.00';
  @LocalStorageProp('budgetRemainingText') budgetRemainingText: string = '月度预算正常';
  @LocalStorageProp('budgetPercent') budgetPercent: number = 0;
  @LocalStorageProp('isOverBudget') isOverBudget: boolean = false;
  @LocalStorageProp('recordCount') recordCount: number = 0;
  @LocalStorageProp('updatedTime') updatedTime: string = '';
  @LocalStorageProp('isWide') isWide: boolean = true;

  private openQuickRecord(): void {
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: {
        targetAction: 'quick_record'
      }
    });
  }

  private openLedgerHome(): void {
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: {
        targetAction: 'home'
      }
    });
  }

  build() {
    Column({ space: 6 }) {
      // 顶部栏：品牌标识 + 快捷记一笔按钮
      Row() {
        Row({ space: 4 }) {
          Text('📒').fontSize(14)
          Text(this.monthLabel)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#D1FAE5')
            .maxLines(1)
        }

        Button(this.isWide ? '+ 记一笔' : '+ 记')
          .height(24)
          .padding({ left: this.isWide ? 10 : 8, right: this.isWide ? 10 : 8 })
          .borderRadius(12)
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor('#0A7E62')
          .backgroundColor(Color.White)
          .onClick(() => {
            this.openQuickRecord();
          })
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .alignItems(VerticalAlign.Center)

      // 主金额区
      if (this.isWide) {
        Row() {
          Column({ space: 2 }) {
            Text(this.monthExpenseText)
              .fontSize(24)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(`今日 ${this.todayExpenseText} · 本月 ${this.recordCount} 笔`)
              .fontSize(11)
              .fontColor('#CCFBF1')
              .maxLines(1)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Column({ space: 2 }) {
            Text(this.budgetRemainingText)
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.isOverBudget ? '#FECACA' : '#FFFFFF')
              .maxLines(1)
            if (this.updatedTime.length > 0) {
              Text(`更新 ${this.updatedTime}`)
                .fontSize(10)
                .fontColor('#A7F3D0')
            }
          }
          .alignItems(HorizontalAlign.End)
        }
        .width('100%')
        .alignItems(VerticalAlign.Bottom)
      } else {
        Column({ space: 3 }) {
          Text(this.monthExpenseText)
            .fontSize(21)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(`今日 ${this.todayExpenseText}`)
            .fontSize(10)
            .fontColor('#CCFBF1')
            .maxLines(1)
          Text(this.budgetRemainingText)
            .fontSize(10)
            .fontColor(this.isOverBudget ? '#FECACA' : '#E6F6F1')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }

      // 底部预算进度条
      Progress({
        value: Math.min(100, Math.max(0, this.budgetPercent)),
        total: 100,
        type: ProgressType.Linear
      })
        .width('100%')
        .height(5)
        .color(this.isOverBudget ? '#FCA5A5' : '#FFFFFF')
        .backgroundColor('#38FFFFFF')
    }
    .width('100%')
    .height('100%')
    .padding(14)
    .justifyContent(FlexAlign.SpaceBetween)
    .linearGradient({
      direction: GradientDirection.RightBottom,
      colors: [['#0A7E62', 0.0], ['#0F9D7A', 0.55], ['#14B88A', 1.0]]
    })
    .onClick(() => {
      this.openLedgerHome();
    })
  }
}
