// pages/HomePage.ets
// 智能家居首页(集成后端 + UI 重构)
// 2026-07-07: 接入 roomChanged / deviceChanged 事件总线 + onPageShow 兜底,
//   从 RoomManagePage / AddDevicePage 返回时自动刷新"房子"、"设备"统计
import { router, promptAction } from '@kit.ArkUI';
import { WeatherService, WeatherResult } from '../services/WeatherService';
import { geoLocationManager } from '@kit.LocationKit';
import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { UserApi, HomeItem } from '../api/UserApi';
import { UserVO } from '../api/ApiTypes';
import { RoomApi } from '../api/RoomApi';
import { DeviceApi } from '../api/DeviceApi';
import { HomeMemberApi } from '../api/HomeMemberApi';
import { deviceTypeVisual, roleLabel, getThemeTokens, ThemeTokens } from '../common/DesignTokens';
import { RoomVO, DeviceVO, HomeMemberVO, DeviceStatisticsVO } from '../api/ApiTypes';
import { NetErrorBanner } from '../components/NetErrorBanner';
import { SMART_SCENE_PRESETS, SmartScenePreset } from '../common/SmartScenePresets';
import { onRoomChanged } from '../common/RoomEvents';
import { onDeviceChanged } from '../common/DeviceEvents';

interface Room {
  id: number;
  name: string;
  type: string;
  deviceCount: number;
  onlineCount: number;
  envTemp?: number;
  envHumidity?: number;
  envLight?: number;
}

interface WeatherInfo {
  city: string;
  temperature: number;
  condition: string;
  humidity: number;
  windSpeed: number;
  feelsLike: number;
  weatherCode: number;
  isLoading: boolean;
  loadFailed: boolean;
}

interface LatLon { lat: number; lon: number; }

interface NavigateHomeParams {
  homeId: number;
  homeName: string;
  homeAddress: string;
  homeRole: string;
  homeCreateTime: string;
}

class HomeEditNavParams {
  homeId: number;
  homeName: string;
  homeAddress: string;
  homeRole: string;
  homeCreateTime: string;
  constructor(homeId: number, homeName: string, homeAddress: string, homeRole: string, homeCreateTime: string) {
    this.homeId = homeId;
    this.homeName = homeName;
    this.homeAddress = homeAddress;
    this.homeRole = homeRole;
    this.homeCreateTime = homeCreateTime;
  }
}

class RoomNavParams {
  roomId: number;
  roomName: string;
  type: string;        // 2026-07-18: 房间类型,RoomDetailPage 编辑对话框预填
  constructor(roomId: number, roomName: string, type: string) {
    this.roomId = roomId;
    this.roomName = roomName;
    this.type = type;
  }
}

@Entry
@Component
export struct HomePage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @StorageProp('currentBreakpoint') currentBreakpoint: string = 'sm';
  @StorageLink('global_token') globalToken: string = '';
  // ---- 家庭 ----
  @State currentFamilyIndex: number = 0;
  @State showFamilyDropdown: boolean = false;
  @State families: HomeItem[] = [];
  @State familiesLoading: boolean = false;
  // 2026-07-18: 当前登录用户的昵称,用于顶部标题「${nickname}的家」
  @State myNickname: string = '';
  // ---- 房间 ----
  @State rooms: Room[] = [];
  @State roomsLoading: boolean = false;
  // ---- 设备 ----
  @State devices: DeviceVO[] = [];
  // ---- 家庭设备统计(走后端 /devices/statistics) ----
  @State deviceStatistics: DeviceStatisticsVO = { total: 0, online: 0, running: 0 };
  // ---- 成员 ----
  @State members: HomeMemberVO[] = [];
  // ---- 天气 ----
  @State weather: WeatherInfo = {
    city: '杭州', temperature: 26, condition: '多云',
    humidity: 55, windSpeed: 8, feelsLike: 25,
    weatherCode: 2, isLoading: true, loadFailed: false
  };
  // ---- 子标签 ----
  @State activeSubTab: number = 0;
  // ---- 下拉刷新 ----
  @State roomsRefreshing: boolean = false;
  @State devicesRefreshing: boolean = false;

  private userApi = new UserApi();
  private roomApi = new RoomApi();
  private deviceApi = new DeviceApi();
  private memberApi = new HomeMemberApi();
  // 跨页事件反注册函数
  private unsubscribeRoomChanged: (() => void) | null = null;
  private unsubscribeDeviceChanged: (() => void) | null = null;
  // 标记:从子页面返回时是否需要刷新(事件丢失场景的兜底)
  @State needsRefresh: boolean = false;

  async aboutToAppear(): Promise<void> {
    this.loadFamilies();
    this.loadWeather();
    // 注册跨页面事件:RoomManagePage / AddDevicePage 创建/编辑/删除后自动重载
    if (this.unsubscribeRoomChanged === null) {
      this.unsubscribeRoomChanged = onRoomChanged(() => {
        this.refreshCurrentHome();
      });
    }
    if (this.unsubscribeDeviceChanged === null) {
      this.unsubscribeDeviceChanged = onDeviceChanged(() => {
        this.refreshCurrentHome();
      });
    }
  }

  aboutToDisappear() {
    // 这里不要立即反注册 — HarmonyOS 在页面 push 时也会调用 aboutToDisappear,
    // 反注册会导致子页面触发事件时,本页监听器已经丢失。
    // 真正的清理由 UIAbility 销毁时由 eventHub 统一回收。
  }

  /** 每次页面回到前台时触发:刷新数据(事件丢失的兜底) */
  onPageShow(): void {
    if (this.globalToken) {
      this.loadFamilies();
    }
  }

  /** 重新拉取当前家庭的数据(房间/设备/统计/成员) */
  private refreshCurrentHome(): void {
    const f = this.families[this.currentFamilyIndex];
    if (f && f.id > 0) {
      this.loadHomeData(f.id);
    }
  }

  // ==================== 天气 ====================
  private async loadWeather() {
    const ok = await this.requestLocationPermission();
    if (ok) {
      const coords = await this.getCurrentLocation();
      if (coords) {
        const result = await WeatherService.fetchWeatherByCoords(coords.lat, coords.lon);
        if (result) { this.applyWeather(result); return; }
      }
    }
    const result = await WeatherService.fetchWeather(this.weather.city);
    if (result) this.applyWeather(result);
    else { this.weather.isLoading = false; this.weather.loadFailed = true; }
  }

  private applyWeather(r: WeatherResult) {
    const w: WeatherInfo = {
      city: r.city, temperature: r.temperature, condition: r.condition,
      humidity: r.humidity, windSpeed: r.windSpeed, feelsLike: r.feelsLike,
      weatherCode: r.weatherCode, isLoading: false, loadFailed: false
    };
    this.weather = w;
  }

  private async requestLocationPermission(): Promise<boolean> {
    try {
      const m = abilityAccessCtrl.createAtManager();
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const perms: Array<Permissions> = ['ohos.permission.APPROXIMATELY_LOCATION', 'ohos.permission.LOCATION'];
      const result = await m.requestPermissionsFromUser(ctx, perms);
      return result.authResults.every((r: number) => r === 0);
    } catch (e) { return false; }
  }

  private async getCurrentLocation(): Promise<LatLon | null> {
    try {
      if (!geoLocationManager.isLocationEnabled()) return null;
      const req: geoLocationManager.SingleLocationRequest = {
        locatingPriority: geoLocationManager.LocatingPriority.PRIORITY_LOCATING_SPEED,
        locatingTimeoutMs: 10000
      };
      const loc = await geoLocationManager.getCurrentLocation(req);
      const r: LatLon = { lat: loc.latitude, lon: loc.longitude };
      return r;
    } catch (e) { return null; }
  }

  // ==================== 数据加载 ====================
  /** 手动重试:重新加载家庭/天气 */
  retryLoad(): void {
    this.loadFamilies();
    this.loadWeather();
  }

  private async loadFamilies() {
    this.familiesLoading = true;
    try {
      // 2026-07-18: 并行获取当前用户信息,顶部标题「${nickname}的家」需要 nickname
      //   容错:获取失败时静默,后续 TopBar 显示会 fallback 到 home.name
      this.userApi.getMyProfile()
        .then((me: UserVO) => {
          if (me && me.nickname) this.myNickname = me.nickname;
        })
        .catch(() => { /* ignore */ });

      const myRes = await this.userApi.getMyHomes();
      const joinedRes = await this.userApi.getJoinedHomes();
      const existIds: number[] = [];
      for (let i = 0; i < myRes.length; i++) {
        existIds.push(myRes[i].id);
      }
      const list: HomeItem[] = [];
      for (let i = 0; i < myRes.length; i++) {
        list.push(myRes[i]);
      }
      for (let i = 0; i < joinedRes.length; i++) {
        const h = joinedRes[i];
        let dup = false;
        for (let j = 0; j < existIds.length; j++) {
          if (existIds[j] === h.id) { dup = true; break; }
        }
        if (!dup) {
          list.push(h);
          existIds.push(h.id);
        }
      }
      if (list.length > 0) {
        this.families = list;
        this.currentFamilyIndex = 0;
        this.loadHomeData(list[0].id);
      } else {
        const empty: HomeItem = { id: 0, name: '暂无家庭', address: '请创建或加入家庭', role: '', createTime: '' };
        this.families = [empty];
      }
    } catch (err) {
      console.error('HomePage: 加载家庭失败 - ' + JSON.stringify(err));
      const empty: HomeItem = { id: 0, name: '暂无家庭', address: '请创建或加入家庭', role: '', createTime: '' };
      this.families = [empty];
    } finally {
      this.familiesLoading = false;
    }
  }

  private async loadHomeData(homeId: number) {
    if (homeId <= 0) {
      this.rooms = [];
      this.devices = [];
      this.members = [];
      this.roomsLoading = false;
      return;
    }
    this.roomsLoading = true;
    try {
      const rooms = await this.roomApi.list(homeId).catch(() => [] as RoomVO[]);
      const devices = await this.deviceApi.listByHome(homeId).catch(() => [] as DeviceVO[]);
      const members = await this.memberApi.listMembers(homeId).catch(() => [] as HomeMemberVO[]);
      // 走后端统计接口(在线/运行中/总设备)
      const emptyStats: DeviceStatisticsVO = { total: 0, online: 0, running: 0 };
      const statistics = await this.deviceApi.statistics(homeId).catch((): DeviceStatisticsVO => emptyStats);
      this.deviceStatistics = {
        total: typeof statistics.total === 'number' ? statistics.total : 0,
        online: typeof statistics.online === 'number' ? statistics.online : 0,
        running: typeof statistics.running === 'number' ? statistics.running : 0
      };
      const newRooms: Room[] = [];
      for (let i = 0; i < rooms.length; i++) {
        const r = rooms[i];
        const r2: Room = {
          id: r.id, name: r.name, type: r.type,
          deviceCount: 0, onlineCount: 0
        };
        newRooms.push(r2);
      }
      this.rooms = newRooms;
      this.devices = devices;
      this.members = members;
      // 设备 -> 房间的统计
      const updated: Room[] = [];
      for (let i = 0; i < this.rooms.length; i++) {
        const r = this.rooms[i];
        let dc = 0;
        let oc = 0;
        for (let j = 0; j < devices.length; j++) {
          if (devices[j].roomId === r.id) {
            dc++;
            if (devices[j].status === 'on' || devices[j].status === 'off') oc++;
          }
        }
        const nr: Room = {
          id: r.id, name: r.name, type: r.type,
          deviceCount: dc, onlineCount: oc
        };
        updated.push(nr);
      }
      this.rooms = updated;
      // 加载环境数据(取第一个有设备的房间)
      if (this.rooms.length > 0) {
        this.loadEnvironment(this.rooms[0].id);
      }
    } catch (err) {
      console.error('HomePage: 加载家庭数据失败 - ' + JSON.stringify(err));
    } finally {
      this.roomsLoading = false;
    }
  }

  private async loadEnvironment(roomId: number) {
    try {
      const data = await this.deviceApi.getEnvironment(roomId);
      const idx = this.rooms.findIndex(r => r.id === roomId);
      if (idx >= 0) {
        const room = this.rooms[idx];
        const nr: Room = {
          id: room.id, name: room.name, type: room.type,
          deviceCount: room.deviceCount, onlineCount: room.onlineCount,
          envTemp: data.temperature,
          envHumidity: data.humidity,
          envLight: data.light
        };
        const arr: Room[] = [];
        for (let i = 0; i < this.rooms.length; i++) {
          arr.push(i === idx ? nr : this.rooms[i]);
        }
        this.rooms = arr;
      }
    } catch (e) {
      // ignore
    }
  }

  // ==================== 下拉刷新 ====================
  private async onRoomRefresh() {
    this.roomsRefreshing = true;
    const f = this.families[this.currentFamilyIndex];
    if (f && f.id > 0) {
      await this.loadHomeData(f.id);
    }
    this.roomsRefreshing = false;
  }

  private async onDeviceRefresh() {
    this.devicesRefreshing = true;
    const f = this.families[this.currentFamilyIndex];
    if (f && f.id > 0) {
      await this.loadHomeData(f.id);
    }
    this.devicesRefreshing = false;
  }

  selectFamily(index: number): void {
    this.currentFamilyIndex = index;
    this.showFamilyDropdown = false;
    const f = this.families[index];
    if (f.id > 0) this.loadHomeData(f.id);
  }

  // ==================== 设备控制 ====================
  async toggleDevice(d: DeviceVO) {
    if (d.status !== 'on' && d.status !== 'off') {
      promptAction.showToast({ message: '设备离线或状态不可切换' });
      return;
    }
    const target = d.status === 'on' ? 'off' : 'on';
    const arr: DeviceVO[] = [];
    for (let i = 0; i < this.devices.length; i++) {
      if (this.devices[i].id === d.id) {
        const orig = this.devices[i];
        const nd: DeviceVO = { id: orig.id, roomId: orig.roomId, roomName: orig.roomName,
          typeId: orig.typeId, typeName: orig.typeName, name: orig.name,
          deviceCode: orig.deviceCode, status: target,
          gatewayId: orig.gatewayId, gatewayType: orig.gatewayType, createTime: orig.createTime };
        arr.push(nd);
      } else {
        arr.push(this.devices[i]);
      }
    }
    this.devices = arr;
    try {
      await this.deviceApi.control(d.id, target === 'on' ? 1 : 2);
    } catch (err) {
      const arr2: DeviceVO[] = [];
      for (let i = 0; i < this.devices.length; i++) {
        if (this.devices[i].id === d.id) {
          const orig = this.devices[i];
          const nd: DeviceVO = { id: orig.id, roomId: orig.roomId, roomName: orig.roomName,
            typeId: orig.typeId, typeName: orig.typeName, name: orig.name,
            deviceCode: orig.deviceCode, status: d.status,
            gatewayId: orig.gatewayId, gatewayType: orig.gatewayType, createTime: orig.createTime };
          arr2.push(nd);
        } else {
          arr2.push(this.devices[i]);
        }
      }
      this.devices = arr2;
      promptAction.showToast({ message: '控制失败' });
    }
  }

  getWeatherEmoji(): string {
    const c = this.weather.weatherCode;
    if (c <= 1) return '☀️';
    if (c <= 3) return '⛅';
    if (c === 45 || c === 48) return '🌫️';
    if (c >= 51 && c <= 57) return '🌦️';
    if (c >= 61 && c <= 67) return '🌧️';
    if (c >= 80 && c <= 82) return '🌧️';
    if (c >= 95) return '⛈️';
    return '🌤️';
  }

  // 2026-07-18: getEnvEmoji 已废弃 — 温湿度/光照图标统一替换为 SVG icon_temperature/humidity/environment
  //   原 getEnvEmoji(temp) 按温度分级返回 emoji(🔥/🌡️/🌤️/🌥️/❄️)
  //   现在三个 EnvTag 都用同一个 icon_temperature,不再需要分级
  //   保留空函数避免 ArkTS 调用方残留报 undefined,可直接删除本函数

  get totalDevices(): number { return this.devices.length; }
  get onlineDevices(): number {
    let c = 0;
    for (let i = 0; i < this.devices.length; i++) {
      if (this.devices[i].status === 'on' || this.devices[i].status === 'off') c++;
    }
    return c;
  }
  get activeDevices(): number {
    let c = 0;
    for (let i = 0; i < this.devices.length; i++) {
      if (this.devices[i].status === 'on') c++;
    }
    return c;
  }

  getRoomDevices(roomId: number): DeviceVO[] {
    const arr: DeviceVO[] = [];
    for (let i = 0; i < this.devices.length; i++) {
      if (this.devices[i].roomId === roomId) arr.push(this.devices[i]);
    }
    return arr;
  }

  hasRoomLights(roomId: number): boolean {
    for (let i = 0; i < this.devices.length; i++) {
      const d = this.devices[i];
      if (d.roomId === roomId && d.typeName && d.typeName.indexOf('灯') >= 0) return true;
    }
    return false;
  }

  areRoomLightsAllOn(roomId: number): boolean {
    const ls: DeviceVO[] = [];
    for (let i = 0; i < this.devices.length; i++) {
      const d = this.devices[i];
      if (d.roomId === roomId && d.typeName && d.typeName.indexOf('灯') >= 0) ls.push(d);
    }
    if (ls.length === 0) return false;
    for (let i = 0; i < ls.length; i++) {
      if (ls[i].status !== 'on') return false;
    }
    return true;
  }

  navigateToHomeEdit() {
    const f = this.families[this.currentFamilyIndex];
    if (!f || f.id <= 0) {
      promptAction.showToast({ message: '请先创建或加入家庭' });
      return;
    }
    const params = new HomeEditNavParams(f.id, f.name, f.address, f.role, f.createTime);
    router.pushUrl({
      url: 'pages/mine/HomeInfoEditPage',
      params: params
    });
  }

  openRoomDetail(room: Room) {
    // 2026-07-18: 携带 room.type,详情页编辑对话框可预填当前类型
    const params = new RoomNavParams(room.id, room.name, room.type || '');
    router.pushUrl({
      url: 'pages/RoomDetailPage',
      params: params
    });
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 【核心修复】：将 Column 替换为 Scroll，或者在 Column 内部做高度拆分
      // 这里推荐使用 Column 嵌套，让内容区域使用 layoutWeight(1) 撑满剩余空间
      Column() {
        // 1. 头部和 Tab 保持固定
        NetErrorBanner({ onRetry: () => { this.retryLoad(); } })
        this.TopBarBuilder()
        this.SubTabBuilder()

        // 2. 【核心修复】：内容区域必须设置 layoutWeight(1) 占据剩余高度
        // 这样 RoomTabContent 里的 WaterFlow 才能知道自己最多只能长这么高，从而触发内部滚动
        Column() {
          if (this.activeSubTab === 0) {
            this.RoomTabContent()
          } else if (this.activeSubTab === 1) {
            this.DeviceTabContent()
          } else {
            this.HomeTabContent()
          }
        }
        .layoutWeight(1) // 关键：自动填满除去头部和Tab之外的剩余屏幕空间
        .width('100%')
      }
      .width('100%')
      .height('100%') // 外层 Column 占满全屏

      // 3. 悬浮下拉菜单（保持在 Stack 中，不受滚动影响）
      if (this.showFamilyDropdown) {
        this.FamilyDropdownOverlay()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.t().bg)
  }


  // 2026-07-18: 顶部标题「xxx 的家」显示规则
  //   优先用用户表的 nickname(如 zhangsan);fallback 到 home.name(如 zhangsan 的家)
  //   即:登录后「xxx 的家」始终与当前用户昵称绑定,home 改名不影响这段
  private getFamilyTitleNick(): string {
    if (this.myNickname) return this.myNickname;
    const name = this.families[this.currentFamilyIndex]?.name || '';
    // 后端返回 home.name 为 "zhangsan 的家" 时,剥离 "的家" 后缀作为 fallback
    const idx = name.indexOf('的家');
    return idx > 0 ? name.substring(0, idx) : name;
  }

  @Builder
  TopBarBuilder() {
    Row() {
      Row() {
        Column().width(2).height(14).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        // 2026-07-18: 标题改为 nickname + '的家',fallback 到 home.name
        Row() {
          Text(this.getFamilyTitleNick())
            .fontSize(19).fontWeight(FontWeight.Bold)
            .fontColor(this.t().textPri).letterSpacing(0.5)
          Text('的家')
            .fontSize(15).fontWeight(FontWeight.Medium)
            .fontColor(this.t().textSec).margin({ left: 4 })
        }
        if (this.families[this.currentFamilyIndex]?.address) {
          Text(this.families[this.currentFamilyIndex].address)
            .fontSize(11).fontColor(this.t().textSec)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ left: 8 })
        }
        Image($r('sys.media.ohos_ic_public_arrow_down'))
          .width(14).height(14).fillColor(this.t().textSec).margin({ left: 6 })
      }
      .padding({ left: 4, right: 10, top: 6, bottom: 6 })
      .borderRadius(14)
      .onClick(() => { toggleFamilyDropdown(this); })

      Image($r('sys.media.ohos_ic_public_edit'))
        .width(16).height(16).fillColor(this.t().textSec).margin({ left: 6 })
        .onClick(() => { navigateHomeEdit(this); })

      Blank()

      Row() {
        if (this.weather.isLoading) {
          Text('…').fontSize(13).fontColor(this.t().textSec).opacity(0.5)
        } else if (this.weather.loadFailed) {
          Text('--°').fontSize(13).fontColor(this.t().textSec).opacity(0.5)
        } else {
          Text(this.getWeatherEmoji()).fontSize(15)
          Text(this.weather.condition + ' ' + this.weather.temperature + '°')
            .fontSize(13).fontColor(this.t().textSec).margin({ left: 4 })
        }
      }

      Image($r('sys.media.ohos_ic_public_add'))
        .width(24).height(24).fillColor(this.t().textPri)
        .margin({ left: 16 })
        .onClick(() => { router.pushUrl({ url: 'pages/RoomManagePage' }); })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 16, bottom: 12 })
  }

  @Builder
  SubTabBuilder() {
    Row() {
      this.SubTabItem('房间', 0)
      this.SubTabItem('设备', 1)
      this.SubTabItem(this.families[this.currentFamilyIndex]?.name || '家', 2)
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 4, bottom: 4 })
  }

  @Builder
  SubTabItem(label: string, index: number) {
    Column() {
      Text(label).fontSize(17)
        .fontWeight(this.activeSubTab === index ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.activeSubTab === index ? this.t().textPri : this.t().textSec)
        .letterSpacing(1)
        .padding({ left: 4, right: 4, top: 6, bottom: 6 })
      if (this.activeSubTab === index) {
        Row().width(20).height(2).borderRadius(1)
          .linearGradient({
            direction: GradientDirection.Left,
            colors: [[this.t().goldSoft, 0.0], [this.t().gold, 0.5], [this.t().goldSoft, 1.0]]
          })
          .margin({ top: 6 })
      } else {
        Row().width(20).height(2).margin({ top: 6 }).opacity(0)
      }
    }
    .alignItems(HorizontalAlign.Center)
    .margin({ right: 28 })
    .onClick(() => { setActiveSubTab(this, index); })
  }

  @Builder
  RoomTabContent() {
    if (this.roomsLoading) {
      this.LoadingView('加载房间中…')
    } else if (this.rooms.length === 0) {
      this.RoomEmptyView()
    } else {
      Refresh({ refreshing: $$this.roomsRefreshing }) {
        // 【核心修复 1】：必须用 Scroll 包裹 WaterFlow，赋予其滚动能力
        Scroll() {
          Column() {
            // this.SmartSceneQuickBar()
            WaterFlow() {
              ForEach(this.rooms, (room: Room) => {
                FlowItem() {
                  this.RoomCardBuilder(room)
                }
                .width('100%')
              }, (room: Room) => `room_${room.id}`)
            }
            // 【核心修复 2】：必须给 WaterFlow 明确的高度或权重
            // 如果不给高度，它会随着数据变高，导致 Scroll 无法判断何时需要滚动
            .layoutWeight(1)
            .columnsTemplate('1fr')
            .columnsGap(12)
            .rowsGap(12)
          .padding({ left: 16, right: 16, bottom: 24 })
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
          }
        }
        // Scroll 的样式设置
        .scrollBar(BarState.Off)
        .layoutWeight(1)
        .width('100%')
      }
    }
  }

  @Builder
  SmartSceneQuickBar() {
    Column() {
      Row() {
        Column().width(16).height(2).backgroundColor(this.t().gold).borderRadius(1).margin({ right: 8 })
        Text('智能场景').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.t().textPri).letterSpacing(1)
        Blank()
        Text('全部 ›').fontSize(12).fontColor(this.t().wood)
      }
      .width('100%')
      .padding({ left: 4, right: 4, top: 12, bottom: 8 })
      .onClick(() => {
        router.pushUrl({ url: 'pages/ScenePage' });
      })

      Scroll() {
        Row() {
          ForEach(SMART_SCENE_PRESETS, (preset: SmartScenePreset) => {
            this.SmartSceneChip(preset)
          }, (preset: SmartScenePreset) => `ssq_${preset.key}`)
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .width('100%')
      .height(86)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 4, bottom: 4 })
    .margin({ bottom: 4 })
  }

  @Builder
  SmartSceneChip(preset: SmartScenePreset) {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(44).height(44).fill(preset.bg)
        Text(preset.emoji).fontSize(22)
      }
      Text(preset.name).fontSize(11).fontColor(this.t().textPri)
        .margin({ top: 6 })
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width(64)
    .alignItems(HorizontalAlign.Center)
    .margin({ right: 8 })
    .onClick(() => {
      router.pushUrl({ url: 'pages/ScenePage' });
    })
  }

  @Builder
  RoomCardBuilder(room: Room) {
    Column() {
      Row()
        .width('100%').height(1.5)
        .linearGradient({
          direction: GradientDirection.Left,
          colors: [[0x00000000, 0.0], [this.t().gold, 0.5], [0x00000000, 1.0]]
        })
        .opacity(0.5)

      Row() {
        Stack({ alignContent: Alignment.Center }) {
          Circle().width(46).height(46).fill(this.t().cardDark)
          // 2026-07-18: emoji → SVG,与 RoomManagePage 用户创建时一致
          Image(this.getRoomIconRes(room.type))
            .width(28).height(28)
            .fillColor(this.t().wood)
            .objectFit(ImageFit.Contain)
        }
        Column() {
          Row() {
            Text(room.name).fontSize(18).fontWeight(FontWeight.Bold)
              .fontColor(this.t().textPri).letterSpacing(0.5)
            Text(room.onlineCount + '/' + room.deviceCount + ' 在线')
              .fontSize(11).fontColor(this.t().textSec).margin({ left: 10 })
          }
          if (room.envTemp !== undefined) {
            Row() {
              // 2026-07-18: emoji → SVG,与 RoomDetailPage EnvCard 完全一致
              this.EnvTag($r('app.media.icon_temperature'), room.envTemp + '°C', '#F2A979')
              this.EnvTag($r('app.media.icon_humidity'), room.envHumidity + '%', '#1296db')
              if (room.envLight !== undefined) {
                this.EnvTag($r('app.media.icon_environment'), room.envLight + ' lux', '#06a611')
              }
            }.margin({ top: 6 })
          } else {
            Text('点击查看设备与环境数据')
              .fontSize(11).fontColor(this.t().textSec).margin({ top: 6 })
          }
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 12 })
        .layoutWeight(1)

        Image($r('sys.media.ohos_ic_public_arrow_right'))
          .width(18).height(18).fillColor(this.t().gold).opacity(0.8)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .onClick(() => { openRoomDetailOuter(this, room); })
      .margin({ top: 18 })

      Row().width('100%').height(0.5).backgroundColor(this.t().border)
        .margin({ top: 16, bottom: 16 })

      Flex({ wrap: FlexWrap.Wrap }) {
        if (this.hasRoomLights(room.id)) {
          // 2026-07-18: emoji → SVG
          //   灯全开: icon_light2(暖色 #5F9E8C active 版本)
          //   灯全关: icon_light1(灰色 #bfbfbf inactive 版本)
          // 注意:ArkUI @Builder 函数体只能写 UI 组件语法,不允许 const 声明,
          //   isAllOn 必须 inline 到每一个参数里
          this.QuickActionBtn(
            this.areRoomLightsAllOn(room.id) ? $r('app.media.icon_light2') : $r('app.media.icon_light1'),
            this.areRoomLightsAllOn(room.id) ? '灯全关' : '灯全开',
            this.areRoomLightsAllOn(room.id),
            this.t().wood,
            () => { toggleRoomLightsOuter(this, room.id); }
          )
        }
        // 2026-07-18: emoji → SVG,"📱 设备" 用 icon_all1 (全部分类图标)
        this.QuickActionBtn($r('app.media.icon_all1'), '设备', false, this.t().gold,
          () => { setActiveSubTab(this, 1); })
      }
      .width('100%')
    }
    .padding({ left: 20, right: 20, top: 0, bottom: 20 })
    .borderRadius(20)
    .linearGradient({
      direction: GradientDirection.Top,
      colors: [[this.t().cardWhite, 0.0], [this.t().cardWhiteWarm, 1.0]]
    })
    .shadow({ radius: 20, color: this.t().shadowLight, offsetX: 0, offsetY: 4 })
  }

  toggleRoomLights(roomId: number, turnOn: boolean) {
    for (let i = 0; i < this.devices.length; i++) {
      const t = this.devices[i];
      if (t.roomId === roomId && (t.status === 'on' || t.status === 'off') && (t.status === 'on') !== turnOn) {
        this.toggleDevice(t);
      }
    }
  }

  // 2026-07-18: 房间类型 → SVG 资源
  //   与 RoomManagePage 的 roomTypes.iconRes 字段保持同一映射
  //   key 仅比对主串,容错:老数据/后端脏数据走 icon_Customize
  private getRoomIconRes(type: string): Resource {
    const t = (type || '').toLowerCase();
    if (t.indexOf('living') >= 0) return $r('app.media.icon_livingroom');
    if (t.indexOf('dining') >= 0) return $r('app.media.icon_Restaurant');
    if (t.indexOf('study') >= 0 || t.indexOf('office') >= 0) return $r('app.media.icon_study');
    if (t.indexOf('bed') >= 0) return $r('app.media.icon_bedroom');
    if (t.indexOf('kitchen') >= 0) return $r('app.media.icon_Kitchen');
    if (t.indexOf('bath') >= 0) return $r('app.media.icon_bathroom');
    if (t.indexOf('balcony') >= 0) return $r('app.media.icon_balcony');
    if (t.indexOf('corridor') >= 0) return $r('app.media.icon_corridor');
    if (t.indexOf('custom') >= 0) return $r('app.media.icon_Customize');
    return $r('app.media.icon_Customize');
  }

  // 2026-07-18: emoji → SVG
  //   温度:icon_temperature(暖橙)
  //   湿度:icon_humidity(蓝)
  //   光照:icon_environment(绿 —— 项目无 sun 图标, 使用最接近的环境图标)
  @Builder
  EnvTag(iconRes: Resource, value: string, iconColor: string) {
    Row() {
      Image(iconRes)
        .width(11).height(11)
        .fillColor(iconColor)
        .objectFit(ImageFit.Contain)
      Text(value).fontSize(11).fontWeight(FontWeight.Medium)
        .fontColor(this.t().textSec).margin({ left: 3 })
    }
    .padding({ left: 8, right: 8, top: 3, bottom: 3 })
    .backgroundColor(this.t().cardDark).borderRadius(8)
    .margin({ right: 6 })
  }

  // 2026-07-18: QuickActionBtn 第一参数从 emoji string 改成 SVG Resource,
  //   fillColor 用主题主色(active) / textSec(inactive) 区分状态
  @Builder
  QuickActionBtn(iconRes: Resource, label: string, isActive: boolean, activeColor: string, onClick: () => void) {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width(38).height(38).borderRadius(12)
          .backgroundColor(isActive ? '#ae8d5a' : '#f0ece3')
        Image(iconRes)
          .width(20).height(20)
          .fillColor(isActive ? '#FFFFFF' : this.t().textSec)
          .objectFit(ImageFit.Contain)
      }
      .width(38).height(38)
      Text(label).fontSize(10)
        .fontColor(isActive ? activeColor : this.t().textSec)
        .fontWeight(isActive ? FontWeight.Medium : FontWeight.Normal)
        .margin({ top: 4 })
    }
    .alignItems(HorizontalAlign.Center)
    .padding({ left: 4, right: 4 })
    .margin({ right: 6 })
    .onClick(onClick)
  }

  @Builder
  DeviceTabContent() {
    if (this.roomsLoading) this.LoadingView('加载设备中…')
    else if (this.devices.length === 0) this.EmptyView('📭', '暂无设备', '点击右上角 + 添加设备')
    else this.DeviceList()
  }

  @Builder
  DeviceList() {
    Refresh({ refreshing: $$this.devicesRefreshing }) {
      Scroll() {
        Column() {
          ForEach(this.rooms, (room: Room) => {
            if (this.getRoomDevices(room.id).length > 0) {
              this.DeviceGroupBuilder(room, this.getRoomDevices(room.id))
            }
          }, (room: Room) => `group_${room.id}`)
          Blank().height(24)
        }
        .width('100%')
      }
      .layoutWeight(1).width('100%')
      .scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
    }
    .onRefreshing(() => {
      this.onDeviceRefresh();
    })
  }

  @Builder
  DeviceGroupBuilder(room: Room, devs: DeviceVO[]) {
    Column() {
      Row() {
        Column().width(2).height(13).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        Text(room.name).fontSize(15).fontWeight(FontWeight.Bold)
          .fontColor(this.t().textPri).letterSpacing(0.5)
        Text(devs.length + ' 个设备').fontSize(11).fontColor(this.t().textSec).margin({ left: 8 })
      }
      .width('100%').padding({ left: 20, bottom: 10 })

      Grid() {
        ForEach(devs, (device: DeviceVO) => {
          GridItem() { this.DeviceCardMini(device) }
        }, (device: DeviceVO) => `dev_${device.id}`)
      }
      .columnsTemplate('1fr 1fr')
      .columnsGap(12).rowsGap(12)
      .padding({ left: 16, right: 16 })
      .width('100%')
    }
    .width('100%')
  }

  @Builder
  DeviceCardMini(d: DeviceVO) {
    Row() {
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(40).height(40).fill(deviceTypeVisual(d.typeId, d.typeName).bg)
        Image(d.status === 'on'
          ? deviceTypeVisual(d.typeId, d.typeName).iconOn
          : deviceTypeVisual(d.typeId, d.typeName).iconOff)
          .width(24).height(24).fillColor(this.t().textPri)
      }
      Column() {
        Text(d.name).fontSize(13).fontWeight(FontWeight.Medium)
          .fontColor(this.t().textPri)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Row() {
          Circle({ width: 5, height: 5 })
            .fill(d.status === 'on' ? this.t().forest : this.t().woodSoft)
          Text(d.status === 'on' ? '已开启' : (d.status === 'off' ? '已关闭' : '未知'))
            .fontSize(11).fontColor(d.status === 'on' ? this.t().forest : this.t().textSec)
            .margin({ left: 5 })
        }.margin({ top: 3 })
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 10 })
      .layoutWeight(1)

      Toggle({ type: ToggleType.Switch, isOn: d.status === 'on' })
        .selectedColor(this.t().forest)
        .width(38).height(22)
        .enabled(d.status === 'on' || d.status === 'off')
        .onChange(() => { toggleDeviceOuter(this, d); })
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 14, bottom: 14 })
    .borderRadius(16)
    .backgroundColor(this.t().cardWhite)
    .shadow({ radius: 12, color: this.t().shadowLight, offsetX: 0, offsetY: 2 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  HomeTabContent() {
    Column() {
      if (!this.families[this.currentFamilyIndex] || this.families[this.currentFamilyIndex].id <= 0) this.EmptyView('🏠', '尚未加入任何家庭', '请创建或加入家庭后查看')
      else this.HomeTabContentBody()
    }
    .width('100%').layoutWeight(1)
  }

  @Builder
  HomeTabContentBody() {
    Scroll() {
      Column() {
        // 顶部装饰 + 家庭名
        Row().width(48).height(1.5).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ top: 4, bottom: 18 })
        Text('🏠').fontSize(40)
        Text(this.families[this.currentFamilyIndex].name).fontSize(22).fontWeight(FontWeight.Bold)
          .fontColor(this.t().textPri).letterSpacing(1).margin({ top: 10 })
        Text('欢迎回家').fontSize(13).fontColor(this.t().textSec)
          .letterSpacing(2).margin({ top: 4 })

        // 设备统计:在线 / 运行中 / 总设备 (走 GET /devices/statistics 后端统计)
        Row() {
          this.StatItem(this.deviceStatistics.online + '', '在线设备')
          this.StatDivider()
          this.StatItem(this.deviceStatistics.running + '', '运行中')
          this.StatDivider()
          this.StatItem(this.deviceStatistics.total + '', '总设备')
        }
        .width('100%').justifyContent(FlexAlign.SpaceEvenly)
        .margin({ top: 24, bottom: 8 })

        // 家庭成员
        this.SectionHeader('家庭成员')
        if (this.members.length === 0) {
          this.EmptySub('👥', '暂无成员', '邀请好友一起管理家庭吧')
        } else {
          Column() {
            ForEach(this.members, (m: HomeMemberVO, index: number) => {
              this.MemberRowBuilder(m, index === this.members.length - 1)
            }, (m: HomeMemberVO) => `hm_${m.id}`)
          }
          .width('92%')
          .borderRadius(16)
          .backgroundColor(this.t().cardWhite)
          .shadow({ radius: 12, color: this.t().shadowLight, offsetX: 0, offsetY: 2 })
        }

        // 房间概况
        this.SectionHeader('房间概况')
        if (this.rooms.length === 0) {
          this.EmptySub('🚪', '暂无房间', '请到「房间管理」中创建')
        } else {
          Column() {
            ForEach(this.rooms, (room: Room) => {
              this.HomeRoomItem(room)
            }, (room: Room) => `hr_${room.id}`)
          }
          .width('92%')
          .borderRadius(16)
          .backgroundColor(this.t().cardWhite)
          .shadow({ radius: 12, color: this.t().shadowLight, offsetX: 0, offsetY: 2 })
        }

        Blank().height(24)
      }
      .width('100%')
    }
    .layoutWeight(1).width('100%')
    .scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  EmptySub(emoji: string, title: string, hint: string) {
    Column() {
      Text(emoji).fontSize(36).opacity(0.5)
      Text(title).fontSize(13).fontColor(this.t().textSec).margin({ top: 6 })
      Text(hint).fontSize(11).fontColor(this.t().textTert).margin({ top: 3 })
    }
    .width('92%')
    .padding(24)
    .borderRadius(16)
    .backgroundColor(this.t().cardWhite)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  MemberRowBuilder(m: HomeMemberVO, isLast: boolean) {
    Row() {
      Stack() {
        if (m.avatar) {
          Image(m.avatar).width(40).height(40).borderRadius(20).objectFit(ImageFit.Cover)
        } else {
          Circle().width(40).height(40).fill(this.t().wood)
          Text(m.nickname ? m.nickname.charAt(0).toUpperCase() : '?')
            .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
        }
      }
      Column() {
        Text(m.nickname || '成员').fontSize(14).fontWeight(FontWeight.Medium)
          .fontColor(this.t().textPri)
        Text(m.joinTime ? '加入于 ' + m.joinTime.substring(0, 10) : '已加入')
          .fontSize(11).fontColor(this.t().textSec).margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 12 })
      .layoutWeight(1)
      Text(roleLabel(m.role))
        .fontSize(11).fontColor(this.t().wood)
        .padding({ left: 8, right: 8, top: 2, bottom: 2 })
        .backgroundColor(this.t().woodLight)
        .borderRadius(8)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    if (!isLast) {
      Row().width('100%').height(0.5).backgroundColor(this.t().border).margin({ left: 70, right: 16 })
    }
  }

  @Builder
  StatItem(value: string, label: string) {
    Column() {
      Text(value).fontSize(26).fontWeight(FontWeight.Bold)
        .fontColor(this.t().textPri).letterSpacing(0.5)
      Text(label).fontSize(11).fontColor(this.t().textSec).margin({ top: 4 })
    }
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  StatDivider() {
    Column().width(1).height(28)
      .linearGradient({
        direction: GradientDirection.Top,
        colors: [[0x00000000, 0.0], [this.t().gold, 0.5], [0x00000000, 1.0]]
      })
      .opacity(0.5)
  }

  @Builder
  SectionHeader(title: string) {
    Row() {
      Column().width(16).height(2).backgroundColor(this.t().gold)
        .borderRadius(1).margin({ right: 8 })
      Text(title).fontSize(15).fontWeight(FontWeight.Bold)
        .fontColor(this.t().textPri).letterSpacing(1)
    }
    .width('100%').padding({ left: 20, top: 24, bottom: 12 })
  }

  @Builder
  HomeRoomItem(room: Room) {
    Row() {
      // 2026-07-18: emoji → SVG,与 RoomManagePage 用户创建时一致
      Image(this.getRoomIconRes(room.type))
        .width(28).height(28)
        .fillColor(this.t().wood)
        .objectFit(ImageFit.Contain)
      Column() {
        Text(room.name).fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Text(room.envTemp !== undefined
          ? room.envTemp + '°C  ·  ' + room.envHumidity + '%  ·  ' + room.deviceCount + ' 设备'
          : room.deviceCount + ' 个设备')
          .fontSize(12).fontColor(this.t().textSec).margin({ top: 3 })
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 12 }).layoutWeight(1)
      Text(room.onlineCount + '/' + room.deviceCount)
        .fontSize(12).fontColor(this.t().gold)
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 16, bottom: 16 })
    .borderRadius(16).backgroundColor(this.t().cardWhite)
    .margin({ left: 16, right: 16, top: 6 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => { openRoomDetailOuter(this, room); })
  }

  @Builder
  FamilyDropdownOverlay() {
    Column()
      .width('100%').height('100%')
      .backgroundColor('rgba(0,0,0,0.0)')
      .onClick(() => { closeDropdown(this); })
      .position({ x: 0, y: 0 })

    Column() {
      ForEach(this.families, (family: HomeItem, index: number) => {
        Column() {
          Row() {
            if (this.currentFamilyIndex === index) {
              Column().width(2).height(14).backgroundColor(this.t().gold)
                .borderRadius(1).margin({ right: 10 })
            } else {
              Column().width(2).height(14).margin({ right: 10 }).opacity(0)
            }
            Column() {
              Text(family.name).fontSize(15)
                .fontColor(this.currentFamilyIndex === index ? this.t().textPri : this.t().textSec)
                .fontWeight(this.currentFamilyIndex === index ? FontWeight.Medium : FontWeight.Normal)
              if (family.address) {
                Text(family.address).fontSize(11).fontColor(this.t().textSec)
                  .opacity(0.7).margin({ top: 2 })
              }
            }
            .alignItems(HorizontalAlign.Start).layoutWeight(1)
            if (this.currentFamilyIndex === index) {
              Text('✓').fontSize(14).fontColor(this.t().gold)
            }
          }
          .width('100%').padding({ left: 18, right: 18, top: 14, bottom: 14 })
          .onClick(() => { selectFamilyOuter(this, index); })
        }
        if (index < this.families.length - 1) {
          Row().width('100%').height(0.5).backgroundColor(this.t().border)
            .margin({ left: 18, right: 18 })
        }
      }, (family: HomeItem) => `f_${family.id}`)

      Row().width('100%').height(0.5).backgroundColor(this.t().border)
        .margin({ left: 18, right: 18 })
      Row() {
        Column().width(2).height(14).margin({ right: 10 }).opacity(0)
        Text('+ 创建新家庭').fontSize(14).fontColor(this.t().textSec).letterSpacing(0.5)
      }
      .width('100%').padding({ left: 18, right: 18, top: 14, bottom: 14 })
      .onClick(() => {
        closeDropdown(this);
        router.pushUrl({ url: 'pages/CreateHomePage' });
      })
      Row() {
        Column().width(2).height(14).margin({ right: 10 }).opacity(0)
        Text('↪ 加入已有家庭').fontSize(14).fontColor(this.t().textSec).letterSpacing(0.5)
      }
      .width('100%').padding({ left: 18, right: 18, top: 14, bottom: 14 })
      .onClick(() => {
        closeDropdown(this);
        router.pushUrl({ url: 'pages/JoinHomePage' });
      })
    }
    .width(220)
    .backgroundColor(this.t().cardWhite)
    .borderRadius(16)
    .shadow({ radius: 24, color: this.t().shadow, offsetX: 0, offsetY: 8 })
    .position({ x: 20, y: 60 })
  }

  @Builder
  EmptyView(emoji: string, title: string, hint: string) {
    Column() {
      Text(emoji).fontSize(48).opacity(0.6)
      Text(title).fontSize(15).fontColor(this.t().textSec).margin({ top: 14 })
      Text(hint).fontSize(12).fontColor(this.t().wood).margin({ top: 6 })
    }
    .width('100%').padding({ top: 100 }).alignItems(HorizontalAlign.Center)
  }

  @Builder
  RoomEmptyView() {
    Column() {
      Text('🏚').fontSize(64).opacity(0.6)
      Text('还没有房间').fontSize(16).fontColor(this.t().textSec).margin({ top: 14 })
      Text('点击下方按钮创建您的第一个房间')
        .fontSize(12).fontColor(this.t().wood).margin({ top: 6 })
      Button('+  创建房间')
        .height(44).width('60%')
        .fontSize(15).fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
        .backgroundColor(this.t().wood)
        .borderRadius(22)
        .margin({ top: 24 })
        .onClick(() => { navigateToRoomManage(this); })
      Text('或到 我的 → 房间管理 进行更多操作')
        .fontSize(11).fontColor(this.t().textTert).margin({ top: 12 })
    }
    .width('100%').padding({ top: 80 }).alignItems(HorizontalAlign.Center)
  }

  @Builder
  LoadingView(text: string) {
    Column() {
      LoadingProgress().width(40).height(40).color(this.t().wood)
      Text(text).fontSize(13).fontColor(this.t().textSec).margin({ top: 12 })
    }
    .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
}

// 顶层辅助函数(避免 @Builder 内 `this` 引用问题)
function openRoomDetailOuter(page: HomePage, room: Room): void {
  // 2026-07-18: 携带 room.type,RoomDetailPage 编辑对话框可预填当前类型
  const params = new RoomNavParams(room.id, room.name, room.type || '');
  router.pushUrl({
    url: 'pages/RoomDetailPage',
    params: params
  });
}

function closeDropdown(page: HomePage): void {
  page.showFamilyDropdown = false;
}

function selectFamilyOuter(page: HomePage, index: number): void {
  page.selectFamily(index);
}

function toggleFamilyDropdown(page: HomePage): void {
  page.showFamilyDropdown = !page.showFamilyDropdown;
}

function navigateHomeEdit(page: HomePage): void {
  page.navigateToHomeEdit();
}

function setActiveSubTab(page: HomePage, index: number): void {
  page.activeSubTab = index;
}

function toggleRoomLightsOuter(page: HomePage, roomId: number): void {
  page.toggleRoomLights(roomId, !page.areRoomLightsAllOn(roomId));
}

function toggleDeviceOuter(page: HomePage, d: DeviceVO): void {
  page.toggleDevice(d);
}

function navigateToRoomManage(page: HomePage): void {
  const f = page.families[page.currentFamilyIndex];
  const p = new RoomNavParams2(f ? f.id : 0, f ? f.role : '');
  router.pushUrl({ url: 'pages/RoomManagePage', params: p });
}

class RoomNavParams2 {
  homeId: number;
  homeRole: string;
  constructor(homeId: number, homeRole: string) {
    this.homeId = homeId;
    this.homeRole = homeRole;
  }
}
