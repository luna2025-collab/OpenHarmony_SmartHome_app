// pages/AddRoomPage.ets
// 创建/编辑房间
import { router, promptAction } from '@kit.ArkUI';
import { RoomApi } from '../api/RoomApi';
import { UserApi, HomeItem } from '../api/UserApi';
import { getThemeTokens, ThemeTokens } from '../common/DesignTokens';

interface RoomTypeOption {
  key: string;
  label: string;
  iconRes: Resource;  // 2026-07-18: 由 emoji 改为 SVG 资源,与 RoomManagePage/HomePage 同步
}

@Entry
@Component
struct AddRoomPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State homeId: number = 0;
  @State name: string = '';
  @State selectedType: string = 'living_room';
  @State nameFocus: boolean = false;
  @State isSubmitting: boolean = false;
  @State errorMsg: string = '';
  private roomApi: RoomApi = new RoomApi();
  private userApi: UserApi = new UserApi();

  // 2026-07-18: iconRes 与 RoomManagePage.roomTypes 完全同步(共用同一份 SVG),
  //   加 'custom' 类型与 RoomManagePage 对齐
  private roomTypes: RoomTypeOption[] = [
    { key: 'living_room', label: '客厅',   iconRes: $r('app.media.icon_livingroom') },
    { key: 'dining_room', label: '餐厅',   iconRes: $r('app.media.icon_Restaurant') },
    { key: 'study',       label: '书房',   iconRes: $r('app.media.icon_study') },
    { key: 'bedroom',     label: '卧室',   iconRes: $r('app.media.icon_bedroom') },
    { key: 'bathroom',    label: '浴室',   iconRes: $r('app.media.icon_bathroom') },
    { key: 'kitchen',     label: '厨房',   iconRes: $r('app.media.icon_Kitchen') },
    { key: 'balcony',     label: '阳台',   iconRes: $r('app.media.icon_balcony') },
    { key: 'corridor',    label: '走廊',   iconRes: $r('app.media.icon_corridor') },
    { key: 'custom',      label: '自定义', iconRes: $r('app.media.icon_Customize') }
  ];

  aboutToAppear() {
    const params = router.getParams() as Record<string, Object> | undefined;
    if (params && params['homeId'] !== undefined) {
      this.homeId = Number(params['homeId']);
    }
  }

  private async handleCreate() {
    this.errorMsg = '';
    if (!this.name.trim()) {
      this.errorMsg = '请输入房间名称';
      return;
    }
    if (this.homeId <= 0) {
      this.homeId = await this.loadFirstHomeId();
      if (this.homeId <= 0) {
        this.errorMsg = '未找到家庭,请先加入家庭';
        return;
      }
    }
    this.isSubmitting = true;
    try {
      await this.roomApi.create({
        homeId: this.homeId,
        name: this.name.trim(),
        type: this.selectedType
      });
      promptAction.showToast({ message: '房间已创建' });
      router.back();
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      this.errorMsg = msg;
    } finally {
      this.isSubmitting = false;
    }
  }

  private async loadFirstHomeId(): Promise<number> {
    try {
      const homes = await this.userApi.getMyHomes();
      return homes.length > 0 ? homes[0].id : 0;
    } catch (e) { return 0; }
  }

  build() {
    Column() {
      this.TitleBarBuilder()
      Scroll() {
        Column() {
          this.InputBuilder()
          this.TypeGridBuilder()
          if (this.errorMsg) {
            Row() {
              Text('⚠').fontSize(12).fontColor(this.t().danger)
              Text(this.errorMsg).fontSize(13).fontColor(this.t().danger).margin({ left: 6 })
            }.width('100%').padding({ left: 28, top: 4 })
          }
          Button(this.isSubmitting ? '创建中…' : '创建房间')
            .width('88%').height(48)
            .fontSize(16).fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .backgroundColor(this.isSubmitting ? this.t().woodSoft : this.t().wood)
            .borderRadius(24)
            .margin({ top: 28 })
            .enabled(!this.isSubmitting)
            .onClick(() => { this.handleCreate(); })
        }
        .width('100%').padding({ top: 16 })
      }
      .layoutWeight(1).scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
    }
    .width('100%').height('100%').backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('‹').fontSize(28).fontColor(this.t().textPri).padding({ right: 8 })
        .onClick(() => { router.back(); })
      Text('创建房间').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  InputBuilder() {
    Column() {
      Text('房间名称').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        .width('100%').padding({ left: 4, top: 8, bottom: 10 })
      Row() {
        Text('🏠').fontSize(18).margin({ right: 10 })
        TextInput({ placeholder: '例如:主卧、客厅', text: this.name })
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
    }
    .width('100%').padding({ left: 28, right: 28 })
  }

  @Builder
  TypeGridBuilder() {
    Column() {
      Text('房间类型').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        .width('100%').padding({ left: 4, top: 24, bottom: 12 })
      Grid() {
        ForEach(this.roomTypes, (t: RoomTypeOption) => {
          GridItem() {
            Column() {
              // 2026-07-18: emoji → SVG,与 RoomManagePage/HomePage 同步
              Image(t.iconRes)
                .width(30).height(30)
                .fillColor(this.selectedType === t.key ? '#a67c52' : '#8c7f70')
                .objectFit(ImageFit.Contain)
              Text(t.label).fontSize(12)
                .fontColor(this.selectedType === t.key ? this.t().wood : this.t().textSec)
                .margin({ top: 4 })
            }
            .width('100%').height(78)
            .borderRadius(14)
            .backgroundColor(this.selectedType === t.key ? this.t().cardWhite : this.t().cardWhite)
            .border({
              width: this.selectedType === t.key ? 1.5 : 0,
              color: this.t().gold
            })
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
            .onClick(() => { this.selectedType = t.key; })
          }
        }, (t: RoomTypeOption) => t.key)
      }
      .columnsTemplate('1fr 1fr 1fr 1fr')
      .columnsGap(10).rowsGap(10)
      .padding({ left: 16, right: 16 })
    }
    .width('100%')
  }
}
