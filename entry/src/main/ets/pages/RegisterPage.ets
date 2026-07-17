// pages/RegisterPage.ets
// 注册页
import { router, promptAction } from '@kit.ArkUI';
import { UserApi } from '../api/UserApi';
import { getThemeTokens, ThemeTokens } from '../common/DesignTokens';

@Entry
@Component
struct RegisterPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State account: string = '';
  @State phone: string = '';
  @State password: string = '';
  @State confirmPassword: string = '';
  @State isRegistering: boolean = false;
  @State errorMsg: string = '';
  @State accountFocus: boolean = false;
  @State phoneFocus: boolean = false;
  @State pwdFocus: boolean = false;
  @State cpwdFocus: boolean = false;

  private userApi: UserApi = new UserApi();

  private async handleRegister() {
    this.errorMsg = '';
    if (!this.account || !this.phone || !this.password || !this.confirmPassword) {
      this.errorMsg = '所有字段都不能为空';
      return;
    }
    if (this.phone.length !== 11 || !/^\d+$/.test(this.phone)) {
      this.errorMsg = '请输入 11 位手机号';
      return;
    }
    if (this.password.length < 6) {
      this.errorMsg = '密码至少 6 位';
      return;
    }
    if (this.password !== this.confirmPassword) {
      this.errorMsg = '两次输入的密码不一致';
      return;
    }

    this.isRegistering = true;
    try {
      await this.userApi.register(this.account, this.phone, this.password);
      promptAction.showToast({ message: '注册成功,请登录' });
      router.back();
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      this.errorMsg = msg.includes('Network') ? '网络异常,请检查后端服务' : msg;
    } finally {
      this.isRegistering = false;
    }
  }

  build() {
    Column() {
      this.TitleBarBuilder()
      Scroll() {
        Column() {
          this.BrandHeaderBuilder()
          this.RegisterFormBuilder()
          if (this.errorMsg) {
            Row() {
              Text('⚠').fontSize(13).fontColor(this.t().danger)
              Text(this.errorMsg)
                .fontSize(13).fontColor(this.t().danger)
                .margin({ left: 6 })
            }
            .width('100%')
            .padding({ left: 32, top: 8 })
          }
          this.RegisterButtonBuilder()
          this.LoginTipBuilder()
        }
        .width('100%')
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('‹')
        .fontSize(28).fontColor(this.t().textPri)
        .padding({ right: 8 })
        .onClick(() => { router.back(); })
      Text('注册账号')
        .fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
    }
    .width('100%')
    .padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  BrandHeaderBuilder() {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(72).height(72).fill(this.t().cardDark)
        Circle().width(62).height(62).fill(this.t().cardWhite)
          .shadow({ radius: 8, color: this.t().shadow, offsetX: 0, offsetY: 4 })
        Text('✨').fontSize(28)
      }
      Text('创建您的智能之家')
        .fontSize(20).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
        .letterSpacing(1)
        .margin({ top: 12 })
      Text('几秒钟即可完成注册,开启智能生活')
        .fontSize(12).fontColor(this.t().textSec).margin({ top: 6 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
    .padding({ top: 16, bottom: 28 })
  }

  @Builder
  RegisterFormBuilder() {
    Column() {
      this.InputRow('👤', '账号', this.account, (v: string) => { this.account = v },
        this.accountFocus, () => { this.accountFocus = true; }, () => { this.accountFocus = false; },
        InputType.Normal, 20)
      this.InputRow('📱', '手机号', this.phone, (v: string) => { this.phone = v },
        this.phoneFocus, () => { this.phoneFocus = true; }, () => { this.phoneFocus = false; },
        InputType.PhoneNumber, 11)
      this.InputRow('🔒', '密码(至少 6 位)', this.password, (v: string) => { this.password = v },
        this.pwdFocus, () => { this.pwdFocus = true; }, () => { this.pwdFocus = false; },
        InputType.Password, 20)
      this.InputRow('🔑', '确认密码', this.confirmPassword, (v: string) => { this.confirmPassword = v },
        this.cpwdFocus, () => { this.cpwdFocus = true; }, () => { this.cpwdFocus = false; },
        InputType.Password, 20)
    }
    .width('100%')
    .padding({ left: 28, right: 28 })
  }

  @Builder
  InputRow(
    icon: string,
    placeholder: string,
    value: string,
    onChange: (v: string) => void,
    focused: boolean,
    onFocus: () => void,
    onBlur: () => void,
    type: InputType,
    maxLength: number
  ) {
    Row() {
      Text(icon).fontSize(18).margin({ right: 10 })
      TextInput({ placeholder, text: value })
        .placeholderColor(this.t().woodSoft)
        .fontSize(15)
        .fontColor(this.t().textPri)
        .type(type)
        .maxLength(maxLength)
        .layoutWeight(1)
        .backgroundColor(Color.Transparent)
        .border({ width: 0 })
        .onChange(onChange)
        .onFocus(onFocus)
        .onBlur(onBlur)
    }
    .width('100%')
    .height(54)
    .borderRadius(14)
    .backgroundColor(this.t().inputBg)
    .border({ width: focused ? 1 : 0, color: this.t().gold })
    .padding({ left: 16, right: 12 })
    .margin({ top: 12 })
  }

  @Builder
  RegisterButtonBuilder() {
    Column() {
      Button(this.isRegistering ? '注册中...' : '立即注册')
        .width('100%').height(50)
        .fontSize(17).fontWeight(FontWeight.Bold)
        .fontColor('#FFFFFF')
        .backgroundColor(this.isRegistering ? this.t().woodSoft : this.t().wood)
        .borderRadius(14)
        .shadow({ radius: 12, color: this.t().shadow, offsetX: 0, offsetY: 4 })
        .type(ButtonType.Normal)
        .enabled(!this.isRegistering)
        .onClick(() => { this.handleRegister(); })
    }
    .width('100%')
    .padding({ left: 28, right: 28, top: 28 })
  }

  @Builder
  LoginTipBuilder() {
    Row() {
      Text('已有账号？').fontSize(14).fontColor(this.t().textSec)
      Text('去登录')
        .fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().wood)
        .onClick(() => { router.back(); })
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .padding({ top: 24, bottom: 40 })
  }
}
