// pages/mine/FAQPage.ets
// 常见问题
import { router } from '@kit.ArkUI';
import { getThemeTokens, ThemeTokens } from '../../common/DesignTokens';

interface FAQItem {
  id: number;
  question: string;
  answer: string;
  isExpanded: boolean;
}

@Entry
@Component
struct FAQPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State faqs: FAQItem[] = [
    {
      id: 1,
      question: '设备如何配网?',
      answer: '1. 确保设备处于配网模式(指示灯快闪)\n2. 打开 App 点击"添加设备"\n3. 选择设备类型,输入 Wi-Fi 密码\n4. 等待配对完成即可。\n注意:仅支持 2.4GHz Wi-Fi。',
      isExpanded: false
    },
    {
      id: 2,
      question: '设备离线怎么处理?',
      answer: '1. 检查设备是否断电\n2. 检查 Wi-Fi 网络是否正常\n3. 尝试重新插拔设备电源\n4. 如仍离线,请删除设备后重新配网。',
      isExpanded: false
    },
    {
      id: 3,
      question: '如何创建智能场景?',
      answer: '在「场景」页面点击右上角 + 创建场景,设置触发条件和执行动作即可。',
      isExpanded: false
    },
    {
      id: 4,
      question: '如何邀请家人加入家庭?',
      answer: '在「我的」→「成员管理」中房主可以生成 6 位邀请码,家人在 App 输入家庭 ID 和邀请码即可加入。',
      isExpanded: false
    },
    {
      id: 5,
      question: '忘记密码怎么办?',
      answer: '在登录页点击「修改密码」(如已登录)或联系客服重置密码。',
      isExpanded: false
    }
  ];

  private toggle(id: number) {
    const arr: FAQItem[] = [];
    for (let i = 0; i < this.faqs.length; i++) {
      const f = this.faqs[i];
      if (f.id === id) {
        const nf: FAQItem = {
          id: f.id, question: f.question, answer: f.answer,
          isExpanded: !f.isExpanded
        };
        arr.push(nf);
      } else {
        arr.push(f);
      }
    }
    this.faqs = arr;
  }

  build() {
    Column() {
      this.TitleBarBuilder()
      Scroll() {
        Column() {
          this.HintBuilder()
          ForEach(this.faqs, (f: FAQItem) => {
            this.FAQItemBuilder(f)
          }, (f: FAQItem) => `f_${f.id}`)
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
      Text('常见问题').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
      Blank()
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  HintBuilder() {
    Row() {
      Text('💡').fontSize(22)
      Text('点击问题查看详细解答').fontSize(13).fontColor(this.t().textSec).margin({ left: 8 })
    }
    .padding({ left: 18, top: 14, bottom: 14 })
    .margin({ left: 16, right: 16 })
    .borderRadius(16).backgroundColor(this.t().cardWhite)
  }

  @Builder
  FAQItemBuilder(f: FAQItem) {
    Column() {
      Row() {
        Text(f.question).fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.t().textPri)
          .layoutWeight(1)
        Text(f.isExpanded ? '−' : '+').fontSize(20).fontColor(this.t().wood)
          .padding({ left: 12 })
      }
      .width('100%')
      .onClick(() => { this.toggle(f.id); })

      if (f.isExpanded) {
        Text(f.answer).fontSize(13).fontColor(this.t().textSec)
          .lineHeight(20)
          .padding({ top: 12 })
          .width('100%')
      }
    }
    .width('92%').padding({ left: 18, right: 18, top: 14, bottom: 14 })
    .borderRadius(16).backgroundColor(this.t().cardWhite)
    .margin({ left: 16, right: 16, top: 10 })
  }
}
