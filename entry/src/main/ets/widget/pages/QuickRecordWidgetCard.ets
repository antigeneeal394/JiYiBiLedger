import { IconRegistry } from '../../common/utils/IconRegistry';

const quickWidgetStorage: LocalStorage = new LocalStorage();

/**
 * 桌面服务卡片：高频分类一键记账（支持 2×2 与 2×4）
 * 点击任意分类直达《记一笔账》并自动预选该分类，输入金额即可完成记账
 */
@Entry(quickWidgetStorage)
@Component
struct QuickRecordWidgetCard {
  @LocalStorageProp('todayExpenseText') todayExpenseText: string = '¥0.00';
  @LocalStorageProp('themeGradStart') themeGradStart: string = '#10B290';
  @LocalStorageProp('themeGradMid') themeGradMid: string = '#1AC4A4';
  @LocalStorageProp('themeGradEnd') themeGradEnd: string = '#32D4C6';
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
  private buildShortcutTile(iconKey: string, label: string, presetType: number, categoryName: string) {
    Column({ space: 4 }) {
      Image(IconRegistry.resolveMedia(iconKey))
        .width(this.isWide ? 20 : 18)
        .height(this.isWide ? 20 : 18)
        .objectFit(ImageFit.Contain)
        .fillColor(Color.White)
      Text(label)
        .fontSize(11)
        .minFontSize(9)
        .fontWeight(FontWeight.Medium)
        .fontColor(Color.White)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .layoutWeight(1)
    .height('100%')
    .constraintSize({ maxHeight: this.isWide ? 72 : 80 })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .borderRadius(14)
    .backgroundColor('#30FFFFFF')
    .onClick(() => {
      this.launchQuickCategory(presetType, categoryName);
    })
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 6 }) {
        Row({ space: 5 }) {
          Image(IconRegistry.resolveMedia('ic_cat_utility'))
            .width(14)
            .height(14)
            .objectFit(ImageFit.Contain)
            .fillColor(Color.White)
          Text('快捷记账')
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .flexShrink(1)
          Row({ space: 2 }) {
            Column().width(7).height(3).borderRadius(1.5).backgroundColor('#FF858F')
            Column().width(7).height(3).borderRadius(1.5).backgroundColor('#FFE066')
            Column().width(7).height(3).borderRadius(1.5).backgroundColor('#6CC8FF')
          }
          .flexShrink(0)
        }
        .layoutWeight(1)
        .flexShrink(1)
        .alignItems(VerticalAlign.Center)
        if (this.isWide) {
          Text(`今日 ${this.todayExpenseText}`)
            .fontSize(11)
            .fontColor('#D9FFFFFF')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .constraintSize({ maxWidth: '50%' })
            .flexShrink(0)
        }
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .alignItems(VerticalAlign.Center)

      if (this.isWide) {
        Row({ space: 6 }) {
          this.buildShortcutTile('ic_cat_food', '餐饮', 0, '餐饮')
          this.buildShortcutTile('ic_cat_drink', '饮品', 0, '饮品零食')
          this.buildShortcutTile('ic_cat_transport', '交通', 0, '交通出行')
          this.buildShortcutTile('ic_cat_shopping', '购物', 0, '日用购物')
          this.buildShortcutTile(IconRegistry.UI_TRANSFER, '转账', 2, '')
        }
        .width('100%')
        .layoutWeight(1)
        .alignItems(VerticalAlign.Center)
      } else {
        Column({ space: 6 }) {
          Row({ space: 6 }) {
            this.buildShortcutTile('ic_cat_food', '餐饮', 0, '餐饮')
            this.buildShortcutTile('ic_cat_transport', '交通', 0, '交通出行')
          }
          .width('100%')
          .layoutWeight(1)

          Row({ space: 6 }) {
            this.buildShortcutTile('ic_cat_shopping', '购物', 0, '日用购物')
            this.buildShortcutTile(IconRegistry.UI_ADD, '记一笔', 0, '')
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
      colors: [[this.themeGradStart, 0.0], [this.themeGradMid, 0.6], [this.themeGradEnd, 1.0]]
    })
    .onClick(() => {
      this.launchQuickCategory(0, '');
    })
  }
}
