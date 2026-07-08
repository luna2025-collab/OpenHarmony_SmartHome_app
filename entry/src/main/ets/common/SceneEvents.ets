// common/SceneEvents.ets
// 场景相关跨页面事件(基于 UIAbilityContext.eventHub)
import { common } from '@kit.AbilityKit';

/** 场景列表/详情变更事件(创建、编辑、删除、设备配置后触发) */
export const SCENE_CHANGED_EVENT: string = 'sceneChanged';

/** 触发场景变更事件,通知 ScenePage 重新加载 */
export function emitSceneChanged(): void {
  try {
    const ctx = getContext() as common.UIAbilityContext;
    ctx.eventHub.emit(SCENE_CHANGED_EVENT);
  } catch (e) {
    // eventHub 在某些启动期不可用,不影响主流程
    console.error('emitSceneChanged 失败: ' + JSON.stringify(e));
  }
}

/** 注册场景变更监听器(返回反注册函数,便于在 aboutToDisappear 中调用) */
export function onSceneChanged(callback: () => void): () => void {
  try {
    const ctx = getContext() as common.UIAbilityContext;
    ctx.eventHub.on(SCENE_CHANGED_EVENT, callback);
    return (): void => {
      try {
        ctx.eventHub.off(SCENE_CHANGED_EVENT, callback);
      } catch (e) {
        // ignore
      }
    };
  } catch (e) {
    console.error('onSceneChanged 注册失败: ' + JSON.stringify(e));
    return (): void => {};
  }
}
