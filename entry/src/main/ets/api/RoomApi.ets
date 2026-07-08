// api/RoomApi.ets
// 房间管理
import { HeepService } from '../net/HeepService';
import { NetMethod, ReqOptWithQuery, QueryMap } from '../net/HttpTypes';
import { RoomVO, RoomDTO } from './ApiTypes';

export class RoomApi {
  private httpService = HeepService.getInstance();

  /** 创建房间 */
  create(dto: RoomDTO): Promise<null> {
    return this.httpService.request<RoomDTO, null>('/rooms', NetMethod.Post, dto);
  }

  /** 获取家庭房间列表 */
  list(homeId: number): Promise<RoomVO[]> {
    const q = new QueryMap(); q.set('homeId', homeId);
    return this.httpService.request<null, RoomVO[]>(
      '/rooms/list',
      NetMethod.Get,
      null,
      new ReqOptWithQuery(q)
    );
  }

  /** 更新房间 */
  update(id: number, dto: RoomDTO): Promise<null> {
    return this.httpService.request<RoomDTO, null>(`/rooms/${id}`, NetMethod.Put, dto);
  }

  /** 删除房间 */
  remove(id: number): Promise<null> {
    return this.httpService.request<null, null>(`/rooms/${id}`, NetMethod.Delete, null);
  }
}
