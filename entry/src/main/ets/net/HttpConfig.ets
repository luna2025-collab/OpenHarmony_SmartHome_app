// net/HttpConfig.ets
// 网络层基础配置

/**
 * 网络请求配置类
 * 集中管理域名、超时时间和通用配置
 */
export class HttpConfig {
  // 1. 基础 URL(文档中给定的后端服务地址,2026-07-05 接口文档更新)
  // static readonly BASE_URL: string = 'http://192.168.2.244:8081'
  // static readonly BASE_URL: string = 'http://10.90.48.179:8081'
  static readonly BASE_URL: string = 'https://kaoyu.top:8081'

  // 2. 超时时间(单位:毫秒)
  static readonly CONNECT_TIMEOUT: number = 10000
  static readonly READ_TIMEOUT: number = 30000 // SSE 流式响应需要更长的读取超时

  // 3. 全局默认 Header
  static readonly DEFAULT_HEADERS: Record<string, string> = {
    'Content-Type': 'application/json',
    'Accept': 'application/json'
  }

  // 4. 业务状态码约定
  static readonly CODE_SUCCESS: number = 200
   static readonly CODE_TOKEN_EXPIRED: number = 401
}
