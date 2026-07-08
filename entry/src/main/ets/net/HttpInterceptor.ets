// net/HttpInterceptor.ets
// 网络拦截器:负责统一处理 Token 注入与全局异常捕获
import http from '@ohos.net.http';
import { HttpConfig } from './HttpConfig';
import { BaseResponse } from './HttpTypes';
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { NetState } from '../common/NetState';

const TOKEN_STORAGE = 'user_token_prefs';
const TOKEN_KEY = 'token';

export class HttpInterceptor {
  /**
   * 请求拦截:在发送前修改配置,注入 token
   * 后端约定 Header 为 `token: {token}`
   */
  static onRequest(options: http.HttpRequestOptions): http.HttpRequestOptions {
    const token: string = AppStorage.get<string>('global_token') || '';
    if (!options.header) {
      options.header = {};
    }
    if (token) {
      options.header['token'] = token;
    }
    return options;
  }

  /**
   * 响应拦截:处理 HTTP / 业务错误,统一解包 data
   * 注意: HTTP 层错误由 HeepService 的外层 catch 统一上报 NetState
   */
  static async onResponse<T>(response: http.HttpResponse, showToast: boolean = true): Promise<T> {
    // ── 日志：打印响应状态码和原始响应体 ──
    const rawBody: string = typeof response.result === 'string'
      ? response.result
      : JSON.stringify(response.result);
    console.info(`[HTTP] ← ${response.responseCode}`);
    console.info(`[HTTP] ← Body: ${rawBody}`);

    if (response.responseCode === 401) {
      await HttpInterceptor.clearToken();
      throw new Error('未授权或登录已过期');
    }
    if (response.responseCode !== 200) {
      throw new Error('HTTP ' + response.responseCode);
    }
    // 成功响应:清除网络错误状态
    NetState.clearError();

    let result: BaseResponse<T>;
    try {
      result = JSON.parse(rawBody) as BaseResponse<T>;
    } catch (e) {
      throw new Error('JSON Parse Error: ' + e);
    }

    // ── 日志：打印解析后的业务 code 和 message ──
    console.info(`[HTTP] ← 业务 code=${result.code}, message=${result.message}, data=${JSON.stringify(result.data)}`);

    if (result.code === HttpConfig.CODE_SUCCESS) {
      return result.data;
    }
    if (result.code === HttpConfig.CODE_TOKEN_EXPIRED) {
      await HttpInterceptor.clearToken();
      throw new Error(result.message || 'Token Expired');
    }
    throw new Error(result.message || 'Business Error ' + result.code);
  }

  /** 清除本地 token + AppStorage */
  static async clearToken(): Promise<void> {
    try {
      AppStorage.set<string>('global_token', '');
      AppStorage.set<string>('global_username', '未登录');
      const ctx = AppStorage.get<common.UIAbilityContext>('global_context');
      if (ctx) {
        const pref = await preferences.getPreferences(ctx, TOKEN_STORAGE);
        await pref.delete(TOKEN_KEY);
        await pref.flush();
      }
    } catch (err) {
      console.error(`HttpInterceptor: clearToken 失败 - ${JSON.stringify(err)}`);
    }
  }
}
