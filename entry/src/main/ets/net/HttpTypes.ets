// net/HttpTypes.ets — 网络请求相关类型定义
import http from '@ohos.net.http';

/**
 * 后端统一响应结构: { code, message, data }
 */
export interface BaseResponse<T> {
  code: number;
  message: string;
  data: T;
}

/** 分页结构 */
export interface PageResult<T> {
  records: Array<T>;
  total: number;
  page?: number;
  pageSize?: number;
}

/** HTTP 方法枚举 */
export enum NetMethod {
  Get = 'GET',
  Post = 'POST',
  Put = 'PUT',
  Delete = 'DELETE'
}

/** 查询参数:接口请求的查询字符串 */
export type QueryParamValue = string | number | boolean;

/** 自定义请求配置 */
export interface RequestOptions {
  headers?: Record<string, string>;
  queryParams?: Record<string, QueryParamValue>;
  extraData?: object;
  timeout?: number;
  /** 是否跳过业务错误弹窗(默认 true) */
  showErrorToast?: boolean;
}

/** 接受 ReqOptWithQuery 或普通 RequestOptions */
export type RequestOptionsLike = RequestOptions | ReqOptWithQuery;

/** 带 query 的 RequestOptions 包装类(避免 ArkTS 内联对象字面量限制) */
export class ReqOptWithQuery {
  queryParams: QueryMap;
  showErrorToast: boolean;
  constructor(q: QueryMap, showErrorToast: boolean = true) {
    this.queryParams = q;
    this.showErrorToast = showErrorToast;
  }
}

/** 简单的查询参数 map(避免内联对象字面量问题) */
export class QueryMap {
  private data: Record<string, QueryParamValue> = {};

  set(key: string, value: QueryParamValue): void {
    this.data[key] = value;
  }

  toObject(): object {
    return this.data as object;
  }
}

export type HttpMethod = http.RequestMethod;
