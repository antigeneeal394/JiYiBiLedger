const quickWidgetStorage: LocalStorage = new LocalStorage();

/**
 * 桌面服务卡片：高频分类一键记账（支持 2×2 与 2×4）
 * 点击任意分类直达《记一笔账》并自动预选该分类，输入金额即可完成记账
 */
@Entry(quickWidgetStorage)
@Component
struct QuickRecordWidgetCard {
  @LocalStorageProp('todayExpenseText') todayExpenseText: string = '¥0.00';
  @LocalStorageProp('isWide') isWide: boolean = true;

  private launchQuickCategory(presetType: number, categoryName: string): void {
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: {
        targetAction: 'quick_record',
        presetType: presetType,
        presetCategoryName: categoryName
      }
    });
  }

  @Builder
  private buildShortcutTile(icon: string, label: string, presetType: number, categoryName: string) {
    Column({ space: 3 }) {
      Text(icon).fontSize(this.isWide ? 18 : 16)
      Text(label)
        .fontSize(11)
        .fontWeight(FontWeight.Medium)
        .fontColor(Color.White)
        .maxLines(1)
    }
    .layoutWeight(1)
    .height('100%')
    .constraintSize({ maxHeight: this.isWide ? 72 : 80 })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .borderRadius(12)
    .backgroundColor('#28FFFFFF')
    .onClick(() => {
      this.launchQuickCategory(presetType, categoryName);
    })
  }

  build() {
    Column({ space: 8 }) {
      Row() {
        Row({ space: 4 }) {
          Text('⚡').fontSize(13)
          Text('快捷记账')
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
        }
        if (this.isWide) {
          Text(`今日 ${this.todayExpenseText}`)
            .fontSize(11)
            .fontColor('#D1FAE5')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .alignItems(VerticalAlign.Center)

      if (this.isWide) {
        Row({ space: 6 }) {
          this.buildShortcutTile('🍜', '餐饮', 0, '餐饮')
          this.buildShortcutTile('☕', '饮品', 0, '饮品零食')
          this.buildShortcutTile('🚇', '交通', 0, '交通出行')
          this.buildShortcutTile('🛒', '购物', 0, '日用购物')
          this.buildShortcutTile('🔁', '转账', 2, '')
        }
        .width('100%')
        .layoutWeight(1)
        .alignItems(VerticalAlign.Center)
      } else {
        Column({ space: 6 }) {
          Row({ space: 6 }) {
            this.buildShortcutTile('🍜', '餐饮', 0, '餐饮')
            this.buildShortcutTile('🚇', '交通', 0, '交通出行')
          }
          .width('100%')
          .layoutWeight(1)

          Row({ space: 6 }) {
            this.buildShortcutTile('🛒', '购物', 0, '日用购物')
            this.buildShortcutTile('➕', '记一笔', 0, '')
          }
          .width('100%')
          .layoutWeight(1)
        }
        .width('100%')
        .layoutWeight(1)
      }
    }
    .width('100%')
    .height('100%')
    .padding(12)
    .linearGradient({
      direction: GradientDirection.RightBottom,
      colors: [['#086A52', 0.0], ['#0F9D7A', 0.6], ['#10B981', 1.0]]
    })
  }
}
