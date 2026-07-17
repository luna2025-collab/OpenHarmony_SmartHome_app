// pages/DeviceDetailPage.ets
// 设备详情与精细控制(传感器/指令)
import { router, promptAction } from '@kit.ArkUI';
import { DeviceApi } from '../api/DeviceApi';
import { CommandApi } from '../api/CommandApi';
import { deviceVisual, deviceTypeLabel, getThemeTokens, ThemeTokens } from '../common/DesignTokens';
import { DeviceVO, CommandVO, DeviceDataVO } from '../api/ApiTypes';

interface DetailParams {
  deviceId?: number;
  deviceName?: string;
  deviceType?: string;
}

@Entry
@Component
struct DeviceDetailPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State deviceId: number = 0;
  @State deviceName: string = '设备';
  @State deviceType: string = '';
  @State device: DeviceVO | null = null;
  @State commands: CommandVO[] = [];
  @State sensorData: Record<string, string | number | boolean> | null = null;
  @State isLoading: boolean = true;
  @State isExecuting: boolean = false;
  private deviceApi = new DeviceApi();
  private commandApi = new CommandApi();

  aboutToAppear() {
    const params = router.getParams() as DetailParams | undefined;
    if (params) {
      this.deviceId = Number(params.deviceId) || 0;
      this.deviceName = String(params.deviceName ?? '设备');
      this.deviceType = String(params.deviceType ?? '');
    }
    this.loadAll();
  }

  private async loadAll() {
    this.isLoading = true;
    try {
      // 这里只使用 commands,因为 deviceVO 列表是按房间/家庭拉取
      this.commands = await this.commandApi.list(this.deviceId).catch(() => [] as CommandVO[]);
    } catch (err) {
      console.error(`DeviceDetailPage: 加载失败 - ${JSON.stringify(err)}`);
    } finally {
      this.isLoading = false;
    }
  }

  private async runCommand(cmd: CommandVO) {
    this.isExecuting = true;
    try {
      const result = await this.deviceApi.control(this.deviceId, cmd.id);
      promptAction.showToast({
        message: `${cmd.description || cmd.command} → ${result.status}`
      });
      // 传感器类设备重新拉取数据
      if (this.sensorData !== null) {
        this.refreshSensor(cmd.id);
      }
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
    } finally {
      this.isExecuting = false;
    }
  }

  private async refreshSensor(commandId: number) {
    try {
      const data: DeviceDataVO = await this.deviceApi.getData(this.deviceId, commandId);
      this.sensorData = data.data;
    } catch (err) {
      console.error(`DeviceDetailPage: 读取数据失败 - ${JSON.stringify(err)}`);
    }
    try {
      const data: DeviceDataVO = await this.deviceApi.getElectricityMeter(this.deviceId, commandId);
      this.sensorData = data.data;
    } catch (err) {
      console.error(`DeviceDetailPage: 读取数据失败 - ${JSON.stringify(err)}`);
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
            this.HeaderBuilder()
            if (this.sensorData) this.SensorPanelBuilder()
            this.CommandListBuilder()
          }
          .width('100%').padding({ top: 16, bottom: 32 })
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
      Text(this.deviceName).fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  HeaderBuilder() {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(88).height(88).fill(deviceVisual(this.deviceType).bg)
        Image(this.device && this.device.status === 'on' ? deviceVisual(this.deviceType).iconOn : deviceVisual(this.deviceType).iconOff)
          .width(50).height(50).fillColor(this.t().textPri)
      }
      Text(this.deviceName).fontSize(20).fontWeight(FontWeight.Bold)
        .fontColor(this.t().textPri).margin({ top: 12 })
      Text(deviceTypeLabel(this.deviceType)).fontSize(12).fontColor(this.t().textSec)
        .padding({ left: 10, right: 10, top: 3, bottom: 3 })
        .backgroundColor(this.t().cardDark).borderRadius(10)
        .margin({ top: 6 })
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

  @Builder
  SensorPanelBuilder() {
    if (this.sensorData) {
      Column() {
        Row() {
          Column().width(14).height(2).backgroundColor(this.t().gold)
            .borderRadius(1).margin({ right: 8 })
          Text('实时数据').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.t().textPri).letterSpacing(1)
        }
        .width('100%').padding({ left: 4, bottom: 10 })

        Column() {
          ForEach(this.getSensorEntries(), (entry: [string, string]) => {
            Row() {
              Text(entry[0]).fontSize(14).fontColor(this.t().textSec).layoutWeight(1)
              Text(entry[1]).fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
            }
            .width('100%').padding({ top: 8, bottom: 8 })
          }, (entry: [string, string]) => entry[0])
        }
        .width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
        .borderRadius(16).backgroundColor(this.t().cardWhite)
      }
      .width('92%').margin({ left: 16, right: 16, top: 12 })
    }
  }

  private getSensorEntries(): Array<[string, string]> {
    if (!this.sensorData) return [];
    const entries: Array<[string, string]> = [];
    const keys = Object.keys(this.sensorData);
    for (let i = 0; i < keys.length; i++) {
      const k = keys[i];
      const v = this.sensorData[k];
      entries.push([k, String(v)]);
    }
    return entries;
  }

  @Builder
  CommandListBuilder() {
    Column() {
      Row() {
        Column().width(14).height(2).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        Text('可执行指令').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.t().textPri).letterSpacing(1)
        Blank()
        Text(this.isExecuting ? '执行中…' : '').fontSize(12).fontColor(this.t().wood)
      }
      .width('100%').padding({ left: 4, top: 16, bottom: 10 })

      if (this.commands.length === 0) {
        Column() {
          Text('🎮').fontSize(40).opacity(0.5)
          Text('暂无可用指令').fontSize(13).fontColor(this.t().textSec).margin({ top: 8 })
          Text('请联系房主添加设备指令').fontSize(12).fontColor(this.t().textTert).margin({ top: 4 })
        }
        .width('100%').padding(30)
        .alignItems(HorizontalAlign.Center)
      } else {
        ForEach(this.commands, (cmd: CommandVO, idx: number) => {
          this.CommandCardBuilder(cmd, idx === this.commands.length - 1)
        }, (cmd: CommandVO) => `c_${cmd.id}`)
      }
    }
    .width('92%').borderRadius(16)
    .backgroundColor(this.t().cardWhite)
    .padding({ top: 14, bottom: 6 })
    .margin({ left: 16, right: 16, top: 12 })
  }

  @Builder
  CommandCardBuilder(cmd: CommandVO, isLast: boolean) {
    Row() {
      Column() {
        Text(cmd.description || cmd.command).fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Text(`code: ${cmd.command} → ${cmd.resultStatus || '?'}`)
          .fontSize(11).fontColor(this.t().textSec).margin({ top: 3 })
      }
      .alignItems(HorizontalAlign.Start).layoutWeight(1)
      Button('执行')
        .height(32).fontSize(12)
        .fontColor('#FFFFFF')
        .backgroundColor(this.t().wood)
        .borderRadius(16)
        .padding({ left: 14, right: 14 })
        .enabled(!this.isExecuting)
        .onClick(() => { this.runCommand(cmd); })
    }
    .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
    if (!isLast) {
      Row().width('100%').height(0.5).backgroundColor(this.t().border).margin({ left: 16, right: 16 })
    }
  }
}
