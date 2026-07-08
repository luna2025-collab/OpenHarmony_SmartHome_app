// common/SmartScenePresets.ets
// 智能场景预设:在前端内置若干常用组合,支持一键生成并执行。
// 这些预设只是「设备动作模板」,真正落地时仍通过现有 /scenes 接口持久化,
// 因此可以与用户自建场景一起被编辑/删除。

import { DeviceVO } from '../api/ApiTypes';

export type PresetTargetStatus = 'on' | 'off' | 'warm' | 'cold';

export interface PresetDeviceAction {
  /** 匹配设备类型 code(大写) */
  matchType: string[];
  /** 房间类型(可选,空表示任意) */
  matchRoomType?: string[];
  /** 关键字匹配设备名称(可选,空表示任意) */
  matchNameKeywords?: string[];
  /** 目标状态 */
  targetStatus: PresetTargetStatus;
  /** 人类可读的描述,用于 Toast */
  description: string;
}

export interface SmartScenePreset {
  /** 预设 key,创建场景时也会用作默认 description 前缀 */
  key: string;
  /** 显示名称 */
  name: string;
  /** 简短描述 */
  description: string;
  /** 图标 */
  emoji: string;
  /** 渐变背景(浅) */
  bg: string;
  /** 渐变背景(深) */
  bgDeep: string;
  /** 设备动作列表 */
  actions: PresetDeviceAction[];
}

/** 匹配结果项 */
export interface PresetMatchItem {
  device: DeviceVO;
  targetStatus: PresetTargetStatus;
  description: string;
}

export const SMART_SCENE_PRESETS: SmartScenePreset[] = [
  {
    key: 'go_home',
    name: '回家模式',
    description: '打开玄关灯,客厅空调自动启动',
    emoji: '🏡',
    bg: '#FFE8D6',
    bgDeep: '#F3B26A',
    actions: [
      { matchType: ['LIGHT', 'BULB'], matchNameKeywords: ['玄关', '入户', '门口'], targetStatus: 'on', description: '打开玄关灯' },
      { matchType: ['AC', 'AIRCONDITIONER'], matchRoomType: ['living', '客厅'], targetStatus: 'cold', description: '客厅空调制冷' }
    ]
  },
  {
    key: 'leave_home',
    name: '离家模式',
    description: '关闭所有灯与空调,关闭窗帘',
    emoji: '🚶',
    bg: '#E0EAF5',
    bgDeep: '#6E92C2',
    actions: [
      { matchType: ['LIGHT', 'BULB'], targetStatus: 'off', description: '关闭所有灯' },
      { matchType: ['AC', 'AIRCONDITIONER'], targetStatus: 'off', description: '关闭所有空调' },
      { matchType: ['SOCKET', 'PLUG'], targetStatus: 'off', description: '关闭所有插座' },
      { matchType: ['CURTAIN'], targetStatus: 'off', description: '关闭窗帘' }
    ]
  },
  {
    key: 'sleep',
    name: '睡眠模式',
    description: '关闭主灯,保留夜灯,关闭窗帘',
    emoji: '🌙',
    bg: '#E2DFF1',
    bgDeep: '#7E6CC0',
    actions: [
      { matchType: ['LIGHT', 'BULB'], matchNameKeywords: ['主', '客厅', '吊灯', '吸顶'], targetStatus: 'off', description: '关闭主灯' },
      { matchType: ['LIGHT', 'BULB'], matchNameKeywords: ['夜灯', '床头', '床脚', '氛围'], targetStatus: 'on', description: '打开夜灯' },
      { matchType: ['CURTAIN'], targetStatus: 'off', description: '关闭窗帘' },
      { matchType: ['AC', 'AIRCONDITIONER'], targetStatus: 'cold', description: '空调睡眠' }
    ]
  },
  {
    key: 'movie',
    name: '影院模式',
    description: '关闭大灯,打开电视',
    emoji: '🎬',
    bg: '#F4DCE4',
    bgDeep: '#C25F7E',
    actions: [
      { matchType: ['LIGHT', 'BULB'], targetStatus: 'off', description: '关闭大灯' },
      { matchType: ['TV'], targetStatus: 'on', description: '打开电视' },
      { matchType: ['SPEAKER'], targetStatus: 'on', description: '打开音响' }
    ]
  },
  {
    key: 'reading',
    name: '阅读模式',
    description: '打开阅读灯,营造安静氛围',
    emoji: '📖',
    bg: '#FBEFD3',
    bgDeep: '#C29A4A',
    actions: [
      { matchType: ['LIGHT', 'BULB'], matchNameKeywords: ['阅读', '书桌', '台灯', '落地'], targetStatus: 'on', description: '打开阅读灯' },
      { matchType: ['LIGHT', 'BULB'], matchNameKeywords: ['主', '客厅', '吊灯'], targetStatus: 'off', description: '关闭主灯' }
    ]
  },
  {
    key: 'morning',
    name: '晨起模式',
    description: '打开窗帘,打开主灯',
    emoji: '🌅',
    bg: '#FDE6C5',
    bgDeep: '#E08A3A',
    actions: [
      { matchType: ['CURTAIN'], targetStatus: 'on', description: '打开窗帘' },
      { matchType: ['LIGHT', 'BULB'], targetStatus: 'on', description: '打开主灯' }
    ]
  },
  {
    key: 'romantic',
    name: '浪漫模式',
    description: '调暗灯光,播放背景音乐',
    emoji: '💕',
    bg: '#FBDCE7',
    bgDeep: '#D25E83',
    actions: [
      { matchType: ['LIGHT', 'BULB'], matchNameKeywords: ['主', '客厅', '吊灯'], targetStatus: 'off', description: '关闭主灯' },
      { matchType: ['LIGHT', 'BULB'], matchNameKeywords: ['氛围', '灯带', '夜灯'], targetStatus: 'on', description: '打开氛围灯' },
      { matchType: ['SPEAKER'], targetStatus: 'on', description: '打开音响' }
    ]
  },
  {
    key: 'party',
    name: '聚会模式',
    description: '全屋灯光打开,音乐响起来',
    emoji: '🎉',
    bg: '#DCEBFB',
    bgDeep: '#5C8BC9',
    actions: [
      { matchType: ['LIGHT', 'BULB'], targetStatus: 'on', description: '打开所有灯' },
      { matchType: ['SPEAKER'], targetStatus: 'on', description: '打开音响' }
    ]
  }
];

/** 在一组设备中匹配预设动作,返回实际命中的 (device, targetStatus) 列表 */
export function matchPresetActions(preset: SmartScenePreset, devices: DeviceVO[]): PresetMatchItem[] {
  const results: PresetMatchItem[] = [];
  for (let i = 0; i < preset.actions.length; i++) {
    const action = preset.actions[i];
    for (let j = 0; j < devices.length; j++) {
      const d = devices[j];
      const typeOk = action.matchType.some(t => (d.typeName || '').toUpperCase().indexOf(t) >= 0);
      if (!typeOk) continue;
      if (action.matchNameKeywords && action.matchNameKeywords.length > 0) {
        const name = d.name || '';
        const hit = action.matchNameKeywords.some(kw => name.indexOf(kw) >= 0);
        if (!hit) continue;
      }
      if (action.matchRoomType && action.matchRoomType.length > 0) {
        // 房间类型从 DeviceVO 拿不到,简单跳过
      }
      // 同一个设备可能被多个 action 命中,后者覆盖前者(允许)
      const existed = results.findIndex(r => r.device.id === d.id);
      const item: PresetMatchItem = { device: d, targetStatus: action.targetStatus, description: action.description };
      if (existed >= 0) results[existed] = item;
      else results.push(item);
    }
  }
  return results;
}
