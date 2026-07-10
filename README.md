# 新闻摘要助手

## 项目简介

本项目是一个前后端分离的鸿蒙移动应用，面向新闻阅读与摘要生成场景。用户可在移动端浏览不同类别的新闻，选择“本地摘要（TextRank）”或“AI 摘要（DeepSeek 大模型）”模式生成摘要，并对摘要的完整性与简洁性进行五星评分；评分数据经后端聚合后，在统计页以柱状图形式可视化展示。项目同时支持大字体无障碍模式与全局默认摘要模式设置。

前端核心功能：

- 新闻列表展示与类别筛选
- 新闻详情阅读
- 本地 / AI 双模式摘要生成
- 简短 / 标准 / 详细 三级摘要长度选择
- 双引擎摘要对比视图（TextRank vs DeepSeek）
- 完整性、简洁性双维度五星评分
- 评分统计可视化（柱状图）
- 大字体无障碍模式
- 下拉刷新统计页
- 首页分类 emoji、卡片阴影与主题色标签

## 技术栈

### 前端

- HarmonyOS NEXT / ArkTS
- ArkUI 声明式 UI 框架
- DevEco Studio（兼容 SDK 6.1.1(24)，API 9）
- Hvigor 构建工具
- ohpm 包管理器

### 后端

- Python 3.11+
- FastAPI（Web 框架）
- Uvicorn（ASGI 服务器）
- Pydantic（数据校验）
- jieba（中文分词与关键词提取）
- python-multipart（表单解析）
- OpenAI SDK（调用 DeepSeek 兼容接口）
- python-dotenv（环境变量管理）
- DeepSeek API（国产大模型，生成 AI 摘要）

## 项目结构

```
news-summary-system/
├── backend/                          # Python 后端
│   ├── data/                         # 数据文件目录
│   │   ├── news_demo.json            # 新闻样本数据（由 THUCNews 预处理生成）
│   │   └── ratings.json              # 评分持久化文件（EWMA 平均分 / 次数）
│   ├── main.py                       # FastAPI 入口：路由 / 数据加载 / 摘要 / 评分 / 统计
│   ├── preprocess_thucnews.py        # THUCNews 数据集预处理脚本
│   ├── requirements.txt              # Python 依赖列表
│   ├── .env.example                  # 后端环境变量模板（API Key 等）
│   └── .env                          # 本地环境变量（不上传 Git）
├── frontend/                         # 鸿蒙 ArkTS 前端
│   ├── AppScope/                     # 应用级配置与资源
│   ├── entry/                        # 主模块
│   │   └── src/main/ets/
│   │       ├── entryability/
│   │       │   └── EntryAbility.ets  # 入口 Ability，初始化 AppStorage 全局状态
│   │       ├── model/
│   │       │   └── NewsModel.ets     # TypeScript 数据模型接口
│   │       ├── pages/
│   │       │   ├── Index.ets         # 首页：新闻列表 + 底部 Tab 框架
│   │       │   ├── NewsDetail.ets    # 新闻详情：摘要生成 + 双维度评分
│   │       │   ├── Stats.ets         # 统计页：评分数据柱状图可视化
│   │       │   └── Settings.ets      # 设置页：默认摘要模式 + 大字体开关
│   │       └── service/
│   │           ├── AppConfig.ets     # 后端 BASE_URL 本地配置（不上传 Git）
│   │           ├── AppConfig.example.ets  # 配置模板
│   │           └── HttpService.ets   # 统一 HTTP 请求封装
│   ├── oh-package.json5              # 项目级 ohpm 依赖
│   ├── entry/oh-package.json5        # entry 模块级 ohpm 依赖
│   └── build-profile.json5           # 构建配置
├── docs/                             # 需求分析与设计文档
└── README.md                         # 本文件
```

## 环境准备

### 前端

- DevEco Studio 4.x（推荐）
- HarmonyOS SDK 6.1.1(24) / API 9
- Node.js 16+
- Hvigor（随 DevEco 自带）
- ohpm（OpenHarmony Package Manager，随 DevEco 自带）
- 鸿蒙模拟器或真机（需开启网络权限）

### 后端

- Python 3.11+
- pip / venv（项目已内置 `backend/venv/`）
- 依赖文件：`backend/requirements.txt`
- DeepSeek API Key（用于 AI 摘要模式，可选；未配置时自动降级）

## 快速启动

### 1. 克隆仓库

```bash
git clone https://github.com/ClarkFlyBee/news-summary-system
cd news-summary-system
```

### 2. 启动后端

进入后端目录，激活虚拟环境并安装依赖：

```bash
cd backend
python -m venv venv
# Windows
venv\Scripts\activate
# macOS / Linux
source venv/bin/activate

pip install -r requirements.txt
```

配置环境变量（AI 摘要需要）：

```bash
# 复制模板
cp .env.example .env
# 编辑 .env，填入你的 DeepSeek API Key
```

`.env` 文件示例：

```bash
LLM_API_KEY=sk-xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
LLM_BASE_URL=https://api.deepseek.com
LLM_MODEL=deepseek-chat
```

> 若未配置 `LLM_API_KEY`，AI 摘要模式会自动降级为原文前 80 字节选，不会影响本地摘要和其他接口。

启动 FastAPI 服务：

```bash
python main.py
```

服务默认监听 `0.0.0.0:8000`。启动成功后，终端会打印新闻数据与评分数据加载信息，可访问以下地址验证：

- 健康检查：`http://localhost:8000/`
- 新闻列表：`http://localhost:8000/api/news`

### 3. 启动前端

在 DevEco Studio 中打开 `frontend/` 目录，或在终端执行：

```bash
cd frontend
ohpm install
```

配置后端地址：

1. 复制 `frontend/entry/src/main/ets/service/AppConfig.example.ets` 为 `AppConfig.ets`（如尚未复制）。
2. 将 `BASE_URL` 中的 `YOUR_IP_HERE` 替换为运行后端的机器 IP，例如：

```typescript
export const BASE_URL: string = 'http://192.168.1.100:8000';
```

> 注意：`AppConfig.ets` 已被配置为不上传 Git，仅用于本地联调。

在 DevEco Studio 中点击 **Run > Run 'entry'**，选择已启动的模拟器或连接的真机。编译安装完成后，应用会自动打开。

### 4. 验证前后端连通

打开应用首页，若新闻列表正常加载、顶部类别筛选可用，则说明前后端通信正常。点击任意新闻进入详情页，点击“生成摘要”按钮，若能返回摘要结果，则摘要接口亦正常。

## 主要页面/接口说明

| 前端页面 | 路径 | 对应后端接口 | 说明 |
| --- | --- | --- | --- |
| 首页（新闻列表） | `pages/Index` | `GET /api/news` | 展示新闻列表，支持类别筛选 |
| 类别筛选 | `pages/Index` | `GET /api/categories` | 获取所有新闻类别 |
| 新闻详情 | `pages/NewsDetail` | `GET /api/news/{news_id}` | 查看正文、生成摘要、提交评分 |
| 摘要生成 | `pages/NewsDetail` | `POST /api/summary` | 本地 TextRank 或 DeepSeek AI 摘要，支持三级长度 |
| 双引擎对比 | `pages/NewsDetail` | `POST /api/summary/compare` | 同时返回 TextRank 与 DeepSeek 摘要及耗时 |
| 评分提交 | `pages/NewsDetail` | `POST /api/rating` | 提交完整性与简洁性评分 |
| 统计页 | `pages/Stats` | `GET /api/stats` | 展示各类别本地 / AI 平均分柱状图 |
| 设置页 | `pages/Settings` | 无 | 设置默认摘要模式与大字体模式 |

## 常见问题

### 1. 前端无法连接后端 / 网络请求失败

- 检查 `frontend/entry/src/main/ets/service/AppConfig.ets` 中的 `BASE_URL` 是否填写为后端所在机器的真实 IP，而不是 `localhost` 或 `127.0.0.1`（模拟器/真机无法访问开发机回环地址）。
- 确认 `frontend/entry/src/main/module.json5` 中已声明 `ohos.permission.INTERNET` 网络权限。
- 确认后端已配置 CORS：`main.py` 中已通过 `CORSMiddleware` 允许所有来源，如仍失败，请检查防火墙是否放行 `8000` 端口。

### 2. 统计页切换后数据未刷新

- `Stats.ets` 使用 `@Prop refreshTrigger` 触发重新加载。`Index.ets` 在切换到统计 Tab 时会递增 `stateRefreshTrigger`。若仍遇到列表未刷新，请检查 `ForEach` 的 key 是否发生变化；当前代码已使用 `dataVersion` 版本号强制重建列表项。

### 3. AI 摘要返回降级文本 / 调用失败

- 检查 `backend/.env` 中是否正确配置了 `LLM_API_KEY`。若未配置，AI 模式会降级为原文节选，这是预期行为。
- 检查网络是否能访问 `https://api.deepseek.com`。
- 查看后端日志，若出现超时（15 秒）或 API 错误，会打印 `logger.warning` 并自动降级。

### 4. 模拟器运行内存不足

- 若 DevEco 模拟器出现卡顿或编译失败，请在模拟器设置中适当调大内存（建议 4GB 以上），并关闭不必要的后台进程。
