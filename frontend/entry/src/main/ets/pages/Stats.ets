// 统计页：各类别本地/AI 平均分展示

import { getStats } from '../service/HttpService';
import { CategoryStats, StatsData } from '../model/NewsModel';

@Component
export struct Stats {
  @State statsData: StatsData | null = null;
  @State isLoading: boolean = false;

  // 全局大字体模式
  @StorageProp('large_font_mode') largeFont: boolean = false;

  aboutToAppear() {
    AppStorage.setOrCreate<boolean>('large_font_mode', false);
    this.loadStats();
  }

  // 加载统计数据
  async loadStats() {
    this.isLoading = true;
    try {
      this.statsData = await getStats();
    } catch (error) {
      console.error('获取统计失败', error.message);
      this.statsData = null;
    } finally {
      this.isLoading = false;
    }
  }

  // 根据大字体模式返回标题字号
  getTitleFontSize(): number {
    return this.largeFont ? 24 : 20;
  }

  // 根据大字体模式返回正文字号
  getNormalFontSize(): number {
    return this.largeFont ? 20 : 16;
  }

  build() {
    Column() {
      // 页面标题
      Text('评分统计')
        .fontSize(this.getTitleFontSize())
        .fontWeight(FontWeight.Bold)
        .fontColor('#333333')
        .height(56)
        .width('100%')
        .textAlign(TextAlign.Center)

      // 首次加载中
      if (this.isLoading && !this.statsData) {
        Text('加载中...')
          .fontSize(this.getNormalFontSize())
          .fontColor('#999999')
          .layoutWeight(1)
          .width('100%')
          .textAlign(TextAlign.Center)
      } else if (!this.statsData || this.statsData.categories.length === 0) {
        // 无数据状态
        Text('暂无评分数据，快去评价吧！')
          .fontSize(this.getNormalFontSize())
          .fontColor('#999999')
          .layoutWeight(1)
          .width('100%')
          .textAlign(TextAlign.Center)
      } else {
        // 用 Refresh 组件包裹 List，实现下拉刷新
        Refresh({ refreshing: this.isLoading }) {
          List() {
            ForEach(this.statsData.categories, (item: CategoryStats) => {
              ListItem() {
                this.CategoryStatItem(item)
              }
            }, (item: CategoryStats) => item.name)
          }
          .width('100%')
          .height('100%')
          .padding({ left: 16, right: 16, bottom: 80 }) // List 底部加 padding，防止被 Tab 栏挡住
          .divider({ strokeWidth: 1, color: '#F0F0F0' })
        }
        .onRefreshing(() => {
          // 下拉刷新重新加载数据
          this.loadStats();
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
  }

  // 单个类别统计卡片
  @Builder
  CategoryStatItem(item: CategoryStats) {
    Column() {
      // 类别名称
      Text(item.name)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#333333')
        .width('100%')
        .margin({ bottom: 12 })

      // 本地模式评分
      this.ScoreRow('本地', item.local_score, item.local_count, '#1890FF')

      // AI 模式评分
      this.ScoreRow('AI', item.ai_score, item.ai_count, '#52C41A')
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(12)
    .margin({ top: 12, bottom: 12 })
    .alignItems(HorizontalAlign.Start)
  }

  // 单模式评分行：标签 + 分数 + 柱状图 + 评价人数
  @Builder
  ScoreRow(label: string, score: number, count: number, color: string) {
    Row() {
      // 左侧标签+分数，固定宽度
      Text(`${label}：${score.toFixed(2)}`)
        .fontSize(16)
        .fontColor(color)
        .width(90)
        .textAlign(TextAlign.Start)

      // 右侧柱状图 + 评价人数
      Column() {
        Row()
          .width((score / 5) * 200)
          .height(16)
          .backgroundColor(color)
          .borderRadius(8)

        Text(`基于 ${count} 人评价`)
          .fontSize(12)
          .fontColor('#999999')
          .margin({ top: 4 })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 12 })
    }
    .width('100%')
    .height(48)
    .margin({ bottom: 12 })
  }
}