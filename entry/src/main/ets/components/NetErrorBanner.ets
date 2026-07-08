// components/NetErrorBanner.ets
// 网络错误横幅:在 HomePage 等页面顶部展示
import { NetState, NetErrorInfo, friendlyErrorMessage } from '../common/NetState';

@Component
export struct NetErrorBanner {
  @State visible: boolean = false;
  @State error: NetErrorInfo | null = null;
  @State retrying: boolean = false;
  public onRetry: () => void = () => {};

  aboutToAppear() {
    NetState.subscribe((err) => {
      this.error = err;
      this.visible = err !== null;
    });
  }

  build() {
    if (this.visible && this.error) {
      Row() {
        Text('⚠')
          .fontSize(16)
          .fontColor('#FA2A2D')
        Column() {
          Text('网络异常').fontSize(13).fontWeight(FontWeight.Medium).fontColor('#FA2A2D')
          Text(friendlyErrorMessage(this.error.message))
            .fontSize(11)
            .fontColor('#A05050')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 10 })
        .layoutWeight(1)

        if (this.retrying) {
          LoadingProgress().width(18).height(18).color('#FA2A2D')
        } else {
          Text('重试')
            .fontSize(12)
            .fontColor('#FA2A2D')
            .fontWeight(FontWeight.Medium)
            .padding({ left: 10, right: 4 })
            .onClick(() => {
              this.retrying = true;
              this.onRetry();
              setTimeout(() => { this.retrying = false; }, 1500);
            })
        }
      }
      .width('92%')
      .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      .margin({ left: 16, right: 16, top: 8 })
      .borderRadius(12)
      .backgroundColor('#FBE3E4')
      .alignItems(VerticalAlign.Center)
    }
  }
}
