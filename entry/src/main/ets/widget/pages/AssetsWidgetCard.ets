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
  @LocalStorageProp('acc1Icon') acc1Icon: string = '💳';
  @LocalStorageProp('acc1Balance') acc1Balance: string = '';
  @LocalStorageProp('acc2Name') acc2Name: string = '';
  @LocalStorageProp('acc2Icon') acc2Icon: string = '💳';
  @LocalStorageProp('acc2Balance') acc2Balance: string = '';
  @LocalStorageProp('acc3Name') acc3Name: string = '';
  @LocalStorageProp('acc3Icon') acc3Icon: string = '💳';
  @LocalStorageProp('acc3Balance') acc3Balance: string = '';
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

  @Builder
  private buildAccountMiniRow(icon: string, name: string, balance: string) {
    Row({ space: 6 }) {
      Text(icon).fontSize(13)
      Text(name)
        .fontSize(11)
        .fontColor('#E2E8F0')
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(balance)
        .fontSize(11)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .maxLines(1)
    }
    .width('100%')
    .padding({ left: 8, right: 8, top: 4, bottom: 4 })
    .borderRadius(8)
    .backgroundColor('#1EFFFFFF')
    .alignItems(VerticalAlign.Center)
  }

  build() {
    if (this.isWide) {
      Row({ space: 12 }) {
        // 左侧：净资产与总资产/负债
        Column({ space: 4 }) {
          Row({ space: 4 }) {
            Text('💳').fontSize(13)
            Text('净资产')
              .fontSize(12)
              .fontColor('#CBD5E1')
          }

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
            .fontColor('#A7F3D0')
            .maxLines(1)
          Text(`负债 ${this.totalLiabilitiesText} · ${this.accountCount}账户`)
            .fontSize(10)
            .fontColor('#FECACA')
            .maxLines(1)
        }
        .layoutWeight(1)
        .height('100%')
        .alignItems(HorizontalAlign.Start)

        // 右侧：前 3 个核心账户余额
        Column({ space: 5 }) {
          if (this.acc1Name.length > 0) {
            this.buildAccountMiniRow(this.acc1Icon, this.acc1Name, this.acc1Balance)
          }
          if (this.acc2Name.length > 0) {
            this.buildAccountMiniRow(this.acc2Icon, this.acc2Name, this.acc2Balance)
          }
          if (this.acc3Name.length > 0) {
            this.buildAccountMiniRow(this.acc3Icon, this.acc3Name, this.acc3Balance)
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
        colors: [['#0F172A', 0.0], ['#1E3A5F', 0.6], ['#0F766E', 1.0]]
      })
      .onClick(() => this.openAssetsTab())
    } else {
      Column({ space: 6 }) {
        Row({ space: 4 }) {
          Text('💳').fontSize(13)
          Text('净资产')
            .fontSize(12)
            .fontColor('#CBD5E1')
        }
        .width('100%')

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
            .fontColor('#A7F3D0')
            .maxLines(1)
          Text(`总负债 ${this.totalLiabilitiesText}`)
            .fontSize(10)
            .fontColor('#FECACA')
            .maxLines(1)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .padding(14)
      .linearGradient({
        direction: GradientDirection.RightBottom,
        colors: [['#0F172A', 0.0], ['#1E3A5F', 0.6], ['#0F766E', 1.0]]
      })
      .onClick(() => this.openAssetsTab())
    }
  }
}
