// api/SceneApi.ets
// 场景管理
import { HeepService } from '../net/HeepService';
import { NetMethod, ReqOptWithQuery, QueryMap } from '../net/HttpTypes';
import {
  SceneVO,
  SceneDTO,
  SceneConfigureDTO,
  SceneUpdateDTO
} from './ApiTypes';

export class SceneApi {
  private httpService = HeepService.getInstance();

  /** 创建场景
   *  后端可能直接将新 ID 放在 data(数字),也可能返回完整场景对象,
   *  甚至在某些实现下 data 是 null。这里统一做防御性解析。
   *  当 data 无法解析时,会回退到「拉取列表 → 按名称匹配最新一条」,
   *  以兼容返回 data:null 的老后端(需要传入 homeId 才能拉列表)。
   */
  // api/SceneApi.ets
  async create(dto: SceneDTO, homeId?: number): Promise<number> {
    const data = await this.httpService.request<SceneDTO, number | SceneVO | null>(
      '/scenes',
      NetMethod.Post,
      dto
    );
    // 1) data 直接是数字
    if (typeof data === 'number' && data > 0) {
      return data;
    }
    // 2) data 是字符串数字(部分后端序列化习惯)
    if (typeof data === 'string') {
      const n = Number(data);
      if (!isNaN(n) && n > 0) return n;
    }
    // 3) data 是场景对象(部分接口会把整个 scene 返回)
    if (data !== null && typeof data === 'object' && typeof (data as SceneVO).id === 'number' && (data as SceneVO).id > 0) {
      return (data as SceneVO).id;
    }
    // 4) data 缺失 → 兜底:按名称回查
    console.warn('SceneApi.create: 后端未返回 sceneId,尝试按名称回查: ' + dto.name);
    const hid = typeof homeId === 'number' && homeId > 0 ? homeId : 0;
    if (hid <= 0) {
      throw new Error('创建场景失败:后端未返回场景 ID,且缺少 homeId 无法回查');
    }
    const scenes = await this.list(hid);
    let latest: SceneVO | null = null;
    for (let i = 0; i < scenes.length; i++) {
      if (scenes[i].name === dto.name) {
        if (latest === null || scenes[i].id > latest.id) {
          latest = scenes[i];
        }
      }
    }
    if (latest !== null && latest.id > 0) {
      console.warn('SceneApi.create: 回查到场景 ' + dto.name + ' id=' + latest.id);
      return latest.id;
    }
    throw new Error('创建场景失败:后端未返回场景 ID,且列表中未找到同名场景');
  }
  /** 配置场景设备 */
  configureDevices(sceneId: number, body: SceneConfigureDTO): Promise<null> {
    if (!Number.isFinite(sceneId) || sceneId <= 0) {
      // 防止出现 /scenes/null/devices 这种请求
      return Promise.reject(new Error('无效的场景 ID,已跳过设备配置'));
    }
    return this.httpService.request<SceneConfigureDTO, null>(
      `/scenes/${sceneId}/devices`,
      NetMethod.Post,
      body
    );
  }

  /** 获取家庭场景列表 */
  list(homeId: number): Promise<SceneVO[]> {
    const q = new QueryMap(); q.set('homeId', homeId);
    return this.httpService.request<null, SceneVO[]>(
      '/scenes/list',
      NetMethod.Get,
      null,
      new ReqOptWithQuery(q)
    );
  }

  /** 场景详情 */
  getDetail(id: number): Promise<SceneVO> {
    return this.httpService.request<null, SceneVO>(
      `/scenes/${id}`,
      NetMethod.Get,
      null
    );
  }

  /**
   * 更新场景(PUT /scenes/{id})
   *  按后端约定,body 中只传需要修改的字段:
   *   - name / description : 修改后立即生效
   *   - devices: 替换设备配置;空数组 [] 表示清空所有设备;
   *              字段不存在(不传)则保持现有设备配置不变
   *  注意:这里不会阻止传空对象,是否触发请求由调用方决定
   */
  update(id: number, dto: SceneUpdateDTO): Promise<null> {
    if (!Number.isFinite(id) || id <= 0) {
      return Promise.reject(new Error('无效的场景 ID,无法更新'));
    }
    return this.httpService.request<SceneUpdateDTO, null>(
      `/scenes/${id}`,
      NetMethod.Put,
      dto
    );
  }

  /** 执行场景 */
  execute(id: number): Promise<null> {
    if (!Number.isFinite(id) || id <= 0) {
      return Promise.reject(new Error('无效的场景 ID,无法执行'));
    }
    return this.httpService.request<null, null>(
      `/scenes/${id}/execute`,
      NetMethod.Post,
      null
    );
  }

  /** 删除场景 */
  remove(id: number): Promise<null> {
    if (!Number.isFinite(id) || id <= 0) {
      return Promise.reject(new Error('无效的场景 ID,无法删除'));
    }
    return this.httpService.request<null, null>(
      `/scenes/${id}`,
      NetMethod.Delete,
      null
    );
  }
}
