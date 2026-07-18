// pages/DevicePage.ets
// 设备总览页(集成后端 + 搜索 + 分类 + 设备详情)
// 2026-07-07: 增加长按删除 + 监听设备变更事件,跨页自动刷新
import { router, promptAction } from '@kit.ArkUI';
import { UserApi, HomeItem } from '../api/UserApi';
import { RoomApi } from '../api/RoomApi';
import { DeviceApi } from '../api/DeviceApi';
import { deviceTypeVisual, deviceTypeLabel, getThemeTokens, ThemeTokens } from '../common/DesignTokens';
import { DeviceVO, RoomVO } from '../api/ApiTypes';
import { friendlyErrorMessage } from '../common/NetState';
import { onDeviceChanged, emitDeviceChanged } from '../common/DeviceEvents';

class DeviceDetailNavParams {
  deviceId: number;
  deviceName: string;
  deviceType: string;
  // 2026-07-08: 携带后端 typeId,确保 DeviceControlPage 用 deviceTypeVisual(typeId) 找图标
  deviceTypeId: number;
  constructor(deviceId: number, deviceName: string, deviceType: string, deviceTypeId: number) {
    this.deviceId = deviceId;
    this.deviceName = deviceName;
    this.deviceType = deviceType;
    this.deviceTypeId = deviceTypeId;
  }
}

@Entry
@Component
export struct DevicePage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State searchText: string = '';
  @State activeCategory: string = 'all';
  @State devices: DeviceVO[] = [];
  @State rooms: RoomVO[] = [];
  @State currentHomeId: number = 0;
  @State isLoading: boolean = true;
  @State isSearching: boolean = false;
  @State isDeleting: boolean = false;
  // 跨页事件反注册函数
  private unsubscribeDeviceChanged: (() => void) | null = null;
  private userApi = new UserApi();
  private roomApi = new RoomApi();
  private deviceApi = new DeviceApi();

  aboutToAppear() {
    this.loadAll();
    // 注册跨页面事件:AddDevicePage / RoomDetailPage / DeviceControlPage 修改设备后,这里自动重载
    // 注意:HarmonyOS 在 push 新页面时也会调用 aboutToDisappear,如果在这里反注册,
    //   子页面触发事件时本页监听器已丢失,导致"返回后不刷新"。
    // 修复:不在 aboutToDisappear 中反注册,真正销毁时由 eventHub 统一回收。
    if (this.unsubscribeDeviceChanged === null) {
      this.unsubscribeDeviceChanged = onDeviceChanged(() => {
        if (this.currentHomeId > 0) {
          this.loadAll();
        }
      });
    }
  }

  // 故意不在 aboutToDisappear 中调用 unsubscribeDeviceChanged — 见 aboveToAppear 注释
  aboutToDisappear() { }

  /** 每次页面回到前台时刷新 */
  onPageShow(): void {
    if (this.currentHomeId > 0) {
      this.loadAll();
    }
  }

  private async loadAll() {
    this.isLoading = true;
    try {
      const homes = await this.userApi.getMyHomes();
      const home = homes[0];
      if (!home) {
        this.isLoading = false;
        return;
      }
      this.currentHomeId = home.id;
      const results = await Promise.all([
        this.roomApi.list(home.id).catch(() => [] as RoomVO[]),
        this.deviceApi.listByHome(home.id).catch(() => [] as DeviceVO[])
      ]);
      this.rooms = results[0];
      this.devices = results[1];
    } catch (err) {
      console.error(`DevicePage: 加载失败 - ${JSON.stringify(err)}`);
    } finally {
      this.isLoading = false;
    }
  }

  // 从 deviceTypeName 推断分类
  private inferCategory(d: DeviceVO): string {
    const name = (d.typeName || '').toLowerCase();
    if (name.indexOf('灯') >= 0 || name.indexOf('light') >= 0 || name.indexOf('bulb') >= 0) return 'light';
    if (name.indexOf('窗帘') >= 0 || name.indexOf('curtain') >= 0) return 'curtain';
    if (name.indexOf('空调') >= 0 || name.indexOf('ac') >= 0 || name.indexOf('air') >= 0) return 'ac';
    if (name.indexOf('插座') >= 0 || name.indexOf('socket') >= 0 || name.indexOf('plug') >= 0) return 'socket';
    if (name.indexOf('传感') >= 0 || name.indexOf('sensor') >= 0) return 'sensor';
    if (name.indexOf('安防') >= 0 || name.indexOf('security') >= 0 || name.indexOf('camera') >= 0) return 'security';
    if (name.indexOf('电视') >= 0 || name.indexOf('tv') >= 0) return 'tv';
    if (name.indexOf('风扇') >= 0 || name.indexOf('fan') >= 0) return 'fan';
    return 'other';
  }

  getFilteredDevices(): DeviceVO[] {
    const result: DeviceVO[] = [];
    const kw = this.searchText.trim().toLowerCase();
    for (let i = 0; i < this.devices.length; i++) {
      const d = this.devices[i];
      if (this.activeCategory !== 'all' && this.inferCategory(d) !== this.activeCategory) continue;
      if (kw !== '' && d.name.toLowerCase().indexOf(kw) < 0
        && d.roomName.toLowerCase().indexOf(kw) < 0
        && d.typeName.toLowerCase().indexOf(kw) < 0) {
        continue;
      }
      result.push(d);
    }
    return result;
  }

  private async toggleDevice(d: DeviceVO) {
    if (d.status !== 'on' && d.status !== 'off') return;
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

  /** 长按设备卡片:弹出操作菜单(控制 / 删除) */
  private onCardLongPress(d: DeviceVO) {
    if (this.isDeleting) return;
    promptAction.showDialog({
      title: d.name,
      message: '设备操作',
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '进入控制', color: this.t().wood },
        { text: '删除设备', color: this.t().danger }
      ]
    }).then((r) => {
      if (r.index === 1) {
        // 进入控制页
        const p = new DeviceDetailNavParams(d.id, d.name, d.typeName, d.typeId);
        router.pushUrl({ url: 'pages/DeviceControlPage', params: p });
      } else if (r.index === 2) {
        this.confirmDelete(d);
      }
    });
  }

  /** 二次确认后删除 */
  private confirmDelete(d: DeviceVO) {
    if (this.isDeleting) return;
    promptAction.showDialog({
      title: '删除设备',
      message: `确定要删除「${d.name}」吗?\n删除后将无法恢复,关联的场景配置也会失效。`,
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '删除', color: this.t().danger }
      ]
    }).then((r) => {
      if (r.index === 1) {
        this.handleDelete(d);
      }
    });
  }

  private async handleDelete(d: DeviceVO) {
    if (this.isDeleting) return;
    this.isDeleting = true;
    // 乐观更新:立刻从本地列表移除
    const filtered: DeviceVO[] = [];
    for (let i = 0; i < this.devices.length; i++) {
      if (this.devices[i].id !== d.id) filtered.push(this.devices[i]);
    }
    this.devices = filtered;
    try {
      await this.deviceApi.remove(d.id);
      promptAction.showToast({ message: '设备已删除' });
      // 通知其他页面刷新
      emitDeviceChanged();
    } catch (err) {
      // 失败回滚:重新插入
      const restored: DeviceVO[] = [];
      let inserted = false;
      for (let i = 0; i < this.devices.length; i++) {
        if (!inserted && this.devices[i].id > d.id) {
          restored.push(d);
          inserted = true;
        }
        restored.push(this.devices[i]);
      }
      if (!inserted) restored.push(d);
      this.devices = restored;
      const raw = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: friendlyErrorMessage(raw) });
    } finally {
      this.isDeleting = false;
    }
  }

  getDeviceIcon(d: DeviceVO): Resource {
    const v = deviceTypeVisual(d.typeId, d.typeName);
    return d.status === 'on' ? v.iconOn : v.iconOff;
  }

  getDeviceColor(d: DeviceVO): string {
    return deviceTypeVisual(d.typeId, d.typeName).bg;
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        this.SearchBarBuilder()
        this.CategoryTabsBuilder()
        this.DeviceListBuilder()
      }
      .width('100%').height('100%').backgroundColor(this.t().bg)
    }
    .width('100%').height('100%')
  }

  @Builder
  SearchBarBuilder() {
    Stack({ alignContent: Alignment.Center }) {
      Row().width('100%').height('100%')
        .linearGradient({
          direction: GradientDirection.Bottom,
          colors: [[this.t().wood, 0.0], [this.t().woodDeep, 1.0]]
        })
      Row().width(40).height(1.5).backgroundColor(this.t().gold).borderRadius(1)
        .position({ x: 0, y: 0 }).markAnchor({ x: '50%', y: 0 })
      Row() {
        Row() {
          Text('🔍').fontSize(16).margin({ left: 14 }).opacity(0.7)
          TextInput({ text: this.searchText, placeholder: '搜索设备名称/房间' })
            .height(40).fontSize(14).fontColor('#FFFFFF')
            .backgroundColor(Color.Transparent)
            .placeholderColor('rgba(255,255,255,0.6)')
            .layoutWeight(1).padding({ left: 8, right: 8 })
            .onChange((v: string) => { this.searchText = v; })
          if (this.searchText !== '') {
            Text('✕').fontSize(14).fontColor('#FFFFFF').opacity(0.7)
              .margin({ right: 12 })
              .onClick(() => { this.searchText = ''; })
          }
        }
        .height(40)
        .backgroundColor('rgba(255,255,255,0.18)')
        .borderRadius(20).layoutWeight(1)
        .border({ width: 0.5, color: 'rgba(255,255,255,0.25)' })

        Text('＋').fontSize(26).fontColor('#FFFFFF').margin({ left: 12 })
          // 2026-07-18: 点击 + 弹出二选一弹窗(手动添加 / 网关检索),取代原来的直接跳转
          .onClick(() => {
            promptAction.showDialog({
              title: '添加设备',
              message: '选择添加方式',
              buttons: [
                { text: '取消', color: this.t().textSec },
                { text: '手动添加', color: this.t().wood },
                { text: '网关检索', color: this.t().wood }
              ]
            }).then((r) => {
              if (r.index === 1) {
                // 手动添加 → 原有 AddDevicePage
                router.pushUrl({ url: 'pages/AddDevicePage' });
              } else if (r.index === 2) {
                // 网关检索 → 新建 GatewayScanDevicePage
                router.pushUrl({ url: 'pages/GatewayScanDevicePage' });
              }
            });
          })
      }
      .width('100%').padding({ left: 20, right: 20 })
      .alignItems(VerticalAlign.Center)
    }
    .width('100%').height(72)
  }

  /** 分类 key -> 分类图标资源(全部使用 *_1 变体,与设计 token 保持一致) */
  private getCategoryIcon(key: string): Resource {
    switch (key) {
      case 'all':       return $r('app.media.icon_all1');
      case 'light':     return $r('app.media.icon_light1');
      case 'curtain':   return $r('app.media.icon_curtain1');
      case 'ac':        return $r('app.media.icon_AC1');
      case 'socket':    return $r('app.media.icon_socket1');
      case 'sensor':    return $r('app.media.icon_sensing1');
      case 'security':  return $r('app.media.icon_Safety1');
      case 'tv':        return $r('app.media.icon_television1');
      case 'fan':       return $r('app.media.icon_fan1');
      default:          return $r('app.media.icon_all1');
    }
  }

  @Builder
  CategoryTabsBuilder() {
    Row() {
      Scroll() {
        Row() {
          this.Chip('all', '全部')
          this.Chip('light', '灯光')
          this.Chip('curtain', '窗帘')
          this.Chip('ac', '空调')
          this.Chip('socket', '插座')
          this.Chip('sensor', '传感')
          this.Chip('security', '安防')
          this.Chip('tv', '电视')
          this.Chip('fan', '风扇')
        }
        .padding({ left: 20, right: 20 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .layoutWeight(1)

      Row() {
        Column().width(2).height(10).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 6 })
        Text(`${this.getFilteredDevices().length}`)
          .fontSize(12).fontColor(this.t().textPri).fontWeight(FontWeight.Medium)
        Text(' 台').fontSize(11).fontColor(this.t().textSec)
      }
      .margin({ right: 20 })
    }
    .width('100%').padding({ top: 14, bottom: 12 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  Chip(key: string, label: string) {
    Row() {
      // 分类图标:全部使用 *_1 变体(LIGHT→icon_light1 / CURTAIN→icon_curtain1 …)
      Image(this.getCategoryIcon(key))
        .width(18).height(18)
        .fillColor(this.activeCategory === key ? '#FFFFFF' : this.t().textSec)
      Text(label).fontSize(13)
        .fontColor(this.activeCategory === key ? '#FFFFFF' : this.t().textSec)
        .fontWeight(this.activeCategory === key ? FontWeight.Medium : FontWeight.Normal)
        .letterSpacing(0.5).margin({ left: 5 })
    }
    .height(34).padding({ left: 14, right: 14 })
    .borderRadius(20)
    .backgroundColor(this.activeCategory === key ? this.t().wood : this.t().cardDark)
    .margin({ right: 8 })
    .onClick(() => { this.activeCategory = key; })
  }

  @Builder
  DeviceListBuilder() {
    if (this.isLoading) {
      Column() {
        LoadingProgress().width(40).height(40).color(this.t().wood)
        Text('加载设备中…').fontSize(13).fontColor(this.t().textSec).margin({ top: 12 })
      }
      .width('100%').layoutWeight(1)
      .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    } else {
      this.DeviceListContentBuilder()
    }
  }

  @Builder
  DeviceListContentBuilder() {
    if (this.getFilteredDevices().length === 0) {
      Column() {
        Text(this.searchText !== '' ? '🔍' : '📭').fontSize(48).opacity(0.5)
        Text(this.searchText !== '' ? '未找到匹配设备' : '暂无设备')
          .fontSize(14).fontColor(this.t().textSec).margin({ top: 12 })
        if (this.searchText === '' && this.rooms.length > 0) {
          Text('点击右上角 + 添加设备').fontSize(12).fontColor(this.t().wood).margin({ top: 6 })
        }
        if (this.rooms.length === 0) {
          Text('请先创建房间').fontSize(12).fontColor(this.t().wood).margin({ top: 6 })
        }
      }
      .width('100%').layoutWeight(1)
      .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    } else {
      this.DeviceGridBuilder()
    }
  }

  @Builder
  DeviceGridBuilder() {
    Grid() {
      ForEach(this.getFilteredDevices(), (d: DeviceVO) => {
        GridItem() { this.DeviceCardBuilder(d) }
      }, (d: DeviceVO) => `d_${d.id}`)
    }
    .margin({top:20})
    .columnsTemplate('1fr 1fr')
    .columnsGap(12).rowsGap(12)
    .padding({ left: 16, right: 16, bottom: 24 })
    .layoutWeight(1).width('100%')
    .scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  DeviceCardBuilder(d: DeviceVO) {
    Column() {
      Row() {
        Stack({ alignContent: Alignment.Center }) {
          Circle().width(40).height(40).fill(deviceTypeVisual(d.typeId, d.typeName).bg)
          Image(this.getDeviceIcon(d))
            .width(24).height(24).fillColor(this.t().textPri)
        }
        Blank()
        Toggle({ type: ToggleType.Switch, isOn: d.status === 'on' })
          .selectedColor(this.t().forest)
          .width(38).height(22)
          .enabled(d.status === 'on' || d.status === 'off')
          .onChange(() => { this.toggleDevice(d); })
      }
      .width('100%')

      Text(d.name).fontSize(14).fontWeight(FontWeight.Medium)
        .fontColor(this.t().textPri)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: 10 })
        .width('100%')
      Row() {
        Text(d.roomName).fontSize(11).fontColor(this.t().textSec)
        Text(d.status === 'on' ? ' · 已开启' : d.status === 'off' ? ' · 已关闭' : ' · ' + (d.status || '未知'))
          .fontSize(11).fontColor(d.status === 'on' ? this.t().forest : this.t().textSec)
      }
      .width('100%').margin({ top: 3 })
    }
    .width('100%').padding({ left: 14, right: 14, top: 14, bottom: 14 })
    .borderRadius(16).backgroundColor(this.t().cardWhite)
    .shadow({ radius: 12, color: this.t().shadowLight, offsetX: 0, offsetY: 2 })
    .alignItems(HorizontalAlign.Start)
    .onClick(() => {
      const p = new DeviceDetailNavParams(d.id, d.name, d.typeName, d.typeId);
      router.pushUrl({
        url: 'pages/DeviceControlPage',
        params: p
      });
    })
    // 长按弹出操作菜单(进入控制 / 删除)
    .gesture(
      LongPressGesture({ repeat: false, duration: 500 })
        .onAction(() => {
          this.onCardLongPress(d);
        })
    )
  }
}
