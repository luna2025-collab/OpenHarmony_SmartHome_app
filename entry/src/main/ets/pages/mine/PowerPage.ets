// pages/mine/PowerPage.ets
// 本月用电量:电能表接入 + 本地缓存 + 趋势图 + 历史列表
// 2026-07-10:
//   - 请求:GET /devices/{deviceId}/data/{commandId}(后端响应字段为 sensorData)
//   - 缓存:每次成功读数写入 relationalStore(power_meter.db)
//   - 可视化:Canvas 自绘趋势图;顶部当前值 + 统计;底部历史列表
import { router, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { DeviceApi } from '../../api/DeviceApi';
import { getThemeTokens, ThemeTokens } from '../../common/DesignTokens';
import { PowerDb, PowerReading } from '../../common/PowerDb';
import { showErrorToast, friendlyErrorMessage } from '../../common/NetState';

// 电能表相关 ID(可后续改为从设置/家庭设备列表读取)
const POWER_DEVICE_ID: number = 10;       // 单相电子式电能表 deviceId
const POWER_COMMAND_ID: number = 21;      // 读用电量指令 commandId
const CHART_LIMIT: number = 30;           // 趋势图最多展示的点数

/** 图表上要绘制的点(便于重绘) */
interface ChartPoint {
  x: number;
  y: number;
  energy: number;
  ts: number;
}

@Entry
@Component
struct PowerPage {
  // ---- 数据 ----
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State readings: PowerReading[] = [];        // 数据库读出的最新 N 条
  @State currentEnergy: number = 0;            // 当前最新值
  @State currentDeviceName: string = '电能表';
  @State lastCrcOk: boolean = true;
  @State lastUpdateAt: number = 0;
  // ---- UI 状态 ----
  @State isLoading: boolean = true;
  @State isReading: boolean = false;
  @State errorMsg: string = '';
  @State chartWidth: number = 0;
  @State chartHeight: number = 220;
  // 图表数据(派生)
  @State chartPoints: ChartPoint[] = [];

  private deviceApi = new DeviceApi();
  private canvasCtx: CanvasRenderingContext2D =
    new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private chartContext: CanvasRenderingContext2D =
    new CanvasRenderingContext2D(new RenderingContextSettings(true));

  aboutToAppear() {
    this.loadFromCache();
  }

  // ==================== 数据加载 ====================

  /** 从本地数据库读取历史并刷新 UI */
  private async loadFromCache() {
    this.isLoading = true;
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const list = await PowerDb.listRecent(ctx, CHART_LIMIT);
      // 倒序读出 → 按时序正序排列,便于绘图
      const ordered = list.slice().sort((a, b) => a.timestamp - b.timestamp);
      this.readings = ordered;
      if (ordered.length > 0) {
        const last = ordered[ordered.length - 1];
        this.currentEnergy = last.energy;
        this.currentDeviceName = last.deviceName || '电能表';
        this.lastCrcOk = last.crcOk;
        this.lastUpdateAt = last.timestamp;
      }
      this.rebuildChart();
    } catch (e) {
      console.error(`PowerPage: 读取本地缓存失败 - ${JSON.stringify(e)}`);
    } finally {
      this.isLoading = false;
    }
  }

  /** 调用后端读取最新用电量,写入缓存,刷新列表 */
  private async fetchAndStore() {
    if (this.isReading) return;
    this.isReading = true;
    this.errorMsg = '';
    try {
      const resp = await this.deviceApi.getData(POWER_DEVICE_ID, POWER_COMMAND_ID);
      // 兼容两种返回结构:
      //   1) 后端文档:{ deviceId, deviceName, sensorData:{crcOk,energy} }
      //   2) 通用结构:{ deviceId, deviceName, data:{crcOk,energy} }
      const raw: Record<string, Object> = (resp as Object) as Record<string, Object>;
      const sensorAnyRaw: Object | null =
        (raw['sensorData'] !== undefined && raw['sensorData'] !== null)
          ? (raw['sensorData'] as Object)
          : ((raw['data'] !== undefined && raw['data'] !== null)
              ? (raw['data'] as Object) : null);
      const sensor: Record<string, string | number | boolean> =
        sensorAnyRaw === null
          ? {}
          : (sensorAnyRaw as Record<string, string | number | boolean>);

      const energyNum = Number(sensor['energy']);
      const crc = sensor['crcOk'];
      if (isNaN(energyNum)) {
        throw new Error('返回数据缺少 energy 字段');
      }
      const deviceName = String(raw['deviceName'] ?? '电能表');
      const deviceId = Number(raw['deviceId'] ?? POWER_DEVICE_ID);
      const crcOk: boolean = crc === true || crc === 1 || String(crc) === 'true';

      // 写入本地数据库
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await PowerDb.insertReading(ctx, deviceId, deviceName, energyNum, crcOk);

      // 刷新 UI
      this.currentEnergy = energyNum;
      this.currentDeviceName = deviceName;
      this.lastCrcOk = crcOk;
      this.lastUpdateAt = Date.now();
      await this.loadFromCache();
      promptAction.showToast({ message: '已刷新用电量' });
    } catch (e) {
      const raw = e instanceof Error ? e.message : String(e);
      const msg = friendlyErrorMessage(raw);
      this.errorMsg = msg;
      showErrorToast('读取用电量失败:' + msg);
    } finally {
      this.isReading = false;
    }
  }

  /** 清空缓存(带二次确认) */
  private clearCacheWithConfirm() {
    promptAction.showDialog({
      title: '清空用电记录',
      message: '将删除本地所有用电历史记录,不可恢复。继续吗?',
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '清空', color: this.t().danger }
      ]
    }).then(async (r) => {
      if (r.index === 1) {
        const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
        await PowerDb.clear(ctx);
        await this.loadFromCache();
        promptAction.showToast({ message: '已清空' });
      }
    });
  }

  // ==================== 图表绘制 ====================

  /** 重新计算绘图坐标 */
  private rebuildChart() {
    const data = this.readings;
    const pts: ChartPoint[] = [];
    if (data.length < 2) {
      this.chartPoints = pts;
      return;
    }
    // 能量范围,留 10% 上下空白
    let minE = Infinity;
    let maxE = -Infinity;
    for (let i = 0; i < data.length; i++) {
      if (data[i].energy < minE) minE = data[i].energy;
      if (data[i].energy > maxE) maxE = data[i].energy;
    }
    const range = (maxE - minE) || 1;
    minE = minE - range * 0.1;
    maxE = maxE + range * 0.1;
    const eSpan = (maxE - minE) || 1;

    // 用容器宽度计算(用 @State 存,绘制时再读)
    const w = this.chartWidth > 0 ? this.chartWidth : 320;
    const h = this.chartHeight;
    const padL = 36;
    const padR = 12;
    const padT = 16;
    const padB = 28;
    const plotW = w - padL - padR;
    const plotH = h - padT - padB;

    for (let i = 0; i < data.length; i++) {
      const x = padL + (data.length === 1 ? plotW / 2 : (i / (data.length - 1)) * plotW);
      const ratio = (data[i].energy - minE) / eSpan;
      const y = padT + (1 - ratio) * plotH;
      pts.push({ x: x, y: y, energy: data[i].energy, ts: data[i].timestamp });
    }
    this.chartPoints = pts;
    // 触发 Canvas 重绘
    setTimeout(() => { this.drawChart(minE, maxE, data); }, 0);
  }

  /** Canvas 绘制 */
  private drawChart(minE: number, maxE: number, data: PowerReading[]) {
    const ctx = this.canvasCtx;
    if (!ctx) return;
    const w = this.chartWidth > 0 ? this.chartWidth : 320;
    const h = this.chartHeight;
    ctx.reset();
    // 背景
    ctx.fillStyle = '#FFFFFF';
    ctx.fillRect(0, 0, w, h);

    const padL = 36;
    const padR = 12;
    const padT = 16;
    const padB = 28;
    const plotW = w - padL - padR;
    const plotH = h - padT - padB;

    // 网格
    ctx.strokeStyle = '#EFEBE4';
    ctx.lineWidth = 1;
    for (let i = 0; i <= 4; i++) {
      const y = padT + (i / 4) * plotH;
      ctx.beginPath();
      ctx.moveTo(padL, y);
      ctx.lineTo(w - padR, y);
      ctx.stroke();
    }

    // Y 轴刻度
    ctx.fillStyle = '#8C7F70';
    ctx.font = '20px sans-serif';
    for (let i = 0; i <= 4; i++) {
      const ratio = 1 - i / 4;
      const rawValue = minE + ratio * (maxE - minE);
      const value = (isNaN(rawValue) || !isFinite(rawValue)) ? 0 : rawValue;
      const y = padT + (i / 4) * plotH;
      ctx.fillText(this.fmtKwh(value), 4, y + 6);
    }

    // X 轴:首尾时间
    if (data.length > 0) {
      const first = data[0];
      const last = data[data.length - 1];
      ctx.fillStyle = '#B8AC9C';
      ctx.font = '20px sans-serif';
      ctx.fillText(this.formatTimeShort(first.timestamp), padL, h - 6);
      const lastText = this.formatTimeShort(last.timestamp);
      ctx.fillText(lastText, w - padR - 60, h - 6);
    }

    // 数据线
    if (this.chartPoints.length >= 2) {
      // 渐变填充
      ctx.beginPath();
      ctx.moveTo(this.chartPoints[0].x, padT + plotH);
      for (let i = 0; i < this.chartPoints.length; i++) {
        ctx.lineTo(this.chartPoints[i].x, this.chartPoints[i].y);
      }
      ctx.lineTo(this.chartPoints[this.chartPoints.length - 1].x, padT + plotH);
      ctx.closePath();
      const grad = ctx.createLinearGradient(0, padT, 0, padT + plotH);
      grad.addColorStop(0, 'rgba(166, 124, 82, 0.28)');
      grad.addColorStop(1, 'rgba(166, 124, 82, 0.02)');
      ctx.fillStyle = grad;
      ctx.fill();

      // 折线
      ctx.beginPath();
      ctx.strokeStyle = '#A67C52';
      ctx.lineWidth = 2.5;
      ctx.lineJoin = 'round';
      for (let i = 0; i < this.chartPoints.length; i++) {
        if (i === 0) ctx.moveTo(this.chartPoints[i].x, this.chartPoints[i].y);
        else ctx.lineTo(this.chartPoints[i].x, this.chartPoints[i].y);
      }
      ctx.stroke();

      // 数据点
      for (let i = 0; i < this.chartPoints.length; i++) {
        const p = this.chartPoints[i];
        ctx.beginPath();
        ctx.fillStyle = i === this.chartPoints.length - 1 ? '#C9A876' : '#A67C52';
        ctx.arc(p.x, p.y, i === this.chartPoints.length - 1 ? 6 : 3.5, 0, Math.PI * 2);
        ctx.fill();
        if (i === this.chartPoints.length - 1) {
          ctx.strokeStyle = '#FFFFFF';
          ctx.lineWidth = 2;
          ctx.stroke();
        }
      }
    } else {
      ctx.fillStyle = '#B8AC9C';
      ctx.font = '24px sans-serif';
      ctx.fillText('记录少于 2 条,无法绘制趋势', padL, h / 2);
    }
  }

  // ==================== 辅助 ====================

  private formatTimeShort(ms: number): string {
    const d = new Date(ms);
    const M = d.getMonth() + 1;
    const D = d.getDate();
    const h = d.getHours();
    const m = d.getMinutes();
    return `${M}/${D} ${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}`;
  }

  private formatTimeFull(ms: number): string {
    const d = new Date(ms);
    const pad = (n: number): string => String(n).padStart(2, '0');
    return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
  }

  /** 安全格式化数值:undefined / NaN / Infinity 都显示为 0.00 */
  private fmtKwh(n: number | undefined | null): string {
    if (n === undefined || n === null || isNaN(n) || !isFinite(n)) return '0.00';
    return n.toFixed(2);
  }

  /** 本月已用电量(kWh):本月最大 - 本月初 */
  private monthUsage(): number {
    if (!this.readings || this.readings.length === 0) return 0;
    const now = new Date();
    const monthStart = new Date(now.getFullYear(), now.getMonth(), 1).getTime();
    const monthData = this.readings.filter(r => r.timestamp >= monthStart);
    if (monthData.length === 0) return 0;
    let minE = Infinity;
    let maxE = -Infinity;
    for (let i = 0; i < monthData.length; i++) {
      if (monthData[i].energy < minE) minE = monthData[i].energy;
      if (monthData[i].energy > maxE) maxE = monthData[i].energy;
    }
    const v = maxE - minE;
    if (isNaN(v) || !isFinite(v)) return 0;
    return Math.max(0, v);
  }

  /** 今日已用电量(kWh):今日最大 - 今晨最小 */
  private todayUsage(): number {
    if (!this.readings || this.readings.length === 0) return 0;
    const now = new Date();
    const dayStart = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
    const dayData = this.readings.filter(r => r.timestamp >= dayStart);
    if (dayData.length === 0) return 0;
    let minE = Infinity;
    let maxE = -Infinity;
    for (let i = 0; i < dayData.length; i++) {
      if (dayData[i].energy < minE) minE = dayData[i].energy;
      if (dayData[i].energy > maxE) maxE = dayData[i].energy;
    }
    const v = maxE - minE;
    if (isNaN(v) || !isFinite(v)) return 0;
    return Math.max(0, v);
  }

  // ==================== UI ====================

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
            this.CurrentCardBuilder()
            this.StatsRowBuilder()
            this.ChartCardBuilder()
            this.HistoryCardBuilder()
            this.ActionRowBuilder()
            if (this.errorMsg) {
              Row() {
                Text('⚠').fontSize(12).fontColor(this.t().danger)
                Text(this.errorMsg).fontSize(12).fontColor(this.t().danger).margin({ left: 6 })
                  .layoutWeight(1)
              }
              .width('100%').padding({ left: 28, right: 28, top: 4 })
            }
            Blank().height(24)
          }
          .width('100%').padding({ top: 14, bottom: 8 })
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
      Text('本月用电量').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        .layoutWeight(1)
      Text(this.isReading ? '读取中…' : '🔄 刷新')
        .fontSize(13).fontColor(this.isReading ? this.t().textTert : this.t().wood)
        .padding({ left: 10, right: 4 })
        .onClick(() => { if (!this.isReading) this.fetchAndStore(); })
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  CurrentCardBuilder() {
    Column() {
      Row() {
        Stack({ alignContent: Alignment.Center }) {
          Circle().width(48).height(48).fill(this.t().woodLight)
          Text('⚡').fontSize(24)
        }
        Column() {
          Text(this.currentDeviceName).fontSize(13).fontColor(this.t().textSec)
          Row() {
            Text(this.fmtKwh(this.currentEnergy))
              .fontSize(36).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
              .letterSpacing(0.5)
            Text(' kWh').fontSize(15).fontColor(this.t().textSec).margin({ top: 16, left: 2 })
          }
          Row() {
            Text('CRC: ')
              .fontSize(11).fontColor(this.t().textTert)
            Text(this.lastCrcOk ? '正常 ✓' : '异常 ✗')
              .fontSize(11).fontColor(this.lastCrcOk ? this.t().success : this.t().danger)
            if (this.lastUpdateAt > 0) {
              Text('   ·   ' + this.formatTimeFull(this.lastUpdateAt))
                .fontSize(11).fontColor(this.t().textTert)
            }
          }.margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start).margin({ left: 14 }).layoutWeight(1)
      }
      .width('100%')
    }
    .width('92%').padding(20).borderRadius(20)
    .backgroundColor(this.t().cardWhite)
    .shadow({ radius: 16, color: this.t().shadowLight, offsetX: 0, offsetY: 4 })
  }

  @Builder
  StatsRowBuilder() {
    Row() {
      // 修改前: this.StatItem(this.fmtKwh(this.todayUsage()) + ' kWh', '今日已用', this.t().wood)
      // 修改后: 传入一个函数，该函数会返回需要显示的字符串
      this.StatItem(() => this.fmtKwh(this.todayUsage()) + ' kWh', '今日已用', this.t().wood)

      this.StatDivider()

      // 修改前: this.StatItem(this.fmtKwh(this.monthUsage()) + ' kWh', '本月已用', this.t().goldDeep)
      // 修改后:
      this.StatItem(() => this.fmtKwh(this.monthUsage()) + ' kWh', '本月已用', this.t().goldDeep)

      this.StatDivider()

      // 修改前: this.StatItem((this.readings ? this.readings.length : 0) + ' 条', '本地记录', this.t().forest)
      // 修改后:
      this.StatItem(() => (this.readings ? this.readings.length : 0) + ' 条', '本地记录', this.t().forest)
    }
    .width('92%').padding({ top: 14, bottom: 14 })
    .borderRadius(16).backgroundColor(this.t().cardWhite)
    .margin({ top: 12 })
    .justifyContent(FlexAlign.SpaceEvenly)
  }

  // 修改前: @Builder StatItem(value: string, label: string, color: string)
  @Builder
  StatItem(getValue: () => string, label: string, color: string) {
    Column() {
      // 调用传入的函数来获取最新的值
      Text(getValue()).fontSize(16).fontWeight(FontWeight.Bold).fontColor(color)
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
  ChartCardBuilder() {
    Column() {
      Row() {
        Column().width(16).height(2).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        Text('用电趋势').fontSize(15).fontWeight(FontWeight.Bold)
          .fontColor(this.t().textPri).letterSpacing(1)
        Blank()
        Text('最近 ' + Math.min(this.readings.length, CHART_LIMIT) + ' 次记录')
          .fontSize(11).fontColor(this.t().textTert)
      }
      .width('100%').padding({ left: 4, bottom: 10 })

      Stack({ alignContent: Alignment.Center }) {
        if (this.readings.length < 2) {
          Column() {
            Text('📈').fontSize(36).opacity(0.5)
            Text('点击右上角「刷新」采集至少 2 条数据后显示趋势图')
              .fontSize(12).fontColor(this.t().textSec).margin({ top: 8 })
              .textAlign(TextAlign.Center)
          }
          .padding({ top: 30, bottom: 30 })
        }
        Canvas(this.canvasCtx)
          .width('100%')
          .height(this.chartHeight)
          .onReady(() => {
            // 初次布局好 Canvas 后,记录实际宽度供绘图使用
            const wpx = this.canvasCtx.width;
            this.chartWidth = this.getUIContext().px2vp(wpx);
            this.rebuildChart();
          })
          .onAreaChange((_oldVal, newVal) => {
            const wvp = Number(newVal.width);
            if (wvp > 0 && Math.abs(wvp - this.chartWidth) > 1) {
              this.chartWidth = wvp;
              this.rebuildChart();
            }
          })
      }
      .width('100%')
    }
    .width('92%').padding({ top: 14, bottom: 14, left: 14, right: 14 })
    .borderRadius(16).backgroundColor(this.t().cardWhite)
    .margin({ top: 12 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  HistoryCardBuilder() {
    Column() {
      Row() {
        Column().width(16).height(2).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        Text('历史记录').fontSize(15).fontWeight(FontWeight.Bold)
          .fontColor(this.t().textPri).letterSpacing(1)
        Blank()
        Text(this.readings.length + ' 条').fontSize(11).fontColor(this.t().textTert)
      }
      .width('100%').padding({ left: 4, bottom: 10 })

      if (this.readings.length === 0) {
        Column() {
          Text('⚡').fontSize(36).opacity(0.5)
          Text('暂无用电记录').fontSize(13).fontColor(this.t().textSec).margin({ top: 8 })
          Text('点击右上角「刷新」采集第一条数据').fontSize(12).fontColor(this.t().textTert)
            .margin({ top: 4 })
        }
        .width('100%').padding(30).alignItems(HorizontalAlign.Center)
      } else {
        // 倒序展示,最新在最上面
        Column() {
          ForEach(this.readings.slice().reverse(), (r: PowerReading) => {
            this.HistoryRowBuilder(r)
          }, (r: PowerReading) => `pwr_${r.id}_${r.timestamp}`)
        }
        .width('100%')
      }
    }
    .width('92%').padding({ top: 14, bottom: 14, left: 14, right: 14 })
    .borderRadius(16).backgroundColor(this.t().cardWhite)
    .margin({ top: 12 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  HistoryRowBuilder(r: PowerReading) {
    Row() {
      Column() {
        Text(this.fmtKwh(r.energy) + ' kWh')
          .fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        Text(this.formatTimeFull(r.timestamp))
          .fontSize(11).fontColor(this.t().textSec).margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start).layoutWeight(1)
      Text(r.crcOk ? '✓ 正常' : '✗ 异常')
        .fontSize(11)
        .fontColor(r.crcOk ? this.t().success : this.t().danger)
        .padding({ left: 8, right: 8, top: 3, bottom: 3 })
        .backgroundColor(r.crcOk ? '#EAF3F0' : this.t().dangerSoft)
        .borderRadius(8)
    }
    .width('100%').padding({ top: 10, bottom: 10 })
  }

  @Builder
  ActionRowBuilder() {
    Row() {
      Button('清空本地记录')
        .layoutWeight(1).height(40).fontSize(13)
        .fontColor(this.t().danger).backgroundColor(this.t().cardWhite)
        .borderRadius(20)
        .onClick(() => { this.clearCacheWithConfirm(); })
    }
    .width('92%').margin({ top: 12 })
  }
}
