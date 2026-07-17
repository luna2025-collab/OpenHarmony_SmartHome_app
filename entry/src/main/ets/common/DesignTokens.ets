// common/DesignTokens.ets
// 全局设计 Token + 主题切换（多套配色方案）
// 2026-07-15: 新增主题切换能力
//   - THEMES: 六套配色方案
//       暖棕原木 / 灰蓝科技 / 奶雾青柠
//       深空暗黑 / 银白极简 / 星云紫蓝
//   - getThemeTokens(key): 按 key 取对应 token 集合
//   - ThemeManager: 持久化 + AppStorage 广播
//   - 页面只需把 C.x 换成 this.t().x + @StorageLink('app_theme') 即可实时换肤
import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';

/** 主题色板(token 名空间,与 AppColorTokens 对齐) */
export interface ThemeTokens {
  // 背景 / 卡片
  bg: string;             // 页面主背景
  cardWhite: string;       // 纯白卡片
  cardWhiteWarm: string;   // 暖白卡片(可选)
  cardDark: string;        // 灰底/二级卡片
  // 主色 / 强调
  wood: string;            // 主按钮 / 强调色 (原: 原木棕, 一: 雾霾蓝, 二: 灰调豆绿)
  woodSoft: string;        // 次按钮 / 浅底
  woodLight: string;       // 浅底图标
  woodDeep: string;        // 深色按下态
  forest: string;          // 在线 / 成功态高亮
  // 文字
  textPri: string;
  textSec: string;
  textTert: string;
  // 装饰
  gold: string;            // 装饰线/金线 (原: 香槟金, 一: 冷调浅蓝, 二: 浅青绿)
  goldDeep: string;        // 深装饰
  goldSoft: string;        // 浅装饰
  // 边框 / 阴影
  border: string;
  shadow: string;          // 阴影主色(rgba)
  shadowLight: string;     // 阴影次色(rgba)
  inputBg: string;
  // 状态
  danger: string;
  dangerSoft: string;
  success: string;
}

/** 主题方案标识 */
export type ThemeKey = 'warmWood' | 'coolBlue' | 'mintGreen' | 'darkSpace' | 'silverWhite' | 'nebulaPurple';

/** 主题展示元数据(供 UI 列表展示) */
export interface ThemeMeta {
  key: ThemeKey;
  name: string;
  subtitle: string;
  audience: string;
  previewBg: string;
  previewPrimary: string;
  previewAccent: string;
  previewHighlight: string;
}

/* ============ 三套配色方案 ============ */

// 方案 0(保留): 原木暖奶油风 — 新中式 / 实木 / 中年用户
const WARM_WOOD: ThemeTokens = {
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

// 方案一: 极冷静谧・灰蓝科技风 — 现代极简 / 出租公寓 / 数码爱好者
const COOL_BLUE: ThemeTokens = {
  bg: '#F5F7FA',
  cardWhite: '#FFFFFF',
  cardWhiteWarm: '#F7F9FC',
  cardDark: '#E8ECF2',
  wood: '#4A7BA7',
  woodSoft: '#C8D6E5',
  woodLight: '#E2EAF3',
  woodDeep: '#365C82',
  forest: '#38B0C1',
  textPri: '#2A3342',
  textSec: '#748399',
  textTert: '#A1ACBC',
  gold: '#8AA6C2',
  goldDeep: '#7398BF',
  goldSoft: '#9CB8D8',
  border: '#E2E7EF',
  shadow: 'rgba(74, 123, 167, 0.12)',
  shadowLight: 'rgba(74, 123, 167, 0.06)',
  inputBg: '#F2F5F9',
  danger: '#E04B5A',
  dangerSoft: '#FBE3E6',
  success: '#38B0C1'
};

// 方案二: 治愈奶雾・青柠清新风 — ins 奶油风 / 小户型 / 年轻女性
const MINT_GREEN: ThemeTokens = {
  bg: '#F6FAF7',
  cardWhite: '#FFFFFF',
  cardWhiteWarm: '#FAFCF9',
  cardDark: '#E4EDE6',
  wood: '#76A889',
  woodSoft: '#C9E0D3',
  woodLight: '#E2F0E6',
  woodDeep: '#55866B',
  forest: '#52C19A',
  textPri: '#2E3A33',
  textSec: '#708C7D',
  textTert: '#A3B8AB',
  gold: '#86C29F',
  goldDeep: '#72B891',
  goldSoft: '#9FD8B7',
  border: '#E0EAE3',
  shadow: 'rgba(118, 168, 137, 0.12)',
  shadowLight: 'rgba(118, 168, 137, 0.06)',
  inputBg: '#F1F6F2',
  danger: '#D87A6A',
  dangerSoft: '#FBEAE5',
  success: '#52C19A'
};

// 方案三: 深空暗黑科技 — 夜间中控 / 床头控制 / 电竞房 / 深色全屋
const DARK_SPACE: ThemeTokens = {
  bg: '#12161D',
  cardWhite: '#1E242E',
  cardWhiteWarm: '#232B36',
  cardDark: '#0D1015',
  wood: '#2588F0',
  woodSoft: '#2A394F',
  woodLight: '#1A2A40',
  woodDeep: '#1A6FD0',
  forest: '#00D4FF',
  textPri: '#F2F5FA',
  textSec: '#8A9BB3',
  textTert: '#5A6878',
  gold: '#3A9EFF',
  goldDeep: '#2886E8',
  goldSoft: '#64B8FF',
  border: '#2A3441',
  shadow: 'rgba(37, 136, 240, 0.32)',
  shadowLight: 'rgba(37, 136, 240, 0.16)',
  inputBg: '#0F141B',
  danger: '#FF5572',
  dangerSoft: '#3A1F26',
  success: '#00D4FF'
};

// 方案四: 银白极简科技 — 日常白天 / 轻奢精装 / 白色极简
const SILVER_WHITE: ThemeTokens = {
  bg: '#F8FAFD',
  cardWhite: '#FFFFFF',
  cardWhiteWarm: '#FCFDFE',
  cardDark: '#E6ECF5',
  wood: '#3672D9',
  woodSoft: '#C1D2ED',
  woodLight: '#E2EAF6',
  woodDeep: '#2858B0',
  forest: '#14C2E8',
  textPri: '#1F2937',
  textSec: '#6B7A94',
  textTert: '#9AA8BD',
  gold: '#6098E6',
  goldDeep: '#4280D8',
  goldSoft: '#8CB4F0',
  border: '#E1E8F2',
  shadow: 'rgba(54, 114, 217, 0.12)',
  shadowLight: 'rgba(54, 114, 217, 0.06)',
  inputBg: '#F1F5FB',
  danger: '#E0464F',
  dangerSoft: '#FBE3E4',
  success: '#14C2E8'
};

// 方案五: 星云紫蓝未来科技 — 年轻潮流 / 电竞家居 / 网红公寓
const NEBULA_PURPLE: ThemeTokens = {
  bg: '#F7F6FC',
  cardWhite: '#FFFFFF',
  cardWhiteWarm: '#FBFAFE',
  cardDark: '#E9E4F5',
  wood: '#7258D1',
  woodSoft: '#D4C9F0',
  woodLight: '#E8E1F7',
  woodDeep: '#5840B0',
  forest: '#9D6BFF',
  textPri: '#2D283E',
  textSec: '#80749C',
  textTert: '#A89FBA',
  gold: '#9178E0',
  goldDeep: '#7F64D6',
  goldSoft: '#B29CF2',
  border: '#E1D9F0',
  shadow: 'rgba(114, 88, 209, 0.12)',
  shadowLight: 'rgba(114, 88, 209, 0.06)',
  inputBg: '#F1EEFA',
  danger: '#D05A8E',
  dangerSoft: '#FBE3EE',
  success: '#9D6BFF'
};

/** 主题注册表类型(key → token 集合) */
export interface ThemeMap {
  warmWood: ThemeTokens;
  coolBlue: ThemeTokens;
  mintGreen: ThemeTokens;
  darkSpace: ThemeTokens;
  silverWhite: ThemeTokens;
  nebulaPurple: ThemeTokens;
}

/** 主题注册表 */
export const THEMES: ThemeMap = {
  warmWood: WARM_WOOD,
  coolBlue: COOL_BLUE,
  mintGreen: MINT_GREEN,
  darkSpace: DARK_SPACE,
  silverWhite: SILVER_WHITE,
  nebulaPurple: NEBULA_PURPLE
};

/** 主题展示元数据(顺序即 UI 展示顺序) */
export const THEME_OPTIONS: ThemeMeta[] = [
  {
    key: 'warmWood',
    name: '原木暖奶油',
    subtitle: '暖棕原木',
    audience: '新中式 / 复古实木 / 中年用户',
    previewBg: '#F9F7F2',
    previewPrimary: '#A67C52',
    previewAccent: '#C9A876',
    previewHighlight: '#5F9E8C'
  },
  {
    key: 'coolBlue',
    name: '极冷静谧',
    subtitle: '灰蓝科技',
    audience: '现代极简 / 精装公寓 / 数码爱好者',
    previewBg: '#F5F7FA',
    previewPrimary: '#4A7BA7',
    previewAccent: '#8AA6C2',
    previewHighlight: '#38B0C1'
  },
  {
    key: 'mintGreen',
    name: '治愈奶雾',
    subtitle: '青柠清新',
    audience: 'ins 奶油风 / 小户型 / 年轻女性',
    previewBg: '#F6FAF7',
    previewPrimary: '#76A889',
    previewAccent: '#86C29F',
    previewHighlight: '#52C19A'
  },
  {
    key: 'darkSpace',
    name: '深空暗黑',
    subtitle: '冰蓝霓虹',
    audience: '夜间中控 / 床头控制 / 电竞房 / 深色全屋',
    previewBg: '#12161D',
    previewPrimary: '#2588F0',
    previewAccent: '#3A9EFF',
    previewHighlight: '#00D4FF'
  },
  {
    key: 'silverWhite',
    name: '银白极简',
    subtitle: '科技纯白',
    audience: '日常白天 / 轻奢精装 / 白色极简家装',
    previewBg: '#F8FAFD',
    previewPrimary: '#3672D9',
    previewAccent: '#6098E6',
    previewHighlight: '#14C2E8'
  },
  {
    key: 'nebulaPurple',
    name: '星云紫蓝',
    subtitle: '未来潮流',
    audience: '年轻潮流 / 电竞家居 / 网红公寓',
    previewBg: '#F7F6FC',
    previewPrimary: '#7258D1',
    previewAccent: '#9178E0',
    previewHighlight: '#9D6BFF'
  }
];

/** 根据 key 取 token,未知 key 回落暖棕(默认) */
export function getThemeTokens(key: string | undefined | null): ThemeTokens {
  if (key === 'coolBlue') return COOL_BLUE;
  if (key === 'mintGreen') return MINT_GREEN;
  if (key === 'darkSpace') return DARK_SPACE;
  if (key === 'silverWhite') return SILVER_WHITE;
  if (key === 'nebulaPurple') return NEBULA_PURPLE;
  return WARM_WOOD;
}

/** 默认主题 */
export const DEFAULT_THEME: ThemeKey = 'warmWood';

/* ============ 旧 AppColorTokens 兼容层 ============ */
// 历史代码使用 `C.bg / C.wood / ...`,保留同名导出以减少破坏性改动。
// 但 token 内容 = 默认暖棕;真正跟随主题请用 `getThemeTokens(themeKey)` 或本页 `t` 属性。
export const C: ThemeTokens = WARM_WOOD;

/* ============ 标准圆角 / 间距(无主题色依赖,保持不变) ============ */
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

/* ============ 主题切换管理器 ============ */
const THEME_PREFS: string = 'app_settings';
const THEME_KEY_STORAGE: string = 'app_theme';

class ThemeManager {
  /** 当前生效主题 key(AppStorage 中的值,UI 通过 @StorageLink 监听) */
  current(): ThemeKey {
    const v = AppStorage.get<string>(THEME_KEY_STORAGE);
    if (v === 'coolBlue' || v === 'mintGreen' || v === 'darkSpace' || v === 'silverWhite' || v === 'nebulaPurple') return v;
    return DEFAULT_THEME;
  }

  /** 立即切换主题(写入 AppStorage 触发 UI 重建) */
  apply(key: ThemeKey): void {
    AppStorage.setOrCreate<string>(THEME_KEY_STORAGE, key);
  }

  /**
   * 首次启动时读取持久化偏好;
   * 需在 windowStage.loadContent 之前调用,确保首帧就是用户主题。
   */
  async restoreFromStorage(context: common.UIAbilityContext): Promise<ThemeKey> {
    try {
      const pref = await preferences.getPreferences(context, THEME_PREFS);
      const saved = await pref.get(THEME_KEY_STORAGE, DEFAULT_THEME) as string;
      const k: ThemeKey =
        (saved === 'coolBlue' || saved === 'mintGreen' || saved === 'darkSpace' || saved === 'silverWhite' || saved === 'nebulaPurple' || saved === 'warmWood')
          ? (saved as ThemeKey) : DEFAULT_THEME;
      AppStorage.setOrCreate<string>(THEME_KEY_STORAGE, k);
      return k;
    } catch (e) {
      console.warn(`ThemeManager.restoreFromStorage failed: ${JSON.stringify(e)}`);
      AppStorage.setOrCreate<string>(THEME_KEY_STORAGE, DEFAULT_THEME);
      return DEFAULT_THEME;
    }
  }

  /** 持久化当前主题到 preferences */
  async persist(context: common.UIAbilityContext, key: ThemeKey): Promise<void> {
    try {
      const pref = await preferences.getPreferences(context, THEME_PREFS);
      await pref.put(THEME_KEY_STORAGE, key);
      await pref.flush();
    } catch (e) {
      console.warn(`ThemeManager.persist failed: ${JSON.stringify(e)}`);
    }
  }
}

export const ThemeMgr = new ThemeManager();

/* ============ 设备图标视觉(与主题弱相关,保留原映射) ============ */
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

export function deviceTypeVisual(typeId: number, fallbackCode?: string): DeviceVisual {
  switch (typeId) {
    case 1: return { iconOn: $r('app.media.icon_light2'), iconOff: $r('app.media.icon_light1'), bg: '#FFF1D6', fg: '#C28A2D' };
    case 2: return { iconOn: $r('app.media.icon_AC2'), iconOff: $r('app.media.icon_AC1'), bg: '#E0F1F4', fg: '#3E8FA6' };
    case 3: return { iconOn: $r('app.media.icon_curtain2'), iconOff: $r('app.media.icon_curtain1'), bg: '#E5EDF6', fg: '#3F6EA8' };
    case 4: return { iconOn: $r('app.media.icon_fan2'), iconOff: $r('app.media.icon_fan1'), bg: '#E6F0EC', fg: '#3F8273' };
    case 5: return { iconOn: $r('app.media.icon_sensing2'), iconOff: $r('app.media.icon_sensing1'), bg: '#F4E9E2', fg: '#A65C3A' };
    case 6: return { iconOn: $r('app.media.icon_Safety2'), iconOff: $r('app.media.icon_Safety1'), bg: '#F1E3E3', fg: '#9F3A3A' };
    case 7: return { iconOn: $r('app.media.icon_Safety2'), iconOff: $r('app.media.icon_Safety1'), bg: '#F1E3E3', fg: '#9F3A3A' };
    default:
      return deviceVisual(fallbackCode);
  }
}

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

export function roleLabel(role: string | null | undefined): string {
  switch (role) {
    case 'owner': return '房主';
    case 'admin': return '管理员';
    case 'member': return '成员';
    case 'user': return '普通用户';
    default: return role || '--';
  }
}

export function formatDate(iso: string | null | undefined): string {
  if (!iso) return '--';
  const idx = iso.indexOf('T');
  return idx > 0 ? iso.substring(0, idx) : iso;
}