// pages/mine/AccountSecurityPage.ets
// 账号安全:展示手机号 + 修改密码
import { router, promptAction } from '@kit.ArkUI';
import { UserApi } from '../../api/UserApi';
import { getThemeTokens, ThemeTokens } from '../../common/DesignTokens';

@Entry
@Component
struct AccountSecurityPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State phone: string = '';
  @State isLoaded: boolean = false;
  // 修改密码弹窗
  @State showPwdDialog: boolean = false;
  @State oldPwd: string = '';
  @State newPwd: string = '';
  @State newPwd2: string = '';
  @State pwdError: string = '';
  @State pwdSubmitting: boolean = false;
  @State pwdVisible1: boolean = false;
  @State pwdVisible2: boolean = false;
  @State pwdVisible3: boolean = false;
  private userApi: UserApi = new UserApi();

  aboutToAppear() {
    this.loadProfile();
  }

  private async loadProfile() {
    try {
      const data = await this.userApi.getMyProfile();
      this.phone = data.phone || '';
    } catch (err) {
      console.error(`AccountSecurityPage: 加载失败 - ${JSON.stringify(err)}`);
    } finally {
      this.isLoaded = true;
    }
  }

  private maskedPhone(p: string): string {
    if (!p || p.length !== 11) return p || '--';
    return p.substring(0, 3) + '****' + p.substring(7);
  }

  private async submitChangePassword() {
    this.pwdError = '';
    if (!this.oldPwd || !this.newPwd) {
      this.pwdError = '请填写完整';
      return;
    }
    if (this.newPwd.length < 6) {
      this.pwdError = '新密码至少 6 位';
      return;
    }
    if (this.newPwd !== this.newPwd2) {
      this.pwdError = '两次新密码不一致';
      return;
    }
    this.pwdSubmitting = true;
    try {
      await this.userApi.updateMyProfile({
        oldPassword: this.oldPwd,
        newPassword: this.newPwd
      });
      promptAction.showToast({ message: '密码已修改' });
      this.showPwdDialog = false;
      this.oldPwd = '';
      this.newPwd = '';
      this.newPwd2 = '';
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      this.pwdError = msg;
    } finally {
      this.pwdSubmitting = false;
    }
  }

  build() {
    Column() {
      this.TitleBarBuilder()
      Scroll() {
        Column() {
          this.SecurityLevelCard()
          this.SectionItem('📱  手机号', this.maskedPhone(this.phone),
            '点击复制', () => {
              if (this.phone) {
                promptAction.showToast({ message: `已复制 ${this.phone}` });
              }
            })
          this.SectionItem('🔒  登录密码', '已设置,建议定期修改',
            '修改密码', () => { this.showPwdDialog = true; })
          Text('密码修改后,需要重新登录')
            .fontSize(12).fontColor(this.t().textSec)
            .padding({ top: 16 })
        }
        .width('100%')
        .padding({ top: 16 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)

      if (this.showPwdDialog) {
        this.PasswordDialogBuilder()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('‹').fontSize(28).fontColor(this.t().textPri).padding({ right: 8 })
        .onClick(() => { router.back(); })
      Text('账号安全').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
    }
    .width('100%')
    .padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  SecurityLevelCard() {
    Row() {
      Column() {
        Row() {
          Text('账号安全等级').fontSize(14).fontColor(this.t().textSec)
          Text('  ·  ')
            .fontSize(14).fontColor(this.t().textTert)
          Text(this.phone ? '高' : '中')
            .fontSize(14).fontColor(this.t().success).fontWeight(FontWeight.Medium)
        }
        Text(this.phone ? '已绑定手机号,已设置密码' : '未绑定手机号')
          .fontSize(12).fontColor(this.t().textSec)
          .margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Stack({ alignContent: Alignment.Center }) {
        Circle().width(48).height(48).fill(this.t().success).opacity(0.12)
        Text('🛡').fontSize(22)
      }
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 16, bottom: 16 })
    .margin({ left: 16, right: 16, top: 4 })
    .borderRadius(16)
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  SectionItem(title: string, desc: string, action: string, onClick: () => void) {
    Row() {
      Column() {
        Text(title).fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Text(desc).fontSize(12).fontColor(this.t().textSec).margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Text(action)
        .fontSize(13).fontColor(this.t().wood).fontWeight(FontWeight.Medium)
        .padding({ left: 12, right: 4 })
        .onClick(onClick)
      Image($r('sys.media.ohos_ic_public_arrow_right'))
        .width(18).height(18).fillColor(this.t().woodSoft)
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 16, bottom: 16 })
    .margin({ left: 16, right: 16, top: 10 })
    .borderRadius(16)
    .backgroundColor(this.t().cardWhite)
    .onClick(onClick)
  }

  @Builder
  PasswordDialogBuilder() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%').height('100%')
        .backgroundColor('rgba(0,0,0,0.45)')
        .onClick(() => { this.showPwdDialog = false; })
      Column() {
        Row() {
          Text('修改密码').fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
            .layoutWeight(1)
          Text('✕').fontSize(18).fontColor(this.t().textSec)
            .onClick(() => { this.showPwdDialog = false; })
        }
        .width('100%')
        .padding({ left: 20, right: 16, top: 18, bottom: 12 })

        this.PwdInputRow('旧密码', this.oldPwd, (v: string) => { this.oldPwd = v; }, this.pwdVisible1,
          () => { this.pwdVisible1 = !this.pwdVisible1; })
        this.PwdInputRow('新密码(至少 6 位)', this.newPwd, (v: string) => { this.newPwd = v; }, this.pwdVisible2,
          () => { this.pwdVisible2 = !this.pwdVisible2; })
        this.PwdInputRow('确认新密码', this.newPwd2, (v: string) => { this.newPwd2 = v; }, this.pwdVisible3,
          () => { this.pwdVisible3 = !this.pwdVisible3; })

        if (this.pwdError) {
          Row() {
            Text('⚠').fontSize(12).fontColor(this.t().danger)
            Text(this.pwdError).fontSize(12).fontColor(this.t().danger).margin({ left: 6 })
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 4 })
        }

        Row() {
          Button('取消')
            .height(44).layoutWeight(1)
            .fontSize(15).fontColor(this.t().textSec)
            .backgroundColor(this.t().inputBg)
            .borderRadius(22)
            .onClick(() => { this.showPwdDialog = false; })
          Button(this.pwdSubmitting ? '提交中...' : '确认修改')
            .height(44).layoutWeight(1)
            .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#FFFFFF')
            .backgroundColor(this.pwdSubmitting ? this.t().woodSoft : this.t().wood)
            .borderRadius(22)
            .margin({ left: 12 })
            .enabled(!this.pwdSubmitting)
            .onClick(() => { this.submitChangePassword(); })
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 20, bottom: 20 })
      }
      .width('88%')
      .borderRadius(20)
      .backgroundColor(this.t().cardWhite)
      .shadow({ radius: 24, color: 'rgba(0,0,0,0.18)', offsetX: 0, offsetY: 8 })
    }
    .width('100%').height('100%')
    .position({ x: 0, y: 0 })
  }

  @Builder
  PwdInputRow(label: string, value: string, onChange: (v: string) => void,
    visible: boolean, onToggle: () => void) {
    Row() {
      Text(label).fontSize(13).fontColor(this.t().textSec).width(100)
      TextInput({ text: value, placeholder: '请输入' })
        .type(visible ? InputType.Normal : InputType.Password)
        .fontSize(15).fontColor(this.t().textPri)
        .layoutWeight(1)
        .backgroundColor(Color.Transparent)
        .border({ width: 0 })
        .onChange(onChange)
      Text(visible ? '🙈' : '👁').fontSize(16).padding({ left: 8 })
        .onClick(onToggle)
    }
    .width('100%')
    .height(48)
    .backgroundColor(this.t().inputBg)
    .borderRadius(10)
    .padding({ left: 14, right: 12 })
    .margin({ left: 20, right: 20, top: 8 })
  }
}
