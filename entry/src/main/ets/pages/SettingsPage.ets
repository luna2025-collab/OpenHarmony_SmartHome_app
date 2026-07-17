// pages/SettingsPage.ets
// 服务器配置(后端 URL 切换)
import { router, promptAction } from '@kit.ArkUI';
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import http from '@ohos.net.http';
import { HttpConfig } from '../net/HttpConfig';
import { getThemeTokens, ThemeTokens } from '../common/DesignTokens';
import { NetState } from '../common/NetState';
import { HeepService } from '../net/HeepService';
import { NetMethod } from '../net/HttpTypes';

const STORAGE = 'app_settings';
const KEY_BASE_URL = 'base_url';

@Entry
@Component
export struct SettingsPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State baseUrl: string = HttpConfig.BASE_URL;
  @State customUrl: string = '';
  @State editing: boolean = false;
  @State urlFocus: boolean = false;
  @State isSaving: boolean = false;
  @State testOk: boolean = false;
  @State testing: boolean = false;

  aboutToAppear() {
    this.loadSettings();
  }

  private async loadSettings() {
    try {
      const ctx = AppStorage.get<common.UIAbilityContext>('global_context');
      if (ctx) {
        const pref = await preferences.getPreferences(ctx, STORAGE);
        const saved = await pref.get(KEY_BASE_URL, HttpConfig.BASE_URL) as string;
        this.baseUrl = saved;
        this.customUrl = saved;
      }
    } catch (err) {
      console.error('SettingsPage: 加载配置失败 - ' + JSON.stringify(err));
    }
  }

  private async saveSettings() {
    const url = this.customUrl.trim();
    if (!url) {
      promptAction.showToast({ message: '地址不能为空' });
      return;
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      promptAction.showToast({ message: '地址需以 http:// 或 https:// 开头' });
      return;
    }
    this.isSaving = true;
    try {
      const ctx = AppStorage.get<common.UIAbilityContext>('global_context');
      if (ctx) {
        const pref = await preferences.getPreferences(ctx, STORAGE);
        await pref.put(KEY_BASE_URL, url);
        await pref.flush();
      }
      this.baseUrl = url;
      NetState.setBaseUrl(url);
      promptAction.showToast({ message: '已保存,下次请求生效' });
      this.editing = false;
    } catch (err) {
      promptAction.showToast({ message: '保存失败' });
    } finally {
      this.isSaving = false;
    }
  }

  private async testConnection() {
    this.testing = true;
    this.testOk = false;
    try {
      const url = this.customUrl.replace(/\/$/, '') + '/users/login';
      const req = http.createHttp();
      try {
        const resp = await req.request(url, {
          method: http.RequestMethod.GET,
          connectTimeout: 5000,
          readTimeout: 5000
        });
        // 任何 HTTP 响应都算后端可达(401/200 都行)
        this.testOk = resp.responseCode > 0;
      } finally {
        req.destroy();
      }
      promptAction.showToast({ message: this.testOk ? '后端可达' : '连接失败' });
    } catch (e) {
      this.testOk = false;
      promptAction.showToast({ message: '连接失败' });
    } finally {
      this.testing = false;
    }
  }

  build() {
    Column() {
      this.TitleBarBuilder()
      Scroll() {
        Column() {
          this.CurrentCardBuilder()
          this.EditCardBuilder()
          this.AboutCardBuilder()
        }
        .width('100%').padding({ top: 16, bottom: 32 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%').height('100%').backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('‹').fontSize(28).fontColor(this.t().textPri).padding({ right: 8 })
        .onClick(() => { router.back(); })
      Text('服务器设置').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  CurrentCardBuilder() {
    Column() {
      Row() {
        Text('🌐').fontSize(20)
        Column() {
          Text('当前服务器').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
          Text(this.baseUrl).fontSize(12).fontColor(this.t().textSec).margin({ top: 2 })
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start).margin({ left: 12 }).layoutWeight(1)
        Circle({ width: 8, height: 8 }).fill(this.t().success)
      }
      .width('100%').padding({ top: 14, bottom: 14 })
    }
    .width('92%').borderRadius(16).backgroundColor(this.t().cardWhite)
    .margin({ left: 16, right: 16 })
  }

  @Builder
  EditCardBuilder() {
    Column() {
      Row() {
        Text('🔧').fontSize(18)
        Text('修改服务器地址').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Blank()
        if (this.editing) {
          Text('取消').fontSize(13).fontColor(this.t().textSec)
            .onClick(() => {
              this.editing = false;
              this.customUrl = this.baseUrl;
            })
        } else {
          Text('修改').fontSize(13).fontColor(this.t().wood)
            .onClick(() => { this.editing = true; })
        }
      }
      .width('100%').padding({ top: 14, bottom: 12 })

      if (this.editing) {
        Row() {
          TextInput({ text: this.customUrl, placeholder: 'http://192.168.x.x:8081' })
            .placeholderColor(this.t().woodSoft)
            .fontSize(14).fontColor(this.t().textPri)
            .layoutWeight(1).height(40)
            .backgroundColor(this.t().inputBg).borderRadius(10)
            .padding({ left: 12, right: 12 })
            .border({ width: this.urlFocus ? 1 : 0, color: this.t().gold })
            .onChange((v: string) => { this.customUrl = v; })
            .onFocus(() => { this.urlFocus = true; })
            .onBlur(() => { this.urlFocus = false; })
        }
        .width('100%')

        Row() {
          Button(this.testing ? '测试中…' : '测试连接')
            .height(40).layoutWeight(1)
            .fontSize(14).fontColor(this.t().wood)
            .backgroundColor(this.t().cardWhite)
            .borderRadius(20)
            .border({ width: 1, color: this.t().wood })
            .enabled(!this.testing)
            .onClick(() => { this.testConnection(); })
          Button(this.isSaving ? '保存中…' : '保存')
            .height(40).layoutWeight(1)
            .fontSize(14).fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .backgroundColor(this.isSaving ? this.t().woodSoft : this.t().wood)
            .borderRadius(20)
            .margin({ left: 10 })
            .enabled(!this.isSaving)
            .onClick(() => { this.saveSettings(); })
        }
        .width('100%').margin({ top: 12 })

        Text('提示: 修改后需重新登录才能生效')
          .fontSize(11).fontColor(this.t().textSec)
          .margin({ top: 8, bottom: 14 })
      } else {
        Text('点击「修改」可调整后端 API 地址')
          .fontSize(12).fontColor(this.t().textSec)
          .padding({ top: 0, bottom: 14 })
      }
    }
    .width('92%').borderRadius(16).backgroundColor(this.t().cardWhite)
    .margin({ left: 16, right: 16, top: 12 })
  }

  @Builder
  AboutCardBuilder() {
    Column() {
      Row() {
        Text('ℹ️').fontSize(18)
        Text('关于').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      }
      .width('100%').padding({ top: 14, bottom: 12 })

      Column() {
        this.InfoRow('应用名称', 'LUMINA 智能家居')
        this.InfoRow('版本', 'v1.0.0')
        this.InfoRow('后端框架', 'Spring Boot')
        this.InfoRow('AI 能力', 'RAG + 流式对话')
      }
      .width('100%')
      .padding({ left: 4, right: 4, bottom: 14 })
    }
    .width('92%').borderRadius(16).backgroundColor(this.t().cardWhite)
    .margin({ left: 16, right: 16, top: 12 })
  }

  @Builder
  InfoRow(label: string, value: string) {
    Row() {
      Text(label).fontSize(13).fontColor(this.t().textSec).layoutWeight(1)
      Text(value).fontSize(13).fontColor(this.t().textPri)
    }
    .width('100%').padding({ top: 6, bottom: 6 })
  }
}
