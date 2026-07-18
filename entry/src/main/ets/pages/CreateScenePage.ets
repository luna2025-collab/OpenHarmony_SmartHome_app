// pages/CreateScenePage.ets
// 创建/编辑场景
// 2026-07-04: 后端将 SceneDTO 字段从 roomId 改为 homeId,前端对应调整,去掉房间选择器
// 2026-07-04: 实时刷新 — 保存成功后通过 EventHub 通知 ScenePage 重新加载
// 2026-07-07: 编辑模式按后端 PUT /scenes/{id} 规范改造 —
//             只把「发生变化的字段」(name/description/devices)放入请求体;
//             devices:[] 表示清空设备;不传 devices 则保持后端设备配置不变
import { router, promptAction } from '@kit.ArkUI';
import { SceneApi } from '../api/SceneApi';
import { SceneTypeApi } from '../api/SceneTypeApi';
import { UserApi } from '../api/UserApi';
import { DeviceApi } from '../api/DeviceApi';
import { deviceTypeVisual, getThemeTokens, ThemeTokens } from '../common/DesignTokens';
import {
  DeviceVO,
  SceneConfigureDTO,
  SceneDeviceConfigItem,
  SceneDTO,
  SceneUpdateDTO,
  SceneTypeVO
} from '../api/ApiTypes';
import { emitSceneChanged } from '../common/SceneEvents';

interface CreateSceneParams {
  homeId?: number;
  sceneId?: number;
  editMode?: boolean;
}

interface DeviceSelection {
  device: DeviceVO;
  targetStatus: 'on' | 'off' | 'warm' | 'cold';
}

@Entry
@Component
struct CreateScenePage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State homeId: number = 0;
  @State sceneId: number = 0;
  @State isEdit: boolean = false;
  @State name: string = '';
  @State description: string = '';
  @State nameFocus: boolean = false;
  @State descFocus: boolean = false;
  // 2026-07-18: 场景类型
  @State sceneTypes: SceneTypeVO[] = [];
  @State sceneTypeId: number = 0; // 0 表示未选(后端视为未分类)
  // 设备
  @State allDevices: DeviceVO[] = [];
  @State selected: Map<number, DeviceSelection> = new Map();
  @State isLoading: boolean = true;
  @State isSubmitting: boolean = false;
  @State errorMsg: string = '';

  // 编辑模式下,保存原始值用于 diff(只在 isEdit 场景下使用)
  @State originalName: string = '';
  @State originalDescription: string = '';
  @State originalDevices: SceneDeviceConfigItem[] = [];
  @State originalSceneTypeId: number = 0;

  private sceneApi = new SceneApi();
  private sceneTypeApi = new SceneTypeApi();
  private deviceApi = new DeviceApi();
  private userApi = new UserApi();

  aboutToAppear() {
    const params = router.getParams() as CreateSceneParams | undefined;
    if (params) {
      this.homeId = Number(params.homeId) || 0;
      this.sceneId = Number(params.sceneId) || 0;
      this.isEdit = !!params.editMode;
    }
    this.loadAll();
  }

  private async loadAll() {
    this.isLoading = true;
    this.errorMsg = '';
    try {
      // 1. 兜底获取 homeId
      if (this.homeId <= 0) {
        const homes = await this.userApi.getMyHomes();
        if (homes.length > 0) this.homeId = homes[0].id;
      }
      if (this.homeId <= 0) {
        this.errorMsg = '未找到家庭,请先创建或加入家庭';
        return;
      }

      // 2. 加载家庭设备 + 场景类型(2026-07-18 新增类型)
      this.allDevices = await this.deviceApi.listByHome(this.homeId).catch(() => [] as DeviceVO[]);
      this.sceneTypes = await this.sceneTypeApi.list().catch(() => [] as SceneTypeVO[]);

      // 3. 如果是编辑模式,加载场景详情并填充表单 + 记录原始值
      if (this.isEdit && this.sceneId > 0) {
        const scene = await this.sceneApi.getDetail(this.sceneId);
        this.name = scene.name || '';
        this.description = scene.description || '';
        // 2026-07-18: 场景类型回显
        this.sceneTypeId = scene.sceneTypeId ?? 0;
        // 记录原始值,用于构造 diff
        this.originalName = scene.name || '';
        this.originalDescription = scene.description || '';
        this.originalSceneTypeId = scene.sceneTypeId ?? 0;
        this.originalDevices = [];
        this.selected = new Map();
        if (scene.deviceList) {
          const originalItems: SceneDeviceConfigItem[] = [];
          for (let i = 0; i < scene.deviceList.length; i++) {
            const d = scene.deviceList[i];
            const target = (d.targetStatus as 'on' | 'off' | 'warm' | 'cold') || 'on';
            const placeholder: DeviceVO = {
              id: d.deviceId,
              name: d.deviceName,
              roomId: 0,
              roomName: '',
              typeId: 0,
              typeName: '',
              deviceCode: '',
              status: d.targetStatus,
              gatewayId: 0,
              gatewayType: '',
              createTime: ''
            };
            this.selected.set(d.deviceId, {
              device: placeholder,
              targetStatus: target
            });
            originalItems.push({ deviceId: d.deviceId, targetStatus: target });
          }
          this.originalDevices = originalItems;
          // 触发响应式更新
          this.selected = new Map(this.selected);
        }
      }
    } catch (err) {
      console.error('CreateScenePage: 加载失败 - ' + JSON.stringify(err));
      this.errorMsg = '加载失败,请重试';
    } finally {
      this.isLoading = false;
    }
  }

  private toggleDevice(d: DeviceVO) {
    if (this.selected.has(d.id)) {
      this.selected.delete(d.id);
    } else {
      this.selected.set(d.id, { device: d, targetStatus: 'on' });
    }
    this.selected = new Map(this.selected);
  }

  private setStatus(deviceId: number, status: 'on' | 'off' | 'warm' | 'cold') {
    const sel = this.selected.get(deviceId);
    if (sel) {
      sel.targetStatus = status;
      this.selected.set(deviceId, sel);
      this.selected = new Map(this.selected);
    }
  }

  /** 把当前 selected Map 转为 SceneDeviceConfigItem 列表 */
  private buildCurrentDeviceItems(): SceneDeviceConfigItem[] {
    const list: SceneDeviceConfigItem[] = [];
    this.selected.forEach((s) => {
      list.push({ deviceId: s.device.id, targetStatus: s.targetStatus });
    });
    return list;
  }

  /** 比较两个设备列表(按 deviceId 排序后逐项比对,包括 targetStatus) */
  private isSameDeviceList(a: SceneDeviceConfigItem[], b: SceneDeviceConfigItem[]): boolean {
    if (a.length !== b.length) return false;
    const sa: SceneDeviceConfigItem[] = [];
    const sb: SceneDeviceConfigItem[] = [];
    for (let i = 0; i < a.length; i++) sa.push(a[i]);
    for (let i = 0; i < b.length; i++) sb.push(b[i]);
    sa.sort((x, y) => x.deviceId - y.deviceId);
    sb.sort((x, y) => x.deviceId - y.deviceId);
    for (let i = 0; i < sa.length; i++) {
      if (sa[i].deviceId !== sb[i].deviceId) return false;
      if (sa[i].targetStatus !== sb[i].targetStatus) return false;
    }
    return true;
  }

  /** 编辑模式:基于 diff 构造 SceneUpdateDTO,只放变化的字段 */
  private buildUpdateDTO(): SceneUpdateDTO {
    const dto: SceneUpdateDTO = {};
    const curName = this.name.trim();
    if (curName !== this.originalName) {
      dto.name = curName;
    }
    const curDesc = this.description.trim();
    if (curDesc !== this.originalDescription) {
      dto.description = curDesc;
    }
    const current = this.buildCurrentDeviceItems();
    if (!this.isSameDeviceList(current, this.originalDevices)) {
      // 空数组也会被传过去,表示清空所有设备(按后端约定)
      dto.devices = current;
    }
    // 2026-07-18: 场景类型变化检测
    if (this.sceneTypeId !== this.originalSceneTypeId) {
      dto.sceneTypeId = this.sceneTypeId > 0 ? this.sceneTypeId : 0;
    }
    return dto;
  }

  /** 检测 update dto 是否完全为空(无任何字段需要更新) */
  private isEmptyUpdateDTO(dto: SceneUpdateDTO): boolean {
    return dto.name === undefined && dto.description === undefined &&
      dto.devices === undefined && dto.sceneTypeId === undefined;
  }

  private async handleSave() {
    this.errorMsg = '';
    const nameTrim = this.name.trim();
    if (!nameTrim) {
      this.errorMsg = '请输入场景名称';
      return;
    }
    if (this.homeId <= 0) {
      this.errorMsg = '未找到家庭';
      return;
    }
    this.isSubmitting = true;
    try {
      if (this.isEdit && this.sceneId > 0) {
        // 编辑模式:PUT /scenes/{id},只传修改的字段
        const dto = this.buildUpdateDTO();
        if (this.isEmptyUpdateDTO(dto)) {
          // 没有任何变化,直接返回,避免无意义的请求
          promptAction.showToast({ message: '无修改内容' });
          this.isSubmitting = false;
          return;
        }
        await this.sceneApi.update(this.sceneId, dto);
        promptAction.showToast({ message: '场景已更新' });
      } else {
        // 创建模式:POST /scenes + (可选) POST /scenes/{id}/devices
        const sceneDto: SceneDTO = {
          homeId: this.homeId,
          name: nameTrim,
          description: this.description.trim() || '无',
          sceneTypeId: this.sceneTypeId > 0 ? this.sceneTypeId : undefined
        };
        const newSceneId = await this.sceneApi.create(sceneDto, this.homeId);
        if (this.selected.size > 0) {
          const devicesArray: SceneDeviceConfigItem[] = this.buildCurrentDeviceItems();
          const config: SceneConfigureDTO = { devices: devicesArray };
          await this.sceneApi.configureDevices(newSceneId, config);
        }
        promptAction.showToast({ message: '场景已创建' });
      }
      // 通知 ScenePage 实时刷新(在返回前发出,确保订阅者已注册)
      emitSceneChanged();
      router.back();
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      this.errorMsg = msg;
    } finally {
      this.isSubmitting = false;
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
            this.NameInputBuilder()
            this.SceneTypePickerBuilder()
            this.DeviceListBuilder()
            if (this.errorMsg) {
              Row() {
                Text('⚠').fontSize(12).fontColor(this.t().danger)
                Text(this.errorMsg).fontSize(13).fontColor(this.t().danger).margin({ left: 6 })
              }.width('100%').padding({ left: 28, top: 8 })
            }
            Button(this.isSubmitting ? '保存中…' : (this.isEdit ? '保存' : '创建场景'))
              .width('88%').height(48)
              .fontSize(16).fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
              .backgroundColor(this.isSubmitting ? this.t().woodSoft : this.t().wood)
              .borderRadius(24)
              .margin({ top: 24, bottom: 32 })
              .enabled(!this.isSubmitting)
              .onClick(() => { this.handleSave(); })
          }
          .width('100%').padding({ top: 16 })
        }
        .layoutWeight(1).scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
      }
    }
    .width('100%').height('100%').backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('‹').fontSize(28).fontColor(this.t().textPri).padding({ right: 8 })
        .onClick(() => { router.back(); })
      Text(this.isEdit ? '编辑场景' : '创建场景').fontSize(18)
        .fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  NameInputBuilder() {
    Column() {
      Text('场景名称').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        .width('100%').padding({ left: 4, top: 4, bottom: 10 })
      Row() {
        // 2026-07-18: emoji 前缀改为 SVG,与全页零 emoji 一致
        Image($r('app.media.icon_light2'))
          .width(18).height(18)
          .margin({ right: 10 })
          .colorBlend(this.t().gold)
        TextInput({ placeholder: '例如:回家模式', text: this.name })
          .placeholderColor(this.t().woodSoft)
          .fontSize(15).fontColor(this.t().textPri)
          .maxLength(20).layoutWeight(1)
          .backgroundColor(Color.Transparent).border({ width: 0 })
          .onChange((v: string) => { this.name = v; })
          .onFocus(() => { this.nameFocus = true; })
          .onBlur(() => { this.nameFocus = false; })
      }
      .width('100%').height(54).borderRadius(14)
      .backgroundColor(this.t().cardWhite)
      .border({ width: this.nameFocus ? 1 : 0, color: this.t().gold })
      .padding({ left: 16, right: 12 })

      Text('场景描述(可选)').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        .width('100%').padding({ left: 4, top: 16, bottom: 10 })
      Row() {
        Text('📝').fontSize(18).margin({ right: 10 })
        TextInput({ placeholder: '例如:打开客厅灯和空调', text: this.description })
          .placeholderColor(this.t().woodSoft)
          .fontSize(15).fontColor(this.t().textPri)
          .maxLength(100).layoutWeight(1)
          .backgroundColor(Color.Transparent).border({ width: 0 })
          .onChange((v: string) => { this.description = v; })
          .onFocus(() => { this.descFocus = true; })
          .onBlur(() => { this.descFocus = false; })
      }
      .width('100%').height(54).borderRadius(14)
      .backgroundColor(this.t().cardWhite)
      .border({ width: this.descFocus ? 1 : 0, color: this.t().gold })
      .padding({ left: 16, right: 12 })
    }
    .width('100%').padding({ left: 28, right: 28 })
  }

  // 2026-07-18: 新增场景类型选择器,纯 UI,业务逻辑放在 handleSave/buildUpdateDTO
  // 2026-07-18 二次改造:
  //   1) Row 换成 Flex({ wrap: FlexWrap.Wrap }),chip 超出自动换行
  //   2) Text(st.icon)(后端 emoji 字符)换成 Image(SVG) + colorBlend,完全本地化
  @Builder
  SceneTypePickerBuilder() {
    Column() {
      Text('场景类型').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        .width('100%').padding({ left: 4, top: 16, bottom: 10 })
      if (this.sceneTypes.length === 0) {
        Text('暂无可用类型,保持未分类').fontSize(12).fontColor(this.t().textTert).opacity(0.85)
      } else {
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
          ForEach(this.sceneTypes, (st: SceneTypeVO) => {
            this.SceneTypeChip(st)
          }, (st: SceneTypeVO) => `st_${st.id}`)
        }
        .width('100%')
      }
    }.width('100%').padding({ left: 28, right: 28 })
  }

  /** 2026-07-18: 由 code 查 SVG 资源;未知 code 兜底 icon_Customize */
  private getSceneTypeIconRes(code: string | null | undefined): Resource {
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
      default: return $r('app.media.icon_Customize');
    }
  }

  @Builder
  SceneTypeChip(st: SceneTypeVO) {
    // 2026-07-18 第七次修正:UI 与设备详细页(AddDevicePage)的设备类型卡片保持完全一致
    //
    // 改造内容:
    //   1) 横向 chip(图标在左) → 卡片样式(图标在上、文字在下)
    //      与 AddDevicePage 的 4-Grid 卡片视觉语义统一(同色系 / 同描边 / 同圆角)
    //   2) colorBlend → fillColor (colorBlend 在 SVG 上渲染不可靠,见 AddDevicePage 修复说明)
    //   3) 未选态底色由 cardWhite 保持,选中态也统一 cardWhite —— 仅靠 1.5px wood 描边区分
    //   4) chip 宽度按内容自适应,高度固定 76,FlexWrap.Wrap 自动换行
    //      (与 AddDevicePage 的 4列 Grid 不同,是因为场景类型可能超过 8 个,Grid 太挤)
    //
    // 视觉一致性:
    //   - 图标色:选中 #a67c52 / 未选 #8c7f70 (与设备类型同)
    //   - 文字色:选中 #a67c52 / 未选 #8c7f70 (与设备类型同)
    //   - 卡片底色:统一 cardWhite #FFFFFF
    //   - 描边:  选中 1.5px wood / 未选 无 (与设备类型同)
    //   - 圆角:  14
    //   - 高度:  76 (略低于设备类型 78,空隙感一致)
    Column() {
      Image(this.getSceneTypeIconRes(st.code))
        .width(28).height(28)
        .fillColor(this.sceneTypeId === st.id ? '#a67c52' : '#8c7f70')
        .objectFit(ImageFit.Contain)
      Text(st.name)
        .fontSize(12)
        .fontColor(this.sceneTypeId === st.id ? '#a67c52' : '#8c7f70')
        .margin({ top: 6 })
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .height(76)
    .padding({ left: 14, right: 14 })
    .borderRadius(14)
    .backgroundColor(this.t().cardWhite)
    .border({
      width: this.sceneTypeId === st.id ? 1.5 : 0,
      color: this.t().wood
    })
    .margin({ right: 8, bottom: 8 })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .onClick(() => { this.sceneTypeId = st.id; })
  }

  @Builder
  DeviceListBuilder() {
    Column() {
      Row() {
        Text('选择设备').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Blank()
        Text(`已选 ${this.selected.size} / ${this.allDevices.length}`)
          .fontSize(12).fontColor(this.t().wood)
      }
      .width('100%').padding({ left: 4, top: 24, bottom: 10 })

      if (this.allDevices.length === 0) {
        Column() {
          // 2026-07-18: 空态占位改为 SVG,与零 emoji 保持一致
          Image($r('app.media.icon_all1'))
            .width(40).height(40)
            .opacity(0.5)
            .colorBlend(this.t().textSec)
          Text('暂无可控设备').fontSize(13).fontColor(this.t().textSec).margin({ top: 8 })
          Text('请先在「设备」中添加设备').fontSize(12).fontColor(this.t().textTert).margin({ top: 4 })
        }
        .width('100%').padding(30)
        .borderRadius(16).backgroundColor(this.t().cardWhite)
        .alignItems(HorizontalAlign.Center)
      } else {
        ForEach(this.allDevices, (d: DeviceVO) => {
          this.DeviceRowBuilder(d)
        }, (d: DeviceVO) => `d_${d.id}`)
      }
    }
    .width('100%').padding({ left: 28, right: 28 })
  }

  @Builder
  DeviceRowBuilder(d: DeviceVO) {
    Column() {
      Row() {
        Stack({ alignContent: Alignment.Center }) {
          Circle().width(40).height(40).fill(deviceTypeVisual(d.typeId, d.typeName).bg)
          Image(d.status === 'on' ? deviceTypeVisual(d.typeId, d.typeName).iconOn : deviceTypeVisual(d.typeId, d.typeName).iconOff)
            .width(24).height(24).fillColor(this.t().textPri)
        }
        Column() {
          Text(d.name).fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
          Text(d.roomName).fontSize(11).fontColor(this.t().textSec).margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start).margin({ left: 12 }).layoutWeight(1)
        Checkbox().select(this.selected.has(d.id)).selectedColor(this.t().wood)
          .width(20).height(20)
          .onChange(() => { this.toggleDevice(d); })
      }
      .width('100%')

      if (this.selected.has(d.id)) {
        Row() {
          Text('目标状态').fontSize(12).fontColor(this.t().textSec).margin({ right: 8 })
          this.StatusChip('开', 'on', d.id)
          this.StatusChip('关', 'off', d.id)
          this.StatusChip('制暖', 'warm', d.id)
          this.StatusChip('制冷', 'cold', d.id)
        }
        .width('100%').margin({ top: 10 })
      }
    }
    .width('100%').padding({ left: 14, right: 14, top: 12, bottom: 12 })
    .borderRadius(14)
    .backgroundColor(this.t().cardWhite)
    .border({ width: this.selected.has(d.id) ? 1 : 0, color: this.t().gold })
    .margin({ top: 8 })
  }

  @Builder
  StatusChip(label: string, value: 'on' | 'off' | 'warm' | 'cold', deviceId: number) {
    Text(label).fontSize(11)
      .fontColor(this.getStatusActive(deviceId, value) ? '#FFFFFF' : this.t().textSec)
      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
      .backgroundColor(this.getStatusActive(deviceId, value) ? this.t().wood : this.t().cardDark)
      .borderRadius(10)
      .margin({ right: 6 })
      .onClick(() => { this.setStatus(deviceId, value); })
  }

  private getStatusActive(deviceId: number, value: 'on' | 'off' | 'warm' | 'cold'): boolean {
    const sel = this.selected.get(deviceId);
    return sel !== undefined && sel.targetStatus === value;
  }
}
