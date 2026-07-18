// pages/RoomManagePage.ets
// 房间管理:列表 + 创建 + 编辑 + 删除
// 2026-07-07: 完善房间添加功能 — 表单校验增强 / 字符计数 / 名称查重 / 类型预填 / 关闭确认
import { router, promptAction } from '@kit.ArkUI';
import { RoomApi } from '../api/RoomApi';
import { UserApi } from '../api/UserApi';
import { DeviceApi } from '../api/DeviceApi';
import { roleLabel, getThemeTokens, ThemeTokens } from '../common/DesignTokens';
import { RoomVO, RoomDTO } from '../api/ApiTypes';
import { showErrorToast, friendlyErrorMessage } from '../common/NetState';
import { emitRoomChanged } from '../common/RoomEvents';

interface RoomTypeOption {
  key: string;
  label: string;
  iconRes: Resource;     // 2026-07-18: 由 emoji 改为 SVG 资源,与 HomePage 主页房间卡片保持一致
  group: string; // 分类:用于分组显示
}

interface RoomTypeGroup {
  key: string;
  label: string;
  types: RoomTypeOption[];
}

const NAME_MAX_LEN: number = 16; // 名称最大字符数

@Entry
@Component
export struct RoomManagePage {
  // 路由参数
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State homeId: number = 0;
  @State homeRole: string = '';
  // 房间列表
  @State rooms: RoomVO[] = [];
  @State deviceCountMap: Map<number, number> = new Map();
  @State isLoading: boolean = true;
  // 表单状态
  @State showForm: boolean = false;
  @State isEdit: boolean = false;
  @State editingId: number = 0;
  @State formName: string = '';
  @State formType: string = 'living_room';
  @State nameFocus: boolean = false;
  @State isSubmitting: boolean = false;
  @State errorMsg: string = '';
  // 提交成功标记:用于在弹窗内显示「再添加一个」入口
  @State justCreated: boolean = false;
  @State justCreatedName: string = '';

  private roomApi: RoomApi = new RoomApi();
  private userApi: UserApi = new UserApi();
  private deviceApi: DeviceApi = new DeviceApi();

  // 房间类型选项(预置 + 自自定义)
  // 2026-07-18: emoji 字段 → iconRes 字段,使用 SVG 资源
  //   资源 ID 与 HomePage 主页房间卡片共用同一映射 —— 用户在创建/编辑时选的图标
  //   会直接同步到主页房间卡片(包括 RoomCardBuilder / HomeRoomItem)
  private roomTypes: RoomTypeOption[] = [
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

  // 类型分组(用于分组渲染)
  private typeGroups: RoomTypeGroup[] = [
    { key: '起居', label: '起居', types: [] },
    { key: '私域', label: '私域', types: [] },
    { key: '功能', label: '功能', types: [] },
    { key: '其他', label: '其他', types: [] }
  ];

  aboutToAppear() {
    // 构造分组(只构造一次)
    for (let i = 0; i < this.typeGroups.length; i++) {
      const g = this.typeGroups[i];
      g.types = this.roomTypes.filter(t => t.group === g.key);
    }
    const params = router.getParams() as Record<string, Object> | undefined;
    if (params) {
      if (params['homeId'] !== undefined) this.homeId = Number(params['homeId']);
      if (params['homeRole'] !== undefined) this.homeRole = String(params['homeRole']);
    }
    this.loadAll();
  }

  /** 每次页面回到前台时刷新数据 */
  onPageShow(): void {
    if (this.homeId > 0) {
      this.loadRooms();
    }
  }

  private async loadAll() {
    if (this.homeId <= 0) {
      await this.loadFirstHome();
    }
    await this.loadRooms();
  }

  private async loadFirstHome() {
    try {
      const homes = await this.userApi.getMyHomes();
      if (homes.length > 0) {
        this.homeId = homes[0].id;
        this.homeRole = homes[0].role;
      }
    } catch (e) { /* ignore */ }
  }

  private async loadRooms() {
    this.isLoading = true;
    try {
      if (this.homeId > 0) {
        const list = await this.roomApi.list(this.homeId);
        this.rooms = list;
        // 加载设备列表并按房间统计
        await this.loadDeviceCounts();
      } else {
        this.rooms = [];
      }
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      showErrorToast('加载房间失败:' + msg);
    } finally {
      this.isLoading = false;
    }
  }

  /** 加载设备并按房间统计 */
  private async loadDeviceCounts() {
    try {
      const devices = await this.deviceApi.listByHome(this.homeId);
      const map: Map<number, number> = new Map();
      for (let i = 0; i < devices.length; i++) {
        const d = devices[i];
        const cur = map.get(d.roomId) ?? 0;
        map.set(d.roomId, cur + 1);
      }
      this.deviceCountMap = map;
    } catch (e) { /* ignore */ }
  }

  /** 获取房间的设备数量 */
  private getDeviceCount(roomId: number): number {
    return this.deviceCountMap.get(roomId) ?? 0;
  }

  private get isOwner(): boolean {
    return this.homeRole === 'owner';
  }

  private openCreateForm() {
    // 任意家庭成员都可以创建房间
    this.isEdit = false;
    this.editingId = 0;
    this.formName = '';
    this.formType = 'living_room';
    this.errorMsg = '';
    this.nameFocus = true;
    this.justCreated = false;
    this.justCreatedName = '';
    this.showForm = true;
  }

  private openEditForm(r: RoomVO) {
    if (!this.isOwner) {
      promptAction.showToast({ message: '只有房主才能编辑房间' });
      return;
    }
    this.isEdit = true;
    this.editingId = r.id;
    this.formName = r.name;
    this.formType = r.type || 'custom';
    this.errorMsg = '';
    this.justCreated = false;
    this.justCreatedName = '';
    this.showForm = true;
  }

  /** 关闭表单:有未保存修改时弹窗确认 */
  private closeForm() {
    if (this.justCreated) {
      // 提交成功后直接关闭,无需确认
      this.showForm = false;
      this.errorMsg = '';
      return;
    }
    if (this.isSubmitting) {
      return; // 提交中不允许关闭
    }
    if (this.isDirty()) {
      promptAction.showDialog({
        title: '放弃编辑?',
        message: '当前修改尚未保存,确定关闭吗?',
        buttons: [
          { text: '继续编辑', color: this.t().textSec },
          { text: '放弃', color: this.t().danger }
        ]
      }).then((res) => {
        if (res.index === 1) {
          this.showForm = false;
          this.errorMsg = '';
        }
      });
      return;
    }
    this.showForm = false;
    this.errorMsg = '';
  }

  /** 表单是否有未保存的修改 */
  private isDirty(): boolean {
    if (this.isEdit && this.editingId > 0) {
      const orig = this.rooms.find(r => r.id === this.editingId);
      if (orig) {
        return this.formName.trim() !== orig.name || this.formType !== (orig.type || 'custom');
      }
      return false;
    }
    return this.formName.trim() !== '' || this.formType !== 'living_room';
  }

  /** 检查名称是否重复(忽略自身) */
  private isDuplicateName(name: string): boolean {
    const t = name.trim();
    if (!t) return false;
    for (let i = 0; i < this.rooms.length; i++) {
      const r = this.rooms[i];
      if (this.isEdit && r.id === this.editingId) continue;
      if (r.name.trim() === t) return true;
    }
    return false;
  }

  private async submitForm() {
    this.errorMsg = '';
    const name = this.formName.trim();
    if (!name) {
      this.errorMsg = '请输入房间名称';
      return;
    }
    if (name.length > NAME_MAX_LEN) {
      this.errorMsg = `名称不能超过 ${NAME_MAX_LEN} 个字符`;
      return;
    }
    if (this.isDuplicateName(name)) {
      this.errorMsg = '已存在同名房间,请换一个名字';
      return;
    }
    if (this.homeId <= 0) {
      this.errorMsg = '未找到家庭信息';
      return;
    }
    this.isSubmitting = true;
    try {
      const dto: RoomDTO = {
        homeId: this.homeId,
        name: name,
        type: this.formType
      };
      if (this.isEdit && this.editingId > 0) {
        await this.roomApi.update(this.editingId, dto);
        promptAction.showToast({ message: '房间已更新' });
        this.showForm = false;
        await this.loadRooms();
        // 通知 HomePage / DevicePage 等刷新
        emitRoomChanged();
      } else {
        await this.roomApi.create(dto);
        this.justCreated = true;
        this.justCreatedName = name;
        this.isSubmitting = false;
        await this.loadRooms();
        // 通知 HomePage / DevicePage 等刷新
        emitRoomChanged();
        // 不关闭弹窗,提示「再添加一个」/「完成」
      }
    } catch (err) {
      const raw = err instanceof Error ? err.message : String(err);
      this.errorMsg = friendlyErrorMessage(raw);
    } finally {
      this.isSubmitting = false;
    }
  }

  /** 提交成功后:再添加一个 */
  private addAnother() {
    this.isEdit = false;
    this.editingId = 0;
    this.formName = '';
    this.formType = 'living_room';
    this.errorMsg = '';
    this.justCreated = false;
    this.justCreatedName = '';
    this.nameFocus = true;
  }

  private confirmDelete(r: RoomVO) {
    if (!this.isOwner) {
      promptAction.showToast({ message: '只有房主才能删除房间' });
      return;
    }
    promptAction.showDialog({
      title: '删除房间',
      message: '确定删除「' + r.name + '」吗?\n该房间下的所有设备也会被移除。',
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '删除', color: this.t().danger }
      ]
    }).then(async (res) => {
      if (res.index === 1) {
        try {
          await this.roomApi.remove(r.id);
          promptAction.showToast({ message: '已删除' });
          await this.loadRooms();
          // 通知 HomePage / DevicePage 等刷新
          emitRoomChanged();
        } catch (err) {
          const msg = err instanceof Error ? err.message : String(err);
          showErrorToast('删除失败:' + msg);
        }
      }
    });
  }

  private goToRoom(r: RoomVO) {
    // 2026-07-18: 携带 room.type,详情页编辑对话框可预填当前类型
    const p = new RoomNavParams(r.id, r.name, r.type || '');
    router.pushUrl({ url: 'pages/RoomDetailPage', params: p });
  }

  // 2026-07-18: emoji → SVG 资源
  //   同一函数既给 RoomManagePage 的预览/列表用,又给 HomePage 主页房间卡片用
  //   容错:未识别的 type(老数据 / 后端脏数据)走 icon_Customize
  private getRoomIconRes(type: string): Resource {
    const t = this.roomTypes.find(x => x.key === type);
    return t ? t.iconRes : $r('app.media.icon_Customize');
  }

  private getCurrentIconRes(): Resource {
    return this.getRoomIconRes(this.formType);
  }

  /** 类型选择后,若名称为空,自动填入类型默认名称 */
  private selectType(key: string) {
    this.formType = key;
    if (!this.formName.trim()) {
      const t = this.roomTypes.find(x => x.key === key);
      if (t) {
        this.formName = t.label;
      }
    }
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
            this.RoleCardBuilder()
            this.StatsCardBuilder()
            this.RoomListBuilder()
          }
          .width('100%').padding({ top: 16, bottom: 80 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
      }

      // 悬浮"创建房间"按钮(任意家庭成员都可以创建)
      if (!this.isLoading) {
        Row() {
          Button('+  创建房间')
            .height(48).width('100%')
            .fontSize(16).fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .backgroundColor(this.t().wood)
            .borderRadius(24)
            .shadow({ radius: 12, color: this.t().shadow, offsetX: 0, offsetY: 4 })
            .onClick(() => { this.openCreateForm(); })
        }
        .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .backgroundColor(this.t().bg)
        .border({ width: { top: 0.5 }, color: this.t().border })
      }

      if (this.showForm) this.FormDialogBuilder()
    }
    .width('100%').height('100%').backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('‹').fontSize(28).fontColor(this.t().textPri).padding({ right: 8 })
        .onClick(() => { router.back(); })
      Text('房间管理').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        .layoutWeight(1)
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  RoleCardBuilder() {
    Row() {
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(44).height(44).fill(this.t().woodLight)
        Text('🏠').fontSize(22)
      }
      Column() {
        Text('家庭 ID: ' + (this.homeId > 0 ? this.homeId.toString() : '--'))
          .fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Text('我的角色: ' + roleLabel(this.homeRole))
          .fontSize(12).fontColor(this.t().textSec).margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start).margin({ left: 12 }).layoutWeight(1)
    }
    .width('92%').padding({ top: 14, bottom: 14, left: 16, right: 16 })
    .borderRadius(16).backgroundColor(this.t().cardWhite)
    .margin({ left: 16, right: 16 })
  }

  @Builder
  StatsCardBuilder() {
    Row() {
      this.StatItem(this.rooms.length + '', '总房间数')
      this.StatItem(this.totalDeviceCount() + '', '关联设备')
      this.StatItem(this.homeId > 0 ? '已连接' : '未连接', '状态')
    }
    .width('92%').padding({ top: 14, bottom: 14 })
    .borderRadius(16).backgroundColor(this.t().cardWhite)
    .margin({ left: 16, right: 16, top: 12 })
    .justifyContent(FlexAlign.SpaceEvenly)
  }

  @Builder
  StatItem(value: string, label: string) {
    Column() {
      Text(value).fontSize(20).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
      Text(label).fontSize(11).fontColor(this.t().textSec).margin({ top: 2 })
    }
  }

  /** 总设备数(所有房间) */
  private totalDeviceCount(): number {
    let total = 0;
    this.deviceCountMap.forEach((v) => { total += v; });
    return total;
  }

  @Builder
  RoomListBuilder() {
    Column() {
      Row() {
        Column().width(14).height(2).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        Text(`房间列表(${this.rooms.length})`)
          .fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.t().textPri).letterSpacing(1)
      }
      .width('100%').padding({ left: 4, top: 20, bottom: 10 })

      if (this.rooms.length === 0) {
        Column() {
          Text('🏚').fontSize(48).opacity(0.5)
          Text('还没有房间').fontSize(15).fontColor(this.t().textSec).margin({ top: 8 })
          Text('点击下方按钮创建').fontSize(12).fontColor(this.t().wood).margin({ top: 6 })
        }
        .width('100%').padding(40)
        .alignItems(HorizontalAlign.Center)
      } else {
        ForEach(this.rooms, (r: RoomVO, idx: number) => {
          this.RoomRowBuilder(r, idx === this.rooms.length - 1)
        }, (r: RoomVO) => `room_${r.id}`)
      }
    }
    .width('92%').padding({ top: 4 })
    .margin({ left: 16, right: 16, top: 4 })
  }

  @Builder
  RoomRowBuilder(r: RoomVO, isLast: boolean) {
    Row() {
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(50).height(50).fill(this.t().woodLight)
        // 2026-07-18: emoji → SVG 图标,与用户创建时选择保持一致
        Image(this.getRoomIconRes(r.type))
          .width(30).height(30)
          .fillColor('#A65C2C')
          .objectFit(ImageFit.Contain)
      }
      Column() {
        Text(r.name).fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Row() {
          Text(this.roomTypes.find(t => t.key === r.type)?.label || r.type || '自定义')
            .fontSize(11).fontColor(this.t().textSec)
          Text('  ·  ' + this.getDeviceCount(r.id) + ' 个设备')
            .fontSize(11).fontColor(this.t().wood)
          if (r.createTime) {
            Text('  ·  ' + r.createTime.substring(0, 10))
              .fontSize(11).fontColor(this.t().textTert)
          }
        }
        .margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start).margin({ left: 12 }).layoutWeight(1)

      if (this.isOwner) {
        Text('编辑')
          .fontSize(12).fontColor(this.t().wood)
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .backgroundColor(this.t().woodLight).borderRadius(8)
          .onClick(() => { this.openEditForm(r); })
        Text('删除')
          .fontSize(12).fontColor(this.t().danger)
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .backgroundColor(this.t().dangerSoft).borderRadius(8)
          .margin({ left: 6 })
          .onClick(() => { this.confirmDelete(r); })
      } else {
        Text('查看')
          .fontSize(12).fontColor(this.t().textSec)
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .backgroundColor(this.t().cardDark).borderRadius(8)
          .onClick(() => { this.goToRoom(r); })
      }
    }
    .width('100%').padding({ left: 14, right: 14, top: 14, bottom: 14 })
    .borderRadius(12).backgroundColor(this.t().cardWhite)
    .margin({ bottom: isLast ? 0 : 8 })
    .onClick(() => { this.goToRoom(r); })
  }

  // ============== 房间表单弹窗(增强版) ==============
  @Builder
  FormDialogBuilder() {
    Stack({ alignContent: Alignment.Center }) {
      Column().width('100%').height('100%')
        .backgroundColor('rgba(0,0,0,0.45)')
        .onClick(() => { this.closeForm(); })
      Column() {
        // 标题栏
        Row() {
          Text(this.isEdit ? '编辑房间' : '创建房间')
            .fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
            .layoutWeight(1)
          Text('✕').fontSize(20).fontColor(this.t().textSec).padding({ left: 8 })
            .onClick(() => { this.closeForm(); })
        }
        .width('100%').padding({ left: 20, right: 16, top: 18, bottom: 8 })

        // 房间预览卡片(2026-07-18: emoji → SVG,与选中类型保持一致)
        Row() {
          Stack({ alignContent: Alignment.Center }) {
            Circle().width(56).height(56).fill(this.t().woodLight)
            Image(this.getCurrentIconRes())
              .width(34).height(34)
              .fillColor('#A65C2C')
              .objectFit(ImageFit.Contain)
          }
          Column() {
            Text(this.formName.trim() || '未命名房间')
              .fontSize(16).fontWeight(FontWeight.Medium)
              .fontColor(this.formName.trim() ? this.t().textPri : this.t().textTert)
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(this.roomTypes.find(t => t.key === this.formType)?.label || '自定义')
              .fontSize(12).fontColor(this.t().textSec).margin({ top: 4 })
          }
          .alignItems(HorizontalAlign.Start).margin({ left: 14 }).layoutWeight(1)
        }
        .width('92%').padding({ left: 14, right: 14, top: 12, bottom: 12 })
        .borderRadius(14).backgroundColor(this.t().inputBg)
        .margin({ left: 20, right: 20, top: 4, bottom: 12 })

        // 成功提示(创建成功后展示)
        if (this.justCreated) {
          Row() {
            Text('✓').fontSize(14).fontColor(this.t().success)
            Text('「' + this.justCreatedName + '」已创建')
              .fontSize(13).fontColor(this.t().success).margin({ left: 6 })
          }
          .width('92%').padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .borderRadius(10)
          .backgroundColor('#EAF3F0')
          .margin({ left: 20, right: 20, bottom: 12 })
        }

        // 房间名称输入
        this.FormFieldBuilder()

        // 房间类型选择
        this.TypeSelectorBuilder()

        // 错误信息
        if (this.errorMsg) {
          Row() {
            Text('⚠').fontSize(12).fontColor(this.t().danger)
            Text(this.errorMsg).fontSize(12).fontColor(this.t().danger).margin({ left: 6 })
              .layoutWeight(1)
          }
          .width('100%').padding({ left: 20, right: 20, top: 8 })
        }

        // 底部按钮
        if (this.justCreated) {
          // 创建成功后的按钮组
          Row() {
            Button('完成')
              .height(44).layoutWeight(1).fontSize(15).fontColor(this.t().textSec)
              .backgroundColor(this.t().inputBg).borderRadius(22)
              .onClick(() => { this.closeForm(); })
            Button('再添加一个')
              .height(44).layoutWeight(1).fontSize(15).fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
              .backgroundColor(this.t().wood).borderRadius(22).margin({ left: 12 })
              .onClick(() => { this.addAnother(); })
          }
          .width('100%').padding({ left: 20, right: 20, top: 18, bottom: 20 })
        } else {
          Row() {
            Button('取消')
              .height(44).layoutWeight(1).fontSize(15).fontColor(this.t().textSec)
              .backgroundColor(this.t().inputBg).borderRadius(22)
              .enabled(!this.isSubmitting)
              .onClick(() => { this.closeForm(); })
            Button(this.isSubmitting ? (this.isEdit ? '保存中…' : '创建中…') : (this.isEdit ? '保存' : '创建'))
              .height(44).layoutWeight(1).fontSize(15).fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
              .backgroundColor(this.isSubmitting ? this.t().woodSoft : this.t().wood)
              .borderRadius(22).margin({ left: 12 })
              .enabled(!this.isSubmitting)
              .onClick(() => { this.submitForm(); })
          }
          .width('100%').padding({ left: 20, right: 20, top: 18, bottom: 20 })
        }
      }
      .width('90%')
      .borderRadius(20).backgroundColor(this.t().cardWhite)
      .shadow({ radius: 24, color: 'rgba(0,0,0,0.18)', offsetX: 0, offsetY: 8 })
    }
    .width('100%').height('100%').position({ x: 0, y: 0 })
  }

  /** 名称输入字段(带字符计数) */
  @Builder
  FormFieldBuilder() {
    Column() {
      Row() {
        Text('房间名称').fontSize(13).fontColor(this.t().textSec).layoutWeight(1)
        Text(this.formName.length + '/' + NAME_MAX_LEN)
          .fontSize(11).fontColor(this.formName.length > NAME_MAX_LEN ? this.t().danger : this.t().textTert)
      }
      .width('100%').padding({ left: 20, right: 20, bottom: 6 })

      Row() {
        TextInput({ text: this.formName, placeholder: '请输入房间名称(例如:主卧)' })
          .fontSize(15).fontColor(this.t().textPri)
          .layoutWeight(1).height(44)
          .backgroundColor(this.t().inputBg).borderRadius(8)
          .padding({ left: 12, right: 12 })
          .maxLength(NAME_MAX_LEN)
          .border({ width: this.nameFocus ? 1 : 0, color: this.t().gold })
          .onChange((v: string) => { this.formName = v; })
          .onFocus(() => { this.nameFocus = true; })
          .onBlur(() => { this.nameFocus = false; })
        if (this.formName.length > 0) {
          Text('×').fontSize(18).fontColor(this.t().textTert)
            .padding({ left: 8, right: 4 })
            .onClick(() => { this.formName = ''; })
        }
      }
      .width('100%').padding({ left: 20, right: 20 })
    }
    .width('100%')
  }

  /** 类型选择器(分组渲染) */
  @Builder
  TypeSelectorBuilder() {
    Column() {
      Text('房间类型').fontSize(13).fontColor(this.t().textSec)
        .width('100%').padding({ left: 20, top: 14, bottom: 8 })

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

              // 类型网格(2026-07-18: emoji → SVG)
              Grid() {
                ForEach(g.types, (t: RoomTypeOption) => {
                  GridItem() {
                    Column() {
                      Image(t.iconRes)
                        .width(26).height(26)
                        .fillColor(this.formType === t.key ? '#a67c52' : '#8c7f70')
                        .objectFit(ImageFit.Contain)
                      Text(t.label).fontSize(11)
                        .fontColor(this.formType === t.key ? this.t().wood : this.t().textSec)
                        .margin({ top: 4 })
                    }
                    .width('100%').height(64)
                    .borderRadius(12)
                    .backgroundColor(this.formType === t.key ? this.t().cardWhite : this.t().inputBg)
                    .border({
                      width: this.formType === t.key ? 1.5 : 0,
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
      .height(380) // 限制弹窗内类型区高度,避免过高
    }
    .width('100%')
  }
}


class RoomNavParams {
  roomId: number;
  roomName: string;
  type: string;        // 2026-07-18: 携带 room.type,详情页编辑对话框可预填当前类型
  constructor(roomId: number, roomName: string, type: string) {
    this.roomId = roomId;
    this.roomName = roomName;
    this.type = type;
  }
}
