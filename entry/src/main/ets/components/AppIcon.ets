import { IconRegistry } from '../common/utils/IconRegistry';

/**
 * 统一矢量 SVG 图标组件（自动兼容新版图标键与历史 Emoji，支持动态染色）
 */
@Component
export struct AppIcon {
  @Prop icon: string = 'ic_cat_bill';
  @Prop iconSize: number = 18;
  @Prop tintColor: ResourceColor = Color.White;

  build() {
    Image(IconRegistry.resolveMedia(this.icon))
      .width(this.iconSize)
      .height(this.iconSize)
      .objectFit(ImageFit.Contain)
      .fillColor(this.tintColor)
  }
}
