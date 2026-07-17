// pages/AIChatPage.ets
// AI 智能问答(SSE 流式响应)
import { router, promptAction } from '@kit.ArkUI';
import { AIApi } from '../api/AIApi';
import { getThemeTokens, ThemeTokens } from '../common/DesignTokens';

interface ChatBubble {
  role: 'user' | 'assistant';
  content: string;
  isStreaming?: boolean;
}

@Entry
@Component
struct AIChatPage {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State messages: ChatBubble[] = [];
  @State inputText: string = '';
  @State memoryId: number | null = null;
  @State isStreaming: boolean = false;
  @State inputFocus: boolean = false;
  private aiApi: AIApi = new AIApi();
  private scroller: Scroller = new Scroller();

  aboutToAppear() {
    this.messages.push({
      role: 'assistant',
      content: '你好,我是你的智能家居助手 🌿\n可以问我关于设备控制、场景使用等问题。'
    });
  }

  private async sendMessage() {
    const text = this.inputText.trim();
    if (!text || this.isStreaming) return;

    this.messages.push({ role: 'user', content: text });
    this.inputText = '';
    // 助手占位
    const assistantIdx = this.messages.length;
    this.messages.push({ role: 'assistant', content: '', isStreaming: true });
    this.isStreaming = true;
    this.scrollToBottom();

    try {
      const full = await this.aiApi.chatStream(
        text,
        this.memoryId,
        (delta: string) => {
          this.messages[assistantIdx] = {
            role: 'assistant',
            content: this.messages[assistantIdx].content + delta,
            isStreaming: true
          };
          this.scrollToBottom();
        },
        (complete: string) => {
          this.messages[assistantIdx] = {
            role: 'assistant',
            content: complete,
            isStreaming: false
          };
        }
      );
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      this.messages[assistantIdx] = {
        role: 'assistant',
        content: `请求失败:${msg}`,
        isStreaming: false
      };
    } finally {
      this.isStreaming = false;
      this.scrollToBottom();
    }
  }

  private scrollToBottom() {
    setTimeout(() => {
      this.scroller.scrollEdge(Edge.Bottom);
    }, 50);
  }

  build() {
    Column() {
      this.TitleBarBuilder()
      Scroll(this.scroller) {
        Column() {
          ForEach(this.messages, (m: ChatBubble, idx: number) => {
            this.BubbleBuilder(m)
          }, (m: ChatBubble, idx: number) => `m_${idx}`)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 16, bottom: 16 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .backgroundColor(this.t().bg)

      this.InputBarBuilder()
    }
    .width('100%').height('100%')
  }

  @Builder
  TitleBarBuilder() {
    Row() {
      Text('‹').fontSize(28).fontColor(this.t().textPri).padding({ right: 8 })
        .onClick(() => { router.back(); })
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(36).height(36).fill(this.t().wood)
        Text('🤖').fontSize(20)
      }
      Column() {
        Text('智能家居助手').fontSize(16).fontWeight(FontWeight.Bold).fontColor(this.t().textPri)
        Row() {
          Circle({ width: 6, height: 6 }).fill(this.t().success)
          Text(' 在线').fontSize(11).fontColor(this.t().textSec).margin({ left: 4 })
        }.margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start).margin({ left: 10 }).layoutWeight(1)
      Text('清空').fontSize(13).fontColor(this.t().wood)
        .onClick(() => {
          this.messages = [];
          this.memoryId = null;
        })
    }
    .width('100%').padding({ left: 18, right: 16, top: 14, bottom: 14 })
    .backgroundColor(this.t().cardWhite)
  }

  @Builder
  BubbleBuilder(m: ChatBubble) {
    Row() {
      if (m.role === 'assistant') {
        Stack({ alignContent: Alignment.Center }) {
          Circle().width(34).height(34).fill(this.t().wood)
          Text('🤖').fontSize(18)
        }
        .margin({ right: 8 })
      } else {
        Blank()
      }

      Column() {
        Text(m.content || (m.isStreaming ? '正在思考…' : ''))
          .fontSize(14).fontColor(m.role === 'user' ? '#FFFFFF' : this.t().textPri)
          .padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .backgroundColor(m.role === 'user' ? this.t().wood : this.t().cardWhite)
          .borderRadius(16)
          .constraintSize({ maxWidth: '72%' })
          .lineHeight(20)
        if (m.isStreaming) {
          Row() {
            LoadingProgress().width(12).height(12).color(this.t().wood)
            Text(' 正在输入…').fontSize(11).fontColor(this.t().textSec).margin({ left: 4 })
          }
          .padding({ top: 4, left: 14 })
        }
      }
      .alignItems(m.role === 'user' ? HorizontalAlign.End : HorizontalAlign.Start)

      if (m.role === 'user') {
        Stack({ alignContent: Alignment.Center }) {
          Circle().width(34).height(34).fill(this.t().woodLight)
          Text('我').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.t().wood)
        }
        .margin({ left: 8 })
      } else {
        Blank()
      }
    }
    .width('100%')
    .justifyContent(m.role === 'user' ? FlexAlign.End : FlexAlign.Start)
    .margin({ top: 8 })
  }

  @Builder
  InputBarBuilder() {
    Row() {
      TextInput({ placeholder: '输入消息…', text: this.inputText })
        .placeholderColor(this.t().woodSoft)
        .fontSize(15).fontColor(this.t().textPri)
        .layoutWeight(1)
        .height(44)
        .backgroundColor(this.t().cardWhite)
        .borderRadius(22)
        .padding({ left: 16, right: 16 })
        .border({ width: this.inputFocus ? 1 : 0, color: this.t().gold })
        .onChange((v: string) => { this.inputText = v; })
        .onFocus(() => { this.inputFocus = true; })
        .onBlur(() => { this.inputFocus = false; })
        .onSubmit(() => { this.sendMessage(); })
      Button('发送')
        .height(44)
        .fontSize(14).fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
        .backgroundColor(this.isStreaming ? this.t().woodSoft : this.t().wood)
        .borderRadius(22)
        .padding({ left: 16, right: 16 })
        .margin({ left: 8 })
        .enabled(!this.isStreaming && this.inputText.trim() !== '')
        .onClick(() => { this.sendMessage(); })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .backgroundColor(this.t().bg)
    .border({ width: { top: 0.5 }, color: this.t().border })
  }
}
