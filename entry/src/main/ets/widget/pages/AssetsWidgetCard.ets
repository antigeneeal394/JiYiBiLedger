import { IconRegistry } from '../../common/utils/IconRegistry';

const assetsWidgetStorage: LocalStorage = new LocalStorage();

/**
 * 桌面服务卡片：净资产与核心账户余额（支持 2×2 与 2×4，自动联动隐私掩码模式）
 * 点击卡片直达 App「资产」页
 */
@Entry(assetsWidgetStorage)
@Component
struct AssetsWidgetCard {
  @LocalStorageProp('netWorthText') netWorthText: string = '¥0.00';
  @LocalStorageProp('totalAssetsText') totalAssetsText: string = '¥0.00';
  @LocalStorageProp('totalLiabilitiesText') totalLiabilitiesText: string = '¥0.00';
  @LocalStorageProp('accountCount') accountCount: number = 0;
  @LocalStorageProp('acc1Name') acc1Name: string = '';
  @LocalStorageProp('acc1Icon') acc1Icon: string = 'ic_acc_wallet';
  @LocalStorageProp('acc1Balance') acc1Balance: string = '';
  @LocalStorageProp('acc2Name') acc2Name: string = '';
  @LocalStorageProp('acc2Icon') acc2Icon: string = 'ic_acc_wallet';
  @LocalStorageProp('acc2Balance') acc2Balance: string = '';
  @LocalStorageProp('acc3Name') acc3Name: string = '';
  @LocalStorageProp('acc3Icon') acc3Icon: string = 'ic_acc_wallet';
  @LocalStorageProp('acc3Balance') acc3Balance: string = '';
  @LocalStorageProp('themeGradStart') themeGradStart: string = '#10B290';
  @LocalStorageProp('themeGradMid') themeGradMid: string = '#1AC4A4';
  @LocalStorageProp('themeGradEnd') themeGradEnd: string = '#32D4C6';
  @LocalStorageProp('isWide') isWide: boolean = true;

  private openAssetsTab(): void {
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: {
        targetAction: 'open_tab',
        tabIndex: 2
      }
    });
  }

  private getSlotIcon(slot: number): string {
    if (slot === 1) {
      return this.acc1Icon;
    }
    return slot === 2 ? this.acc2Icon : this.acc3Icon;
  }

  private getSlotName(slot: number): string {
    if (slot === 1) {
      return this.acc1Name;
    }
    return slot === 2 ? this.acc2Name : this.acc3Name;
  }

  private getSlotBalance(slot: number): string {
    if (slot === 1) {
      return this.acc1Balance;
    }
    return slot === 2 ? this.acc2Balance : this.acc3Balance;
  }

  @Builder
  private buildAccountMiniRow(slot: number) {
    Row({ space: 6 }) {
      Image(IconRegistry.resolveMedia(this.getSlotIcon(slot)))
        .width(14)
        .height(14)
        .objectFit(ImageFit.Contain)
        .fillColor(Color.White)
      Text(this.getSlotName(slot))
        .fontSize(11)
        .fontColor('#E6FFFFFF')
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(this.getSlotBalance(slot))
        .fontSize(11)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .flexShrink(1)
        .constraintSize({ maxWidth: '58%' })
    }
    .width('100%')
    .padding({ left: 8, right: 8, top: 4, bottom: 4 })
    .borderRadius(10)
    .backgroundColor('#28FFFFFF')
    .alignItems(VerticalAlign.Center)
  }

  build() {
    if (this.isWide) {
      Row({ space: 12 }) {
        // 左侧：净资产与总资产/负债
        Column({ space: 4 }) {
          Row({ space: 5 }) {
            Image(IconRegistry.resolveMedia(IconRegistry.TAB_ASSETS_FILL))
              .width(14)
              .height(14)
              .objectFit(ImageFit.Contain)
              .fillColor('#E6FFFFFF')
            Text('净资产')
              .fontSize(12)
              .fontColor('#E6FFFFFF')
            Row({ space: 2 }) {
              Column().width(7).height(3).borderRadius(1.5).backgroundColor('#FF858F')
              Column().width(7).height(3).borderRadius(1.5).backgroundColor('#FFE066')
              Column().width(7).height(3).borderRadius(1.5).backgroundColor('#6CC8FF')
            }
          }
          .alignItems(VerticalAlign.Center)

          Text(this.netWorthText)
            .fontSize(21)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: 2 })

          Blank()

          Text(`资产 ${this.totalAssetsText}`)
            .fontSize(10)
            .fontColor('#E4FFF6')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(`负债 ${this.totalLiabilitiesText} · ${this.accountCount}账户`)
            .fontSize(10)
            .fontColor('#FFE0E3')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .height('100%')
        .alignItems(HorizontalAlign.Start)

        // 右侧：前 3 个核心账户余额
        Column({ space: 5 }) {
          if (this.acc1Name.length > 0) {
            this.buildAccountMiniRow(1)
          }
          if (this.acc2Name.length > 0) {
            this.buildAccountMiniRow(2)
          }
          if (this.acc3Name.length > 0) {
            this.buildAccountMiniRow(3)
          }
        }
        .width('48%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
      }
      .width('100%')
      .height('100%')
      .padding(14)
      .linearGradient({
        direction: GradientDirection.RightBottom,
        colors: [[this.themeGradStart, 0.0], [this.themeGradMid, 0.55], [this.themeGradEnd, 1.0]]
      })
      .onClick(() => this.openAssetsTab())
    } else {
      Column({ space: 6 }) {
        Row({ space: 5 }) {
          Image(IconRegistry.resolveMedia(IconRegistry.TAB_ASSETS_FILL))
            .width(14)
            .height(14)
            .objectFit(ImageFit.Contain)
            .fillColor('#E6FFFFFF')
          Text('净资产')
            .fontSize(12)
            .fontColor('#E6FFFFFF')
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Text(this.netWorthText)
          .fontSize(19)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')

        Blank()

        Column({ space: 2 }) {
          Text(`总资产 ${this.totalAssetsText}`)
            .fontSize(10)
            .fontColor('#E4FFF6')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(`总负债 ${this.totalLiabilitiesText}`)
            .fontSize(10)
            .fontColor('#FFE0E3')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .padding(14)
      .linearGradient({
        direction: GradientDirection.RightBottom,
        colors: [[this.themeGradStart, 0.0], [this.themeGradMid, 0.55], [this.themeGradEnd, 1.0]]
      })
      .onClick(() => this.openAssetsTab())
    }
  }
}
