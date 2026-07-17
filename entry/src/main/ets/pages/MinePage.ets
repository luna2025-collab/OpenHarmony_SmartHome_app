// pages/MinePage.ets
// 我的中心
import { router } from '@kit.ArkUI';
import { UserApi } from '../api/UserApi';
import { getThemeTokens, ThemeTokens } from '../common/DesignTokens';
import { UserVO } from '../api/ApiTypes';

interface MenuItem {
  title: string;
  subTitle?: string;
  icon: string;
  route: string;
  badge?: string;
}

interface MenuSection {
  sectionTitle: string;
  items: MenuItem[];
}

@Entry
@Component
export struct MinePage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @StorageLink('global_username') nickname: string = '未登录';
  @StorageLink('global_token') token: string = '';
  @State avatar: string = '';
  @State role: string = '';
  @State userId: number = 0;
  @State isLoaded: boolean = false;
  @StorageProp('currentBreakpoint') currentBreakpoint: string = 'sm';
  private userApi: UserApi = new UserApi();

  private menuSections: MenuSection[] = [
    {
      sectionTitle: '个人信息',
      items: [
        { title: '头像昵称', subTitle: '查看、修改个人头像与昵称', icon: '👤', route: 'pages/mine/ProfilePage' },
        { title: '账号安全', subTitle: '手机号、登录密码管理', icon: '🔐', route: 'pages/mine/AccountSecurityPage' }
      ]
    },
    {
      sectionTitle: '家庭管理',
      items: [
        { title: '成员管理', subTitle: '邀请家人、查看成员', icon: '👨‍👩‍👧', route: 'pages/mine/MemberManagePage' },
        { title: '房间管理', subTitle: '创建/编辑/删除房间', icon: '🏠', route: 'pages/RoomManagePage' },
        { title: '家庭信息', subTitle: '修改家庭名称、地址', icon: '🏡', route: 'pages/mine/HomeInfoEditPage' }
      ]
    },
    {
      sectionTitle: '智能助手',
      items: [
        { title: 'AI 智能问答', subTitle: '与 AI 助手对话', icon: '🤖', route: 'pages/mine/WebAIChatPage' },
        { title: '自动化规则', subTitle: '管理触发式自动化任务', icon: '⚡', route: 'pages/AutomationPage' }
      ]
    },
    {
      sectionTitle: '应用设置',
      items: [

        { title: '本月用电量', subTitle: '查看本月用电', icon: '💬', route: 'pages/mine/PowerPage' },
        { title: '服务器设置', subTitle: '后端 API 地址、连接测试', icon: '🌐', route: 'pages/SettingsPage' },
        { title: '通用设置', subTitle: '缓存、版本、退出登录', icon: '⚙️', route: 'pages/mine/GeneralSettingsPage' },
        { title: '帮助与反馈', subTitle: '常见问题、在线客服', icon: '💬', route: 'pages/mine/FAQPage' }
      ]
    }
  ];

  aboutToAppear() {
    if (this.token) {
      this.loadUserProfile();
    }
  }

  private async loadUserProfile() {
    try {
      const data = await this.userApi.getMyProfile();
      this.avatar = data.avatar || '';
      this.nickname = data.nickname || data.username;
      this.role = data.role;
      this.userId = data.id;
      AppStorage.setOrCreate<string>('global_username', this.nickname);
      AppStorage.setOrCreate<string>('global_user_role', this.role);
    } catch (err) {
      console.error(`MinePage: 加载用户信息失败 - ${JSON.stringify(err)}`);
    } finally {
      this.isLoaded = true;
    }
  }

  navigateTo(route: string): void {
    // 房间管理 / 成员管理:在子页面中自动加载家庭信息
    router.pushUrl({ url: route });
  }

  build() {
    Column() {
      this.TitleBarBuilder()
      Scroll() {
        Column() {
          this.UserInfoCardBuilder()
          ForEach(this.menuSections, (section: MenuSection) => {
            this.SectionBuilder(section);
          }, (s: MenuSection) => s.sectionTitle)
          this.FooterMarkBuilder()
        }
        .width('100%')
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.t().bg)
  }

  @Builder
  TitleBarBuilder() {
    Stack({ alignContent: Alignment.Center }) {
      Row()
        .width('100%').height('100%')
        .linearGradient({
          direction: GradientDirection.Bottom,
          colors: [[this.t().wood, 0.0], [this.t().woodDeep, 1.0]]
        })
      Row().width(40).height(1.5).backgroundColor(this.t().gold).borderRadius(1)
        .position({ x: 0, y: 0 }).markAnchor({ x: '50%', y: 0 })
      Row() {
        Column().width(2).height(16).backgroundColor(this.t().gold).borderRadius(1)
          .margin({ right: 10 })
        Text('我的')
          .fontSize(19).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').letterSpacing(1)
        Blank()
        Text('⚙')
          .fontSize(22).fontColor('#FFFFFF').opacity(0.85)
          .padding({ left: 8 })
          .onClick(() => { this.navigateTo('pages/mine/GeneralSettingsPage'); })
      }
      .width('100%')
      .padding({ left: 20, right: 16 })
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .height(72)
  }

  @Builder
  UserInfoCardBuilder() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Column() {
        Row()
          .width('100%').height(1.5)
          .linearGradient({
            direction: GradientDirection.Left,
            colors: [[0x00000000, 0.0], [this.t().gold, 0.5], [0x00000000, 1.0]]
          })
          .opacity(0.5)
        Row() {
          Stack() {
            if (this.avatar) {
              Image(this.avatar).width(64).height(64).borderRadius(32)
                .objectFit(ImageFit.Cover)
            } else {
              Circle().width(64).height(64).fill(this.t().wood)
              Text(this.nickname ? this.nickname.charAt(0).toUpperCase() : 'U')
                .fontSize(28).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
            }
          }
          .width(68).height(68).borderRadius(34)
          .border({ width: 1.5, color: this.t().gold + '88' })
          .padding(2)

          Column() {
            Text(this.nickname).fontSize(20).fontWeight(FontWeight.Bold)
              .fontColor(this.t().textPri).letterSpacing(0.5)
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            Row() {
              Column().width(2).height(8).backgroundColor(this.t().gold)
                .borderRadius(1).margin({ right: 6 })
              Text(this.userId > 0 ? `ID: ${this.userId}  ·  ${this.role || 'user'}` : '点击登录后体验完整功能')
                .fontSize(12).fontColor(this.t().textSec).letterSpacing(0.3)
            }.margin({ top: 6 })
          }
          .alignItems(HorizontalAlign.Start)
          .margin({ left: 16 })
          .layoutWeight(1)
        }
        .width('100%')
        .padding({ top: 22, bottom: 22, left: 20, right: 20 })
      }
      .width('100%')
      .linearGradient({
        direction: GradientDirection.Top,
        colors: [[this.t().cardWhite, 0.0], [this.t().cardWhiteWarm, 1.0]]
      })
      .borderRadius(20)
      .shadow({ radius: 18, color: this.t().shadowLight, offsetX: 0, offsetY: 4 })
    }
    .margin({ left: 16, right: 16, top: 18 })
    .onClick(() => {
      if (this.token) {
        this.navigateTo('pages/mine/ProfilePage');
      } else {
        router.pushUrl({ url: 'pages/LoginPage' });
      }
    })
  }

  @Builder
  SectionBuilder(section: MenuSection) {
    Column() {
      Row() {
        Column().width(16).height(2).backgroundColor(this.t().gold).borderRadius(1)
          .margin({ right: 8 })
        Text(section.sectionTitle).fontSize(14).fontWeight(FontWeight.Bold)
          .fontColor(this.t().textPri).letterSpacing(1)
      }
      .width('100%')
      .padding({ left: 20, top: 24, bottom: 10 })

      Column() {
        ForEach(section.items, (item: MenuItem, index: number) => {
          this.MenuItemBuilder(item, index, section.items.length)
        }, (item: MenuItem) => item.title)
      }
      .borderRadius(16)
      .backgroundColor(this.t().cardWhite)
      .width('100%')
      .shadow({ radius: 12, color: this.t().shadowLight, offsetX: 0, offsetY: 2 })
    }
    .width('100%')
    .padding({ left: 16, right: 16 })
  }

  @Builder
  MenuItemBuilder(item: MenuItem, index: number, total: number) {
    Row() {
      Column() {
        Text(item.icon).fontSize(20)
      }
      .width(40).height(40).borderRadius(12)
      .backgroundColor(this.t().cardDark)
      .justifyContent(FlexAlign.Center)
      .margin({ right: 14 })

      Column() {
        Text(item.title).fontSize(15).fontWeight(FontWeight.Medium)
          .fontColor(this.t().textPri).letterSpacing(0.3)
        if (item.subTitle) {
          Text(item.subTitle).fontSize(12).fontColor(this.t().textSec)
            .letterSpacing(0.3).margin({ top: 3 })
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Image($r('sys.media.ohos_ic_public_arrow_right'))
        .width(18).height(18).fillColor(this.t().gold).opacity(0.6)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 16, bottom: 16 })
    .onClick(() => {
      if (!this.token && item.route !== 'pages/LoginPage' && item.route !== 'pages/RegisterPage') {
        router.pushUrl({ url: 'pages/LoginPage' });
        return;
      }
      this.navigateTo(item.route);
    })

    if (index < total - 1) {
      Row().width('100%').height(0.5).backgroundColor(this.t().border)
        .margin({ left: 70, right: 16 })
    }
  }

  @Builder
  FooterMarkBuilder() {
    Column() {
      Row() {
        Column().width(20).height(1).backgroundColor(this.t().gold)
          .borderRadius(0.5).margin({ right: 8 })
        Text('LUMINA · 智能家居').fontSize(10).fontColor(this.t().textSec).letterSpacing(2)
        Column().width(20).height(1).backgroundColor(this.t().gold)
          .borderRadius(0.5).margin({ left: 8 })
      }
      .justifyContent(FlexAlign.Center)
      .margin({ top: 30, bottom: 8 })

      Text('Version 1.0.0').fontSize(10).fontColor(this.t().woodSoft).letterSpacing(0.5)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
    .padding({ bottom: 20 })
  }
}
