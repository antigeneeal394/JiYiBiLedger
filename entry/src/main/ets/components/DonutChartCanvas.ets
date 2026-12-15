import { FormatUtils } from '../common/utils/FormatUtils';
import { CategoryStatItem } from '../model/StatisticsModel';

/**
 * 分类占比环形图组件（基于 ArkUI Canvas 2D 原生绘制）
 */
@Component
export struct DonutChartCanvas {
  @Prop @Watch('onChartPropsChanged') items: CategoryStatItem[] = [];
  @Prop @Watch('onChartPropsChanged') totalAmount: number = 0;
  @Prop @Watch('onChartPropsChanged') centerTitle: string = '总支出';
  @Prop @Watch('onChartPropsChanged') currencySymbol: string = '¥';
  @Prop @Watch('onChartPropsChanged') hideAmount: boolean = false;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private isCanvasReady: boolean = false;

  onChartPropsChanged(): void {
    if (this.isCanvasReady) {
      this.drawDonut();
    }
  }

  private drawDonut(): void {
    const w: number = this.ctx.width;
    const h: number = this.ctx.height;
    if (w <= 0 || h <= 0) {
      return;
    }

    this.ctx.clearRect(0, 0, w, h);

    const cx: number = w / 2;
    const cy: number = h / 2;
    const radius: number = Math.min(w, h) * 0.38;
    const lineWidth: number = Math.max(16, radius * 0.34);

    if (this.items.length === 0 || this.totalAmount <= 0) {
      this.ctx.beginPath();
      this.ctx.arc(cx, cy, radius, 0, Math.PI * 2);
      this.ctx.strokeStyle = 'rgba(156, 163, 175, 0.25)';
      this.ctx.lineWidth = lineWidth;
      this.ctx.stroke();
      return;
    }

    const gapAngle: number = this.items.length > 1 ? 0.03 : 0;
    let startAngle: number = -Math.PI / 2;

    for (let i: number = 0; i < this.items.length; i++) {
      const seg: CategoryStatItem = this.items[i];
      const rawSweep: number = (seg.totalAmount / this.totalAmount) * Math.PI * 2;
      if (rawSweep <= 0.005) {
        continue;
      }
      const sweep: number = Math.max(0.02, rawSweep - gapAngle);
      const endAngle: number = startAngle + sweep;

      this.ctx.beginPath();
      this.ctx.arc(cx, cy, radius, startAngle, endAngle);
      this.ctx.strokeStyle = seg.categoryColor;
      this.ctx.lineWidth = lineWidth;
      this.ctx.lineCap = 'butt';
      this.ctx.stroke();

      startAngle += rawSweep;
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Canvas(this.ctx)
        .width(200)
        .height(200)
        .onReady(() => {
          this.isCanvasReady = true;
          this.drawDonut();
        })

      Column({ space: 4 }) {
        Text(this.centerTitle)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
        Text(FormatUtils.formatCurrency(this.totalAmount, this.currencySymbol, this.hideAmount))
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width(116)
      .alignItems(HorizontalAlign.Center)
    }
    .width(200)
    .height(200)
  }
}
