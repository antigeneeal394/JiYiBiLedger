import { CalendarDayCell, RecurringFrequency } from '../../model/RecurringModel';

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

  /**
   * 保留原有日期，更新时/分
   */
  public static combineTimeWithDate(referenceMs: number, hour: number, minute: number): number {
    const ref: Date = new Date(referenceMs);
    const combined: Date = new Date(
      ref.getFullYear(),
      ref.getMonth(),
      ref.getDate(),
      hour,
      minute,
      0,
      0
    );
    return combined.getTime();
  }

  /**
   * 计算周期规则的首次或下一次执行时间戳（固定在当日 09:00）
   */
  public static computeNextRecurringRun(
    frequency: RecurringFrequency,
    dayOfPeriod: number,
    afterMs: number,
    includeTodayIfMatch: boolean = false
  ): number {
    const base: Date = new Date(afterMs);
    if (frequency === RecurringFrequency.DAILY) {
      const target: Date = new Date(
        base.getFullYear(),
        base.getMonth(),
        base.getDate() + (includeTodayIfMatch ? 0 : 1),
        9,
        0,
        0,
        0
      );
      return target.getTime();
    }

    if (frequency === RecurringFrequency.WEEKLY) {
      const desiredDow: number = Math.max(0, Math.min(6, dayOfPeriod));
      const curDow: number = base.getDay();
      let diffDays: number = (desiredDow - curDow + 7) % 7;
      if (diffDays === 0 && !includeTodayIfMatch) {
        diffDays = 7;
      }
      const target: Date = new Date(
        base.getFullYear(),
        base.getMonth(),
        base.getDate() + diffDays,
        9,
        0,
        0,
        0
      );
      return target.getTime();
    }

    // MONTHLY: dayOfPeriod 1..28
    const safeDay: number = Math.max(1, Math.min(28, dayOfPeriod));
    let year: number = base.getFullYear();
    let monthIdx: number = base.getMonth();
    const candidate: Date = new Date(year, monthIdx, safeDay, 9, 0, 0, 0);
    const isPast: boolean = includeTodayIfMatch
      ? candidate.getTime() < new Date(year, monthIdx, base.getDate(), 0, 0, 0, 0).getTime()
      : candidate.getTime() <= afterMs;
    if (isPast) {
      monthIdx += 1;
      if (monthIdx > 11) {
        monthIdx = 0;
        year += 1;
      }
    }
    return new Date(year, monthIdx, safeDay, 9, 0, 0, 0).getTime();
  }

  /**
   * 生成指定月份的 7 列日历网格（周日为首列，前后空位用 dayOfMonth=0 填充）
   */
  public static buildMonthCalendarCells(
    year: number,
    month: number,
    expenseByDay: Map<string, number>,
    incomeByDay: Map<string, number>,
    countByDay: Map<string, number>,
    todayKey: string = DateUtils.formatDateKey(Date.now())
  ): CalendarDayCell[] {
    const firstWeekday: number = new Date(year, month - 1, 1).getDay();
    const totalDays: number = DateUtils.getDaysInMonth(year, month);
    const cells: CalendarDayCell[] = [];

    for (let i: number = 0; i < firstWeekday; i++) {
      cells.push(new CalendarDayCell());
    }

    for (let day: number = 1; day <= totalDays; day++) {
      const cell: CalendarDayCell = new CalendarDayCell();
      const key: string = `${year}-${DateUtils.pad2(month)}-${DateUtils.pad2(day)}`;
      cell.dateKey = key;
      cell.dayOfMonth = day;
      cell.expense = expenseByDay.get(key) ?? 0;
      cell.income = incomeByDay.get(key) ?? 0;
      cell.count = countByDay.get(key) ?? 0;
      cell.isToday = key === todayKey;
      cells.push(cell);
    }

    while (cells.length % 7 !== 0) {
      cells.push(new CalendarDayCell());
    }
    return cells;
  }

  /**
   * 宽松解析 CSV 中常见日期时间格式（YYYY-MM-DD HH:mm:ss / YYYY/MM/DD HH:mm / YYYY-MM-DD）
   */
  public static parseFlexibleDateTime(raw: string): number {
    const trimmed: string = raw.trim().replace(/\//g, '-');
    if (trimmed.length === 0) {
      return 0;
    }
    const parts: string[] = trimmed.split(/\s+/);
    const dateParts: string[] = parts[0].split('-');
    if (dateParts.length < 3) {
      return 0;
    }
    const year: number = Number(dateParts[0]);
    const month: number = Number(dateParts[1]);
    const day: number = Number(dateParts[2]);
    if (!Number.isFinite(year) || !Number.isFinite(month) || !Number.isFinite(day)) {
      return 0;
    }
    if (year < 2000 || year > 2100 || month < 1 || month > 12 || day < 1 || day > 31) {
      return 0;
    }

    let hour: number = 12;
    let minute: number = 0;
    let second: number = 0;
    if (parts.length > 1) {
      const timeParts: string[] = parts[1].split(':');
      if (timeParts.length >= 2) {
        const h: number = Number(timeParts[0]);
        const m: number = Number(timeParts[1]);
        const s: number = timeParts.length >= 3 ? Number(timeParts[2]) : 0;
        if (Number.isFinite(h) && h >= 0 && h <= 23) {
          hour = h;
        }
        if (Number.isFinite(m) && m >= 0 && m <= 59) {
          minute = m;
        }
        if (Number.isFinite(s) && s >= 0 && s <= 59) {
          second = s;
        }
      }
    }
    return new Date(year, month - 1, day, hour, minute, second, 0).getTime();
  }
}
