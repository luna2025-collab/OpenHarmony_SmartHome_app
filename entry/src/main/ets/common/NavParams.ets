// common/NavParams.ets
// 跨页面路由参数(避免 ArkTS 内联对象字面量限制)

// 2026-07-04: 后端将 SceneDTO 的 roomId 改为 homeId,这里同步去掉 roomId 参数
export class CreateSceneNavParams {
  homeId: number;
  editMode: boolean;
  sceneId: number;

  constructor(homeId: number, editMode: boolean, sceneId: number) {
    this.homeId = homeId;
    this.editMode = editMode;
    this.sceneId = sceneId;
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
