// common/NavParams.ets
// 跨页面路由参数(避免 ArkTS 内联对象字面量限制)

// 2026-07-04: 后端将 SceneDTO 的 roomId 改为 homeId,这里同步去掉 roomId 参数
// 2026-07-17: 新增 source 字段,区分「我的场景/定时场景/模板配置」来源
export type SceneCreateSource = 'scene' | 'schedule' | 'template';

export class CreateSceneNavParams {
  homeId: number;
  editMode: boolean;
  sceneId: number;
  source: SceneCreateSource;

  constructor(homeId: number, editMode: boolean, sceneId: number, source: SceneCreateSource = 'scene') {
    this.homeId = homeId;
    this.editMode = editMode;
    this.sceneId = sceneId;
    this.source = source;
  }
}

// 2026-07-17: 新增定时场景新建/编辑页路由参数
export class CreateScheduleSceneNavParams {
  homeId: number;
  editMode: boolean;
  scheduleId: number;

  constructor(homeId: number, editMode: boolean, scheduleId: number) {
    this.homeId = homeId;
    this.editMode = editMode;
    this.scheduleId = scheduleId;
  }
}

// 2026-07-17: 新增场景模板配置页路由参数
export class TemplateConfigNavParams {
  homeId: number;
  presetKey: string;

  constructor(homeId: number, presetKey: string) {
    this.homeId = homeId;
    this.presetKey = presetKey;
  }
}

export class RoomAddDeviceNavParams {
  roomId: number;
  roomName: string;
  constructor(roomId: number, roomName: string) {
    this.roomId = roomId;
    this.roomName = roomName;
  }
}

export class EditDeviceNavParams {
  editMode: boolean;
  deviceId: number;
  deviceName: string;
  deviceTypeId: number;
  deviceStatus: string;
  roomId: number;
  // 2026-07-07: 增加 roomName 字段,确保 AddDevicePage 房间选择器默认展示正确
  roomName: string;
  // 2026-07-07: 后端 POST/PUT /devices 的 gatewayId 为必填,编辑时需带入原网关
  gatewayId: number;
  constructor(editMode: boolean, deviceId: number, deviceName: string,
    deviceTypeId: number, deviceStatus: string, roomId: number, roomName: string,
    gatewayId: number) {
    this.editMode = editMode;
    this.deviceId = deviceId;
    this.deviceName = deviceName;
    this.deviceTypeId = deviceTypeId;
    this.deviceStatus = deviceStatus;
    this.roomId = roomId;
    this.roomName = roomName;
    this.gatewayId = gatewayId;
  }
}

export class DeviceControlNavParams {
  deviceId: number;
  deviceName: string;
  deviceType: string;
  // 2026-07-08: 携带后端 typeId,确保控制页/详情页用 deviceTypeVisual(typeId) 找图标
  deviceTypeId: number;
  constructor(deviceId: number, deviceName: string, deviceType: string, deviceTypeId: number) {
    this.deviceId = deviceId;
    this.deviceName = deviceName;
    this.deviceType = deviceType;
    this.deviceTypeId = deviceTypeId;
  }
}
