// pages/AddDevicePage.ets
// 添加/编辑设备
// 2026-07-07: 按后端 POST /devices 文档改造 —
//   - gatewayId 改为必填(后端要求,前端去掉「无」选项并强制校验)
//   - 状态可选值扩展为 on/off/warm/cold/auto/sleep,并按设备类型动态显示
//   - 新增实时预览卡片、名称字符计数、网关为空时的引导提示
//   - 编辑模式从路由参数中带入原 gatewayId,避免丢字段
// 2026-07-07: 新增「所属房间」选择 —
//   - 在 Type 与 Gateway 之间加入房间选择 section
//   - 从 RoomApi 拉取家庭房间列表作为可选值
//   - 当无房间时引导用户去「房间管理」先建房间
//   - 编辑模式从 EditDeviceNavParams 中带入原 roomId/roomName
import { router, promptAction } from '@kit.ArkUI';
import { DeviceApi, DeviceDTO } from '../api/DeviceApi';
import { DeviceTypeApi } from '../api/DeviceTypeApi';
import { GatewayApi } from '../api/GatewayApi';
import { RoomApi } from '../api/RoomApi';
import { UserApi, HomeItem } from '../api/UserApi';
import { deviceTypeVisual, getThemeTokens, ThemeTokens } from '../common/DesignTokens';
import { DeviceTypeVO, GatewayVO, RoomVO } from '../api/ApiTypes';
import { friendlyErrorMessage } from '../common/NetState';
import { emitDeviceChanged } from '../common/DeviceEvents';

interface AddDeviceParams {
  roomId?: number;
  roomName?: string;
  editMode?: boolean;
  deviceId?: number;
  deviceName?: string;
  deviceTypeId?: number;
  deviceStatus?: string;
  gatewayId?: number;
}

/** 设备可选状态值(对应后端 status) */
type DeviceStatus = 'on' | 'off' | 'warm' | 'cold' | 'auto' | 'sleep';

interface StatusOption {
  value: DeviceStatus;
  label: string;
}

const NAME_MAX_LEN: number = 30; // 设备名称最大字符数

@Entry
@Component
struct AddDevicePage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State roomId: number = 0;
  @State roomName: string = '';
  @State homeId: number = 0;
  @State name: string = '';
  @State nameFocus: boolean = false;
  @State selectedTypeId: number = 0;
  @State selectedTypeCode: string = ''; // 用于决定状态选项 + 图标
  @State selectedGatewayId: number = 0; // 0 表示未选(后端要求必填)
  @State status: DeviceStatus = 'off';
  @State isEdit: boolean = false;
  @State deviceId: number = 0;
  @State isSubmitting: boolean = false;
  @State errorMsg: string = '';
  // 数据加载状态
  @State isLoadingTypes: boolean = true;
  @State isLoadingGateways: boolean = true;
  @State isLoadingRooms: boolean = true;
  // 资源
  @State deviceTypes: DeviceTypeVO[] = [];
  @State gateways: GatewayVO[] = [];
  @State rooms: RoomVO[] = [];

  private deviceApi = new DeviceApi();
  private deviceTypeApi = new DeviceTypeApi();
  private gatewayApi = new GatewayApi();
  private roomApi = new RoomApi();
  private userApi = new UserApi();

  aboutToAppear() {
    const params = router.getParams() as AddDeviceParams | undefined;
    if (params) {
      this.roomId = Number(params.roomId) || 0;
      this.roomName = String(params.roomName ?? '');
      this.isEdit = !!params.editMode;
      this.deviceId = Number(params.deviceId) || 0;
      this.name = String(params.deviceName ?? '');
      this.selectedTypeId = Number(params.deviceTypeId) || 0;
      this.status = this.normalizeStatus(String(params.deviceStatus ?? 'off'));
      this.selectedGatewayId = Number(params.gatewayId) || 0;
    }
    this.loadAll();
  }

  /** 兜底:把任意字符串归一化到允许的状态值 */
  private normalizeStatus(s: string): DeviceStatus {
    const v = s.toLowerCase();
    if (v === 'on' || v === 'off' || v === 'warm' || v === 'cold' || v === 'auto' || v === 'sleep') {
      return v;
    }
    return 'off';
  }

  private async loadAll() {
    this.isLoadingTypes = true;
    this.isLoadingGateways = true;
    this.isLoadingRooms = true;
    try {
      // 1. 并行加载:设备类型 + 家庭信息
      const typesPromise = this.deviceTypeApi.list()
        .then((list) => {
          this.deviceTypes = list;
          // 编辑模式时,把 typeCode 同步上
          if (this.selectedTypeId > 0) {
            const t = list.find(x => x.id === this.selectedTypeId);
            if (t) this.selectedTypeCode = t.code || '';
          }
          // 非编辑时,默认选中第一项
          if (!this.isEdit && this.selectedTypeId === 0 && list.length > 0) {
            this.selectedTypeId = list[0].id;
            this.selectedTypeCode = list[0].code || '';
          }
        })
        .catch((err: Error) => {
          console.error(`AddDevicePage: 加载设备类型失败 - ${JSON.stringify(err)}`);
          this.deviceTypes = [];
        })
        .finally(() => { this.isLoadingTypes = false; });

      const homesPromise = this.userApi.getMyHomes()
        .then(async (homes) => {
          const home = homes[0];
          if (home) {
            this.homeId = home.id;
            // 并行拉取网关 + 房间
            const gatewaysP = this.gatewayApi.list(home.id).catch(() => [] as GatewayVO[]);
            const roomsP = this.roomApi.list(home.id).catch(() => [] as RoomVO[]);
            const results = await Promise.all([gatewaysP, roomsP]);
            this.gateways = results[0];
            this.rooms = results[1];
            // 若传入的 roomId 不在列表里(房间被删),清空让用户重选
            if (this.roomId > 0) {
              const exists = this.rooms.find(r => r.id === this.roomId);
              if (!exists) {
                this.roomId = 0;
                this.roomName = '';
              }
            }
            // 若 rooms 列表里恰好只有一项且尚未选择,默认选中
            if (this.roomId === 0 && this.rooms.length === 1) {
              this.roomId = this.rooms[0].id;
              this.roomName = this.rooms[0].name;
            }
          }
        })
        .catch(() => {
          this.gateways = [];
          this.rooms = [];
        })
        .finally(() => {
          this.isLoadingGateways = false;
          this.isLoadingRooms = false;
        });

      await Promise.all([typesPromise, homesPromise]);
    } catch (err) {
      console.error(`AddDevicePage: 加载失败 - ${JSON.stringify(err)}`);
    }
  }

  /** 根据设备类型 code 返回该类型可用的状态选项 */
  private getStatusOptions(): StatusOption[] {
    const code = (this.selectedTypeCode || '').toUpperCase();
    if (code === 'AC' || code === 'AIRCONDITIONER') {
      // 空调:on/off/warm/cold/auto
      return [
        { value: 'off', label: '关闭' },
        { value: 'on', label: '开启' },
        { value: 'cold', label: '制冷' },
        { value: 'warm', label: '制热' },
        { value: 'auto', label: '自动' }
      ];
    }
    // 其它通用设备:on/off
    return [
      { value: 'off', label: '关闭' },
      { value: 'on', label: '开启' }
    ];
  }

  private selectType(t: DeviceTypeVO) {
    this.selectedTypeId = t.id;
    this.selectedTypeCode = t.code || '';
    // 若当前选中的 status 不在新类型允许的选项中,重置为 off
    const opts = this.getStatusOptions();
    const exists = opts.some(o => o.value === this.status);
    if (!exists) {
      this.status = 'off';
    }
  }

  // 2026-07-18: 空态兜底 SVG —— 设备类型 / 网关 / 房间 列表为空时也走纯 SVG,不再用 emoji
  private getDeviceTypeFallbackIcon(): Resource {
    return $r('app.media.icon_all1');
  }
  private getGatewayFallbackIcon(): Resource {
    return $r('app.media.icon_all1');
  }
  private getRoomFallbackIcon(): Resource {
    return $r('app.media.icon_all1');
  }

  // 2026-07-18: SVG 选择策略 —— 不论是否选中,都用 icon_*_1 (fill="#bfbfbf" 灰底版)
  //   由 Image.fillColor 在渲染时统一覆盖为目标色:
  //     - 选中:#a67c52
  //     - 未选:#8c7f70
  //   这样双状态共用同一份资源,无叠色、无二次绘制、零资源浪费。
  //   ❌ 之前用 colorBlend 在 SVG 上不稳定,会导致 7 个图标全部不可见。
  //   ✅ fillColor 是 HarmonyOS 专为 SVG path fill 覆盖设计的 (API 7+)。
  private getTypeIcon(t: DeviceTypeVO, selected: boolean): Resource {
    const v = deviceTypeVisual(t.id, t.code);
    // 始终取 *_1(灰底版),实际颜色由外层 Image.fillColor 决定
    return v.iconOff;
  }

  /** 选中房间(同时同步 roomName) */
  private selectRoom(r: RoomVO) {
    this.roomId = r.id;
    this.roomName = r.name;
  }

  /** 当前房间名(优先从房间列表取最新值,避免与列表不同步) */
  private getCurrentRoomName(): string {
    if (this.roomId > 0 && this.rooms.length > 0) {
      const r = this.rooms.find(x => x.id === this.roomId);
      if (r) return r.name;
    }
    return this.roomName;
  }

  /** 校验表单 */
  private validate(): string {
    if (!this.name.trim()) return '请输入设备名称';
    if (this.name.trim().length > NAME_MAX_LEN) return `名称不能超过 ${NAME_MAX_LEN} 个字符`;
    if (this.selectedTypeId === 0) return '请选择设备类型';
    // 房间必选(后端要求;无论从哪个入口进来都必须选)
    if (this.roomId <= 0) return '请选择所属房间';
    // 后端要求 gatewayId 必填
    if (this.selectedGatewayId === 0) return '请选择所属网关';
    return '';
  }

  private async handleSave() {
    const err = this.validate();
    if (err) {
      this.errorMsg = err;
      return;
    }
    this.errorMsg = '';
    this.isSubmitting = true;
    try {
      // 1) 必填字段
      const dto: DeviceDTO = {
        roomId: this.roomId,
        typeId: this.selectedTypeId,
        name: this.name.trim(),
        gatewayId: this.selectedGatewayId,
        status: this.status
      };
      if (this.isEdit && this.deviceId > 0) {
        await this.deviceApi.update(this.deviceId, dto);
        promptAction.showToast({ message: '设备已更新' });
      } else {
        await this.deviceApi.add(dto);
        promptAction.showToast({ message: '设备已添加' });
      }
      // 通知 DevicePage / HomePage / RoomDetailPage 刷新
      emitDeviceChanged();
      router.back();
    } catch (err) {
      const raw = err instanceof Error ? err.message : String(err);
      this.errorMsg = friendlyErrorMessage(raw);
    } finally {
      this.isSubmitting = false;
    }
  }

  build() {
    Column() {
      this.TitleBarBuilder()
      Scroll() {
        Column() {
          this.HeaderBuilder()
          this.PreviewBuilder()
          this.NameInputBuilder()
          this.TypeSectionBuilder()
          this.RoomSectionBuilder()
          this.GatewaySectionBuilder()
          this.StatusSectionBuilder()
          if (this.errorMsg) {
            Row() {
              Text('⚠').fontSize(12).fontColor(this.t().danger)
              Text(this.errorMsg).fontSize(13).fontColor(this.t().danger).margin({ left: 6 })
                .layoutWeight(1)
            }
            .width('100%').padding({ left: 28, right: 28, top: 8 })
          }
          Button(this.isSubmitting ? '保存中…' : (this.isEdit ? '保存' : '添加设备'))
            .width('88%').height(48)
            .fontSize(16).fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .backgroundColor(this.isSubmitting ? this.t().woodSoft : this.t().wood)
            .borderRadius(24)
            .margin({ top: 28, bottom: 32 })
            .enabled(!this.isSubmitting)
            .onClick(() => { this.handleSave(); })
        }
        .width('100%').padding({ top: 16 })
      }
      .layoutWeight(1).scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
    }
    .width('100%').height('100%').backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('‹').fontSize(28).fontColor(this.t().textPri).padding({ right: 8 })
        .onClick(() => { router.back(); })
      Text(this.isEdit ? '编辑设备' : '添加设备').fontSize(18)
        .fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  HeaderBuilder() {
    Column() {
      Text(this.getCurrentRoomName() ? `将设备添加到「${this.getCurrentRoomName()}」` : '添加一个新设备')
        .fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Text('请填写设备信息并选择类型').fontSize(12).fontColor(this.t().textSec).margin({ top: 4 })
    }
    .width('100%').alignItems(HorizontalAlign.Center)
    .padding({ top: 8, bottom: 12 })
  }

  /** 实时预览卡片(显示当前选择的结果) */
  @Builder
  PreviewBuilder() {
    Row() {
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(56).height(56).fill(deviceTypeVisual(this.selectedTypeId, this.selectedTypeCode).bg)
        Image(this.status === 'on'
          ? deviceTypeVisual(this.selectedTypeId, this.selectedTypeCode).iconOn
          : deviceTypeVisual(this.selectedTypeId, this.selectedTypeCode).iconOff)
          .width(30).height(30).fillColor(this.t().textPri)
      }
      Column() {
        Text(this.name.trim() || '未命名设备')
          .fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor(this.name.trim() ? this.t().textPri : this.t().textTert)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Row() {
          if (this.selectedTypeId > 0) {
            Text(this.deviceTypes.find(t => t.id === this.selectedTypeId)?.name || '设备')
              .fontSize(11).fontColor(this.t().textSec)
          } else {
            Text('未选类型').fontSize(11).fontColor(this.t().textTert)
          }
          Text('  ·  ').fontSize(11).fontColor(this.t().textTert)
          if (this.roomId > 0) {
            Text(this.getCurrentRoomName() || '未选房间')
              .fontSize(11).fontColor(this.t().textSec)
          } else {
            Text('未选房间').fontSize(11).fontColor(this.t().textTert)
          }
          Text('  ·  ').fontSize(11).fontColor(this.t().textTert)
          Text(this.statusLabel(this.status))
            .fontSize(11).fontColor(this.t().wood)
          if (this.selectedGatewayId > 0) {
            Text('  ·  ').fontSize(11).fontColor(this.t().textTert)
            Text(this.gateways.find(g => g.id === this.selectedGatewayId)?.type || '网关')
              .fontSize(11).fontColor(this.t().textSec)
          }
        }
        .margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start).margin({ left: 14 }).layoutWeight(1)
    }
    .width('92%').padding({ left: 14, right: 14, top: 12, bottom: 12 })
    .borderRadius(14).backgroundColor(this.t().cardWhite)
    .margin({ left: 16, right: 16, top: 4, bottom: 12 })
  }

  private statusLabel(s: DeviceStatus): string {
    switch (s) {
      case 'on': return '已开启';
      case 'off': return '已关闭';
      case 'warm': return '制热';
      case 'cold': return '制冷';
      case 'auto': return '自动';
      case 'sleep': return '睡眠';
      default: return s;
    }
  }

  @Builder
  NameInputBuilder() {
    Column() {
      Row() {
        Text('设备名称').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().textPri).layoutWeight(1)
        Text(this.name.length + '/' + NAME_MAX_LEN)
          .fontSize(11).fontColor(this.name.length > NAME_MAX_LEN ? this.t().danger : this.t().textTert)
      }
      .width('100%').padding({ left: 4, top: 8, bottom: 8 })
      Row() {
        // 2026-07-18: 输入框前缀直接展示 SVG 自身颜色,不再 colorBlend
        Image($r('app.media.icon_light2'))
          .width(18).height(18)
          .margin({ right: 10 })
        TextInput({ placeholder: '例如:客厅主灯', text: this.name })
          .placeholderColor(this.t().woodSoft)
          .fontSize(15).fontColor(this.t().textPri)
          .maxLength(NAME_MAX_LEN).layoutWeight(1)
          .backgroundColor(Color.Transparent).border({ width: 0 })
          .onChange((v: string) => { this.name = v; })
          .onFocus(() => { this.nameFocus = true; })
          .onBlur(() => { this.nameFocus = false; })
        if (this.name.length > 0) {
          Text('×').fontSize(18).fontColor(this.t().textTert)
            .padding({ left: 6, right: 4 })
            .onClick(() => { this.name = ''; })
        }
      }
      .width('100%').height(54).borderRadius(14)
      .backgroundColor(this.t().cardWhite)
      .border({ width: this.nameFocus ? 1 : 0, color: this.t().gold })
      .padding({ left: 16, right: 12 })
    }
    .width('100%').padding({ left: 28, right: 28 })
  }

  @Builder
  TypeSectionBuilder() {
    Column() {
      Row() {
        Text('设备类型').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Blank()
        Text(this.isLoadingTypes ? '加载中…' :
          (this.deviceTypes.length > 0 ? `共 ${this.deviceTypes.length} 种` : '暂无类型'))
          .fontSize(12).fontColor(this.t().textSec)
      }
      .width('100%').padding({ left: 4, top: 20, bottom: 10 })

      if (this.isLoadingTypes) {
        this.SkeletonRow()
      } else if (this.deviceTypes.length === 0) {
        Column() {
          // 2026-07-18: 空态占位也改为 SVG 图标,整页 0 emoji
          Image(this.getDeviceTypeFallbackIcon())
            .width(40).height(40)
            .opacity(0.5)
          Text('暂无设备类型').fontSize(13).fontColor(this.t().textSec).margin({ top: 8 })
          Text('请先在管理后台添加').fontSize(12).fontColor(this.t().textTert).margin({ top: 4 })
        }
        .width('100%').padding(30)
        .borderRadius(16).backgroundColor(this.t().cardWhite)
        .alignItems(HorizontalAlign.Center)
      } else {
        // 2026-07-18 第七次修正:7 个设备类型卡片统一白色底色
        //
        // 之前状态:
        //   选中:woodLight 米色底 + wood 描边
        //   未选:Color.Transparent 透明底
        //   → 米色/透明视觉不统一,卡片边界不明显
        //
        // 现在状态:
        //   选中:cardWhite 白底 + 1.5px wood 描边 —— 仅靠描边区分选中
        //   未选:cardWhite 白底 + 无描边
        //   → 7 个卡片视觉一致,白底使 #a67c52 / #8c7f70 图标显色更纯净
        //
        // 修复保留:
        //   - Image 仍用 .fillColor() 覆盖 SVG path 颜色(colorBlend 不可靠)
        //   - .objectFit(ImageFit.Contain) 适配 icon_AC1 等非标准 viewBox
        Grid() {
          ForEach(this.deviceTypes, (t: DeviceTypeVO) => {
            GridItem() {
              Column() {
                Image(this.getTypeIcon(t, this.selectedTypeId === t.id))
                  .width(34).height(34)
                  .fillColor(this.selectedTypeId === t.id ? '#a67c52' : '#8c7f70')
                  .objectFit(ImageFit.Contain)
                Text(t.name).fontSize(12)
                  .fontColor(this.selectedTypeId === t.id ? '#a67c52' : '#8c7f70')
                  .margin({ top: 4 })
              }
              .width('100%').height(78)
              .borderRadius(14)
              .backgroundColor(this.t().cardWhite)
              .border({
                width: this.selectedTypeId === t.id ? 1.5 : 0,
                color: this.t().wood
              })
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
              .onClick(() => { this.selectType(t); })
            }
          }, (t: DeviceTypeVO) => `t_${t.id}`)
        }
        .columnsTemplate('1fr 1fr 1fr 1fr')
        .columnsGap(10).rowsGap(10)
      }
    }
    .width('100%').padding({ left: 28, right: 28 })
  }

  /** 所属房间(必填,后端要求) */
  @Builder
  RoomSectionBuilder() {
    Column() {
      Row() {
        Text('所属房间').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Text(' *').fontSize(14).fontColor(this.t().danger)
        Blank()
        Text(this.isLoadingRooms ? '加载中…' :
          (this.rooms.length > 0 ? `共 ${this.rooms.length} 个` : '暂无可用房间'))
          .fontSize(12).fontColor(this.rooms.length === 0 && !this.isLoadingRooms ? this.t().danger : this.t().textSec)
      }
      .width('100%').padding({ left: 4, top: 20, bottom: 10 })

      if (this.isLoadingRooms) {
        this.SkeletonRow()
      } else if (this.rooms.length === 0) {
        // 无房间:阻止提交,引导用户先创建
        Column() {
          // 2026-07-18: 空态占位改为 SVG
          Image(this.getRoomFallbackIcon())
            .width(40).height(40)
            .opacity(0.5)
          Text('暂无可用房间').fontSize(13).fontColor(this.t().textSec).margin({ top: 8 })
          Text('请先在「房间管理」中创建房间').fontSize(12).fontColor(this.t().textTert)
            .margin({ top: 4 }).textAlign(TextAlign.Center)
          Button('前往房间管理')
            .height(36).fontSize(13).fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF').backgroundColor(this.t().wood)
            .borderRadius(18).padding({ left: 20, right: 20 })
            .margin({ top: 14 })
            .onClick(() => {
              router.pushUrl({ url: 'pages/RoomManagePage' });
            })
        }
        .width('100%').padding(24)
        .borderRadius(16).backgroundColor(this.t().cardWhite)
        .alignItems(HorizontalAlign.Center)
      } else {
        Scroll() {
          Row() {
            ForEach(this.rooms, (r: RoomVO) => {
              this.RoomChip(r.name, r.id)
            }, (r: RoomVO) => `r_${r.id}`)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
      }
    }
    .width('100%').padding({ left: 28, right: 28 })
  }

  @Builder
  RoomChip(label: string, id: number) {
    Text(label).fontSize(12)
      .fontColor(this.roomId === id ? '#FFFFFF' : this.t().textSec)
      .fontWeight(this.roomId === id ? FontWeight.Medium : FontWeight.Normal)
      .padding({ left: 12, right: 12, top: 7, bottom: 7 })
      .backgroundColor(this.roomId === id ? this.t().wood : this.t().cardWhite)
      .borderRadius(16)
      .border({
        width: this.roomId === id ? 1 : 0,
        color: this.t().gold
      })
      .margin({ right: 8 })
      .onClick(() => {
        const r = this.rooms.find(x => x.id === id);
        if (r) this.selectRoom(r);
      })
  }

  /** 网关选择(必填,后端要求) */
  @Builder
  GatewaySectionBuilder() {
    Column() {
      Row() {
        Text('所属网关').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Text(' *').fontSize(14).fontColor(this.t().danger)
        Blank()
        Text(this.isLoadingGateways ? '加载中…' :
          (this.gateways.length > 0 ? `共 ${this.gateways.length} 个` : '暂无可用网关'))
          .fontSize(12).fontColor(this.gateways.length === 0 && !this.isLoadingGateways ? this.t().danger : this.t().textSec)
      }
      .width('100%').padding({ left: 4, top: 20, bottom: 10 })

      if (this.isLoadingGateways) {
        this.SkeletonRow()
      } else if (this.gateways.length === 0) {
        // 网关为空:阻止提交,引导用户先添加
        Column() {
          // 2026-07-18: 空态占位改为 SVG 图标
          Image(this.getGatewayFallbackIcon())
            .width(40).height(40)
            .opacity(0.5)
          Text('暂无可用网关').fontSize(13).fontColor(this.t().textSec).margin({ top: 8 })
          Text('设备必须绑定到一个网关才能添加').fontSize(12).fontColor(this.t().textTert)
            .margin({ top: 4 }).textAlign(TextAlign.Center)
          Button('前往添加网关')
            .height(36).fontSize(13).fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF').backgroundColor(this.t().wood)
            .borderRadius(18).padding({ left: 20, right: 20 })
            .margin({ top: 14 })
            .onClick(() => {
              router.pushUrl({
                url: 'pages/GatewayPage',
                params: { homeId: this.homeId }
              });
            })
        }
        .width('100%').padding(24)
        .borderRadius(16).backgroundColor(this.t().cardWhite)
        .alignItems(HorizontalAlign.Center)
      } else {
        Scroll() {
          Row() {
            ForEach(this.gateways, (g: GatewayVO) => {
              this.GatewayChip(`${g.type} · ${g.ip}`, g.id)
            }, (g: GatewayVO) => `g_${g.id}`)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
      }
    }
    .width('100%').padding({ left: 28, right: 28 })
  }

  @Builder
  GatewayChip(label: string, id: number) {
    Text(label).fontSize(12)
      .fontColor(this.selectedGatewayId === id ? '#FFFFFF' : this.t().textSec)
      .fontWeight(this.selectedGatewayId === id ? FontWeight.Medium : FontWeight.Normal)
      .padding({ left: 12, right: 12, top: 7, bottom: 7 })
      .backgroundColor(this.selectedGatewayId === id ? this.t().wood : this.t().cardWhite)
      .borderRadius(16)
      .border({
        width: this.selectedGatewayId === id ? 1 : 0,
        color: this.t().gold
      })
      .margin({ right: 8 })
      .onClick(() => { this.selectedGatewayId = id; })
  }

  /** 初始状态(按设备类型动态显示可选值) */
  @Builder
  StatusSectionBuilder() {
    Column() {
      Row() {
        Text('初始状态').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Blank()
        Text(this.statusLabel(this.status)).fontSize(12).fontColor(this.t().wood)
      }
      .width('100%').padding({ left: 4, top: 20, bottom: 10 })

      Scroll() {
        Row() {
          ForEach(this.getStatusOptions(), (o: StatusOption) => {
            this.StatusChip(o.label, o.value)
          }, (o: StatusOption) => `s_${o.value}`)
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
    }
    .width('100%').padding({ left: 28, right: 28 })
  }

  @Builder
  StatusChip(label: string, value: DeviceStatus) {
    Text(label).fontSize(13)
      .fontColor(this.status === value ? '#FFFFFF' : this.t().textSec)
      .fontWeight(this.status === value ? FontWeight.Medium : FontWeight.Normal)
      .padding({ left: 18, right: 18, top: 8, bottom: 8 })
      .borderRadius(18)
      .backgroundColor(this.status === value ? this.t().wood : this.t().cardWhite)
      .border({
        width: this.status === value ? 1 : 0,
        color: this.t().gold
      })
      .margin({ right: 10 })
      .onClick(() => { this.status = value; })
  }

  /** 加载中的占位行 */
  @Builder
  SkeletonRow() {
    Row() {
      ForEach([0, 1, 2, 3], () => {
        Column().width(60).height(78)
          .borderRadius(14).backgroundColor(this.t().cardDark)
          .margin({ right: 10 })
      }, (i: number) => `sk_${i}`)
    }
    .width('100%')
  }
}
