// pages/mine/ProfilePage.ets
// 头像昵称 + 性别编辑
import { router, promptAction } from '@kit.ArkUI';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { UserApi } from '../../api/UserApi';
import { OssApi } from '../../api/OssApi';
import { getThemeTokens, ThemeTokens } from '../../common/DesignTokens';
import { UserVO } from '../../api/ApiTypes';

@Entry
@Component
struct ProfilePage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @StorageLink('global_username') nickname: string = '未登录';
  @State avatar: string = '';
  @State gender: number = 0; // 0未知 1男 2女
  @State editingNickname: boolean = false;
  @State tempNickname: string = '';
  @State isSaving: boolean = false;
  private userApi: UserApi = new UserApi();
  private ossApi: OssApi = new OssApi();

  aboutToAppear() {
    this.loadProfile();
  }

  private async loadProfile() {
    try {
      const data = await this.userApi.getMyProfile();
      this.nickname = data.nickname || data.username;
      this.avatar = data.avatar || '';
      this.gender = data.gender ?? 0;
    } catch (err) {
      console.error(`ProfilePage: 加载失败 - ${JSON.stringify(err)}`);
    }
  }

  private async pickAndUploadAvatar(): Promise<void> {
    try {
      const picker = new photoAccessHelper.PhotoViewPicker();
      const result = await picker.select({
        MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE,
        maxSelectNumber: 1
      });
      if (!result.photoUris || result.photoUris.length === 0) return;
      const url = await this.ossApi.uploadFile(result.photoUris[0], 'avatar');
      this.avatar = url;
      promptAction.showToast({ message: '头像已上传,请点击保存' });
    } catch (err) {
      console.error(`ProfilePage: 上传头像失败 - ${JSON.stringify(err)}`);
      promptAction.showToast({ message: '头像上传失败' });
    }
  }

  private async saveProfile() {
    this.isSaving = true;
    try {
      await this.userApi.updateMyProfile({
        nickname: this.nickname,
        avatar: this.avatar,
        gender: this.gender
      });
      // 实时更新 AppStorage,触发所有 @StorageLink 页面自动刷新
      AppStorage.setOrCreate<string>('global_username', this.nickname);
      AppStorage.setOrCreate<string>('global_avatar', this.avatar);
      // 重新从后端拉取最新数据,确保一致性
      await this.loadProfile();
      promptAction.showToast({ message: '保存成功' });
      router.back();
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      promptAction.showToast({ message: msg });
    } finally {
      this.isSaving = false;
    }
  }

  build() {
    Column() {
      this.TitleBarBuilder()
      Scroll() {
        Column() {
          this.AvatarSection()
          this.NicknameSection()
          this.GenderSection()
          this.SaveButtonBuilder()
        }
        .width('100%')
        .padding({ top: 16, bottom: 32 })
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
    Row() {
      Text('‹').fontSize(28).fontColor(this.t().textPri).padding({ right: 8 })
        .onClick(() => { router.back(); })
      Text('个人资料').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
    }
    .width('100%')
    .padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  AvatarSection() {
    Column() {
      Row() {
        Text('头像').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
          .layoutWeight(1)
        Text('点击更换')
          .fontSize(12).fontColor(this.t().wood)
          .onClick(() => { this.pickAndUploadAvatar(); })
      }
      .width('100%')
      .padding({ top: 16, bottom: 10 })

      Row() {
        Stack() {
          if (this.avatar) {
            Image(this.avatar).width(80).height(80).borderRadius(40)
              .objectFit(ImageFit.Cover)
          } else {
            Circle().width(80).height(80).fill(this.t().wood)
            Text(this.nickname ? this.nickname.charAt(0).toUpperCase() : 'U')
              .fontSize(32).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
          }
        }
        .width(84).height(84).borderRadius(42)
        .border({ width: 1.5, color: this.t().gold + '88' })
        .padding(2)

        Column() {
          Text('支持 JPG / PNG,大小 2MB 以内')
            .fontSize(12).fontColor(this.t().textSec)
          Text('建议尺寸 400 x 400').fontSize(12).fontColor(this.t().textSec).margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 20 })
        .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 16, bottom: 16 })
      .borderRadius(16)
      .backgroundColor(this.t().cardWhite)
      .onClick(() => { this.pickAndUploadAvatar(); })
    }
    .width('100%')
    .padding({ left: 18, right: 18 })
  }

  @Builder
  NicknameSection() {
    Column() {
      Text('昵称').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        .width('100%').padding({ top: 20, bottom: 10 })
      Row() {
        if (this.editingNickname) {
          TextInput({ text: this.tempNickname, placeholder: '请输入昵称' })
            .fontSize(15).fontColor(this.t().textPri)
            .layoutWeight(1).maxLength(20)
            .backgroundColor(this.t().inputBg)
            .borderRadius(10)
            .padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .onChange((v: string) => { this.tempNickname = v; })
          Text('保存')
            .fontSize(14).fontColor(this.t().wood).fontWeight(FontWeight.Medium)
            .margin({ left: 12 })
            .onClick(() => {
              const trimmed = this.tempNickname.trim();
              if (trimmed.length === 0) {
                promptAction.showToast({ message: '昵称不能为空' });
                return;
              }
              this.nickname = trimmed;
              this.editingNickname = false;
            })
        } else {
          Text(this.nickname).fontSize(16).fontColor(this.t().textPri).layoutWeight(1)
          Image($r('sys.media.ohos_ic_public_arrow_right'))
            .width(20).height(20).fillColor(this.t().woodSoft)
        }
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 16, bottom: 16 })
      .borderRadius(16)
      .backgroundColor(this.t().cardWhite)
      .onClick(() => {
        if (!this.editingNickname) {
          this.tempNickname = this.nickname;
          this.editingNickname = true;
        }
      })
    }
    .width('100%')
    .padding({ left: 18, right: 18 })
  }

  @Builder
  GenderSection() {
    Column() {
      Text('性别').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
        .width('100%').padding({ top: 20, bottom: 10 })
      Row() {
        this.GenderChip('保密', 0)
        this.GenderChip('男', 1)
        this.GenderChip('女', 2)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 16, bottom: 16 })
      .borderRadius(16)
      .backgroundColor(this.t().cardWhite)
      .justifyContent(FlexAlign.SpaceBetween)
    }
    .width('100%')
    .padding({ left: 18, right: 18 })
  }

  @Builder
  GenderChip(label: string, value: number) {
    Column() {
      Text(label).fontSize(14)
        .fontColor(this.gender === value ? '#FFFFFF' : this.t().textPri)
        .fontWeight(this.gender === value ? FontWeight.Medium : FontWeight.Normal)
    }
    .width('30%')
    .height(38)
    .borderRadius(10)
    .backgroundColor(this.gender === value ? this.t().wood : this.t().inputBg)
    .justifyContent(FlexAlign.Center)
    .onClick(() => { this.gender = value; })
  }

  @Builder
  SaveButtonBuilder() {
    Button(this.isSaving ? '保存中...' : '保存修改')
      .width('90%')
      .height(48)
      .fontSize(16).fontWeight(FontWeight.Medium)
      .fontColor('#FFFFFF')
      .backgroundColor(this.isSaving ? this.t().woodSoft : this.t().wood)
      .borderRadius(24)
      .margin({ top: 32 })
      .enabled(!this.isSaving)
      .onClick(() => { this.saveProfile(); })
  }
}
