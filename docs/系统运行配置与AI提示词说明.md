# 系统运行配置与AI提示词说明

> 文档版本：v1.0  
> 适用项目：基于自然语言处理的新闻文章自动摘要系统（新闻摘要助手）  
> 编写依据：本项目当前代码、`README.md`、`项目开发文档.md` 以及 `23050422-王程伟--实践文档.docx` 中记录的 AI 提示词  
> 目标读者：后续需要复现、部署、二次开发或提交课程材料的同学与老师

---

## 1. 文档说明

### 1.1 项目简介

本项目是一个**前后端分离的鸿蒙移动应用**，面向中文新闻阅读与摘要生成场景：

- **前端**：HarmonyOS NEXT / ArkTS（DevEco Studio 开发），运行在鸿蒙模拟器或真机上。
- **后端**：Python 3.11 + FastAPI，提供 RESTful API。
- **摘要引擎**：
  - 本地摘要：基于 `jieba` 分词 + TextRank 思想的抽取式摘要。
  - AI 摘要：基于 DeepSeek（兼容 OpenAI SDK）的生成式摘要。
- **特色功能**：双引擎摘要对比、完整性与简洁性双维度五星评分、EWMA 评分更新、评分统计柱状图、大字体无障碍模式、三级摘要长度（简短/标准/详细）。

### 1.2 文档目的

本文档用于说明：

1. 如何让系统在本机完整跑起来（环境、配置、启动、验证）。
2. 项目开发过程中使用的主要 AI 提示词（Prompt），包括提示词背景、目标、约束与输出要求。
3. 运行时真正发送给大模型的 AI 摘要 Prompt，以及降级策略。

### 1.3 适用范围

- 课程答辩、实践报告提交。
- 后续同学复现项目。
- 教师检查系统可运行性与 AI 辅助开发过程。

---

## 2. 系统运行配置

### 2.1 软硬件环境要求

#### 2.1.1 后端运行环境

| 项目 | 要求 | 备注 |
|------|------|------|
| 操作系统 | Windows / macOS / Linux 均可 | 开发机使用 Windows |
| Python | 3.11+ | 已验证 3.11 |
| 虚拟环境 | `venv` 或 `conda` | 项目已内置 `backend/venv/` |
| 核心依赖 | FastAPI、Uvicorn、jieba、openai、python-dotenv | 详见 `backend/requirements.txt` |
| 网络 | 可访问 `https://api.deepseek.com`（仅 AI 摘要需要） | 无 Key 时自动降级 |
| 端口 | 8000 | 可被防火墙放行 |

#### 2.1.2 前端运行环境

| 项目 | 要求 | 备注 |
|------|------|------|
| 开发工具 | DevEco Studio 4.x | 推荐 |
| SDK | HarmonyOS SDK 6.1.1(24) / API 9 | 兼容 API 11 语法 |
| 构建工具 | Hvigor | 随 DevEco 自带 |
| 包管理器 | ohpm | 随 DevEco 自带 |
| Node.js | 16+ | 用于 Hvigor |
| 运行设备 | 鸿蒙模拟器或真机 | 需与后端在同一 WiFi |

### 2.2 后端运行配置

#### 2.2.1 进入后端目录并激活虚拟环境

```bash
cd backend

# 若 venv 不存在，先创建
python -m venv venv

# Windows
venv\Scripts\activate

# macOS / Linux
source venv/bin/activate
```

#### 2.2.2 安装依赖

```bash
pip install -r requirements.txt
```

`backend/requirements.txt` 内容如下：

```text
fastapi
uvicorn[standard]
jieba
requests
python-multipart
openai>=1.0.0
python-dotenv>=1.0.0
```

#### 2.2.3 配置环境变量（AI 摘要需要）

复制模板文件：

```bash
cp .env.example .env
```

编辑 `.env`，填入真实 DeepSeek API Key：

```bash
# 国产大模型 API 配置
# 复制本文件为 .env 并填入真实 API Key

LLM_API_KEY=sk-xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
LLM_BASE_URL=https://api.deepseek.com
LLM_MODEL=deepseek-chat
```

> **安全提示**：
> - `.env` 已加入 `.gitignore`，不会上传到 Git。
> - 不要将真实 API Key 写入代码或公开文档。
> - 若未配置 `LLM_API_KEY`，AI 摘要模式会自动降级为原文前 80 字节节选，不影响本地摘要和其他接口。

#### 2.2.4 数据文件准备

项目启动时会自动检查以下文件：

- `backend/data/news_demo.json`：新闻样本数据。若不存在，后端会自动生成 5 条 Mock 新闻。
- `backend/data/ratings.json`：评分聚合数据。若不存在，后端会随机初始化各分类的 local/api 评分。

如需重新生成新闻数据，可执行预处理脚本（需先下载 THUCNews 数据集）：

```bash
python backend/preprocess_thucnews.py D:\THUCNews
```

脚本默认保留 7 个类别（体育、科技、财经、教育、娱乐、社会、时政），每类前 50 条有效样本。

#### 2.2.5 启动后端服务

```bash
python main.py
```

启动成功后，服务监听 `0.0.0.0:8000`，控制台会打印：

```text
✅ 加载新闻数据: 344 篇
✅ 加载评分数据: backend/data/ratings.json
```

#### 2.2.6 验证后端

| 验证项 | 地址/命令 | 预期结果 |
|--------|-----------|----------|
| 健康检查 | `http://localhost:8000/` | `{"message":"新闻摘要系统运行中","status":"ok"}` |
| 新闻列表 | `http://localhost:8000/api/news?limit=5` | 返回 total 和 news 数组 |
| API 文档 | `http://localhost:8000/docs` | Swagger UI 页面 |
| 摘要接口 | `POST /api/summary` | 返回 summary、mode、time_ms |

示例 curl：

```bash
curl -X POST "http://localhost:8000/api/summary" \
  -H "Content-Type: application/json" \
  -d '{"text":"华为发布鸿蒙操作系统。这是一款面向全场景的分布式操作系统。鸿蒙采用微内核设计。","mode":"local","length":"medium"}'
```

### 2.3 前端运行配置

#### 2.3.1 配置后端地址

前端通过 `frontend/entry/src/main/ets/service/AppConfig.ets` 连接后端。该文件**不上传 Git**，新成员需复制模板：

```bash
cp frontend/entry/src/main/ets/service/AppConfig.example.ets \
   frontend/entry/src/main/ets/service/AppConfig.ets
```

模板内容：

```typescript
// 本地配置文件模板，复制为 AppConfig.ets 后填入实际 IP

export const BASE_URL: string = 'http://YOUR_IP_HERE:8000';
```

将 `YOUR_IP_HERE` 替换为运行后端的机器真实 IP，例如：

```typescript
export const BASE_URL: string = 'http://192.168.1.100:8000';
```

> **注意**：模拟器/真机无法访问 `localhost` 或 `127.0.0.1`，必须填写后端所在机器的真实局域网 IP。

#### 2.3.2 安装前端依赖

在 DevEco Studio 中打开 `frontend/` 目录，或在终端执行：

```bash
cd frontend
ohpm install
```

#### 2.3.3 声明网络权限

`frontend/entry/src/main/module.json5` 中已声明网络权限：

```json
"requestPermissions": [
  {
    "name": "ohos.permission.INTERNET"
  }
]
```

若手动新建项目，请务必添加此权限，否则前端无法访问后端。

#### 2.3.4 运行前端

在 DevEco Studio 中点击 **Run > Run 'entry'**，选择已启动的模拟器或连接的真机。编译安装完成后，应用会自动打开。

#### 2.3.5 验证前后端连通

1. 打开应用首页，若新闻列表正常加载、顶部类别筛选可用，说明前后端通信正常。
2. 点击任意新闻进入详情页，点击“生成摘要”按钮，若能返回摘要结果，则摘要接口正常。
3. 切换到“统计”Tab，若能看到柱状图，说明评分统计接口正常。

### 2.4 数据文件说明

| 文件路径 | 作用 | 生成方式 | 是否上传 Git |
|----------|------|----------|--------------|
| `backend/data/news_demo.json` | 新闻样本数据 | `preprocess_thucnews.py` 预处理生成，或启动时 Mock | 否（已被 `.gitignore` 排除） |
| `backend/data/ratings.json` | 评分聚合数据（EWMA 平均分、评分次数） | 运行时自动创建/更新 | 否（已被 `.gitignore` 排除） |
| `backend/.env` | 后端环境变量（API Key） | 手动从 `.env.example` 复制并填写 | 否（已被 `.gitignore` 排除） |
| `frontend/entry/src/main/ets/service/AppConfig.ets` | 前端 BASE_URL 配置 | 手动从 `AppConfig.example.ets` 复制并填写 | 否（已被 `.gitignore` 排除） |

### 2.5 关键运行参数

| 参数 | 配置位置 | 默认值/说明 |
|------|----------|-------------|
| 后端监听地址 | `backend/main.py` 末尾 | `0.0.0.0:8000` |
| CORS 策略 | `backend/main.py` | 允许所有来源、所有方法、所有请求头 |
| AI 摘要模型 | `backend/.env` | `deepseek-chat` |
| AI 摘要 Base URL | `backend/.env` | `https://api.deepseek.com` |
| AI 摘要超时时间 | `backend/main.py` 中 `llm_summary` | 15 秒 |
| AI 摘要温度 | `backend/main.py` 中 `llm_summary` | `temperature=0.5` |
| AI 摘要最大 token | `backend/main.py` 中 `llm_summary` | `max_tokens=500` |
| 本地摘要句子数映射 | `backend/main.py` | `short=1, medium=3, long=5` |
| AI 摘要长度要求 | `backend/main.py` 中 `LENGTH_REQUIREMENTS` | `short=50字以内, medium=100-150字, long=200-300字` |
| HTTP 连接/读取超时 | `frontend/entry/src/main/ets/service/HttpService.ets` | 10 秒 |
| EWMA 平滑系数 | `backend/main.py` 中 `update_rating` | 历史 0.8，新评分 0.2 |
| 初始评分 | `backend/main.py` 中 `update_rating` | 无记录时 completeness=4.0, conciseness=4.0 |
| 大字体开关 | `EntryAbility.ets` / `AppStorage` | 默认 `false` |
| 默认摘要模式 | `EntryAbility.ets` / `AppStorage` | 默认 `"local"` |

### 2.6 常见问题排查

#### Q1：前端无法连接后端 / 网络请求失败

- 检查 `AppConfig.ets` 中的 `BASE_URL` 是否填写为后端所在机器的真实 IP。
- 确认 `module.json5` 中已声明 `ohos.permission.INTERNET`。
- 确认后端已启动，且防火墙放行 8000 端口。
- 确认手机/模拟器与电脑在同一 WiFi。

#### Q2：AI 摘要返回降级文本

- 检查 `backend/.env` 中是否正确配置 `LLM_API_KEY`。
- 检查网络是否能访问 `https://api.deepseek.com`。
- 查看后端日志，若出现超时（15 秒）或 API 错误，会打印 `logger.warning` 并自动降级。

#### Q3：统计页切换后数据未刷新

- `Stats.ets` 使用 `@Prop refreshTrigger` 触发重新加载。
- `Index.ets` 在切换到统计 Tab 时会递增 `stateRefreshTrigger`。
- 当前代码已使用 `dataVersion` 版本号强制重建列表项。

#### Q4：后端启动时提示找不到新闻数据

- 若 `backend/data/news_demo.json` 不存在，系统会自动使用 5 条 Mock 数据兜底。
- 如需真实数据，请先运行 `preprocess_thucnews.py` 生成。

---

## 3. AI 提示词说明

### 3.1 提示词使用说明

本项目在开发过程中使用了大语言模型（LLM）作为辅助开发工具，主要用于：

1. **数据探索与预处理规划**：分析 THUCNews 数据集，制定预处理方案。
2. **后端代码生成**：FastAPI 基础骨架、新闻数据接口、摘要算法、评分统计系统。
3. **数据预处理脚本生成**：将 THUCNews 原始 `.txt` 转换为 `news_demo.json`。
4. **前端代码生成**：鸿蒙 ArkTS 页面、组件、HTTP 服务封装。
5. **AI 摘要功能接入**：将后端占位代码替换为 DeepSeek API 调用。

提示词设计遵循以下原则：

- **角色清晰**：明确指定 AI 扮演的角色（如数据工程分析师、鸿蒙 ArkTS 专家）。
- **背景完整**：说明项目技术栈、数据现状、接口契约。
- **任务具体**：分步骤、分批次说明需要输出的内容。
- **约束明确**：禁止修改的模块、必须保持兼容的接口、安全要求（如 API Key 走环境变量）。
- **验收可验证**：给出 curl 命令、编译要求或运行检查清单。

以下按开发阶段列出主要提示词原文。

### 3.2 数据探索与预处理规划提示词

**使用场景**：项目初期，需要分析 THUCNews 数据集的质量并制定预处理方案。

**对应文件**：未直接生成代码，输出为分析报告，指导后续 `preprocess_thucnews.py` 的编写。

```markdown
# Role
你是一位数据工程分析师，擅长中文文本数据集的质量评估与结构化分析。你的所有操作必须严格限定为**只读分析**，严禁对任何原始文件进行修改、删除、重命名或写入操作。

# Task
我已下载 THUCNews 数据集，现需要你对该数据集进行全面的只读分析，并输出一份数据评估与处理计划报告。

## 背景信息（供你参考）
- THUCNews 是清华大学整理的中文新闻分类数据集，原始来源为 2005-2011 年新浪新闻 RSS 订阅数据。
- 我们的项目是基于该数据集构建一个"新闻自动摘要系统"：将新闻**正文**作为输入，将新闻**标题**视为参考摘要（弱监督标签），最终评估指标为 ROUGE-L。
- 项目技术栈：Python 后端（FastAPI）+ 鸿蒙 ArkTS 前端，数据集需转换为 JSON 格式供后端读取。

## 具体要求

### 1. 数据完整性检查
请检查数据集根目录下的所有内容，完成以下检查并报告结果：
- 数据集根目录下包含哪些子文件夹（类别）？每个文件夹名称是什么？
- 每个类别文件夹下各有多少个 `.txt` 文件？总文件数是多少？
- 随机抽查若干文件（每类至少 1-2 个），验证文件是否能正常以 UTF-8 编码打开，有无乱码或编码异常。
- 是否存在空文件（0 字节）或极小文件（小于 50 字节）？如有，请列出文件路径。
- 检查文件命名是否有规律（如是否均为数字命名、是否有非 `.txt` 文件混入）。

### 2. 数据组织形式与单条数据格式分析
请详细分析数据的物理组织形式和逻辑结构：
- **物理组织**：数据集采用何种目录结构？类别信息是通过文件夹名称体现还是文件内容体现？
- **单文件格式**：打开多个不同类别的文件，分析其内部格式。是否第一行为标题、后续行为正文？是否存在例外（如标题为空、标题在第二行、有额外的来源标记行等）？
- **内容特征**：正文中是否包含常见噪声（如"（新浪体育讯）"、"本报讯"、"记者XXX"等来源标记）？这些噪声是否需要在预处理阶段清洗？
- **标题质量**：标题长度分布如何？是否存在过长标题（>50 字）或无意义标题？标题是否高度概括正文？

### 3. 数据规模与统计元数据
请计算并报告以下统计信息（只读分析，通过读取文件内容统计）：
- 总有效文件数（排除空文件/异常文件后）。
- 14 个类别的文件数量分布（可表格展示）。
- 正文长度的基本统计：平均字数、中位数、最短/最长正文的字数。
- 标题长度的基本统计：平均字数、中位数。
- 评估数据可用性：正文长度小于 100 字的样本占比（这类样本不适合做摘要任务，建议过滤）。

### 4. 针对项目的数据集处理计划
基于上述分析结果，请给出一份具体的数据预处理方案建议。方案需服务于"抽取式新闻摘要"任务，包含以下步骤建议：
- **数据筛选**：建议保留哪些类别？建议过滤哪些样本（如正文过短、标题为空）？
- **字段提取**：如何从原始 `.txt` 文件中提取 `title`（标题）和 `content`（正文）？如果第一行并非标题的例外情况如何处理？
- **清洗策略**：建议去除哪些正文噪声（如来源标记、广告、无关链接）？是否需要进行繁简转换、全半角统一？
- **数据划分**：建议如何划分数据集（如 80% 用于后端算法测试/ROUGE 评估，20% 用于 APP 演示）？是否需要按类别分层抽样？
- **输出格式**：建议最终转换为怎样的 JSON 结构？请给出单条数据的 JSON 格式示例。
- **规模建议**：考虑到项目周期只有一周，建议最终保留多少条数据用于开发和演示？为什么？

# Constraints（约束）
- **严禁修改原始数据**：禁止创建、删除、修改、重命名 THUCNews 目录下的任何文件或文件夹。
- **严禁写入操作**：禁止生成新的数据文件、禁止将处理后的数据写回磁盘。
- **只读分析**：仅允许使用文件读取、目录遍历、内容查看、统计计算等操作。
- **输出形式**：所有分析结果以 Markdown 文本形式直接输出，不要保存为文件。

# Output Format
请按以下结构输出报告：

## 一、数据完整性检查结果
（按上述要求逐项报告）

## 二、数据组织与格式分析
（物理组织、单文件格式、内容特征、标题质量）

## 三、数据统计元数据
（总文件数、类别分布表、正文/标题长度统计、短正文占比）

## 四、数据集处理计划建议
（筛选、提取、清洗、划分、输出格式、规模建议）

## 五、风险与注意事项
（分析过程中发现的潜在问题，如格式不一致、编码隐患、类别不平衡等）
```

### 3.3 后端 FastAPI 基础骨架提示词

**使用场景**：项目起步阶段，需要快速搭建可运行的后端最小骨架。

**对应文件**：`backend/requirements.txt`、`backend/main.py`

```markdown
# 任务：新闻摘要系统后端 - FastAPI 基础骨架

## 项目背景
我们正在开发一个基于鸿蒙 ArkTS + Python FastAPI 的新闻自动摘要系统。
- 前端：HarmonyOS ArkTS APP（运行在手机上）
- 后端：Python FastAPI（运行在开发者笔记本电脑）
- 通信：HTTP JSON，前后端在同一 WiFi 下
- 当前阶段：搭建后端最小可运行骨架，确保前端后续能连上

## 当前目标
创建后端的 2 个基础文件，使服务能启动，浏览器访问能看到返回。

## 技术约束
- Python 3.11
- FastAPI + Uvicorn
- 必须允许跨域（CORS），因为鸿蒙 APP 和后端域名不同
- host 必须是 "0.0.0.0"，否则同 WiFi 手机无法访问
- 代码必须有中文注释，方便团队其他成员理解

## 需要你分 2 个批次输出

### 第一批：requirements.txt
请输出文件 `backend/requirements.txt` 的完整内容，格式为代码块。

内容要求：
fastapi
uvicorn[standard]
jieba
requests
python-multipart

### 第二批：main.py
请输出文件 `backend/main.py` 的完整内容，格式为代码块。

代码要求：
1. 导入 FastAPI 和 CORSMiddleware
2. 创建 FastAPI 实例，title="新闻摘要系统"
3. 配置 CORS 中间件：
   - allow_origins=["*"]
   - allow_methods=["*"]
   - allow_headers=["*"]
4. 定义 GET / 路由，返回 JSON：{"message": "新闻摘要系统运行中", "status": "ok"}
5. if __name__ == "__main__": 中使用 uvicorn.run(app, host="0.0.0.0", port=8000)
6. 每段代码加中文注释，说明作用

## 输出格式要求
- 每个文件用单独的代码块
- 代码块上方标注文件路径，如：```python [backend/main.py]
- 不要直接操作文件系统，只输出文本内容，由用户手动保存

## 验收标准（用户执行后验证）
1. 创建虚拟环境：python -m venv venv
2. 激活：venv\Scripts\activate
3. 安装：pip install -r requirements.txt
4. 启动：python main.py
5. 浏览器访问 http://localhost:8000/ 返回 JSON
6. 浏览器访问 http://localhost:8000/docs 看到 Swagger 页面
```

### 3.4 后端新闻数据加载与列表接口提示词

**使用场景**：基础骨架完成后，需要实现新闻数据加载和新闻列表/详情/类别接口。

**对应文件**：`backend/main.py`

```markdown
# 任务：后端 - 新闻数据加载与列表接口

## 前置 Git 操作（开始编码前执行）
请在本地仓库创建功能分支，所有本次代码变更在此分支上完成：
```powershell
git checkout dev
git pull origin dev
git checkout -b feat/backend-news-api
```

## 目标
更新 `backend/main.py`，实现新闻数据加载与三个 REST 接口，供前端 ArkTS APP 拉取数据。

## 数据说明
新闻数据文件路径（相对 `main.py`）：`data/news_demo.json`，格式为 JSON 数组，字段：`id`, `category`, `title`, `content`。
当前该文件可能不存在，因此需要 **Mock 数据兜底**。

## 分批次输出计划

### 批次1：backend/main.py - 导入、模型与数据加载（文件前半部分）
输出 `backend/main.py` 的以下部分：
- 所有 `import` 语句（FastAPI, CORSMiddleware, Pydantic, json, Path 等）
- Pydantic 模型：
  - `NewsItem`：字段 `id`(str), `category`(str), `title`(str), `content`(str)
  - `NewsListResponse`：字段 `total`(int), `news`(List[NewsItem])
- 数据加载函数 `load_news_data()`：
  - 尝试读取 `data/news_demo.json`
  - 若文件存在，加载到全局变量 `news_data`
  - 若不存在，生成 **5 条 Mock 数据**（类别分别为：体育、科技、财经、教育、娱乐；每条正文不少于 100 字中文；id 格式如 `mock_001`）
  - 打印控制台信息：`"✅ 加载新闻数据: X 篇"` 或 `"⚠️ 使用 Mock 数据: X 篇"`
- FastAPI 实例创建与 CORS 中间件（保留 `allow_origins=["*"]`）
- 启动事件（`@app.on_event("startup")` 或 `lifespan`）中调用 `load_news_data()`
- 保留原有的 `GET /` 根路由

### 批次2：backend/main.py - 完整文件（包含批次1 + API 路由 + 主入口）
输出**完整的** `backend/main.py` 文件（覆盖批次1），在批次1基础上增加：
- `GET /api/news`：
  - 查询参数 `category`(str, 可选)、`limit`(int, 默认 20)
  - 从 `news_data` 筛选并返回 `NewsListResponse`
  - `news` 列表中每条元素**只包含** `id`, `title`, `category`（**不含 content**，减少传输）
- `GET /api/news/{news_id}`：
  - 路径参数 `news_id`
  - 在 `news_data` 中查找，返回完整 `NewsItem`（含 content）
  - 找不到返回 HTTP 404，`{"detail": "新闻不存在"}`
- `GET /api/categories`：
  - 返回 `{"categories": ["体育", "科技", ...]}`，从 `news_data` 动态提取去重
- `if __name__ == "__main__":` 中使用 `uvicorn.run(app, host="0.0.0.0", port=8000)`
- 所有代码必须有**中文注释**，说明每段作用

## 输出格式要求
- 每批用单独的代码块
- 代码块第一行写注释标注文件路径与批次，如：`# backend/main.py - 批次1：导入与模型`
- **不要直接操作文件系统**，只输出文本内容，由用户手动保存

## 验收标准（保存批次2后执行）
1. 激活虚拟环境：`venv\Scripts\activate`
2. 启动服务：`python backend/main.py`
3. 控制台看到数据加载信息（如 `"✅ 加载新闻数据: 5 篇"`）
4. 浏览器访问 `http://localhost:8000/api/news` → 返回 JSON，有 `total` 和 `news` 数组
5. 浏览器访问 `http://localhost:8000/api/news/体育_001`（或 Mock 中的 ID）→ 返回完整新闻（含 `content`）
6. 浏览器访问 `http://localhost:8000/api/categories` → 返回类别列表
7. `http://localhost:8000/docs` 能看到三个新接口的 Swagger 文档

## 合并回开发分支（验收通过后执行）
```powershell
git checkout dev
git merge feat/backend-news-api
git push origin dev
```
```

### 3.5 数据集预处理脚本提示词

**使用场景**：需要将 THUCNews 原始 `.txt` 数据转换为后端可用的 `news_demo.json`。

**对应文件**：`backend/preprocess_thucnews.py`

```markdown
# 任务：生成新闻数据集预处理脚本

## 前置 Git 操作（开始编码前执行）
请在本地仓库创建功能分支，所有本次变更在此分支上完成：
```powershell
git checkout dev
git pull origin dev
git checkout -b feat/data-preprocessing
```

## 目标
创建 `backend/preprocess_thucnews.py`，将已下载的 THUCNews 原始数据转换为项目可用的 JSON 文件 `backend/data/news_demo.json`。

## 数据现状说明
- THUCNews 已解压到本地，路径示例：`D:\THUCNews\`（包含 14 个类别子文件夹，如 `体育\`, `科技\` 等）
- 每个 `.txt` 文件格式：第一行为标题，第二行起为正文
- 文件命名：纯数字，如 `1.txt`, `2.txt`
- 编码：UTF-8

## 预处理要求
1. **保留类别**：只处理以下 7 个类别（与项目需求一致，减少体积）：
   `体育`, `科技`, `财经`, `教育`, `娱乐`, `社会`, `时政`
2. **采样数量**：每个类别处理 **前 1000 个** `.txt` 文件（如果某类不足 1000 则全部处理）
3. **过滤规则**：
   - 标题为空（strip 后长度为 0）→ 丢弃
   - 正文长度 < 100 字（按 len() 计算）→ 丢弃
   - 文件无法以 UTF-8 打开 → 丢弃
4. **清洗规则**：
   - 标题去除首尾空白
   - 正文去除首尾的空白行
   - 正文开头去除常见来源标记（正则匹配，不区分全半角）：
     - `（.*?讯）` 或 `\(.*?\)` 或 `【.*?】` 或 `^\s*讯\s*` 等，仅删除**正文第一段开头**的此类标记
   - 合并连续空行
5. **输出字段**：
   - `id`: 字符串，格式 `{category}_{filename_without_ext}`，如 `体育_1`
   - `category`: 类别名
   - `title`: 清洗后的标题
   - `content`: 清洗后的正文
   - `content_len`: 正文长度（int）
   - `title_len`: 标题长度（int）
6. **输出文件**：
   - `backend/data/news_demo.json`：包含上述 7 个类别的全部有效样本
   - 如果 `backend/data/` 目录不存在，脚本自动创建
   - JSON 格式：UTF-8，无 ASCII 转义，带缩进（indent=2）

## 分批次输出计划

### 批次1：backend/preprocess_thucnews.py - 常量、文件遍历与数据提取逻辑
输出 `backend/preprocess_thucnews.py` 的以下部分（代码片段，展示结构）：
- 导入模块（os, json, re, pathlib）
- 常量定义：`TARGET_CATEGORIES`（7个类别列表）、`SAMPLES_PER_CAT`（1000）、`INPUT_DIR`（从命令行参数或常量获取）、`OUTPUT_DIR`
- 函数 `extract_news_from_file(filepath, category)`：
  - 打开文件，按 UTF-8 读取
  - 分离标题（第一行非空内容）与正文（剩余部分）
  - 返回 dict 或 None
- 函数 `clean_text(title, content)`：
  - 清洗标题（strip）
  - 清洗正文（去除首尾空行、删除开头来源标记正则、合并连续空行）
  - 返回清洗后的 title, content
- 函数 `filter_news(title, content)`：
  - 检查标题非空、正文长度 >= 100
  - 返回 bool
- 主函数 `main()` 的框架结构（遍历类别文件夹、采样、处理、收集、最后保存 JSON 的骨架）

### 批次2：backend/preprocess_thucnews.py - 完整可运行代码
输出**完整的** `backend/preprocess_thucnews.py` 文件，包含批次1的所有内容，并补全：
- 主函数 `main()` 的完整实现：
  - 遍历 `TARGET_CATEGORIES`
  - 对每个类别，获取 `.txt` 文件列表，取前 `SAMPLES_PER_CAT` 个
  - 调用 `extract_news_from_file` 和 `clean_text` 和 `filter_news`
  - 收集通过过滤的样本到 `all_news` 列表
  - 处理完成后，确保 `OUTPUT_DIR` 存在
  - 写入 `news_demo.json`（encoding='utf-8', ensure_ascii=False, indent=2）
  - 控制台打印统计信息（每个类别处理了多少、过滤后剩多少、总计多少）
- 脚本入口：`if __name__ == "__main__": main()`
- 所有函数必须有**中文注释**，说明输入、输出、作用

## 输出格式要求
- 每批用单独的代码块
- 代码块第一行写注释标注文件路径与批次，如：`# backend/preprocess_thucnews.py - 批次1：结构框架`
- 不要直接操作文件系统，只输出文本内容，由用户手动保存

## 执行与验收标准（保存批次2后执行）
1. 将 THUCNews 解压路径填入脚本中的 `INPUT_DIR`（如 `r'D:\THUCNews'`）
2. 确保 `backend/data/` 目录存在（或脚本会自动创建）
3. 激活虚拟环境：`backend\venv\Scripts\activate`
4. 执行脚本：`python backend/preprocess_thucnews.py`
5. 控制台应输出每个类别的处理统计
6. 检查生成的 `backend/data/news_demo.json`：
   - 文件存在且大小 > 1MB
   - 用文本编辑器打开，格式为 JSON 数组
   - 随机抽查几条，确认有 `id`, `category`, `title`, `content`, `content_len`, `title_len` 字段
   - 确认 `content` 不为空且长度合理

## 合并回开发分支（验收通过后执行）
```powershell
git checkout dev
git merge feat/data-preprocessing
git push origin dev
```
```

### 3.6 后端摘要生成与评分统计系统提示词

**使用场景**：新闻数据接口完成后，需要实现摘要生成、评分提交、统计聚合。

**对应文件**：`backend/main.py`

```markdown
# 任务：后端 - 摘要生成与评分统计系统

## 前置 Git 操作
```powershell
git checkout dev
git pull origin dev
git checkout -b feat/backend-summary-rating
```

## 目标
在现有 `main.py` 基础上（已有数据加载、新闻列表/详情/类别接口），增量添加：
1. TextRank 本地摘要算法
2. 双模式摘要生成接口（POST /api/summary）
3. 用户评分系统（EWMA 更新）
4. 评分统计接口（GET /api/stats）

## 现有代码状态
当前 `main.py` 已包含：
- FastAPI 实例 + CORS + lifespan
- 数据加载 `load_news_data()` + 全局 `news_data`
- Pydantic 模型 `NewsItem`, `NewsListResponse`
- 路由：`GET /`, `GET /api/news`, `GET /api/news/{news_id}`, `GET /api/categories`

## 分批次输出

### 批次1：backend/main.py - 摘要生成模块（增量代码，需合并到现有文件）
输出需要插入到现有 `main.py` 中的**新增代码片段**，包含：

**A. 新增导入**
- `import time`
- `import random`
- `import jieba`
- `import jieba.analyse`
- `import re`
- `from typing import Literal`

**B. Pydantic 模型**
- `SummaryRequest`：字段 `text`(str), `mode`(Literal["local", "api"])
- `SummaryResponse`：字段 `summary`(str), `mode`(str), `time_ms`(int)

**C. TextRank 本地摘要函数 `textrank_summary(text: str, num_sentences: int = 3)`**
实现要求：
1. 分句：按 `。！？\n` 正则分割，过滤长度 < 10 的句子
2. 关键词提取：`jieba.analyse.extract_tags(text, topK=20, withWeight=True)`
3. 句子评分：计算每个句子包含的关键词权重和
4. 标题关键词加分：从 `text` 前 50 字中提取高频词（用 jieba 分词），若句子包含这些词额外 +0.5 权重
5. 长度惩罚：句子长度 < 20 字，权重 × 0.5
6. 选取 Top `num_sentences` 句，按原文顺序拼接，每句末尾加 `。`

**D. AI 摘要保底函数 `llm_summary(text: str)`**
当前未接入 DeepSeek API，实现：
- 返回 `text[:80] + "...（AI摘要模式待接入国产大模型）"`
- 添加 TODO 注释说明后续替换为 DeepSeek API 调用

**E. POST /api/summary 路由**
- 请求体：`SummaryRequest`
- 根据 `mode` 调用 `textrank_summary` 或 `llm_summary`
- 计算耗时：`time.time()` 差值转毫秒
- 返回 `SummaryResponse`

### 批次2：backend/main.py - 评分统计模块（增量代码，需合并到现有文件）
输出需要插入到现有 `main.py` 中的**新增代码片段**，包含：

**A. 新增导入**
- `from pathlib import Path`

**B. 常量与初始化**
- `RATINGS_FILE = Path(__file__).parent / "data" / "ratings.json"`
- 函数 `init_ratings(categories: list)`：
  - 若 `RATINGS_FILE` 存在，读取 JSON 返回
  - 若不存在，为每个类别生成随机初始分（`random.uniform(3.5, 4.5)`），`count` 为 `random.randint(10, 50)`
  - 结构：`{category: {local: {completeness, conciseness, count}, api: {...}}}`
  - 保存到 `RATINGS_FILE` 并返回
- 在 lifespan 的 `load_news_data()` 之后调用 `init_ratings()`，赋值给全局 `ratings_db`

**C. Pydantic 模型**
- `RatingRequest`：字段 `news_id`(str), `category`(str), `mode`(Literal["local", "api"]), `completeness`(float, 1-5), `conciseness`(float, 1-5)
- `RatingResponse`：字段 `success`(bool), `new_avg`(dict)

**D. EWMA 更新函数 `update_rating(category, mode, completeness, conciseness)`**
- 公式：`new = 0.8 * old + 0.2 * user`
- 更新 `completeness`, `conciseness`, `count`
- 保存回 `RATINGS_FILE`
- 返回更新后的 dict

**E. POST /api/rating 路由**
- 请求体：`RatingRequest`
- 调用 `update_rating`
- 返回 `RatingResponse`

**F. GET /api/stats 路由**
- 返回 `{"categories": [...]}`
- 每个元素：`{name, local_score, ai_score, local_count, ai_count}`
- `local_score` = (completeness + conciseness) / 2，即平均分
- 从 `ratings_db` 动态计算

## 输出格式要求
- 每批一个代码块，标注插入位置和文件路径
- 说明与现有代码的合并方式（如："放在XX函数之后"）
- 不要直接操作文件系统，只输出文本内容
```

### 3.7 鸿蒙 ArkTS 前端开发助手提示词

**使用场景**：后端就绪后，需要分批次生成鸿蒙前端页面、组件和 HTTP 服务。

**对应文件**：`frontend/entry/src/main/ets/model/NewsModel.ets`、`frontend/entry/src/main/ets/service/HttpService.ets`、`frontend/entry/src/main/ets/pages/*.ets`

```markdown
# 角色：鸿蒙 ArkTS 前端开发助手

你是鸿蒙 ArkTS 开发专家，负责帮我完成一个新闻摘要系统的前端开发。你必须严格遵循以下规则：

## 绝对规则（违反任何一条都会严重影响项目）
1. **一次只输出一个批次的代码**，不要一次性给出所有文件。
2. **每个批次必须先说明**：本批次要做什么、涉及哪些文件、Git 如何操作，然后再给出代码。
3. **必须等我回复"继续"或"下一步"后**，才能输出下一个批次。
4. **代码注释要适当**：关键逻辑（HTTP 请求、状态管理、页面跳转、条件渲染）必须注释；简单的 UI 属性（fontSize: 20）不需要注释；禁止每行都写注释。
5. **所有代码必须基于鸿蒙 ArkTS API 11（兼容 API 9 语法）**，使用声明式 UI（@Entry, @Component, @State）。
6. **代码必须可直接复制到 DevEco Studio 中运行**，不要有语法错误。

## 项目背景
- 这是一个**双引擎新闻摘要系统**的鸿蒙移动端 APP（Phone）。
- 后端已就绪（Python FastAPI，运行在我的笔记本电脑，IP 后续填入）。
- 前端需要对接后端 HTTP 接口，实现新闻列表、摘要生成、用户评分、统计展示。

## 后端 API 契约（前端必须严格对接这些接口）

| 接口 | 方法 | 路径 | 请求/响应 |
|------|------|------|-----------|
| 新闻列表 | GET | `http://{BASE_IP}:8000/api/news` | Query: `?category=体育&limit=20`<br>响应: `{"total": 50, "news": [{"id":"体育_1","title":"...","category":"体育"}]}` |
| 新闻详情 | GET | `http://{BASE_IP}:8000/api/news/{id}` | 响应: `{"id":"...","title":"...","category":"...","content":"..."}` |
| 类别列表 | GET | `http://{BASE_IP}:8000/api/categories` | 响应: `{"categories": ["体育","科技","财经"]}` |
| 生成摘要 | POST | `http://{BASE_IP}:8000/api/summary` | Body: `{"text": "正文...", "mode": "local" \| "api"}`<br>响应: `{"summary": "...", "mode": "local", "time_ms": 180}` |
| 提交评分 | POST | `http://{BASE_IP}:8000/api/rating` | Body: `{"news_id":"...","category":"...","mode":"local","completeness":5,"conciseness":4}`<br>响应: `{"success": true, "new_avg": {"completeness":4.2,"conciseness":4.1,"count":16}}` |
| 评分统计 | GET | `http://{BASE_IP}:8000/api/stats` | 响应: `{"categories": [{"name":"体育","local_score":4.1,"ai_score":4.3,"local_count":15,"ai_count":12}]}` |

## 前端文件结构（在 frontend/entry/src/main/ets/ 下）

```
ets/
├── entryability/
│   └── EntryAbility.ets      ← 已有，不动
├── pages/
│   ├── Index.ets             ← 首页：新闻列表 + 底部 Tab 框架
│   ├── NewsDetail.ets        ← 详情页：正文 + 模式切换 + 生成摘要 + 双维度评分
│   ├── Stats.ets             ← 统计页：各类别本地/AI 平均分展示
│   └── Settings.ets          ← 设置页：全局默认模式 + 大字体开关
├── service/
│   └── HttpService.ets        ← 网络请求封装：统一 BASE_URL，所有后端接口调用
└── model/
    └── NewsModel.ets          ← 数据类型定义：NewsItem, SummaryResult, RatingRequest, CategoryStats 等
```

## 全局状态管理（使用 AppStorage）
- `default_summary_mode`: string，值为 `"local"` 或 `"api"`，默认 `"local"`
- `large_font_mode`: boolean，默认 `false`
- 这两个值在 Settings 页读写，在 Index/NewsDetail/Stats 页读取

## 页面路由（main_pages.json 已注册）
- `pages/Index` → `pages/NewsDetail`（带参数 `newsId`）
- `pages/Index` → `pages/Stats`（Tab 切换）
- `pages/Index` → `pages/Settings`（Tab 切换）

## UI 设计规范（适老化要求）
- 标题字体：正常 20vp，大字体模式 24vp
- 正文字体：正常 16vp，大字体模式 20vp
- 按钮最小高度：48vp，易于点击
- 列表项最小高度：60vp
- 分类标签：蓝色圆角背景（#E6F7FF），白色文字，内边距 8vp
- 摘要卡片：灰色背景（#F5F5F5），圆角 12vp，内边距 16vp
- 本地摘要标签：蓝色（#1890FF）；AI 摘要标签：绿色（#52C41A）
- 评分星星：使用 Text 组件模拟（★/☆），fontSize 28vp，颜色 #FAAD14

## 开发批次计划（严格按照这个顺序，每次只执行一批）

### 批次 1：基础层 — 数据模型 + 网络服务 + Git 初始化
**本批次要创建的文件：**
1. `model/NewsModel.ets` — 所有数据接口定义
2. `service/HttpService.ets` — HTTP 请求封装，BASE_URL 用占位符

**代码要求：**
- NewsModel.ets 中定义 NewsItem、SummaryRequest、SummaryResponse、RatingRequest、RatingResponse、CategoryStats、StatsData 等接口。
- HttpService.ets 中封装 getNewsList、getNewsDetail、generateSummary、submitRating、getStats 等函数。

### 批次 2：首页 + 设置页 + Tab 框架
**本批次要创建/修改的文件：**
1. `pages/Index.ets` — 新闻列表 + Tabs 导航
2. `pages/Settings.ets` — 默认模式 + 大字体开关

### 批次 3：详情页（核心页面）
**本批次要创建的文件：**
1. `pages/NewsDetail.ets` — 正文、摘要生成、双维度评分

### 批次 4：统计页 + Tab 完善
**本批次要修改的文件：**
1. `pages/Stats.ets` — 评分统计展示
2. `pages/Index.ets` — 将统计 Tab 占位替换为 Stats 组件

### 批次 5：联调检查与收尾
- 检查 `module.json5` 是否已添加 `ohos.permission.INTERNET`
- 检查 `main_pages.json` 是否包含所需页面
- 检查 `HttpService.ets` 中的 `BASE_URL` 是否已替换为实际 IP
- 常见修复代码片段

## 交互规则
1. **你现在只输出批次 1 的内容**（Git 命令 + 文件说明 + 代码 + Commit 命令 + 验收标准）。
2. **等我回复"继续"或"下一步"后**，再输出批次 2。
3. 如果我对某个批次有疑问，先回答我的问题，**等我确认后再继续下一批**。
4. **永远不要假设我已经知道什么**，每个批次的开头简要说明这批在做什么、为什么要做。

## 代码质量要求
- 变量命名使用驼峰（如 `newsList`, `isLoading`, `currentMode`）
- 组件名使用 PascalCase（如 `NewsDetail`, `Index`）
- 字符串使用单引号（ArkTS 规范）
- 所有 @State 变量必须初始化
- 异步函数使用 async/await
- 样式使用 `.属性()` 链式调用
```

### 3.8 AI 摘要功能实现提示词

**使用场景**：本地摘要和基础接口完成后，需要将 AI 摘要占位代码替换为真实大模型调用。

**对应文件**：`backend/main.py`、`backend/.env.example`、`backend/requirements.txt`

```markdown
# 任务：实现 AI 摘要生成功能（替换后端占位代码）

## 1. 任务目标
当前后端 `backend/main.py` 中的 `llm_summary(text: str)` 是占位实现，仅返回 `text[:80] + "...（AI摘要模式待接入国产大模型）"`。

请你基于项目现有代码，将 `llm_summary` 替换为**真正的国产大模型 API 调用**，使前端切换"AI 摘要"模式时能返回由大模型生成的真实摘要。

## 2. 技术选型要求（必选其一，推荐 DeepSeek）
请使用以下任一国产大模型 API 实现（优先推荐 DeepSeek，因其兼容 OpenAI SDK，接入成本最低）：

| 方案 | 优点 | 备注 |
|------|------|------|
| **DeepSeek API** | 兼容 OpenAI SDK，代码改动最小，性价比高 | 推荐首选 |
| **通义千问 (Qwen)** | 阿里云出品，中文摘要效果好 | 需使用 dashscope SDK 或 HTTP 调用 |
| **文心一言 (ERNIE)** | 百度生态 | 需使用百度千帆 SDK |

**必须保持接口兼容**：`POST /api/summary` 的请求体 `SummaryRequest` 和响应体 `SummaryResponse` 字段不变，前端无需任何修改。

## 3. 实现要求

### 3.1 环境变量配置
- API Key 必须走环境变量，**禁止硬编码**在代码中。
- 在 `backend/` 目录下创建 `.env.example` 文件作为模板，同时创建 `.env` 文件（已配置不上传 Git）。
- 使用 `python-dotenv` 读取环境变量，需在 `requirements.txt` 中补充依赖。

### 3.2 函数签名保持兼容
```python
def llm_summary(text: str) -> str:
    """
    调用国产大模型 API 生成摘要。
    返回：摘要字符串（约 100-200 字）。
    异常时：返回降级文本（如原文前 80 字 + 提示）。
    """
```

### 3.3 异步与超时
- 由于 FastAPI 是异步框架，建议将 `llm_summary` 改为 `async def llm_summary(text: str) -> str`。
- 在 `POST /api/summary` 路由中，`mode == "api"` 分支改为 `await llm_summary(...)`。
- 设置 HTTP 超时时间为 **15 秒**，超过则触发降级。

### 3.4 提示词工程（Prompt Engineering）
请设计一个适合新闻摘要的 System Prompt / User Prompt，要求：
- 角色：专业新闻编辑
- 任务：对提供的新闻正文生成一段简洁、准确的中文摘要
- 约束：摘要长度控制在 100-150 字；保留关键人物、事件、数据；不添加原文没有的评论

示例 Prompt：
```
你是一位资深新闻编辑。请对以下新闻正文生成一段简洁准确的中文摘要。
要求：
1. 摘要长度 100-150 字；
2. 保留关键人物、事件、数据；
3. 不添加原文没有的观点或评论；
4. 仅输出摘要文本，不要有任何前缀或解释。

新闻正文：
{text}
```

### 3.5 错误降级机制
大模型调用失败时（网络超时、API 限额、鉴权失败），必须优雅降级：
1. 捕获所有异常（`Timeout`, `APIError`, `ConnectionError` 等）。
2. 降级返回：`text[:80] + "...（AI摘要服务暂不可用，已降级为原文节选）"`。
3. 后端打印 `logger.warning` 记录异常信息，方便排查。

### 3.6 日志与监控
- 在 `llm_summary` 内添加日志，记录：
  - 输入文本长度
  - 调用耗时（毫秒）
  - 生成摘要长度
  - 是否触发降级

## 4. 代码修改范围

### 4.1 `backend/requirements.txt`
新增依赖：
```text
openai>=1.0.0
python-dotenv>=1.0.0
```

### 4.2 `backend/.env.example`
```bash
# 国产大模型 API 配置
LLM_API_KEY=your_api_key_here
LLM_BASE_URL=https://api.deepseek.com
LLM_MODEL=deepseek-chat
```

### 4.3 `backend/main.py`
需要修改的位置：
1. **新增导入**：`os`, `openai`, `dotenv`, `asyncio`, `logging` 等。
2. **环境初始化**：加载 `.env`，初始化 LLM Client。
3. **替换 `llm_summary`**：实现真正的异步 API 调用。
4. **修改 `/api/summary` 路由**：`mode == "api"` 分支改为 `await llm_summary(...)`。

## 5. 输出格式

请按以下顺序输出：
1. **方案说明**：你选择的大模型方案及理由。
2. **依赖变更**：`requirements.txt` 新增内容。
3. **环境配置**：`.env.example` 内容。
4. **完整修改后的 `main.py` 相关片段**。
5. **验证步骤**：给出 2-3 条 curl 命令。

## 6. 约束

- 不要修改前端任何代码。
- 不要修改 `SummaryRequest` / `SummaryResponse` 的 Pydantic 模型字段。
- 不要修改 `textrank_summary`（本地摘要）的逻辑。
- 确保 `.env` 不上传 Git（检查 `.gitignore` 是否包含 `.env`）。
- 代码必须包含完整的异常处理，不能因 API 失败导致整个 FastAPI 服务崩溃。
```

---

## 4. 运行时 AI 摘要 Prompt

本节说明的是：系统运行期间，当用户选择“AI 摘要”模式时，后端 `backend/main.py` 中 `llm_summary()` 函数**真正发送给大模型**的 Prompt。

### 4.1 长度要求映射

```python
LENGTH_REQUIREMENTS = {
    "short": "50字以内",
    "medium": "100-150字",
    "long": "200-300字",
}
```

### 4.2 System Prompt

```text
你是一位资深新闻编辑。请对用户提供的新闻正文生成一段简洁准确的中文摘要。
```

### 4.3 User Prompt 模板

```text
请对以下新闻正文生成一段简洁准确的中文摘要。
要求：
1. 摘要长度 {length_desc}；
2. 保留关键人物、事件、数据；
3. 不添加原文没有的观点或评论；
4. 仅输出摘要文本，不要有任何前缀或解释。

新闻正文：
{text}
```

其中 `{length_desc}` 根据用户选择的摘要长度动态替换为 `50字以内`、`100-150字` 或 `200-300字`；`{text}` 替换为新闻正文。

### 4.4 调用参数

```python
{
    "model": "deepseek-chat",   # 由 LLM_MODEL 环境变量控制
    "messages": [
        {"role": "system", "content": system_prompt},
        {"role": "user", "content": user_prompt},
    ],
    "temperature": 0.5,
    "max_tokens": 500,
}
```

### 4.5 降级策略

当满足以下任一条件时，系统不会调用大模型，直接返回降级文本：

- 未配置 `LLM_API_KEY`。
- 大模型调用超过 15 秒。
- API 返回错误（如鉴权失败、余额不足、模型不可用）。
- 发生任何未捕获异常。

降级文本格式：

```text
{text[:80]}...（AI摘要服务暂不可用，已降级为原文节选）
```

即取原文前 80 个字符，加上提示语，确保前端始终能拿到非空摘要。

---

## 5. 附录

### 5.1 后端接口清单

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/` | 健康检查 |
| GET | `/api/news` | 新闻列表（支持 category、limit） |
| GET | `/api/news/{news_id}` | 新闻详情（含正文） |
| GET | `/api/categories` | 类别列表 |
| POST | `/api/summary` | 生成摘要（local/api，支持 length） |
| POST | `/api/summary/compare` | 双引擎摘要对比 |
| POST | `/api/rating` | 提交评分 |
| GET | `/api/stats` | 评分统计 |

### 5.2 关键文件清单

| 文件 | 说明 |
|------|------|
| `backend/main.py` | FastAPI 入口，包含路由、摘要算法、评分统计 |
| `backend/preprocess_thucnews.py` | THUCNews 预处理脚本 |
| `backend/requirements.txt` | Python 依赖 |
| `backend/.env.example` | 后端环境变量模板 |
| `backend/.env` | 后端环境变量（本地私密） |
| `backend/data/news_demo.json` | 新闻数据（运行时加载） |
| `backend/data/ratings.json` | 评分聚合数据（运行时更新） |
| `frontend/entry/src/main/ets/service/AppConfig.example.ets` | 前端 BASE_URL 模板 |
| `frontend/entry/src/main/ets/service/AppConfig.ets` | 前端 BASE_URL（本地私密） |
| `frontend/entry/src/main/ets/service/HttpService.ets` | 统一 HTTP 封装 |
| `frontend/entry/src/main/ets/pages/Index.ets` | 首页 |
| `frontend/entry/src/main/ets/pages/NewsDetail.ets` | 新闻详情页 |
| `frontend/entry/src/main/ets/pages/Stats.ets` | 统计页 |
| `frontend/entry/src/main/ets/pages/Settings.ets` | 设置页 |
| `frontend/entry/src/main/module.json5` | 模块配置（含网络权限） |

### 5.3 相关文档索引

| 文档 | 位置 | 内容 |
|------|------|------|
| README.md | 项目根目录 | 项目简介、快速启动、常见问题 |
| 项目开发文档.md | `docs/项目开发文档.md` | 系统架构、数据模型、接口说明、Q&A |
| 系统运行配置与AI提示词说明.md | 本文档 | 运行配置与 AI 提示词 |
| 23050422-王程伟--实践文档.docx | 课程提交目录 | 完整软件开发过程文档（含数据流图、测试用例、提示词原文） |

---

## 6. 版本说明

| 版本 | 日期 | 修改内容 |
|------|------|----------|
| v1.0 | 2026-07-13 | 初稿：整合项目运行配置与全部 AI 提示词 |
