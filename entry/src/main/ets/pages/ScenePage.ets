// pages/ScenePage.ets
// 场景管理(集成后端 + 智能场景预设)
// 2026-07-04: 后端将 SceneDTO 的 roomId 改为 homeId,前端对应调整
// 2026-07-04: 实时刷新 — 通过 EventHub 监听场景变更事件,创建/编辑场景后自动重载
import { router, promptAction } from '@kit.ArkUI';
import { SceneApi } from '../api/SceneApi';
import { UserApi } from '../api/UserApi';
import { DeviceApi } from '../api/DeviceApi';
import { C } from '../common/DesignTokens';
import { SceneVO, DeviceVO, SceneDTO, SceneConfigureDTO, SceneDeviceConfigItem } from '../api/ApiTypes';
import { CreateSceneNavParams } from '../common/NavParams';
import { SMART_SCENE_PRESETS, SmartScenePreset, matchPresetActions } from '../common/SmartScenePresets';
import { onSceneChanged, emitSceneChanged } from '../common/SceneEvents';

@Entry
@Component
export struct ScenePage {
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
        { text: '取消', color: C.textSec },
        { text: '删除', color: C.danger }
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

  // private getSceneEmoji(name: string): string {
  //   const n = (name || '').toLowerCase();
  //   if (n.includes('回家')) return '🏡';
  //   if (n.includes('离家') || n.includes('外出')) return '🚶';
  //   if (n.includes('睡眠') || n.includes('晚安')) return '🌙';
  //   if (n.includes('起床') || n.includes('晨')) return '🌅';
  //   if (n.includes('电影') || n.includes('观影')) return '🎬';
  //   if (n.includes('阅读') || n.includes('读书')) return '📖';
  //   if (n.includes('聚会') || n.includes('派对')) return '🎉';
  //   if (n.includes('会客')) return '🛋';
  //   if (n.includes('浪漫')) return '💕';
  //   return '✨';
  // }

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
        buttons: [{ text: '好的', color: C.wood }]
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
          LoadingProgress().width(40).height(40).color(C.wood)
          Text('加载场景中…').fontSize(13).fontColor(C.textSec).margin({ top: 12 })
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
    .width('100%').height('100%').backgroundColor(C.bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Column() {
        Text('智能场景').fontSize(22).fontWeight(FontWeight.Bold).fontColor(C.textPri)
        Text(this.homeName ? `「${this.homeName}」` : '请先创建家庭')
          .fontSize(12).fontColor(C.textSec).margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start).layoutWeight(1)
      Row() {
        Stack({ alignContent: Alignment.Center }) {
          Circle().width(40).height(40).fill(C.wood)
          Text('+').fontSize(22).fontColor('#FFFFFF').fontWeight(FontWeight.Medium)
        }
        .onClick(() => {
          // 自建场景入口
          const p = new CreateSceneNavParams(this.homeId, false, 0);
          router.pushUrl({
            url: 'pages/CreateScenePage',
            params: p
          });
        })
      }
    }
    .width('100%').padding({ left: 20, right: 20, top: 16, bottom: 12 })
    .backgroundColor(C.cardWhite)
  }

  @Builder
  SmartSceneSection() {
    Column() {
      Row() {
        Column().width(16).height(2).backgroundColor(C.gold).borderRadius(1).margin({ right: 8 })
        Text('智能场景').fontSize(15).fontWeight(FontWeight.Bold).fontColor(C.textPri).letterSpacing(1)
        Blank()
        Text('一键生成并执行').fontSize(11).fontColor(C.textTert)
      }
      .width('100%').padding({ left: 20, right: 20, top: 8, bottom: 12 })

      if (this.allDevices.length === 0) {
        Column() {
          Text('📱').fontSize(40).opacity(0.5)
          Text('请先在「设备」中添加设备').fontSize(13).fontColor(C.textSec).margin({ top: 8 })
        }
        .width('100%').padding(30)
        .borderRadius(16).backgroundColor(C.cardWhite)
        .alignItems(HorizontalAlign.Center)
        .margin({ left: 16, right: 16 })
      } else {
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
          ForEach(SMART_SCENE_PRESETS, (preset: SmartScenePreset) => {
            this.SmartSceneCard(preset)
          }, (preset: SmartScenePreset) => `sp_${preset.key}`)
        }
        .width('100%').padding({ left: 16, right: 16 })
      }
    }
    .width('100%').margin({ bottom: 16 })
  }

  @Builder
  SmartSceneCard(preset: SmartScenePreset) {
    Column() {
      Row() {
        Text(preset.emoji).fontSize(26)
        Blank()
        if (this.runningPresetKey === preset.key) {
          LoadingProgress().width(18).height(18).color('#FFFFFF')
        }
      }
      .width('100%')

      Text(preset.name).fontSize(14).fontWeight(FontWeight.Bold).fontColor(C.textPri)
        .margin({ top: 14 })
      Text(preset.description).fontSize(10).fontColor(C.textSec)
        .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: 4 })

      Button(this.runningPresetKey === preset.key ? '执行中…' : '▶ 一键执行')
        .height(28).width('100%')
        .fontSize(11).fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
        .backgroundColor(this.runningPresetKey === preset.key ? C.woodSoft : preset.bgDeep)
        .borderRadius(14)
        .margin({ top: 12 })
        .enabled(this.runningPresetKey === '' && !this.isExecuting)
        .onClick(() => { this.runPreset(preset); })
    }
    .width('47%')
    .padding({ left: 14, right: 14, top: 14, bottom: 12 })
    .borderRadius(16)
    .linearGradient({
      direction: GradientDirection.Top,
      colors: [[C.cardWhite, 0.0], [preset.bg, 1.0]]
    })
    .margin({ right: '6%', bottom: 12 })
    .shadow({ radius: 12, color: C.shadowLight, offsetX: 0, offsetY: 3 })
    .onClick(() => { this.runPreset(preset); })
  }

  @Builder
  CustomSceneSection() {
    Column() {
      Row() {
        Column().width(16).height(2).backgroundColor(C.gold).borderRadius(1).margin({ right: 8 })
        Text('我的场景').fontSize(15).fontWeight(FontWeight.Bold).fontColor(C.textPri).letterSpacing(1)
        Blank()
        Text(`共 ${this.scenes.length} 个`).fontSize(11).fontColor(C.textTert)
      }
      .width('100%').padding({ left: 20, right: 20, top: 4, bottom: 12 })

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
          Circle().width(56).height(56).fill(C.woodLight)
          // Text(this.getSceneEmoji(s.name)).fontSize(28)
        }
        Column() {
          Text(s.name).fontSize(17).fontWeight(FontWeight.Bold).fontColor(C.textPri)
          if (s.description) {
            Text(s.description).fontSize(12).fontColor(C.textSec)
              .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ top: 4 })
          }
          if (s.deviceList) {
            Text(`包含 ${s.deviceList.length} 个设备动作`)
              .fontSize(11).fontColor(C.wood).margin({ top: 6 })
          }
        }
        .alignItems(HorizontalAlign.Start).margin({ left: 14 }).layoutWeight(1)
        Text('···').fontSize(20).fontColor(C.textSec)
          .padding({ left: 8 })
          .onClick(() => {
            promptAction.showDialog({
              title: s.name,
              message: '场景操作',
              buttons: [
                { text: '取消', color: C.textSec },
                { text: '编辑', color: C.wood },
                { text: '删除', color: C.danger }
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
        Button(this.isExecuting ? '执行中…' : '▶  执行场景')
          .height(40).layoutWeight(1)
          .fontSize(14).fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .backgroundColor(this.isExecuting ? C.woodSoft : C.wood)
          .borderRadius(20)
          .enabled(!this.isExecuting)
          .onClick(() => { this.executeScene(s); })
      }
      .width('100%').margin({ top: 14 })

      Row(){

      }

    }
    .width('92%').padding({ left: 18, right: 18, top: 18, bottom: 16 })
    .borderRadius(20)
    .linearGradient({
      direction: GradientDirection.Top,
      colors: [[C.cardWhite, 0.0], [C.cardWhiteWarm, 1.0]]
    })
    .margin({ left: 16, right: 16, bottom: 12 })
    .shadow({ radius: 16, color: C.shadowLight, offsetX: 0, offsetY: 4 })
  }

  @Builder
  EmptyView() {
    Column() {
      Text('🎬').fontSize(64).opacity(0.5)
      Text('还没有场景').fontSize(16).fontColor(C.textSec).margin({ top: 16 })
      Text('点击右上角 + 创建您的第一个场景,或在「智能场景」中一键生成').fontSize(12).fontColor(C.textTert)
        .margin({ top: 6 }).textAlign(TextAlign.Center)
      Button('+ 创建场景')
        .height(46).fontSize(15).fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF').backgroundColor(C.wood)
        .borderRadius(23).padding({ left: 28, right: 28 })
        .margin({ top: 20 })
        .onClick(() => {
          const p = new CreateSceneNavParams(this.homeId, false, 0);
          router.pushUrl({
            url: 'pages/CreateScenePage',
            params: p
          });
        })
    }
    .width('100%').padding(30)
    .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
  }
}
