import { AppConstants } from '../common/constants/AppConstants';
import { IconRegistry } from '../common/utils/IconRegistry';
import { AppIcon } from './AppIcon';

export interface CurrencyOptionMeta {
  symbol: string;
  name: string;
  code: string;
  sample: string;
}

export const CURRENCY_OPTIONS: CurrencyOptionMeta[] = [
  { symbol: '¥', name: '人民币', code: 'CNY', sample: '¥128.00' },
  { symbol: 'HK$', name: '港币', code: 'HKD', sample: 'HK$128.00' },
  { symbol: 'NT$', name: '新台币', code: 'TWD', sample: 'NT$128.00' },
  { symbol: '$', name: '美元', code: 'USD', sample: '$128.00' },
  { symbol: '€', name: '欧元', code: 'EUR', sample: '€128.00' },
  { symbol: '£', name: '英镑', code: 'GBP', sample: '£128.00' },
  { symbol: 'JP¥', name: '日元', code: 'JPY', sample: 'JP¥1280' },
  { symbol: '₩', name: '韩元', code: 'KRW', sample: '₩12800' }
];

export function getCurrencyDisplayText(symbol: string): string {
  for (let i: number = 0; i < CURRENCY_OPTIONS.length; i++) {
    if (CURRENCY_OPTIONS[i].symbol === symbol) {
      return `${CURRENCY_OPTIONS[i].symbol} ${CURRENCY_OPTIONS[i].name}`;
    }
  }
  return symbol;
}

const CURRENCY_GRID_ROWS: number[][] = [
  [0, 1],
  [2, 3],
  [4, 5],
  [6, 7]
];

/**
 * 常用货币符号卡片式选择弹窗（非滚轮，确定性 2×4 网格，一键点选立即全局生效）
 */
@Component
export struct CurrencyPickerModal {
  @Prop selectedSymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;
  onSelect: (option: CurrencyOptionMeta) => void = () => {};
  onCancel: () => void = () => {};

  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 底层叶子半透明遮罩（唯一 HitTestMode.Block 节点，阻止穿透点击下层列表）
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#73000000')
        .hitTestBehavior(HitTestMode.Block)
        .onClick(() => this.onCancel())

      // 居中货币选择卡片
      Column() {
        Scroll() {
          Column({ space: 14 }) {
            // 顶部标题栏
            Row() {
              Row({ space: 8 }) {
                AppIcon({
                  icon: IconRegistry.UI_CURRENCY,
                  iconSize: 19,
                  tintColor: this.themePrimary
                })
                Text('选择默认货币符号')
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
              }
              .alignItems(VerticalAlign.Center)

              Stack({ alignContent: Alignment.Center }) {
                Circle()
                  .width(28)
                  .height(28)
                  .fill($r('app.color.bg_input'))
                AppIcon({
                  icon: IconRegistry.UI_CLOSE,
                  iconSize: 14,
                  tintColor: $r('app.color.text_tertiary')
                })
              }
              .onClick(() => this.onCancel())
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            .alignItems(VerticalAlign.Center)

            Text('切换后将实时应用到明细、统计、资产、记账面板及全部 5 款桌面服务卡片')
              .fontSize(12)
              .lineHeight(18)
              .fontColor($r('app.color.text_tertiary'))
              .width('100%')

            // 确定性 2×4 固定卡片式货币网格（无滚轮、无横向滚动）
            Column({ space: 10 }) {
              ForEach(CURRENCY_GRID_ROWS, (rowIndices: number[], rIdx: number) => {
                Row({ space: 10 }) {
                  ForEach(rowIndices, (optIdx: number) => {
                    Row({ space: 10 }) {
                      Stack({ alignContent: Alignment.Center }) {
                        Circle()
                          .width(36)
                          .height(36)
                          .fill(
                            this.selectedSymbol === CURRENCY_OPTIONS[optIdx].symbol
                              ? this.themePrimary
                              : $r('app.color.bg_card')
                          )
                        Text(CURRENCY_OPTIONS[optIdx].symbol)
                          .fontSize(CURRENCY_OPTIONS[optIdx].symbol.length >= 3 ? 11 : 15)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(
                            this.selectedSymbol === CURRENCY_OPTIONS[optIdx].symbol
                              ? Color.White
                              : this.themePrimary
                          )
                          .maxLines(1)
                      }

                      Column({ space: 2 }) {
                        Text(CURRENCY_OPTIONS[optIdx].name)
                          .fontSize(14)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(
                            this.selectedSymbol === CURRENCY_OPTIONS[optIdx].symbol
                              ? this.themePrimary
                              : $r('app.color.text_primary')
                          )
                          .maxLines(1)
                        Text(`${CURRENCY_OPTIONS[optIdx].code} · ${CURRENCY_OPTIONS[optIdx].sample}`)
                          .fontSize(10)
                          .fontColor($r('app.color.text_tertiary'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }
                      .alignItems(HorizontalAlign.Start)
                      .layoutWeight(1)

                      if (this.selectedSymbol === CURRENCY_OPTIONS[optIdx].symbol) {
                        Stack({ alignContent: Alignment.Center }) {
                          Circle()
                            .width(18)
                            .height(18)
                            .fill(this.themePrimary)
                          AppIcon({
                            icon: IconRegistry.UI_CHECK,
                            iconSize: 11,
                            tintColor: Color.White
                          })
                        }
                      }
                    }
                    .layoutWeight(1)
                    .padding({ left: 10, right: 10, top: 10, bottom: 10 })
                    .borderRadius(14)
                    .backgroundColor(
                      this.selectedSymbol === CURRENCY_OPTIONS[optIdx].symbol
                        ? this.themePrimarySoft
                        : $r('app.color.bg_input')
                    )
                    .border({
                      width: 1.5,
                      color: this.selectedSymbol === CURRENCY_OPTIONS[optIdx].symbol
                        ? this.themePrimary
                        : Color.Transparent
                    })
                    .alignItems(VerticalAlign.Center)
                    .onClick(() => {
                      this.onSelect(CURRENCY_OPTIONS[optIdx]);
                    })
                  }, (optIdx: number) =>
                    `cur_${optIdx}_${this.selectedSymbol === CURRENCY_OPTIONS[optIdx].symbol}_${this.themePrimary}`
                  )
                }
                .width('100%')
              }, (_row: number[], rIdx: number) => `cur_row_${rIdx}_${this.selectedSymbol}_${this.themePrimary}`)
            }
            .width('100%')
          }
          .width('100%')
          .padding(18)
        }
        .align(Alignment.TopStart)
        .scrollBar(BarState.Off)
        .width('100%')
      }
      .width('90%')
      .constraintSize({ maxHeight: '88%' })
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
