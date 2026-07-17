// ThemePushPage - 主题与推送
import { router, promptAction } from '@kit.ArkUI';
import { getThemeTokens, ThemeTokens } from '../../common/DesignTokens';

@Entry
@Component
struct ThemePushPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State isDarkMode: boolean = false
  @State pushEnabled: boolean = true
  @State deviceAlertEnabled: boolean = true
  @State sceneAlertEnabled: boolean = true
  @State systemAlertEnabled: boolean = false

  build() {
    Column() {
      this.TitleBarBuilder()
      Scroll() {
        Column() {
          Text('主题设置')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor('#3D362E')
            .width('100%')
            .padding({ left: 4, top: 20, bottom: 10 })
          Row() {
            Column() {
              Text('深色模式')
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor('#3D362E')
              Text('开启后使用深色主题')
                .fontSize(12)
                .fontColor('#8C7F70')
                .margin({ top: 3 })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.isDarkMode })
              .onChange((isOn: boolean) => {
                this.isDarkMode = isOn
                promptAction.showToast({
                  message: isOn ? '已切换为深色模式' : '已切换为浅色模式',
                  duration: 2000
                })
              })
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 14, bottom: 14 })
          .borderRadius(12)
          .backgroundColor(Color.White)
          Text('消息通知')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor('#3D362E')
            .width('100%')
            .padding({ left: 4, top: 20, bottom: 10 })
          Column() {
            this.ToggleItem('消息推送', '接收智能家居消息通知', this.pushEnabled,
              (isOn: boolean) => { this.pushEnabled = isOn })
            Divider().strokeWidth(0.5).color('#EFEBE4').margin({ left: 20, right: 20 })
            this.ToggleItem('设备告警', '设备异常、离线通知', this.deviceAlertEnabled,
              (isOn: boolean) => { this.deviceAlertEnabled = isOn })
            Divider().strokeWidth(0.5).color('#EFEBE4').margin({ left: 20, right: 20 })
            this.ToggleItem('安防告警', '移动侦测、门窗异常通知', this.sceneAlertEnabled,
              (isOn: boolean) => { this.sceneAlertEnabled = isOn })
            Divider().strokeWidth(0.5).color('#EFEBE4').margin({ left: 20, right: 20 })
            this.ToggleItem('系统通知', '版本更新、活动推送', this.systemAlertEnabled,
              (isOn: boolean) => { this.systemAlertEnabled = isOn })
          }
          .borderRadius(12)
          .backgroundColor(Color.White)
          .width('100%')
        }
        .width('100%')
        .padding({ left: 18, right: 18 })
      }
      .scrollable(ScrollDirection.Vertical)
      .scrollBar(BarState.Off)
      .layoutWeight(1)
      .width('100%')
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F9F7F2')
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('<')
        .fontSize(24)
        .fontColor(Color.White)
        .margin({ right: 8 })
        .onClick(() => { router.back() })
      Text('主题与推送')
        .fontSize(18)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.t().textPri)
      Blank()
    }
    .width('100%')
    .padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  ToggleItem(label: string, desc: string, isOn: boolean, onChange: (isOn: boolean) => void) {
    Row() {
      Column() {
        Text(label)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor('#3D362E')
        Text(desc)
          .fontSize(12)
          .fontColor('#8C7F70')
          .margin({ top: 3 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: isOn })
        .onChange(onChange)
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 14, bottom: 14 })
  }
}
