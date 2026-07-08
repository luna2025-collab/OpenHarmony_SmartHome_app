// net/HeepService.ets
// 统一网络请求服务:支持 JSON / FormData / SSE 流式 / 自定义头
import http from '@ohos.net.http';
import { HttpConfig } from './HttpConfig';
import { HttpInterceptor } from './HttpInterceptor';
import { NetMethod, RequestOptions, ReqOptWithQuery, QueryMap } from './HttpTypes';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { util } from '@kit.ArkTS';
import { preferences } from '@kit.ArkData';
import { NetState, friendlyErrorMessage } from '../common/NetState';

// 同 URL 短时间内不重复上报
const lastErrorAt: Map<string, number> = new Map();
const ERROR_DEBOUNCE_MS = 5000;

export interface SseChunk {
  event: string;
  data: string;
  id?: string;
}

export class HeepService {
  private static instance: HeepService;
  public static getInstance(): HeepService {
    if (!HeepService.instance) {
      HeepService.instance = new HeepService();
    }
    return HeepService.instance;
  }

  /** 拼接 URL,自动附加 QueryString */
  private buildUrl(url: string, query?: object): string {
    let full = HttpConfig.BASE_URL + url;
    if (!query) return full;
    const parts: string[] = [];
    const keys = Object.keys(query);
    for (let i = 0; i < keys.length; i++) {
      const k = keys[i];
      const v = (query as Record<string, string | number | boolean | undefined | null>)[k];
      if (v === undefined || v === null) continue;
      parts.push(encodeURIComponent(k) + '=' + encodeURIComponent(String(v)));
    }
    if (parts.length === 0) return full;
    return full + (full.indexOf('?') >= 0 ? '&' : '?') + parts.join('&');
  }

  /** 通用 JSON 请求 */
  async request<Req, Res>(
    url: string,
    method: NetMethod,
    body?: Req,
    options?: RequestOptions | ReqOptWithQuery
  ): Promise<Res> {
    const httpReq = http.createHttp();
    const query = options instanceof ReqOptWithQuery ? options.queryParams.toObject() : options?.queryParams as object | undefined;
    const fullUrl = this.buildUrl(url, query);
    try {
      const headers: Record<string, string> = {
        'Content-Type': 'application/json',
        'Accept': 'application/json'
      };
      const showErrorToast = options instanceof ReqOptWithQuery ? options.showErrorToast : (options?.showErrorToast ?? true);
      const timeout = options instanceof ReqOptWithQuery ? HttpConfig.CONNECT_TIMEOUT : (options?.timeout ?? HttpConfig.CONNECT_TIMEOUT);
      if (options && !(options instanceof ReqOptWithQuery) && options.headers) {
        const hks = Object.keys(options.headers);
        for (let i = 0; i < hks.length; i++) {
          headers[hks[i]] = options.headers[hks[i]];
        }
      }

      const bodyStr: string | undefined = (body !== undefined && body !== null)
        ? JSON.stringify(body)
        : undefined;

      // ── 日志：打印请求信息 ──
      console.info(`[HTTP] → ${method} ${fullUrl}`);
      if (bodyStr) {
        console.info(`[HTTP] → Body: ${bodyStr}`);
      }

      let reqOptions: http.HttpRequestOptions = {
        method: method.toString() as http.RequestMethod,
        header: headers,
        connectTimeout: timeout,
        readTimeout: timeout,
        extraData: bodyStr
      };
      reqOptions = HttpInterceptor.onRequest(reqOptions);

      const response = await httpReq.request(fullUrl, reqOptions);
      return await HttpInterceptor.onResponse<Res>(response, showErrorToast);
    } catch (err) {
      const msg = err instanceof Error ? err.message : (err as BusinessError).message ?? String(err);
      console.error('HeepService: 请求失败 - ' + msg);
      // 去重上报,避免连续多次相同请求刷屏
      const now = Date.now();
      const last = lastErrorAt.get(fullUrl) || 0;
      if (now - last >= ERROR_DEBOUNCE_MS) {
        lastErrorAt.set(fullUrl, now);
        NetState.reportError(friendlyErrorMessage(msg), fullUrl);
      }
      throw new Error('Network request failed: ' + msg);
    } finally {
      httpReq.destroy();
    }
  }

  /** multipart/form-data 上传 */
  async upload<Res>(
    url: string,
    fileData: ArrayBuffer,
    fileName: string,
    extraFields?: QueryMap | Record<string, string>,
    options?: RequestOptions | ReqOptWithQuery
  ): Promise<Res> {
    const httpReq = http.createHttp();
    try {
      const query = options instanceof ReqOptWithQuery ? options.queryParams.toObject() : options?.queryParams as object | undefined;
      const fullUrl = this.buildUrl(url, query);

      const boundary = '----OHOSFormBoundary' + Date.now().toString(16);
      const dashBoundary = '--' + boundary;
      const crlf = '\r\n';
      const enc = new util.TextEncoder();

      const fieldsObj: Record<string, string> = extraFields instanceof QueryMap ?
        (extraFields.toObject() as Record<string, string>) :
        (extraFields ?? {});
      const buffers: ArrayBuffer[] = [];
      const ekeys = Object.keys(fieldsObj);
      for (let i = 0; i < ekeys.length; i++) {
        const k = ekeys[i];
        let part = dashBoundary + crlf;
        part += 'Content-Disposition: form-data; name="' + k + '"' + crlf + crlf;
        part += fieldsObj[k] + crlf;
        const ab = enc.encodeInto(part);
        buffers.push(ab.buffer as ArrayBuffer);
      }
      let filePart = dashBoundary + crlf;
      filePart += 'Content-Disposition: form-data; name="file"; filename="' + fileName + '"' + crlf;
      filePart += 'Content-Type: application/octet-stream' + crlf + crlf;
      const ab2 = enc.encodeInto(filePart);
      buffers.push(ab2.buffer as ArrayBuffer);
      buffers.push(fileData);
      const tail = enc.encodeInto(crlf + dashBoundary + '--' + crlf);
      buffers.push(tail.buffer as ArrayBuffer);

      let totalLen = 0;
      for (let i = 0; i < buffers.length; i++) {
        totalLen += buffers[i].byteLength;
      }
      const body = new Uint8Array(totalLen);
      let offset = 0;
      for (let i = 0; i < buffers.length; i++) {
        body.set(new Uint8Array(buffers[i]), offset);
        offset += buffers[i].byteLength;
      }

      const headers: Record<string, string> = {
        'Content-Type': 'multipart/form-data; boundary=' + boundary
      };
      if (options && !(options instanceof ReqOptWithQuery) && options.headers) {
        const hks = Object.keys(options.headers);
        for (let i = 0; i < hks.length; i++) {
          headers[hks[i]] = options.headers[hks[i]];
        }
      }
      const timeout = options instanceof ReqOptWithQuery ? HttpConfig.CONNECT_TIMEOUT : (options?.timeout ?? HttpConfig.CONNECT_TIMEOUT);

      let reqOptions: http.HttpRequestOptions = {
        method: http.RequestMethod.POST,
        header: headers,
        connectTimeout: timeout,
        readTimeout: timeout,
        extraData: body.buffer as ArrayBuffer
      };
      reqOptions = HttpInterceptor.onRequest(reqOptions);

      const response = await httpReq.request(fullUrl, reqOptions);
      return await HttpInterceptor.onResponse<Res>(response, options?.showErrorToast ?? true);
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      console.error('HeepService: 上传失败 - ' + msg);
      const now = Date.now();
      const last = lastErrorAt.get(url) || 0;
      if (now - last >= ERROR_DEBOUNCE_MS) {
        lastErrorAt.set(url, now);
        NetState.reportError(friendlyErrorMessage(msg), url);
      }
      throw new Error('Upload failed: ' + msg);
    } finally {
      httpReq.destroy();
    }
  }

  /**
   * SSE 流式请求:逐 chunk 回调
   */
  async sseStream(
    url: string,
    query: QueryMap | object,
    onChunk: (chunk: SseChunk) => void | Promise<void>,
    onDone?: () => void
  ): Promise<void> {
    const httpReq = http.createHttp();
    try {
      const q = query instanceof QueryMap ? query.toObject() : query;
      const fullUrl = this.buildUrl(url, q);
      const headers: Record<string, string> = {
        'Accept': 'text/event-stream',
        'Cache-Control': 'no-cache'
      };
      let reqOptions: http.HttpRequestOptions = {
        method: http.RequestMethod.GET,
        header: headers,
        connectTimeout: HttpConfig.CONNECT_TIMEOUT,
        readTimeout: HttpConfig.READ_TIMEOUT
      };
      reqOptions = HttpInterceptor.onRequest(reqOptions);

      const response = await httpReq.request(fullUrl, reqOptions);
      if (response.responseCode !== 200) {
        throw new Error('SSE HTTP ' + response.responseCode);
      }
      const raw = typeof response.result === 'string'
        ? response.result
        : '';
      const lines = raw.split('\n');
      let curEvent = 'message';
      let curData: string[] = [];
      let curId: string | undefined;
      for (let i = 0; i < lines.length; i++) {
        const line = lines[i].replace(/\r$/, '');
        if (line === '') {
          if (curData.length > 0 || curEvent !== 'message') {
            const chunk: SseChunk = {
              event: curEvent,
              data: curData.join('\n'),
              id: curId
            };
            const result = onChunk(chunk);
            if (result instanceof Promise) {
              await result.catch(() => { /* ignore */ });
            }
          }
          curEvent = 'message';
          curData = [];
          curId = undefined;
          continue;
        }
        if (line.startsWith(':')) continue;
        if (line.startsWith('event:')) {
          curEvent = line.substring(6).trim();
        } else if (line.startsWith('data:')) {
          curData.push(line.substring(5).trim());
        } else if (line.startsWith('id:')) {
          curId = line.substring(3).trim();
        }
      }
      if (curData.length > 0 || curEvent !== 'message') {
        const chunk: SseChunk = { event: curEvent, data: curData.join('\n'), id: curId };
        const result = onChunk(chunk);
        if (result instanceof Promise) {
          await result.catch(() => { /* ignore */ });
        }
      }
      if (onDone) onDone();
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      console.error('HeepService: SSE 失败 - ' + msg);
      const fullUrl = this.buildUrl(url, query instanceof QueryMap ? query.toObject() : query);
      const now = Date.now();
      const last = lastErrorAt.get(fullUrl) || 0;
      if (now - last >= ERROR_DEBOUNCE_MS) {
        lastErrorAt.set(fullUrl, now);
        NetState.reportError(friendlyErrorMessage(msg), fullUrl);
      }
      throw new Error('SSE stream failed: ' + msg);
    } finally {
      httpReq.destroy();
    }
  }

  /** 保存 token 到本地 */
  static async saveToken(token: string): Promise<void> {
    AppStorage.set<string>('global_token', token);
    try {
      const ctx = AppStorage.get<common.UIAbilityContext>('global_context');
      if (ctx) {
        const pref = await preferences.getPreferences(ctx, 'user_token_prefs');
        await pref.put('token', token);
        await pref.flush();
      }
    } catch (err) {
      console.error('HeepService: saveToken 失败 - ' + JSON.stringify(err));
    }
  }
}
