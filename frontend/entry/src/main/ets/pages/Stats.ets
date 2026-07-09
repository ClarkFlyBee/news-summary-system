// 统计页：各类别本地/AI 平均分展示

import { getStats } from '../service/HttpService';
import { CategoryStats, StatsData } from '../model/NewsModel';

// 单模式评分行：标签 + 分数 + 柱状图 + 评价人数
// @Builder 的参数按值传递，内部 UI 不会随父状态重新渲染。
// Stats 里的 CategoryStatItem 和 ScoreRow 之前是 @Builder，分数/人数传进去是值快照，数据变了但卡片没重绘。
// 导致刷新没有重现渲染数据
// 应该把它们也改成 @Component + @Prop。
@Component
struct ScoreRow {
  @Prop label: string;
  @Prop score: number;
  @Prop count: number;
  @Prop color: string;

  build() {
    Row() {
      Text(`${this.label}：${this.score.toFixed(2)}`)
        .fontSize(16)
        .fontColor(this.color)
        .width(90)
        .textAlign(TextAlign.Start)

      Column() {
        Row()
          .width((this.score / 5) * 200)
          .height(16)
          .backgroundColor(this.color)
          .borderRadius(8)

        Text(`基于 ${this.count} 人评价`)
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

// 单个类别统计卡片
@Component
struct CategoryStatItem {
  @Prop item: CategoryStats;

  build() {
    Column() {
      Text(this.item.name)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#333333')
        .width('100%')
        .margin({ bottom: 12 })

      ScoreRow({ label: '本地', score: this.item.local_score, count: this.item.local_count, color: '#1890FF' })
      ScoreRow({ label: 'AI', score: this.item.ai_score, count: this.item.ai_count, color: '#52C41A' })
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(12)
    .margin({ top: 12, bottom: 12 })
    .alignItems(HorizontalAlign.Start)
  }
}

@Component
export struct Stats {

  // 新增 @Prop 触发器
  @Prop @Watch('onRefreshTriggerChange') refreshTrigger: number = 0;
  @State statsData: StatsData | null = null;
  @State isLoading: boolean = false;
  @State dataVersion: number = 0; // 数据版本号，强制 ForEach 重建
  // 全局大字体模式
  @StorageProp('large_font_mode') largeFont: boolean = false;

  aboutToAppear() {
    AppStorage.setOrCreate<boolean>('large_font_mode', false);
    this.loadStats();
  }

  // 触发刷新
  onRefreshTriggerChange() {
    this.loadStats();
  }

  // 加载统计数据
  async loadStats() {
    if (this.isLoading) {
      return; // 防止重复触发
    }

    this.isLoading = true;
    try {
      this.statsData = await getStats();
      this.dataVersion++; // 数据版本号递增
    } catch (error) {
      console.error('获取统计失败', error.message);
      this.statsData = null;
    } finally {
      this.isLoading = false;
    }
  }

  // debug 版本
  // async loadStats() {
  //   this.isLoading = true;
  //   const rawData = await getStats();
  //
  //   // 验证 1：getStats() 返回的数据是否真的变了？
  //   console.log('原始数据:', JSON.stringify(rawData));
  //
  //   // 验证 2：赋值前后 statsData 的引用是否变化？
  //   console.log('旧引用:', this.statsData);
  //   this.statsData = rawData ? JSON.parse(JSON.stringify(rawData)) as StatsData : null;
  //   console.log('新引用:', this.statsData);
  //   console.log('引用相同?', this.statsData === rawData);
  //
  //   this.isLoading = false;
  // }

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
        // 之前 ForEach 的 key 没有变化，框架复用了旧组件，导致一直不会刷新页面数据
        // 现在用版本号强制重建
        Refresh({ refreshing: this.isLoading }) {
          List() {
            ForEach(this.statsData.categories, (item: CategoryStats) => {
              ListItem() {
                CategoryStatItem({ item: item })
              }
            }, (item: CategoryStats) => item.name + '_v' + this.dataVersion)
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
}
