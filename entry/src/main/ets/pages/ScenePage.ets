// pages/ScenePage.ets
// 场景管理(集成后端 + 智能场景预设)
// 2026-07-04: 后端将 SceneDTO 的 roomId 改为 homeId,前端对应调整
// 2026-07-04: 实时刷新 — 通过 EventHub 监听场景变更事件,创建/编辑场景后自动重载
import { router, promptAction } from '@kit.ArkUI';
import { SceneApi } from '../api/SceneApi';
import { UserApi } from '../api/UserApi';
import { DeviceApi } from '../api/DeviceApi';
import { getThemeTokens, ThemeTokens } from '../common/DesignTokens';
import { SceneVO, DeviceVO, SceneDTO, SceneConfigureDTO, SceneDeviceConfigItem } from '../api/ApiTypes';
import { CreateSceneNavParams } from '../common/NavParams';
import { SMART_SCENE_PRESETS, SmartScenePreset, matchPresetActions } from '../common/SmartScenePresets';
import { onSceneChanged, emitSceneChanged } from '../common/SceneEvents';

/** 通用按压缩放样式(供 stateStyles 引用,避免内联箭头函数触发 ArkTS 严格检查) */
@Styles function pressScale90() { .scale({ x: 0.9, y: 0.9 }) }
@Styles function pressScale92() { .scale({ x: 0.92, y: 0.92 }) }
@Styles function pressScale96() { .scale({ x: 0.96, y: 0.96 }) }
@Styles function pressScale97() { .scale({ x: 0.97, y: 0.97 }) }
@Styles function pressScale98() { .scale({ x: 0.98, y: 0.98 }) }

@Entry
@Component
export struct ScenePage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State scenes: SceneVO[] = [];
  @State homeId: number = 0;
  @State homeName: string = '';
  @State isLoading: boolean = true;
  @State isExecuting: boolean = false;
  @State runningPresetKey: string = '';
  @State allDevices: DeviceVO[] = [];
  // 标记:列表是「实时刷新」还是用户主动拉取(用于 UI 提示)
  @State isRefreshing: boolean = false;
  private sceneApi: SceneApi = new SceneApi();
  private userApi: UserApi = new UserApi();
  private deviceApi: DeviceApi = new DeviceApi();
  // 并发保护 + 监听器反注册
  private isLoadingData: boolean = false;
  private unsubscribeSceneChanged: (() => void) | null = null;

  aboutToAppear() {
    this.loadAll();
    // 注册跨页面事件:CreateScenePage 创建/编辑/删除场景后会 emit,这里自动重载
    if (this.unsubscribeSceneChanged === null) {
      this.unsubscribeSceneChanged = onSceneChanged(() => {
        this.silentRefresh();
      });
    }
  }

  aboutToDisappear() {
    if (this.unsubscribeSceneChanged !== null) {
      this.unsubscribeSceneChanged();
      this.unsubscribeSceneChanged = null;
    }
  }

  /** 每次页面回到前台时刷新(兜底,即便事件没触发也能拿到最新数据) */
  onPageShow(): void {
    if (this.homeId > 0 && !this.isLoadingData) {
      this.silentRefresh();
    }
  }

  /** 不显示全屏 Loading 的轻量刷新(用于后台静默更新) */
  private async silentRefresh() {
    if (this.isLoadingData) return;
    this.isLoadingData = true;
    this.isRefreshing = true;
    try {
      if (this.homeId <= 0) {
        const homes = await this.userApi.getMyHomes();
        const home = homes[0];
        if (home) {
          this.homeId = home.id;
          this.homeName = home.name;
        }
      }
      if (this.homeId > 0) {
        const tasks: Promise<SceneVO[] | DeviceVO[]>[] = [
          this.sceneApi.list(this.homeId).catch(() => [] as SceneVO[]),
          this.deviceApi.listByHome(this.homeId).catch(() => [] as DeviceVO[])
        ];
        const results = await Promise.all(tasks);
        this.scenes = results[0] as SceneVO[];
        this.allDevices = results[1] as DeviceVO[];
      }
    } catch (err) {
      console.error(`ScenePage: 静默刷新失败 - ${JSON.stringify(err)}`);
    } finally {
      this.isRefreshing = false;
      this.isLoadingData = false;
    }
  }

  private async loadAll() {
    if (this.isLoadingData) return;
    this.isLoadingData = true;
    this.isLoading = true;
    try {
      const homes = await this.userApi.getMyHomes();
      const home = homes[0];
      if (home) {
        this.homeId = home.id;
        this.homeName = home.name;
        // 并行拉取场景、设备
        const tasks: Promise<SceneVO[] | DeviceVO[]>[] = [
          this.sceneApi.list(home.id).catch(() => [] as SceneVO[]),
          this.deviceApi.listByHome(home.id).catch(() => [] as DeviceVO[])
        ];
        const results = await Promise.all(tasks);
        this.scenes = results[0] as SceneVO[];
        this.allDevices = results[1] as DeviceVO[];
      }
    } catch (err) {
      console.error(`ScenePage: 加载失败 - ${JSON.stringify(err)}`);
    } finally {
      this.isLoading = false;
      this.isLoadingData = false;
    }
  }

  private async executeScene(s: SceneVO) {
    if (this.isExecuting) return;
    this.isExecuting = true;
    try {
      await this.sceneApi.execute(s.id);
      promptAction.showToast({ message: `已执行「${s.name}」` });
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
    } finally {
      this.isExecuting = false;
    }
  }

  private async deleteScene(s: SceneVO) {
    promptAction.showDialog({
      title: '删除场景',
      message: `确定删除「${s.name}」吗?`,
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '删除', color: this.t().danger }
      ]
    }).then(async (r) => {
      if (r.index === 1) {
        try {
          await this.sceneApi.remove(s.id);
          this.scenes = this.scenes.filter(x => x.id !== s.id);
          promptAction.showToast({ message: '已删除' });
          // 通知所有订阅者(自己)刷新,以防别处也监听了
          emitSceneChanged();
        } catch (err) {
          const msg = err instanceof Error ? err.message : String(err);
          promptAction.showToast({ message: msg });
        }
      }
    });
  }

  /** 根据场景名称返回对应 emoji 图标,仅用于 UI 展示 */
  private getSceneEmoji(name: string): string {
    const n = (name || '').toLowerCase();
    if (n.includes('回家') || n.includes('到家')) return '🏡';
    if (n.includes('离家') || n.includes('外出') || n.includes('出门')) return '🚶';
    if (n.includes('睡眠') || n.includes('晚安')) return '🌙';
    if (n.includes('起床') || n.includes('晨')) return '🌅';
    if (n.includes('电影') || n.includes('观影')) return '🎬';
    if (n.includes('阅读') || n.includes('读书')) return '📖';
    if (n.includes('聚会') || n.includes('派对')) return '🎉';
    if (n.includes('会客')) return '🛋';
    if (n.includes('浪漫')) return '💕';
    return '✨';
  }

  /** 智能场景:已存在则直接执行,否则创建+配置+执行 */
  private async runPreset(preset: SmartScenePreset) {
    if (this.runningPresetKey || this.isExecuting) return;
    if (this.homeId <= 0) {
      promptAction.showToast({ message: '请先创建或加入家庭' });
      return;
    }

    // 已存在同名场景则直接执行
    const existed = this.scenes.find(s => s.name === preset.name);
    if (existed) {
      this.runningPresetKey = preset.key;
      try {
        await this.sceneApi.execute(existed.id);
        promptAction.showToast({ message: `已执行「${preset.name}」` });
      } catch (err) {
        const msg = err instanceof Error ? err.message : String(err);
        promptAction.showToast({ message: msg });
      } finally {
        this.runningPresetKey = '';
      }
      return;
    }

    // 否则匹配预设中的设备,创建 + 配置 + 执行
    const matches = matchPresetActions(preset, this.allDevices);
    if (matches.length === 0) {
      promptAction.showDialog({
        title: preset.name,
        message: `当前家庭中没有匹配「${preset.description}」的设备,无法生成。\n请先添加对应类型的设备。`,
        buttons: [{ text: '好的', color: this.t().wood }]
      });
      return;
    }

    this.runningPresetKey = preset.key;
    try {
      const dto: SceneDTO = {
        homeId: this.homeId,  // 后端 2026-07-04 起使用 homeId
        name: preset.name,
        description: preset.description
      };
      const newSceneId = await this.sceneApi.create(dto, this.homeId);
      const devices: SceneDeviceConfigItem[] = matches.map((m): SceneDeviceConfigItem => ({
        deviceId: m.device.id,
        targetStatus: m.targetStatus
      }));
      const cfg: SceneConfigureDTO = { devices };
      await this.sceneApi.configureDevices(newSceneId, cfg);
      // 执行
      await this.sceneApi.execute(newSceneId);
      promptAction.showToast({ message: `「${preset.name}」已生成并执行` });
      // 主动通知(包括自己)重新拉取场景列表
      emitSceneChanged();
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
    } finally {
      this.runningPresetKey = '';
    }
  }

  build() {
    Column() {
      this.TitleBarBuilder()
      if (this.isLoading) {
        Column() {
          LoadingProgress().width(40).height(40).color(this.t().wood)
          Text('加载场景中…').fontSize(13).fontColor(this.t().textSec).margin({ top: 12 })
        }
        .width('100%').layoutWeight(1)
        .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
      } else {
        Scroll() {
          Column() {
            // 智能场景预设区
            // this.SmartSceneSection()
            // 自建场景列表
            this.CustomSceneSection()

          }
          .width('100%').padding({ top: 12, bottom: 32 })
        }.scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
      }
    }
    .width('100%').height('100%').backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Column() {
        Text('智能场景')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.t().textPri)
        Text(this.homeName ? `「${this.homeName}」` : '请先创建家庭')
          .fontSize(12)
          .fontWeight(FontWeight.Normal)
          .fontColor(this.t().textTert)
          .opacity(0.85)
          .margin({ top: 3 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Stack({ alignContent: Alignment.Center }) {
        Circle().width(42).height(42).fill(this.t().wood)
        Text('+')
          .fontSize(24)
          .fontColor('#FFFFFF')
          .fontWeight(FontWeight.Medium)
      }
      .shadow({
        radius: 10,
        color: this.t().shadow,
        offsetX: 0,
        offsetY: 4
      })
      .stateStyles({
        pressed: pressScale92
      })
      .animation({
        duration: 120,
        curve: Curve.EaseOut
      })
      .onClick(() => {
        // 自建场景入口
        const p = new CreateSceneNavParams(this.homeId, false, 0);
        router.pushUrl({
          url: 'pages/CreateScenePage',
          params: p
        });
      })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 16, bottom: 16 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  SmartSceneSection() {
    Column() {
      Row() {
        Column()
          .width(16)
          .height(3)
          .backgroundColor(this.t().gold)
          .borderRadius(2)
          .margin({ right: 8 })
        Text('智能场景')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.t().textPri)
          .letterSpacing(0.5)
        Blank()
        Text('一键生成并执行')
          .fontSize(11)
          .fontColor(this.t().textTert)
          .opacity(0.85)
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 8, bottom: 14 })

      if (this.allDevices.length === 0) {
        Column() {
          Text('📱').fontSize(40).opacity(0.45)
          Text('请先在「设备」中添加设备')
            .fontSize(13)
            .fontColor(this.t().textSec)
            .margin({ top: 8 })
        }
        .width('100%')
        .padding(32)
        .borderRadius(20)
        .backgroundColor(this.t().cardWhite)
        .alignItems(HorizontalAlign.Center)
        .margin({ left: 16, right: 16 })
      } else {
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
          ForEach(SMART_SCENE_PRESETS, (preset: SmartScenePreset) => {
            this.SmartSceneCard(preset)
          }, (preset: SmartScenePreset) => `sp_${preset.key}`)
        }
        .width('100%')
        .padding({ left: 16, right: 16 })
      }
    }
    .width('100%')
    .margin({ bottom: 16 })
  }

  @Builder
  SmartSceneCard(preset: SmartScenePreset) {
    Column() {
      Row() {
        Text(preset.emoji).fontSize(28)
        Blank()
        if (this.runningPresetKey === preset.key) {
          LoadingProgress().width(18).height(18).color('#FFFFFF')
        }
      }
      .width('100%')

      Text(preset.name)
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.t().textPri)
        .margin({ top: 14 })

      Text(preset.description)
        .fontSize(11)
        .fontColor(this.t().textSec)
        .opacity(0.9)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: 4 })

      Button(this.runningPresetKey === preset.key ? '执行中…' : '▶ 一键执行')
        .height(32)
        .width('100%')
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
        .backgroundColor(this.runningPresetKey === preset.key ? this.t().woodSoft : preset.bgDeep)
        .borderRadius(16)
        .margin({ top: 14 })
        .shadow({
          radius: this.runningPresetKey === preset.key ? 4 : 8,
          color: this.t().shadow,
          offsetX: 0,
          offsetY: this.runningPresetKey === preset.key ? 2 : 3
        })
        .enabled(this.runningPresetKey === '' && !this.isExecuting)
        .stateStyles({
          pressed: pressScale96
        })
        .animation({
          duration: 120,
          curve: Curve.EaseOut
        })
        .onClick(() => { this.runPreset(preset); })
    }
    .width('47%')
    .padding({ left: 16, right: 16, top: 16, bottom: 14 })
    .borderRadius(18)
    .linearGradient({
      direction: GradientDirection.Top,
      colors: [[this.t().cardWhite, 0.0], [preset.bg, 1.0]]
    })
    .margin({ right: '6%', bottom: 14 })
    .shadow({
      radius: 18,
      color: this.t().shadowLight,
      offsetX: 0,
      offsetY: 5
    })
    .stateStyles({
      pressed: pressScale97
    })
    .animation({
      duration: 150,
      curve: Curve.EaseOut
    })
    .onClick(() => { this.runPreset(preset); })
  }

  @Builder
  CustomSceneSection() {
    Column() {
      Row() {
        Column()
          .width(16)
          .height(3)
          .backgroundColor(this.t().gold)
          .borderRadius(2)
          .margin({ right: 8 })
        Text('我的场景')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.t().textPri)
          .letterSpacing(0.5)
        Blank()
        Text(`共 ${this.scenes.length} 个`)
          .fontSize(11)
          .fontColor(this.t().textTert)
          .opacity(0.85)
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 4, bottom: 14 })

      if (this.scenes.length === 0) {
        this.EmptyView()
      } else {
        ForEach(this.scenes, (s: SceneVO) => {
          this.SceneCardBuilder(s)
        }, (s: SceneVO) => `s_${s.id}`)
      }
    }
    .width('100%')
  }

  @Builder
  SceneCardBuilder(s: SceneVO) {
    Column() {
      Row() {
        Stack({ alignContent: Alignment.Center }) {
          Circle()
            .width(58)
            .height(58)
            .fill(this.t().woodLight)
          Text(this.getSceneEmoji(s.name))
            .fontSize(28)
        }

        Column() {
          Text(s.name)
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.t().textPri)
          if (s.description) {
            Text(s.description)
              .fontSize(13)
              .fontColor(this.t().textSec)
              .opacity(0.9)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ top: 4 })
          }
          if (s.deviceList) {
            Text(`包含 ${s.deviceList.length} 个设备动作`)
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.t().textTert)
              .margin({ top: 6 })
          }
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 16 })
        .layoutWeight(1)

        Text('···')
          .fontSize(20)
          .fontColor(this.t().textTert)
          .opacity(0.9)
          .padding({ left: 12, right: 4, top: 4, bottom: 4 })
          .stateStyles({
            pressed: pressScale90
          })
          .animation({
            duration: 100,
            curve: Curve.EaseOut
          })
          .onClick(() => {
            promptAction.showDialog({
              title: s.name,
              message: '场景操作',
              buttons: [
                { text: '取消', color: this.t().textSec },
                { text: '编辑', color: this.t().wood },
                { text: '删除', color: this.t().danger }
              ]
            }).then((r) => {
              if (r.index === 1) {
                const p = new CreateSceneNavParams(this.homeId, true, s.id);
                router.pushUrl({
                  url: 'pages/CreateScenePage',
                  params: p
                });
              } else if (r.index === 2) {
                this.deleteScene(s);
              }
            });
          })
      }
      .width('100%')

      Row() {
        Button() {
          Row({ space: 6 }) {
            if (this.isExecuting) {
              LoadingProgress()
                .width(16)
                .height(16)
                .color('#FFFFFF')
            }
            Text(this.isExecuting ? '执行中…' : '▶  执行场景')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
          }
        }
        .height(42)
        .layoutWeight(1)
        .backgroundColor(this.isExecuting ? this.t().woodSoft : this.t().wood)
        .borderRadius(21)
        .shadow({
          radius: this.isExecuting ? 4 : 10,
          color: this.t().shadow,
          offsetX: 0,
          offsetY: this.isExecuting ? 2 : 4
        })
        .enabled(!this.isExecuting)
        .stateStyles({
          pressed: pressScale97
        })
        .animation({
          duration: 120,
          curve: Curve.EaseOut
        })
        .onClick(() => { this.executeScene(s); })
      }
      .width('100%')
      .margin({ top: 16 })

      Row(){

      }

    }
    .width('94%')
    .padding({ left: 20, right: 20, top: 20, bottom: 18 })
    .borderRadius(22)
    .linearGradient({
      direction: GradientDirection.Top,
      colors: [[this.t().cardWhite, 0.0], [this.t().cardWhiteWarm, 1.0]]
    })
    .margin({ left: 16, right: 16, bottom: 16 })
    .shadow({
      radius: 20,
      color: this.t().shadowLight,
      offsetX: 0,
      offsetY: 6
    })
    .stateStyles({
      pressed: pressScale98
    })
    .animation({
      duration: 160,
      curve: Curve.EaseOut
    })
  }

  @Builder
  EmptyView() {
    Column() {
      Text('🎬')
        .fontSize(64)
        .opacity(0.45)
      Text('还没有场景')
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.t().textSec)
        .margin({ top: 16 })
      Text('点击右上角 + 创建您的第一个场景,或在「智能场景」中一键生成')
        .fontSize(12)
        .fontColor(this.t().textTert)
        .margin({ top: 6 })
        .textAlign(TextAlign.Center)
      Button('+ 创建场景')
        .height(46)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
        .backgroundColor(this.t().wood)
        .borderRadius(23)
        .padding({ left: 28, right: 28 })
        .margin({ top: 22 })
        .shadow({
          radius: 10,
          color: this.t().shadow,
          offsetX: 0,
          offsetY: 4
        })
        .stateStyles({
          pressed: pressScale96
        })
        .animation({
          duration: 120,
          curve: Curve.EaseOut
        })
        .onClick(() => {
          const p = new CreateSceneNavParams(this.homeId, false, 0);
          router.pushUrl({
            url: 'pages/CreateScenePage',
            params: p
          });
        })
    }
    .width('100%')
    .padding(30)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
}
