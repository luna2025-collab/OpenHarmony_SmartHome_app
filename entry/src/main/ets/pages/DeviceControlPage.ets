// pages/DeviceControlPage.ets
// 设备控制面板:根据设备类型显示不同的控制 UI
// 灯(1/2) / 空调(3-7) / 光照传感器(8) / 温湿度传感器(9) / 门锁(10/11)
import { router, promptAction } from '@kit.ArkUI';
import { DeviceApi } from '../api/DeviceApi';
import { CommandApi } from '../api/CommandApi';
import { deviceTypeVisual, getThemeTokens, ThemeTokens } from '../common/DesignTokens';
import { DeviceVO, DeviceDataVO, CommandVO, EnvironmentDataVO } from '../api/ApiTypes';
import { showErrorToast, friendlyErrorMessage } from '../common/NetState';
import { emitDeviceChanged } from '../common/DeviceEvents';

interface ControlNavParams {
  deviceId: number;
  deviceName: string;
  deviceType: string;
  // 2026-07-08: 携带后端 typeId,确保用 deviceTypeVisual(typeId) 找图标
  deviceTypeId: number;
}

@Entry
@Component
export struct DeviceControlPage {
  // 设备信息
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State deviceId: number = 0;
  @State deviceName: string = '设备';
  @State deviceType: string = '';
  @State deviceTypeId: number = 0;
  @State deviceStatus: string = 'off';
  @State commands: CommandVO[] = [];
  // 控制状态
  @State isOperating: boolean = false;
  @State isReading: boolean = false;
  // 传感器数据
  @State sensorData: Record<string, string> = {};
  // 空调状态
  @State acMode: 'cold' | 'warm' | 'fan' = 'cold';
  @State acTemp: number = 24;
  // 格力空调状态
  @State acModeGL: 'cold' | 'warm' | 'fan' = 'cold';
  @State acTempGL: number = 24;
  // UI
  @State loading: boolean = true;
  @State errorMsg: string = '';
  @State lastAction: string = '';
  // 删除状态
  @State isDeleting: boolean = false;
  @State showDeleteMenu: boolean = false;

  private deviceApi = new DeviceApi();
  private commandApi = new CommandApi();

  aboutToAppear() {
    const params = router.getParams() as ControlNavParams | undefined;
    if (params) {
      this.deviceId = params.deviceId;
      this.deviceName = params.deviceName;
      this.deviceType = params.deviceType;
      this.deviceTypeId = Number(params.deviceTypeId) || 0;
    }
    this.loadCommands();
  }

  /** 加载设备的指令列表(后端下发的实际命令) */
  private async loadCommands() {
    this.loading = true;
    try {
      this.commands = await this.commandApi.list(this.deviceId);
    } catch (err) {
      // 加载失败不影响:走硬编码命令
      this.commands = [];
    } finally {
      this.loading = false;
    }
  }

  // ==================== 工具方法 ====================
  private getDeviceCategory(): string {
    const t = (this.deviceType || '').toLowerCase();
    if (t.includes('灯') || t.includes('light') || t.includes('bulb')) return 'light';
    if (t.includes('空调') || t.includes('ac') || t.includes('air')) return 'ac';
    if (t.includes('光照') || t.includes('light_sensor') || t.includes('illuminance')) return 'light_sensor';
    if (t.includes('温湿') || t.includes('sensor') || t.includes('temp')) return 'temp_sensor';
    if (t.includes('门') || t.includes('lock') || t.includes('door')) return 'door';
    if (t.includes('开关') || t.includes('switch')) return 'switch';
    if (t.includes('窗帘') || t.includes('curtain')) return 'curtain';
    if (t.includes('插座') || t.includes('plug')) return 'plug';
    return 'other';
  }

  /** 根据 code 找到命令 id(优先用后端下发的;否则用硬编码映射) */
  private getCommandId(code: string): number {
    // 优先用后端下发的
    for (let i = 0; i < this.commands.length; i++) {
      if (this.commands[i].command === code) {
        return this.commands[i].id;
      }
    }
    // 硬编码兜底
    const map: Record<string, number> = {
      'TURN_ON': 1, 'TURN_OFF': 2,
      'AC_TOGGLE': 3, 'AC_COLD': 4, 'AC_WARM': 5, 'AC_TEMP_UP': 6, 'AC_TEMP_DOWN': 7,
      'READ_LIGHT': 8, 'READ_TEMP_HUMIDITY': 9,
      'DOOR_OPEN': 10, 'DOOR_CLOSE': 11,
      // 窗帘专用:13 打开,15 关闭
      'CURTAIN_OPEN': 12, 'CURTAIN_STOP': 11, 'CURTAIN_CLOSE': 14,
      'AC_TOGGLE_GL': 16, 'AC_COLD_GL': 17, 'AC_WARM_GL': 18, 'AC_TEMP_UP_GL': 19, 'AC_TEMP_DOWN_GL': 20
    };
    return map[code] || 0;
  }
  /** 发送指令(乐观更新本地状态) */
  private async sendCommand(code: string, displayName: string) {
    if (this.isOperating) return;
    const cmdId = this.getCommandId(code);
    if (cmdId <= 0) {
      promptAction.showToast({ message: '指令未配置: ' + code });
      return;
    }
    this.isOperating = true;
    this.lastAction = displayName;
    try {
      const result = await this.deviceApi.control(this.deviceId, cmdId);
      // 乐观更新:根据指令更新状态
      this.applyCommandLocally(code);
      promptAction.showToast({ message: displayName + ' → ' + (result.status || '成功') });
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      showErrorToast('操作失败: ' + msg);
    } finally {
      this.isOperating = false;
    }
  }

  /** 读传感器数据(命令 8/9) */
  private async readSensor(code: string) {
    if (this.isReading) return;
    const cmdId = this.getCommandId(code);
    if (cmdId <= 0) {
      promptAction.showToast({ message: '指令未配置: ' + code });
      return;
    }
    this.isReading = true;
    try {
      const data = await this.deviceApi.getData(this.deviceId, cmdId);
      // data.data 可能是 object,转换为字符串键值对
      const result: Record<string, string> = {};
      const keys = Object.keys(data.data);
      for (let i = 0; i < keys.length; i++) {
        const k = keys[i];
        result[k] = String(data.data[k]);
      }
      this.sensorData = result;
      promptAction.showToast({ message: '数据采集完成' });
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      showErrorToast('采集失败: ' + msg);
    } finally {
      this.isReading = false;
    }
  }

  /**
   * 删除设备(DELETE /devices/{id})
   * 弹窗二次确认 → 调接口 → 通知其他页面刷新 → 返回上一页
   */
  private confirmDelete() {
    if (this.isDeleting || this.deviceId <= 0) return;
    promptAction.showDialog({
      title: '删除设备',
      message: `确定要删除「${this.deviceName}」吗?\n删除后将无法恢复,关联的场景配置也会失效。`,
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '删除', color: this.t().danger }
      ]
    }).then((r) => {
      if (r.index === 1) {
        this.handleDelete();
      }
    });
  }

  private async handleDelete() {
    this.isDeleting = true;
    try {
      await this.deviceApi.remove(this.deviceId);
      promptAction.showToast({ message: '设备已删除' });
      // 通知其他页面刷新
      emitDeviceChanged();
      router.back();
    } catch (err) {
      const raw = err instanceof Error ? err.message : String(err);
      this.errorMsg = friendlyErrorMessage(raw);
    } finally {
      this.isDeleting = false;
    }
  }

  /** 弹出设备操作菜单(标题栏 ···) */
  private openDeviceMenu() {
    if (this.isDeleting) return;
    promptAction.showDialog({
      title: this.deviceName,
      message: '设备操作',
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '删除设备', color: this.t().danger }
      ]
    }).then((r) => {
      if (r.index === 1) {
        this.confirmDelete();
      }
    });
  }

  /** 根据命令更新本地设备状态(乐观更新) */
  private applyCommandLocally(code: string) {
    const cat = this.getDeviceCategory();
    if (cat === 'light') {
      if (code === 'TURN_ON') this.deviceStatus = 'on';
      else if (code === 'TURN_OFF') this.deviceStatus = 'off';
    } else if (cat === 'ac') {
      if (code === 'AC_TOGGLE') {
        this.deviceStatus = this.deviceStatus === 'on' ? 'off' : 'on';
      } else if (code === 'AC_COLD') {
        this.acMode = 'cold';
        this.deviceStatus = 'on';
      } else if (code === 'AC_WARM') {
        this.acMode = 'warm';
        this.deviceStatus = 'on';
      } else if (code === 'AC_TEMP_UP') {
        this.acTemp = Math.min(30, this.acTemp + 1);
      } else if (code === 'AC_TEMP_DOWN') {
        this.acTemp = Math.max(16, this.acTemp - 1);
      }
    } else if (cat === 'door') {
      if (code === 'DOOR_OPEN') this.deviceStatus = 'on';
      else if (code === 'DOOR_CLOSE') this.deviceStatus = 'off';
    } else if (cat === 'curtain') {
      if (code === 'CURTAIN_OPEN') this.deviceStatus = 'on';
      else if (code === 'CURTAIN_CLOSE') this.deviceStatus = 'off';
    } else if (cat === 'switch' || cat === 'plug') {
      if (code === 'TURN_ON') this.deviceStatus = 'on';
      else if (code === 'TURN_OFF') this.deviceStatus = 'off';
    }
    else if (cat === 'gl') {
      if (code === 'AC_TOGGLE_GL') {
        this.deviceStatus = this.deviceStatus === 'on' ? 'off' : 'on';
      } else if (code === 'AC_COLD_GL') {
        this.acModeGL = 'cold';
        this.deviceStatus = 'on';
      } else if (code === 'AC_WARM_GL') {
        this.acModeGL = 'warm';
        this.deviceStatus = 'on';
      } else if (code === 'AC_TEMP_UP_GL') {
        this.acTempGL = Math.min(30, this.acTemp + 1);
      } else if (code === 'AC_TEMP_DOWN_GL') {
        this.acTempGL = Math.max(16, this.acTemp - 1);
      }
    }
  }

  // ==================== UI ====================
  build() {
    Column() {
      this.TitleBarBuilder()
      if (this.loading) {
        Column() {
          LoadingProgress().width(40).height(40).color(this.t().wood)
          Text('加载中…').fontSize(13).fontColor(this.t().textSec).margin({ top: 12 })
        }
        .width('100%').layoutWeight(1)
        .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
      } else {
        Scroll() {
          Column() {
            this.HeaderCardBuilder()
            this.ControlPanelBuilder()
            this.SensorPanelBuilder()
            this.CommandListBuilder()
            this.ActionFooterBuilder()
          }
          .width('100%').padding({ top: 16, bottom: 32 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
      }
    }
    .width('100%').height('100%').backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('‹').fontSize(28).fontColor(this.t().textPri).padding({ right: 8 })
        .onClick(() => { router.back(); })
      Text(this.deviceName).fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        .layoutWeight(1)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      // 状态指示
      Row() {
        Circle({ width: 8, height: 8 })
          .fill(this.deviceStatus === 'on' ? this.t().success : this.t().textTert)
        Text(this.deviceStatus === 'on' ? '运行中' : '已关闭')
          .fontSize(12).fontColor(this.t().textSec).margin({ left: 6 })
      }
      // 更多操作(删除设备)
      Stack({ alignContent: Alignment.Center }) {
        if (this.isDeleting) {
          LoadingProgress().width(20).height(20).color(this.t().wood)
        } else {
          Text('···').fontSize(22).fontColor(this.t().textSec)
            .padding({ left: 12, right: 4 })
            .onClick(() => { this.openDeviceMenu(); })
        }
      }
      .width(40).height(40)
    }
    .width('100%').padding({ left: 18, right: 12, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  HeaderCardBuilder() {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(96).height(96).fill(deviceTypeVisual(this.deviceTypeId, this.deviceType).bg)
        Text(this.deviceStatus === 'on' ? '🔓' : '🔒')
        .fontSize(40).fontColor(this.deviceStatus === 'on' ? '#FFFFFF' : this.t().textSec)
      }
      Text(this.deviceName).fontSize(20).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
        .margin({ top: 14 })
      Text(this.deviceType).fontSize(13).fontColor(this.t().textSec)
        .padding({ left: 12, right: 12, top: 4, bottom: 4 })
        .backgroundColor(this.t().cardDark).borderRadius(10)
        .margin({ top: 8 })
      if (this.lastAction) {
        Text('最近操作: ' + this.lastAction)
          .fontSize(11).fontColor(this.t().textTert)
          .margin({ top: 10 })
      }
    }
    .width('92%').padding({ top: 24, bottom: 24 })
    .borderRadius(20)
    .linearGradient({
      direction: GradientDirection.Top,
      colors: [[this.t().cardWhite, 0.0], [this.t().cardWhiteWarm, 1.0]]
    })
    .margin({ left: 16, right: 16 })
    .alignItems(HorizontalAlign.Center)
    .shadow({ radius: 16, color: this.t().shadowLight, offsetX: 0, offsetY: 4 })
  }

  /** 根据设备类型渲染对应控制面板 */
  @Builder
  ControlPanelBuilder() {
    Column() {
      if (this.getDeviceCategory() === 'light') {
        this.LightPanelBuilder()
      } else if (this.getDeviceCategory() === 'ac') {
        this.ACPanelBuilder()
      }else if (this.getDeviceCategory() === 'gl') {
        this.ACPanelBuilderGL()
      } else if (this.getDeviceCategory() === 'door') {
        this.DoorPanelBuilder()
      } else if (this.getDeviceCategory() === 'curtain') {
        this.CurtainPanelBuilder()
      } else if (this.getDeviceCategory() === 'switch' || this.getDeviceCategory() === 'plug') {
        this.GenericSwitchPanelBuilder()
      } else {
        this.NoControlPanelBuilder()
      }
    }
  }

  /** 灯控制 */
  @Builder
  LightPanelBuilder() {
    Column() {
      Row() {
        Column().width(14).height(2).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        Text('灯控制').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
        Text('  ·  命令 1/2').fontSize(11).fontColor(this.t().textTert)
      }
      .width('100%').padding({ left: 4, top: 20, bottom: 10 })

      Row() {
        this.ControlButton('💡', '开灯', 'TURN_ON', this.t().success, this.deviceStatus === 'on')
        this.ControlButton('🌙', '关灯', 'TURN_OFF', this.t().textSec, this.deviceStatus !== 'on')
      }
      .width('100%')
      .padding({ top: 8 })

      Row() {
        Toggle({ type: ToggleType.Switch, isOn: this.deviceStatus === 'on' })
          .selectedColor(this.t().success)
          .width(56).height(32)
          .onChange((v: boolean) => {
            this.sendCommand(v ? 'TURN_ON' : 'TURN_OFF', v ? '开灯' : '关灯');
          })
        Text('一键开关').fontSize(13).fontColor(this.t().textSec).margin({ left: 12 })
        Blank()
        Text(this.deviceStatus === 'on' ? '当前: 开' : '当前: 关')
          .fontSize(13).fontColor(this.deviceStatus === 'on' ? this.t().success : this.t().textSec)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 16, bottom: 16 })
      .borderRadius(12).backgroundColor(this.t().cardWhite)
      .margin({ top: 8 })
    }
    .width('92%').padding({ top: 4 })
    .margin({ left: 16, right: 16, top: 4 })
  }

  /** 空调控制 */
  @Builder
  ACPanelBuilder() {
    Column() {
      Row() {
        Column().width(14).height(2).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        Text('空调控制').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
        Text('  ·  命令 3-7').fontSize(11).fontColor(this.t().textTert)
      }
      .width('100%').padding({ left: 4, top: 20, bottom: 10 })

      // 开关 + 模式
      Column() {
        Row() {
          Column() {
            Text('电源').fontSize(12).fontColor(this.t().textSec)
            Text(this.deviceStatus === 'on' ? '开' : '关')
              .fontSize(22).fontWeight(FontWeight.Bold)
              .fontColor(this.deviceStatus === 'on' ? this.t().success : this.t().textSec)
              .margin({ top: 4 })
          }
          .layoutWeight(1).alignItems(HorizontalAlign.Center)

          Column() {
            Text('模式').fontSize(12).fontColor(this.t().textSec)
            Text(this.acMode === 'cold' ? '❄ 冷' : '☀ 暖')
              .fontSize(22).fontWeight(FontWeight.Bold)
              .fontColor(this.acMode === 'cold' ? '#3E8FA6' : '#D87A4E')
              .margin({ top: 4 })
          }
          .layoutWeight(1).alignItems(HorizontalAlign.Center)

          Column() {
            Text('设定温度').fontSize(12).fontColor(this.t().textSec)
            Text(this.acTemp + '°')
              .fontSize(22).fontWeight(FontWeight.Bold)
              .fontColor(this.t().wood).margin({ top: 4 })
          }
          .layoutWeight(1).alignItems(HorizontalAlign.Center)
        }
        .width('100%').padding({ top: 20, bottom: 20 })
      }
      .borderRadius(12).backgroundColor(this.t().cardWhite)

      // 开关按钮
      Row() {
        this.ControlButton('⏻', '开关', 'AC_TOGGLE', this.t().wood, this.deviceStatus === 'on')
        this.ControlButton('❄', '制冷', 'AC_COLD', '#3E8FA6', this.acMode === 'cold')
        this.ControlButton('☀', '制暖', 'AC_WARM', '#D87A4E', this.acMode === 'warm')
      }
      .width('100%').margin({ top: 12 })

      // 温度调节
      Row() {
        Button('-')
          .width(64).height(64)
          .fontSize(28).fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .backgroundColor(this.t().wood)
          .borderRadius(32)
          .enabled(!this.isOperating && this.acTemp > 16)
          .onClick(() => { this.sendCommand('AC_TEMP_DOWN', '温度 -1'); })
        Column() {
          Text('调节温度').fontSize(12).fontColor(this.t().textSec)
          Text(this.acTemp + '°C').fontSize(28).fontWeight(FontWeight.Bold)
            .fontColor(this.t().textPri).margin({ top: 4 })
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Center)
        Button('+')
          .width(64).height(64)
          .fontSize(28).fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .backgroundColor(this.t().wood)
          .borderRadius(32)
          .enabled(!this.isOperating && this.acTemp < 30)
          .onClick(() => { this.sendCommand('AC_TEMP_UP', '温度 +1'); })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 16, bottom: 16 })
      .borderRadius(12).backgroundColor(this.t().cardWhite)
      .margin({ top: 12 })
    }
    .width('92%').padding({ top: 4 })
    .margin({ left: 16, right: 16, top: 4 })
  }

  /** 格力空调控制 */
  @Builder
  ACPanelBuilderGL() {
    Column() {
      Row() {
        Column().width(14).height(2).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        Text('空调控制').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
        Text('  ·  命令 3-7').fontSize(11).fontColor(this.t().textTert)
      }
      .width('100%').padding({ left: 4, top: 20, bottom: 10 })

      // 开关 + 模式
      Column() {
        Row() {
          Column() {
            Text('电源').fontSize(12).fontColor(this.t().textSec)
            Text(this.deviceStatus === 'on' ? '开' : '关')
              .fontSize(22).fontWeight(FontWeight.Bold)
              .fontColor(this.deviceStatus === 'on' ? this.t().success : this.t().textSec)
              .margin({ top: 4 })
          }
          .layoutWeight(1).alignItems(HorizontalAlign.Center)

          Column() {
            Text('模式').fontSize(12).fontColor(this.t().textSec)
            Text(this.acModeGL === 'cold' ? '❄ 冷' : '☀ 暖')
              .fontSize(22).fontWeight(FontWeight.Bold)
              .fontColor(this.acModeGL === 'cold' ? '#3E8FA6' : '#D87A4E')
              .margin({ top: 4 })
          }
          .layoutWeight(1).alignItems(HorizontalAlign.Center)

          Column() {
            Text('设定温度').fontSize(12).fontColor(this.t().textSec)
            Text(this.acTemp + '°')
              .fontSize(22).fontWeight(FontWeight.Bold)
              .fontColor(this.t().wood).margin({ top: 4 })
          }
          .layoutWeight(1).alignItems(HorizontalAlign.Center)
        }
        .width('100%').padding({ top: 20, bottom: 20 })
      }
      .borderRadius(12).backgroundColor(this.t().cardWhite)

      // 开关按钮
      Row() {
        this.ControlButton('⏻', '开关', 'AC_TOGGLE', this.t().wood, this.deviceStatus === 'on')
        this.ControlButton('❄', '制冷', 'AC_COLD', '#3E8FA6', this.acMode === 'cold')
        this.ControlButton('☀', '制暖', 'AC_WARM', '#D87A4E', this.acMode === 'warm')
      }
      .width('100%').margin({ top: 12 })

      // 温度调节
      Row() {
        Button('-')
          .width(64).height(64)
          .fontSize(28).fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .backgroundColor(this.t().wood)
          .borderRadius(32)
          .enabled(!this.isOperating && this.acTemp > 16)
          .onClick(() => { this.sendCommand('AC_TEMP_DOWN_GL', '温度 -1'); })
        Column() {
          Text('调节温度').fontSize(12).fontColor(this.t().textSec)
          Text(this.acTemp + '°C').fontSize(28).fontWeight(FontWeight.Bold)
            .fontColor(this.t().textPri).margin({ top: 4 })
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Center)
        Button('+')
          .width(64).height(64)
          .fontSize(28).fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .backgroundColor(this.t().wood)
          .borderRadius(32)
          .enabled(!this.isOperating && this.acTemp < 30)
          .onClick(() => { this.sendCommand('AC_TEMP_UP', '温度 +1'); })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 16, bottom: 16 })
      .borderRadius(12).backgroundColor(this.t().cardWhite)
      .margin({ top: 12 })
    }
    .width('92%').padding({ top: 4 })
    .margin({ left: 16, right: 16, top: 4 })
  }

  /** 门锁控制 */
  @Builder
  DoorPanelBuilder() {
    Column() {
      Row() {
        Column().width(14).height(2).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        Text('门锁控制').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
        Text('  ·  命令 10/11').fontSize(11).fontColor(this.t().textTert)
      }
      .width('100%').padding({ left: 4, top: 20, bottom: 10 })

      Row() {
        Column() {
          Stack({ alignContent: Alignment.Center }) {
            Circle().width(80).height(80).fill(this.deviceStatus === 'on' ? this.t().success : this.t().cardDark)
            Image(this.deviceStatus === 'on' ? deviceTypeVisual(6, 'LOCK').iconOn : deviceTypeVisual(6, 'LOCK').iconOff)
              .width(48).height(48)
              .fillColor(this.deviceStatus === 'on' ? '#FFFFFF' : this.t().textSec)
          }
          Text(this.deviceStatus === 'on' ? '已开锁' : '已上锁')
            .fontSize(15).fontWeight(FontWeight.Medium)
            .fontColor(this.deviceStatus === 'on' ? this.t().success : this.t().textSec)
            .margin({ top: 12 })
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Center)
        .padding({ top: 20, bottom: 20 })
      }
      .borderRadius(12).backgroundColor(this.t().cardWhite)

      Row() {
        this.ControlButton('🔓', '开门', 'DOOR_OPEN', this.t().success, this.deviceStatus === 'on')
        this.ControlButton('🔒', '关门', 'DOOR_CLOSE', this.t().textSec, this.deviceStatus !== 'on')
      }
      .width('100%').margin({ top: 12 })
    }
    .width('92%').padding({ top: 4 })
    .margin({ left: 16, right: 16, top: 4 })
  }

  /** 通用开关型(插座) */
  @Builder
  GenericSwitchPanelBuilder() {
    Column() {
      Row() {
        Column().width(14).height(2).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        Text('开关控制').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
        Text('  ·  命令 1/2').fontSize(11).fontColor(this.t().textTert)
      }
      .width('100%').padding({ left: 4, top: 20, bottom: 10 })

      Row() {
        this.ControlButton('关', '关闭', 'TURN_OFF', this.t().textSec, this.deviceStatus !== 'on')
      }
      .width('100%').padding({ top: 8 })
    }
    .width('92%').padding({ top: 4 })
    .margin({ left: 16, right: 16, top: 4 })
  }

  /** 窗帘控制(命令 13 打开, 15 关闭) */
  @Builder
  CurtainPanelBuilder() {
    Column() {
      Row() {
        Column().width(14).height(2).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        Text('窗帘控制').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
        Text('  ·  命令 14/16').fontSize(11).fontColor(this.t().textTert)
      }
      .width('100%').padding({ left: 4, top: 20, bottom: 10 })

      // 当前状态
      Row() {
        Text('当前状态').fontSize(13).fontColor(this.t().textSec)
        Blank()
        Text(this.deviceStatus === 'on' ? '已打开' : (this.deviceStatus === 'off' ? '已关闭' : '未知'))
          .fontSize(13).fontColor(this.deviceStatus === 'on' ? this.t().success : this.t().textPri)
          .fontWeight(FontWeight.Medium)
      }
      .width('100%').padding({ left: 4, right: 4, top: 4, bottom: 10 })

      // 打开 / 停止 / 关闭 三个按钮
      Row() {
        this.ControlButton('🪟', '打开', 'CURTAIN_OPEN', this.t().success, this.deviceStatus === 'on')
        this.ControlButton('🌙', '关闭', 'CURTAIN_CLOSE', this.t().textSec, this.deviceStatus === 'off')
      }
      .width('100%').padding({ top: 8 })
    }
    .width('92%').padding({ top: 4 })
    .margin({ left: 16, right: 16, top: 4 })
  }

  @Builder
  NoControlPanelBuilder() {
    Column() {
      Text('该设备类型暂未提供快捷控制')
        .fontSize(13).fontColor(this.t().textSec)
        .padding({ top: 16, bottom: 16 })
        .width('100%').textAlign(TextAlign.Center)
    }
    .width('92%').borderRadius(12).backgroundColor(this.t().cardWhite)
    .margin({ left: 16, right: 16, top: 16 })
  }

  /** 通用控制按钮(2/3 列布局) — 用 SVG 取代 emoji
   *  typeCode 用于从 deviceVisual 拿对应的 *_1/*_2 图标
   *  isActive 时显示 iconOn(白色),否则显示 iconOff(灰色) */
  @Builder
  ControlButton(icon: string, label: string, code: string, color: string, isActive: boolean) {
    Column() {
      Text(icon)
      .fontSize(28)
      .width('100%').height(64)
      .backgroundColor(isActive ? color : this.t().cardDark)
      .borderRadius(12)
      .textAlign(TextAlign.Center)
      .fontColor(isActive ? '#FFFFFF' : this.t().textSec)
      Text(label).fontSize(12).fontColor(this.t().textPri).margin({ top: 6 })
    }
    .layoutWeight(1)
    .padding({ left: 4, right: 4, top: 4, bottom: 4 })
    .opacity(this.isOperating ? 0.5 : 1)
    .onClick(() => { this.sendCommand(code, label); })
  }

  /** 传感器面板(仅传感器类型) */
  @Builder
  SensorPanelBuilder() {
    if (this.getDeviceCategory() !== 'light_sensor' && this.getDeviceCategory() !== 'temp_sensor') {
      // 非传感器类型,渲染空内容占位
    } else {
      this.SensorContentBuilder()
    }
  }

  @Builder
  SensorContentBuilder() {
    Column() {
      Row() {
        Column().width(14).height(2).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        Text('传感器数据').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
        Text('  ·  命令 8/9').fontSize(11).fontColor(this.t().textTert)
      }
      .width('100%').padding({ left: 4, top: 20, bottom: 10 })

      // 数据展示
      if (this.sensorData && Object.keys(this.sensorData).length > 0) {
        Column() {
          ForEach(this.getSensorEntries(), (e: [string, string]) => {
            Row() {
              Text(this.formatSensorKey(e[0])).fontSize(14).fontColor(this.t().textSec).layoutWeight(1)
              Text(this.formatSensorValue(e[0], e[1])).fontSize(20).fontWeight(FontWeight.Bold)
                .fontColor(this.t().textPri)
            }
            .width('100%').padding({ top: 12, bottom: 12 })
            if (this.getSensorEntries().indexOf(e) < this.getSensorEntries().length - 1) {
              Row().width('100%').height(0.5).backgroundColor(this.t().border)
            }
          }, (e: [string, string]) => e[0])
        }
        .width('100%').padding({ left: 16, right: 16, top: 4, bottom: 4 })
        .borderRadius(12).backgroundColor(this.t().cardWhite)
      } else {
        Row() {
          Text('点击下方按钮采集最新数据').fontSize(12).fontColor(this.t().textTert)
        }
        .width('100%').padding({ top: 30, bottom: 30 })
        .justifyContent(FlexAlign.Center)
        .borderRadius(12).backgroundColor(this.t().cardWhite)
      }

      // 采集按钮
      Button(this.isReading ? '采集中…' : '🔄  采集数据')
        .width('100%').height(46)
        .fontSize(15).fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
        .backgroundColor(this.isReading ? this.t().woodSoft : this.t().wood)
        .borderRadius(23)
        .margin({ top: 12 })
        .enabled(!this.isReading)
        .onClick(() => {
          this.readSensor(this.getDeviceCategory() === 'light_sensor' ? 'READ_LIGHT' : 'READ_TEMP_HUMIDITY');
        })
    }
    .width('92%').padding({ top: 4 })
    .margin({ left: 16, right: 16, top: 4 })
  }

  /** 传感器数据条目(用于 ForEach) */
  private getSensorEntries(): Array<[string, string]> {
    const entries: Array<[string, string]> = [];
    const keys = Object.keys(this.sensorData);
    for (let i = 0; i < keys.length; i++) {
      entries.push([keys[i], this.sensorData[keys[i]]]);
    }
    return entries;
  }

  /** 传感器 key 美化 */
  private formatSensorKey(k: string): string {
    const lower = k.toLowerCase();
    if (lower.includes('light') || lower.includes('光照') || lower.includes('lux') || lower.includes('illuminance')) {
      return '光照强度';
    }
    if (lower.includes('temp') || lower.includes('温度')) return '温度';
    if (lower.includes('humid') || lower.includes('湿度')) return '湿度';
    return k;
  }

  /** 传感器 value 美化 */
  private formatSensorValue(k: string, v: string): string {
    const lower = k.toLowerCase();
    if (lower.includes('light') || lower.includes('光照') || lower.includes('illuminance')) {
      return v + ' lux';
    }
    if (lower.includes('temp') || lower.includes('温度')) {
      return v + ' °C';
    }
    if (lower.includes('humid') || lower.includes('湿度')) {
      return v + ' %';
    }
    return v;
  }

  /** 完整指令列表(给开发者/调试用) */
  @Builder
  CommandListBuilder() {
    if (this.commands.length > 0) {
      this.CommandListContentBuilder()
    }
  }

  @Builder
  CommandListContentBuilder() {
    Column() {
      Row() {
        Column().width(14).height(2).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        Text(`设备指令(${this.commands.length})`).fontSize(15).fontWeight(FontWeight.Bold)
          .fontColor(this.t().textPri)
      }
      .width('100%').padding({ left: 4, top: 20, bottom: 10 })

      Column() {
        ForEach(this.commands, (cmd: CommandVO, idx: number) => {
          Column() {
            Row() {
              Column() {
                Text(cmd.description || cmd.command).fontSize(14).fontWeight(FontWeight.Medium)
                  .fontColor(this.t().textPri)
                Row() {
                  Text(cmd.command).fontSize(11).fontColor(this.t().textSec)
                  Text('  →  ' + (cmd.resultStatus || '?')).fontSize(11).fontColor(this.t().wood)
                }
                .margin({ top: 3 })
              }
              .alignItems(HorizontalAlign.Start).layoutWeight(1)
              Button('执行')
                .height(28).fontSize(12)
                .fontColor('#FFFFFF')
                .backgroundColor(this.t().wood).borderRadius(14)
                .padding({ left: 12, right: 12 })
                .onClick(() => { this.runCommandById(cmd); })
            }
            .width('100%')
            if (idx < this.commands.length - 1) {
              Row().width('100%').height(0.5).backgroundColor(this.t().border).margin({ top: 10 })
            }
          }
          .padding({ top: 12, bottom: 12 })
        }, (cmd: CommandVO) => `cmd_${cmd.id}`)
      }
      .width('100%').padding({ left: 16, right: 16 })
      .borderRadius(12).backgroundColor(this.t().cardWhite)
    }
    .width('92%').padding({ top: 4 })
    .margin({ left: 16, right: 16, top: 4 })
  }

  /** 直接通过指令 id 执行 */
  private async runCommandById(cmd: CommandVO) {
    if (this.isOperating) return;
    this.isOperating = true;
    this.lastAction = cmd.description || cmd.command;
    try {
      await this.deviceApi.control(this.deviceId, cmd.id);
      promptAction.showToast({ message: '已执行' });
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      showErrorToast('执行失败: ' + msg);
    } finally {
      this.isOperating = false;
    }
  }

  /** 底部信息 */
  @Builder
  ActionFooterBuilder() {
    Column() {
      Row() {
        Text('设备 ID').fontSize(11).fontColor(this.t().textTert)
        Text('#' + this.deviceId.toString()).fontSize(11).fontColor(this.t().textSec)
        Blank()
        Text('可用指令').fontSize(11).fontColor(this.t().textTert)
        Text(this.commands.length + ' 个').fontSize(11).fontColor(this.t().textSec)
      }
      .width('100%').padding({ left: 4, right: 4, top: 24, bottom: 4 })
    }
    .width('92%').margin({ left: 16, right: 16 })
  }
}
