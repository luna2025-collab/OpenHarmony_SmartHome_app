// api/DeviceApi.ets
// 设备管理 + 控制 + 传感器数据
import { HeepService } from '../net/HeepService';
import { NetMethod, ReqOptWithQuery, QueryMap } from '../net/HttpTypes';
import {
  DeviceVO,
  DeviceDTO,
  DeviceControlVO,
  DeviceDataVO,
  EnvironmentDataVO,
  DeviceStatisticsVO
} from './ApiTypes';

export { DeviceDTO };

export class DeviceApi {
  private httpService = HeepService.getInstance();

  /** 添加设备 */
  add(dto: DeviceDTO): Promise<null> {
    return this.httpService.request<DeviceDTO, null>('/devices', NetMethod.Post, dto);
  }

  /** 获取房间设备列表 */
  listByRoom(roomId: number): Promise<DeviceVO[]> {
    return this.httpService.request<null, DeviceVO[]>(
      `/devices/room/${roomId}`,
      NetMethod.Get,
      null
    );
  }

  /** 获取家庭全部设备 */
  listByHome(homeId: number): Promise<DeviceVO[]> {
    return this.httpService.request<null, DeviceVO[]>(
      `/devices/home/${homeId}`,
      NetMethod.Get,
      null
    );
  }

  /** 更新设备 */
  update(id: number, dto: DeviceDTO): Promise<null> {
    return this.httpService.request<DeviceDTO, null>(
      `/devices/${id}`,
      NetMethod.Put,
      dto
    );
  }

  /** 删除设备 */
  remove(id: number): Promise<null> {
    return this.httpService.request<null, null>(
      `/devices/${id}`,
      NetMethod.Delete,
      null
    );
  }

  /** 设备控制 */
  control(deviceId: number, commandId: number): Promise<DeviceControlVO> {
    return this.httpService.request<null, DeviceControlVO>(
      `/devices/${deviceId}/command/${commandId}`,
      NetMethod.Post,
      null
    );
  }

  /** 读取传感器数据 */
  getData(deviceId: number, commandId: number): Promise<DeviceDataVO> {
    return this.httpService.request<null, DeviceDataVO>(
      `/devices/${deviceId}/data/${commandId}`,
      NetMethod.Get,
      null
    );
  }
  getElectricityMeter(deviceId:number,commandId:number):Promise<DeviceDataVO>{
    return this.httpService.request<null,DeviceDataVO>(
      `/devices/${deviceId}/data/${commandId}`,
      NetMethod.Get,
      null
    )
  }

  /** 环境数据(温度/湿度/光照) */
  getEnvironment(roomId: number): Promise<EnvironmentDataVO> {
    const q = new QueryMap(); q.set('roomId', roomId);
    return this.httpService.request<null, EnvironmentDataVO>(
      '/devices/environment',
      NetMethod.Get,
      null,
      new ReqOptWithQuery(q)
    );
  }

  /** 家庭设备统计(总设备 / 在线 / 运行中) */
  statistics(homeId: number): Promise<DeviceStatisticsVO> {
    const q = new QueryMap(); q.set('homeId', homeId);
    return this.httpService.request<null, DeviceStatisticsVO>(
      '/devices/statistics',
      NetMethod.Get,
      null,
      new ReqOptWithQuery(q)
    );
  }
}
