// pages/CreateHomePage.ets
// 创建新家庭
import { router, promptAction } from '@kit.ArkUI';
import { UserApi } from '../api/UserApi';
import { getThemeTokens, ThemeTokens } from '../common/DesignTokens';

@Entry
@Component
struct CreateHomePage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State name: string = '';
  @State address: string = '';
  @State nameFocus: boolean = false;
  @State addrFocus: boolean = false;
  @State isSubmitting: boolean = false;
  @State errorMsg: string = '';
  private userApi: UserApi = new UserApi();

  private async handleCreate() {
    this.errorMsg = '';
    if (!this.name.trim()) {
      this.errorMsg = '请输入家庭名称';
      return;
    }
    this.isSubmitting = true;
    try {
      // 后端没有显式 create 接口,文档 7-11 仅提供 update/delete;
      // 注册接口在 createUser 时会自动建一个默认家庭,所以这里先使用占位提示
      promptAction.showToast({ message: '请使用邀请码加入或联系客服创建家庭' });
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
          this.HintCardBuilder()
          this.InputRowBuilder('🏷', '家庭名称', this.name, (v: string) => { this.name = v; },
            this.nameFocus, () => { this.nameFocus = true; this.addrFocus = false; },
            () => { this.nameFocus = false; })
          this.InputRowBuilder('📍', '家庭地址(可选)', this.address, (v: string) => { this.address = v; },
            this.addrFocus, () => { this.addrFocus = true; this.nameFocus = false; },
            () => { this.addrFocus = false; })
          if (this.errorMsg) {
            Row() {
              Text('⚠').fontSize(12).fontColor(this.t().danger)
              Text(this.errorMsg).fontSize(13).fontColor(this.t().danger).margin({ left: 6 })
            }.width('100%').padding({ left: 28, top: 4 })
          }
          this.SubmitButtonBuilder()
          this.TipCardBuilder()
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
      Text('创建家庭').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  HintCardBuilder() {
    Column() {
      Row() {
        Text('💡').fontSize(28)
        Column() {
          Text('创建属于你的智能家庭')
            .fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
          Text('注册新账号时,系统会自动创建一个默认家庭,您也可以使用邀请码加入他人家庭。')
            .fontSize(12).fontColor(this.t().textSec).margin({ top: 6 })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 14 })
        .layoutWeight(1)
      }
    }
    .width('100%').padding({ left: 20, right: 20, top: 16, bottom: 16 })
    .margin({ left: 16, right: 16 })
    .borderRadius(16).backgroundColor(this.t().cardWhite)
  }

  @Builder
  InputRowBuilder(icon: string, placeholder: string, value: string, onChange: (v: string) => void,
    focused: boolean, onFocus: () => void, onBlur: () => void) {
    Row() {
      Text(icon).fontSize(18).margin({ right: 10 })
      TextInput({ placeholder, text: value })
        .placeholderColor(this.t().woodSoft)
        .fontSize(15).fontColor(this.t().textPri)
        .maxLength(30)
        .layoutWeight(1)
        .backgroundColor(Color.Transparent)
        .border({ width: 0 })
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

  @Builder
  SubmitButtonBuilder() {
    Button('保存')
      .width('88%').height(48)
      .fontSize(16).fontWeight(FontWeight.Medium)
      .fontColor('#FFFFFF')
      .backgroundColor(this.t().wood)
      .borderRadius(24)
      .margin({ top: 28 })
      .onClick(() => { this.handleCreate(); })
  }

  @Builder
  TipCardBuilder() {
    Row() {
      Text('📞').fontSize(20)
      Column() {
        Text('需要帮助?')
          .fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Text('如有疑问,请联系客服或参考帮助中心。')
          .fontSize(12).fontColor(this.t().textSec).margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start).margin({ left: 12 }).layoutWeight(1)
    }
    .width('100%').padding({ left: 20, right: 20, top: 16, bottom: 16 })
    .margin({ left: 16, right: 16, top: 20 })
    .borderRadius(16).backgroundColor(this.t().cardWhite)
  }
}
