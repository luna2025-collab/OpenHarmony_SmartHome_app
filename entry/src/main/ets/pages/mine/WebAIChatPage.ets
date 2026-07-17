// pages/WebAIChatPage.ets
// AI 智能问答 - Web组件嵌入模式
import { router } from '@kit.ArkUI';
import { webview } from '@kit.ArkWeb';

@Entry
@Component
struct WebAIChatPage {
  private webController: webview.WebviewController = new webview.WebviewController();
  
  build() {
    Column() {
      // 标题栏 - 确保返回按钮可点击
      Row() {
        Text('‹')
          .fontSize(28)
          .fontColor('#333333')
          .padding({ right: 8 })
          .onClick(() => { 
            console.info('返回按钮点击');
            router.back(); 
          })
        Text('AI智能问答')
          .fontSize(16)
          .fontWeight(500)
          .fontColor('#333333')
          .padding({ left: 8 })
      }
      .width('100%')
      .height(60)
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .backgroundColor('#FFFFFF')
      .border({ width: { top: 0.5 }, color: '#E0E0E0' })

      // Web组件 - 最简可用配置 + 基础调试
      Web({
        src: 'http://112.74.164.139:8888/chat/ca2f81cae90f8654',
        controller: this.webController
      })
      .javaScriptAccess(true)
      .domStorageAccess(true)
      .zoomAccess(true)
      .width('100%')
      .height('90%')
      // 添加基础调试：确保组件被创建
      .onPageBegin(() => {
        console.info('✅ Web组件已创建，开始加载...');
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
  }
}