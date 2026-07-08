// common/DeviceEvents.ets
// 设备相关跨页面事件(基于 UIAbilityContext.eventHub)
// 2026-07-07: 用于设备新增 / 编辑 / 删除后的跨页实时刷新通知
import { common } from '@kit.AbilityKit';

/** 设备列表/详情变更事件(创建、编辑、删除、状态变更后触发) */
export const DEVICE_CHANGED_EVENT: string = 'deviceChanged';

/** 触发设备变更事件,通知 DevicePage / RoomDetailPage 等重新加载 */
export function emitDeviceChanged(): void {
  try {
    const ctx = getContext() as common.UIAbilityContext;
    ctx.eventHub.emit(DEVICE_CHANGED_EVENT);
  } catch (e) {
    // eventHub 在某些启动期不可用,不影响主流程
    console.error('emitDeviceChanged 失败: ' + JSON.stringify(e));
  }
}

/** 注册设备变更监听器(返回反注册函数,便于在 aboutToDisappear 中调用) */
export function onDeviceChanged(callback: () => void): () => void {
  try {
    const ctx = getContext() as common.UIAbilityContext;
    ctx.eventHub.on(DEVICE_CHANGED_EVENT, callback);
    return (): void => {
      try {
        ctx.eventHub.off(DEVICE_CHANGED_EVENT, callback);
      } catch (e) {
        // ignore
      }
    };
  } catch (e) {
    console.error('onDeviceChanged 注册失败: ' + JSON.stringify(e));
    return (): void => {};
  }
}
