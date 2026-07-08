// common/RoomEvents.ets
// 房间相关跨页面事件(基于 UIAbilityContext.eventHub)
// 2026-07-07: 用于房间新增 / 编辑 / 删除后的跨页实时刷新通知
import { common } from '@kit.AbilityKit';

/** 房间列表变更事件(创建、编辑、删除后触发) */
export const ROOM_CHANGED_EVENT: string = 'roomChanged';

/** 触发房间变更事件,通知 HomePage / DevicePage 等重新加载 */
export function emitRoomChanged(): void {
  try {
    const ctx = getContext() as common.UIAbilityContext;
    ctx.eventHub.emit(ROOM_CHANGED_EVENT);
  } catch (e) {
    // eventHub 在某些启动期不可用,不影响主流程
    console.error('emitRoomChanged 失败: ' + JSON.stringify(e));
  }
}

/** 注册房间变更监听器(返回反注册函数,便于在 aboutToDisappear 中调用) */
export function onRoomChanged(callback: () => void): () => void {
  try {
    const ctx = getContext() as common.UIAbilityContext;
    ctx.eventHub.on(ROOM_CHANGED_EVENT, callback);
    return (): void => {
      try {
        ctx.eventHub.off(ROOM_CHANGED_EVENT, callback);
      } catch (e) {
        // ignore
      }
    };
  } catch (e) {
    console.error('onRoomChanged 注册失败: ' + JSON.stringify(e));
    return (): void => {};
  }
}
