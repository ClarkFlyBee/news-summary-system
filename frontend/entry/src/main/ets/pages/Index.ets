// 首页：新闻列表 + 底部 Tab 框架

import router from '@ohos.router';
import { getNewsList, getCategories } from '../service/HttpService';
import { NewsItem } from '../model/NewsModel';
import { Settings } from './Settings';
import { Stats } from "./Stats";

@Entry
@Component
struct Index {
  @State newsList: NewsItem[] = [];
  @State isLoading: boolean = false;
  @State selectedCategory: string = '全部';
  @State categoryList: string[] = ['全部']; // 默认至少有一个"全部"选项

  // 全局大字体模式
  @StorageProp('large_font_mode') largeFont: boolean = false;
  // 动态字号方法
  getTitleFontSize(): number {
    return this.largeFont ? 24 : 20;
  }

  getBodyFontSize(): number {
    return this.largeFont ? 20 : 16;
  }

  getSmallFontSize(): number {
    return this.largeFont ? 18 : 14;
  }

  // 在 Index 中监听 Tab 切换，通过一个触发器让 Stats 重新加载
  @State currentTabIndex: number = 0;
  @State stateRefreshTrigger: number = 0;
  onPageShow(){
    // 如果在统计 Tab，刷新数据
    if (this.currentTabIndex === 1) {
      console.log('Trigger = ' + this.stateRefreshTrigger + '!!!!!!!!!!!!!!!!!!!!!!!!!!!!');
      this.stateRefreshTrigger++;
    }
  }

  aboutToAppear() {
    // 初始化全局状态默认值（移到 EntryAbility.ets 中）

    // 加载分类和新闻
    this.loadCategories();
    this.loadNews();
  }

  // 从后端获取分类列表
  async loadCategories() {
    try {
      const categories = await getCategories();
      this.categoryList = ['全部', ...categories];
    } catch (error) {
      console.error('获取类别失败', error.message);
    }
  }

  // 根据当前分类加载新闻
  async loadNews() {
    this.isLoading = true;
    try {
      const category = this.selectedCategory === '全部' ? undefined : this.selectedCategory;
      this.newsList = await getNewsList(category, 20);
    } catch (error) {
      console.error('获取新闻失败', error.message);
      this.newsList = [];
    } finally {
      this.isLoading = false;
    }
  }

  // 跳转到新闻详情页
  async navigateToDetail(newsId: string) {
    try {
      await router.pushUrl({
        url: 'pages/NewsDetail',
        params: { newsId: newsId }
      });
    } catch (err) {
      console.error('页面跳转失败', err.message);
    }
  }

  build() {
    Tabs({ barPosition: BarPosition.End, index: this.currentTabIndex}) {
      TabContent() {
        this.HomeTab()
      }
      .tabBar(this.TabBuilder('首页'))

      TabContent() {
        Stats({refreshTrigger: this.stateRefreshTrigger})
      }
      .tabBar(this.TabBuilder('统计'))

      TabContent() {
        Settings()
      }
      .tabBar(this.TabBuilder('设置'))
    }
    .vertical(false)
    .barMode(BarMode.Fixed)
    .backgroundColor('#F5F5F5')
    .onChange((index: number) => {
      this.currentTabIndex = index;
      // 切换到统计 Tab 时刷新
      if (index === 1){
        console.log('Trigger = ' + this.stateRefreshTrigger + '!!!!!!!!!!!!!!!!!!!!!!!!!!!!');
        this.stateRefreshTrigger++;
      }
    })
  }

  // Tab 栏 Builder
  @Builder
  TabBuilder(title: string) {
    Column() {
      Text(title)
        .fontSize(this.getSmallFontSize())
        .fontColor('#666666')
    }
    .width('100%')
    .height(56)
    .justifyContent(FlexAlign.Center)
  }

  // 首页内容 Builder
  @Builder
  HomeTab() {
    Column() {
      // 顶部标题栏
      Text('新闻摘要助手')
        .fontSize(this.getTitleFontSize())
        .fontWeight(FontWeight.Bold)
        .fontColor('#333333')
        .height(56)
        .width('100%')
        .textAlign(TextAlign.Center)

      // 分类横向滚动栏
      Scroll() {
        Row() {
          ForEach(this.categoryList, (category: string) => {
            Text(category)
              .fontSize(this.getBodyFontSize())
              .fontColor(this.selectedCategory === category ? '#FFFFFF' : '#1890FF')
              .backgroundColor(this.selectedCategory === category ? '#1890FF' : '#E6F7FF')
              .padding({ left: 12, right: 12, top: 6, bottom: 6 })
              .borderRadius(16)
              .margin({ right: 8 })
              .onClick(() => {
                this.selectedCategory = category;
                this.loadNews();
              })
          }, (category: string) => category)
        }
        .padding(16)
      }
      .scrollable(ScrollDirection.Horizontal)
      .height(60)

      // 新闻列表 / 加载 / 空状态
      if (this.isLoading) {
        Text('加载中...')
          .fontSize(this.getBodyFontSize())
          .fontColor('#999999')
          .layoutWeight(1)
          .width('100%')
          .textAlign(TextAlign.Center)
      } else if (this.newsList.length === 0) {
        Text('暂无新闻')
          .fontSize(this.getBodyFontSize())
          .fontColor('#999999')
          .layoutWeight(1)
          .width('100%')
          .textAlign(TextAlign.Center)
      } else {
        List() {
          ForEach(this.newsList, (item: NewsItem) => {
            ListItem() {
              Column() {
                Text(item.title)
                  .fontSize(this.getTitleFontSize())
                  .fontColor('#333333')
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')

                Text(item.category)
                  .fontSize(this.getSmallFontSize())
                  .fontColor('#FFFFFF')
                  .backgroundColor('#1890FF')
                  .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                  .borderRadius(8)
                  .margin({ top: 8 })
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding(16)
              .backgroundColor('#FFFFFF')
              .borderRadius(12)
            }
            .onClick(() => {
              // 点击新闻项跳转到详情页，携带 newsId 参数
              this.navigateToDetail(item.id);
            })
          }, (item: NewsItem) => item.id)
        }
        .width('100%')
        .height('100%')
        .padding({ left: 16, right: 16 })
        .layoutWeight(1)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
  }
}