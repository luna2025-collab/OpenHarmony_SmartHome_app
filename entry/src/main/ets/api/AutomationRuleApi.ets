// api/AutomationRuleApi.ets
// 自动化规则管理
import { HeepService } from '../net/HeepService';
import { NetMethod, ReqOptWithQuery, QueryMap } from '../net/HttpTypes';
import { AutomationRuleVO, AutomationRuleDTO } from './ApiTypes';

export class AutomationRuleApi {
  private httpService = HeepService.getInstance();

  /** 创建规则 */
  create(dto: AutomationRuleDTO): Promise<null> {
    return this.httpService.request<AutomationRuleDTO, null>(
      '/automationrules',
      NetMethod.Post,
      dto
    );
  }

  /** 家庭规则列表 */
  list(homeId: number): Promise<AutomationRuleVO[]> {
    const q = new QueryMap(); q.set('homeId', homeId);
    return this.httpService.request<null, AutomationRuleVO[]>(
      '/automationrules/list',
      NetMethod.Get,
      null,
      new ReqOptWithQuery(q)
    );
  }

  /** 启用/禁用规则 */
  toggle(id: number): Promise<null> {
    return this.httpService.request<null, null>(
      `/automationrules/${id}`,
      NetMethod.Put,
      null
    );
  }

  /** 删除规则 */
  remove(id: number): Promise<null> {
    return this.httpService.request<null, null>(
      `/automationrules/${id}`,
      NetMethod.Delete,
      null
    );
  }

  /** 手动执行规则(全屋) */
  executeAll(homeId: number): Promise<null> {
    const q = new QueryMap(); q.set('homeId', homeId);
    return this.httpService.request<null, null>(
      '/automationrules/execylterule',
      NetMethod.Put,
      null,
      new ReqOptWithQuery(q)
    );
  }
}
