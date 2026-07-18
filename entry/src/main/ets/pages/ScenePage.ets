// pages/ScenePage.ets
// 场景管理(集成后端 + 智能场景预设)
// 2026-07-04: 后端将 SceneDTO 的 roomId 改为 homeId,前端对应调整
// 2026-07-04: 实时刷新 — 通过 EventHub 监听场景变更事件,创建/编辑场景后自动重载
// 2026-07-17: 页面大改版 — 新增顶部二级 Tab(我的场景/定时场景/场景模板),保留原我的场景逻辑,新增定时场景与场景模板模块
import { router, promptAction } from '@kit.ArkUI';
import { SceneApi } from '../api/SceneApi';
import { ScheduleSceneApi } from '../api/ScheduleSceneApi';
import { UserApi } from '../api/UserApi';
import { DeviceApi } from '../api/DeviceApi';
import { getThemeTokens, ThemeTokens } from '../common/DesignTokens';
import {
  SceneVO,
  SceneDeviceVO,
  DeviceVO,
  SceneDTO,
  SceneConfigureDTO,
  SceneDeviceConfigItem,
  ScheduleSceneVO
} from '../api/ApiTypes';
import {
  CreateSceneNavParams,
  CreateScheduleSceneNavParams,
  TemplateConfigNavParams
} from '../common/NavParams';
import { SMART_SCENE_PRESETS, SmartScenePreset, matchPresetActions } from '../common/SmartScenePresets';
import { SCENE_TEMPLATES, SceneTemplateItem } from '../common/SceneTemplates';
import { onSceneChanged, emitSceneChanged } from '../common/SceneEvents';
import { onScheduleSceneChanged, emitScheduleSceneChanged } from '../common/ScheduleEvents';

/** 通用按压缩放样式(供 stateStyles 引用,避免内联箭头函数触发 ArkTS 严格检查) */
@Styles function pressScale90() { .scale({ x: 0.9, y: 0.9 }) }
@Styles function pressScale92() { .scale({ x: 0.92, y: 0.92 }) }
@Styles function pressScale96() { .scale({ x: 0.96, y: 0.96 }) }
@Styles function pressScale97() { .scale({ x: 0.97, y: 0.97 }) }
@Styles function pressScale98() { .scale({ x: 0.98, y: 0.98 }) }

/** Tab 切换辅助函数(放在顶层,避免 builder 内直接使用 this 触发 ArkTS 限制) */
function setActiveSubTab(page: ScenePage, index: number): void {
  page.activeSubTab = index;
}

/** 2026-07-18: enrichScenesWithDeviceList 内部中间结果(并发 N+1 拿详情) */
interface EnrichedIdx {
  idx: number;
  dl: SceneDeviceVO[];
}

@Entry
@Component
export struct ScenePage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  // ================== 顶部二级 Tab ==================
  @State activeSubTab: number = 0; // 0=我的场景, 1=定时场景, 2=场景模板

  // ================== Tab0 我的场景(原有逻辑完全保留) ==================
  @State scenes: SceneVO[] = [];
  @State homeId: number = 0;
  @State homeName: string = '';
  @State isLoading: boolean = true;
  @State isExecuting: boolean = false;
  @State runningPresetKey: string = '';
  @State allDevices: DeviceVO[] = [];
  // 标记:列表是「实时刷新」还是用户主动拉取(用于 UI 提示)
  @State isRefreshing: boolean = false;
  private sceneApi: SceneApi = new SceneApi();
  private userApi: UserApi = new UserApi();
  private deviceApi: DeviceApi = new DeviceApi();

  // ================== Tab1 定时场景(新增) ==================
  @State scheduleScenes: ScheduleSceneVO[] = [];
  @State scheduleLoading: boolean = true;
  @State scheduleExecutingId: number = 0; // 0 表示没有正在执行
  @State scheduleRefreshing: boolean = false;
  @State scheduleListLoaded: boolean = false; // 首次切换到定时场景时才加载
  private scheduleApi: ScheduleSceneApi = new ScheduleSceneApi();

  // ================== 并发保护 + 监听器反注册 ==================
  private isLoadingData: boolean = false;
  private unsubscribeSceneChanged: (() => void) | null = null;
  private unsubscribeScheduleChanged: (() => void) | null = null;

  aboutToAppear() {
    this.loadAll();
    // 注册跨页面事件:CreateScenePage 创建/编辑/删除场景后会 emit,这里自动重载
    if (this.unsubscribeSceneChanged === null) {
      this.unsubscribeSceneChanged = onSceneChanged(() => {
        this.silentRefresh();
      });
    }
    // 注册定时场景变更事件
    if (this.unsubscribeScheduleChanged === null) {
      this.unsubscribeScheduleChanged = onScheduleSceneChanged(() => {
        this.silentRefreshSchedule();
      });
    }
  }

  aboutToDisappear() {
    if (this.unsubscribeSceneChanged !== null) {
      this.unsubscribeSceneChanged();
      this.unsubscribeSceneChanged = null;
    }
    if (this.unsubscribeScheduleChanged !== null) {
      this.unsubscribeScheduleChanged();
      this.unsubscribeScheduleChanged = null;
    }
  }

  /** 每次页面回到前台时刷新(兜底,即便事件没触发也能拿到最新数据) */
  onPageShow(): void {
    if (this.homeId > 0 && !this.isLoadingData) {
      if (this.activeSubTab === 0) {
        this.silentRefresh();
      } else if (this.activeSubTab === 1) {
        this.silentRefreshSchedule();
      }
    }
  }

  // ================== Tab0 我的场景数据逻辑(完全保留) ==================

  /** 不显示全屏 Loading 的轻量刷新(用于后台静默更新) */
  private async silentRefresh() {
    if (this.isLoadingData) return;
    this.isLoadingData = true;
    this.isRefreshing = true;
    try {
      if (this.homeId <= 0) {
        const homes = await this.userApi.getMyHomes();
        const home = homes[0];
        if (home) {
          this.homeId = home.id;
          this.homeName = home.name;
        }
      }
      if (this.homeId > 0) {
        const tasks: Promise<SceneVO[] | DeviceVO[]>[] = [
          this.sceneApi.list(this.homeId).catch(() => [] as SceneVO[]),
          this.deviceApi.listByHome(this.homeId).catch(() => [] as DeviceVO[])
        ];
        const results = await Promise.all(tasks);
        // 2026-07-18: 列表接口常不返回 deviceList,并发补详情让卡片显示真实的设备动作数
        const enriched = await this.enrichScenesWithDeviceList(results[0] as SceneVO[]);
        this.scenes = enriched;
        this.allDevices = results[1] as DeviceVO[];
      }
    } catch (err) {
      console.error(`ScenePage: 静默刷新失败 - ${JSON.stringify(err)}`);
    } finally {
      this.isRefreshing = false;
      this.isLoadingData = false;
    }
  }

  private async loadAll() {
    if (this.isLoadingData) return;
    this.isLoadingData = true;
    this.isLoading = true;
    try {
      const homes = await this.userApi.getMyHomes();
      const home = homes[0];
      if (home) {
        this.homeId = home.id;
        this.homeName = home.name;
        // 并行拉取场景、设备
        const tasks: Promise<SceneVO[] | DeviceVO[]>[] = [
          this.sceneApi.list(home.id).catch(() => [] as SceneVO[]),
          this.deviceApi.listByHome(home.id).catch(() => [] as DeviceVO[])
        ];
        const results = await Promise.all(tasks);
        // 2026-07-18: 与 silentRefresh 行为对齐,首次进入也补全真实设备数
        const enriched = await this.enrichScenesWithDeviceList(results[0] as SceneVO[]);
        this.scenes = enriched;
        this.allDevices = results[1] as DeviceVO[];
      }
    } catch (err) {
      console.error(`ScenePage: 加载失败 - ${JSON.stringify(err)}`);
    } finally {
      this.isLoading = false;
      this.isLoadingData = false;
    }
  }

  // 2026-07-18: 后端 /scenes/list 接口可能不返回 deviceList(只详情接口返回),
  //   列表卡片的「包含 X 个设备动作」要拿到真实数字,需要为 deviceList 为空的
  //   场景并发补一次 getDetail
  //   - 并发而非串行,避免 10 个场景等 10s
  //   - 失败容错:某个详情接口失败,保持原 deviceList(通常也是空)
  //   - 一次 silentRefresh 拉一次 N+1,可接受规模(常见 5~20 个场景)
  // ArkTS 严格模式约束:
  //   - 这段代码必须避开:未注解类型字面量 / indexed access type / 对象 spread
  //   - 显式定义中间接口 + 显式拷贝字段,绕过这些限制
  private async enrichScenesWithDeviceList(list: SceneVO[]): Promise<SceneVO[]> {
    // 1) 找出 list 中 deviceList 缺失/为空 的索引
    const missing: number[] = [];
    for (let i = 0; i < list.length; i++) {
      const cur: SceneVO = list[i];
      if (!cur.deviceList || cur.deviceList.length === 0) {
        missing.push(i);
      }
    }
    if (missing.length === 0) return list;

    // 2) 并发补每个空 deviceList 场景 —— Promise<T> 显式标注收口
    const tasks: Promise<EnrichedIdx>[] = [];
    for (let n = 0; n < missing.length; n++) {
      const idx: number = missing[n];
      const p: Promise<EnrichedIdx> = this.sceneApi.getDetail(list[idx].id)
        .then((d: SceneVO): EnrichedIdx => {
          const dl: SceneDeviceVO[] = d.deviceList ? d.deviceList : [];
          const r: EnrichedIdx = { idx: idx, dl: dl };
          return r;
        })
        .catch((): EnrichedIdx => {
          const fallback = list[idx].deviceList;
          const dl: SceneDeviceVO[] = fallback ? fallback : [];
          const r: EnrichedIdx = { idx: idx, dl: dl };
          return r;
        });
      tasks.push(p);
    }
    const detailResults: EnrichedIdx[] = await Promise.all(tasks);

    // 3) 合并 —— 用显式拷贝替代对象 spread(ArkTS 严格模式不支持 spread)
    const out: SceneVO[] = [];
    for (let i = 0; i < list.length; i++) {
      let found: EnrichedIdx | undefined = undefined;
      for (let k = 0; k < detailResults.length; k++) {
        if (detailResults[k].idx === i) {
          found = detailResults[k];
          break;
        }
      }
      if (found !== undefined) {
        const old: SceneVO = list[i];
        const merged: SceneVO = {
          id: old.id,
          homeId: old.homeId,
          name: old.name,
          description: old.description,
          createTime: old.createTime,
          deviceList: found.dl,
          sceneTypeId: old.sceneTypeId,
          sceneTypeCode: old.sceneTypeCode,
          sceneTypeName: old.sceneTypeName,
          sceneTypeIcon: old.sceneTypeIcon
        };
        out.push(merged);
      } else {
        out.push(list[i]);
      }
    }
    return out;
  }

  private async executeScene(s: SceneVO) {
    if (this.isExecuting) return;
    this.isExecuting = true;
    try {
      await this.sceneApi.execute(s.id);
      promptAction.showToast({ message: `已执行「${s.name}」` });
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
    } finally {
      this.isExecuting = false;
    }
  }

  private async deleteScene(s: SceneVO) {
    promptAction.showDialog({
      title: '删除场景',
      message: `确定删除「${s.name}」吗?`,
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '删除', color: this.t().danger }
      ]
    }).then(async (r) => {
      if (r.index === 1) {
        try {
          await this.sceneApi.remove(s.id);
          this.scenes = this.scenes.filter(x => x.id !== s.id);
          promptAction.showToast({ message: '已删除' });
          // 通知所有订阅者(自己)刷新,以防别处也监听了
          emitSceneChanged();
        } catch (err) {
          const msg = err instanceof Error ? err.message : String(err);
          promptAction.showToast({ message: msg });
        }
      }
    });
  }

  // 2026-07-18: 场景类型统一图标 + 圆形背景色
  //   完全本地化:不读后端 emoji / sceneTypeIcon,只读场景名称
  //   - 本地名称启发式 → SVG 资源(如 「回家/到家」→ icon_gohome)
  //   - 找不到匹配 → 渲染 ✨ 占位
  //   - 底色与前景色由 code 决定,保留暖木色板体系

  /** 由 code 返回对应 SVG 资源 id(找不到则 null,卡片回退到 ✨) */
  private getSceneIconRes(code: string | null | undefined): Resource | null {
    if (!code) return null;
    switch (code) {
      case 'GO_HOME': return $r('app.media.icon_gohome');
      case 'LEAVE_HOME': return $r('app.media.icon_leavehome');
      case 'SLEEP': return $r('app.media.icon_sleep');
      case 'WAKE_UP': return $r('app.media.icon_getup');
      case 'MOVIE': return $r('app.media.icon_movie');
      case 'READING': return $r('app.media.icon_Reading');
      case 'PARTY': return $r('app.media.icon_party');
      case 'MEETING': return $r('app.media.icon_receiveguests');
      case 'ROMANTIC': return $r('app.media.icon_romance');
      case 'CUSTOM': return $r('app.media.icon_Customize');
      default: return null;
    }
  }

  /** 由 code 返回对应图标圆形底色(暖木风浅色,与卡片整体风格一致) */
  private getSceneIconBg(code: string | null | undefined): string {
    if (!code) return this.t().woodLight;
    switch (code) {
      case 'GO_HOME': return '#FCEFE2';     // 暖米
      case 'LEAVE_HOME': return '#EAEEF3';  // 冷灰
      case 'SLEEP': return '#E8E6F0';       // 淡紫
      case 'WAKE_UP': return '#FBE9D6';     // 霞光
      case 'MOVIE': return '#EFE5F2';       // 影院
      case 'READING': return '#EBE4D6';     // 书卷
      case 'PARTY': return '#F8E6E2';       // 派对
      case 'MEETING': return '#E4EBE6';     // 会客
      case 'ROMANTIC': return '#F8E3E8';    // 浪漫
      case 'CUSTOM': return '#EFEAE0';      // 自定义
      default: return this.t().woodLight;
    }
  }

  /** 由 code 返回图标深色,与底色呼应 */
  private getSceneIconFg(code: string | null | undefined): string {
    if (!code) return this.t().wood;
    switch (code) {
      case 'GO_HOME': return '#A65C2C';
      case 'LEAVE_HOME': return '#566F88';
      case 'SLEEP': return '#6B5E8C';
      case 'WAKE_UP': return '#C46A2D';
      case 'MOVIE': return '#7C4F87';
      case 'READING': return '#8A6B3F';
      case 'PARTY': return '#B2534A';
      case 'MEETING': return '#577867';
      case 'ROMANTIC': return '#B7557C';
      case 'CUSTOM': return '#8A734A';
      default: return this.t().wood;
    }
  }

  /** 2026-07-18: 纯本地名称启发式 → sceneTypeCode(完全不读后端 emoji/icon 字段) */
  private codeByName(name: string): string | null {
    const n = (name || '').toLowerCase();
    if (n.includes('回家') || n.includes('到家')) return 'GO_HOME';
    if (n.includes('离家') || n.includes('外出') || n.includes('出门')) return 'LEAVE_HOME';
    if (n.includes('睡眠') || n.includes('晚安') || n.includes('助眠')) return 'SLEEP';
    if (n.includes('起床') || n.includes('晨起') || n.includes('晨')) return 'WAKE_UP';
    if (n.includes('电影') || n.includes('观影') || n.includes('影院')) return 'MOVIE';
    if (n.includes('阅读') || n.includes('读书') || n.includes('看书')) return 'READING';
    if (n.includes('聚会') || n.includes('派对') || n.includes('party')) return 'PARTY';
    if (n.includes('会客') || n.includes('接待')) return 'MEETING';
    if (n.includes('浪漫') || n.includes('烛光')) return 'ROMANTIC';
    return null;
  }

  /** preset.key → code(给「场景模板」Tab 用) */
  private keyToTypeCode(presetKey: string): string | null {
    switch (presetKey) {
      case 'go_home': return 'GO_HOME';
      case 'leave_home': return 'LEAVE_HOME';
      case 'sleep': return 'SLEEP';
      case 'morning': return 'WAKE_UP';
      case 'movie': return 'MOVIE';
      case 'reading': return 'READING';
      case 'party': return 'PARTY';
      case 'meeting': return 'MEETING';
      case 'romantic': return 'ROMANTIC';
      default: return null;
    }
  }

  /** 2026-07-18: Builder — 纯本地:code → SVG,匹配不到渲染 ✨ 占位。
   *  注:不在此处读取后端 sceneTypeIcon / sceneTypeCode,改用 name 启发式,确保前后端解耦 */
  @Builder
  SceneIconOrEmoji(s: SceneVO) {
    if (this.getSceneIconRes(this.codeByName(s.name))) {
      Image(this.getSceneIconRes(this.codeByName(s.name))!)
        .width(32).height(32)
        .colorBlend(this.getSceneIconFg(this.codeByName(s.name)))
    } else {
      Text('✨')
        .fontSize(28)
        .fontColor(this.getSceneIconFg(this.codeByName(s.name)))
    }
  }

  @Builder
  PresetIconOrEmoji(item: SceneTemplateItem) {
    if (this.getSceneIconRes(this.keyToTypeCode(item.preset.key))) {
      Image(this.getSceneIconRes(this.keyToTypeCode(item.preset.key))!)
        .width(32).height(32)
        .colorBlend(this.getSceneIconFg(this.keyToTypeCode(item.preset.key)))
    } else {
      Text('✨')
        .fontSize(28)
        .fontColor(this.getSceneIconFg(this.keyToTypeCode(item.preset.key)))
    }
  }

  /** 智能场景:已存在则直接执行,否则创建+配置+执行 */
  private async runPreset(preset: SmartScenePreset) {
    if (this.runningPresetKey || this.isExecuting) return;
    if (this.homeId <= 0) {
      promptAction.showToast({ message: '请先创建或加入家庭' });
      return;
    }

    // 已存在同名场景则直接执行
    const existed = this.scenes.find(s => s.name === preset.name);
    if (existed) {
      this.runningPresetKey = preset.key;
      try {
        await this.sceneApi.execute(existed.id);
        promptAction.showToast({ message: `已执行「${preset.name}」` });
      } catch (err) {
        const msg = err instanceof Error ? err.message : String(err);
        promptAction.showToast({ message: msg });
      } finally {
        this.runningPresetKey = '';
      }
      return;
    }

    // 否则匹配预设中的设备,创建 + 配置 + 执行
    const matches = matchPresetActions(preset, this.allDevices);
    if (matches.length === 0) {
      promptAction.showDialog({
        title: preset.name,
        message: `当前家庭中没有匹配「${preset.description}」的设备,无法生成。\n请先添加对应类型的设备。`,
        buttons: [{ text: '好的', color: this.t().wood }]
      });
      return;
    }

    this.runningPresetKey = preset.key;
    try {
      const dto: SceneDTO = {
        homeId: this.homeId,  // 后端 2026-07-04 起使用 homeId
        name: preset.name,
        description: preset.description
      };
      const newSceneId = await this.sceneApi.create(dto, this.homeId);
      const devices: SceneDeviceConfigItem[] = matches.map((m): SceneDeviceConfigItem => ({
        deviceId: m.device.id,
        targetStatus: m.targetStatus
      }));
      const cfg: SceneConfigureDTO = { devices };
      await this.sceneApi.configureDevices(newSceneId, cfg);
      // 执行
      await this.sceneApi.execute(newSceneId);
      promptAction.showToast({ message: `「${preset.name}」已生成并执行` });
      // 主动通知(包括自己)重新拉取场景列表
      emitSceneChanged();
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
    } finally {
      this.runningPresetKey = '';
    }
  }

  // ================== Tab1 定时场景(新增) ==================

  /** 加载定时场景列表(首次切换到 Tab1 时调用) */
  private async loadScheduleScenes() {
    if (this.isLoadingData || this.homeId <= 0) return;
    this.isLoadingData = true;
    this.scheduleLoading = true;
    try {
      const list = await this.scheduleApi.list(this.homeId).catch(() => [] as ScheduleSceneVO[]);
      this.scheduleScenes = list;
      this.scheduleListLoaded = true;
    } catch (err) {
      console.error(`ScenePage: 加载定时场景失败 - ${JSON.stringify(err)}`);
    } finally {
      this.scheduleLoading = false;
      this.isLoadingData = false;
    }
  }

  /** 定时场景静默刷新 */
  private async silentRefreshSchedule() {
    if (this.isLoadingData || this.homeId <= 0) return;
    this.isLoadingData = true;
    this.scheduleRefreshing = true;
    try {
      const list = await this.scheduleApi.list(this.homeId).catch(() => [] as ScheduleSceneVO[]);
      this.scheduleScenes = list;
      this.scheduleListLoaded = true;
    } catch (err) {
      console.error(`ScenePage: 静默刷新定时场景失败 - ${JSON.stringify(err)}`);
    } finally {
      this.scheduleRefreshing = false;
      this.isLoadingData = false;
    }
  }

  /** 切换定时任务启用状态 */
  private async toggleScheduleScene(s: ScheduleSceneVO) {
    try {
      await this.scheduleApi.toggle(s.id);
      const arr: ScheduleSceneVO[] = [];
      for (let i = 0; i < this.scheduleScenes.length; i++) {
        const x = this.scheduleScenes[i];
        if (x.id === s.id) {
          const nx: ScheduleSceneVO = {
            id: x.id,
            homeId: x.homeId,
            name: x.name,
            description: x.description,
            triggerTime: x.triggerTime,
            period: x.period,
            periodDays: x.periodDays,
            deviceCount: x.deviceCount,
            enabled: !x.enabled,
            createTime: x.createTime
          };
          arr.push(nx);
        } else {
          arr.push(x);
        }
      }
      this.scheduleScenes = arr;
      promptAction.showToast({ message: `已${s.enabled ? '关闭' : '开启'}「${s.name}」` });
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
    }
  }

  /** 立即执行定时任务 */
  private async executeScheduleScene(s: ScheduleSceneVO) {
    if (this.scheduleExecutingId > 0) return;
    this.scheduleExecutingId = s.id;
    try {
      await this.scheduleApi.executeNow(s.id);
      promptAction.showToast({ message: `已执行「${s.name}」` });
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
    } finally {
      this.scheduleExecutingId = 0;
    }
  }

  /** 删除定时任务 */
  private async deleteScheduleScene(s: ScheduleSceneVO) {
    promptAction.showDialog({
      title: '删除定时任务',
      message: `确定删除「${s.name}」吗?`,
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '删除', color: this.t().danger }
      ]
    }).then(async (r) => {
      if (r.index === 1) {
        try {
          await this.scheduleApi.remove(s.id);
          this.scheduleScenes = this.scheduleScenes.filter(x => x.id !== s.id);
          promptAction.showToast({ message: '已删除' });
          emitScheduleSceneChanged();
        } catch (err) {
          const msg = err instanceof Error ? err.message : String(err);
          promptAction.showToast({ message: msg });
        }
      }
    });
  }

  // ================== 页面构建 ==================

  build() {
    Column() {
      this.TitleBarBuilder()
      this.SubTabBuilder()
      // Tab 主内容区
      Column() {
        if (this.activeSubTab === 0) {
          this.MySceneTabContent()
        } else if (this.activeSubTab === 1) {
          this.ScheduleSceneTabContent()
        } else {
          this.TemplateTabContent()
        }
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Column() {
        Text('智能场景')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.t().textPri)
        Text(this.homeName ? `「${this.homeName}」` : '请先创建家庭')
          .fontSize(12)
          .fontWeight(FontWeight.Normal)
          .fontColor(this.t().textTert)
          .opacity(0.85)
          .margin({ top: 3 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      // 2026-07-17: 仅「我的场景」和「定时场景」Tab 显示右上角「+」
      if (this.activeSubTab !== 2) {
        Stack({ alignContent: Alignment.Center }) {
          Circle().width(42).height(42).fill(this.t().wood)
          Text('+')
            .fontSize(24)
            .fontColor('#FFFFFF')
            .fontWeight(FontWeight.Medium)
        }
        .shadow({
          radius: 10,
          color: this.t().shadow,
          offsetX: 0,
          offsetY: 4
        })
        .stateStyles({
          pressed: pressScale92
        })
        .animation({
          duration: 120,
          curve: Curve.EaseOut
        })
        .onClick(() => {
          if (this.activeSubTab === 0) {
            // 自建场景入口
            const p = new CreateSceneNavParams(this.homeId, false, 0, 'scene');
            router.pushUrl({
              url: 'pages/CreateScenePage',
              params: p
            });
          } else if (this.activeSubTab === 1) {
            // 定时场景新建入口
            const p = new CreateScheduleSceneNavParams(this.homeId, false, 0);
            router.pushUrl({
              url: 'pages/CreateScheduleScenePage',
              params: p
            });
          }
        })
      }
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 16, bottom: 16 })
    .backgroundColor(this.t().cardWhite)
  }

  // ================== 二级 Tab ==================

  @Builder
  SubTabBuilder() {
    Row() {
      this.SubTabItem('我的场景', 0)
      this.SubTabItem('定时场景', 1)
    }
    .width('100%')
    .justifyContent(FlexAlign.SpaceEvenly)
    .padding({ left: 20, right: 20, top: 8, bottom: 4 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  SubTabItem(label: string, index: number) {
    Column() {
      Text(label)
        .fontSize(16)
        .fontWeight(this.activeSubTab === index ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(this.activeSubTab === index ? this.t().wood : this.t().textSec)
        .padding({ left: 4, right: 4, top: 6, bottom: 6 })
      if (this.activeSubTab === index) {
        Row()
          .width(20)
          .height(3)
          .borderRadius(2)
          .backgroundColor(this.t().wood)
          .margin({ top: 4 })
      } else {
        Row()
          .width(20)
          .height(3)
          .margin({ top: 4 })
          .opacity(0)
      }
    }
    .alignItems(HorizontalAlign.Center)
    .stateStyles({
      pressed: pressScale98
    })
    .animation({
      duration: 120,
      curve: Curve.EaseOut
    })
    .onClick(() => {
      setActiveSubTab(this, index);
      // 首次切换到定时场景时加载数据
      if (index === 1 && !this.scheduleListLoaded && this.homeId > 0) {
        this.loadScheduleScenes();
      }
    })
  }

  // ================== Tab0 我的场景内容 ==================

  @Builder
  MySceneTabContent() {
    if (this.isLoading) {
      Column() {
        LoadingProgress().width(40).height(40).color(this.t().wood)
        Text('加载场景中…').fontSize(13).fontColor(this.t().textSec).margin({ top: 12 })
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    } else {
      Scroll() {
        Column() {
          this.CustomSceneSection()
        }
        .width('100%')
        .padding({ top: 12, bottom: 32 })
      }
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
  }

  @Builder
  CustomSceneSection() {
    Column() {
      Row() {
        Column()
          .width(16)
          .height(3)
          .backgroundColor(this.t().gold)
          .borderRadius(2)
          .margin({ right: 8 })
        Text('我的场景')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.t().textPri)
          .letterSpacing(0.5)
        Blank()
        Text(`共 ${this.scenes.length} 个`)
          .fontSize(11)
          .fontColor(this.t().textTert)
          .opacity(0.85)
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 4, bottom: 14 })

      if (this.scenes.length === 0) {
        this.EmptyView()
      } else {
        ForEach(this.scenes, (s: SceneVO) => {
          this.SceneCardBuilder(s)
        }, (s: SceneVO) => `s_${s.id}`)
      }
    }
    .width('100%')
  }

  @Builder
  SceneCardBuilder(s: SceneVO) {
    Column() {
      Row() {
        // 2026-07-18: 去除 58×58 圆形浅色底(原 getSceneIconBg 调的暖米/冷灰等近白色色块),
        //   图标 SVG / emoji 直接贴左侧展示,卡片自然底色由外层 cardWhite 渐变接管
        this.SceneIconOrEmoji(s)

        Column() {
          Text(s.name)
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.t().textPri)
          if (s.description) {
            Text(s.description)
              .fontSize(13)
              .fontColor(this.t().textSec)
              .opacity(0.9)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ top: 4 })
          }
          // 2026-07-18: 设备动作计数
          //   - deviceList === undefined: enrich 还没补完,这一帧先不显示,等真实数据
          //   - deviceList === []: 创建场景时确实没选设备,显示 "包含 0 个设备动作"
          //   - 有 N 个: 显示"包含 N 个设备动作" —— 与 CreateScenePage 中选的数量一致
          //   注意:ArkUI @Builder 函数体不允许 const 声明,这里把 length 内联到表达式里
          if (s.deviceList !== undefined) {
            Text(`包含 ${s.deviceList.length} 个设备动作`)
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(s.deviceList.length === 0 ? this.t().textTert : this.t().wood)
              .margin({ top: 6 })
          }
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 16 })
        .layoutWeight(1)

        Text('···')
          .fontSize(20)
          .fontColor(this.t().textTert)
          .opacity(0.9)
          .padding({ left: 12, right: 4, top: 4, bottom: 4 })
          .stateStyles({
            pressed: pressScale90
          })
          .animation({
            duration: 100,
            curve: Curve.EaseOut
          })
          .onClick(() => {
            promptAction.showDialog({
              title: s.name,
              message: '场景操作',
              buttons: [
                { text: '取消', color: this.t().textSec },
                { text: '编辑', color: this.t().wood },
                { text: '删除', color: this.t().danger }
              ]
            }).then((r) => {
              if (r.index === 1) {
                const p = new CreateSceneNavParams(this.homeId, true, s.id, 'scene');
                router.pushUrl({
                  url: 'pages/CreateScenePage',
                  params: p
                });
              } else if (r.index === 2) {
                this.deleteScene(s);
              }
            });
          })
      }
      .width('100%')

      Row() {
        Button() {
          Row({ space: 6 }) {
            if (this.isExecuting) {
              LoadingProgress()
                .width(16)
                .height(16)
                .color('#FFFFFF')
            }
            Text(this.isExecuting ? '执行中…' : '▶  执行场景')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
          }
        }
        .height(42)
        .layoutWeight(1)
        .backgroundColor(this.isExecuting ? this.t().woodSoft : this.t().wood)
        .borderRadius(21)
        .shadow({
          radius: this.isExecuting ? 4 : 10,
          color: this.t().shadow,
          offsetX: 0,
          offsetY: this.isExecuting ? 2 : 4
        })
        .enabled(!this.isExecuting)
        .stateStyles({
          pressed: pressScale97
        })
        .animation({
          duration: 120,
          curve: Curve.EaseOut
        })
        .onClick(() => { this.executeScene(s); })
      }
      .width('100%')
      .margin({ top: 16 })

      Row(){

      }

    }
    .width('94%')
    .padding({ left: 20, right: 20, top: 20, bottom: 18 })
    .borderRadius(22)
    .linearGradient({
      direction: GradientDirection.Top,
      colors: [[this.t().cardWhite, 0.0], [this.t().cardWhiteWarm, 1.0]]
    })
    .margin({ left: 16, right: 16, bottom: 16 })
    .shadow({
      radius: 20,
      color: this.t().shadowLight,
      offsetX: 0,
      offsetY: 6
    })
    .stateStyles({
      pressed: pressScale98
    })
    .animation({
      duration: 160,
      curve: Curve.EaseOut
    })
  }

  @Builder
  EmptyView() {
    Column() {
      Text('🎬')
        .fontSize(64)
        .opacity(0.45)
      Text('还没有场景')
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.t().textSec)
        .margin({ top: 16 })
      Text('点击右上角 + 创建您的第一个场景,或在「智能场景」中一键生成')
        .fontSize(12)
        .fontColor(this.t().textTert)
        .margin({ top: 6 })
        .textAlign(TextAlign.Center)
      Button('+ 创建场景')
        .height(46)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
        .backgroundColor(this.t().wood)
        .borderRadius(23)
        .padding({ left: 28, right: 28 })
        .margin({ top: 22 })
        .shadow({
          radius: 10,
          color: this.t().shadow,
          offsetX: 0,
          offsetY: 4
        })
        .stateStyles({
          pressed: pressScale96
        })
        .animation({
          duration: 120,
          curve: Curve.EaseOut
        })
        .onClick(() => {
          const p = new CreateSceneNavParams(this.homeId, false, 0, 'scene');
          router.pushUrl({
            url: 'pages/CreateScenePage',
            params: p
          });
        })
    }
    .width('100%')
    .padding(30)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  // ================== Tab1 定时场景内容(新增) ==================

  @Builder
  ScheduleSceneTabContent() {
    if (this.scheduleLoading) {
      Column() {
        LoadingProgress().width(40).height(40).color(this.t().wood)
        Text('加载定时任务中…').fontSize(13).fontColor(this.t().textSec).margin({ top: 12 })
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    } else {
      Scroll() {
        Column() {
          Row() {
            Column()
              .width(16)
              .height(3)
              .backgroundColor(this.t().gold)
              .borderRadius(2)
              .margin({ right: 8 })
            Text('定时任务')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.t().textPri)
              .letterSpacing(0.5)
            Blank()
            Text(`共 ${this.scheduleScenes.length} 个`)
              .fontSize(11)
              .fontColor(this.t().textTert)
              .opacity(0.85)
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 4, bottom: 14 })

          if (this.scheduleScenes.length === 0) {
            this.ScheduleEmptyView()
          } else {
            ForEach(this.scheduleScenes, (s: ScheduleSceneVO) => {
              this.ScheduleSceneCardBuilder(s)
            }, (s: ScheduleSceneVO) => `sch_${s.id}`)
          }
        }
        .width('100%')
        .padding({ top: 12, bottom: 32 })
      }
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
  }

  @Builder
  ScheduleSceneCardBuilder(s: ScheduleSceneVO) {
    Column() {
      Row() {
        // 2026-07-18: 去除 52×52 woodLight 圆形底色,emoji 直接展示,与 SceneCard/TemplateCard 保持一致
        Text('⏰')
          .fontSize(28)
          .margin({ left: 4, right: 4 })

        Column() {
          Text(s.name)
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.t().textPri)
          if (s.description) {
            Text(s.description)
              .fontSize(13)
              .fontColor(this.t().textSec)
              .opacity(0.9)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ top: 4 })
          }
          Text(`${s.triggerTime}  ·  ${s.period}  ·  ${s.deviceCount} 个设备`)
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(s.enabled ? this.t().forest : this.t().textTert)
            .margin({ top: 6 })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 16 })
        .layoutWeight(1)

        // 启用开关
        Toggle({ type: ToggleType.Switch, isOn: s.enabled })
          .selectedColor(this.t().forest)
          .width(44)
          .height(24)
          .onChange(() => { this.toggleScheduleScene(s); })
      }
      .width('100%')

      Row() {
        Button() {
          Row({ space: 6 }) {
            if (this.scheduleExecutingId === s.id) {
              LoadingProgress()
                .width(16)
                .height(16)
                .color('#FFFFFF')
            }
            Text(this.scheduleExecutingId === s.id ? '执行中…' : '▶  立即执行')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
          }
        }
        .height(40)
        .layoutWeight(1)
        .backgroundColor(this.scheduleExecutingId === s.id ? this.t().woodSoft : this.t().wood)
        .borderRadius(20)
        .shadow({
          radius: this.scheduleExecutingId === s.id ? 4 : 8,
          color: this.t().shadow,
          offsetX: 0,
          offsetY: this.scheduleExecutingId === s.id ? 2 : 3
        })
        .enabled(this.scheduleExecutingId !== s.id)
        .stateStyles({
          pressed: pressScale97
        })
        .animation({
          duration: 120,
          curve: Curve.EaseOut
        })
        .onClick(() => { this.executeScheduleScene(s); })

        Text('···')
          .fontSize(20)
          .fontColor(this.t().textTert)
          .opacity(0.9)
          .padding({ left: 12, right: 4, top: 4, bottom: 4 })
          .margin({ left: 12 })
          .stateStyles({
            pressed: pressScale90
          })
          .animation({
            duration: 100,
            curve: Curve.EaseOut
          })
          .onClick(() => {
            promptAction.showDialog({
              title: s.name,
              message: '定时任务操作',
              buttons: [
                { text: '取消', color: this.t().textSec },
                { text: '编辑', color: this.t().wood },
                { text: '删除', color: this.t().danger }
              ]
            }).then((r) => {
              if (r.index === 1) {
                const p = new CreateScheduleSceneNavParams(this.homeId, true, s.id);
                router.pushUrl({
                  url: 'pages/CreateScheduleScenePage',
                  params: p
                });
              } else if (r.index === 2) {
                this.deleteScheduleScene(s);
              }
            });
          })
      }
      .width('100%')
      .margin({ top: 14 })
    }
    .width('94%')
    .padding({ left: 18, right: 18, top: 18, bottom: 16 })
    .borderRadius(22)
    .linearGradient({
      direction: GradientDirection.Top,
      colors: [[this.t().cardWhite, 0.0], [this.t().cardWhiteWarm, 1.0]]
    })
    .margin({ left: 16, right: 16, bottom: 16 })
    .shadow({
      radius: 18,
      color: this.t().shadowLight,
      offsetX: 0,
      offsetY: 5
    })
    .stateStyles({
      pressed: pressScale98
    })
    .animation({
      duration: 160,
      curve: Curve.EaseOut
    })
  }

  @Builder
  ScheduleEmptyView() {
    Column() {
      Text('⏰')
        .fontSize(64)
        .opacity(0.45)
      Text('暂无定时任务')
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.t().textSec)
        .margin({ top: 16 })
      Text('点击右上角 + 创建定时自动化规则')
        .fontSize(12)
        .fontColor(this.t().textTert)
        .margin({ top: 6 })
        .textAlign(TextAlign.Center)
      Button('+ 创建定时任务')
        .height(46)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
        .backgroundColor(this.t().wood)
        .borderRadius(23)
        .padding({ left: 28, right: 28 })
        .margin({ top: 22 })
        .shadow({
          radius: 10,
          color: this.t().shadow,
          offsetX: 0,
          offsetY: 4
        })
        .stateStyles({
          pressed: pressScale96
        })
        .animation({
          duration: 120,
          curve: Curve.EaseOut
        })
        .onClick(() => {
          const p = new CreateScheduleSceneNavParams(this.homeId, false, 0);
          router.pushUrl({
            url: 'pages/CreateScheduleScenePage',
            params: p
          });
        })
    }
    .width('100%')
    .padding(30)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  // ================== Tab2 场景模板内容(全站 UI 对齐改造 2026-07-17) ==================
  // 2026-07-17: 分区标题、滚动容器 padding、总数文字样式,已与 CustomSceneSection / MySceneTabContent 对齐
  //   - 左色条 + 标题 + 右侧共 N 个(文字 textTert + opacity 0.85)与「我的场景」一致
  //   - Scroll + padding(top:12, bottom:32) 与 MySceneTabContent 一致
  //   - 下方改为单列 ForEach(94% 宽度),不再 FlexWrap 两列,以对齐我的场景

  @Builder
  TemplateTabContent() {
    Scroll() {
      Column() {
        Row() {
          Column()
            .width(16)
            .height(3)
            .backgroundColor(this.t().gold)
            .borderRadius(2)
            .margin({ right: 8 })
          Text('官方场景模板')
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.t().textPri)
            .letterSpacing(0.5)
          Blank()
          Text(`共 ${SCENE_TEMPLATES.length} 个`)
            .fontSize(11)
            .fontColor(this.t().textTert)
            .opacity(0.85)
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 4, bottom: 14 })

        // 2026-07-17: 从 FlexWrap(原 47% 两列)改为单列 ForEach,与「我的场景」列表一致
        Column() {
          ForEach(SCENE_TEMPLATES, (item: SceneTemplateItem) => {
            this.TemplateCardBuilder(item)
          }, (item: SceneTemplateItem) => `tpl_${item.key}`)
        }
        .width('100%')
      }
      .width('100%')
      .padding({ top: 12, bottom: 32 })
    }
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  // ================== Tab2 场景模板内容(全站 UI 对齐改造 2026-07-17) ==================
  // 2026-07-17: 模板卡片 1:1 对齐「我的场景」卡片规范
  //   - 卡片宽度 47% → 94%(单列),padding/borderRadius/shadow/background 全部对齐我的场景
  //   - 标题 15 → 17,描述 11 → 13,字号字重与 SceneCardBuilder 完全一致
  //   - 图标移到左侧 58px 圆形 woodLight 容器内,与 SceneCardBuilder 一致
  //   - 「去配置」按钮参数(height/borderRadius/fontSize/shadow)对齐「执行场景」按钮
  //   - 背景渐变去掉 item.preset.bg(原彩橙/蓝/紫),统一为 cardWhite → cardWhiteWarm
  //   - 业务/路由/状态全部不动,只改这一处视觉

  @Builder
  TemplateCardBuilder(item: SceneTemplateItem) {
    Column() {
      // ===== 顶部图文区:左图标 + 右侧名称描述(对齐我的场景卡片) =====
      Row() {
        // 2026-07-18: 去除 58×58 圆形浅色底(同 SceneCardBuilder),与「我的场景」卡片视觉一致
        this.PresetIconOrEmoji(item)

        Column() {
          Text(item.preset.name)
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.t().textPri)
          if (item.preset.description) {
            Text(item.preset.description)
              .fontSize(13)
              .fontColor(this.t().textSec)
              .opacity(0.9)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ top: 4 })
          }
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 16 })
        .layoutWeight(1)
      }
      .width('100%')

      // ===== 底部按钮区:复用「执行场景」按钮参数 =====
      Row() {
        Button('▶  去配置')
          .height(42)
          .layoutWeight(1)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .backgroundColor(this.t().wood)
          .borderRadius(21)
          .shadow({
            radius: 10,
            color: this.t().shadow,
            offsetX: 0,
            offsetY: 4
          })
          .stateStyles({
            pressed: pressScale97
          })
          .animation({
            duration: 120,
            curve: Curve.EaseOut
          })
          .onClick(() => {
            // 2026-07-17: 路由逻辑保持不变,仅复用新的卡片外观
            if (this.homeId <= 0) {
              promptAction.showToast({ message: '请先创建或加入家庭' });
              return;
            }
            const p = new TemplateConfigNavParams(this.homeId, item.key);
            router.pushUrl({
              url: 'pages/TemplateConfigPage',
              params: p
            });
          })
      }
      .width('100%')
      .margin({ top: 16 })
    }
    // ===== 卡片容器:与 SceneCardBuilder 完全一致 =====
    .width('94%')
    .padding({ left: 20, right: 20, top: 20, bottom: 18 })
    .borderRadius(22)
    .linearGradient({
      direction: GradientDirection.Top,
      colors: [[this.t().cardWhite, 0.0], [this.t().cardWhiteWarm, 1.0]]
    })
    .margin({ left: 16, right: 16, bottom: 16 })
    .shadow({
      radius: 20,
      color: this.t().shadowLight,
      offsetX: 0,
      offsetY: 6
    })
    .stateStyles({
      pressed: pressScale98
    })
    .animation({
      duration: 160,
      curve: Curve.EaseOut
    })
  }

  // ================== 智能场景预设区(保留,当前未启用) ==================

  @Builder
  SmartSceneSection() {
    Column() {
      Row() {
        Column()
          .width(16)
          .height(3)
          .backgroundColor(this.t().gold)
          .borderRadius(2)
          .margin({ right: 8 })
        Text('智能场景')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.t().textPri)
          .letterSpacing(0.5)
        Blank()
        Text('一键生成并执行')
          .fontSize(11)
          .fontColor(this.t().textTert)
          .opacity(0.85)
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 8, bottom: 14 })

      if (this.allDevices.length === 0) {
        Column() {
          Text('📱').fontSize(40).opacity(0.45)
          Text('请先在「设备」中添加设备')
            .fontSize(13)
            .fontColor(this.t().textSec)
            .margin({ top: 8 })
        }
        .width('100%')
        .padding(32)
        .borderRadius(20)
        .backgroundColor(this.t().cardWhite)
        .alignItems(HorizontalAlign.Center)
        .margin({ left: 16, right: 16 })
      } else {
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
          ForEach(SMART_SCENE_PRESETS, (preset: SmartScenePreset) => {
            this.SmartSceneCard(preset)
          }, (preset: SmartScenePreset) => `sp_${preset.key}`)
        }
        .width('100%')
        .padding({ left: 16, right: 16 })
      }
    }
    .width('100%')
    .margin({ bottom: 16 })
  }

  @Builder
  SmartSceneCard(preset: SmartScenePreset) {
    Column() {
      Row() {
        Text(preset.emoji).fontSize(28)
        Blank()
        if (this.runningPresetKey === preset.key) {
          LoadingProgress().width(18).height(18).color('#FFFFFF')
        }
      }
      .width('100%')

      Text(preset.name)
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.t().textPri)
        .margin({ top: 14 })

      Text(preset.description)
        .fontSize(11)
        .fontColor(this.t().textSec)
        .opacity(0.9)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: 4 })

      Button(this.runningPresetKey === preset.key ? '执行中…' : '▶ 一键执行')
        .height(32)
        .width('100%')
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
        .backgroundColor(this.runningPresetKey === preset.key ? this.t().woodSoft : preset.bgDeep)
        .borderRadius(16)
        .margin({ top: 14 })
        .shadow({
          radius: this.runningPresetKey === preset.key ? 4 : 8,
          color: this.t().shadow,
          offsetX: 0,
          offsetY: this.runningPresetKey === preset.key ? 2 : 3
        })
        .enabled(this.runningPresetKey === '' && !this.isExecuting)
        .stateStyles({
          pressed: pressScale96
        })
        .animation({
          duration: 120,
          curve: Curve.EaseOut
        })
        .onClick(() => { this.runPreset(preset); })
    }
    .width('47%')
    .padding({ left: 16, right: 16, top: 16, bottom: 14 })
    .borderRadius(18)
    .linearGradient({
      direction: GradientDirection.Top,
      colors: [[this.t().cardWhite, 0.0], [preset.bg, 1.0]]
    })
    .margin({ right: '6%', bottom: 14 })
    .shadow({
      radius: 18,
      color: this.t().shadowLight,
      offsetX: 0,
      offsetY: 5
    })
    .stateStyles({
      pressed: pressScale97
    })
    .animation({
      duration: 150,
      curve: Curve.EaseOut
    })
    .onClick(() => { this.runPreset(preset); })
  }
}
