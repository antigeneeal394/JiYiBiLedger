/**
 * 起止时间戳范围（左闭右开：[startMs, endMs)）
 */
export interface TimeRange {
  startMs: number;
  endMs: number;
}

const WEEKDAY_LABELS: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];

/**
 * 日期与账期计算工具（纯 ArkTS，无系统 Kit 依赖，支持独立单测）
 */
export class DateUtils {
  public static pad2(value: number): string {
    return value < 10 ? `0${value}` : `${value}`;
  }

  public static formatYearMonth(year: number, month: number): string {
    return `${year}-${DateUtils.pad2(month)}`;
  }

  public static formatYearMonthLabel(year: number, month: number): string {
    return `${year}年${month}月`;
  }

  public static formatDateKey(timestampMs: number): string {
    const d: Date = new Date(timestampMs);
    return `${d.getFullYear()}-${DateUtils.pad2(d.getMonth() + 1)}-${DateUtils.pad2(d.getDate())}`;
  }

  public static formatMonthDayWeekday(timestampMs: number): string {
    const d: Date = new Date(timestampMs);
    const todayKey: string = DateUtils.formatDateKey(Date.now());
    const targetKey: string = DateUtils.formatDateKey(timestampMs);
    const weekday: string = WEEKDAY_LABELS[d.getDay()];
    const baseLabel: string = `${d.getMonth() + 1}月${d.getDate()}日 ${weekday}`;
    if (targetKey === todayKey) {
      return `${baseLabel} · 今天`;
    }
    const yesterdayMs: number = Date.now() - 24 * 60 * 60 * 1000;
    if (targetKey === DateUtils.formatDateKey(yesterdayMs)) {
      return `${baseLabel} · 昨天`;
    }
    return baseLabel;
  }

  public static formatTimeHm(timestampMs: number): string {
    const d: Date = new Date(timestampMs);
    return `${DateUtils.pad2(d.getHours())}:${DateUtils.pad2(d.getMinutes())}`;
  }

  public static formatFullDateTime(timestampMs: number): string {
    const d: Date = new Date(timestampMs);
    return `${d.getFullYear()}-${DateUtils.pad2(d.getMonth() + 1)}-${DateUtils.pad2(d.getDate())} ` +
      `${DateUtils.pad2(d.getHours())}:${DateUtils.pad2(d.getMinutes())}`;
  }

  public static formatShortDate(timestampMs: number): string {
    const d: Date = new Date(timestampMs);
    return `${d.getFullYear()}/${DateUtils.pad2(d.getMonth() + 1)}/${DateUtils.pad2(d.getDate())}`;
  }

  public static getMonthRange(year: number, month: number): TimeRange {
    const start: Date = new Date(year, month - 1, 1, 0, 0, 0, 0);
    const end: Date = new Date(year, month, 1, 0, 0, 0, 0);
    const range: TimeRange = {
      startMs: start.getTime(),
      endMs: end.getTime()
    };
    return range;
  }

  public static getYearRange(year: number): TimeRange {
    const start: Date = new Date(year, 0, 1, 0, 0, 0, 0);
    const end: Date = new Date(year + 1, 0, 1, 0, 0, 0, 0);
    const range: TimeRange = {
      startMs: start.getTime(),
      endMs: end.getTime()
    };
    return range;
  }

  public static getDaysInMonth(year: number, month: number): number {
    return new Date(year, month, 0).getDate();
  }

  /**
   * 获取指定月份还剩余的天数（含当天）；历史月份返回 0，未来月份返回整月天数
   */
  public static getRemainingDaysInMonth(year: number, month: number, nowMs: number = Date.now()): number {
    const now: Date = new Date(nowMs);
    const curYear: number = now.getFullYear();
    const curMonth: number = now.getMonth() + 1;
    const totalDays: number = DateUtils.getDaysInMonth(year, month);
    if (year < curYear || (year === curYear && month < curMonth)) {
      return 0;
    }
    if (year > curYear || (year === curYear && month > curMonth)) {
      return totalDays;
    }
    return Math.max(1, totalDays - now.getDate() + 1);
  }

  /**
   * 将用户新选中的日期与原有时间（时/分）合并
   */
  public static combineDateWithTime(selectedDate: Date, referenceMs: number): number {
    const ref: Date = new Date(referenceMs);
    const combined: Date = new Date(
      selectedDate.getFullYear(),
      selectedDate.getMonth(),
      selectedDate.getDate(),
      ref.getHours(),
      ref.getMinutes(),
      0,
      0
    );
    return combined.getTime();
  }
}
