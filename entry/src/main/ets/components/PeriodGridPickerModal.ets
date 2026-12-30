import { AppConstants } from '../common/constants/AppConstants';
import { IconRegistry } from '../common/utils/IconRegistry';
import { AppIcon } from './AppIcon';

const MONTH_ROWS: number[][] = [
  [1, 2, 3, 4],
  [5, 6, 7, 8],
  [9, 10, 11, 12]
];
const YEAR_ROW_OFFSETS: number[][] = [
  [0, 1, 2, 3],
  [4, 5, 6, 7],
  [8, 9, 10, 11]
];
const MIN_YEAR: number = 2010;
const MAX_YEAR: number = 2040;

/**
 * 宫格点选式年月 / 年份选择器（替代系统滚轮，支持 3×4 月份宫格与 12 年跨度一键点选）
 */
@Component
export struct PeriodGridPickerModal {
  @Prop isYearOnly: boolean = false;
  @Prop initialYear: number = new Date().getFullYear();
  @Prop initialMonth: number = new Date().getMonth() + 1;
  @Prop title: string = '选择日期';
  onSelect: (year: number, month: number) => void = () => {};
  onCancel: () => void = () => {};

  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';

  @State browsingYear: number = new Date().getFullYear();
  @State safeInitialYear: number = new Date().getFullYear();
  @State showingYearGrid: boolean = false;
  @State yearGridStart: number = 2018;

  private nowYear: number = new Date().getFullYear();
  private nowMonth: number = new Date().getMonth() + 1;

  aboutToAppear(): void {
    const rawYear: number = Number.isFinite(this.initialYear) ? Math.floor(this.initialYear) : this.nowYear;
    const safeYear: number = Math.max(MIN_YEAR, Math.min(MAX_YEAR, rawYear));
    this.safeInitialYear = safeYear;
    this.browsingYear = safeYear;
    this.showingYearGrid = this.isYearOnly;
    this.yearGridStart = this.computePageStart(safeYear);
  }

  private computePageStart(targetYear: number): number {
    // 以 12 年为一页，让当前选中年份位于视野中间偏下位置，方便前后点选
    const rawStart: number = targetYear - 8;
    return Math.max(MIN_YEAR, Math.min(MAX_YEAR - 11, rawStart));
  }

  private shiftBrowsingYear(delta: number): void {
    const next: number = this.browsingYear + delta;
    if (next >= MIN_YEAR && next <= MAX_YEAR) {
      this.browsingYear = next;
    }
  }

  private shiftYearPage(deltaPages: number): void {
    const nextStart: number = Math.max(MIN_YEAR, Math.min(MAX_YEAR - 11, this.yearGridStart + deltaPages * 12));
    this.yearGridStart = nextStart;
  }

  private isSelectedMonth(month: number): boolean {
    return this.browsingYear === this.safeInitialYear && month === this.initialMonth;
  }

  private isTodayMonth(month: number): boolean {
    return this.browsingYear === this.nowYear && month === this.nowMonth;
  }

  private isSelectedYear(year: number): boolean {
    return year === (this.isYearOnly ? this.safeInitialYear : this.browsingYear);
  }

  private handlePickYear(year: number): void {
    if (this.isYearOnly) {
      this.onSelect(year, this.initialMonth);
    } else {
      this.browsingYear = year;
      this.showingYearGrid = false;
    }
  }

  private handlePickCurrent(): void {
    this.onSelect(this.nowYear, this.nowMonth);
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 半透明遮罩（点击空白处关闭，阻止穿透点击下层列表）
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#73000000')
        .hitTestBehavior(HitTestMode.Block)
        .onClick(() => this.onCancel())

      // 居中宫格卡片（限制最大高度并支持内部滚动，适配分屏与大字号）
      Column() {
        Scroll() {
          Column({ space: 14 }) {
            // 顶部标题栏
            Row() {
              Text(this.title)
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              Row({ space: 8 }) {
                Text(this.isYearOnly ? '今年' : '本月')
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.themePrimary)
                  .maxLines(1)
                  .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                  .borderRadius(12)
                  .backgroundColor(this.themePrimarySoft)
                  .onClick(() => this.handlePickCurrent())

                Stack({ alignContent: Alignment.Center }) {
                  Circle()
                    .width(34)
                    .height(34)
                    .fill($r('app.color.bg_input'))
                  AppIcon({
                    icon: IconRegistry.UI_CLOSE,
                    iconSize: 15,
                    tintColor: $r('app.color.text_tertiary')
                  })
                }
                .width(36)
                .height(36)
                .onClick(() => this.onCancel())
              }
              .alignItems(VerticalAlign.Center)
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            .alignItems(VerticalAlign.Center)

            if (this.showingYearGrid) {
              // 年份区间翻页栏
              Row() {
                Stack({ alignContent: Alignment.Center }) {
                  Circle()
                    .width(36)
                    .height(36)
                    .fill($r('app.color.bg_input'))
                  AppIcon({
                    icon: IconRegistry.UI_ARROW_LEFT,
                    iconSize: 18,
                    tintColor: this.yearGridStart > MIN_YEAR ? $r('app.color.text_primary') : $r('app.color.text_tertiary')
                  })
                }
                .width(36)
                .height(36)
                .enabled(this.yearGridStart > MIN_YEAR)
                .opacity(this.yearGridStart > MIN_YEAR ? 1 : 0.45)
                .onClick(() => this.shiftYearPage(-1))

                Text(`${this.yearGridStart}年 - ${this.yearGridStart + 11}年`)
                  .fontSize(15)
                  .minFontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .flexShrink(1)

                Stack({ alignContent: Alignment.Center }) {
                  Circle()
                    .width(36)
                    .height(36)
                    .fill($r('app.color.bg_input'))
                  AppIcon({
                    icon: IconRegistry.UI_ARROW_RIGHT,
                    iconSize: 18,
                    tintColor: this.yearGridStart + 11 < MAX_YEAR ? $r('app.color.text_primary') : $r('app.color.text_tertiary')
                  })
                }
                .width(36)
                .height(36)
                .enabled(this.yearGridStart + 11 < MAX_YEAR)
                .opacity(this.yearGridStart + 11 < MAX_YEAR ? 1 : 0.45)
                .onClick(() => this.shiftYearPage(1))
              }
              .width('100%')
              .justifyContent(FlexAlign.SpaceBetween)
              .alignItems(VerticalAlign.Center)

              // 3×4 年份点选宫格
              Column({ space: 10 }) {
                ForEach(YEAR_ROW_OFFSETS, (rowOffsets: number[], rowIdx: number) => {
                  Row({ space: 8 }) {
                    ForEach(rowOffsets, (offset: number) => {
                      Column({ space: 2 }) {
                        Text(`${this.yearGridStart + offset}年`)
                          .fontSize(14)
                          .minFontSize(11)
                          .maxLines(1)
                          .fontWeight(
                            this.isSelectedYear(this.yearGridStart + offset) ? FontWeight.Bold : FontWeight.Medium
                          )
                          .fontColor(
                            this.isSelectedYear(this.yearGridStart + offset)
                              ? Color.White
                              : (this.yearGridStart + offset === this.nowYear
                                ? this.themePrimary
                                : $r('app.color.text_primary'))
                          )
                        if (this.yearGridStart + offset === this.nowYear && !this.isSelectedYear(this.yearGridStart + offset)) {
                          Text('今年')
                            .fontSize(10)
                            .maxLines(1)
                            .fontColor(this.themePrimary)
                        }
                      }
                      .layoutWeight(1)
                      .height(48)
                      .borderRadius(12)
                      .justifyContent(FlexAlign.Center)
                      .alignItems(HorizontalAlign.Center)
                      .backgroundColor(
                        this.isSelectedYear(this.yearGridStart + offset)
                          ? this.themePrimary
                          : (this.yearGridStart + offset === this.nowYear
                            ? this.themePrimarySoft
                            : $r('app.color.bg_input'))
                      )
                      .onClick(() => this.handlePickYear(this.yearGridStart + offset))
                    }, (offset: number) =>
                      `yr_${this.yearGridStart + offset}_${this.isSelectedYear(this.yearGridStart + offset)}_${this.themePrimary}`
                    )
                  }
                  .width('100%')
                }, (rowOffsets: number[], rowIdx: number) =>
                  `yr_row_${rowIdx}_${this.yearGridStart}_${this.browsingYear}_${this.safeInitialYear}_${this.themePrimary}`
                )
              }
              .width('100%')

              if (!this.isYearOnly) {
                Text(`返回选择 ${this.browsingYear}年 月份`)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.themePrimary)
                  .padding({ top: 4, bottom: 2 })
                  .onClick(() => {
                    this.showingYearGrid = false;
                  })
              }
            } else {
              // 月份模式：顶部年份步进（点击中间年份可快速切到年份宫格）
              Row() {
                Stack({ alignContent: Alignment.Center }) {
                  Circle()
                    .width(36)
                    .height(36)
                    .fill($r('app.color.bg_input'))
                  AppIcon({
                    icon: IconRegistry.UI_ARROW_LEFT,
                    iconSize: 18,
                    tintColor: this.browsingYear > MIN_YEAR ? $r('app.color.text_primary') : $r('app.color.text_tertiary')
                  })
                }
                .width(36)
                .height(36)
                .enabled(this.browsingYear > MIN_YEAR)
                .opacity(this.browsingYear > MIN_YEAR ? 1 : 0.45)
                .onClick(() => this.shiftBrowsingYear(-1))

                Row({ space: 4 }) {
                  Text(`${this.browsingYear}年`)
                    .fontSize(16)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                    .maxLines(1)
                  AppIcon({
                    icon: IconRegistry.UI_ARROW_DOWN,
                    iconSize: 14,
                    tintColor: this.themePrimary
                  })
                }
                .padding({ left: 12, right: 10, top: 6, bottom: 6 })
                .borderRadius(14)
                .backgroundColor($r('app.color.bg_input'))
                .alignItems(VerticalAlign.Center)
                .onClick(() => {
                  this.yearGridStart = this.computePageStart(this.browsingYear);
                  this.showingYearGrid = true;
                })

                Stack({ alignContent: Alignment.Center }) {
                  Circle()
                    .width(36)
                    .height(36)
                    .fill($r('app.color.bg_input'))
                  AppIcon({
                    icon: IconRegistry.UI_ARROW_RIGHT,
                    iconSize: 18,
                    tintColor: this.browsingYear < MAX_YEAR ? $r('app.color.text_primary') : $r('app.color.text_tertiary')
                  })
                }
                .width(36)
                .height(36)
                .enabled(this.browsingYear < MAX_YEAR)
                .opacity(this.browsingYear < MAX_YEAR ? 1 : 0.45)
                .onClick(() => this.shiftBrowsingYear(1))
              }
              .width('100%')
              .justifyContent(FlexAlign.SpaceBetween)
              .alignItems(VerticalAlign.Center)

              // 3×4 月份点选宫格（点一下直接生效）
              Column({ space: 10 }) {
                ForEach(MONTH_ROWS, (rowMonths: number[], rowIdx: number) => {
                  Row({ space: 8 }) {
                    ForEach(rowMonths, (m: number) => {
                      Column({ space: 2 }) {
                        Text(`${m}月`)
                          .fontSize(15)
                          .minFontSize(12)
                          .maxLines(1)
                          .fontWeight(this.isSelectedMonth(m) ? FontWeight.Bold : FontWeight.Medium)
                          .fontColor(
                            this.isSelectedMonth(m)
                              ? Color.White
                              : (this.isTodayMonth(m) ? this.themePrimary : $r('app.color.text_primary'))
                          )
                        if (this.isTodayMonth(m) && !this.isSelectedMonth(m)) {
                          Text('本月')
                            .fontSize(10)
                            .maxLines(1)
                            .fontColor(this.themePrimary)
                        }
                      }
                      .layoutWeight(1)
                      .height(48)
                      .borderRadius(12)
                      .justifyContent(FlexAlign.Center)
                      .alignItems(HorizontalAlign.Center)
                      .backgroundColor(
                        this.isSelectedMonth(m)
                          ? this.themePrimary
                          : (this.isTodayMonth(m) ? this.themePrimarySoft : $r('app.color.bg_input'))
                      )
                      .onClick(() => {
                        this.onSelect(this.browsingYear, m);
                      })
                    }, (m: number) =>
                      `mo_${this.browsingYear}_${m}_${this.isSelectedMonth(m)}_${this.isTodayMonth(m)}_${this.themePrimary}`
                    )
                  }
                  .width('100%')
                }, (rowMonths: number[], rowIdx: number) =>
                  `mo_row_${rowIdx}_${this.browsingYear}_${this.safeInitialYear}_${this.initialMonth}_${this.themePrimary}`
                )
              }
              .width('100%')
            }
          }
          .width('100%')
          .padding(18)
        }
        .align(Alignment.TopStart)
        .scrollBar(BarState.Off)
        .width('100%')
      }
      .width('88%')
      .constraintSize({ maxWidth: 400, maxHeight: '88%' })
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
