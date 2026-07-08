// api/DeviceTypeApi.ets
// 设备类型管理(增删改查,后台使用;APP 端仅查询)
import { HeepService } from '../net/HeepService';
import { NetMethod } from '../net/HttpTypes';
import { DeviceTypeVO, DeviceTypeDTO } from './ApiTypes';

export class DeviceTypeApi {
  private httpService = HeepService.getInstance();

  /** 查询全部设备类型 */
  list(): Promise<DeviceTypeVO[]> {
    return this.httpService.request<null, DeviceTypeVO[]>(
      '/devicetypes',
      NetMethod.Get,
      null
    );
  }

  /** 根据 ID 查询 */
  getById(id: number): Promise<DeviceTypeVO> {
    return this.httpService.request<null, DeviceTypeVO>(
      `/devicetypes/${id}`,
      NetMethod.Get,
      null
    );
  }

  /** 创建设备类型(管理端) */
  create(dto: DeviceTypeDTO): Promise<null> {
    return this.httpService.request<DeviceTypeDTO, null>(
      '/devicetypes',
      NetMethod.Post,
      dto
    );
  }

  /** 更新设备类型(管理端) */
  update(dto: DeviceTypeDTO): Promise<null> {
    return this.httpService.request<DeviceTypeDTO, null>(
      '/devicetypes',
      NetMethod.Put,
      dto
    );
  }

  /** 删除设备类型(管理端) */
  remove(id: number): Promise<null> {
    return this.httpService.request<null, null>(
      `/devicetypes/${id}`,
      NetMethod.Delete,
      null
    );
  }
}
