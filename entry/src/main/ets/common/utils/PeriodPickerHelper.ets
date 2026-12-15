import { UIContext } from '@kit.ArkUI';

const MIN_PICKER_YEAR: number = 2020;
const MAX_PICKER_YEAR: number = 2035;

/**
 * 账期年月 / 年份滚轮选择器（基于系统原生 TextPickerDialog，支持直达任意年月）
 */
export class PeriodPickerHelper {
  private static buildYearLabels(): string[] {
    const years: string[] = [];
    for (let y: number = MIN_PICKER_YEAR; y <= MAX_PICKER_YEAR; y++) {
      years.push(`${y}年`);
    }
    return years;
  }

  private static buildMonthLabels(): string[] {
    const months: string[] = [];
    for (let m: number = 1; m <= 12; m++) {
      months.push(`${m}月`);
    }
    return months;
  }

  public static showYearMonthPicker(
    uiContext: UIContext,
    currentYear: number,
    currentMonth: number,
    onAccept: (year: number, month: number) => void
  ): void {
    const years: string[] = PeriodPickerHelper.buildYearLabels();
    const months: string[] = PeriodPickerHelper.buildMonthLabels();
    const yearIdx: number = Math.max(0, Math.min(years.length - 1, currentYear - MIN_PICKER_YEAR));
    const monthIdx: number = Math.max(0, Math.min(11, currentMonth - 1));

    uiContext.showTextPickerDialog({
      range: [years, months],
      selected: [yearIdx, monthIdx],
      canLoop: false,
      onAccept: (result: TextPickerResult) => {
        if (Array.isArray(result.index) && result.index.length >= 2) {
          const pickedYear: number = MIN_PICKER_YEAR + result.index[0];
          const pickedMonth: number = result.index[1] + 1;
          onAccept(pickedYear, pickedMonth);
        }
      }
    });
  }

  public static showYearPicker(
    uiContext: UIContext,
    currentYear: number,
    onAccept: (year: number) => void
  ): void {
    const years: string[] = PeriodPickerHelper.buildYearLabels();
    const yearIdx: number = Math.max(0, Math.min(years.length - 1, currentYear - MIN_PICKER_YEAR));

    uiContext.showTextPickerDialog({
      range: years,
      selected: yearIdx,
      canLoop: false,
      onAccept: (result: TextPickerResult) => {
        const idx: number = Array.isArray(result.index) ? result.index[0] : result.index;
        if (idx >= 0 && idx < years.length) {
          onAccept(MIN_PICKER_YEAR + idx);
        }
      }
    });
  }
}
