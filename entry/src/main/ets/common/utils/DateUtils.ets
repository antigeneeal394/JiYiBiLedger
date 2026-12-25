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
    if (!Number.isFinite(value) || value < 0) {
      return '00';
    }
    const n: number = Math.floor(value);
    return n < 10 ? `0${n}` : `${n}`;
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
    const now: Date = new Date();
    const todayKey: string = DateUtils.formatDateKey(now.getTime());
    const targetKey: string = DateUtils.formatDateKey(timestampMs);
    const weekday: string = WEEKDAY_LABELS[d.getDay()];
    const baseLabel: string = `${d.getMonth() + 1}月${d.getDate()}日 ${weekday}`;
    if (targetKey === todayKey) {
      return `${baseLabel} · 今天`;
    }
    const yesterday: Date = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1);
    if (targetKey === DateUtils.formatDateKey(yesterday.getTime())) {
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
   * 计算周期规则的首次或下一次执行时间戳（固定在当日 09:00）
   */
  public static computeNextRecurringRun(
    frequency: RecurringFrequency,
    dayOfPeriod: number,
    afterMs: number,
    includeTodayIfMatch: boolean = false
  ): number {
    const base: Date = new Date(afterMs);
    const intDay: number = Number.isFinite(dayOfPeriod) ? Math.floor(dayOfPeriod) : 1;
    if (frequency === RecurringFrequency.DAILY) {
      let target: Date = new Date(
        base.getFullYear(),
        base.getMonth(),
        base.getDate() + (includeTodayIfMatch ? 0 : 1),
        9,
        0,
        0,
        0
      );
      if (target.getTime() <= afterMs && !includeTodayIfMatch) {
        target = new Date(target.getFullYear(), target.getMonth(), target.getDate() + 1, 9, 0, 0, 0);
      }
      return target.getTime();
    }

    if (frequency === RecurringFrequency.WEEKLY) {
      const desiredDow: number = Math.max(0, Math.min(6, intDay));
      const curDow: number = base.getDay();
      let diffDays: number = (desiredDow - curDow + 7) % 7;
      if (diffDays === 0 && !includeTodayIfMatch) {
        diffDays = 7;
      }
      let target: Date = new Date(
        base.getFullYear(),
        base.getMonth(),
        base.getDate() + diffDays,
        9,
        0,
        0,
        0
      );
      if (!includeTodayIfMatch && target.getTime() <= afterMs) {
        target = new Date(target.getFullYear(), target.getMonth(), target.getDate() + 7, 9, 0, 0, 0);
      }
      return target.getTime();
    }

    // MONTHLY: dayOfPeriod 1..28
    const safeDay: number = Math.max(1, Math.min(28, intDay));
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
   * 宽松解析 CSV 中常见日期时间格式（支持 YYYY-MM-DD HH:mm:ss / YYYY/MM/DD HH:mm / ISO T 分隔 / YYYY-MM-DD）
   */
  public static parseFlexibleDateTime(raw: string): number {
    const trimmed: string = raw.trim().replace(/\//g, '-');
    if (trimmed.length === 0) {
      return 0;
    }
    const parts: string[] = trimmed.split(/[T\s]+/);
    const dateParts: string[] = parts[0].split('-');
    if (dateParts.length !== 3) {
      return 0;
    }
    if (!/^\d{4}$/.test(dateParts[0]) || !/^\d{1,2}$/.test(dateParts[1]) || !/^\d{1,2}$/.test(dateParts[2])) {
      return 0;
    }
    const year: number = Number(dateParts[0]);
    const month: number = Number(dateParts[1]);
    const day: number = Number(dateParts[2]);
    if (!Number.isInteger(year) || !Number.isInteger(month) || !Number.isInteger(day)) {
      return 0;
    }
    if (year < 2000 || year > 2100 || month < 1 || month > 12 || day < 1 || day > 31) {
      return 0;
    }

    let hour: number = 12;
    let minute: number = 0;
    let second: number = 0;
    let tzOffsetMinutes: number | null = null;
    if (parts.length > 1 && parts[1].length > 0) {
      let timeToken: string = parts[1];
      if (/Z$/i.test(timeToken)) {
        tzOffsetMinutes = 0;
        timeToken = timeToken.slice(0, timeToken.length - 1);
      } else {
        const tzMatch: RegExpMatchArray | null = timeToken.match(/([+-])(\d{2}):?(\d{2})$/);
        if (tzMatch !== null) {
          const sign: number = tzMatch[1] === '-' ? -1 : 1;
          const offH: number = Number(tzMatch[2]);
          const offM: number = Number(tzMatch[3]);
          if (offH > 23 || offM > 59) {
            return 0;
          }
          tzOffsetMinutes = sign * (offH * 60 + offM);
          timeToken = timeToken.slice(0, timeToken.length - tzMatch[0].length);
        }
      }
      const cleanTime: string = timeToken.split('.')[0];
      const timeParts: string[] = cleanTime.split(':');
      if (timeParts.length < 2 || timeParts.length > 3) {
        return 0;
      }
      if (!/^\d{1,2}$/.test(timeParts[0]) || !/^\d{1,2}$/.test(timeParts[1])) {
        return 0;
      }
      if (timeParts.length === 3 && !/^\d{1,2}$/.test(timeParts[2])) {
        return 0;
      }
      const h: number = Number(timeParts[0]);
      const m: number = Number(timeParts[1]);
      const s: number = timeParts.length === 3 ? Number(timeParts[2]) : 0;
      if (!Number.isInteger(h) || h < 0 || h > 23 ||
        !Number.isInteger(m) || m < 0 || m > 59 ||
        !Number.isInteger(s) || s < 0 || s > 59) {
        return 0;
      }
      hour = h;
      minute = m;
      second = s;
    }
    if (tzOffsetMinutes !== null) {
      const utcCheck: Date = new Date(Date.UTC(year, month - 1, day, hour, minute, second, 0));
      if (
        utcCheck.getUTCFullYear() !== year ||
        utcCheck.getUTCMonth() !== month - 1 ||
        utcCheck.getUTCDate() !== day
      ) {
        return 0;
      }
      return utcCheck.getTime() - tzOffsetMinutes * 60 * 1000;
    }
    const parsed: Date = new Date(year, month - 1, day, hour, minute, second, 0);
    if (
      parsed.getFullYear() !== year ||
      parsed.getMonth() !== month - 1 ||
      parsed.getDate() !== day
    ) {
      return 0;
    }
    return parsed.getTime();
  }
}
