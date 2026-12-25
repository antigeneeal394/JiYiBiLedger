import { IconRegistry } from '../common/utils/IconRegistry';

/**
 * 统一矢量 SVG 图标组件（自动兼容新版图标键与历史 Emoji，支持动态染色）
 */
@Component
export struct AppIcon {
  @Prop icon: string = 'ic_cat_bill';
  @Prop iconSize: number = 18;
  @Prop tintColor: ResourceColor = $r('app.color.text_primary');

  build() {
    Image(IconRegistry.resolveMedia(this.icon))
      .width(Number.isFinite(this.iconSize) && this.iconSize > 0 ? this.iconSize : 18)
      .height(Number.isFinite(this.iconSize) && this.iconSize > 0 ? this.iconSize : 18)
      .objectFit(ImageFit.Contain)
      .fillColor(this.tintColor)
      .draggable(false)
      .accessibilityLevel('no')
  }
}
