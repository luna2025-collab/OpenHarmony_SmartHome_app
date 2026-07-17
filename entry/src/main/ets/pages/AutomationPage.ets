// pages/AutomationPage.ets
// 自动化规则管理
import { router, promptAction } from '@kit.ArkUI';
import { AutomationRuleApi } from '../api/AutomationRuleApi';
import { UserApi } from '../api/UserApi';
import { getThemeTokens, ThemeTokens } from '../common/DesignTokens';
import { AutomationRuleVO } from '../api/ApiTypes';

@Entry
@Component
struct AutomationPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State rules: AutomationRuleVO[] = [];
  @State homeId: number = 0;
  @State isLoading: boolean = true;
  @State isExecuting: boolean = false;
  // 新建/编辑弹窗
  @State showDialog: boolean = false;
  @State editId: number = 0;
  @State ruleName: string = '';
  @State trigger: string = '';
  @State action: string = '';
  @State status: number = 1;
  @State isSubmitting: boolean = false;
  private ruleApi: AutomationRuleApi = new AutomationRuleApi();
  private userApi: UserApi = new UserApi();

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
        this.rules = await this.ruleApi.list(home.id);
      }
    } catch (err) {
      console.error(`AutomationPage: 加载失败 - ${JSON.stringify(err)}`);
    } finally {
      this.isLoading = false;
    }
  }

  private async toggleRule(r: AutomationRuleVO) {
    try {
      await this.ruleApi.toggle(r.id);
      const arr: AutomationRuleVO[] = [];
      for (let i = 0; i < this.rules.length; i++) {
        const x = this.rules[i];
        if (x.id === r.id) {
          const nx: AutomationRuleVO = { id: x.id, name: x.name, triggerCondition: x.triggerCondition,
            actionContent: x.actionContent, status: x.status === 1 ? 0 : 1,
            homeId: x.homeId, lastTriggerTime: x.lastTriggerTime, createTime: x.createTime };
          arr.push(nx);
        } else {
          arr.push(x);
        }
      }
      this.rules = arr;
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
    }
  }

  private async deleteRule(r: AutomationRuleVO) {
    promptAction.showDialog({
      title: '删除规则',
      message: `确定删除「${r.name}」吗?`,
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '删除', color: this.t().danger }
      ]
    }).then(async (r2) => {
      if (r2.index === 1) {
        try {
          await this.ruleApi.remove(r.id);
          this.rules = this.rules.filter(x => x.id !== r.id);
        } catch (err) {
          const msg = err instanceof Error ? err.message : String(err);
          promptAction.showToast({ message: msg });
        }
      }
    });
  }

  private async runAllRules() {
    if (this.homeId <= 0) return;
    this.isExecuting = true;
    try {
      await this.ruleApi.executeAll(this.homeId);
      promptAction.showToast({ message: '已触发所有规则' });
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
    } finally {
      this.isExecuting = false;
    }
  }

  private openCreate() {
    this.editId = 0;
    this.ruleName = '';
    this.trigger = '';
    this.action = '';
    this.status = 1;
    this.showDialog = true;
  }

  private async submitRule() {
    if (!this.ruleName.trim() || !this.trigger.trim() || !this.action.trim()) {
      promptAction.showToast({ message: '请填写完整' });
      return;
    }
    this.isSubmitting = true;
    try {
      await this.ruleApi.create({
        name: this.ruleName.trim(),
        triggerCondition: this.trigger.trim(),
        actionContent: this.action.trim(),
        status: this.status,
        homeId: this.homeId
      });
      this.showDialog = false;
      this.loadAll();
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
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
      } else if (this.rules.length === 0) {
        this.EmptyView()
      } else {
        Scroll() {
          Column() {
            Row() {
              Button(this.isExecuting ? '执行中…' : '▶  立即执行全部')
                .height(40)
                .fontSize(14).fontColor('#FFFFFF')
                .backgroundColor(this.isExecuting ? this.t().woodSoft : this.t().wood)
                .borderRadius(20)
                .padding({ left: 20, right: 20 })
                .enabled(!this.isExecuting)
                .onClick(() => { this.runAllRules(); })
            }
            .width('100%').padding({ top: 16, bottom: 8 })

            ForEach(this.rules, (r: AutomationRuleVO) => {
              this.RuleCardBuilder(r)
            }, (r: AutomationRuleVO) => `r_${r.id}`)
          }
          .width('100%').padding({ left: 16, right: 16, bottom: 32 })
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
      Text('自动化规则').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
      Text('+').fontSize(24).fontColor(this.t().wood).fontWeight(FontWeight.Medium)
        .onClick(() => { this.openCreate(); })
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  RuleCardBuilder(r: AutomationRuleVO) {
    Column() {
      Row() {
        Stack({ alignContent: Alignment.Center }) {
          Circle().width(44).height(44).fill(this.t().woodLight)
          Text('⚡').fontSize(22)
        }
        Column() {
          Text(r.name).fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
          Text(r.lastTriggerTime ? `上次触发: ${r.lastTriggerTime}` : '尚未触发')
            .fontSize(11).fontColor(this.t().textSec).margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start).margin({ left: 12 }).layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: r.status === 1 })
          .selectedColor(this.t().forest)
          .width(40).height(22)
          .onChange(() => { this.toggleRule(r); })
      }
      .width('100%')

      Row() {
        this.ConditionChip('当', r.triggerCondition)
        Text('→').fontSize(14).fontColor(this.t().gold).margin({ left: 6, right: 6 })
        this.ConditionChip('则', r.actionContent)
      }
      .width('100%').margin({ top: 12 })

      Row() {
        Text(`创建于 ${r.createTime ? r.createTime.substring(0, 10) : '--'}`)
          .fontSize(11).fontColor(this.t().textTert)
        Blank()
        Text('删除').fontSize(12).fontColor(this.t().danger)
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .backgroundColor(this.t().dangerSoft).borderRadius(8)
          .onClick(() => { this.deleteRule(r); })
      }
      .width('100%').margin({ top: 12 })
    }
    .width('100%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .borderRadius(16).backgroundColor(this.t().cardWhite)
    .margin({ top: 10 })
    .shadow({ radius: 12, color: this.t().shadowLight, offsetX: 0, offsetY: 2 })
  }

  @Builder
  ConditionChip(prefix: string, value: string) {
    Column() {
      Text(prefix).fontSize(10).fontColor(this.t().wood)
      Text(value).fontSize(12).fontColor(this.t().textPri)
        .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .padding({ left: 10, right: 10, top: 6, bottom: 6 })
    .backgroundColor(this.t().cardDark).borderRadius(8)
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  EmptyView() {
    Column() {
      Text('⚡').fontSize(64).opacity(0.5)
      Text('暂无自动化规则').fontSize(16).fontColor(this.t().textSec).margin({ top: 16 })
      Text('添加规则以自动响应环境变化').fontSize(12).fontColor(this.t().textTert).margin({ top: 6 })
      Button('+ 创建规则')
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
        Text('新建规则').fontSize(17).fontWeight(FontWeight.Bold)
          .fontColor(this.t().textPri).width('100%')
          .padding({ left: 20, right: 20, top: 20, bottom: 12 })
        this.DialogField('规则名称', this.ruleName, (v: string) => { this.ruleName = v; }, '例如:温度自动调节')
        this.DialogField('触发条件', this.trigger, (v: string) => { this.trigger = v; }, '例如:temperature > 30')
        this.DialogField('执行动作', this.action, (v: string) => { this.action = v; }, '例如:打开空调')

        Row() {
          Text('启用').fontSize(14).fontColor(this.t().textSec).layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.status === 1 })
            .selectedColor(this.t().forest)
            .onChange((v: boolean) => { this.status = v ? 1 : 0; })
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
            .onClick(() => { this.submitRule(); })
        }
        .width('100%').padding({ left: 20, right: 20, top: 16, bottom: 20 })
      }
      .width('88%').borderRadius(20).backgroundColor(this.t().cardWhite)
    }
    .width('100%').height('100%').position({ x: 0, y: 0 })
  }

  @Builder
  DialogField(label: string, value: string, onChange: (v: string) => void, placeholder: string) {
    Column() {
      Text(label).fontSize(12).fontColor(this.t().textSec).padding({ left: 4, bottom: 6 })
      TextInput({ text: value, placeholder })
        .fontSize(14).fontColor(this.t().textPri)
        .height(44).width('100%')
        .backgroundColor(this.t().inputBg).borderRadius(10)
        .padding({ left: 12, right: 12 })
        .onChange(onChange)
    }
    .width('100%').padding({ left: 20, right: 20, top: 8 })
  }
}
