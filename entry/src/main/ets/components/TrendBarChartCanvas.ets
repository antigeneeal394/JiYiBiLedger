import { FormatUtils } from '../common/utils/FormatUtils';
import { TrendPoint } from '../model/StatisticsModel';

const BAR_ANIM_DURATION_MS: number = 220;
const BAR_FRAME_MS: number = 16;

/**
 * 收支趋势柱状图组件（基于 ArkUI Canvas 2D 原生绘制，合并重绘并带 220ms 柱状生长动画）
 */
@Component
export struct TrendBarChartCanvas {
  @Prop @Watch('scheduleAnimatedRedraw') points: TrendPoint[] = [];
  @Prop @Watch('scheduleAnimatedRedraw') barColor: string = '#12B896';
  @Prop @Watch('scheduleAnimatedRedraw') highlightColor: string = '#F25C69';
  @Prop @Watch('scheduleAnimatedRedraw') hideAmount: boolean = false;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private isCanvasReady: boolean = false;
  private coalesceTimer: number = -1;
  private animTimer: number = -1;

  aboutToDisappear(): void {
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
    if (this.coalesceTimer >= 0) {
      clearTimeout(this.coalesceTimer);
    }
    this.coalesceTimer = setTimeout(() => {
      this.coalesceTimer = -1;
      this.startGrowAnimation();
    }, 16);
  }

  private startGrowAnimation(): void {
    if (this.animTimer >= 0) {
      clearInterval(this.animTimer);
      this.animTimer = -1;
    }
    if (this.points.length === 0) {
      this.drawBars(1);
      return;
    }
    const startTime: number = Date.now();
    this.drawBars(0.1);
    this.animTimer = setInterval(() => {
      const elapsed: number = Date.now() - startTime;
      const linear: number = Math.min(1, elapsed / BAR_ANIM_DURATION_MS);
      const eased: number = 1 - Math.pow(1 - linear, 3);
      this.drawBars(eased);
      if (linear >= 1) {
        clearInterval(this.animTimer);
        this.animTimer = -1;
      }
    }, BAR_FRAME_MS);
  }

  private drawBars(progress: number): void {
    const w: number = this.ctx.width;
    const h: number = this.ctx.height;
    if (w <= 0 || h <= 0) {
      return;
    }

    this.ctx.clearRect(0, 0, w, h);

    const padLeft: number = 36;
    const padRight: number = 12;
    const padTop: number = 22;
    const padBottom: number = 24;
    const chartW: number = w - padLeft - padRight;
    const chartH: number = h - padTop - padBottom;
    if (chartW <= 0 || chartH <= 0) {
      return;
    }

    let maxVal: number = 0;
    for (let i: number = 0; i < this.points.length; i++) {
      if (this.points[i].amount > maxVal) {
        maxVal = this.points[i].amount;
      }
    }
    const axisMax: number = maxVal > 0 ? maxVal * 1.15 : 100;

    // 水平参考线与 Y 轴刻度
    this.ctx.strokeStyle = 'rgba(156, 163, 175, 0.28)';
    this.ctx.lineWidth = 0.8;
    this.ctx.fillStyle = '#9CA3AF';
    this.ctx.font = '10vp sans-serif';
    this.ctx.textAlign = 'right';

    const gridSteps: number = 3;
    for (let s: number = 0; s <= gridSteps; s++) {
      const ratio: number = s / gridSteps;
      const y: number = padTop + chartH - chartH * ratio;
      this.ctx.beginPath();
      this.ctx.moveTo(padLeft, y);
      this.ctx.lineTo(w - padRight, y);
      this.ctx.stroke();

      const tickVal: number = axisMax * ratio;
      const tickText: string = this.hideAmount ? '--' : FormatUtils.formatCompact(tickVal);
      this.ctx.fillText(tickText, padLeft - 6, y + 3);
    }

    const count: number = this.points.length;
    if (count === 0) {
      return;
    }

    const slotW: number = chartW / count;
    const barW: number = Math.max(4, Math.min(18, slotW * 0.56));
    const labelStep: number = count > 20 ? 5 : (count > 12 ? 3 : 1);
    const clampedProgress: number = Math.max(0.02, Math.min(1, progress));

    for (let i: number = 0; i < count; i++) {
      const pt: TrendPoint = this.points[i];
      const cx: number = padLeft + slotW * i + slotW / 2;
      const fullBarH: number = pt.amount > 0 ? Math.max(3, (pt.amount / axisMax) * chartH) : 0;
      const barH: number = fullBarH * clampedProgress;
      const bx: number = cx - barW / 2;
      const by: number = padTop + chartH - barH;

      if (barH > 0) {
        this.ctx.fillStyle = pt.isHighlight ? this.highlightColor : this.barColor;
        const r: number = Math.min(4, barW / 2, barH / 2);
        this.ctx.beginPath();
        this.ctx.moveTo(bx, padTop + chartH);
        this.ctx.lineTo(bx, by + r);
        this.ctx.arcTo(bx, by, bx + r, by, r);
        this.ctx.lineTo(bx + barW - r, by);
        this.ctx.arcTo(bx + barW, by, bx + barW, by + r, r);
        this.ctx.lineTo(bx + barW, padTop + chartH);
        this.ctx.closePath();
        this.ctx.fill();

        if (pt.isHighlight && !this.hideAmount && clampedProgress > 0.7) {
          this.ctx.fillStyle = this.highlightColor;
          this.ctx.font = '10vp sans-serif';
          this.ctx.textAlign = 'center';
          this.ctx.fillText(FormatUtils.formatCompact(pt.amount), cx, Math.max(12, by - 5));
        }
      }

      if (i === 0 || i === count - 1 || i % labelStep === 0) {
        this.ctx.fillStyle = '#9CA3AF';
        this.ctx.font = '10vp sans-serif';
        this.ctx.textAlign = 'center';
        this.ctx.fillText(pt.label, cx, h - 6);
      }
    }
  }

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height(176)
      .onReady(() => {
        this.isCanvasReady = true;
        this.startGrowAnimation();
      })
  }
}
