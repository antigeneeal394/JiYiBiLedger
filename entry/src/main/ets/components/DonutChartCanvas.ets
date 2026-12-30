import { FormatUtils } from '../common/utils/FormatUtils';
import { CategoryStatItem } from '../model/StatisticsModel';

const ANIM_DURATION_MS: number = 220;
const FRAME_INTERVAL_MS: number = 16;

/**
 * 分类占比环形图组件（基于 ArkUI Canvas 2D 原生绘制，合并重绘并带 220ms 缓动展开动画）
 */
@Component
export struct DonutChartCanvas {
  @Prop @Watch('scheduleAnimatedRedraw') items: CategoryStatItem[] = [];
  @Prop @Watch('scheduleAnimatedRedraw') totalAmount: number = 0;
  @Prop @Watch('scheduleAnimatedRedraw') centerTitle: string = '总支出';
  @Prop @Watch('scheduleAnimatedRedraw') currencySymbol: string = '¥';
  @Prop @Watch('scheduleAnimatedRedraw') hideAmount: boolean = false;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private isCanvasReady: boolean = false;
  private lastAreaW: number = 0;
  private lastAreaH: number = 0;
  private coalesceTimer: number = -1;
  private animTimer: number = -1;

  aboutToDisappear(): void {
    this.isCanvasReady = false;
    this.clearTimers();
  }

  private clearTimers(): void {
    if (this.coalesceTimer >= 0) {
      clearTimeout(this.coalesceTimer);
      this.coalesceTimer = -1;
    }
    if (this.animTimer >= 0) {
      clearInterval(this.animTimer);
      this.animTimer = -1;
    }
  }

  scheduleAnimatedRedraw(): void {
    if (!this.isCanvasReady) {
      return;
    }
    // 合并同一帧内多个 @Prop 变更，避免重复重绘 4~5 次
    if (this.coalesceTimer >= 0) {
      clearTimeout(this.coalesceTimer);
    }
    this.coalesceTimer = setTimeout(() => {
      this.coalesceTimer = -1;
      if (this.isCanvasReady) {
        this.startSweepAnimation();
      }
    }, 16);
  }

  private startSweepAnimation(): void {
    if (this.coalesceTimer >= 0) {
      clearTimeout(this.coalesceTimer);
      this.coalesceTimer = -1;
    }
    if (this.animTimer >= 0) {
      clearInterval(this.animTimer);
      this.animTimer = -1;
    }
    if (!Number.isFinite(this.totalAmount) || this.items.length === 0 || this.totalAmount <= 0) {
      this.drawDonut(1);
      return;
    }
    const startTime: number = Date.now();
    this.drawDonut(0.08);
    this.animTimer = setInterval(() => {
      if (!this.isCanvasReady) {
        clearInterval(this.animTimer);
        this.animTimer = -1;
        return;
      }
      const elapsed: number = Date.now() - startTime;
      const linear: number = Math.min(1, elapsed / ANIM_DURATION_MS);
      const eased: number = 1 - Math.pow(1 - linear, 3);
      this.drawDonut(eased);
      if (linear >= 1) {
        clearInterval(this.animTimer);
        this.animTimer = -1;
      }
    }, FRAME_INTERVAL_MS);
  }

  private drawDonut(progress: number): void {
    const w: number = this.ctx.width;
    const h: number = this.ctx.height;
    if (w <= 0 || h <= 0) {
      return;
    }

    this.ctx.clearRect(0, 0, w, h);

    const cx: number = w / 2;
    const cy: number = h / 2;
    const radius: number = Math.min(w, h) * 0.39;
    const lineWidth: number = Math.max(14, radius * 0.34);

    if (!Number.isFinite(this.totalAmount) || this.items.length === 0 || this.totalAmount <= 0) {
      this.ctx.beginPath();
      this.ctx.arc(cx, cy, radius, 0, Math.PI * 2);
      this.ctx.strokeStyle = 'rgba(156, 163, 175, 0.25)';
      this.ctx.lineWidth = lineWidth;
      this.ctx.stroke();
      return;
    }

    const clampedProgress: number = Math.max(0.02, Math.min(1, progress));
    const totalAngle: number = Math.PI * 2 * clampedProgress;
    let positiveCount: number = 0;
    for (let i: number = 0; i < this.items.length; i++) {
      const val: number = this.items[i].totalAmount;
      if (Number.isFinite(val) && val > 0) {
        positiveCount++;
      }
    }
    const gapAngle: number = positiveCount > 1 ? 0.03 : 0;
    let startAngle: number = -Math.PI / 2;

    for (let i: number = 0; i < this.items.length; i++) {
      const seg: CategoryStatItem = this.items[i];
      if (!Number.isFinite(seg.totalAmount) || seg.totalAmount <= 0) {
        continue;
      }
      const rawSweep: number = (seg.totalAmount / this.totalAmount) * totalAngle;
      if (rawSweep <= 0.005) {
        startAngle += rawSweep;
        continue;
      }
      const gap: number = gapAngle * clampedProgress;
      const sweep: number = rawSweep > gap + 0.005 ? rawSweep - gap : rawSweep * 0.7;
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
        .width(156)
        .height(156)
        .onReady(() => {
          this.isCanvasReady = true;
          this.lastAreaW = this.ctx.width;
          this.lastAreaH = this.ctx.height;
          this.startSweepAnimation();
        })
        .onAreaChange((_oldArea: Area, newArea: Area) => {
          const nextW: number = typeof newArea.width === 'number' ? newArea.width :
            (typeof newArea.width === 'string' ? Number(newArea.width) : 0);
          const nextH: number = typeof newArea.height === 'number' ? newArea.height :
            (typeof newArea.height === 'string' ? Number(newArea.height) : 0);
          if (this.isCanvasReady && isFinite(nextW) && isFinite(nextH) && nextW > 0 && nextH > 0 &&
            (Math.abs(nextW - this.lastAreaW) > 1 || Math.abs(nextH - this.lastAreaH) > 1)) {
            this.lastAreaW = nextW;
            this.lastAreaH = nextH;
            this.clearTimers();
            this.drawDonut(1);
          }
        })

      Column({ space: 3 }) {
        Text(this.centerTitle)
          .fontSize(11)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
        Text(FormatUtils.formatCurrency(this.totalAmount, this.currencySymbol, this.hideAmount))
          .fontSize(14)
          .minFontSize(10)
          .maxFontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width(96)
      .alignItems(HorizontalAlign.Center)
    }
    .width(156)
    .height(156)
  }
}
