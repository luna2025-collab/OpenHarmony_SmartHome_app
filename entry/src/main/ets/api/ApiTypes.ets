// api/ApiTypes.ets
// 公共数据结构:对应后端附录
// 2026-07-04: SceneDTO 字段变更 roomId → homeId(后端不再需要房间)

// =============== 用户 ===============
export interface UserVO {
  id: number;
  username: string;
  nickname: string;
  phone: string;
  avatar: string | null;
  role: 'user' | 'admin' | string;
  gender?: number;
  createTime: string;
  updateTime: string;
}

export interface UserLoginInfo extends UserVO {
  token: string;
}

export interface UserUpdateDTO {
  nickname?: string;
  gender?: number;
  avatar?: string;
  oldPassword?: string;
  newPassword?: string;
}

// =============== 家庭 ===============
export interface HomeVO {
  id: number;
  name: string;
  address: string;
  role: 'owner' | 'member' | string;
  createTime: string;
}

export interface HomeDTO {
  name?: string;
  address?: string;
}

// =============== 家庭成员 ===============
export interface HomeMemberVO {
  id: number;
  homeId: number;
  userId: number;
  role: string;
  nickname: string;
  avatar: string;
  joinTime: string;
}

export interface JoinHomeVO {
  homeId: number;
  homeName: string;
  ownerId: number;
  ownerName: string;
}

// =============== 房间 ===============
export interface RoomVO {
  id: number;
  homeId: number;
  name: string;
  type: string;
  createTime: string;
}

export interface RoomDTO {
  homeId?: number;
  name?: string;
  type?: string;
}

// =============== 设备 ===============
export interface DeviceVO {
  id: number;
  roomId: number;
  roomName: string;
  typeId: number;
  typeName: string;
  name: string;
  deviceCode: string;
  status: string;
  gatewayId: number;
  gatewayType: string;
  createTime: string;
}

export interface DeviceDTO {
  roomId?: number;
  typeId?: number;
  name?: string;
  gatewayId?: number;
  status?: string;
}

export interface DeviceControlVO {
  deviceId: number;
  deviceName: string;
  status: string;
}

export interface DeviceDataVO {
  deviceId: number;
  deviceName: string;
  data: Record<string, string | number | boolean>;
}

export interface EnvironmentDataVO {
  temperature: number;
  humidity: number;
  light: number;
}

// =============== 家庭设备统计 ===============
export interface DeviceStatisticsVO {
  total: number;
  online: number;
  running: number;
}

// =============== 设备类型 ===============
export interface DeviceTypeVO {
  id: number;
  name: string;
  code: string;
}

export interface DeviceTypeDTO {
  id?: number;
  name?: string;
  code?: string;
}

// =============== 网关 ===============
export interface GatewayVO {
  id: number;
  ip: string;
  port: number;
  status: boolean;
  homeId: number;
  type: string;
}

export interface GatewayDTO {
  ip?: string;
  port?: number;
  type?: string;
  homeId?: number;
}
export interface SceneVO {
  id: number;
  homeId: number;
  name: string;
  description: string;
  createTime: string;
  deviceList?: SceneDeviceVO[];
}
// api/ApiTypes.ets
export interface SceneDTO {
  homeId: number;  // 后端现在需要的字段：家庭ID(原来是 roomId)
  name: string;
  description?: string;
}

export interface SceneDeviceVO {
  id: number;
  sceneId: number;
  deviceId: number;
  deviceName: string;
  targetStatus: string;
}

export interface SceneDeviceDTO {
  deviceId: number;
  targetStatus: string;
}

// ✅ 第一步：先定义 SceneDeviceConfigItem
export interface SceneDeviceConfigItem {
  deviceId: number;
  targetStatus: 'on' | 'off' | 'warm' | 'cold';
}

// ✅ 第二步：再在 SceneConfigureDTO 中使用它
export interface SceneConfigureDTO {
  devices: SceneDeviceConfigItem[];
}

// 场景更新请求(PUT /scenes/{id})
// 任意字段可选,只传需要修改的部分:
//   - name        : 修改场景名称
//   - description : 修改场景描述(传空串可清空描述)
//   - devices     : 替换设备配置,空数组 [] 表示清空所有设备;
//                   字段不存在(不传)则保持后端现有设备配置不变
export interface SceneUpdateDTO {
  name?: string;
  description?: string;
  devices?: SceneDeviceConfigItem[];
}


// =============== 自动化规则 ===============
export interface AutomationRuleVO {
  id: number;
  name: string;
  triggerCondition: string;
  actionContent: string;
  status: number; // 1启用 0禁用
  homeId: number;
  lastTriggerTime: string | null;
  createTime: string;
}

export interface AutomationRuleDTO {
  name?: string;
  triggerCondition?: string;
  actionContent?: string;
  status?: number;
  homeId?: number;
}

// =============== 设备指令 ===============
export interface CommandVO {
  id: number;
  command: string;
  description: string;
  deviceId: number;
  resultStatus: string;
}

export interface CommandDTO {
  deviceId?: number;
  command?: string;
  description?: string;
  resultStatus?: string;
}

// =============== 分页 ===============
export interface PageResult<T> {
  records: T[];
  total: number;
}

// =============== AI 聊天消息 ===============
export interface ChatMessage {
  role: 'user' | 'assistant' | 'system';
  content: string;
}
