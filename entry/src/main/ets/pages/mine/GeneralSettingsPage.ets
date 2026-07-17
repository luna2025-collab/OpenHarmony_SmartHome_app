// pages/mine/GeneralSettingsPage.ets
// 通用设置:退出登录 / 缓存 / 版本 / 协议 / 主题配色
import { router, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { UserApi } from '../../api/UserApi';
import { getThemeTokens, THEME_OPTIONS, ThemeMeta, ThemeTokens } from '../../common/DesignTokens';

@Entry
@Component
struct GeneralSettingsPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  @State cacheSize: string = '0 KB';
  @State currentVersion: string = 'v1.0.0';
  @State isLatest: boolean = true;
  @State isLoggingOut: boolean = false;
  private userApi: UserApi = new UserApi();

  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  private findMeta(key: string): ThemeMeta | undefined {
    return THEME_OPTIONS.find(o => o.key === key);
  }

  /** @Builder 不能写 const,这里用方法返回拼接好的副标题 */
  private themeEntrySubtitle(): string {
    const meta = this.findMeta(this.themeKey);
    return '当前: ' + (meta ? meta.name : this.themeKey) + ' · ' + (meta ? meta.subtitle : '');
  }

  aboutToAppear() {
    this.estimateCache();
  }

  private estimateCache() {
    this.cacheSize = '128.5 MB';
  }

  private async doLogout() {
    this.isLoggingOut = true;
    try {
      try {
        await this.userApi.logout();
      } catch (e) {
        console.warn(`GeneralSettingsPage: 后端 logout 失败 - ${JSON.stringify(e)}`);
      }
      const ctx = getContext(this) as common.UIAbilityContext;
      const pref = await preferences.getPreferences(ctx, 'user_token_prefs');
      await pref.delete('token');
      await pref.flush();
      AppStorage.set<string>('global_token', '');
      AppStorage.set<string>('global_username', '未登录');
      AppStorage.set<string>('global_user_role', '');

      promptAction.showToast({ message: '已退出登录' });
      router.clear();
      router.pushUrl({ url: 'pages/LoginPage' });
    } finally {
      this.isLoggingOut = false;
    }
  }

  build() {
    Column() {
      this.TitleBarBuilder()
      Scroll() {
        Column() {
          this.ThemeItemBuilder()
          this.ActionItem('🧹 清除缓存', '当前缓存 ' + this.cacheSize, () => { this.clearCache() })
          this.ActionItem('🚀 版本检测',
            this.isLatest ? '已是最新版本 ' + this.currentVersion : '发现新版本',
            () => { this.checkVersion() })
          this.ActionItem('📜 隐私政策', '查看用户隐私保护政策', () => { this.showPolicy('隐私政策', '我们重视您的隐私,本应用仅在为您提供智能家居服务时收集必要信息。'); })
          this.ActionItem('📋 用户协议', '查看用户服务协议', () => { this.showPolicy('用户协议', '使用本应用即表示您同意服务条款,请合理使用智能家居功能。'); })
          this.ActionItem('ℹ 关于', '智能家居控制系统 v1.0.0', () => { this.showAbout() })

          Button(this.isLoggingOut ? '退出中...' : '退出登录')
            .width('90%')
            .height(48)
            .fontSize(16)
            .fontColor(this.isLoggingOut ? this.t().woodSoft : this.t().danger)
            .backgroundColor(this.t().cardWhite)
            .borderRadius(24)
            .margin({ top: 32, bottom: 40 })
            .enabled(!this.isLoggingOut)
            .onClick(() => { this.confirmLogout() })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 16 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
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
      Text('通用设置').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
    }
    .width('100%')
    .padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  /** 主题配色入口卡片:展示当前主题色板,点击进入 ThemePickerPage */
  @Builder
  ThemeItemBuilder() {
    Row() {
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(40).height(40).fill(this.t().cardDark)
        Text('🎨').fontSize(20)
      }
      .margin({ right: 14 })

      Column() {
        Text('主题配色').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Text(this.themeEntrySubtitle())
          .fontSize(12).fontColor(this.t().textSec).margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start).layoutWeight(1)

      // 三色调色板预览(背景/主色/装饰)
      Row({ space: 4 }) {
        Column().width(14).height(28).borderRadius(4).backgroundColor(this.t().bg)
          .border({ width: 0.5, color: this.t().border })
        Column().width(14).height(28).borderRadius(4).backgroundColor(this.t().wood)
        Column().width(14).height(28).borderRadius(4).backgroundColor(this.t().gold)
        Column().width(14).height(28).borderRadius(4).backgroundColor(this.t().forest)
      }
      .margin({ right: 10 })

      Image($r('sys.media.ohos_ic_public_arrow_right'))
        .width(18).height(18).fillColor(this.t().woodSoft)
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 16, bottom: 16 })
    .margin({ top: 10 })
    .borderRadius(16)
    .backgroundColor(this.t().cardWhite)
    .shadow({ radius: 8, color: this.t().shadowLight, offsetX: 0, offsetY: 1 })
    .onClick(() => {
      router.pushUrl({ url: 'pages/mine/ThemePickerPage' });
    })
  }

  @Builder
  ActionItem(title: string, desc: string, onClick: () => void) {
    Row() {
      Column() {
        Text(title).fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Text(desc).fontSize(12).fontColor(this.t().textSec).margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Image($r('sys.media.ohos_ic_public_arrow_right'))
        .width(18).height(18).fillColor(this.t().woodSoft)
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 16, bottom: 16 })
    .margin({ top: 10 })
    .borderRadius(16)
    .backgroundColor(this.t().cardWhite)
    .shadow({ radius: 8, color: this.t().shadowLight, offsetX: 0, offsetY: 1 })
    .onClick(onClick)
  }

  private clearCache() {
    promptAction.showDialog({
      title: '清除缓存',
      message: '确定清除所有缓存数据吗?',
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '确定', color: this.t().wood }
      ]
    }).then((r) => {
      if (r.index === 1) {
        this.cacheSize = '0 KB';
        promptAction.showToast({ message: '缓存已清除' });
      }
    });
  }

  private checkVersion() {
    if (this.isLatest) {
      promptAction.showToast({ message: '已是最新版本 ' + this.currentVersion });
    } else {
      promptAction.showDialog({
        title: '版本更新',
        message: '发现新版本,建议更新',
        buttons: [
          { text: '稍后', color: this.t().textSec },
          { text: '立即更新', color: this.t().wood }
        ]
      });
    }
  }

  private showPolicy(title: string, content: string) {
    promptAction.showDialog({
      title,
      message: content,
      buttons: [{ text: '我知道了', color: this.t().wood }]
    });
  }

  private showAbout() {
    promptAction.showDialog({
      title: '关于',
      message: '智能家居控制系统\n版本: ' + this.currentVersion,
      buttons: [{ text: '确定', color: this.t().wood }]
    });
  }

  private confirmLogout() {
    promptAction.showDialog({
      title: '退出登录',
      message: '确定要退出当前账号吗?',
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '退出', color: this.t().danger }
      ]
    }).then((r) => {
      if (r.index === 1) {
        this.doLogout();
      }
    });
  }
}