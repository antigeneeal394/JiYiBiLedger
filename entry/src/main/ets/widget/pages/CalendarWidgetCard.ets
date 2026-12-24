import { IconRegistry } from '../../common/utils/IconRegistry';

const calendarWidgetStorage: LocalStorage = new LocalStorage();
const WEEKDAY_TITLES: string[] = ['日', '一', '二', '三', '四', '五', '六'];
const COL_INDICES: number[] = [0, 1, 2, 3, 4, 5, 6];

interface ParsedCalendarCell {
  dayText: string;
  subText: string;
  kind: string;
  isToday: boolean;
  heat: number;
  dateKey: string;
  wkLabel: string;
  inMonth: boolean;
}

function padTwo(n: number): string {
  return n < 10 ? `0${n}` : `${n}`;
}

function buildFallbackMonthTitle(): string {
  const now: Date = new Date();
  return `${now.getFullYear()}年${now.getMonth() + 1}月`;
}

function buildFallbackMonthCells(): string[] {
  const now: Date = new Date();
  const year: number = now.getFullYear();
  const month: number = now.getMonth() + 1;
  const todayDay: number = now.getDate();
  const firstDow: number = new Date(year, month - 1, 1).getDay();
  const totalDays: number = new Date(year, month, 0).getDate();
  const cells: string[] = [];

  for (let i: number = 0; i < firstDow; i++) {
    cells.push('');
  }
  for (let d: number = 1; d <= totalDays; d++) {
    const key: string = `${year}-${padTwo(month)}-${padTwo(d)}`;
    const isTodayStr: string = d === todayDay ? '1' : '0';
    cells.push(`${d}||n|${isTodayStr}|0|${key}`);
  }
  while (cells.length % 7 !== 0) {
    cells.push('');
  }
  return cells;
}

function buildFallbackWeekCells(): string[] {
  const now: Date = new Date();
  const year: number = now.getFullYear();
  const month: number = now.getMonth() + 1;
  const todayKey: string = `${year}-${padTwo(month)}-${padTwo(now.getDate())}`;
  const sunday: Date = new Date(year, month - 1, now.getDate() - now.getDay());
  const week: string[] = [];

  for (let i: number = 0; i < 7; i++) {
    const d: Date = new Date(sunday.getFullYear(), sunday.getMonth(), sunday.getDate() + i);
    const key: string = `${d.getFullYear()}-${padTwo(d.getMonth() + 1)}-${padTwo(d.getDate())}`;
    const inMonth: string = (d.getFullYear() === year && (d.getMonth() + 1) === month) ? '1' : '0';
    const isTodayStr: string = key === todayKey ? '1' : '0';
    week.push(`${WEEKDAY_TITLES[i]}|${d.getDate()}||n|${isTodayStr}|0|${key}|${inMonth}`);
  }
  return week;
}

function parseMonthCellRaw(raw: string): ParsedCalendarCell {
  if (raw.length === 0) {
    return {
      dayText: '',
      subText: '',
      kind: 'n',
      isToday: false,
      heat: 0,
      dateKey: '',
      wkLabel: '',
      inMonth: true
    };
  }
  const parts: string[] = raw.split('|');
  return {
    dayText: parts.length > 0 ? parts[0] : '',
    subText: parts.length > 1 ? parts[1] : '',
    kind: parts.length > 2 ? parts[2] : 'n',
    isToday: parts.length > 3 && parts[3] === '1',
    heat: parts.length > 4 ? (Number(parts[4]) || 0) : 0,
    dateKey: parts.length > 5 ? parts[5] : '',
    wkLabel: '',
    inMonth: true
  };
}

function parseWeekCellRaw(raw: string): ParsedCalendarCell {
  const parts: string[] = raw.split('|');
  return {
    wkLabel: parts.length > 0 ? parts[0] : '',
    dayText: parts.length > 1 ? parts[1] : '',
    subText: parts.length > 2 ? parts[2] : '',
    kind: parts.length > 3 ? parts[3] : 'n',
    isToday: parts.length > 4 && parts[4] === '1',
    heat: parts.length > 5 ? (Number(parts[5]) || 0) : 0,
    dateKey: parts.length > 6 ? parts[6] : '',
    inMonth: parts.length <= 7 || parts[7] === '1'
  };
}

/**
 * 桌面服务卡片：记账消费热力日历（支持 4×4 整月日历 + 2×4 本周日历条，深浅色自适应）
 * 点击任意日期直达 App 首页日历视图并定位该日；点击「+ 记一笔」直达记账键盘
 */
@Entry(calendarWidgetStorage)
@Component
struct CalendarWidgetCard {
  @LocalStorageProp('calMonthTitle') calMonthTitle: string = buildFallbackMonthTitle();
  @LocalStorageProp('calActiveDays') calActiveDays: number = 0;
  @LocalStorageProp('calCells') calCells: string[] = buildFallbackMonthCells();
  @LocalStorageProp('calWeekCells') calWeekCells: string[] = buildFallbackWeekCells();
  @LocalStorageProp('monthExpenseText') monthExpenseText: string = '¥0.00';
  @LocalStorageProp('monthIncomeText') monthIncomeText: string = '¥0.00';
  @LocalStorageProp('monthBalanceText') monthBalanceText: string = '¥0.00';
  @LocalStorageProp('todayExpenseText') todayExpenseText: string = '¥0.00';
  @LocalStorageProp('themePrimary') themePrimary: string = '#12B896';
  @LocalStorageProp('themePrimarySoft') themePrimarySoft: string = '#E4FAF4';
  @LocalStorageProp('isLarge') isLarge: boolean = true;

  private openCalendarView(dateKey: string): void {
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: {
        targetAction: 'open_calendar',
        targetDateKey: dateKey
      }
    });
  }

  private openQuickRecord(): void {
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: {
        targetAction: 'quick_record',
        presetType: 0,
        presetCategoryName: ''
      }
    });
  }

  private getEffectiveMonthCells(): string[] {
    if (this.calCells !== undefined && this.calCells.length >= 28) {
      return this.calCells;
    }
    return buildFallbackMonthCells();
  }

  private getEffectiveWeekCells(): string[] {
    if (this.calWeekCells !== undefined && this.calWeekCells.length === 7) {
      return this.calWeekCells;
    }
    return buildFallbackWeekCells();
  }

  private getMonthRowIndices(): number[] {
    const total: number = this.getEffectiveMonthCells().length;
    const rows: number = Math.ceil(total / 7);
    const list: number[] = [];
    for (let r: number = 0; r < rows; r++) {
      list.push(r);
    }
    return list;
  }

  private getMonthCellAt(rowIdx: number, colIdx: number): ParsedCalendarCell {
    const cells: string[] = this.getEffectiveMonthCells();
    const idx: number = rowIdx * 7 + colIdx;
    return parseMonthCellRaw(idx < cells.length ? cells[idx] : '');
  }

  private getCellBg(cell: ParsedCalendarCell): ResourceColor {
    if (cell.dayText.length === 0) {
      return Color.Transparent;
    }
    if (cell.isToday) {
      return this.themePrimarySoft;
    }
    if (cell.heat >= 3) {
      return $r('app.color.danger_soft');
    }
    if (cell.heat === 2) {
      return '#22F59E0B';
    }
    if (cell.heat === 1) {
      return this.themePrimarySoft;
    }
    return Color.Transparent;
  }

  private getSubTextColor(cell: ParsedCalendarCell): ResourceColor {
    if (cell.kind === 'e') {
      return $r('app.color.expense_color');
    }
    if (cell.kind === 'i') {
      return $r('app.color.income_color');
    }
    return this.themePrimary;
  }

  @Builder
  private buildMonthDayCell(rowIdx: number, colIdx: number) {
    Column({ space: 1 }) {
      if (this.getMonthCellAt(rowIdx, colIdx).dayText.length > 0) {
        Text(this.getMonthCellAt(rowIdx, colIdx).dayText)
          .fontSize(11)
          .fontWeight(this.getMonthCellAt(rowIdx, colIdx).isToday ? FontWeight.Bold : FontWeight.Medium)
          .fontColor(this.getMonthCellAt(rowIdx, colIdx).isToday ? this.themePrimary : $r('app.color.text_primary'))
          .maxLines(1)

        if (this.getMonthCellAt(rowIdx, colIdx).subText.length > 0) {
          Text(this.getMonthCellAt(rowIdx, colIdx).subText)
            .fontSize(9)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.getSubTextColor(this.getMonthCellAt(rowIdx, colIdx)))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Clip })
        }
      }
    }
    .layoutWeight(1)
    .height('100%')
    .borderRadius(8)
    .backgroundColor(this.getCellBg(this.getMonthCellAt(rowIdx, colIdx)))
    .border(
      this.getMonthCellAt(rowIdx, colIdx).isToday
        ? { width: 1, color: this.themePrimary }
        : { width: 0, color: Color.Transparent }
    )
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .onClick(() => {
      this.openCalendarView(this.getMonthCellAt(rowIdx, colIdx).dateKey);
    })
  }

  @Builder
  private buildWeekDayCell(cell: ParsedCalendarCell) {
    Column({ space: 3 }) {
      Text(cell.wkLabel)
        .fontSize(10)
        .fontColor(cell.isToday ? this.themePrimary : $r('app.color.text_tertiary'))

      Text(cell.dayText)
        .fontSize(13)
        .fontWeight(cell.isToday ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(
          cell.isToday
            ? this.themePrimary
            : (cell.inMonth ? $r('app.color.text_primary') : $r('app.color.text_tertiary'))
        )

      Text(cell.subText.length > 0 ? cell.subText : '·')
        .fontSize(9)
        .fontWeight(cell.subText.length > 0 ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(cell.subText.length > 0 ? this.getSubTextColor(cell) : $r('app.color.text_tertiary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Clip })
    }
    .layoutWeight(1)
    .height('100%')
    .padding({ top: 4, bottom: 4, left: 1, right: 1 })
    .borderRadius(10)
    .backgroundColor(this.getCellBg(cell))
    .border(
      cell.isToday
        ? { width: 1, color: this.themePrimary }
        : { width: 0, color: Color.Transparent }
    )
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .onClick(() => {
      this.openCalendarView(cell.inMonth ? cell.dateKey : '');
    })
  }

  build() {
    if (this.isLarge) {
      // 4×4 整月记账热力日历卡片
      Column({ space: 6 }) {
        // 顶部标题行 + 快捷记一笔
        Row() {
          Row({ space: 5 }) {
            Image(IconRegistry.resolveMedia(IconRegistry.UI_CALENDAR))
              .width(15)
              .height(15)
              .objectFit(ImageFit.Contain)
              .fillColor(this.themePrimary)
            Text(this.calMonthTitle)
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Text(`记账${this.calActiveDays}天`)
              .fontSize(10)
              .fontColor(this.themePrimary)
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .borderRadius(8)
              .backgroundColor(this.themePrimarySoft)
          }
          .alignItems(VerticalAlign.Center)

          Button('+ 记一笔')
            .height(24)
            .padding({ left: 10, right: 10 })
            .borderRadius(12)
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
            .backgroundColor(this.themePrimary)
            .onClick(() => this.openQuickRecord())
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceBetween)
        .alignItems(VerticalAlign.Center)

        // 月度支出 / 收入 / 结余 三列均衡汇总条
        Row({ space: 6 }) {
          Text(`支 ${this.monthExpenseText}`)
            .layoutWeight(1)
            .textAlign(TextAlign.Start)
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.expense_color'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(`收 ${this.monthIncomeText}`)
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.income_color'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(`余 ${this.monthBalanceText}`)
            .layoutWeight(1)
            .textAlign(TextAlign.End)
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.monthBalanceText.startsWith('-') ? $r('app.color.expense_color') : this.themePrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%')
        .padding({ left: 8, right: 8, top: 4, bottom: 4 })
        .borderRadius(8)
        .backgroundColor($r('app.color.bg_input'))

        // 星期标题行
        Row({ space: 2 }) {
          ForEach(WEEKDAY_TITLES, (wk: string) => {
            Text(wk)
              .layoutWeight(1)
              .fontSize(10)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_tertiary'))
              .textAlign(TextAlign.Center)
          }, (wk: string) => `cal_w_hdr_${wk}`)
        }
        .width('100%')

        // 整月自适应周行（5行或6行均平滑填满剩余空间，零裁剪）
        Column({ space: 2 }) {
          ForEach(this.getMonthRowIndices(), (rowIdx: number) => {
            Row({ space: 2 }) {
              ForEach(COL_INDICES, (colIdx: number) => {
                this.buildMonthDayCell(rowIdx, colIdx)
              }, (colIdx: number) => {
                const idx: number = rowIdx * 7 + colIdx;
                const val: string = idx < this.getEffectiveMonthCells().length ? this.getEffectiveMonthCells()[idx] : '';
                return `cal_c_${idx}_${val}_${this.themePrimary}`;
              })
            }
            .width('100%')
            .layoutWeight(1)
          }, (rowIdx: number) => {
            const cells: string[] = this.getEffectiveMonthCells();
            let rowSig: string = `cal_r_${rowIdx}_${this.themePrimary}`;
            for (let c: number = 0; c < 7; c++) {
              const i: number = rowIdx * 7 + c;
              if (i < cells.length) {
                rowSig += `;${cells[i]}`;
              }
            }
            return rowSig;
          })
        }
        .width('100%')
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
      .padding(12)
      .backgroundColor($r('app.color.bg_card'))
      .onClick(() => this.openCalendarView(''))
    } else {
      // 2×4 本周记账日历条卡片
      Column({ space: 8 }) {
        Row() {
          Row({ space: 5 }) {
            Image(IconRegistry.resolveMedia(IconRegistry.UI_CALENDAR))
              .width(14)
              .height(14)
              .objectFit(ImageFit.Contain)
              .fillColor(this.themePrimary)
            Text(`账单日历 · ${this.calMonthTitle}`)
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .layoutWeight(1)
          .alignItems(VerticalAlign.Center)

          Button('+ 记一笔')
            .height(22)
            .padding({ left: 9, right: 9 })
            .borderRadius(11)
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
            .backgroundColor(this.themePrimary)
            .onClick(() => this.openQuickRecord())
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceBetween)
        .alignItems(VerticalAlign.Center)

        Row({ space: 4 }) {
          ForEach(this.getEffectiveWeekCells(), (raw: string) => {
            this.buildWeekDayCell(parseWeekCellRaw(raw))
          }, (raw: string, idx: number) => `cal_wk_${idx}_${raw}_${this.themePrimary}`)
        }
        .width('100%')
        .layoutWeight(1)

        Row({ space: 6 }) {
          Text(`支 ${this.monthExpenseText}`)
            .layoutWeight(1)
            .textAlign(TextAlign.Start)
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.expense_color'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(`余 ${this.monthBalanceText}`)
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.monthBalanceText.startsWith('-') ? $r('app.color.expense_color') : this.themePrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(`今日 ${this.todayExpenseText}`)
            .layoutWeight(1)
            .textAlign(TextAlign.End)
            .fontSize(10)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .padding(12)
      .backgroundColor($r('app.color.bg_card'))
      .onClick(() => this.openCalendarView(''))
    }
  }
}
