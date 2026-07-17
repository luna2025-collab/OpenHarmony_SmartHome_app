// ============================================================
// Index - 主入口 / 底部导航（轻奢极简重设计版）
// ============================================================

import { HomePage } from './HomePage'
import { DevicePage } from './DevicePage'
import { ScenePage } from './ScenePage'
import { MinePage } from './MinePage'
import { getThemeTokens, ThemeTokens } from '../common/DesignTokens';// 设计常量
interface IndexColorConstants {
  readonly bg: string; readonly cardWhite: string; readonly cardDark: string
  readonly wood: string; readonly textPri: string; readonly textSec: string
  readonly gold: string; readonly goldSoft: string; readonly border: string
  readonly shadow: string
}

const C: IndexColorConstants = {
  bg: '#F9F7F2',
  cardWhite: '#FFFFFF',
  cardDark: '#EFEBE4',
  wood: '#A67C52',
  textPri: '#3D362E',
  textSec: '#8C7F70',
  gold: '#C9A876',
  goldSoft: '#D4B97F',
  border: '#EFE9DD',
  shadow: 'rgba(166, 124, 82, 0.10)'
}

@Entry
@Component
struct Index {
  @StorageLink('app_theme') themeKey: string = 'warmWood';
  private t(): ThemeTokens { return getThemeTokens(this.themeKey); }

  @State currentIndex: number = 0
  @StorageProp('currentBreakpoint') currentBreakpoint: string = 'sm'
  private tabsController: TabsController = new TabsController()

  isWideScreen(): boolean {
    return this.currentBreakpoint === 'lg'
  }

  /**
   * 自定义导航栏样式（底部/左侧通用）
   */
  @Builder
  tabBarBuilder(title: string, index: number, selectedIcon: Resource, normalIcon: Resource) {
    Column() {
      // 图标区（带浅木色圆形底）
      Stack({ alignContent: Alignment.Center }) {
        // 选中时的浅木色圆形背景
        if (this.currentIndex === index) {
          Column()
            .width(46)
            .height(28)
            .borderRadius(14)
            .backgroundColor(this.t().cardDark)
        }
        Image(this.currentIndex === index ? selectedIcon : normalIcon)
          .width(22)
          .height(22)
          .fillColor(this.currentIndex === index ? this.t().wood : this.t().textSec)
      }
      .width('100%')
      .height(30)

      Text(title)
        .fontSize(10)
        .fontColor(this.currentIndex === index ? this.t().textPri : this.t().textSec)
        .fontWeight(this.currentIndex === index ? FontWeight.Medium : FontWeight.Normal)
        .letterSpacing(0.5)
        .margin({ top: 3 })

      // 选中时的金色小指示点
      if (this.currentIndex === index) {
        Row()
          .width(3)
          .height(3)
          .borderRadius(1.5)
          .backgroundColor(this.t().gold)
          .margin({ top: 2 })
      } else {
        Row().width(3).height(3).margin({ top: 2 }).opacity(0)
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      this.currentIndex = index
      this.tabsController.changeIndex(index)
    })
  }

  build() {
    Column() {
      Tabs({
        barPosition: this.isWideScreen() ? BarPosition.Start : BarPosition.End,
        controller: this.tabsController
      }) {
        TabContent() {
          HomePage()
        }
        .tabBar(this.tabBarBuilder('首页', 0, $r('app.media.bar_homepage2'), $r('app.media.bar_homepage1')))

        TabContent() {
          DevicePage()
        }
        .tabBar(this.tabBarBuilder('设备', 1, $r('app.media.bar_equipment2'), $r('app.media.bar_equipment1')))

        TabContent() {
          ScenePage()
        }
        .tabBar(this.tabBarBuilder('场景', 2, $r('app.media.bar_scene2'), $r('app.media.bar_scene1')))

        TabContent() {
          MinePage()
        }
        .tabBar(this.tabBarBuilder('我的', 3, $r('app.media.bar_my2'), $r('app.media.bar_my1')))
      }
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .scrollable(false)
      .barMode(BarMode.Fixed)
      .vertical(this.isWideScreen())
      .barWidth(this.isWideScreen() ? 96 : '100%')
      .barHeight(this.isWideScreen() ? '100%' : 64)
      // 宽屏：左侧导航用木色背景 + 金色细线分割
      .barBackgroundColor(this.isWideScreen() ? this.t().cardDark : this.t().cardWhite)
      .divider(this.isWideScreen() ? {
        strokeWidth: 1,
        color: this.t().gold,
        startMargin: 0,
        endMargin: 0
      } : null)
      .onChange((index: number) => {
        this.currentIndex = index
      })
    }
    .width('100%')
    .height('100%')
  }
}
