// 设置页：全局默认摘要模式 + 大字体开关

@Component
export struct Settings {
  // 与 AppStorage 双向绑定，页面内修改会同步到全局
  @StorageLink('default_summary_mode') defaultMode: string = 'local';
  @StorageLink('large_font_mode') largeFont: boolean = false;

  getTitleFontSize(): number {
    return this.largeFont ? 24 : 20;
  }

  getBodyFontSize(): number {
    return this.largeFont ? 20 : 16;
  }

  aboutToAppear() {
    // EntryAbility 已初始化全局状态
  }

  build() {
    Column() {
      // 页面标题
      Text('设置')
        .fontSize(this.getTitleFontSize())
        .fontWeight(FontWeight.Bold)
        .fontColor('#333333')
        .height(56)
        .width('100%')
        .textAlign(TextAlign.Center)

      // 默认摘要模式选择卡片
      Column() {
        Text('默认摘要模式')
          .fontSize(this.getBodyFontSize())
          .fontColor('#333333')
          .width('100%')
          .margin({ bottom: 16})

        Column() {
          // 本地模式选项
          Row() {
            Radio({ value: 'local', group: 'summaryMode' })
              .checked(this.defaultMode === 'local')
              .height(24)
              .width(24)
              .onChange((isChecked: boolean) => {
                if (isChecked) {
                  this.defaultMode = 'local';
                }
              })

            Text('快速摘要（本地）')
              .fontSize(this.getBodyFontSize())
              .fontColor('#333333')
              .margin({ left: 8 })
          }
          .width('100%')
          .height(48)

          // AI 模式选项
          Row() {
            Radio({ value: 'api', group: 'summaryMode' })
              .checked(this.defaultMode === 'api')
              .height(24)
              .width(24)
              .onChange((isChecked: boolean) => {
                if (isChecked) {
                  this.defaultMode = 'api';
                }
              })

            Text('智能摘要（AI）')
              .fontSize(this.getBodyFontSize())
              .fontColor('#333333')
              .margin({ left: 8 })
          }
          .width('100%')
          .height(48)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .padding(16)
      .backgroundColor('#FFFFFF')
      .borderRadius(12)
      .margin({ left: 16, right: 16, top: 16 })
      .alignItems(HorizontalAlign.Start)

      // 大字体模式开关卡片
      Row() {
        Text('大字体模式')
          .fontSize(this.getBodyFontSize())
          .fontColor('#333333')
          .layoutWeight(1)

        Toggle({ type: ToggleType.Switch, isOn: this.largeFont })
          .selectedColor('#1890FF')
          .width(52)
          .height(28)
          .onChange((isOn: boolean) => {
            this.largeFont = isOn;
          })
      }
      .width('100%')
      .height(60)
      .padding({ left: 16, right: 16 })
      .backgroundColor('#FFFFFF')
      .borderRadius(12)
      .margin({ left: 16, right: 16, top: 16 })
      .justifyContent(FlexAlign.SpaceBetween)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
    .alignItems(HorizontalAlign.Start)
  }
}