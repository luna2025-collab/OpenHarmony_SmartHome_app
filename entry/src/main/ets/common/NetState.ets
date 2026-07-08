// common/NetState.ets
// 全局网络状态管理:错误横幅、连接状态、配置
import { promptAction } from '@kit.ArkUI';

export interface NetErrorInfo {
  message: string;
  timestamp: number;
  url?: string;
  code?: number;
}

class NetStateManager {
  private listeners: Array<(err: NetErrorInfo | null) => void> = [];
  private currentError: NetErrorInfo | null = null;
  /** 后端基础 URL(可由用户配置) */
  private baseUrl: string = '';

  setBaseUrl(url: string): void {
    this.baseUrl = url;
  }

  getBaseUrl(): string {
    return this.baseUrl;
  }

  getError(): NetErrorInfo | null {
    return this.currentError;
  }

  /** 报告一个网络错误 */
  reportError(message: string, url?: string, code?: number): void {
    this.currentError = {
      message: message,
      timestamp: Date.now(),
      url: url,
      code: code
    };
    this.listeners.forEach(l => l(this.currentError));
  }

  /** 清除错误(成功请求后调用) */
  clearError(): void {
    if (this.currentError !== null) {
      this.currentError = null;
      this.listeners.forEach(l => l(null));
    }
  }

  /** 订阅错误状态变化 */
  subscribe(listener: (err: NetErrorInfo | null) => void): () => void {
    this.listeners.push(listener);
    // 立即推送当前状态
    listener(this.currentError);
    return () => {
      const idx = this.listeners.indexOf(listener);
      if (idx >= 0) this.listeners.splice(idx, 1);
    };
  }
}

export const NetState = new NetStateManager();

/**
 * 错误码 -> 用户友好消息
 */
export function friendlyErrorMessage(err: Error | string): string {
  const msg = typeof err === 'string' ? err : err.message;
  if (msg.indexOf('Failed to connect') >= 0 || msg.indexOf('Failed to resolve') >= 0) {
    return '网络连接失败,请检查后端服务是否运行';
  }
  if (msg.indexOf('timeout') >= 0) {
    return '请求超时,请稍后重试';
  }
  if (msg.indexOf('HTTP 401') >= 0) {
    return '登录已过期,请重新登录';
  }
  if (msg.indexOf('HTTP 403') >= 0) {
    return '没有访问权限';
  }
  if (msg.indexOf('HTTP 404') >= 0) {
    return '资源不存在';
  }
  if (msg.indexOf('HTTP 500') >= 0) {
    return '服务器内部错误';
  }
  if (msg.indexOf('HTTP 502') >= 0 || msg.indexOf('HTTP 503') >= 0 || msg.indexOf('HTTP 504') >= 0) {
    return '服务暂不可用';
  }
  return msg;
}

/** 显示错误 toast(去重) */
let lastToastMsg: string = '';
let lastToastTime: number = 0;
export function showErrorToast(err: Error | string, debounceMs: number = 1500): void {
  const msg = friendlyErrorMessage(err);
  const now = Date.now();
  if (msg === lastToastMsg && now - lastToastTime < debounceMs) return;
  lastToastMsg = msg;
  lastToastTime = now;
  promptAction.showToast({ message: msg, duration: 3000 });
}
