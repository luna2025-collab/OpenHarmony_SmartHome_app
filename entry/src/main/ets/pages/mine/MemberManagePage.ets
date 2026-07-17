// pages/mine/MemberManagePage.ets
// 家庭成员管理(集成后端)
import { router, promptAction } from '@kit.ArkUI';
import { UserApi, HomeItem } from '../../api/UserApi';
import { HomeMemberApi } from '../../api/HomeMemberApi';
import { roleLabel, getThemeTokens, ThemeTokens } from '../../common/DesignTokens';
import { HomeMemberVO } from '../../api/ApiTypes';

class InviteParams {
  homeId: number;
  homeName: string;
  constructor(homeId: number, homeName: string) {
    this.homeId = homeId;
    this.homeName = homeName;
  }
}

@Entry
@Component
struct MemberManagePage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State homeId: number = 0;
  @State homeName: string = '';
  @State homeRole: string = '';
  @State members: HomeMemberVO[] = [];
  @State isLoading: boolean = true;
  @State currentUserId: number = 0;
  private memberApi: HomeMemberApi = new HomeMemberApi();
  private userApi: UserApi = new UserApi();

  aboutToAppear() {
    const params = router.getParams() as Record<string, Object> | undefined;
    if (params && params['homeId'] !== undefined) {
      this.homeId = Number(params['homeId']);
      this.homeName = String(params['homeName'] ?? '');
      this.homeRole = String(params['homeRole'] ?? '');
    }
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
      // 当前用户
      try {
        const me = await this.userApi.getMyProfile();
        this.currentUserId = me.id;
      } catch (e) { /* ignore */ }
      // 若无 homeId,从第一个家庭获取
      if (this.homeId <= 0) {
        const homes = await this.userApi.getMyHomes();
        if (homes.length > 0) {
          this.homeId = homes[0].id;
          this.homeName = homes[0].name;
          this.homeRole = homes[0].role;
        }
      }
      // 成员列表
      if (this.homeId > 0) {
        this.members = await this.memberApi.listMembers(this.homeId);
      }
    } catch (err) {
      console.error(`MemberManagePage: 加载失败 - ${JSON.stringify(err)}`);
    } finally {
      this.isLoading = false;
    }
  }

  private async removeMember(m: HomeMemberVO) {
    if (m.userId === this.currentUserId) {
      promptAction.showToast({ message: '不能移除自己' });
      return;
    }
    if (m.role === 'owner') {
      promptAction.showToast({ message: '不能移除房主' });
      return;
    }
    try {
      await this.memberApi.removeMember(m.id);
      this.members = this.members.filter(x => x.id !== m.id);
      promptAction.showToast({ message: '已移除' });
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
    }
  }

  private async exitHome() {
    promptAction.showDialog({
      title: '退出家庭',
      message: '确定要退出该家庭吗?',
      buttons: [
        { text: '取消', color: this.t().textSec },
        { text: '退出', color: this.t().danger }
      ]
    }).then(async (r) => {
      if (r.index === 1) {
        try {
          await this.memberApi.exitHome(this.homeId);
          promptAction.showToast({ message: '已退出家庭' });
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
        this.LoadingView()
      } else {
        Scroll() {
          Column() {
            this.HomeCardBuilder()
            this.ActionRowBuilder()
            this.MemberListBuilder()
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
      Text('成员管理').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  HomeCardBuilder() {
    Row() {
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(48).height(48).fill(this.t().wood)
        Text('🏠').fontSize(24)
      }
      Column() {
        Text(this.homeName).fontSize(16).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
        Text(`家庭 ID: ${this.homeId}  ·  成员 ${this.members.length} 人`)
          .fontSize(12).fontColor(this.t().textSec).margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start).margin({ left: 12 }).layoutWeight(1)
    }
    .width('92%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .borderRadius(16).backgroundColor(this.t().cardWhite)
  }

  @Builder
  ActionRowBuilder() {
    Row() {
      if (this.homeRole === 'owner') {
        Column() {
          Circle().width(48).height(48).fill(this.t().woodLight)
          Stack({ alignContent: Alignment.Center }) {
            Text('🎫').fontSize(22)
          }
          .width(48).height(48).offset({ x: 0, y: -48 })
          Text('邀请家人').fontSize(12).fontColor(this.t().textPri).margin({ top: 8 })
        }
        .alignItems(HorizontalAlign.Center)
        .layoutWeight(1)
        .onClick(() => {
          const p = new InviteParams(this.homeId, this.homeName);
          router.pushUrl({
            url: 'pages/InviteCodePage',
            params: p
          });
        })
      }
      Column() {
        Circle().width(48).height(48).fill(this.t().woodLight)
        Stack({ alignContent: Alignment.Center }) {
          Text('↪').fontSize(22)
        }
        .width(48).height(48).offset({ x: 0, y: -48 })
        Text('加入家庭').fontSize(12).fontColor(this.t().textPri).margin({ top: 8 })
      }
      .alignItems(HorizontalAlign.Center)
      .layoutWeight(1)
      .onClick(() => {
        router.pushUrl({ url: 'pages/JoinHomePage' });
      })
      if (this.homeRole !== 'owner') {
        Column() {
          Circle().width(48).height(48).fill(this.t().dangerSoft)
          Stack({ alignContent: Alignment.Center }) {
            Text('🚪').fontSize(22)
          }
          .width(48).height(48).offset({ x: 0, y: -48 })
          Text('退出家庭').fontSize(12).fontColor(this.t().danger).margin({ top: 8 })
        }
        .alignItems(HorizontalAlign.Center)
        .layoutWeight(1)
        .onClick(() => { this.exitHome(); })
      }
    }
    .width('92%').padding({ top: 12, bottom: 12 })
    .margin({ top: 10 })
  }

  @Builder
  MemberListBuilder() {
    Column() {
      Row() {
        Column().width(14).height(2).backgroundColor(this.t().gold)
          .borderRadius(1).margin({ right: 8 })
        Text(`家庭成员(${this.members.length})`)
          .fontSize(14).fontWeight(FontWeight.Bold).fontColor(this.t().textPri).letterSpacing(1)
      }
      .width('100%').padding({ left: 4, bottom: 8 })

      if (this.members.length === 0) {
        Column() {
          Text('👨‍👩‍👧').fontSize(40).opacity(0.5)
          Text('暂无成员').fontSize(13).fontColor(this.t().textSec).margin({ top: 8 })
        }
        .width('100%').padding(40)
        .alignItems(HorizontalAlign.Center)
      } else {
        ForEach(this.members, (m: HomeMemberVO, idx: number) => {
          this.MemberCardBuilder(m, idx === this.members.length - 1)
        }, (m: HomeMemberVO) => `m_${m.id}`)
      }
    }
    .width('92%')
    .borderRadius(16).backgroundColor(this.t().cardWhite)
    .padding({ top: 14, bottom: 6 })
  }

  @Builder
  MemberCardBuilder(m: HomeMemberVO, isLast: boolean) {
    Row() {
      Stack() {
        if (m.avatar) {
          Image(m.avatar).width(44).height(44).borderRadius(22).objectFit(ImageFit.Cover)
        } else {
          Circle().width(44).height(44).fill(this.t().wood)
          Text(m.nickname ? m.nickname.charAt(0).toUpperCase() : '?')
            .fontSize(18).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
        }
      }
      Column() {
        Row() {
          Text(m.nickname || '成员').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
          Text(roleLabel(m.role))
            .fontSize(11).fontColor(this.t().wood)
            .padding({ left: 6, right: 6, top: 1, bottom: 1 })
            .backgroundColor(this.t().woodLight).borderRadius(6)
            .margin({ left: 8 })
        }
        Text(m.joinTime ? `加入于 ${m.joinTime.substring(0, 10)}` : '已加入')
          .fontSize(11).fontColor(this.t().textSec).margin({ top: 3 })
      }
      .alignItems(HorizontalAlign.Start).margin({ left: 12 }).layoutWeight(1)

      if (this.homeRole === 'owner' && m.userId !== this.currentUserId && m.role !== 'owner') {
        Text('移除')
          .fontSize(12).fontColor(this.t().danger)
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .backgroundColor(this.t().dangerSoft).borderRadius(10)
          .onClick(() => { this.removeMember(m); })
      }
    }
    .width('100%').padding({ left: 16, right: 16, top: 10, bottom: 10 })
    if (!isLast) {
      Row().width('100%').height(0.5).backgroundColor(this.t().border).margin({ left: 70, right: 16 })
    }
  }

  @Builder
  LoadingView() {
    Column() {
      LoadingProgress().width(40).height(40).color(this.t().wood)
      Text('加载中…').fontSize(13).fontColor(this.t().textSec).margin({ top: 12 })
    }
    .width('100%').layoutWeight(1)
    .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
  }
}
