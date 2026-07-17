// SecurityAlertPage - 安防告警
import { router, promptAction } from '@kit.ArkUI';
import { getThemeTokens, ThemeTokens } from '../../common/DesignTokens';

interface AlertRecord {
  id: number
  type: string
  device: string
  location: string
  time: string
  isRead: boolean
  level: 'high' | 'normal'
}

@Entry
@Component
struct SecurityAlertPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State alerts: AlertRecord[] = [
    { id: 1, type: '移动侦测', device: '客厅摄像头', location: '客厅', time: '2025-06-10 14:32', isRead: false, level: 'high' },
    { id: 2, type: '门窗异常开合', device: '大门传感器', location: '大门', time: '2025-06-10 12:15', isRead: false, level: 'high' },
    { id: 3, type: '移动侦测', device: '阳台摄像头', location: '阳台', time: '2025-06-09 22:48', isRead: true, level: 'normal' },
    { id: 4, type: '门窗异常开合', device: '窗户传感器', location: '卧室', time: '2025-06-09 18:30', isRead: true, level: 'normal' },
    { id: 5, type: '移动侦测', device: '门口摄像头', location: '门口', time: '2025-06-08 09:22', isRead: true, level: 'normal' }
  ]

  @State showFilterMenu: boolean = false

  get unreadCount(): number {
    let count = 0
    for (let i = 0; i < this.alerts.length; i++) {
      if (!this.alerts[i].isRead) {
        count++
      }
    }
    return count
  }

  build() {
    Column() {
      this.TitleBarBuilder()
      Row() {
        Row() {
          Text('全部告警')
            .fontSize(14)
            .fontColor('#5F9E8C')
        }
        .onClick(() => { this.showFilterMenu = !this.showFilterMenu })
        Blank()
        Text('全部已读')
          .fontSize(13)
          .fontColor('#5F9E8C')
          .onClick(() => { this.markAllRead() })
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 12, bottom: 8 })
      Scroll() {
        Column() {
          ForEach(this.alerts, (alert: AlertRecord) => {
            this.AlertCardBuilder(alert)
          }, (alert: AlertRecord) => alert.id.toString())
        }
        .width('100%')
      }
      .scrollable(ScrollDirection.Vertical)
      .scrollBar(BarState.Off)
      .layoutWeight(1)
      .width('100%')
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('‹').fontSize(28).fontColor(this.t().textPri).padding({ right: 8 })
        .onClick(() => { router.back() })
      Text('安防告警').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
    }
    .width('100%')
    .padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  AlertCardBuilder(alert: AlertRecord) {
    Row() {
      Column()
        .width(4)
        .height('100%')
        .backgroundColor(alert.level === 'high' ? '#FA2A2D' : '#FAAD14')
        .borderRadius(2)
      Column() {
        Row() {
          Text(alert.type)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(alert.isRead ? '#8C7F70' : '#3D362E')
          if (!alert.isRead) {
            Circle({ width: 8, height: 8 })
              .fill('#FA2A2D')
              .margin({ left: 6 })
          }
          Blank()
          Text(alert.time)
            .fontSize(12)
            .fontColor('#8C7F70')
        }
        .width('100%')
        Row() {
          Text(alert.device)
            .fontSize(13)
            .fontColor(alert.isRead ? '#B0A697' : '#8C7F70')
          Text('· ' + alert.location)
            .fontSize(13)
            .fontColor(alert.isRead ? '#B0A697' : '#8C7F70')
            .margin({ left: 4 })
        }
        .width('100%')
        .margin({ top: 6 })
      }
      .layoutWeight(1)
      .padding({ left: 12, right: 14, top: 14, bottom: 14 })
    }
    .width('100%')
    .height(76)
    .margin({ left: 18, right: 18, top: 8 })
    .borderRadius(12)
    .backgroundColor(Color.White)
    .clip(true)
    .onClick(() => { this.readAlert(alert) })
  }

  markAllRead(): void {
    const newAlerts: AlertRecord[] = []
    for (let i = 0; i < this.alerts.length; i++) {
      const a = this.alerts[i]
      newAlerts.push({
        id: a.id,
        type: a.type,
        device: a.device,
        location: a.location,
        time: a.time,
        isRead: true,
        level: a.level
      })
    }
    this.alerts = newAlerts
    promptAction.showToast({ message: '已全部标记为已读', duration: 2000 })
  }

  readAlert(alert: AlertRecord): void {
    if (!alert.isRead) {
      const newAlerts: AlertRecord[] = []
      for (let i = 0; i < this.alerts.length; i++) {
        const a = this.alerts[i]
        newAlerts.push({
          id: a.id,
          type: a.type,
          device: a.device,
          location: a.location,
          time: a.time,
          isRead: a.id === alert.id ? true : a.isRead,
          level: a.level
        })
      }
      this.alerts = newAlerts
    }
    promptAction.showToast({ message: '查看详情: ' + alert.type + ' - ' + alert.device, duration: 2000 })
  }
}
