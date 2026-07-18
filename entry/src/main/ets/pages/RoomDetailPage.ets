// pages/RoomDetailPage.ets
// 房间详情(集成后端:房间设备列表 + 环境数据 + 控制)
// 2026-07-07: 删除设备后 emitDeviceChanged,通知其他设备列表页自动刷新
import { router, promptAction } from '@kit.ArkUI';
import { RoomApi } from '../api/RoomApi';
import { DeviceApi } from '../api/DeviceApi';
import { DeviceTypeApi } from '../api/DeviceTypeApi';
import { deviceTypeVisual, deviceTypeLabel, getThemeTokens, ThemeTokens } from '../common/DesignTokens';
import { DeviceVO, DeviceTypeVO, EnvironmentDataVO } from '../api/ApiTypes';
import { RoomAddDeviceNavParams, EditDeviceNavParams, DeviceControlNavParams } from '../common/NavParams';
import { friendlyErrorMessage } from '../common/NetState';
import { emitDeviceChanged } from '../common/DeviceEvents';
import { emitRoomChanged } from '../common/RoomEvents';

interface RoomDetailParams {
  roomId?: number;
  roomName?: string;
  type?: string;  // 2026-07-18: 从 HomePage / RoomManagePage 传入的当前房间类型,支持编辑后回写
}

// 2026-07-18: 房间类型选项(SVG 资源),与 RoomManagePage / HomePage / AddRoomPage 共用同一份映射
interface RoomTypeOption {
  key: string;
  label: string;
  iconRes: Resource;
  group: string;
}

interface RoomTypeGroup {
  key: string;
  label: string;
  types: RoomTypeOption[];
}

interface EnvState {
  temperature: number;
  humidity: number;
  light: number;
}

@Entry
@Component
struct RoomDetailPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State roomId: number = 0;
  @State roomName: string = '房间';
  @State devices: DeviceVO[] = [];
  @State env: EnvState = { temperature: 0, humidity: 0, light: 0 };
  @State isLoading: boolean = true;
  // 2026-07-18: 当前房间类型(从路由参数读入,被 HomePage / RoomManagePage 传入)
  @State roomType: string = '';
  // 编辑模式
  @State showEditDialog: boolean = false;
  @State editName: string = '';
  @State editFocus: boolean = false;
  @State editType: string = 'living_room';
  @State isSaving: boolean = false;
  // 类型映射
  private typeMap: Map<string, string> = new Map();
  private roomApi = new RoomApi();
  private deviceApi = new DeviceApi();
  private deviceTypeApi = new DeviceTypeApi();

  // 2026-07-18: 房间类型选项(SVG 资源),与 RoomManagePage / HomePage / AddRoomPage 共用同一份映射
  private readonly roomTypes: RoomTypeOption[] = [
    { key: 'living_room', label: '客厅',   iconRes: $r('app.media.icon_livingroom'), group: '起居' },
    { key: 'dining_room', label: '餐厅',   iconRes: $r('app.media.icon_Restaurant'), group: '起居' },
    { key: 'study',       label: '书房',   iconRes: $r('app.media.icon_study'),       group: '起居' },
    { key: 'bedroom',     label: '卧室',   iconRes: $r('app.media.icon_bedroom'),     group: '私域' },
    { key: 'bathroom',    label: '浴室',   iconRes: $r('app.media.icon_bathroom'),    group: '私域' },
    { key: 'kitchen',     label: '厨房',   iconRes: $r('app.media.icon_Kitchen'),     group: '功能' },
    { key: 'balcony',     label: '阳台',   iconRes: $r('app.media.icon_balcony'),     group: '功能' },
    { key: 'corridor',    label: '走廊',   iconRes: $r('app.media.icon_corridor'),    group: '功能' },
    { key: 'custom',      label: '自定义', iconRes: $r('app.media.icon_Customize'),   group: '其他' }
  ];

  // 类型分组(用于分组渲染),在 aboutToAppear 中填充一次
  private readonly typeGroups: RoomTypeGroup[] = [
    { key: '起居', label: '起居', types: [] },
    { key: '私域', label: '私域', types: [] },
    { key: '功能', label: '功能', types: [] },
    { key: '其他', label: '其他', types: [] }
  ];

  aboutToAppear() {
    // 2026-07-18: 构造房间类型分组(只构造一次)
    for (let i = 0; i < this.typeGroups.length; i++) {
      const g = this.typeGroups[i];
      g.types = this.roomTypes.filter(t => t.group === g.key);
    }
    const params = router.getParams() as RoomDetailParams | undefined;
    if (params) {
      this.roomId = Number(params.roomId) || 0;
      this.roomName = String(params.roomName ?? '房间');
      // 2026-07-18: 从路由参数读取当前房间类型,支持编辑后回写
      this.roomType = String(params.type ?? '');
    }
    this.loadAll();
  }

  /** 每次页面回到前台时刷新(子页面修改后实时同步) */
  onPageShow(): void {
    if (this.roomId > 0) {
      this.loadAll();
    }
  }

  private async loadAll() {
    this.isLoading = true;
    try {
      // 设备类型映射
      try {
        const types = await this.deviceTypeApi.list();
        for (let i = 0; i < types.length; i++) {
          this.typeMap.set(types[i].name, types[i].code);
        }
      } catch (e) { /* 忽略 */ }

      // 设备列表
      if (this.roomId > 0) {
        const devs = await this.deviceApi.listByRoom(this.roomId).catch(() => [] as DeviceVO[]);
        const env = await this.deviceApi.getEnvironment(this.roomId).catch(() => null);
        this.devices = devs;
        if (env) {
          const e: EnvironmentDataVO = env;
          this.env = { temperature: e.temperature, humidity: e.humidity, light: e.light };
        }
      }
    } catch (err) {
      console.error('RoomDetailPage: 加载失败 - ' + JSON.stringify(err));
    } finally {
      this.isLoading = false;
    }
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

  private async deleteDevice(d: DeviceVO) {
    promptAction.showDialog({
      title: '删除设备',
      message: '确定要删除「' + d.name + '」吗?\n删除后将无法恢复,关联的场景配置也会失效。',
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '删除', color: this.t().danger }
      ]
    }).then(async (r) => {
      if (r.index === 1) {
        // 乐观更新:先从本地列表移除
        const arr: DeviceVO[] = [];
        for (let i = 0; i < this.devices.length; i++) {
          if (this.devices[i].id !== d.id) arr.push(this.devices[i]);
        }
        this.devices = arr;
        try {
          await this.deviceApi.remove(d.id);
          promptAction.showToast({ message: '已删除' });
          // 通知其他设备列表页刷新
          emitDeviceChanged();
        } catch (err) {
          // 失败回滚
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
        }
      }
    });
  }

  private openEditDialog() {
    this.editName = this.roomName;
    // 2026-07-18: 编辑对话框也携带当前类型,默认回退 living_room
    this.editType = this.roomType || 'living_room';
    this.showEditDialog = true;
  }

  /** 2026-07-18: 编辑类型选择 */
  private selectType(key: string) {
    this.editType = key;
    // 选择后若名称为空,自动填入类型默认名
    if (!this.editName.trim()) {
      const t = this.roomTypes.find(x => x.key === key);
      if (t) this.editName = t.label;
    }
  }

  /** 当前 type 对应的 SVG 资源(找不到走自定义) */
  private getRoomIconRes(type: string): Resource {
    const t = this.roomTypes.find(x => x.key === type);
    return t ? t.iconRes : $r('app.media.icon_Customize');
  }

  /** 当前 type 对应的中文标签 */
  private getRoomTypeLabel(type: string): string {
    const t = this.roomTypes.find(x => x.key === type);
    return t ? t.label : '自定义';
  }

  // 2026-07-18: 保存方法同时写入 name + type,通知主页刷新图标
  private async saveRoom() {
    const name = this.editName.trim();
    if (!name) {
      promptAction.showToast({ message: '名称不能为空' });
      return;
    }
    this.isSaving = true;
    try {
      await this.roomApi.update(this.roomId, { name, type: this.editType });
      // 实时更新本地状态
      this.roomName = name;
      this.roomType = this.editType;
      this.showEditDialog = false;
      // 重新从后端拉取最新数据,确保一致性
      await this.loadAll();
      promptAction.showToast({ message: '已保存' });
      // 2026-07-18: 通知 HomePage / RoomManagePage 等订阅者刷新主页图标
      emitRoomChanged();
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
    } finally {
      this.isSaving = false;
    }
  }

  private async deleteRoom() {
    promptAction.showDialog({
      title: '删除房间',
      message: '删除房间会同时移除该房间下的所有设备,确定继续吗?',
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '删除', color: this.t().danger }
      ]
    }).then(async (r) => {
      if (r.index === 1) {
        try {
          await this.roomApi.remove(this.roomId);
          promptAction.showToast({ message: '已删除' });
          router.back();
        } catch (err) {
          const msg = err instanceof Error ? err.message : String(err);
          promptAction.showToast({ message: msg });
        }
      }
    });
  }

  build() {
    Column() {
      this.TitleBarBuilder()
      if (this.isLoading) {
        Column() {
          LoadingProgress().width(40).height(40).color(this.t().wood)
          Text('加载中…').fontSize(13).fontColor(this.t().textSec).margin({ top: 12 })
        }
        .width('100%').layoutWeight(1)
        .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
      } else {
        Scroll() {
          Column() {
            this.EnvCardBuilder()
            this.DeviceSectionBuilder()
            this.RoomActionsBuilder()
          }
          .width('100%').padding({ top: 16, bottom: 32 })
        }
        .layoutWeight(1).scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
      }
      if (this.showEditDialog) this.EditDialogBuilder()
    }
    .width('100%').height('100%').backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('‹').fontSize(28).fontColor(this.t().textPri).padding({ right: 8 })
        .onClick(() => { router.back(); })
      Text(this.roomName).fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        .layoutWeight(1)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      Text('编辑').fontSize(14).fontColor(this.t().wood).padding({ left: 8 })
        .onClick(() => { this.openEditDialog(); })
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  // 2026-07-18: emoji → SVG
  //   温度:icon_temperature(温度计, 暖橙)
  //   湿度:icon_humidity(水滴, 蓝)
  //   光照:icon_environment(环境, 绿叶 —— 项目里没有 sun 图标, 用最接近环境语义的资源)
  @Builder
  EnvCardBuilder() {
    Row() {
      this.EnvItem($r('app.media.icon_temperature'), this.formatTemp(this.env.temperature), '温度', '#F2A979')
      this.EnvDivider()
      this.EnvItem($r('app.media.icon_humidity'), this.formatPercent(this.env.humidity), '湿度', '#1296db')
      this.EnvDivider()
      this.EnvItem($r('app.media.icon_environment'), this.formatLight(this.env.light), '光照', '#06a611')
    }
    .width('92%').height(110)
    .borderRadius(20)
    .backgroundColor(this.t().cardWhite)
    .padding({ left: 8, right: 8 })
    .margin({ left: 16, right: 16 })
    .shadow({ radius: 16, color: this.t().shadowLight, offsetX: 0, offsetY: 4 })
  }

  /** 安全格式化温度:null/undefined → "--" */
  private formatTemp(v: number | null | undefined): string {
    if (v === null || v === undefined || isNaN(v as number)) return '--°';
    return (v as number).toFixed(1) + '°';
  }

  /** 安全格式化百分比 */
  private formatPercent(v: number | null | undefined): string {
    if (v === null || v === undefined || isNaN(v as number)) return '--%';
    return (v as number).toFixed(0) + '%';
  }

  /** 安全格式化光照 */
  private formatLight(v: number | null | undefined): string {
    if (v === null || v === undefined || isNaN(v as number)) return '--';
    return v.toString();
  }

  // 2026-07-18: emoji → SVG,fillColor 用 SVG 自带色相而非主题主色,
  //   让温度橙/湿度蓝/光照绿在视觉上一眼可分辨
  @Builder
  EnvItem(iconRes: Resource, value: string, label: string, fillColor: string) {
    Column() {
      Image(iconRes)
        .width(26).height(26)
        .fillColor(fillColor)
        .objectFit(ImageFit.Contain)
      Text(value).fontSize(20).fontWeight(FontWeight.Bold)
        .fontColor(this.t().textPri).margin({ top: 6 })
      Text(label).fontSize(11).fontColor(this.t().textSec).margin({ top: 2 })
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  EnvDivider() {
    Column().width(1).height(40).backgroundColor(this.t().border)
  }

  @Builder
  DeviceSectionBuilder() {
    Column() {
      Row() {
        Column().width(14).height(2).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        Text(`设备列表(${this.devices.length})`)
          .fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.t().textPri).letterSpacing(1)
        Blank()
        Text('+ 添加 ').fontSize(13).fontColor(this.t().wood)
          .onClick(() => {
            const p = new RoomAddDeviceNavParams(this.roomId, this.roomName);
            router.pushUrl({
              url: 'pages/AddDevicePage',
              params: p
            });
          })
      }
      .width('100%').padding({ left: 20, right: 20, top: 24, bottom: 12 })

      if (this.devices.length === 0) {
        Column() {
          Text('📱').fontSize(40).opacity(0.5)
          Text('暂无设备').fontSize(13).fontColor(this.t().textSec).margin({ top: 8 })
          Text('点击右上角添加').fontSize(12).fontColor(this.t().wood).margin({ top: 4 })
        }
        .width('100%').padding(40)
        .alignItems(HorizontalAlign.Center)
      } else {
        ForEach(this.devices, (d: DeviceVO, idx: number) => {
          this.DeviceCardBuilder(d, idx === this.devices.length - 1)
        }, (d: DeviceVO) => `dev_${d.id}`)
      }
    }
    .width('92%').borderRadius(16)
    .backgroundColor(this.t().cardWhite)
    .margin({ left: 16, right: 16, top: 12 })
  }

  @Builder
  DeviceCardBuilder(d: DeviceVO, isLast: boolean) {
    Row() {
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(44).height(44).fill(deviceTypeVisual(d.typeId, d.typeName).bg)
        Image(d.status === 'on' ? deviceTypeVisual(d.typeId, d.typeName).iconOn : deviceTypeVisual(d.typeId, d.typeName).iconOff)
          .width(26).height(26).fillColor(this.t().textPri)
      }
      Column() {
        Text(d.name).fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Row() {
          Text(d.typeName || '设备').fontSize(11).fontColor(this.t().textSec)
          if (d.deviceCode) {
            Text(' · ' + d.deviceCode).fontSize(11).fontColor(this.t().textTert)
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }.margin({ top: 3 })
      }
      .alignItems(HorizontalAlign.Start).margin({ left: 12 }).layoutWeight(1)

      if (d.status === 'on' || d.status === 'off') {
        Toggle({ type: ToggleType.Switch, isOn: d.status === 'on' })
          .selectedColor(this.t().forest)
          .width(42).height(24)
          .onChange(() => { this.toggleDevice(d); })
      } else {
        Text(d.status || '未知').fontSize(11).fontColor(this.t().textSec)
      }

      Text('···').fontSize(20).fontColor(this.t().textSec)
        .padding({ left: 12 })
        .onClick(() => {
          promptAction.showDialog({
            title: d.name,
            message: '设备操作',
            buttons: [
              { text: '取消', color: this.t().textSec },
              { text: '控制', color: this.t().success },
              { text: '编辑', color: this.t().wood },
              { text: '删除', color: this.t().danger }
            ]
          }).then((r) => {
            if (r.index === 1) {
              // 跳转到 DeviceControlPage
              const cp = new DeviceControlNavParams(d.id, d.name, d.typeName, d.typeId);
              router.pushUrl({ url: 'pages/DeviceControlPage', params: cp });
            } else if (r.index === 2) {
              const p = new EditDeviceNavParams(true, d.id, d.name, d.typeId, d.status, d.roomId, d.roomName, d.gatewayId);
              router.pushUrl({
                url: 'pages/AddDevicePage',
                params: p
              });
            } else if (r.index === 3) {
              this.deleteDevice(d);
            }
          });
        })
        .onClick(() => {
          // 点击设备行直接进入控制面板
          const cp = new DeviceControlNavParams(d.id, d.name, d.typeName, d.typeId);
          router.pushUrl({ url: 'pages/DeviceControlPage', params: cp });
        })
    }
    .width('100%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .onClick(() => {
      // 整行也可点击进入控制
      const cp = new DeviceControlNavParams(d.id, d.name, d.typeName, d.typeId);
      router.pushUrl({ url: 'pages/DeviceControlPage', params: cp });
    })
    if (!isLast) {
      Row().width('100%').height(0.5).backgroundColor(this.t().border).margin({ left: 70, right: 16 })
    }
  }

  @Builder
  RoomActionsBuilder() {
    Button('删除该房间')
      .width('90%').height(46)
      .fontSize(14).fontColor(this.t().danger)
      .backgroundColor(this.t().cardWhite)
      .border({ width: 1, color: this.t().dangerSoft })
      .borderRadius(23)
      .margin({ top: 16 })
      .onClick(() => { this.deleteRoom(); })
  }

  // 2026-07-18: 编辑房间对话框,新增「房间类型」选择,编辑后主页图标随类型更新
  @Builder
  EditDialogBuilder() {
    Stack({ alignContent: Alignment.Center }) {
      Column().width('100%').height('100%')
        .backgroundColor('rgba(0,0,0,0.45)')
        .onClick(() => { this.showEditDialog = false; })
      Column() {
        // ===== 标题栏 =====
        Row() {
          Text('编辑房间').fontSize(17).fontWeight(FontWeight.Bold)
            .fontColor(this.t().textPri).layoutWeight(1)
          Text('✕').fontSize(20).fontColor(this.t().textSec).padding({ left: 8 })
            .onClick(() => { this.showEditDialog = false; })
        }
        .width('100%').padding({ left: 20, right: 16, top: 18, bottom: 8 })

        // ===== 房间预览卡片(显示当前选中的类型)=====
        Row() {
          Stack({ alignContent: Alignment.Center }) {
            Circle().width(56).height(56).fill(this.t().woodLight)
            Image(this.getRoomIconRes(this.editType))
              .width(34).height(34)
              .fillColor('#A65C2C')
              .objectFit(ImageFit.Contain)
          }
          Column() {
            Text(this.editName.trim() || '未命名房间')
              .fontSize(16).fontWeight(FontWeight.Medium)
              .fontColor(this.editName.trim() ? this.t().textPri : this.t().textTert)
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(this.getRoomTypeLabel(this.editType))
              .fontSize(12).fontColor(this.t().textSec).margin({ top: 4 })
          }
          .alignItems(HorizontalAlign.Start).margin({ left: 14 }).layoutWeight(1)
        }
        .width('92%').padding({ left: 14, right: 14, top: 12, bottom: 12 })
        .borderRadius(14).backgroundColor(this.t().inputBg)
        .margin({ left: 20, right: 20, top: 4, bottom: 12 })

        // ===== 房间名称输入 =====
        Row() {
          TextInput({ text: this.editName, placeholder: '请输入房间名' })
            .fontSize(15).fontColor(this.t().textPri)
            .layoutWeight(1).height(44)
            .backgroundColor(this.t().inputBg).borderRadius(8)
            .padding({ left: 12, right: 12 })
            .border({ width: this.editFocus ? 1 : 0, color: this.t().gold })
            .onChange((v: string) => { this.editName = v; })
            .onFocus(() => { this.editFocus = true; })
            .onBlur(() => { this.editFocus = false; })
        }
        .width('100%').padding({ left: 20, right: 20 })

        // ===== 房间类型选择(分组渲染)=====
        Column() {
          Text('房间类型').fontSize(13).fontColor(this.t().textSec)
            .width('100%').padding({ left: 20, top: 16, bottom: 8 })

          List() {
            ForEach(this.typeGroups, (g: RoomTypeGroup) => {
              ListItem() {
                Column() {
                  // 分组标题
                  Row() {
                    Text(g.label).fontSize(12).fontColor(this.t().textTert).letterSpacing(1)
                    Column().layoutWeight(1).height(0.5).backgroundColor(this.t().border)
                      .margin({ left: 8 })
                  }
                  .width('100%').padding({ top: 4, bottom: 8 })

                  // 类型网格(图标 + 文字)
                  Grid() {
                    ForEach(g.types, (t: RoomTypeOption) => {
                      GridItem() {
                        Column() {
                          Image(t.iconRes)
                            .width(26).height(26)
                            .fillColor(this.editType === t.key ? '#a67c52' : '#8c7f70')
                            .objectFit(ImageFit.Contain)
                          Text(t.label).fontSize(11)
                            .fontColor(this.editType === t.key ? this.t().wood : this.t().textSec)
                            .margin({ top: 4 })
                        }
                        .width('100%').height(64)
                        .borderRadius(12)
                        .backgroundColor(this.editType === t.key ? this.t().cardWhite : this.t().inputBg)
                        .border({
                          width: this.editType === t.key ? 1.5 : 0,
                          color: this.t().gold
                        })
                        .justifyContent(FlexAlign.Center)
                        .alignItems(HorizontalAlign.Center)
                        .onClick(() => { this.selectType(t.key); })
                      }
                    }, (t: RoomTypeOption) => t.key)
                  }
                  .columnsTemplate('1fr 1fr 1fr 1fr 1fr')
                  .columnsGap(8).rowsGap(8)
                }
                .width('100%')
              }
            }, (g: RoomTypeGroup) => g.key)
          }
          .width('100%')
          .padding({ left: 20, right: 20 })
          .scrollBar(BarState.Off)
          .height(340) // 限制弹窗内类型区高度,避免过高
        }
        .width('100%')

        // ===== 底部按钮 =====
        Row() {
          Button('取消')
            .height(44).layoutWeight(1)
            .fontSize(15).fontColor(this.t().textSec)
            .backgroundColor(this.t().inputBg).borderRadius(22)
            .onClick(() => { this.showEditDialog = false; })
          Button(this.isSaving ? '保存中…' : '保存')
            .height(44).layoutWeight(1)
            .fontSize(15).fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .backgroundColor(this.isSaving ? this.t().woodSoft : this.t().wood)
            .borderRadius(22)
            .margin({ left: 12 })
            .enabled(!this.isSaving)
            .onClick(() => { this.saveRoom(); })
        }
        .width('100%').padding({ left: 20, right: 20, top: 18, bottom: 20 })
      }
      .width('90%').borderRadius(20).backgroundColor(this.t().cardWhite)
      .shadow({ radius: 24, color: 'rgba(0,0,0,0.18)', offsetX: 0, offsetY: 8 })
    }
    .width('100%').height('100%').position({ x: 0, y: 0 })
  }
}
