// entryability/EntryAbility.ets
import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { display, window } from '@kit.ArkUI';
import { preferences } from '@kit.ArkData';
import { HttpConfig } from '../net/HttpConfig';
import { NetState } from '../common/NetState';
import { ThemeMgr, DEFAULT_THEME } from '../common/DesignTokens';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  private windowObj?: window.Window;

  async onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): Promise<void> {
    // 1. 保存上下文(供 API/拦截器使用)
    AppStorage.setOrCreate('global_context', this.context);

    // 2. 读取本地 token
    const pref = await preferences.getPreferences(this.context, 'user_token_prefs');
    const token = await pref.get('token', '');
    if (token) {
      AppStorage.setOrCreate('global_token', token);
      console.info('EntryAbility: 发现本地 Token,准备静默登录');
    } else {
      AppStorage.setOrCreate('global_username', '未登录');
    }

    // 3. 读取后端 URL 配置
    try {
      const settings = await preferences.getPreferences(this.context, 'app_settings');
      const savedUrl = await settings.get('base_url', HttpConfig.BASE_URL) as string;
      if (savedUrl && savedUrl.length > 0) {
        NetState.setBaseUrl(savedUrl);
      }
    } catch (e) {
      console.warn('EntryAbility: 读取后端 URL 失败,使用默认');
    }

    // 4. 恢复用户主题(必须在 loadContent 前完成,保证首帧即主题色)
    AppStorage.setOrCreate<string>('app_theme', DEFAULT_THEME);
    await ThemeMgr.restoreFromStorage(this.context);
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  private updateBreakpoint(windowWidthPx: number): void {
    const density = display.getDefaultDisplaySync().densityPixels;
    const windowWidthVp = windowWidthPx / density;
    let newBp: string;
    if (windowWidthVp < 600) {
      newBp = 'sm';
    } else if (windowWidthVp < 840) {
      newBp = 'md';
    } else {
      newBp = 'lg';
    }
    AppStorage.setOrCreate('currentBreakpoint', newBp);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');

    windowStage.getMainWindow().then((data: window.Window) => {
      this.windowObj = data;
      const rect = data.getWindowProperties().windowRect;
      this.updateBreakpoint(rect.width);
      this.windowObj.on('windowSizeChange', (windowSize: window.Size) => {
        this.updateBreakpoint(windowSize.width);
      });
    });

    // 根据 token 是否存在决定首页
    const initialPage = AppStorage.get<string>('global_token') ? 'pages/Index' : 'pages/LoginPage';
    windowStage.loadContent(initialPage, (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
    });
  }

  onWindowStageDestroy(): void {
    try {
      if (this.windowObj) {
        this.windowObj.off('windowSizeChange');
      }
    } catch (err) {
      hilog.warn(DOMAIN, 'testTag', 'off windowSizeChange failed: %{public}s', JSON.stringify(err));
    }
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }
}
