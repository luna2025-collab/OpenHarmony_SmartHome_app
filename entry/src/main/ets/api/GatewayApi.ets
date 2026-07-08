// api/GatewayApi.ets
// 网关管理
import { HeepService } from '../net/HeepService';
import { NetMethod, ReqOptWithQuery, QueryMap } from '../net/HttpTypes';
import { GatewayVO, GatewayDTO } from './ApiTypes';

export class GatewayApi {
  private httpService = HeepService.getInstance();

  /** 添加网关 */
  add(dto: GatewayDTO): Promise<null> {
    return this.httpService.request<GatewayDTO, null>('/gateways', NetMethod.Post, dto);
  }

  /** 获取家庭下的网关列表 */
  list(homeId: number): Promise<GatewayVO[]> {
    const q = new QueryMap(); q.set('homeId', homeId);
    return this.httpService.request<null, GatewayVO[]>(
      '/gateways/list',
      NetMethod.Get,
      null,
      new ReqOptWithQuery(q)
    );
  }

  /** 更新网关 */
  update(id: number, dto: GatewayDTO): Promise<null> {
    return this.httpService.request<GatewayDTO, null>(
      `/gateways/${id}`,
      NetMethod.Put,
      dto
    );
  }

  /** 删除网关 */
  remove(id: number): Promise<null> {
    return this.httpService.request<null, null>(
      `/gateways/${id}`,
      NetMethod.Delete,
      null
    );
  }
}
