// MonitorPreviewPage - 监控预览
import { router, promptAction } from '@kit.ArkUI';
import { getThemeTokens, ThemeTokens } from '../../common/DesignTokens';

interface CameraInfo {
  id: number
  name: string
  room: string
  isOnline: boolean
  isRecording: boolean
}

@Entry
@Component
struct MonitorPreviewPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State cameras: CameraInfo[] = [
    { id: 1, name: '客厅摄像头', room: '客厅', isOnline: true, isRecording: false },
    { id: 2, name: '门口摄像头', room: '门口', isOnline: true, isRecording: true },
    { id: 3, name: '阳台摄像头', room: '阳台', isOnline: false, isRecording: false }
  ]
  @State selectedCameraIndex: number = 0

  build() {
    Column() {
      this.TitleBarBuilder()
      Column() {
        Stack() {
          Column() {
            Text('实时监控画面')
              .fontSize(14)
              .fontColor(Color.White)
            Text(this.cameras[this.selectedCameraIndex].name)
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .margin({ top: 8 })
            Row() {
              Circle({ width: 8, height: 8 })
                .fill(this.cameras[this.selectedCameraIndex].isOnline ? '#5F9E8C' : '#FA2A2D')
              Text(this.cameras[this.selectedCameraIndex].isOnline ? '在线' : '离线')
                .fontSize(12)
                .fontColor(this.cameras[this.selectedCameraIndex].isOnline ? '#5F9E8C' : '#FA2A2D')
                .margin({ left: 4 })
            }
            .margin({ top: 8 })
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#3D362E')
          .borderRadius(12)
          if (this.cameras[this.selectedCameraIndex].isRecording) {
            Row() {
              Circle({ width: 8, height: 8 }).fill('#FA2A2D')
              Text('REC').fontSize(12).fontColor('#FA2A2D').margin({ left: 4 })
            }
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .backgroundColor('rgba(0,0,0,0.6)')
            .borderRadius(4)
            .position({ x: 12, y: 12 })
          }
        }
        .width('100%')
        .height(220)
        Row() {
          Button('截图')
            .fontSize(14)
            .backgroundColor('#A67C52')
            .borderRadius(20)
            .height(36)
            .padding({ left: 20, right: 20 })
            .onClick(() => {
              promptAction.showToast({ message: '截图已保存', duration: 2000 })
            })
          Button(this.cameras[this.selectedCameraIndex].isRecording ? '停止录像' : '开始录像')
            .fontSize(14)
            .backgroundColor('#A67C52')
            .borderRadius(20)
            .height(36)
            .padding({ left: 20, right: 20 })
            .onClick(() => {
              const newCameras: CameraInfo[] = []
              for (let i = 0; i < this.cameras.length; i++) {
                const c = this.cameras[i]
                newCameras.push({
                  id: c.id, name: c.name, room: c.room,
                  isOnline: c.isOnline,
                  isRecording: i === this.selectedCameraIndex ? !c.isRecording : c.isRecording
                })
              }
              this.cameras = newCameras
              promptAction.showToast({
                message: this.cameras[this.selectedCameraIndex].isRecording ? '开始录像' : '停止录像',
                duration: 2000
              })
            })
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceEvenly)
        .margin({ top: 14 })
      }
      .padding({ left: 18, right: 18, top: 14 })
      Scroll() {
        Column() {
          Text('摄像头列表')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor('#3D362E')
            .width('100%')
            .padding({ left: 4, top: 20, bottom: 8 })
          ForEach(this.cameras, (camera: CameraInfo, index: number) => {
            this.CameraListItem(camera, index)
          }, (camera: CameraInfo) => camera.id.toString())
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
    .backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('‹').fontSize(28).fontColor(this.t().textPri).padding({ right: 8 })
        .onClick(() => { router.back() })
      Text('监控预览').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
    }
    .width('100%')
    .padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  CameraListItem(camera: CameraInfo, index: number) {
    Row() {
      Column() {
        Text(camera.name)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor('#3D362E')
        Row() {
          Circle({ width: 6, height: 6 })
            .fill(camera.isOnline ? '#5F9E8C' : '#D9CFC1')
          Text(camera.isOnline ? '在线' : '离线')
            .fontSize(12)
            .fontColor(camera.isOnline ? '#5F9E8C' : '#8C7F70')
            .margin({ left: 4 })
          Text('· ' + camera.room)
            .fontSize(12)
            .fontColor('#8C7F70')
            .margin({ left: 6 })
        }
        .margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      if (camera.isRecording) {
        Row() {
          Circle({ width: 6, height: 6 }).fill('#FA2A2D')
          Text('录像中').fontSize(12).fontColor('#FA2A2D')
        }
      }
      Image($r('sys.media.ohos_ic_public_arrow_right'))
        .width(20)
        .height(20)
        .fillColor('#D9CFC1')
        .margin({ left: 8 })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 14, bottom: 14 })
    .borderRadius(12)
    .backgroundColor(this.selectedCameraIndex === index ? '#D9CFC1' : Color.White)
    .margin({ top: 8 })
    .onClick(() => { this.selectedCameraIndex = index })
  }
}
