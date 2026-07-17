// pages/LoginPage.ets
// 登录页(轻奢极简 · 后端集成)
import { router, promptAction } from '@kit.ArkUI';
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { UserApi } from '../api/UserApi';
import { getThemeTokens, ThemeTokens } from '../common/DesignTokens';

@Entry
@Component
struct LoginPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State account: string = '';
  @State password: string = '';
  @State passwordVisible: boolean = false;
  @State isAgreed: boolean = true;
  @State isLogin: boolean = false;
  @State errorMsg: string = '';
  @State accountFocus: boolean = false;
  @State passwordFocus: boolean = false;

  private userApi: UserApi = new UserApi();

  aboutToAppear() {
    this.checkLoginState();
  }

  private async checkLoginState() {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const pref = await preferences.getPreferences(context, 'user_token_prefs');
      const token = await pref.get('token', '') as string;
      if (token) {
        AppStorage.setOrCreate<string>('global_token', token);
        router.replaceUrl({ url: 'pages/Index' });
      }
    } catch (err) {
      console.error(`LoginPage: 检查登录状态失败 - ${JSON.stringify(err)}`);
    }
  }

  private async handleLogin() {
    if (!this.account || !this.password) {
      this.errorMsg = '账号和密码不能为空';
      return;
    }
    if (!this.isAgreed) {
      this.errorMsg = '请先同意《用户协议》和《隐私政策》';
      return;
    }
    this.isLogin = true;
    this.errorMsg = '';
    try {
      const data = await this.userApi.login(this.account, this.password);
      // 持久化 token
      const context = getContext(this) as common.UIAbilityContext;
      const pref = await preferences.getPreferences(context, 'user_token_prefs');
      await pref.put('token', data.token);
      await pref.flush();
      AppStorage.setOrCreate<string>('global_token', data.token);
      AppStorage.setOrCreate<string>('global_username', data.nickname || data.username);
      AppStorage.setOrCreate<string>('global_user_role', data.role || 'user');

      promptAction.showToast({ message: '登录成功' });
      router.replaceUrl({ url: 'pages/Index' });
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      this.errorMsg = msg.includes('Network') ? '网络异常,请检查后端服务' : msg;
    } finally {
      this.isLogin = false;
    }
  }

  build() {
    Column() {
      this.BrandHeaderBuilder()
      Scroll() {
        Column() {
          this.LoginFormBuilder()
          this.AgreementBuilder()
          this.LoginButtonBuilder()
          this.DividerBuilder()
          this.SocialLoginBuilder()
          this.RegisterTipBuilder()
        }
        .width('100%')
        .padding({ top: 24 })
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

  // ==================== 品牌头部 ====================
  @Builder
  BrandHeaderBuilder() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          direction: GradientDirection.Bottom,
          colors: [[this.t().wood, 0.0], [this.t().woodDeep, 1.0]]
        })
      // 顶部金色细线
      Row()
        .width(40)
        .height(1.5)
        .backgroundColor(this.t().gold)
        .borderRadius(1)
        .position({ x: 0, y: 0 })
        .markAnchor({ x: '50%', y: 0 })
      Column() {
        Stack({ alignContent: Alignment.Center }) {
          Circle().width(80).height(80).fill('rgba(255,255,255,0.10)')
          Circle().width(68).height(68).fill(this.t().cardWhite)
            .shadow({ radius: 12, color: this.t().shadow, offsetX: 0, offsetY: 4 })
          Text('🏠').fontSize(32)
        }
        Text('smart furniture')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .letterSpacing(4)
          .margin({ top: 14 })
        Row() {
          Column().width(20).height(1).backgroundColor(this.t().gold)
            .borderRadius(0.5).margin({ right: 8 })
          Text('智 能 家 居')
            .fontSize(12).fontColor('rgba(255,255,255,0.85)').letterSpacing(4)
          Column().width(20).height(1).backgroundColor(this.t().gold)
            .borderRadius(0.5).margin({ left: 8 })
        }
        .margin({ top: 6 })
      }
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height(260)
  }

  // ==================== 登录表单 ====================
  @Builder
  LoginFormBuilder() {
    Column() {
      this.InputRowBuilder('📱', '账号 / 手机号', this.account, (v: string) => { this.account = v },
        this.accountFocus, () => { this.accountFocus = true; this.passwordFocus = false; },
        () => { this.accountFocus = false; }, InputType.Normal)

      this.InputRowBuilder('🔒', '密码', this.password, (v: string) => { this.password = v },
        this.passwordFocus, () => { this.passwordFocus = true; this.accountFocus = false; },
        () => { this.passwordFocus = false; },
        this.passwordVisible ? InputType.Normal : InputType.Password,
        this.passwordVisible ? "" : '',
        () => { this.passwordVisible = !this.passwordVisible; })

      if (this.errorMsg) {
        Row() {
          Text('⚠').fontSize(13).fontColor(this.t().danger)
          Text(this.errorMsg)
            .fontSize(13).fontColor(this.t().danger)
            .margin({ left: 6 })
        }
        .width('100%')
        .padding({ left: 4, top: 12 })
      }
    }
    .width('100%')
    .padding({ left: 28, right: 28, top: 8 })
  }

  @Builder
  InputRowBuilder(
    icon: string,
    placeholder: string,
    value: string,
    onChange: (v: string) => void,
    focused: boolean,
    onFocus: () => void,
    onBlur: () => void,
    type: InputType = InputType.Normal,
    rightIcon?: string,
    onRightClick?: () => void
  ) {
    Row() {
      Text(icon).fontSize(18).margin({ right: 10 })
      TextInput({ placeholder, text: value })
        .placeholderColor(this.t().woodSoft)
        .fontSize(15)
        .fontColor(this.t().textPri)
        .type(type)
        .maxLength(20)
        .layoutWeight(1)
        .backgroundColor(Color.Transparent)
        .border({ width: 0 })
        .onChange(onChange)
        .onFocus(onFocus)
        .onBlur(onBlur)
      if (rightIcon && onRightClick) {
        Text(rightIcon)
          .fontSize(18)
          .padding({ left: 8, right: 4 })
          .onClick(onRightClick)
      }
    }
    .width('100%')
    .height(54)
    .borderRadius(14)
    .backgroundColor(this.t().inputBg)
    .border({ width: focused ? 1 : 0, color: this.t().gold })
    .padding({ left: 16, right: 12 })
    .margin({ top: 14 })
  }

  // ==================== 协议 ====================
  @Builder
  AgreementBuilder() {
    Row() {
      Checkbox()
        .select(this.isAgreed)
        .selectedColor(this.t().wood)
        .width(18).height(18)
        .shape(CheckBoxShape.ROUNDED_SQUARE)
        .borderRadius(4)
        .onChange((v: boolean) => { this.isAgreed = v })
      Text() {
        Span('已阅读并同意 ').fontSize(12).fontColor(this.t().textSec)
        Span('《用户协议》').fontSize(12).fontColor(this.t().wood)
          .onClick(() => { promptAction.showToast({ message: '查看用户协议' }); })
        Span(' 和 ').fontSize(12).fontColor(this.t().textSec)
        Span('《隐私政策》').fontSize(12).fontColor(this.t().wood)
          .onClick(() => { promptAction.showToast({ message: '查看隐私政策' }); })
      }.margin({ left: 6 })
    }
    .width('100%')
    .padding({ left: 28, right: 28, top: 18 })
  }

  // ==================== 登录按钮 ====================
  @Builder
  LoginButtonBuilder() {
    Column() {
      Button(this.isLogin ? '登录中...' : '登 录')
        .width('100%')
        .height(50)
        .fontSize(17).fontWeight(FontWeight.Bold)
        .fontColor('#FFFFFF')
        .backgroundColor(this.isLogin ? this.t().woodSoft : this.t().wood)
        .borderRadius(14)
        .shadow({ radius: 12, color: this.t().shadow, offsetX: 0, offsetY: 4 })
        .type(ButtonType.Normal)
        .enabled(!this.isLogin)
        .onClick(() => { this.handleLogin(); })
    }
    .width('100%')
    .padding({ left: 28, right: 28, top: 18 })
  }

  // ==================== 分割线 ====================
  @Builder
  DividerBuilder() {
    Row() {
      Row().height(0.5).layoutWeight(1).backgroundColor(this.t().border)
      Text('其他方式登录')
        .fontSize(12).fontColor(this.t().textSec).letterSpacing(2)
        .margin({ left: 12, right: 12 })
      Row().height(0.5).layoutWeight(1).backgroundColor(this.t().border)
    }
    .width('100%')
    .padding({ left: 32, right: 32, top: 36 })
    .alignItems(VerticalAlign.Center)
  }

  // ==================== 社交登录 ====================
  @Builder
  SocialLoginBuilder() {
    Row() {
      this.SocialBtn('💬', '微信', () => {
        promptAction.showToast({ message: '微信登录暂未开放' });
      })
      this.SocialBtn('⭐', '华为', () => {
        promptAction.showToast({ message: '华为账号登录暂未开放' });
      })
      this.SocialBtn('🍎', 'Apple', () => {
        promptAction.showToast({ message: 'Apple 登录暂未开放' });
      })
    }
    .width('100%')
    .padding({ left: 48, right: 48, top: 18 })
    .justifyContent(FlexAlign.SpaceBetween)
  }

  @Builder
  SocialBtn(icon: string, label: string, onClick: () => void) {
    Column() {
      Circle().width(48).height(48).fill(this.t().cardDark)
      Text(icon).fontSize(24).offset({ x: 0, y: -40 })
      Text(label).fontSize(11).fontColor(this.t().textSec).margin({ top: 6 })
    }
    .alignItems(HorizontalAlign.Center)
    .onClick(onClick)
  }

  // ==================== 注册提示 ====================
  @Builder
  RegisterTipBuilder() {
    Row() {
      Text('还没有账号？').fontSize(14).fontColor(this.t().textSec)
      Text('立即注册')
        .fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().wood)
        .onClick(() => { router.pushUrl({ url: 'pages/RegisterPage' }); })
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .padding({ top: 28, bottom: 40 })
  }
}
