// api/CommandApi.ets
// 设备指令管理
import { HeepService } from '../net/HeepService';
import { NetMethod, ReqOptWithQuery, QueryMap } from '../net/HttpTypes';
import { CommandVO, CommandDTO } from './ApiTypes';

export class CommandApi {
  private httpService = HeepService.getInstance();

  /** 添加设备指令 */
  add(dto: CommandDTO): Promise<null> {
    return this.httpService.request<CommandDTO, null>('/commands', NetMethod.Post, dto);
  }

  /** 获取设备指令列表 */
  list(deviceId: number): Promise<CommandVO[]> {
    const q = new QueryMap(); q.set('deviceId', deviceId);
    return this.httpService.request<null, CommandVO[]>(
      '/commands/list',
      NetMethod.Get,
      null,
      new ReqOptWithQuery(q)
    );
  }

  /** 删除设备指令 */
  remove(id: number): Promise<null> {
    return this.httpService.request<null, null>(
      `/commands/${id}`,
      NetMethod.Delete,
      null
    );
  }
}
