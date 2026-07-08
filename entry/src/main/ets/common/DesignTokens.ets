// common/DesignTokens.ets
// 全局设计 Token(轻奢极简 + 香槟金点缀 + 原木棕)
export interface AppColorTokens {
  bg: string;
  cardWhite: string;
  cardWhiteWarm: string;
  cardDark: string;
  wood: string;
  woodSoft: string;
  woodLight: string;
  woodDeep: string;
  forest: string;
  textPri: string;
  textSec: string;
  textTert: string;
  gold: string;
  goldDeep: string;
  goldSoft: string;
  border: string;
  shadow: string;
  shadowLight: string;
  inputBg: string;
  danger: string;
  dangerSoft: string;
  success: string;
}

export const C: AppColorTokens = {
  bg: '#F9F7F2',
  cardWhite: '#FFFFFF',
  cardWhiteWarm: '#FDFBF7',
  cardDark: '#EFEBE4',
  wood: '#A67C52',
  woodSoft: '#D9CFC1',
  woodLight: '#F3EDE5',
  woodDeep: '#8E6840',
  forest: '#5F9E8C',
  textPri: '#3D362E',
  textSec: '#8C7F70',
  textTert: '#B8AC9C',
  gold: '#C9A876',
  goldDeep: '#B89968',
  goldSoft: '#D4B97F',
  border: '#EFE9DD',
  shadow: 'rgba(166, 124, 82, 0.10)',
  shadowLight: 'rgba(166, 124, 82, 0.06)',
  inputBg: '#FAF8F4',
  danger: '#FA2A2D',
  dangerSoft: '#FBE3E4',
  success: '#5F9E8C'
};

/** 标准圆角 */
export interface RadiusTokens {
  sm: number;
  md: number;
  lg: number;
  xl: number;
  pill: number;
}
export const RADIUS: RadiusTokens = {
  sm: 8,
  md: 12,
  lg: 16,
  xl: 20,
  pill: 999
};

/** 标准间距(可统一后续页面风格) */
export interface SpaceTokens {
  xs: number;
  sm: number;
  md: number;
  lg: number;
  xl: number;
  xxl: number;
}
export const SPACE: SpaceTokens = {
  xs: 4,
  sm: 8,
  md: 12,
  lg: 16,
  xl: 20,
  xxl: 24
};

/** 设备类型 -> SVG 图标资源 + 背景/前景色
 *  iconOn  :设备处于「已开/已激活/已选中」状态时显示(对应 *_2.svg)
 *  iconOff :设备处于「关闭/未选中」状态时显示(对应 *_1.svg)
 *  bg      :图标背景圆色(保留)
 *  fg      :旧字段,保留兼容(无引用可去掉)
 */
export interface DeviceVisual {
  iconOn: Resource;
  iconOff: Resource;
  bg: string;
  fg: string;
}

export function deviceVisual(typeCode: string | null | undefined): DeviceVisual {
  const code = (typeCode || '').toUpperCase();
  switch (code) {
    case 'LIGHT':
    case 'BULB':
      return { iconOn: $r('app.media.icon_light2'), iconOff: $r('app.media.icon_light1'), bg: '#FFF1D6', fg: '#C28A2D' };
    case 'CURTAIN':
      return { iconOn: $r('app.media.icon_curtain2'), iconOff: $r('app.media.icon_curtain1'), bg: '#E5EDF6', fg: '#3F6EA8' };
    case 'AC':
    case 'AIRCONDITIONER':
      return { iconOn: $r('app.media.icon_AC2'), iconOff: $r('app.media.icon_AC1'), bg: '#E0F1F4', fg: '#3E8FA6' };
    case 'SOCKET':
    case 'PLUG':
      return { iconOn: $r('app.media.icon_socket2'), iconOff: $r('app.media.icon_socket1'), bg: '#F1E5DA', fg: '#A36A36' };
    case 'FAN':
      return { iconOn: $r('app.media.icon_fan2'), iconOff: $r('app.media.icon_fan1'), bg: '#E6F0EC', fg: '#3F8273' };
    case 'SENSOR':
    case 'TEMP_SENSOR':
    case 'ENV':
      return { iconOn: $r('app.media.icon_sensing2'), iconOff: $r('app.media.icon_sensing1'), bg: '#F4E9E2', fg: '#A65C3A' };
    case 'SECURITY':
    case 'CAMERA':
    case 'DOOR':
      return { iconOn: $r('app.media.icon_Safety2'), iconOff: $r('app.media.icon_Safety1'), bg: '#F1E3E3', fg: '#9F3A3A' };
    case 'TV':
    case 'TELEVISION':
      return { iconOn: $r('app.media.icon_television2'), iconOff: $r('app.media.icon_television1'), bg: '#E8E1F1', fg: '#6C4FA8' };
    case 'SPEAKER':
      return { iconOn: $r('app.media.icon_all2'), iconOff: $r('app.media.icon_all1'), bg: '#EAF1E5', fg: '#5C8B3A' };
    default:
      return { iconOn: $r('app.media.icon_all2'), iconOff: $r('app.media.icon_all1'), bg: '#EFEBE4', fg: '#8C7F70' };
  }
}

/** 设备类型 typeId -> 图标资源(严格按后端 typeId 映射,2026-07-08 文档)
 *  后端设备类型列表(DeviceTypeVO.id / name / code):
 *    1 灯光 LIGHT
 *    2 空调 AC
 *    3 窗帘 CURTAIN
 *    4 风扇 FAN
 *    5 传感器 SENSOR
 *    6 门锁 LOCK
 *    7 摄像头 CAMERA
 *  优先使用 deviceTypeVisual(typeId);typeId 不在已知列表时回退到 deviceVisual(code)。
 */
export function deviceTypeVisual(typeId: number, fallbackCode?: string): DeviceVisual {
  switch (typeId) {
    case 1: // 灯光 LIGHT
      return { iconOn: $r('app.media.icon_light2'), iconOff: $r('app.media.icon_light1'), bg: '#FFF1D6', fg: '#C28A2D' };
    case 2: // 空调 AC
      return { iconOn: $r('app.media.icon_AC2'), iconOff: $r('app.media.icon_AC1'), bg: '#E0F1F4', fg: '#3E8FA6' };
    case 3: // 窗帘 CURTAIN
      return { iconOn: $r('app.media.icon_curtain2'), iconOff: $r('app.media.icon_curtain1'), bg: '#E5EDF6', fg: '#3F6EA8' };
    case 4: // 风扇 FAN
      return { iconOn: $r('app.media.icon_fan2'), iconOff: $r('app.media.icon_fan1'), bg: '#E6F0EC', fg: '#3F8273' };
    case 5: // 传感器 SENSOR
      return { iconOn: $r('app.media.icon_sensing2'), iconOff: $r('app.media.icon_sensing1'), bg: '#F4E9E2', fg: '#A65C3A' };
    case 6: // 门锁 LOCK — 复用安防图标
      return { iconOn: $r('app.media.icon_Safety2'), iconOff: $r('app.media.icon_Safety1'), bg: '#F1E3E3', fg: '#9F3A3A' };
    case 7: // 摄像头 CAMERA — 复用安防图标
      return { iconOn: $r('app.media.icon_Safety2'), iconOff: $r('app.media.icon_Safety1'), bg: '#F1E3E3', fg: '#9F3A3A' };
    default:
      // 回退:用 code 查表,避免后端新增 typeId 时图标丢失
      return deviceVisual(fallbackCode);
  }
}

/** 设备类型 code -> 中文标签 */
export function deviceTypeLabel(code: string | null | undefined): string {
  const c = (code || '').toUpperCase();
  switch (c) {
    case 'LIGHT':
    case 'BULB': return '灯';
    case 'CURTAIN': return '窗帘';
    case 'AC':
    case 'AIRCONDITIONER': return '空调';
    case 'SOCKET':
    case 'PLUG': return '插座';
    case 'FAN': return '风扇';
    case 'SENSOR':
    case 'TEMP_SENSOR': return '传感器';
    case 'SECURITY':
    case 'CAMERA': return '安防';
    case 'TV': return '电视';
    case 'SPEAKER': return '音响';
    default: return code || '设备';
  }
}

/** 角色显示名 */
export function roleLabel(role: string | null | undefined): string {
  switch (role) {
    case 'owner': return '房主';
    case 'admin': return '管理员';
    case 'member': return '成员';
    case 'user': return '普通用户';
    default: return role || '--';
  }
}

/** 日期格式化(去掉 T 之后的部分) */
export function formatDate(iso: string | null | undefined): string {
  if (!iso) return '--';
  const idx = iso.indexOf('T');
  return idx > 0 ? iso.substring(0, idx) : iso;
}
