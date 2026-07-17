// pages/GatewayPage.ets
// 网关管理
import { router, promptAction } from '@kit.ArkUI';
import { GatewayApi } from '../api/GatewayApi';
import { UserApi } from '../api/UserApi';
import { getThemeTokens, ThemeTokens } from '../common/DesignTokens';
import { GatewayVO, GatewayDTO } from '../api/ApiTypes';

@Entry
@Component
struct GatewayPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State gateways: GatewayVO[] = [];
  @State homeId: number = 0;
  @State isLoading: boolean = true;
  @State showDialog: boolean = false;
  @State isEdit: boolean = false;
  @State editId: number = 0;
  @State ip: string = '';
  @State port: string = '';
  @State type: string = 'zigbee';
  @State ipFocus: boolean = false;
  @State portFocus: boolean = false;
  @State isSubmitting: boolean = false;
  private gatewayApi = new GatewayApi();
  private userApi = new UserApi();

  aboutToAppear() {
    this.loadAll();
  }

  /** 每次页面回到前台时刷新 */
  onPageShow(): void {
    if (this.homeId > 0) {
      this.loadAll();
    }
  }

  private async loadAll() {
    this.isLoading = true;
    try {
      const homes = await this.userApi.getMyHomes();
      const home = homes[0];
      if (home) {
        this.homeId = home.id;
        this.gateways = await this.gatewayApi.list(home.id);
      }
    } catch (err) {
      console.error(`GatewayPage: 加载失败 - ${JSON.stringify(err)}`);
    } finally {
      this.isLoading = false;
    }
  }

  private openCreate() {
    this.isEdit = false;
    this.editId = 0;
    this.ip = '';
    this.port = '8080';
    this.type = 'zigbee';
    this.showDialog = true;
  }

  private openEdit(g: GatewayVO) {
    this.isEdit = true;
    this.editId = g.id;
    this.ip = g.ip;
    this.port = g.port.toString();
    this.type = g.type;
    this.showDialog = true;
  }

  private async submit() {
    if (!this.ip.trim()) {
      promptAction.showToast({ message: '请输入 IP' });
      return;
    }
    if (!this.port.trim() || isNaN(Number(this.port))) {
      promptAction.showToast({ message: '请输入有效端口' });
      return;
    }
    this.isSubmitting = true;
    try {
      const dto: GatewayDTO = {
        ip: this.ip.trim(),
        port: Number(this.port),
        type: this.type,
        homeId: this.homeId
      };
      if (this.isEdit) {
        await this.gatewayApi.update(this.editId, dto);
      } else {
        await this.gatewayApi.add(dto);
      }
      this.showDialog = false;
      this.loadAll();
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
    } finally {
      this.isSubmitting = false;
    }
  }

  private async remove(g: GatewayVO) {
    promptAction.showDialog({
      title: '删除网关',
      message: `确定删除「${g.type} ${g.ip}」吗?`,
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '删除', color: this.t().danger }
      ]
    }).then(async (r) => {
      if (r.index === 1) {
        try {
          await this.gatewayApi.remove(g.id);
          this.gateways = this.gateways.filter(x => x.id !== g.id);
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
      } else if (this.gateways.length === 0) {
        this.EmptyView()
      } else {
        Scroll() {
          Column() {
            ForEach(this.gateways, (g: GatewayVO) => {
              this.GatewayCardBuilder(g)
            }, (g: GatewayVO) => `g_${g.id}`)
          }
          .width('100%').padding({ left: 16, right: 16, top: 16, bottom: 32 })
        }
        .layoutWeight(1).scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
      }
      if (this.showDialog) this.DialogBuilder()
    }
    .width('100%').height('100%').backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('‹').fontSize(28).fontColor(this.t().textPri).padding({ right: 8 })
        .onClick(() => { router.back(); })
      Text('网关管理').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
      Text('+').fontSize(24).fontColor(this.t().wood).fontWeight(FontWeight.Medium)
        .onClick(() => { this.openCreate(); })
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  GatewayCardBuilder(g: GatewayVO) {
    Row() {
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(50).height(50).fill(this.t().woodLight)
        Text('📡').fontSize(26)
      }
      Column() {
        Row() {
          Text(`${g.type} 网关`).fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
          Row() {
            Circle({ width: 6, height: 6 }).fill(g.status ? this.t().success : this.t().textTert)
            Text(g.status ? ' 在线' : ' 离线').fontSize(11)
              .fontColor(g.status ? this.t().success : this.t().textTert).margin({ left: 4 })
          }
        }
        Text(`${g.ip} : ${g.port}`).fontSize(12).fontColor(this.t().textSec).margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start).margin({ left: 12 }).layoutWeight(1)
      Text('编辑').fontSize(12).fontColor(this.t().wood)
        .padding({ left: 8, right: 4 })
        .onClick(() => { this.openEdit(g); })
      Text('删除').fontSize(12).fontColor(this.t().danger)
        .padding({ left: 8, right: 4 })
        .onClick(() => { this.remove(g); })
    }
    .width('100%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .borderRadius(16).backgroundColor(this.t().cardWhite)
    .margin({ top: 10 })
    .shadow({ radius: 10, color: this.t().shadowLight, offsetX: 0, offsetY: 2 })
  }

  @Builder
  EmptyView() {
    Column() {
      Text('📡').fontSize(64).opacity(0.5)
      Text('暂无网关').fontSize(16).fontColor(this.t().textSec).margin({ top: 16 })
      Text('添加网关以管理所有智能设备').fontSize(12).fontColor(this.t().textTert).margin({ top: 6 })
      Button('+ 添加网关')
        .height(46).fontSize(15).fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF').backgroundColor(this.t().wood)
        .borderRadius(23).padding({ left: 28, right: 28 })
        .margin({ top: 20 })
        .onClick(() => { this.openCreate(); })
    }
    .width('100%').layoutWeight(1)
    .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
  }

  @Builder
  DialogBuilder() {
    Stack({ alignContent: Alignment.Center }) {
      Column().width('100%').height('100%')
        .backgroundColor('rgba(0,0,0,0.45)')
        .onClick(() => { this.showDialog = false; })
      Column() {
        Text(this.isEdit ? '编辑网关' : '添加网关')
          .fontSize(17).fontWeight(FontWeight.Bold)
          .fontColor(this.t().textPri).width('100%')
          .padding({ left: 20, right: 20, top: 20, bottom: 12 })

        this.FieldRow('IP 地址', this.ip, (v: string) => { this.ip = v; },
          this.ipFocus, () => { this.ipFocus = true; this.portFocus = false; },
          () => { this.ipFocus = false; }, '192.168.1.100', InputType.Normal)
        this.FieldRow('端口', this.port, (v: string) => { this.port = v.replace(/[^0-9]/g, ''); },
          this.portFocus, () => { this.portFocus = true; this.ipFocus = false; },
          () => { this.portFocus = false; }, '8080', InputType.Number)

        Row() {
          Text('网关类型').fontSize(13).fontColor(this.t().textSec).layoutWeight(1)
          this.TypeChip('zigbee')
          this.TypeChip('wifi')
          this.TypeChip('ble')
        }
        .width('100%').padding({ left: 20, right: 20, top: 12 })

        Row() {
          Button('取消')
            .height(44).layoutWeight(1).fontSize(15).fontColor(this.t().textSec)
            .backgroundColor(this.t().inputBg).borderRadius(22)
            .onClick(() => { this.showDialog = false; })
          Button(this.isSubmitting ? '保存中…' : '保存')
            .height(44).layoutWeight(1).fontSize(15).fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .backgroundColor(this.isSubmitting ? this.t().woodSoft : this.t().wood)
            .borderRadius(22).margin({ left: 12 })
            .enabled(!this.isSubmitting)
            .onClick(() => { this.submit(); })
        }
        .width('100%').padding({ left: 20, right: 20, top: 16, bottom: 20 })
      }
      .width('88%').borderRadius(20).backgroundColor(this.t().cardWhite)
    }
    .width('100%').height('100%').position({ x: 0, y: 0 })
  }

  @Builder
  FieldRow(label: string, value: string, onChange: (v: string) => void,
    focused: boolean, onFocus: () => void, onBlur: () => void,
    placeholder: string, type: InputType) {
    Row() {
      Text(label).fontSize(13).fontColor(this.t().textSec).width(72)
      TextInput({ text: value, placeholder })
        .type(type).fontSize(15).fontColor(this.t().textPri)
        .layoutWeight(1).height(40)
        .backgroundColor(this.t().inputBg).borderRadius(8)
        .padding({ left: 10, right: 10 })
        .onChange(onChange).onFocus(onFocus).onBlur(onBlur)
    }
    .width('100%').padding({ left: 20, right: 20, top: 8 })
  }

  @Builder
  TypeChip(value: string) {
    Text(value).fontSize(12)
      .fontColor(this.type === value ? '#FFFFFF' : this.t().textSec)
      .padding({ left: 10, right: 10, top: 4, bottom: 4 })
      .backgroundColor(this.type === value ? this.t().wood : this.t().cardDark)
      .borderRadius(12)
      .margin({ left: 6 })
      .onClick(() => { this.type = value; })
  }
}
