import { IconRegistry } from '../common/utils/IconRegistry';
import { AppIcon } from './AppIcon';

/**
 * 我的页设置菜单项组件（使用 @Component + @Prop 保障所有动态数值、主题色与币种标签实时响应刷新，
 * 避免 ArkUI @Builder 基础类型值传递导致的显示冻结问题）
 */
@Component
export struct ProfileMenuRow {
  @Prop icon: string = 'ic_cat_bill';
  @Prop accentColor: ResourceColor = '#12B896';
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop trailingText: string = '';
  onTap: () => void = () => {};

  build() {
    Row({ space: 12 }) {
      Stack({ alignContent: Alignment.Center }) {
        Row()
          .width(34)
          .height(34)
          .borderRadius(10)
          .backgroundColor($r('app.color.bg_input'))
        AppIcon({
          icon: this.icon,
          iconSize: 18,
          tintColor: this.accentColor
        })
      }

      Column({ space: 2 }) {
        Text(this.title)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.subtitle.length > 0) {
          Text(this.subtitle)
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (this.trailingText.length > 0) {
        Text(this.trailingText)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ maxWidth: '34%' })
      }
      AppIcon({
        icon: IconRegistry.UI_ARROW_RIGHT,
        iconSize: 18,
        tintColor: $r('app.color.text_tertiary')
      })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: 16, right: 16, top: 13, bottom: 13 })
    .onClick(() => this.onTap())
  }
}
