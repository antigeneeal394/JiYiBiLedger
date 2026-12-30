import { AppConstants } from '../common/constants/AppConstants';
import { FormatUtils } from '../common/utils/FormatUtils';
import { ComparisonBarPoint } from '../model/StatisticsModel';

const CMP_ANIM_MS: number = 220;
const CMP_FRAME_MS: number = 16;

/**
 * 双柱对比柱状图组件（ArkUI Canvas 2D 原生绘制，支持年度 12 月对比 / 月度 6 旬段对比，带 220ms 缓动生长动效）
 */
@Component
export struct ComparisonBarChartCanvas {
  @Prop @Watch('scheduleRedraw') points: ComparisonBarPoint[] = [];
  @Prop @Watch('scheduleRedraw') currentColor: string = '#F25C69';
  @Prop @Watch('scheduleRedraw') compareColor: string = '#94A3B8';
  @Prop @Watch('scheduleRedraw') hideAmount: boolean = false;
  @StorageProp(AppConstants.KEY_THEME_IS_DARK) @Watch('scheduleRedraw') isDark: boolean = false;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private isReady: boolean = false;
  private lastAreaW: number = 0;
  private lastAreaH: number = 0;
  private coalesceTimer: number = -1;
  private animTimer: number = -1;

  aboutToDisappear(): void {
    this.isReady = false;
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

  scheduleRedraw(): void {
    if (!this.isReady) {
      return;
    }
    if (this.coalesceTimer >= 0) {
      clearTimeout(this.coalesceTimer);
    }
    this.coalesceTimer = setTimeout(() => {
      this.coalesceTimer = -1;
      if (this.isReady) {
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
      this.drawGroupedBars(1);
      return;
    }
    const startMs: number = Date.now();
    this.drawGroupedBars(0.1);
    this.animTimer = setInterval(() => {
      if (!this.isReady) {
        clearInterval(this.animTimer);
        this.animTimer = -1;
        return;
      }
      const elapsed: number = Date.now() - startMs;
      const linear: number = Math.min(1, elapsed / CMP_ANIM_MS);
      const eased: number = 1 - Math.pow(1 - linear, 3);
      this.drawGroupedBars(eased);
      if (linear >= 1) {
        clearInterval(this.animTimer);
        this.animTimer = -1;
      }
    }, CMP_FRAME_MS);
  }

  private drawRoundedBar(x: number, y: number, w: number, h: number, baseY: number, fillColor: string): void {
    if (h <= 0.5 || w <= 0.5) {
      return;
    }
    this.ctx.fillStyle = fillColor;
    const r: number = Math.min(3.5, w / 2, h / 2);
    this.ctx.beginPath();
    this.ctx.moveTo(x, baseY);
    this.ctx.lineTo(x, y + r);
    this.ctx.arcTo(x, y, x + r, y, r);
    this.ctx.lineTo(x + w - r, y);
    this.ctx.arcTo(x + w, y, x + w, y + r, r);
    this.ctx.lineTo(x + w, baseY);
    this.ctx.closePath();
    this.ctx.fill();
  }

  private drawGroupedBars(progress: number): void {
    const w: number = this.ctx.width;
    const h: number = this.ctx.height;
    if (w <= 0 || h <= 0) {
      return;
    }
    this.ctx.clearRect(0, 0, w, h);

    let maxVal: number = 0;
    for (let i: number = 0; i < this.points.length; i++) {
      const curAmt: number = this.points[i].currentAmount;
      const cmpAmt: number = this.points[i].compareAmount;
      if (Number.isFinite(curAmt) && curAmt > maxVal) {
        maxVal = curAmt;
      }
      if (Number.isFinite(cmpAmt) && cmpAmt > maxVal) {
        maxVal = cmpAmt;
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

    const padLeft: number = Math.max(36, Math.min(60, Math.ceil(maxTickWidth) + 10));
    const padRight: number = 10;
    const padTop: number = 16;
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
    const pairGap: number = count > 8 ? 2 : 4;
    const maxPairW: number = Math.max(4, slotW * 0.85 - pairGap);
    const barW: number = Math.max(2, Math.min(14, (slotW * 0.68 - pairGap) / 2, maxPairW / 2));
    const baseY: number = padTop + chartH;
    const clamped: number = Math.max(0.02, Math.min(1, progress));
    const labelStep: number = count > 8 ? 2 : 1;

    for (let i: number = 0; i < count; i++) {
      const pt: ComparisonBarPoint = this.points[i];
      const cx: number = padLeft + slotW * i + slotW / 2;
      const curAmt: number = (Number.isFinite(pt.currentAmount) && pt.currentAmount > 0) ? pt.currentAmount : 0;
      const cmpAmt: number = (Number.isFinite(pt.compareAmount) && pt.compareAmount > 0) ? pt.compareAmount : 0;

      const curH: number = curAmt > 0 ? Math.max(3, (curAmt / axisMax) * chartH) * clamped : 0;
      const cmpH: number = cmpAmt > 0 ? Math.max(3, (cmpAmt / axisMax) * chartH) * clamped : 0;

      const curX: number = cx - pairGap / 2 - barW;
      const cmpX: number = cx + pairGap / 2;

      this.drawRoundedBar(curX, baseY - curH, barW, curH, baseY, this.currentColor);
      this.drawRoundedBar(cmpX, baseY - cmpH, barW, cmpH, baseY, this.compareColor);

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
      .height(184)
      .onReady(() => {
        this.isReady = true;
        this.lastAreaW = this.ctx.width;
        this.lastAreaH = this.ctx.height;
        this.startGrowAnimation();
      })
      .onAreaChange((_oldArea: Area, newArea: Area) => {
        const nextW: number = typeof newArea.width === 'number' ? newArea.width :
          (typeof newArea.width === 'string' ? Number(newArea.width) : 0);
        const nextH: number = typeof newArea.height === 'number' ? newArea.height :
          (typeof newArea.height === 'string' ? Number(newArea.height) : 0);
        if (this.isReady && isFinite(nextW) && isFinite(nextH) && nextW > 0 && nextH > 0 &&
          (Math.abs(nextW - this.lastAreaW) > 1 || Math.abs(nextH - this.lastAreaH) > 1)) {
          this.lastAreaW = nextW;
          this.lastAreaH = nextH;
          this.clearTimers();
          this.drawGroupedBars(1);
        }
      })
  }
}
