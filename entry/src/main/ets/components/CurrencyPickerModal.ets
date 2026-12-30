import { AppConstants } from '../common/constants/AppConstants';
import {
  CURRENCY_OPTIONS,
  CurrencyOptionMeta,
  ExchangeRateManager
} from '../common/utils/ExchangeRateManager';
import { FormatUtils } from '../common/utils/FormatUtils';
import { IconRegistry } from '../common/utils/IconRegistry';
import { PreferencesManager } from '../data/PreferencesManager';
import { AppIcon } from './AppIcon';

export { CURRENCY_OPTIONS, CurrencyOptionMeta };

export function getCurrencyDisplayText(symbol: string): string {
  return ExchangeRateManager.getDisplayText(symbol);
}

const CURRENCY_GRID_ROWS: number[][] = [
  [0, 1],
  [2, 3],
  [4, 5],
  [6, 7]
];

const MINI_PICKER_ROWS: number[][] = [
  [0, 1, 2, 3],
  [4, 5, 6, 7]
];

const TAB_SELECT_CURRENCY: number = 0;
const TAB_EXCHANGE_RATES: number = 1;
const PICKER_NONE: number = 0;
const PICKER_FROM: number = 1;
const PICKER_TO: number = 2;

/**
 * 默认货币与离线汇率弹窗：
 * - 「选择币种」页签：2×4 全展示固定卡片（顶部符号+名称+ISO码，底部完整展示相对当前主币种汇率，彻底杜绝文本截断）
 * - 「汇率与换算」页签：内置 8 币种即时双向汇率换算器 + 离线参考汇率自定义修改与一键重置（纯离线零联网权限）
 */
@Component
export struct CurrencyPickerModal {
  @Prop selectedSymbol: string = AppConstants.DEFAULT_CURRENCY_SYMBOL;
  onSelect: (option: CurrencyOptionMeta) => void = () => {};
  onCancel: () => void = () => {};

  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';
  @StorageProp(AppConstants.KEY_EXCHANGE_RATES_JSON) customRatesJson: string = '';

  @State activeTab: number = TAB_SELECT_CURRENCY;
  @State convertInput: string = '100';
  @State fromCode: string = 'USD';
  @State toCode: string = 'CNY';
  @State activeCurrencyPicker: number = PICKER_NONE;
  @State editingRateCode: string = '';
  @State editingRateInput: string = '';

  private isDisposed: boolean = false;
  @State isSavingRate: boolean = false;
  @State isResettingRates: boolean = false;

  aboutToAppear(): void {
    this.isDisposed = false;
    const baseMeta: CurrencyOptionMeta = ExchangeRateManager.getBySymbol(this.selectedSymbol);
    this.toCode = baseMeta.code;
    this.fromCode = baseMeta.code === 'USD' ? 'CNY' : 'USD';
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
  }

  private getCustomRatesMap(): Map<string, number> {
    return ExchangeRateManager.parseCustomRatesJson(this.customRatesJson);
  }

  private getBaseCurrencyCode(): string {
    return ExchangeRateManager.getBySymbol(this.selectedSymbol).code;
  }

  private getConvertedAmountText(): string {
    const cleaned: string = this.convertInput.trim().replace(/,/g, '');
    const toMeta: CurrencyOptionMeta = ExchangeRateManager.getByCode(this.toCode);
    if (cleaned.length === 0 || !/^\d+(?:\.\d+)?$/.test(cleaned)) {
      return FormatUtils.formatCurrency(0, toMeta.symbol, false);
    }
    const raw: number = Number(cleaned);
    if (!Number.isFinite(raw) || raw < 0) {
      return FormatUtils.formatCurrency(0, toMeta.symbol, false);
    }
    const converted: number = ExchangeRateManager.convertAmount(
      raw,
      this.fromCode,
      this.toCode,
      this.getCustomRatesMap()
    );
    return FormatUtils.formatCurrency(converted, toMeta.symbol, false);
  }

  private getConverterUnitHint(): string {
    const fromMeta: CurrencyOptionMeta = ExchangeRateManager.getByCode(this.fromCode);
    const toMeta: CurrencyOptionMeta = ExchangeRateManager.getByCode(this.toCode);
    const scaled: number =
      ExchangeRateManager.getCrossRate(this.fromCode, this.toCode, this.getCustomRatesMap()) * fromMeta.unitScale;
    return `${fromMeta.unitScale} ${fromMeta.code} ≈ ${ExchangeRateManager.formatCompactRate(scaled)} ${toMeta.code}`;
  }

  private swapConverterCurrencies(): void {
    const prevFrom: string = this.fromCode;
    this.fromCode = this.toCode;
    this.toCode = prevFrom;
    this.activeCurrencyPicker = PICKER_NONE;
  }

  private startEditRate(option: CurrencyOptionMeta): void {
    this.editingRateCode = option.code;
    this.editingRateInput = ExchangeRateManager.formatEditScaledRate(option, this.getCustomRatesMap());
  }

  private async saveEditedRate(option: CurrencyOptionMeta): Promise<void> {
    if (this.isSavingRate || this.isResettingRates) {
      return;
    }
    const unitRate: number = ExchangeRateManager.parseScaledInputToUnitRate(option, this.editingRateInput);
    if (unitRate <= 0) {
      this.getUIContext().getPromptAction().showToast({
        message: '请输入有效汇率（单单位汇率需在 0.0001～1000 之间）',
        duration: 2000
      });
      return;
    }
    this.isSavingRate = true;
    try {
      await PreferencesManager.getInstance().setCustomExchangeRate(option.code, unitRate);
      if (this.isDisposed) {
        return;
      }
      this.editingRateCode = '';
      this.editingRateInput = '';
      this.getUIContext().getPromptAction().showToast({
        message: `${option.name}参考汇率已更新`,
        duration: 1600
      });
    } catch (_err) {
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: '保存自定义汇率失败，请稍后重试',
          duration: 1800
        });
      }
    } finally {
      this.isSavingRate = false;
    }
  }

  private async resetAllRates(): Promise<void> {
    if (this.isSavingRate || this.isResettingRates) {
      return;
    }
    this.isResettingRates = true;
    try {
      await PreferencesManager.getInstance().resetCustomExchangeRates();
      if (this.isDisposed) {
        return;
      }
      this.editingRateCode = '';
      this.editingRateInput = '';
      this.getUIContext().getPromptAction().showToast({
        message: '已恢复全部内置默认参考汇率',
        duration: 1600
      });
    } catch (_err) {
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({
          message: '恢复默认汇率失败，请稍后重试',
          duration: 1800
        });
      }
    } finally {
      this.isResettingRates = false;
    }
  }

  private pickConverterCurrency(code: string): void {
    if (this.activeCurrencyPicker === PICKER_FROM) {
      this.fromCode = code;
    } else if (this.activeCurrencyPicker === PICKER_TO) {
      this.toCode = code;
    }
    this.activeCurrencyPicker = PICKER_NONE;
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 底层叶子半透明遮罩（唯一 HitTestMode.Block 节点，阻止穿透点击下层列表）
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#73000000')
        .hitTestBehavior(HitTestMode.Block)
        .onClick(() => this.onCancel())

      // 居中货币与汇率卡片
      Column() {
        Scroll() {
          Column({ space: 12 }) {
            // 顶部标题栏
            Row() {
              Row({ space: 8 }) {
                AppIcon({
                  icon: IconRegistry.UI_CURRENCY,
                  iconSize: 19,
                  tintColor: this.themePrimary
                })
                Text('默认币种与汇率')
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

            // 顶部两段切换：选择币种 / 汇率与换算
            Row({ space: 4 }) {
              Text('默认币种')
                .layoutWeight(1)
                .height(32)
                .textAlign(TextAlign.Center)
                .borderRadius(9)
                .fontSize(13)
                .fontWeight(this.activeTab === TAB_SELECT_CURRENCY ? FontWeight.Bold : FontWeight.Medium)
                .fontColor(this.activeTab === TAB_SELECT_CURRENCY ? Color.White : $r('app.color.text_secondary'))
                .backgroundColor(this.activeTab === TAB_SELECT_CURRENCY ? this.themePrimary : Color.Transparent)
                .onClick(() => {
                  this.activeTab = TAB_SELECT_CURRENCY;
                  this.activeCurrencyPicker = PICKER_NONE;
                })

              Text('汇率与换算')
                .layoutWeight(1)
                .height(32)
                .textAlign(TextAlign.Center)
                .borderRadius(9)
                .fontSize(13)
                .fontWeight(this.activeTab === TAB_EXCHANGE_RATES ? FontWeight.Bold : FontWeight.Medium)
                .fontColor(this.activeTab === TAB_EXCHANGE_RATES ? Color.White : $r('app.color.text_secondary'))
                .backgroundColor(this.activeTab === TAB_EXCHANGE_RATES ? this.themePrimary : Color.Transparent)
                .onClick(() => {
                  this.activeTab = TAB_EXCHANGE_RATES;
                })
            }
            .width('100%')
            .padding(3)
            .borderRadius(11)
            .backgroundColor($r('app.color.bg_input'))

            if (this.activeTab === TAB_SELECT_CURRENCY) {
              Text('点击切换全局默认币种，实时同步明细、统计、资产、记账与 5 款卡片')
                .fontSize(11)
                .lineHeight(17)
                .fontColor($r('app.color.text_tertiary'))
                .width('100%')

              // 确定性 2×4 固定卡片网格：双行清爽布局，完整展示币种名、ISO 码与汇率，彻底消除截断
              Column({ space: 8 }) {
                ForEach(CURRENCY_GRID_ROWS, (rowIndices: number[], rIdx: number) => {
                  Row({ space: 8 }) {
                    ForEach(rowIndices, (optIdx: number) => {
                      Column({ space: 7 }) {
                        // 首行：紧凑圆标 + 币种名与ISO码双层 + 选中对勾（适配 320vp 无截断）
                        Row({ space: 5 }) {
                          Stack({ alignContent: Alignment.Center }) {
                            Circle()
                              .width(24)
                              .height(24)
                              .fill(
                                this.selectedSymbol === CURRENCY_OPTIONS[optIdx].symbol
                                  ? this.themePrimary
                                  : $r('app.color.bg_card')
                              )
                            Text(CURRENCY_OPTIONS[optIdx].symbol)
                              .fontSize(CURRENCY_OPTIONS[optIdx].symbol.length >= 3 ? 9 : 12)
                              .minFontSize(8)
                              .fontWeight(FontWeight.Bold)
                              .fontColor(
                                this.selectedSymbol === CURRENCY_OPTIONS[optIdx].symbol
                                  ? Color.White
                                  : this.themePrimary
                              )
                              .maxLines(1)
                          }
                          .flexShrink(0)

                          Column({ space: 1 }) {
                            Text(CURRENCY_OPTIONS[optIdx].name)
                              .fontSize(12)
                              .minFontSize(10)
                              .fontWeight(FontWeight.Bold)
                              .fontColor(
                                this.selectedSymbol === CURRENCY_OPTIONS[optIdx].symbol
                                  ? this.themePrimary
                                  : $r('app.color.text_primary')
                              )
                              .maxLines(1)
                            Text(CURRENCY_OPTIONS[optIdx].code)
                              .fontSize(10)
                              .minFontSize(9)
                              .fontColor($r('app.color.text_tertiary'))
                              .maxLines(1)
                          }
                          .alignItems(HorizontalAlign.Start)
                          .layoutWeight(1)

                          if (this.selectedSymbol === CURRENCY_OPTIONS[optIdx].symbol) {
                            Stack({ alignContent: Alignment.Center }) {
                              Circle()
                                .width(15)
                                .height(15)
                                .fill(this.themePrimary)
                              AppIcon({
                                icon: IconRegistry.UI_CHECK,
                                iconSize: 9,
                                tintColor: Color.White
                              })
                            }
                            .flexShrink(0)
                          }
                        }
                        .width('100%')
                        .alignItems(VerticalAlign.Center)

                        // 次行：独占整张卡片宽度，minFontSize 自适应完整显示相对汇率（绝不使用省略号）
                        Text(
                          ExchangeRateManager.formatCardRateHint(
                            CURRENCY_OPTIONS[optIdx],
                            this.getBaseCurrencyCode(),
                            this.getCustomRatesMap()
                          )
                        )
                          .fontSize(10.5)
                          .minFontSize(8.5)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(
                            this.selectedSymbol === CURRENCY_OPTIONS[optIdx].symbol
                              ? this.themePrimary
                              : $r('app.color.text_secondary')
                          )
                          .width('100%')
                          .maxLines(1)
                      }
                      .layoutWeight(1)
                      .padding({ left: 8, right: 8, top: 9, bottom: 9 })
                      .borderRadius(13)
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
                      .alignItems(HorizontalAlign.Start)
                      .onClick(() => {
                        this.onSelect(CURRENCY_OPTIONS[optIdx]);
                      })
                    }, (optIdx: number) =>
                      `cur_${optIdx}_${this.selectedSymbol}_${this.customRatesJson}_${this.themePrimary}`
                    )
                  }
                  .width('100%')
                }, (_row: number[], rIdx: number) =>
                  `cur_row_${rIdx}_${this.selectedSymbol}_${this.customRatesJson}_${this.themePrimary}`
                )
              }
              .width('100%')

              // 底部快捷跳转：汇率换算与自定义编辑
              Row({ space: 8 }) {
                Text('支持记账外币自动折算与自定义离线汇率')
                  .fontSize(11)
                  .fontColor($r('app.color.text_secondary'))
                  .layoutWeight(1)
                Text('管理汇率 ›')
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.themePrimary)
              }
              .width('100%')
              .padding({ left: 12, right: 12, top: 9, bottom: 9 })
              .borderRadius(11)
              .backgroundColor(this.themePrimarySoft)
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                this.activeTab = TAB_EXCHANGE_RATES;
              })
            } else {
              // ==================== 汇率换算器与离线汇率编辑 ====================
              Column({ space: 10 }) {
                Text('即时汇率换算')
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .width('100%')

                // 源币种 <-> 目标币种点选条
                Row({ space: 8 }) {
                  Row({ space: 4 }) {
                    Text(`${ExchangeRateManager.getByCode(this.fromCode).symbol} ${ExchangeRateManager.getByCode(this.fromCode).name}`)
                      .fontSize(12)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.activeCurrencyPicker === PICKER_FROM ? this.themePrimary : $r('app.color.text_primary'))
                    AppIcon({
                      icon: IconRegistry.UI_ARROW_DOWN,
                      iconSize: 12,
                      tintColor: this.themePrimary
                    })
                  }
                  .layoutWeight(1)
                  .height(34)
                  .justifyContent(FlexAlign.Center)
                  .alignItems(VerticalAlign.Center)
                  .borderRadius(10)
                  .backgroundColor(this.activeCurrencyPicker === PICKER_FROM ? this.themePrimarySoft : $r('app.color.bg_card'))
                  .border({
                    width: 1,
                    color: this.activeCurrencyPicker === PICKER_FROM ? this.themePrimary : $r('app.color.divider')
                  })
                  .onClick(() => {
                    this.activeCurrencyPicker = this.activeCurrencyPicker === PICKER_FROM ? PICKER_NONE : PICKER_FROM;
                  })

                  Stack({ alignContent: Alignment.Center }) {
                    Circle()
                      .width(30)
                      .height(30)
                      .fill(this.themePrimary)
                    AppIcon({
                      icon: IconRegistry.UI_TRANSFER,
                      iconSize: 14,
                      tintColor: Color.White
                    })
                  }
                  .onClick(() => this.swapConverterCurrencies())

                  Row({ space: 4 }) {
                    Text(`${ExchangeRateManager.getByCode(this.toCode).symbol} ${ExchangeRateManager.getByCode(this.toCode).name}`)
                      .fontSize(12)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.activeCurrencyPicker === PICKER_TO ? this.themePrimary : $r('app.color.text_primary'))
                    AppIcon({
                      icon: IconRegistry.UI_ARROW_DOWN,
                      iconSize: 12,
                      tintColor: this.themePrimary
                    })
                  }
                  .layoutWeight(1)
                  .height(34)
                  .justifyContent(FlexAlign.Center)
                  .alignItems(VerticalAlign.Center)
                  .borderRadius(10)
                  .backgroundColor(this.activeCurrencyPicker === PICKER_TO ? this.themePrimarySoft : $r('app.color.bg_card'))
                  .border({
                    width: 1,
                    color: this.activeCurrencyPicker === PICKER_TO ? this.themePrimary : $r('app.color.divider')
                  })
                  .onClick(() => {
                    this.activeCurrencyPicker = this.activeCurrencyPicker === PICKER_TO ? PICKER_NONE : PICKER_TO;
                  })
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)

                // 内联 4×2 币种选择格（零横向滚动、一点即选）
                if (this.activeCurrencyPicker !== PICKER_NONE) {
                  Column({ space: 6 }) {
                    ForEach(MINI_PICKER_ROWS, (rowIndices: number[], rIdx: number) => {
                      Row({ space: 6 }) {
                        ForEach(rowIndices, (optIdx: number) => {
                          Text(`${CURRENCY_OPTIONS[optIdx].symbol} ${CURRENCY_OPTIONS[optIdx].code}`)
                            .layoutWeight(1)
                            .height(30)
                            .textAlign(TextAlign.Center)
                            .fontSize(11)
                            .fontWeight(FontWeight.Medium)
                            .fontColor(
                              (this.activeCurrencyPicker === PICKER_FROM ? this.fromCode : this.toCode) === CURRENCY_OPTIONS[optIdx].code
                                ? Color.White
                                : $r('app.color.text_primary')
                            )
                            .borderRadius(8)
                            .backgroundColor(
                              (this.activeCurrencyPicker === PICKER_FROM ? this.fromCode : this.toCode) === CURRENCY_OPTIONS[optIdx].code
                                ? this.themePrimary
                                : $r('app.color.bg_card')
                            )
                            .onClick(() => {
                              this.pickConverterCurrency(CURRENCY_OPTIONS[optIdx].code);
                            })
                        }, (optIdx: number) =>
                          `mini_${optIdx}_${this.activeCurrencyPicker}_${this.fromCode}_${this.toCode}_${this.themePrimary}`
                        )
                      }
                      .width('100%')
                    }, (_row: number[], rIdx: number) =>
                      `mini_row_${rIdx}_${this.activeCurrencyPicker}_${this.fromCode}_${this.toCode}_${this.themePrimary}`
                    )
                  }
                  .width('100%')
                  .padding(6)
                  .borderRadius(10)
                  .backgroundColor($r('app.color.bg_card'))
                }

                // 金额输入与实时折算结果
                Row({ space: 8 }) {
                  TextInput({ placeholder: '输入金额', text: this.convertInput })
                    .type(InputType.NUMBER_DECIMAL)
                    .maxLength(12)
                    .layoutWeight(1)
                    .height(38)
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                    .placeholderColor($r('app.color.text_tertiary'))
                    .backgroundColor($r('app.color.bg_card'))
                    .borderRadius(10)
                    .padding({ left: 10, right: 10 })
                    .onChange((val: string) => {
                      this.convertInput = val;
                    })

                  Column({ space: 1 }) {
                    Text(this.getConvertedAmountText())
                      .fontSize(16)
                      .minFontSize(11)
                      .maxFontSize(16)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.themePrimary)
                      .maxLines(1)
                    Text(this.getConverterUnitHint())
                      .fontSize(10)
                      .fontColor($r('app.color.text_tertiary'))
                      .maxLines(1)
                  }
                  .constraintSize({ maxWidth: '58%' })
                  .alignItems(HorizontalAlign.End)
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
              }
              .width('100%')
              .padding(12)
              .borderRadius(14)
              .backgroundColor($r('app.color.bg_input'))

              // 离线参考汇率表（支持逐项自定义编辑 + 一键恢复默认）
              Column({ space: 8 }) {
                Row() {
                  Text('离线参考汇率（基准：人民币 CNY）')
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                    .maxLines(1)
                    .flexShrink(1)
                  Text('恢复默认')
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.themePrimary)
                    .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                    .borderRadius(8)
                    .backgroundColor(this.themePrimarySoft)
                    .enabled(!this.isSavingRate && !this.isResettingRates)
                    .opacity(this.isSavingRate || this.isResettingRates ? 0.5 : 1)
                    .onClick(() => {
                      this.resetAllRates();
                    })
                }
                .width('100%')
                .justifyContent(FlexAlign.SpaceBetween)
                .alignItems(VerticalAlign.Center)

                Text('纯离线保存，可按银行牌价随时调整，记账外币折算与换算器即时同步')
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
                  .width('100%')

                Column({ space: 6 }) {
                  ForEach(ExchangeRateManager.getEditableForeignCurrencies(), (opt: CurrencyOptionMeta) => {
                    Column({ space: 8 }) {
                      Row({ space: 8 }) {
                        Stack({ alignContent: Alignment.Center }) {
                          Circle()
                            .width(26)
                            .height(26)
                            .fill($r('app.color.bg_card'))
                          Text(opt.symbol)
                            .fontSize(opt.symbol.length >= 3 ? 9 : 13)
                            .fontWeight(FontWeight.Bold)
                            .fontColor(this.themePrimary)
                        }

                        Column({ space: 1 }) {
                          Row({ space: 5 }) {
                            Text(`${opt.name} ${opt.code}`)
                              .fontSize(13)
                              .fontWeight(FontWeight.Medium)
                              .fontColor($r('app.color.text_primary'))
                            if (ExchangeRateManager.isCustomRateSet(opt.code, this.getCustomRatesMap())) {
                              Text('自定义')
                                .fontSize(9)
                                .fontColor(this.themePrimary)
                                .padding({ left: 5, right: 5, top: 1, bottom: 1 })
                                .borderRadius(5)
                                .backgroundColor(this.themePrimarySoft)
                            }
                          }
                          Text(
                            `${opt.unitScale} ${opt.code} = ¥${ExchangeRateManager.formatCompactRate(ExchangeRateManager.getScaledRateToCny(opt, this.getCustomRatesMap()))}`
                          )
                            .fontSize(11)
                            .fontColor($r('app.color.text_secondary'))
                        }
                        .alignItems(HorizontalAlign.Start)
                        .layoutWeight(1)

                        Text(this.editingRateCode === opt.code ? '收起' : '修改')
                          .fontSize(11)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(this.themePrimary)
                          .padding({ left: 9, right: 9, top: 4, bottom: 4 })
                          .borderRadius(8)
                          .backgroundColor(this.themePrimarySoft)
                          .onClick(() => {
                            if (this.editingRateCode === opt.code) {
                              this.editingRateCode = '';
                              this.editingRateInput = '';
                            } else {
                              this.startEditRate(opt);
                            }
                          })
                      }
                      .width('100%')
                      .alignItems(VerticalAlign.Center)

                      if (this.editingRateCode === opt.code) {
                        Row({ space: 6 }) {
                          Text(`${opt.unitScale} ${opt.code} = ¥`)
                            .fontSize(11)
                            .fontColor($r('app.color.text_secondary'))
                          TextInput({ placeholder: '输入牌价', text: this.editingRateInput })
                            .type(InputType.NUMBER_DECIMAL)
                            .maxLength(12)
                            .layoutWeight(1)
                            .height(34)
                            .fontSize(13)
                            .fontColor($r('app.color.text_primary'))
                            .backgroundColor($r('app.color.bg_card'))
                            .borderRadius(8)
                            .padding({ left: 8, right: 8 })
                            .onChange((val: string) => {
                              this.editingRateInput = val;
                            })
                          Button(this.isSavingRate ? '保存中' : '保存')
                            .height(34)
                            .padding({ left: 12, right: 12 })
                            .borderRadius(8)
                            .fontSize(12)
                            .fontColor(Color.White)
                            .backgroundColor(this.themePrimary)
                            .enabled(!this.isSavingRate && !this.isResettingRates)
                            .onClick(() => {
                              this.saveEditedRate(opt);
                            })
                        }
                        .width('100%')
                        .alignItems(VerticalAlign.Center)
                      }
                    }
                    .width('100%')
                    .padding({ left: 10, right: 10, top: 9, bottom: 9 })
                    .borderRadius(11)
                    .backgroundColor($r('app.color.bg_input'))
                  }, (opt: CurrencyOptionMeta) =>
                    this.editingRateCode === opt.code
                      ? `rate_${opt.code}_editing_${this.themePrimary}`
                      : `rate_${opt.code}_${this.customRatesJson}_idle_${this.themePrimary}`
                  )
                }
                .width('100%')
              }
              .width('100%')
            }
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 16, bottom: 16 })
        }
        .align(Alignment.TopStart)
        .scrollBar(BarState.Off)
        .width('100%')
      }
      .width('92%')
      .constraintSize({ maxWidth: 420, maxHeight: '88%' })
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
