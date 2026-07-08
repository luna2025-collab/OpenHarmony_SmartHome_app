// api/HomeMemberApi.ets
// 家庭成员管理
import { HeepService } from '../net/HeepService';
import { NetMethod, ReqOptWithQuery, QueryMap } from '../net/HttpTypes';
import { HomeMemberVO, JoinHomeVO } from './ApiTypes';

export class HomeMemberApi {
  private httpService = HeepService.getInstance();

  /** 生成邀请码 */
  generateCode(homeId: number): Promise<string> {
    const q = new QueryMap(); q.set('homeId', homeId);
    return this.httpService.request<null, string>(
      '/homemembers/code',
      NetMethod.Post,
      null,
      new ReqOptWithQuery(q)
    );
  }

  /** 通过邀请码加入家庭 */
  joinByCode(homeId: number, code: string): Promise<JoinHomeVO> {
    const q = new QueryMap(); q.set('homeId', homeId); q.set('code', code);
    return this.httpService.request<null, JoinHomeVO>(
      '/homemembers/join',
      NetMethod.Post,
      null,
      new ReqOptWithQuery(q)
    );
  }

  /** 查询家庭成员列表 */
  listMembers(homeId: number): Promise<HomeMemberVO[]> {
    const q = new QueryMap(); q.set('homeId', homeId);
    return this.httpService.request<null, HomeMemberVO[]>(
      '/homemembers/list',
      NetMethod.Get,
      null,
      new ReqOptWithQuery(q)
    );
  }

  /** 移除成员 */
  removeMember(id: number): Promise<null> {
    return this.httpService.request<null, null>(
      `/homemembers/${id}`,
      NetMethod.Delete,
      null
    );
  }

  /** 退出家庭 */
  exitHome(homeId: number): Promise<null> {
    const q = new QueryMap(); q.set('homeId', homeId);
    return this.httpService.request<null, null>(
      '/homemembers/out',
      NetMethod.Post,
      null,
      new ReqOptWithQuery(q)
    );
  }
}
