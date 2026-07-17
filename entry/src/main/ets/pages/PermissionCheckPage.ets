// pages/PermissionCheckPage.ets
// 权限检查页面（简化版）
import { router, promptAction } from '@kit.ArkUI';

@Entry
@Component
struct PermissionCheckPage {
  @State internetPermissionStatus: string = '未知';
  
  build() {
    Column() {
      Text('权限检查')
        .fontSize(24)
        .fontWeight(700)
        .margin({ top: 20 })
      
      Text('网络权限状态:')
        .fontSize(16)
        .margin({ top: 20 })
      
      Text(this.internetPermissionStatus)
        .fontSize(18)
        .fontColor('#666666')
        .margin({ top: 10 })
      
      Text('AI智能问答服务地址:')
        .fontSize(16)
        .margin({ top: 20 })
      
      Text('http://localhost:8080/chat/51213a2fb402e422?mode=mobile')
        .fontSize(14)
        .fontColor('#666666')
        .margin({ top: 10 })
      
      Button('返回')
        .width(200)
        .height(48)
        .onClick(() => {
          router.back();
        })
        .margin({ top: 30 })
    }
    .width('100%')
    .height('100%')
    .padding(20)
    .backgroundColor('#F5F5F5')
  }
}