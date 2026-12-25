import { AppConstants } from '../common/constants/AppConstants';
import { FormatUtils } from '../common/utils/FormatUtils';
import { CalendarDayCell } from '../model/RecurringModel';

const WEEKDAY_HEADERS: string[] = ['日', '一', '二', '三', '四', '五', '六'];

/**
 * 记账月历网格视图：采用确定性按周行布局（杜绝 Flex 换行高度误算与重叠遮挡），按日展示收支概览并支持点击筛选当日明细
 */
@Component
export struct LedgerCalendarView {
  @Prop cells: CalendarDayCell[] = [];
  @Prop selectedDateKey: string = '';
  @Prop hideAmount: boolean = false;
  onSelectDate: (dateKey: string) => void = () => {};

  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';

  private isSelected(cell: CalendarDayCell): boolean {
    return cell.dayOfMonth > 0 && this.selectedDateKey.length > 0 && cell.dateKey === this.selectedDateKey;
  }

  private getCellBgColor(cell: CalendarDayCell): ResourceColor {
    if (this.isSelected(cell)) {
      return this.themePrimary;
    }
    if (cell.isToday) {
      return this.themePrimarySoft;
    }
    return Color.Transparent;
  }

  private getDayTextColor(cell: CalendarDayCell): ResourceColor {
    if (this.isSelected(cell)) {
      return Color.White;
    }
    if (cell.isToday) {
      return this.themePrimary;
    }
    return $r('app.color.text_primary');
  }

  private getWeekRowIndices(): number[] {
    const rowCount: number = Math.ceil(this.cells.length / 7);
    const rows: number[] = [];
    for (let r: number = 0; r < rowCount; r++) {
      rows.push(r);
    }
    return rows;
  }

  private getRowCells(rowIdx: number): CalendarDayCell[] {
    const row: CalendarDayCell[] = [];
    const start: number = rowIdx * 7;
    for (let col: number = 0; col < 7; col++) {
      const idx: number = start + col;
      if (idx < this.cells.length) {
        row.push(this.cells[idx]);
      } else {
        row.push(new CalendarDayCell());
      }
    }
    return row;
  }

  private getRowKey(rowIdx: number): string {
    const start: number = rowIdx * 7;
    let sig: string = `r${rowIdx}_${this.selectedDateKey}_${this.hideAmount}_${this.themePrimary}`;
    for (let col: number = 0; col < 7; col++) {
      const idx: number = start + col;
      if (idx < this.cells.length) {
        const c: CalendarDayCell = this.cells[idx];
        sig += `|${c.dateKey}:${c.dayOfMonth}:${c.isToday}:${c.expense}:${c.income}:${c.count}`;
      }
    }
    return sig;
  }

  build() {
    Column({ space: 6 }) {
      // 星期标题行
      Row() {
        ForEach(WEEKDAY_HEADERS, (label: string) => {
          Text(label)
            .layoutWeight(1)
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_tertiary'))
            .textAlign(TextAlign.Center)
        }, (label: string) => `wk_${label}`)
      }
      .width('100%')

      // 日期 7 列确定性周行网格（按周分 Row，避免 Flex Wrap 溢出与遮挡下方明细）
      Column({ space: 2 }) {
        ForEach(this.getWeekRowIndices(), (rowIdx: number) => {
          Row() {
            ForEach(this.getRowCells(rowIdx), (cell: CalendarDayCell, colIdx: number) => {
              Column({ space: 1 }) {
                if (cell.dayOfMonth > 0) {
                  Text(`${cell.dayOfMonth}`)
                    .fontSize(12.5)
                    .fontWeight(cell.isToday || this.isSelected(cell) ? FontWeight.Bold : FontWeight.Medium)
                    .fontColor(this.getDayTextColor(cell))

                  if (this.hideAmount) {
                    if (cell.count > 0) {
                      Text('••')
                        .fontSize(9)
                        .fontColor(this.isSelected(cell) ? '#CCFFFFFF' : this.themePrimary)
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
              .layoutWeight(1)
              .height(48)
              .padding({ top: 3, bottom: 2, left: 2, right: 2 })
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
            }, (cell: CalendarDayCell, colIdx: number) =>
              `cal_${rowIdx}_${colIdx}_${cell.dateKey}_${cell.dayOfMonth}_${cell.isToday}_${cell.expense}_${cell.income}_${cell.count}_${this.selectedDateKey === cell.dateKey}_${this.hideAmount}_${this.themePrimary}`
            )
          }
          .width('100%')
        }, (rowIdx: number) => this.getRowKey(rowIdx))
      }
      .width('100%')

      if (this.selectedDateKey.length > 0) {
        Row() {
          Text(`已筛选 ${this.selectedDateKey} 的账单`)
            .fontSize(11)
            .fontColor(this.themePrimary)
          Text('查看整月')
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.themePrimary)
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .borderRadius(10)
            .backgroundColor(this.themePrimarySoft)
            .onClick(() => this.onSelectDate(''))
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceBetween)
        .alignItems(VerticalAlign.Center)
        .padding({ top: 4 })
      }
    }
    .width('100%')
    .padding({ left: 10, right: 10, top: 10, bottom: 10 })
    .borderRadius(16)
    .backgroundColor($r('app.color.bg_card'))
    .clip(true)
  }
}
