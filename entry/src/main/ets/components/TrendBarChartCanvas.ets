import { AppConstants } from '../common/constants/AppConstants';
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
  @StorageProp(AppConstants.KEY_THEME_IS_DARK) @Watch('scheduleAnimatedRedraw') isDark: boolean = false;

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
    if (this.coalesceTimer >= 0) {
      clearTimeout(this.coalesceTimer);
    }
    this.coalesceTimer = setTimeout(() => {
      this.coalesceTimer = -1;
      if (this.isCanvasReady) {
        this.startGrowAnimation();
      }
    }, 16);
  }

  private startGrowAnimation(): void {
    if (this.coalesceTimer >= 0) {
      clearTimeout(this.coalesceTimer);
      this.coalesceTimer = -1;
    }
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
      if (!this.isCanvasReady) {
        clearInterval(this.animTimer);
        this.animTimer = -1;
        return;
      }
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

    let maxVal: number = 0;
    for (let i: number = 0; i < this.points.length; i++) {
      const amt: number = this.points[i].amount;
      if (Number.isFinite(amt) && amt > maxVal) {
        maxVal = amt;
      }
    }
    const axisMax: number = maxVal > 0 ? maxVal * 1.15 : 100;
    const gridSteps: number = 3;

    this.ctx.font = '10vp sans-serif';
    let maxTickWidth: number = 28;
    for (let s: number = 0; s <= gridSteps; s++) {
      const tickVal: number = axisMax * (s / gridSteps);
      const tickText: string = this.hideAmount ? '--' : FormatUtils.formatCompact(tickVal);
      const measured: number = this.ctx.measureText(tickText).width;
      if (Number.isFinite(measured) && measured > maxTickWidth) {
        maxTickWidth = measured;
      }
    }

    const padLeft: number = Math.max(34, Math.min(60, Math.ceil(maxTickWidth) + 10));
    const padRight: number = 12;
    const padTop: number = 22;
    const padBottom: number = 24;
    const chartW: number = w - padLeft - padRight;
    const chartH: number = h - padTop - padBottom;
    if (chartW <= 0 || chartH <= 0) {
      return;
    }

    const axisTextColor: string = this.isDark ? '#94A3B8' : '#64748B';
    const gridStrokeColor: string = this.isDark ? 'rgba(148, 163, 184, 0.22)' : 'rgba(100, 116, 139, 0.20)';

    // 水平参考线与 Y 轴刻度
    this.ctx.strokeStyle = gridStrokeColor;
    this.ctx.lineWidth = 0.8;
    this.ctx.fillStyle = axisTextColor;
    this.ctx.textAlign = 'right';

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
    const barW: number = Math.max(2, Math.min(18, slotW * 0.56, slotW * 0.85));
    const labelStep: number = count > 20 ? 5 : (count > 12 ? 3 : 1);
    const clampedProgress: number = Math.max(0.02, Math.min(1, progress));

    for (let i: number = 0; i < count; i++) {
      const pt: TrendPoint = this.points[i];
      const amt: number = (Number.isFinite(pt.amount) && pt.amount > 0) ? pt.amount : 0;
      const cx: number = padLeft + slotW * i + slotW / 2;
      const fullBarH: number = amt > 0 ? Math.max(3, (amt / axisMax) * chartH) : 0;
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
          const peakText: string = FormatUtils.formatCompact(amt);
          this.ctx.font = '10vp sans-serif';
          const halfW: number = Math.min(chartW / 2, (this.ctx.measureText(peakText).width || 24) / 2);
          const peakX: number = Math.max(padLeft + halfW, Math.min(w - padRight - halfW, cx));
          this.ctx.fillStyle = this.highlightColor;
          this.ctx.textAlign = 'center';
          this.ctx.fillText(peakText, peakX, Math.max(12, by - 5));
        }
      }

      const isCloseToLast: boolean = labelStep > 1 && i !== count - 1 && (count - 1 - i) < Math.ceil(labelStep * 0.6);
      if (i === 0 || i === count - 1 || (i % labelStep === 0 && !isCloseToLast)) {
        this.ctx.fillStyle = axisTextColor;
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
        this.lastAreaW = this.ctx.width;
        this.lastAreaH = this.ctx.height;
        this.startGrowAnimation();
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
          this.drawBars(1);
        }
      })
  }
}
