// pages/NewsDetail.ets
// 新闻详情页：正文 + 模式切换 + 生成摘要 + 双维度评分

import router from '@ohos.router';
import { getNewsDetail, generateSummary, submitRating } from '../service/HttpService';
import { NewsItem, SummaryResponse, RatingRequest, AvgScore } from '../model/NewsModel';

// 路由参数类型
// ArkTS 不允许用 obj['field'] 这种方式访问对象字段，必须转换成具名 interface 后用 obj.field 访问。
interface NewsDetailParams {
  newsId: string;
}

// @Builder 的参数按值传递，内部 UI 不会随父组件 @State 刷新
// 评分星星要响应式变化，可以抽成独立的 @Component
@Component
struct StarRating {
  // @Link 让子组件的 score 和父组件的 @State 双向同步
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
  @State summaryLength: 'short' | 'medium' | 'long' = 'medium'; // 新增：摘要长度
  @State summaryResult: SummaryResponse | null = null;
  @State isGenerating: boolean = false;
  @State completenessScore: number = 0;
  @State concisenessScore: number = 0;
  @State isRatingSubmitted: boolean = false;
  @State ratingResult: AvgScore | null = null;
  @State isSubmitting: boolean = false;

  // 全局大字体模式（只读绑定，设置页修改后会自动刷新）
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

  // 生成摘要
  async handleGenerateSummary() {
    if (!this.newsItem || !this.newsItem.content) {
      return;
    }
    this.isGenerating = true;
    try {
      const result = await generateSummary(this.newsItem.content, this.currentMode, this.summaryLength);
      this.summaryResult = result;

      // 重置评分状态
      this.completenessScore = 0;
      this.concisenessScore = 0;
      this.isRatingSubmitted = false;
      this.ratingResult = null;
    } catch (error) {
      console.error('生成摘要失败', error.message);
    } finally {
      this.isGenerating = false;
    }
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

  // 根据大字体模式返回正文字号
  getContentFontSize(): number {
    return this.largeFont ? 20 : 16;
  }

  // 根据大字体模式返回标题字号
  getTitleFontSize(): number {
    return this.largeFont ? 24 : 20;
  }

  getRatingText(): string {
    const completeness = this.ratingResult ? this.ratingResult.completeness.toFixed(1) : '0.0';
    const conciseness = this.ratingResult ? this.ratingResult.conciseness.toFixed(1) : '0.0';
    const count = this.ratingResult ? this.ratingResult.count : 0;
    return `感谢评分！\n当前分数：完整性 ${completeness}, 简洁性 ${conciseness}\n（基于 ${count} 人评价）`;
  }

  // 设置分数
  setScore(scoreType: 'completeness' | 'conciseness', value: number) {
    if (scoreType === 'completeness') {
      this.completenessScore = value;
    } else {
      this.concisenessScore = value;
    }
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

            // 评分区域（摘要生成后显示）
            if (this.summaryResult) {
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
      // 返回按钮
      Text('<')
        .fontSize(24)
        .fontColor('#333333')
        .width(48)
        .height(48)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          router.back();
        })

      // 标题（最多一行，超出显示...）
      Text(this.newsItem ? this.newsItem.title : '')
        .fontSize(20)
        .fontColor('#333333')
        .fontWeight(FontWeight.Bold)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
        .margin({ left: 8, right: 8 })

      // 右侧占位，保持标题居中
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
      // 模式切换行
      Row() {
        Text('摘要模式')
          .fontSize(16)
          .fontColor('#333333')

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
              this.isRatingSubmitted = false;
              this.ratingResult = null;
            })
        }
      }
      .width('100%')
      .height(48)
      .margin({ bottom: 8 })

      // 新增：摘要长度选择器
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

      // 生成摘要按钮
      Button('生成摘要', { type: ButtonType.Normal })
        .width('100%')
        .height(56)
        .fontSize(18)
        .fontColor('#FFFFFF')
        .backgroundColor('#1890FF')
        .borderRadius(8)
        .margin({ top: 24, bottom: 16 })
        .enabled(!this.isGenerating)
        .onClick(() => {
          this.handleGenerateSummary();
        })

      // 生成中提示
      if (this.isGenerating) {
        Text('生成中...')
          .fontSize(16)
          .fontColor('#999999')
          .width('100%')
          .textAlign(TextAlign.Center)
          .margin({ bottom: 16 })
      }

      // 摘要卡片
      if (this.summaryResult) {
        Column() {
          // 卡片头部：模式标签 + 耗时
          Row() {
            Text(this.summaryResult.mode === 'local' ? '本地摘要' : 'AI 摘要')
              .fontSize(14)
              .fontColor('#FFFFFF')
              .backgroundColor(this.summaryResult.mode === 'local' ? '#1890FF' : '#52C41A')
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .borderRadius(8)

            Text(`耗时 ${this.summaryResult.time_ms}ms`)
              .fontSize(14)
              .fontColor('#999999')
              .margin({ left: 12 })
          }
          .width('100%')
          .margin({ bottom: 12 })

          // 摘要内容
          Text(this.summaryResult.summary)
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
        this.summaryResult = null; // 切换长度后重置摘要结果
      })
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
        // 提交成功后显示感谢和平均分

        // 错误写法： 在 @Builder 函数的 UI 构建上下文中，不能直接写 const 声明语句。这些计算要放到普通方法里，或者内联到 Text 中。
        // const completeness = this.ratingResult ? this.ratingResult.completeness.toFixed(1) : '0.0';
        // const conciseness = this.ratingResult ? this.ratingResult.conciseness.toFixed(1) : '0.0';
        // const count = this.ratingResult ? this.ratingResult.count : 0;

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