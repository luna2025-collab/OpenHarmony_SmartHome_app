// CustomerServicePage - 在线客服
import { router, promptAction } from '@kit.ArkUI';
import { getThemeTokens, ThemeTokens } from '../../common/DesignTokens';

interface ChatMessage {
  id: number
  content: string
  isFromMe: boolean
  time: string
}

@Entry
@Component
struct CustomerServicePage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State messages: ChatMessage[] = [
    { id: 0, content: '您好，欢迎使用智能家居客服！有什么可以帮助您的？', isFromMe: false, time: '14:30' }
  ]
  @State inputText: string = ''
  @State messageIdCounter: number = 1

  private scroller: Scroller = new Scroller()

  private quickQuestions: string[] = [
    '设备无法配网', '如何创建场景', '摄像头无法查看', '定时任务不生效'
  ]

  build() {
    Column() {
      this.TitleBarBuilder()
      Scroll(this.scroller) {
        Column() {
          Column() {
            Circle()
              .width(44)
              .height(44)
              .fill('#A67C52')
            Text('智能家居客服')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor('#3D362E')
              .margin({ top: 8 })
            Text('在线客服 · 工作日 9:00-18:00')
              .fontSize(12)
              .fontColor('#8C7F70')
              .margin({ top: 4 })
          }
          .width('100%')
          .padding({ top: 20, bottom: 16 })
          .alignItems(HorizontalAlign.Center)
          ForEach(this.messages, (msg: ChatMessage) => {
            this.MessageBubbleBuilder(msg)
          }, (msg: ChatMessage) => msg.id.toString())
          if (this.messages.length <= 1) {
            Column() {
              Text('猜你想问：')
                .fontSize(13)
                .fontColor('#8C7F70')
                .width('100%')
                .margin({ top: 16, bottom: 10 })
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(this.quickQuestions, (question: string) => {
                  Text(question)
                    .fontSize(13)
                    .fontColor('#5F9E8C')
                    .padding({ left: 14, right: 14, top: 8, bottom: 8 })
                    .backgroundColor('#D9CFC1')
                    .borderRadius(16)
                    .margin({ right: 8, bottom: 8 })
                    .onClick(() => { this.sendMessage(question) })
                }, (question: string) => question)
              }
              .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }
        .width('100%')
        .padding({ left: 14, right: 14 })
      }
      .scrollable(ScrollDirection.Vertical)
      .scrollBar(BarState.Off)
      .layoutWeight(1)
      .width('100%')
      .edgeEffect(EdgeEffect.Spring)
      Row() {
        TextInput({ text: this.inputText, placeholder: '输入您的问题...' })
          .fontSize(15)
          .layoutWeight(1)
          .backgroundColor(Color.White)
          .borderRadius(20)
          .padding({ left: 16, right: 16, top: 8, bottom: 8 })
          .maxLength(200)
          .onChange((value: string) => { this.inputText = value })
        Text('发送')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.inputText.trim().length > 0 ? '#5F9E8C' : '#D9CFC1')
          .margin({ left: 10 })
          .onClick(() => {
            const text = this.inputText.trim()
            if (text.length > 0) {
              this.sendMessage(text)
            }
          })
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 10, bottom: 20 })
      .backgroundColor(Color.White)
      .border({ width: { top: 0.5 }, color: '#D9CFC1' })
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
      Text('在线客服').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
      Text('☎').fontSize(20).fontColor(this.t().wood).padding({ left: 8, right: 4 })
        .onClick(() => {
          promptAction.showToast({ message: '客服热线: 400-888-9999', duration: 3000 })
        })
    }
    .width('100%')
    .padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  MessageBubbleBuilder(msg: ChatMessage) {
    Row() {
      if (msg.isFromMe) {
        Blank()
      }
      Column() {
        Text(msg.content)
          .fontSize(15)
          .fontColor(msg.isFromMe ? Color.White : '#3D362E')
          .padding(12)
          .borderRadius(12)
          .backgroundColor(msg.isFromMe ? '#A67C52' : Color.White)
          .constraintSize({ maxWidth: '75%' })
        Text(msg.time)
          .fontSize(11)
          .fontColor('#8C7F70')
          .margin({ top: 4 })
      }
      .alignItems(msg.isFromMe ? HorizontalAlign.End : HorizontalAlign.Start)
      if (!msg.isFromMe) {
        Blank()
      }
    }
    .width('100%')
    .margin({ top: 8, bottom: 4 })
  }

  sendMessage(content: string): void {
    const now = new Date()
    const timeStr = now.getHours().toString().padStart(2, '0') + ':' +
      now.getMinutes().toString().padStart(2, '0')
    const userMsg: ChatMessage = {
      id: this.messageIdCounter++,
      content: content,
      isFromMe: true,
      time: timeStr
    }
    this.messages = [...this.messages, userMsg]
    this.inputText = ''
    setTimeout(() => {
      const replyMsg: ChatMessage = {
        id: this.messageIdCounter++,
        content: this.getAutoReply(content),
        isFromMe: false,
        time: timeStr
      }
      this.messages = [...this.messages, replyMsg]
      this.scroller.scrollEdge(Edge.Bottom)
    }, 1000)
  }

  getAutoReply(question: string): string {
    if (question.includes('配网')) {
      return '关于配网问题：1. 确保设备处于配网模式（指示灯快闪）2. 打开App进入"添加设备"3. 选择对应设备类型并输入Wi-Fi密码4. 仅支持2.4GHz Wi-Fi。如仍有问题，可查看"常见问题"获取更多帮助。'
    } else if (question.includes('场景')) {
      return '在"场景"页面点击"+ 创建场景"，可以设置触发条件和执行动作。支持手动执行、定时触发和基于设备状态自动触发三种方式。'
    } else if (question.includes('摄像头')) {
      return '摄像头无法查看的常见原因：1. 设备离线（检查电源和网络）2. 网络延迟（切换至流畅画质）3. App权限不足（检查摄像头权限）。建议重启摄像头后重试。'
    } else if (question.includes('定时')) {
      return '定时任务不生效？请检查：1. 定时任务开关是否已开启2. 设备是否在线3. 时间设置是否正确（24小时制）4. App是否有后台运行权限'
    } else {
      return '感谢您的咨询，正在为您转接人工客服，请稍候...（工作时间：工作日 9:00-18:00）您也可以拨打客服热线：400-888-9999'
    }
  }
}
