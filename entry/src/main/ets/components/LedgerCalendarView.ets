import { FormatUtils } from '../common/utils/FormatUtils';
import { CalendarDayCell } from '../model/RecurringModel';

const WEEKDAY_HEADERS: string[] = ['日', '一', '二', '三', '四', '五', '六'];

/**
 * 记账月历网格视图：按日展示收支概览，点击日期可联动筛选当日明细
 */
@Component
export struct LedgerCalendarView {
  @Prop cells: CalendarDayCell[] = [];
  @Prop selectedDateKey: string = '';
  @Prop hideAmount: boolean = false;
  onSelectDate: (dateKey: string) => void = () => {};

  private isSelected(cell: CalendarDayCell): boolean {
    return cell.dayOfMonth > 0 && this.selectedDateKey.length > 0 && cell.dateKey === this.selectedDateKey;
  }

  private getCellBgColor(cell: CalendarDayCell): ResourceColor {
    if (this.isSelected(cell)) {
      return $r('app.color.brand_primary');
    }
    if (cell.isToday) {
      return $r('app.color.brand_primary_soft');
    }
    return Color.Transparent;
  }

  private getDayTextColor(cell: CalendarDayCell): ResourceColor {
    if (this.isSelected(cell)) {
      return Color.White;
    }
    if (cell.isToday) {
      return $r('app.color.brand_primary');
    }
    return $r('app.color.text_primary');
  }

  build() {
    Column({ space: 8 }) {
      // 星期标题行
      Row() {
        ForEach(WEEKDAY_HEADERS, (label: string) => {
          Text(label)
            .width('14.28%')
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_tertiary'))
            .textAlign(TextAlign.Center)
        }, (label: string) => `wk_${label}`)
      }
      .width('100%')

      // 日期 7 列网格
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
        ForEach(this.cells, (cell: CalendarDayCell, idx: number) => {
          Column({ space: 1 }) {
            if (cell.dayOfMonth > 0) {
              Text(`${cell.dayOfMonth}`)
                .fontSize(13)
                .fontWeight(cell.isToday || this.isSelected(cell) ? FontWeight.Bold : FontWeight.Medium)
                .fontColor(this.getDayTextColor(cell))

              if (this.hideAmount) {
                if (cell.count > 0) {
                  Text('••')
                    .fontSize(9)
                    .fontColor(this.isSelected(cell) ? '#E6F6F1' : $r('app.color.brand_primary'))
                    .maxLines(1)
                }
              } else {
                if (cell.expense > 0) {
                  Text(`-${FormatUtils.formatCompact(cell.expense)}`)
                    .fontSize(9)
                    .fontColor(this.isSelected(cell) ? '#FFE4E6' : $r('app.color.expense_color'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Clip })
                }
                if (cell.income > 0) {
                  Text(`+${FormatUtils.formatCompact(cell.income)}`)
                    .fontSize(9)
                    .fontColor(this.isSelected(cell) ? '#D1FAE5' : $r('app.color.income_color'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Clip })
                }
              }
            }
          }
          .width('14.28%')
          .height(50)
          .padding({ top: 4, bottom: 4, left: 2, right: 2 })
          .borderRadius(10)
          .backgroundColor(this.getCellBgColor(cell))
          .justifyContent(FlexAlign.Start)
          .alignItems(HorizontalAlign.Center)
          .onClick(() => {
            if (cell.dayOfMonth > 0) {
              if (this.selectedDateKey === cell.dateKey) {
                this.onSelectDate('');
              } else {
                this.onSelectDate(cell.dateKey);
              }
            }
          })
        }, (cell: CalendarDayCell, idx: number) =>
          `cal_${idx}_${cell.dateKey}_${cell.expense}_${cell.income}_${cell.count}_${this.selectedDateKey === cell.dateKey}_${this.hideAmount}`
        )
      }
      .width('100%')

      if (this.selectedDateKey.length > 0) {
        Row() {
          Text(`已筛选 ${this.selectedDateKey} 的账单`)
            .fontSize(11)
            .fontColor($r('app.color.brand_primary'))
          Text('查看整月')
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.brand_primary'))
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .borderRadius(10)
            .backgroundColor($r('app.color.brand_primary_soft'))
            .onClick(() => this.onSelectDate(''))
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceBetween)
        .alignItems(VerticalAlign.Center)
        .padding({ top: 4 })
      }
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 12, bottom: 10 })
    .borderRadius(16)
    .backgroundColor($r('app.color.bg_card'))
  }
}
