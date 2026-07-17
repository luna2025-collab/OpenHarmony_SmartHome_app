// pages/JoinHomePage.ets
// 通过邀请码加入家庭
import { router, promptAction } from '@kit.ArkUI';
import { UserApi } from '../api/UserApi';
import { HomeMemberApi } from '../api/HomeMemberApi';
import { getThemeTokens, ThemeTokens } from '../common/DesignTokens';

@Entry
@Component
struct JoinHomePage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State homeId: string = '';
  @State code: string = '';
  @State isSubmitting: boolean = false;
  @State errorMsg: string = '';
  @State idFocus: boolean = false;
  @State codeFocus: boolean = false;
  private memberApi: HomeMemberApi = new HomeMemberApi();
  private userApi: UserApi = new UserApi();

  private async handleJoin() {
    this.errorMsg = '';
    if (!this.homeId.trim() || !this.code.trim()) {
      this.errorMsg = '请输入家庭 ID 和邀请码';
      return;
    }
    this.isSubmitting = true;
    try {
      const homeId = Number(this.homeId);
      const result = await this.memberApi.joinByCode(homeId, this.code.toUpperCase());
      promptAction.showToast({ message: `已加入 ${result.homeName}` });
      // 刷新家庭列表
      router.back();
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      this.errorMsg = msg;
    } finally {
      this.isSubmitting = false;
    }
  }

  build() {
    Column() {
      this.TitleBarBuilder()
      Scroll() {
        Column() {
          this.HintBuilder()
          this.InputRow('🏠 家庭 ID', this.homeId, (v: string) => { this.homeId = v.replace(/[^0-9]/g, ''); },
            this.idFocus, () => { this.idFocus = true; this.codeFocus = false; },
            () => { this.idFocus = false; }, InputType.Number)
          this.InputRow('🔑 邀请码', this.code, (v: string) => { this.code = v.toUpperCase(); },
            this.codeFocus, () => { this.codeFocus = true; this.idFocus = false; },
            () => { this.codeFocus = false; }, InputType.Normal)
          if (this.errorMsg) {
            Row() {
              Text('⚠').fontSize(12).fontColor(this.t().danger)
              Text(this.errorMsg).fontSize(13).fontColor(this.t().danger).margin({ left: 6 })
            }.width('100%').padding({ left: 28, top: 4 })
          }
          Button(this.isSubmitting ? '加入中...' : '加入家庭')
            .width('88%').height(48)
            .fontSize(16).fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .backgroundColor(this.isSubmitting ? this.t().woodSoft : this.t().wood)
            .borderRadius(24)
            .margin({ top: 28 })
            .enabled(!this.isSubmitting)
            .onClick(() => { this.handleJoin(); })
        }
        .width('100%').padding({ top: 16 })
      }
      .layoutWeight(1).scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
    }
    .width('100%').height('100%').backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('‹').fontSize(28).fontColor(this.t().textPri).padding({ right: 8 })
        .onClick(() => { router.back(); })
      Text('加入家庭').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  HintBuilder() {
    Row() {
      Text('✉').fontSize(28)
      Column() {
        Text('输入房主提供的家庭 ID 与邀请码')
          .fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Text('邀请码由房主在「成员管理」中生成,有效期 24 小时。')
          .fontSize(12).fontColor(this.t().textSec).margin({ top: 6 })
      }
      .alignItems(HorizontalAlign.Start).margin({ left: 14 }).layoutWeight(1)
    }
    .width('100%').padding({ left: 20, right: 20, top: 16, bottom: 16 })
    .margin({ left: 16, right: 16 })
    .borderRadius(16).backgroundColor(this.t().cardWhite)
  }

  @Builder
  InputRow(label: string, value: string, onChange: (v: string) => void,
    focused: boolean, onFocus: () => void, onBlur: () => void, type: InputType) {
    Row() {
      Text(label).fontSize(13).fontColor(this.t().textSec).width(96)
      TextInput({ text: value, placeholder: '请输入' })
        .type(type).fontSize(15).fontColor(this.t().textPri)
        .layoutWeight(1)
        .backgroundColor(Color.Transparent).border({ width: 0 })
        .onChange(onChange)
        .onFocus(onFocus)
        .onBlur(onBlur)
    }
    .width('100%').height(54).borderRadius(14)
    .backgroundColor(this.t().inputBg)
    .border({ width: focused ? 1 : 0, color: this.t().gold })
    .padding({ left: 16, right: 12 })
    .margin({ left: 28, right: 28, top: 14 })
  }
}
