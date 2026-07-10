// 首页：新闻列表 + 底部 Tab 框架

import router from '@ohos.router';
import { getNewsList, getCategories } from '../service/HttpService';
import { NewsItem } from '../model/NewsModel';
import { Settings } from './Settings';
import { Stats } from "./Stats";

// 分类标签样式
interface CategoryTagStyle {
  text: string;
  bg: string;
}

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

  // 根据 Tab 标题返回 emoji 图标
  getTabIcon(title: string): string {
    const iconMap = new Map<string, string>([
      ['首页', '🏠'],
      ['统计', '📊'],
      ['设置', '⚙️']
    ]);
    const icon = iconMap.get(title);
    return icon !== undefined ? icon : '📰';
  }

  // 根据分类返回 emoji 图标
  getCategoryEmoji(category: string): string {
    const emojiMap = new Map<string, string>([
      ['全部', '🔥'],
      ['科技', '🔬'],
      ['财经', '💰'],
      ['时政', '🏛️'],
      ['教育', '📚'],
      ['社会', '🌆'],
      ['体育', '⚽'],
      ['娱乐', '🎬'],
      ['健康', '💊'],
      ['国际', '🌍']
    ]);
    const emoji = emojiMap.get(category);
    return emoji !== undefined ? emoji : '📰';
  }

  // 根据分类返回主题色
  getCategoryColor(category: string): string {
    const colorMap = new Map<string, string>([
      ['全部', '#1890FF'],
      ['科技', '#1890FF'],
      ['财经', '#FA8C16'],
      ['时政', '#F5222D'],
      ['教育', '#722ED1'],
      ['社会', '#8C8C8C'],
      ['体育', '#52C41A'],
      ['娱乐', '#EB2F96'],
      ['健康', '#13C2C2'],
      ['国际', '#2F54EB']
    ]);
    const color = colorMap.get(category);
    return color !== undefined ? color : '#1890FF';
  }

  // 根据分类返回标签的文字色和背景色（搭配更和谐）
  getCategoryTagStyle(category: string): CategoryTagStyle {
    const styleMap = new Map<string, CategoryTagStyle>([
      ['全部', { text: '#1890FF', bg: '#E6F7FF' }],
      ['科技', { text: '#1890FF', bg: '#E6F7FF' }],
      ['财经', { text: '#FA8C16', bg: '#FFF7E6' }],
      ['时政', { text: '#F5222D', bg: '#FFF1F0' }],
      ['教育', { text: '#722ED1', bg: '#F9F0FF' }],
      ['社会', { text: '#595959', bg: '#F5F5F5' }],
      ['体育', { text: '#52C41A', bg: '#F6FFED' }],
      ['娱乐', { text: '#EB2F96', bg: '#FFF0F6' }],
      ['健康', { text: '#13C2C2', bg: '#E6FFFB' }],
      ['国际', { text: '#2F54EB', bg: '#F0F5FF' }]
    ]);
    const style = styleMap.get(category);
    if (style !== undefined) {
      return style;
    }
    return { text: '#1890FF', bg: '#E6F7FF' };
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
      .tabBar(this.TabBuilder('首页', 0))

      TabContent() {
        Stats({refreshTrigger: this.stateRefreshTrigger})
      }
      .tabBar(this.TabBuilder('统计', 1))

      TabContent() {
        Settings()
      }
      .tabBar(this.TabBuilder('设置', 2))
    }
    .vertical(false)
    .barMode(BarMode.Fixed)
    .scrollable(false)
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

  // Tab 栏 Builder（带 emoji 图标和选中高亮）
  @Builder
  TabBuilder(title: string, index: number) {
    Column() {
      Text(this.getTabIcon(title))
        .fontSize(22)
        .fontColor(this.currentTabIndex === index ? '#1890FF' : '#999999')
        .margin({ bottom: 2 })

      Text(title)
        .fontSize(this.getSmallFontSize())
        .fontColor(this.currentTabIndex === index ? '#1890FF' : '#999999')
        .fontWeight(this.currentTabIndex === index ? FontWeight.Medium : FontWeight.Normal)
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
      Row() {
        Text('新闻摘要助手')
          .fontSize(this.getTitleFontSize())
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .layoutWeight(1)

        Text('⟳')
          .fontSize(22)
          .fontColor('#1890FF')
          .width(40)
          .height(40)
          .textAlign(TextAlign.Center)
          .backgroundColor('#E6F7FF')
          .borderRadius(20)
          .onClick(() => {
            this.loadNews();
          })
      }
      .width('100%')
      .height(56)
      .padding({ left: 16, right: 16 })
      .backgroundColor('#FFFFFF')
      .border({ width: { bottom: 1 }, color: '#EEEEEE' })

      // 分类横向滚动栏
      Scroll() {
        Row() {
          ForEach(this.categoryList, (category: string) => {
            Text(`${this.getCategoryEmoji(category)} ${category}`)
              .fontSize(this.getBodyFontSize())
              .fontColor(this.selectedCategory === category ? '#FFFFFF' : '#333333')
              .backgroundColor(this.selectedCategory === category ? '#1890FF' : '#FFFFFF')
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
        List({ space: 12 }) {
          ForEach(this.newsList, (item: NewsItem) => {
            ListItem() {
              Column() {
                Text(item.title)
                  .fontSize(this.getTitleFontSize())
                  .fontColor('#333333')
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
                  .lineHeight(this.getTitleFontSize() * 1.3)

                Text(`${this.getCategoryEmoji(item.category)} ${item.category}`)
                  .fontSize(this.getSmallFontSize())
                  .fontColor(this.getCategoryTagStyle(item.category).text)
                  .backgroundColor(this.getCategoryTagStyle(item.category).bg)
                  .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                  .borderRadius(8)
                  .margin({ top: 10 })
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding(16)
              .backgroundColor('#FFFFFF')
              .borderRadius(12)
              .border({ width: { left: 4 }, color: { left: this.getCategoryColor(item.category) } })
              .shadow({ radius: 4, color: '#1A000000', offsetX: 0, offsetY: 2 })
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