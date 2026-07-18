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
  // 2026-07-18: 城市弹窗(bindSheet 抽屉)显示状态
  @State showAddressSheet: boolean = false;
  // 2026-07-18: 当前选中的城市在 cityOptions 里的索引(-1 表示地址不在列表)
  @State cityIndex: number = -1;
  private userApi: UserApi = new UserApi();

  // 2026-07-18: 中国主要城市下拉列表(下拉选择家庭地址用)
  //   涵盖直辖市 + 主要省会 + 计划单列市 + 热门二线,共 ~35 个
  private cityOptions: SelectOption[] = [
    // 直辖市
    { value: '北京' }, { value: '上海' }, { value: '天津' }, { value: '重庆' },
    // 广东
    { value: '广州' }, { value: '深圳' }, { value: '佛山' }, { value: '东莞' },
    // 江浙沪
    { value: '杭州' }, { value: '南京' }, { value: '苏州' }, { value: '宁波' }, { value: '无锡' },
    // 沿海/计划单列
    { value: '厦门' }, { value: '青岛' }, { value: '大连' },
    // 中部
    { value: '武汉' }, { value: '长沙' }, { value: '郑州' }, { value: '合肥' }, { value: '南昌' },
    // 西部
    { value: '成都' }, { value: '西安' }, { value: '昆明' }, { value: '贵阳' },
    { value: '南宁' }, { value: '兰州' }, { value: '西宁' }, { value: '银川' },
    { value: '乌鲁木齐' }, { value: '呼和浩特' },
    // 北方
    { value: '济南' }, { value: '石家庄' }, { value: '沈阳' }, { value: '长春' }, { value: '哈尔滨' }, { value: '太原' },
    // 其它
    { value: '海口' }, { value: '三亚' }
  ];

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
    // 2026-07-18: 把 homeAddress 同步到下拉选择器的 selected 索引
    //   找不到就保持 -1(value 显示原始地址,但下拉高亮 +1 / 不选中)
    //   SelectOption.value 是 ResourceStr(string|Resource),用 typeof 收窄成 string 才能
    //   与 string 类型的 homeAddress 安全比较/赋值
    let found: number = -1;
    for (let i = 0; i < this.cityOptions.length; i++) {
      const cv: ResourceStr = this.cityOptions[i].value;
      if (typeof cv === 'string' && cv === this.homeAddress) {
        found = i;
        break;
      }
    }
    this.cityIndex = found;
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
              this.nameFocus, () => { this.nameFocus = true; },
              () => { this.nameFocus = false; })
            // 2026-07-18: 家庭地址改为下拉选择(中国主要城市),不再手动填写
            this.AddressPickerBuilder()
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

  // 2026-07-18: 家庭地址下拉选择(改为点击字段触发 bindSheet 半屏抽屉)
  //   Select 组件弹层在窄屏挤压难看,改用自绘半屏卡片,选项行 56 高(原 44),
  //   字 16(原 15)更清晰
  @Builder
  AddressPickerBuilder() {
    Row() {
      Text('家庭地址(可选)').fontSize(14).fontColor(this.t().textSec).width(110)
      Row() {
        Text(this.homeAddress || '请选择城市')
          .fontSize(15)
          .fontColor(this.homeAddress ? this.t().textPri : this.t().textTert)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Image($r('sys.media.ohos_ic_public_arrow_down'))
          .width(14).height(14)
          .fillColor(this.t().textSec)
          .margin({ left: 6 })
      }
      .layoutWeight(1)
      .height('100%')
      .alignItems(VerticalAlign.Center)
      .onClick(() => { this.showAddressSheet = true; })
    }
    .width('92%').height(54).borderRadius(14)
    .backgroundColor(this.t().cardWhite)
    .padding({ left: 16, right: 12 })
    .margin({ left: 16, right: 16, top: 10 })
    // bindSheet 半屏抽屉,显示 AddressSheetBuilder
    //   显式用像素高度 560 (SheetSize enum 不同 API 版本不一,数字最稳)
    .bindSheet($$this.showAddressSheet, this.AddressSheetBuilder(), {
      height: 560,
      backgroundColor: this.t().cardWhite,
      dragBar: true,
      showClose: true,
      enableOutsideInteractive: true,
      onDisappear: () => { this.showAddressSheet = false; }
    })
  }

  // 2026-07-18: 城市选择半屏弹窗内容
  //   - 顶部标题 + 当前选中状态
  //   - 中间滚动列表,每个城市 56 高,选中态右侧 ✓
  //   - 底部"取消"按钮
  @Builder
  AddressSheetBuilder() {
    Column() {
      // ===== 标题 =====
      Row() {
        Text('选择城市').fontSize(18).fontWeight(FontWeight.Bold)
          .fontColor(this.t().textPri).layoutWeight(1)
        Text(this.homeAddress ? `当前: ${this.homeAddress}` : '未选择')
          .fontSize(12).fontColor(this.t().textTert)
      }
      .width('100%').padding({ left: 20, right: 20, top: 16, bottom: 12 })

      // ===== 滚动列表 =====
      Scroll() {
        Column() {
          ForEach(this.cityOptions, (city: SelectOption, index: number) => {
            Row() {
              // 2026-07-18: Text 接受 ResourceStr,这里 city.value 直接传入 OK
              Text(city.value).fontSize(16)
                .fontColor(this.cityIndex === index ? this.t().wood : this.t().textPri)
                .fontWeight(this.cityIndex === index ? FontWeight.Medium : FontWeight.Normal)
                .layoutWeight(1)
              if (this.cityIndex === index) {
                Text('✓').fontSize(18).fontColor(this.t().wood)
              }
            }
            .width('100%').height(56)
            .padding({ left: 20, right: 20 })
            .backgroundColor(this.cityIndex === index ? this.t().woodLight : Color.Transparent)
            .onClick(() => {
              this.cityIndex = index;
              // 2026-07-18: SelectOption.value 类型是 ResourceStr (string | Resource),
              //   城市下拉只用字符串字面量,但 ArkTS 严格模式不允许 Resource → string 直接 cast
              //   用 typeof 类型守卫做安全 narrowing
              if (typeof city.value === 'string') {
                this.homeAddress = city.value;
              }
              this.showAddressSheet = false;
            })

            if (index < this.cityOptions.length - 1) {
              Row().width('100%').height(0.5)
                .backgroundColor(this.t().border)
                .margin({ left: 20, right: 20 })
            }
          }, (city: SelectOption) => {
            // 2026-07-18: ForEach 的 keyGenerator 签名是 (item: T) => string,没有 index 参数
            //   这里走 typeof narrowing 把 city.value 收成 string 直接返回
            //   城市名唯一,不会重复 key
            const v: ResourceStr = city.value;
            return typeof v === 'string' ? v : 'opt';
          })
        }
        .width('100%')
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.t().cardWhite)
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
