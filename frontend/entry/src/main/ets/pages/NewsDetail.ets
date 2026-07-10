// pages/NewsDetail.ets
// 新闻详情页：正文 + 模式切换 + 生成摘要 + 双维度评分 + 双引擎对比

import router from '@ohos.router';
import { getNewsDetail, generateSummary, compareSummary, submitRating } from '../service/HttpService';
import { NewsItem, SummaryResponse, CompareSummaryResponse, RatingRequest, AvgScore } from '../model/NewsModel';

// 路由参数类型
interface NewsDetailParams {
  newsId: string;
}

// 评分星星组件：@Link 让子组件的 score 和父组件 @State 双向同步
@Component
struct StarRating {
  @Link score: number;
  label: string = '';

  build() {
    Row() {
      Text(this.label)
        .fontSize(16)
        .fontColor('#333333')
        .width(60)

      Row() {
        ForEach([1, 2, 3, 4, 5], (star: number) => {
          Text('★')
            .fontSize(28)
            .fontColor(star <= this.score ? '#FAAD14' : '#E0E0E0')
            .margin({ right: 8 })
            .onClick(() => {
              this.score = star;
            })
        }, (star: number) => star.toString())
      }
      .layoutWeight(1)
    }
    .width('100%')
    .height(48)
    .margin({ bottom: 8 })
  }
}

@Entry
@Component
struct NewsDetail {
  // 路由参数
  newsId: string = '';
  category: string = '';

  // 页面状态
  @State newsItem: NewsItem | null = null;
  @State isLoading: boolean = false;
  @State currentMode: 'local' | 'api' = 'local';
  @State summaryLength: 'short' | 'medium' | 'long' = 'medium';
  @State summaryResult: SummaryResponse | null = null;
  @State compareResult: CompareSummaryResponse | null = null;
  @State isGenerating: boolean = false;
  @State isComparing: boolean = false;
  @State isCompareMode: boolean = false;
  @State completenessScore: number = 0;
  @State concisenessScore: number = 0;
  @State isRatingSubmitted: boolean = false;
  @State ratingResult: AvgScore | null = null;
  @State isSubmitting: boolean = false;

  // 全局大字体模式
  @StorageProp('large_font_mode') largeFont: boolean = false;

  aboutToAppear() {
    // 读取路由参数
    const params = router.getParams() as NewsDetailParams;
    this.newsId = params && params.newsId ? params.newsId as string : '';

    // 默认使用全局设置的摘要模式
    const defaultMode = AppStorage.get<string>('default_summary_mode') || 'local';
    this.currentMode = defaultMode as 'local' | 'api';

    this.loadNewsDetail();
  }

  // 加载新闻详情
  async loadNewsDetail() {
    if (!this.newsId) {
      return;
    }
    this.isLoading = true;
    try {
      const item = await getNewsDetail(this.newsId);
      this.newsItem = item;
      this.category = item.category;
    } catch (error) {
      console.error('获取新闻详情失败', error.message);
    } finally {
      this.isLoading = false;
    }
  }

  // 生成摘要：根据当前是单模式还是对比模式，分发到不同处理
  async handleGenerateSummary() {
    if (!this.newsItem || !this.newsItem.content) {
      return;
    }

    if (this.isCompareMode) {
      await this.handleCompareSummary();
      return;
    }

    this.isGenerating = true;
    try {
      const result = await generateSummary(this.newsItem.content, this.currentMode, this.summaryLength);
      this.summaryResult = result;
      this.resetRatingState();
    } catch (error) {
      console.error('生成摘要失败', error.message);
    } finally {
      this.isGenerating = false;
    }
  }

  // 生成双引擎对比摘要
  async handleCompareSummary() {
    if (!this.newsItem || !this.newsItem.content) {
      return;
    }
    this.isComparing = true;
    try {
      const result = await compareSummary(this.newsItem.content, this.summaryLength);
      this.compareResult = result;
      this.resetRatingState();
    } catch (error) {
      console.error('生成对比摘要失败', error.message);
    } finally {
      this.isComparing = false;
    }
  }

  // 重置评分状态
  resetRatingState() {
    this.completenessScore = 0;
    this.concisenessScore = 0;
    this.isRatingSubmitted = false;
    this.ratingResult = null;
  }

  // 提交评分
  async handleSubmitRating() {
    if (!this.newsItem || !this.summaryResult) {
      return;
    }
    if (this.completenessScore === 0 || this.concisenessScore === 0) {
      return;
    }

    this.isSubmitting = true;
    const request: RatingRequest = {
      news_id: this.newsId,
      category: this.category,
      mode: this.currentMode,
      completeness: this.completenessScore,
      conciseness: this.concisenessScore
    };

    try {
      const result = await submitRating(request);
      if (result.success) {
        this.isRatingSubmitted = true;
        this.ratingResult = result.new_avg;
      }
    } catch (error) {
      console.error('提交评分失败', error.message);
    } finally {
      this.isSubmitting = false;
    }
  }

  // 根据大字体模式返回字号
  getContentFontSize(): number {
    return this.largeFont ? 20 : 16;
  }

  getTitleFontSize(): number {
    return this.largeFont ? 24 : 20;
  }

  getRatingText(): string {
    const completeness = this.ratingResult ? this.ratingResult.completeness.toFixed(1) : '0.0';
    const conciseness = this.ratingResult ? this.ratingResult.conciseness.toFixed(1) : '0.0';
    const count = this.ratingResult ? this.ratingResult.count : 0;
    return `感谢评分！\n当前分数：完整性 ${completeness}, 简洁性 ${conciseness}\n（基于 ${count} 人评价）`;
  }

  build() {
    Column() {
      // 顶部导航栏
      this.TopBar()

      // 加载中 / 无数据 / 内容
      if (this.isLoading) {
        Text('加载中...')
          .fontSize(18)
          .fontColor('#999999')
          .layoutWeight(1)
          .width('100%')
          .textAlign(TextAlign.Center)
      } else if (!this.newsItem) {
        Text('新闻加载失败')
          .fontSize(18)
          .fontColor('#999999')
          .layoutWeight(1)
          .width('100%')
          .textAlign(TextAlign.Center)
      } else {
        Scroll() {
          Column() {
            // 标题
            Text(this.newsItem.title)
              .fontSize(this.getTitleFontSize())
              .fontWeight(FontWeight.Bold)
              .fontColor('#333333')
              .width('100%')
              .margin({ bottom: 16 })

            // 分类标签
            Text(this.newsItem.category)
              .fontSize(14)
              .fontColor('#FFFFFF')
              .backgroundColor('#1890FF')
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .borderRadius(8)
              .margin({ bottom: 16 })

            // 摘要生成区域
            this.SummarySection()

            // 评分区域（仅单摘要模式显示）
            if (this.summaryResult && !this.isCompareMode) {
              this.RatingSection()
            }

            // 正文
            Text(this.newsItem.content || '')
              .fontSize(this.getContentFontSize())
              .fontColor('#333333')
              .lineHeight(this.getContentFontSize() * 1.6)
              .width('100%')
          }
          .width('100%')
          .padding(16)
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .scrollable(ScrollDirection.Vertical)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
  }

  // 顶部栏 Builder
  @Builder
  TopBar() {
    Row() {
      Text('<')
        .fontSize(24)
        .fontColor('#333333')
        .width(48)
        .height(48)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          router.back();
        })

      Text(this.newsItem ? this.newsItem.title : '')
        .fontSize(20)
        .fontColor('#333333')
        .fontWeight(FontWeight.Bold)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
        .margin({ left: 8, right: 8 })

      Blank().width(48)
    }
    .width('100%')
    .height(56)
    .padding({ left: 8, right: 16 })
    .backgroundColor('#FFFFFF')
    .justifyContent(FlexAlign.SpaceBetween)
  }

  // 摘要生成区域 Builder
  @Builder
  SummarySection() {
    Column() {
      // 模式选择行：仅在非对比模式下显示本地 / AI 切换
      if (!this.isCompareMode) {
        Row() {
          Text('摘要模式')
            .fontSize(16)
            .fontColor('#333333')
            .width(70)

          Blank().layoutWeight(1)

          Row() {
            Text(this.currentMode === 'local' ? '本地' : 'AI')
              .fontSize(14)
              .fontColor('#333333')
              .margin({ right: 8 })

            Toggle({ type: ToggleType.Switch, isOn: this.currentMode === 'api' })
              .selectedColor('#52C41A')
              .width(52)
              .height(28)
              .onChange((isOn: boolean) => {
                this.currentMode = isOn ? 'api' : 'local';
                this.summaryResult = null;
                this.resetRatingState();
              })
          }
        }
        .width('100%')
        .height(48)
        .margin({ bottom: 8 })
      }

      // 双引擎对比开关行（独立一行，类似设置项）
      Row() {
        Text('双引擎对比')
          .fontSize(16)
          .fontColor('#333333')
          .width(90)

        Blank().layoutWeight(1)

        Text(this.isCompareMode ? '开启' : '关闭')
          .fontSize(14)
          .fontColor(this.isCompareMode ? '#1890FF' : '#333333')
          .margin({ right: 8 })

        Toggle({ type: ToggleType.Switch, isOn: this.isCompareMode })
          .selectedColor('#1890FF')
          .width(52)
          .height(28)
          .onChange((isOn: boolean) => {
            this.isCompareMode = isOn;
            this.summaryResult = null;
            this.compareResult = null;
            this.resetRatingState();
          })
      }
      .width('100%')
      .height(48)
      .margin({ bottom: 8 })

      // 摘要长度选择器
      Row() {
        Text('摘要长度')
          .fontSize(16)
          .fontColor('#333333')
          .width(70)

        Blank().layoutWeight(1)

        Row() {
          this.LengthButton('short', '简短')
          this.LengthButton('medium', '标准')
          this.LengthButton('long', '详细')
        }
      }
      .width('100%')
      .height(48)
      .margin({ bottom: 16 })

      // 生成摘要按钮：单模式下显示"生成摘要"，对比模式下显示"生成对比摘要"
      Button(this.isCompareMode ? '生成对比摘要' : '生成摘要', { type: ButtonType.Normal })
        .width('100%')
        .height(56)
        .fontSize(18)
        .fontColor('#FFFFFF')
        .backgroundColor('#1890FF')
        .borderRadius(8)
        .margin({ top: 24, bottom: 16 })
        .enabled(!this.isGenerating && !this.isComparing)
        .onClick(() => {
          this.handleGenerateSummary();
        })

      // 生成中提示
      if (this.isGenerating || this.isComparing) {
        Text(this.isCompareMode ? '生成对比摘要中...' : '生成中...')
          .fontSize(16)
          .fontColor('#999999')
          .width('100%')
          .textAlign(TextAlign.Center)
          .margin({ bottom: 16 })
      }

      // 单摘要结果卡片
      if (!this.isCompareMode && this.summaryResult) {
        this.SingleSummaryCard(this.summaryResult)
      }

      // 双引擎对比结果卡片
      if (this.isCompareMode && this.compareResult) {
        this.CompareSummaryCard(this.compareResult)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  // 摘要长度选择按钮 Builder
  @Builder
  LengthButton(value: 'short' | 'medium' | 'long', label: string) {
    Text(label)
      .fontSize(14)
      .fontColor(this.summaryLength === value ? '#FFFFFF' : '#1890FF')
      .backgroundColor(this.summaryLength === value ? '#1890FF' : '#E6F7FF')
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .borderRadius(8)
      .margin({ right: 8 })
      .onClick(() => {
        this.summaryLength = value;
        this.summaryResult = null;
        this.compareResult = null;
      })
  }

  // 单摘要结果卡片 Builder（接收非空结果对象，避免 null 检查报错）
  @Builder
  SingleSummaryCard(result: SummaryResponse) {
    Column() {
      Row() {
        Text(result.mode === 'local' ? '本地摘要' : 'AI 摘要')
          .fontSize(14)
          .fontColor('#FFFFFF')
          .backgroundColor(result.mode === 'local' ? '#1890FF' : '#52C41A')
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .borderRadius(8)

        Text(`耗时 ${result.time_ms}ms`)
          .fontSize(14)
          .fontColor('#999999')
          .margin({ left: 12 })
      }
      .width('100%')
      .margin({ bottom: 12 })

      Text(result.summary)
        .fontSize(18)
        .fontColor('#333333')
        .lineHeight(27)
        .width('100%')
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#F5F5F5')
    .borderRadius(12)
    .margin({ bottom: 16 })
    .alignItems(HorizontalAlign.Start)
  }

  // 双引擎摘要对比结果卡片 Builder（垂直堆叠，手机端更清晰）
  @Builder
  CompareSummaryCard(result: CompareSummaryResponse) {
    Column() {
      // 标题行
      Row() {
        Text('双引擎摘要对比')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .layoutWeight(1)

        Text('上=本地 下=AI')
          .fontSize(12)
          .fontColor('#999999')
      }
      .width('100%')
      .margin({ bottom: 16 })

      // 本地摘要卡片
      this.CompareItemCard(
        '本地摘要（TextRank）',
        result.local,
        result.local_time_ms,
        '#1890FF',
        '#E6F7FF'
      )

      // 分隔线 + VS 标识
      Row() {
        Divider().color('#E0E0E0').strokeWidth(1).layoutWeight(1)
        Text('VS')
          .fontSize(12)
          .fontColor('#999999')
          .margin({ left: 12, right: 12 })
        Divider().color('#E0E0E0').strokeWidth(1).layoutWeight(1)
      }
      .width('100%')
      .margin({ top: 12, bottom: 12 })

      // AI 摘要卡片
      this.CompareItemCard(
        'AI 摘要（DeepSeek）',
        result.api,
        result.api_time_ms,
        '#52C41A',
        '#F6FFED'
      )
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(12)
    .margin({ bottom: 16 })
    .alignItems(HorizontalAlign.Start)
  }

  // 对比项卡片 Builder（本地 / AI 通用）
  @Builder
  CompareItemCard(title: string, content: string, timeMs: number, titleColor: string, bgColor: string) {
    Column() {
      Row() {
        Text(title)
          .fontSize(14)
          .fontColor('#FFFFFF')
          .backgroundColor(titleColor)
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .borderRadius(8)

        Text(`耗时 ${timeMs}ms`)
          .fontSize(12)
          .fontColor('#999999')
          .margin({ left: 12 })
      }
      .width('100%')
      .margin({ bottom: 10 })

      Text(content)
        .fontSize(16)
        .fontColor('#333333')
        .lineHeight(24)
        .width('100%')
    }
    .width('100%')
    .padding(12)
    .backgroundColor(bgColor)
    .borderRadius(12)
    .alignItems(HorizontalAlign.Start)
  }

  // 评分区域 Builder
  @Builder
  RatingSection() {
    Column() {
      Text('这个摘要怎么样？')
        .fontSize(18)
        .fontColor('#333333')
        .fontWeight(FontWeight.Bold)
        .width('100%')
        .margin({ bottom: 16 })

      // 完整性评分
      StarRating({ label: '完整性', score: $completenessScore })

      // 简洁性评分
      StarRating({ label: '简洁性', score: $concisenessScore })

      // 提交评分按钮 或 感谢提示
      if (!this.isRatingSubmitted) {
        Button('提交评分', { type: ButtonType.Normal })
          .width('100%')
          .height(48)
          .fontSize(18)
          .fontColor('#FFFFFF')
          .backgroundColor('#52C41A')
          .borderRadius(8)
          .margin({ top: 16 })
          .enabled(!this.isSubmitting && this.completenessScore > 0 && this.concisenessScore > 0)
          .onClick(() => {
            this.handleSubmitRating();
          })
      } else {
        Text(this.getRatingText())
          .fontSize(16)
          .fontColor('#52C41A')
          .width('100%')
          .margin({ top: 16 })
          .textAlign(TextAlign.Start)
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(12)
    .margin({ top: 8, bottom: 24 })
    .alignItems(HorizontalAlign.Start)
  }
}
