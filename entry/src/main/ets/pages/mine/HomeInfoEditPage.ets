// pages/mine/HomeInfoEditPage.ets
// 家庭信息编辑(重设计)
import { router, promptAction } from '@kit.ArkUI';
import { UserApi, HomeItem } from '../../api/UserApi';
import { roleLabel, formatDate, getThemeTokens, ThemeTokens } from '../../common/DesignTokens';

interface HomeInfoEditParams {
  homeId?: number;
  homeName?: string;
  homeAddress?: string;
  homeRole?: string;
  homeCreateTime?: string;
}

@Entry
@Component
struct HomeInfoEditPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State homeId: number = 0;
  @State homeName: string = '';
  @State homeAddress: string = '';
  @State homeRole: string = '';
  @State homeCreateTime: string = '';
  @State isLoading: boolean = true;
  @State isSaving: boolean = false;
  @State nameFocus: boolean = false;
  @State addrFocus: boolean = false;
  private userApi: UserApi = new UserApi();

  async aboutToAppear(): Promise<void> {
    const params = router.getParams() as HomeInfoEditParams | undefined;
    if (params) {
      this.homeId = Number(params.homeId) || 0;
      this.homeName = params.homeName || '';
      this.homeAddress = params.homeAddress || '';
      this.homeRole = params.homeRole || '';
      this.homeCreateTime = params.homeCreateTime || '';
    }
    if (this.homeId > 0) {
      try {
        const res = await this.userApi.getHomeDetail(this.homeId);
        this.homeName = res.name;
        this.homeAddress = res.address || '';
        this.homeRole = res.role || '';
        this.homeCreateTime = res.createTime || '';
      } catch (err) {
        console.error(`HomeInfoEditPage: 加载失败 - ${JSON.stringify(err)}`);
      }
    } else {
      // 没有 homeId 则取第一个家庭
      try {
        const homes = await this.userApi.getMyHomes();
        if (homes.length > 0) {
          this.homeId = homes[0].id;
          this.homeName = homes[0].name;
          this.homeAddress = homes[0].address;
          this.homeRole = homes[0].role;
          this.homeCreateTime = homes[0].createTime;
        }
      } catch (e) { /* ignore */ }
    }
    this.isLoading = false;
  }

  private async handleSave() {
    if (this.homeId <= 0) {
      promptAction.showToast({ message: '家庭信息无效' });
      return;
    }
    if (!this.homeName.trim()) {
      promptAction.showToast({ message: '家庭名称不能为空' });
      return;
    }
    this.isSaving = true;
    try {
      await this.userApi.updateHome(this.homeId, this.homeName.trim(), this.homeAddress.trim());
      promptAction.showToast({ message: '已保存' });
      router.back();
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
    } finally {
      this.isSaving = false;
    }
  }

  private handleDelete() {
    if (this.homeId <= 0) return;
    promptAction.showDialog({
      title: '删除家庭',
      message: '确定删除该家庭吗?该操作不可恢复。',
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '删除', color: this.t().danger }
      ]
    }).then(async (r) => {
      if (r.index === 1) {
        try {
          await this.userApi.deleteHome(this.homeId);
          promptAction.showToast({ message: '已删除' });
          router.back();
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
      } else {
        Scroll() {
          Column() {
            this.HeaderCardBuilder()
            this.EditableFieldBuilder('家庭名称', this.homeName, (v: string) => { this.homeName = v; },
              this.nameFocus, () => { this.nameFocus = true; this.addrFocus = false; },
              () => { this.nameFocus = false; })
            this.EditableFieldBuilder('家庭地址(可选)', this.homeAddress, (v: string) => { this.homeAddress = v; },
              this.addrFocus, () => { this.addrFocus = true; this.nameFocus = false; },
              () => { this.addrFocus = false; })
            this.InfoRowBuilder('我的角色', roleLabel(this.homeRole))
            this.InfoRowBuilder('创建时间', formatDate(this.homeCreateTime))
            this.InfoRowBuilder('家庭 ID', this.homeId > 0 ? this.homeId.toString() : '--')

            Button(this.isSaving ? '保存中...' : '保存修改')
              .width('90%').height(48)
              .fontSize(16).fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
              .backgroundColor(this.isSaving ? this.t().woodSoft : this.t().wood)
              .borderRadius(24)
              .margin({ top: 32 })
              .enabled(!this.isSaving)
              .onClick(() => { this.handleSave(); })

            if (this.homeRole === 'owner') {
              Button('删除家庭')
                .width('90%').height(48)
                .fontSize(16).fontColor(this.t().danger)
                .backgroundColor(this.t().cardWhite)
                .border({ width: 1, color: this.t().dangerSoft })
                .borderRadius(24)
                .margin({ top: 12, bottom: 32 })
                .onClick(() => { this.handleDelete(); })
            }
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
      Text('家庭信息').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  HeaderCardBuilder() {
    Column() {
      Row().width(40).height(1.5).backgroundColor(this.t().gold)
        .borderRadius(1).margin({ top: 8, bottom: 18 })
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(72).height(72).fill(this.t().cardDark)
        Text('🏠').fontSize(32)
      }
      Text(this.homeName || '未命名家庭').fontSize(20).fontWeight(FontWeight.Bold)
        .fontColor(this.t().textPri).letterSpacing(0.5).margin({ top: 12 })
      Text(this.homeAddress || '未填写地址').fontSize(12).fontColor(this.t().textSec)
        .margin({ top: 4 })
      if (this.homeRole) {
        Text(roleLabel(this.homeRole))
          .fontSize(11).fontColor(this.t().wood)
          .padding({ left: 10, right: 10, top: 3, bottom: 3 })
          .backgroundColor(this.t().woodLight).borderRadius(10)
          .margin({ top: 10 })
      }
    }
    .width('100%').padding({ top: 8, bottom: 24 })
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
  EditableFieldBuilder(label: string, value: string, onChange: (v: string) => void,
    focused: boolean, onFocus: () => void, onBlur: () => void) {
    Row() {
      Text(label).fontSize(14).fontColor(this.t().textSec).width(110)
      TextInput({ text: value, placeholder: '请输入' })
        .fontSize(15).fontColor(this.t().textPri)
        .layoutWeight(1)
        .backgroundColor(Color.Transparent).border({ width: 0 })
        .onChange(onChange).onFocus(onFocus).onBlur(onBlur)
    }
    .width('92%').height(54).borderRadius(14)
    .backgroundColor(this.t().cardWhite)
    .padding({ left: 16, right: 12 })
    .margin({ left: 16, right: 16, top: 10 })
  }

  @Builder
  InfoRowBuilder(label: string, value: string) {
    Row() {
      Text(label).fontSize(14).fontColor(this.t().textSec).width(110)
      Text(value).fontSize(15).fontColor(this.t().textPri).layoutWeight(1)
    }
    .width('92%').height(54).borderRadius(14)
    .backgroundColor(this.t().cardWhite)
    .padding({ left: 16, right: 12 })
    .margin({ left: 16, right: 16, top: 10 })
  }
}
