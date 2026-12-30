import { AppConstants } from '../common/constants/AppConstants';
import { DateUtils } from '../common/utils/DateUtils';
import { IconRegistry } from '../common/utils/IconRegistry';
import { AppIcon } from './AppIcon';

const WEEKDAY_LABELS: string[] = ['日', '一', '二', '三', '四', '五', '六'];
const MONTH_GRID_ROWS: number[][] = [
  [1, 2, 3, 4],
  [5, 6, 7, 8],
  [9, 10, 11, 12]
];
const HOUR_GRID_ROWS: number[][] = [
  [0, 1, 2, 3, 4, 5],
  [6, 7, 8, 9, 10, 11],
  [12, 13, 14, 15, 16, 17],
  [18, 19, 20, 21, 22, 23]
];
const MINUTE_GRID_ROWS: number[][] = [
  [0, 5, 10, 15, 20, 25],
  [30, 35, 40, 45, 50, 55]
];
const PANEL_CALENDAR: number = 0;
const PANEL_MONTH_GRID: number = 1;
const PANEL_HOUR_GRID: number = 2;
const PANEL_MINUTE_GRID: number = 3;

const MIN_DT_YEAR: number = 2010;
const MAX_DT_YEAR: number = 2040;

/**
 * 合并式非滚轮日期时间点选弹窗：
 * - 日历宫格点选日期（点击顶部年月可切换 3×4 月份宫格）
 * - 非滚轮时/分步进器 + 24小时/分钟点选宫格
 * - 默认定位当前传入时间（新记账默认当日当时），支持「此刻」一键复位
 */
@Component
export struct DateTimeGridPickerModal {
  @Prop initialTimestamp: number = Date.now();
  onConfirm: (timestamp: number) => void = () => {};
  onCancel: () => void = () => {};

  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';

  @State selectedYear: number = new Date().getFullYear();
  @State selectedMonth: number = new Date().getMonth() + 1;
  @State selectedDay: number = new Date().getDate();
  @State selectedHour: number = new Date().getHours();
  @State selectedMinute: number = new Date().getMinutes();

  @State browsingYear: number = new Date().getFullYear();
  @State browsingMonth: number = new Date().getMonth() + 1;
  @State activePanel: number = PANEL_CALENDAR;

  private nowYear: number = new Date().getFullYear();
  private nowMonth: number = new Date().getMonth() + 1;
  private nowDay: number = new Date().getDate();

  aboutToAppear(): void {
    const rawTs: number = (Number.isFinite(this.initialTimestamp) && this.initialTimestamp > 0)
      ? this.initialTimestamp
      : Date.now();
    const base: Date = new Date(rawTs);
    const validBase: Date = Number.isNaN(base.getTime()) ? new Date() : base;
    const rawYear: number = validBase.getFullYear();
    this.selectedYear = Math.min(MAX_DT_YEAR, Math.max(MIN_DT_YEAR, rawYear));
    this.selectedMonth = validBase.getMonth() + 1;
    const maxDay: number = DateUtils.getDaysInMonth(this.selectedYear, this.selectedMonth);
    this.selectedDay = Math.min(maxDay, Math.max(1, validBase.getDate()));
    this.selectedHour = validBase.getHours();
    this.selectedMinute = validBase.getMinutes();
    this.browsingYear = this.selectedYear;
    this.browsingMonth = this.selectedMonth;
    this.activePanel = PANEL_CALENDAR;
  }

  private resetToNow(): void {
    const now: Date = new Date();
    this.selectedYear = now.getFullYear();
    this.selectedMonth = now.getMonth() + 1;
    this.selectedDay = now.getDate();
    this.selectedHour = now.getHours();
    this.selectedMinute = now.getMinutes();
    this.browsingYear = this.selectedYear;
    this.browsingMonth = this.selectedMonth;
    this.activePanel = PANEL_CALENDAR;
  }

  private shiftBrowsingMonth(delta: number): void {
    let m: number = this.browsingMonth + delta;
    let y: number = this.browsingYear;
    if (m < 1) {
      m = 12;
      y -= 1;
    } else if (m > 12) {
      m = 1;
      y += 1;
    }
    if (y >= MIN_DT_YEAR && y <= MAX_DT_YEAR) {
      this.browsingYear = y;
      this.browsingMonth = m;
    }
  }

  private shiftBrowsingYear(delta: number): void {
    const nextY: number = this.browsingYear + delta;
    if (nextY >= MIN_DT_YEAR && nextY <= MAX_DT_YEAR) {
      this.browsingYear = nextY;
    }
  }

  private shiftHour(delta: number): void {
    this.selectedHour = (this.selectedHour + delta + 24) % 24;
  }

  private shiftMinute(delta: number): void {
    this.selectedMinute = (this.selectedMinute + delta + 60) % 60;
  }

  private buildDayRows(): number[][] {
    const firstDow: number = new Date(this.browsingYear, this.browsingMonth - 1, 1).getDay();
    const totalDays: number = DateUtils.getDaysInMonth(this.browsingYear, this.browsingMonth);
    const flat: number[] = [];
    for (let i: number = 0; i < firstDow; i++) {
      flat.push(0);
    }
    for (let d: number = 1; d <= totalDays; d++) {
      flat.push(d);
    }
    while (flat.length % 7 !== 0) {
      flat.push(0);
    }
    const rows: number[][] = [];
    for (let r: number = 0; r < flat.length; r += 7) {
      const row: number[] = [];
      for (let c: number = 0; c < 7; c++) {
        row.push(flat[r + c]);
      }
      rows.push(row);
    }
    return rows;
  }

  private isSelectedDay(day: number): boolean {
    return day > 0 &&
      this.browsingYear === this.selectedYear &&
      this.browsingMonth === this.selectedMonth &&
      day === this.selectedDay;
  }

  private isTodayDay(day: number): boolean {
    return day > 0 &&
      this.browsingYear === this.nowYear &&
      this.browsingMonth === this.nowMonth &&
      day === this.nowDay;
  }

  private selectDay(day: number): void {
    if (day <= 0) {
      return;
    }
    this.selectedYear = this.browsingYear;
    this.selectedMonth = this.browsingMonth;
    this.selectedDay = day;
  }

  private formatSelectedSummary(): string {
    return `${this.selectedYear}/${DateUtils.pad2(this.selectedMonth)}/${DateUtils.pad2(this.selectedDay)} ` +
      `${DateUtils.pad2(this.selectedHour)}:${DateUtils.pad2(this.selectedMinute)}`;
  }

  private confirmSelection(): void {
    const maxDay: number = DateUtils.getDaysInMonth(this.selectedYear, this.selectedMonth);
    const safeDay: number = Math.min(this.selectedDay, maxDay);
    const result: Date = new Date(
      this.selectedYear,
      this.selectedMonth - 1,
      safeDay,
      this.selectedHour,
      this.selectedMinute,
      0,
      0
    );
    this.onConfirm(result.getTime());
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 半透明遮罩（拦截穿透点击）
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#73000000')
        .hitTestBehavior(HitTestMode.Block)
        .onClick(() => this.onCancel())

      // 居中日期时间合并点选卡片（限制最大高度并支持内部滚动，适配 6 周大月、分屏与大字体）
      Column() {
        Scroll() {
          Column({ space: 12 }) {
            // 顶部标题 + 此刻快捷复位 + 关闭
            Row() {
              Text('选择日期与时间')
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              Row({ space: 8 }) {
                Text('此刻')
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.themePrimary)
                  .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                  .borderRadius(12)
                  .backgroundColor(this.themePrimarySoft)
                  .onClick(() => this.resetToNow())

                Stack({ alignContent: Alignment.Center }) {
                  Circle()
                    .width(26)
                    .height(26)
                    .fill($r('app.color.bg_input'))
                  AppIcon({
                    icon: IconRegistry.UI_CLOSE,
                    iconSize: 14,
                    tintColor: $r('app.color.text_tertiary')
                  })
                }
                .onClick(() => this.onCancel())
              }
              .alignItems(VerticalAlign.Center)
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            .alignItems(VerticalAlign.Center)

            if (this.activePanel === PANEL_MONTH_GRID) {
              // 子面板 1：年份步进 + 3×4 月份宫格
              Column({ space: 10 }) {
                Row() {
                  Stack({ alignContent: Alignment.Center }) {
                    Circle()
                      .width(32)
                      .height(32)
                      .fill($r('app.color.bg_input'))
                    AppIcon({
                      icon: IconRegistry.UI_ARROW_LEFT,
                      iconSize: 17,
                      tintColor: $r('app.color.text_primary')
                    })
                  }
                  .onClick(() => this.shiftBrowsingYear(-1))

                  Text(`${this.browsingYear}年`)
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))

                  Stack({ alignContent: Alignment.Center }) {
                    Circle()
                      .width(32)
                      .height(32)
                      .fill($r('app.color.bg_input'))
                    AppIcon({
                      icon: IconRegistry.UI_ARROW_RIGHT,
                      iconSize: 17,
                      tintColor: $r('app.color.text_primary')
                    })
                  }
                  .onClick(() => this.shiftBrowsingYear(1))
                }
                .width('100%')
                .justifyContent(FlexAlign.SpaceBetween)
                .alignItems(VerticalAlign.Center)

                Column({ space: 8 }) {
                  ForEach(MONTH_GRID_ROWS, (rowMonths: number[], rIdx: number) => {
                    Row({ space: 8 }) {
                      ForEach(rowMonths, (m: number) => {
                        Text(`${m}月`)
                          .layoutWeight(1)
                          .height(42)
                          .textAlign(TextAlign.Center)
                          .borderRadius(10)
                          .fontSize(14)
                          .fontWeight(this.browsingMonth === m ? FontWeight.Bold : FontWeight.Medium)
                          .fontColor(this.browsingMonth === m ? Color.White : $r('app.color.text_primary'))
                          .backgroundColor(this.browsingMonth === m ? this.themePrimary : $r('app.color.bg_input'))
                          .onClick(() => {
                            this.browsingMonth = m;
                            this.activePanel = PANEL_CALENDAR;
                          })
                      }, (m: number) => `dt_m_${this.browsingYear}_${m}_${this.browsingMonth === m}_${this.themePrimary}`)
                    }
                    .width('100%')
                  }, (rowMonths: number[], rIdx: number) => `dt_mr_${rIdx}_${this.browsingYear}_${this.browsingMonth}_${this.themePrimary}`)
                }
                .width('100%')

                Text('返回日历')
                  .fontSize(12)
                  .fontColor(this.themePrimary)
                  .padding({ top: 2 })
                  .onClick(() => {
                    this.activePanel = PANEL_CALENDAR;
                  })
              }
              .width('100%')
            } else if (this.activePanel === PANEL_HOUR_GRID) {
              // 子面板 2：24 小时点选宫格（4×6）
              Column({ space: 8 }) {
                Row() {
                  Text('选择小时（00 - 23）')
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                  Text('返回日历')
                    .fontSize(12)
                    .fontColor(this.themePrimary)
                    .onClick(() => {
                      this.activePanel = PANEL_CALENDAR;
                    })
                }
                .width('100%')
                .justifyContent(FlexAlign.SpaceBetween)

                ForEach(HOUR_GRID_ROWS, (rowHours: number[], rIdx: number) => {
                  Row({ space: 6 }) {
                    ForEach(rowHours, (hr: number) => {
                      Text(DateUtils.pad2(hr))
                        .layoutWeight(1)
                        .height(38)
                        .textAlign(TextAlign.Center)
                        .borderRadius(10)
                        .fontSize(13)
                        .fontWeight(this.selectedHour === hr ? FontWeight.Bold : FontWeight.Medium)
                        .fontColor(this.selectedHour === hr ? Color.White : $r('app.color.text_primary'))
                        .backgroundColor(this.selectedHour === hr ? this.themePrimary : $r('app.color.bg_input'))
                        .onClick(() => {
                          this.selectedHour = hr;
                          this.activePanel = PANEL_CALENDAR;
                        })
                    }, (hr: number) => `dt_h_${hr}_${this.selectedHour === hr}_${this.themePrimary}`)
                  }
                  .width('100%')
                }, (rowHours: number[], rIdx: number) => `dt_hr_${rIdx}_${this.selectedHour}_${this.themePrimary}`)
              }
              .width('100%')
            } else if (this.activePanel === PANEL_MINUTE_GRID) {
              // 子面板 3：分钟点选宫格（5 分钟步进 + ±1 分精调）
              Column({ space: 10 }) {
                Row() {
                  Text(`选择分钟（当前 ${DateUtils.pad2(this.selectedMinute)} 分）`)
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                  Text('返回日历')
                    .fontSize(12)
                    .fontColor(this.themePrimary)
                    .onClick(() => {
                      this.activePanel = PANEL_CALENDAR;
                    })
                }
                .width('100%')
                .justifyContent(FlexAlign.SpaceBetween)

                ForEach(MINUTE_GRID_ROWS, (rowMins: number[], rIdx: number) => {
                  Row({ space: 6 }) {
                    ForEach(rowMins, (min: number) => {
                      Text(DateUtils.pad2(min))
                        .layoutWeight(1)
                        .height(38)
                        .textAlign(TextAlign.Center)
                        .borderRadius(10)
                        .fontSize(13)
                        .fontWeight(this.selectedMinute === min ? FontWeight.Bold : FontWeight.Medium)
                        .fontColor(this.selectedMinute === min ? Color.White : $r('app.color.text_primary'))
                        .backgroundColor(this.selectedMinute === min ? this.themePrimary : $r('app.color.bg_input'))
                        .onClick(() => {
                          this.selectedMinute = min;
                          this.activePanel = PANEL_CALENDAR;
                        })
                    }, (min: number) => `dt_min_${min}_${this.selectedMinute === min}_${this.themePrimary}`)
                  }
                  .width('100%')
                }, (rowMins: number[], rIdx: number) => `dt_minr_${rIdx}_${this.selectedMinute}_${this.themePrimary}`)

                // ±1 / ±5 分钟精细点按微调
                Row({ space: 8 }) {
                  Text('-5分')
                    .layoutWeight(1)
                    .height(34)
                    .textAlign(TextAlign.Center)
                    .borderRadius(10)
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                    .backgroundColor($r('app.color.bg_input'))
                    .onClick(() => this.shiftMinute(-5))
                  Text('-1分')
                    .layoutWeight(1)
                    .height(34)
                    .textAlign(TextAlign.Center)
                    .borderRadius(10)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_primary'))
                    .backgroundColor($r('app.color.bg_input'))
                    .onClick(() => this.shiftMinute(-1))
                  Text('+1分')
                    .layoutWeight(1)
                    .height(34)
                    .textAlign(TextAlign.Center)
                    .borderRadius(10)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_primary'))
                    .backgroundColor($r('app.color.bg_input'))
                    .onClick(() => this.shiftMinute(1))
                  Text('+5分')
                    .layoutWeight(1)
                    .height(34)
                    .textAlign(TextAlign.Center)
                    .borderRadius(10)
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                    .backgroundColor($r('app.color.bg_input'))
                    .onClick(() => this.shiftMinute(5))
                }
                .width('100%')
              }
              .width('100%')
            } else {
              // 默认主面板：整月日历点选网格
              Column({ space: 6 }) {
                // 月份翻页栏（点击中间年月可跳 3×4 月份宫格）
                Row() {
                  Stack({ alignContent: Alignment.Center }) {
                    Circle()
                      .width(30)
                      .height(30)
                      .fill($r('app.color.bg_input'))
                    AppIcon({
                      icon: IconRegistry.UI_ARROW_LEFT,
                      iconSize: 16,
                      tintColor: $r('app.color.text_primary')
                    })
                  }
                  .onClick(() => this.shiftBrowsingMonth(-1))

                  Row({ space: 4 }) {
                    Text(`${this.browsingYear}年${this.browsingMonth}月`)
                      .fontSize(14)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                    AppIcon({
                      icon: IconRegistry.UI_ARROW_DOWN,
                      iconSize: 14,
                      tintColor: this.themePrimary
                    })
                  }
                  .padding({ left: 12, right: 10, top: 5, bottom: 5 })
                  .borderRadius(14)
                  .backgroundColor($r('app.color.bg_input'))
                  .alignItems(VerticalAlign.Center)
                  .onClick(() => {
                    this.activePanel = PANEL_MONTH_GRID;
                  })

                  Stack({ alignContent: Alignment.Center }) {
                    Circle()
                      .width(30)
                      .height(30)
                      .fill($r('app.color.bg_input'))
                    AppIcon({
                      icon: IconRegistry.UI_ARROW_RIGHT,
                      iconSize: 16,
                      tintColor: $r('app.color.text_primary')
                    })
                  }
                  .onClick(() => this.shiftBrowsingMonth(1))
                }
                .width('100%')
                .justifyContent(FlexAlign.SpaceBetween)
                .alignItems(VerticalAlign.Center)

                // 星期栏
                Row() {
                  ForEach(WEEKDAY_LABELS, (wk: string) => {
                    Text(wk)
                      .layoutWeight(1)
                      .fontSize(11)
                      .fontColor($r('app.color.text_tertiary'))
                      .textAlign(TextAlign.Center)
                  }, (wk: string) => `dt_wk_${wk}`)
                }
                .width('100%')
                .padding({ top: 2 })

                // 日期 7 列点选网格
                Column({ space: 2 }) {
                  ForEach(this.buildDayRows(), (weekDays: number[], rIdx: number) => {
                    Row() {
                      ForEach(weekDays, (day: number, cIdx: number) => {
                        Column() {
                          if (day > 0) {
                            Text(`${day}`)
                              .fontSize(13)
                              .fontWeight(this.isSelectedDay(day) || this.isTodayDay(day) ? FontWeight.Bold : FontWeight.Medium)
                              .fontColor(
                                this.isSelectedDay(day)
                                  ? Color.White
                                  : (this.isTodayDay(day) ? this.themePrimary : $r('app.color.text_primary'))
                              )
                          }
                        }
                        .layoutWeight(1)
                        .height(34)
                        .borderRadius(10)
                        .backgroundColor(
                          this.isSelectedDay(day)
                            ? this.themePrimary
                            : (this.isTodayDay(day) ? this.themePrimarySoft : Color.Transparent)
                        )
                        .justifyContent(FlexAlign.Center)
                        .alignItems(HorizontalAlign.Center)
                        .onClick(() => this.selectDay(day))
                      }, (day: number, cIdx: number) =>
                        `dt_d_${this.browsingYear}_${this.browsingMonth}_${rIdx}_${cIdx}_${day}_${this.isSelectedDay(day)}_${this.isTodayDay(day)}_${this.themePrimary}`
                      )
                    }
                    .width('100%')
                  }, (weekDays: number[], rIdx: number) =>
                    `dt_dr_${rIdx}_${this.browsingYear}_${this.browsingMonth}_${this.selectedYear}_${this.selectedMonth}_${this.selectedDay}_${this.themePrimary}`
                  )
                }
                .width('100%')
              }
              .width('100%')
            }

            Divider().color($r('app.color.divider')).strokeWidth(0.5)

            // 底部一体化时间点选条（适配 360vp 窄屏：紧凑间距 + 步进 + 宫格触发）
            Row({ space: 4 }) {
              Text('时间')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))

              Blank()

              // 小时步进 & 宫格触发
              Row({ space: 3 }) {
                Text('−')
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_secondary'))
                  .width(26)
                  .height(32)
                  .textAlign(TextAlign.Center)
                  .borderRadius(8)
                  .backgroundColor($r('app.color.bg_input'))
                  .onClick(() => this.shiftHour(-1))

                Row({ space: 2 }) {
                  Text(`${DateUtils.pad2(this.selectedHour)}时`)
                    .fontSize(12)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.activePanel === PANEL_HOUR_GRID ? Color.White : $r('app.color.text_primary'))
                  AppIcon({
                    icon: IconRegistry.UI_ARROW_DOWN,
                    iconSize: 12,
                    tintColor: this.activePanel === PANEL_HOUR_GRID ? Color.White : this.themePrimary
                  })
                }
                .height(32)
                .padding({ left: 6, right: 4 })
                .borderRadius(8)
                .backgroundColor(
                  this.activePanel === PANEL_HOUR_GRID ? this.themePrimary : this.themePrimarySoft
                )
                .alignItems(VerticalAlign.Center)
                .onClick(() => {
                  this.activePanel = this.activePanel === PANEL_HOUR_GRID ? PANEL_CALENDAR : PANEL_HOUR_GRID;
                })

                Text('+')
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_secondary'))
                  .width(26)
                  .height(32)
                  .textAlign(TextAlign.Center)
                  .borderRadius(8)
                  .backgroundColor($r('app.color.bg_input'))
                  .onClick(() => this.shiftHour(1))
              }
              .alignItems(VerticalAlign.Center)

              Text(':')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_secondary'))

              // 分钟步进 & 宫格触发
              Row({ space: 3 }) {
                Text('−')
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_secondary'))
                  .width(26)
                  .height(32)
                  .textAlign(TextAlign.Center)
                  .borderRadius(8)
                  .backgroundColor($r('app.color.bg_input'))
                  .onClick(() => this.shiftMinute(-1))

                Row({ space: 2 }) {
                  Text(`${DateUtils.pad2(this.selectedMinute)}分`)
                    .fontSize(12)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.activePanel === PANEL_MINUTE_GRID ? Color.White : $r('app.color.text_primary'))
                  AppIcon({
                    icon: IconRegistry.UI_ARROW_DOWN,
                    iconSize: 12,
                    tintColor: this.activePanel === PANEL_MINUTE_GRID ? Color.White : this.themePrimary
                  })
                }
                .height(32)
                .padding({ left: 6, right: 4 })
                .borderRadius(8)
                .backgroundColor(
                  this.activePanel === PANEL_MINUTE_GRID ? this.themePrimary : this.themePrimarySoft
                )
                .alignItems(VerticalAlign.Center)
                .onClick(() => {
                  this.activePanel = this.activePanel === PANEL_MINUTE_GRID ? PANEL_CALENDAR : PANEL_MINUTE_GRID;
                })

                Text('+')
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_secondary'))
                  .width(26)
                  .height(32)
                  .textAlign(TextAlign.Center)
                  .borderRadius(8)
                  .backgroundColor($r('app.color.bg_input'))
                  .onClick(() => this.shiftMinute(1))
              }
              .alignItems(VerticalAlign.Center)
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            // 底部确认按钮栏
            Row({ space: 10 }) {
              Button('取消')
                .layoutWeight(1)
                .height(40)
                .borderRadius(12)
                .fontSize(14)
                .fontColor($r('app.color.text_secondary'))
                .backgroundColor($r('app.color.bg_input'))
                .onClick(() => this.onCancel())

              Button(`确定 · ${this.formatSelectedSummary()}`)
                .layoutWeight(2)
                .height(40)
                .borderRadius(12)
                .fontSize(13)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .backgroundColor(this.themePrimary)
                .onClick(() => this.confirmSelection())
            }
            .width('100%')
          }
          .width('100%')
          .padding(14)
        }
        .align(Alignment.TopStart)
        .scrollBar(BarState.Off)
        .width('100%')
      }
      .width('92%')
      .constraintSize({ maxWidth: 420, maxHeight: '90%' })
      .borderRadius(20)
      .backgroundColor($r('app.color.bg_card'))
      .shadow({ radius: 24, color: '#33000000', offsetX: 0, offsetY: 8 })
      .clip(true)
      .onClick(() => {})
    }
    .width('100%')
    .height('100%')
    .zIndex(100)
  }
}
