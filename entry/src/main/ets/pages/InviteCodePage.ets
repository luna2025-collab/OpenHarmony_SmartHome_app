// pages/InviteCodePage.ets
// 房主生成邀请码
import { router, promptAction } from '@kit.ArkUI';
import { HomeMemberApi } from '../api/HomeMemberApi';
import { C } from '../common/DesignTokens';

interface InviteCodeParams {
  homeId?: number;
  homeName?: string;
}

@Entry
@Component
struct InviteCodePage {
  @State homeId: number = 0;
  @State homeName: string = '';
  @State code: string = '';
  @State generatedAt: string = '';
  @State isLoading: boolean = false;
  private memberApi: HomeMemberApi = new HomeMemberApi();

  aboutToAppear() {
    const params = router.getParams() as InviteCodeParams | undefined;
    if (params) {
      this.homeId = params.homeId ?? 0;
      this.homeName = params.homeName ?? '';
    }
  }

  private async generate() {
    if (this.homeId <= 0) {
      promptAction.showToast({ message: '缺少家庭信息' });
      return;
    }
    this.isLoading = true;
    try {
      this.code = await this.memberApi.generateCode(this.homeId);
      this.generatedAt = this.formatNow();
      promptAction.showToast({ message: '邀请码已生成' });
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
    } finally {
      this.isLoading = false;
    }
  }

  private formatNow(): string {
    const d = new Date();
    const pad = (n: number) => n < 10 ? '0' + n : '' + n;
    return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
  }

  build() {
    Column() {
      this.TitleBarBuilder()
      Scroll() {
        Column() {
          this.HomeCardBuilder()
          if (this.code) {
            this.CodeCardBuilder()
          } else {
            this.EmptyCodeBuilder()
          }
          Button(this.isLoading ? '生成中...' : (this.code ? '🔄 重新生成' : '✨ 生成邀请码'))
            .width('88%').height(50)
            .fontSize(16).fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .backgroundColor(this.isLoading ? C.woodSoft : C.wood)
            .borderRadius(25)
            .margin({ top: 24 })
            .enabled(!this.isLoading)
            .onClick(() => { this.generate(); })
          Text('提示:邀请码过期后,需要重新生成。')
            .fontSize(12).fontColor(C.textSec).margin({ top: 14 })
        }
        .width('100%').padding({ top: 16, bottom: 32 })
        .alignItems(HorizontalAlign.Center)
      }
      .layoutWeight(1).scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
    }
    .width('100%').height('100%').backgroundColor(C.bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('‹').fontSize(28).fontColor(C.textPri).padding({ right: 8 })
        .onClick(() => { router.back(); })
      Text('邀请家人').fontSize(18).fontWeight(FontWeight.Medium).fontColor(C.textPri)
      Blank()
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(C.cardWhite)
  }

  @Builder
  HomeCardBuilder() {
    Row() {
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(44).height(44).fill(C.wood)
        Text('🏠').fontSize(22)
      }
      Column() {
        Text(this.homeName).fontSize(15).fontWeight(FontWeight.Bold).fontColor(C.textPri)
        Text(`家庭 ID: ${this.homeId}`).fontSize(12).fontColor(C.textSec).margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start).margin({ left: 12 }).layoutWeight(1)
    }
    .width('92%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .borderRadius(16).backgroundColor(C.cardWhite)
  }

  @Builder
  CodeCardBuilder() {
    Column() {
      Text('邀请码').fontSize(13).fontColor(C.textSec).letterSpacing(1)
      Text(this.code)
        .fontSize(38).fontWeight(FontWeight.Bold)
        .fontColor(C.wood).letterSpacing(8)
        .margin({ top: 16 })
      Row().width(80).height(1.5).backgroundColor(C.gold)
        .borderRadius(1).margin({ top: 14, bottom: 14 })
      Text(`生成于 ${this.generatedAt}`).fontSize(11).fontColor(C.textSec)
      Button('复制邀请码')
        .height(36).fontSize(13)
        .fontColor(C.wood).backgroundColor(C.woodLight)
        .borderRadius(18)
        .padding({ left: 20, right: 20 })
        .margin({ top: 14 })
        .onClick(() => {
          promptAction.showToast({ message: '已复制 ' + this.code });
        })
    }
    .width('92%').padding({ top: 28, bottom: 28 })
    .borderRadius(20)
    .backgroundColor(C.cardWhite)
    .alignItems(HorizontalAlign.Center)
    .margin({ top: 16 })
    .shadow({ radius: 16, color: C.shadowLight, offsetX: 0, offsetY: 4 })
  }

  @Builder
  EmptyCodeBuilder() {
    Column() {
      Text('🎫').fontSize(64).opacity(0.5)
      Text('尚未生成邀请码').fontSize(14).fontColor(C.textSec).margin({ top: 12 })
      Text('点击下方按钮生成 6 位邀请码').fontSize(12).fontColor(C.textTert).margin({ top: 4 })
    }
    .width('92%').padding({ top: 50, bottom: 50 })
    .borderRadius(20)
    .backgroundColor(C.cardWhite)
    .alignItems(HorizontalAlign.Center)
    .margin({ top: 16 })
  }
}
