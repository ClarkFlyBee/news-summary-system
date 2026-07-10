# 导入 FastAPI 框架，用于构建 Web 后端服务
from fastapi import FastAPI, HTTPException
# 导入 CORS 中间件，用于允许跨域请求（鸿蒙 APP 与后端域名不同）
from fastapi.middleware.cors import CORSMiddleware
# 导入 Pydantic 的 BaseModel，用于定义请求和响应的数据模型
from pydantic import BaseModel
# 导入类型提示工具，用于声明列表等复合类型
from typing import List
# 导入 json 模块，用于读取 JSON 格式的新闻数据文件
import json
# 导入 os 模块，用于检查文件是否存在
import os
# 导入 uvicorn，作为 ASGI 服务器运行 FastAPI 应用
import uvicorn
from contextlib import asynccontextmanager

# 导入 time 模块，用于计算摘要生成耗时
import time
# 导入 random 模块，用于后续评分系统中的随机初始化（演示功能）
import random
# 导入 jieba 中文分词库，用于关键词提取
import jieba
# 导入 jieba 关键词分析模块，用于 TextRank 关键词权重计算
import jieba.analyse
# 导入 re 模块，用于文本分句和清洗
import re
# 导入 Literal 类型，用于限定请求字段的取值范围
from typing import Literal

# 导入 Path，用于构建评分数据文件的跨平台路径
from pathlib import Path
# 导入日志、异步超时等工具
import logging
import asyncio
from typing import Optional
# 导入 OpenAI SDK（DeepSeek 兼容 OpenAI 接口）
from openai import AsyncOpenAI, APIError
# 导入 dotenv，用于从 .env 文件加载环境变量
from dotenv import load_dotenv

# 加载 .env 环境变量（必须在读取 os.getenv 之前）
load_dotenv()

# 配置日志
logging.basicConfig(level=logging.INFO, format="%(asctime)s - %(levelname)s - %(message)s")
logger = logging.getLogger(__name__)

# ------------------------------
# 大模型客户端初始化
# ------------------------------

LLM_API_KEY = os.getenv("LLM_API_KEY")
LLM_BASE_URL = os.getenv("LLM_BASE_URL", "https://api.deepseek.com")
LLM_MODEL = os.getenv("LLM_MODEL", "deepseek-chat")

# 初始化异步 OpenAI 客户端
llm_client: Optional[AsyncOpenAI] = None
if LLM_API_KEY:
    llm_client = AsyncOpenAI(api_key=LLM_API_KEY, base_url=LLM_BASE_URL)
else:
    logger.warning("未配置 LLM_API_KEY，AI 摘要模式将始终降级为原文节选")

# ------------------------------
# Pydantic 数据模型
# ------------------------------

# 单条新闻的完整数据模型，包含所有字段
class NewsItem(BaseModel):
    id: str           # 新闻唯一标识
    category: str     # 新闻类别，如体育、科技等
    title: str        # 新闻标题
    content: str      # 新闻正文内容


# 新闻列表中的简要信息模型，用于减少网络传输，不包含正文 content
class NewsBrief(BaseModel):
    id: str           # 新闻唯一标识
    category: str     # 新闻类别
    title: str        # 新闻标题


# 新闻列表响应模型，返回总数和简要新闻列表
class NewsListResponse(BaseModel):
    total: int                # 符合条件的新闻总数
    news: List[NewsBrief]     # 简要新闻列表，不含正文内容

# 摘要请求模型：前端传入需要摘要的文本和摘要模式
class SummaryRequest(BaseModel):
    text: str                      # 待摘要的原始文本
    mode: Literal["local", "api"]  # 摘要模式：local 本地 TextRank，api 云端 AI
    length: Literal["short", "medium", "long"] = "medium"  # 摘要长度：short 50字内 / medium 100-150字 / long 200-300字

# 摘要响应模型：返回生成的摘要、实际使用模式和耗时
class SummaryResponse(BaseModel):
    summary: str   # 生成的摘要内容
    mode: str      # 实际使用的摘要模式
    time_ms: int   # 摘要生成耗时，单位毫秒

# 双引擎摘要对比响应模型
class CompareSummaryResponse(BaseModel):
    local: str          # 本地 TextRank 摘要
    api: str            # AI 摘要
    local_time_ms: int  # 本地摘要耗时
    api_time_ms: int    # AI 摘要耗时

# 评分请求模型：用户为某条新闻的摘要效果打分
class RatingRequest(BaseModel):
    news_id: str                  # 被评分的新闻 ID
    category: str                 # 新闻类别
    mode: Literal["local", "api"] # 摘要模式
    completeness: float           # 完整性评分，1-5
    conciseness: float            # 简洁性评分，1-5

# 评分响应模型：返回是否成功及更新后的平均分
class RatingResponse(BaseModel):
    success: bool  # 评分是否成功
    new_avg: dict  # 更新后的平均分与评分次数

# ------------------------------
# 全局数据存储
# ------------------------------

# 用于存储加载后的新闻数据，在应用启动时初始化
news_data: List[NewsItem] = []

# 评分数据库字典，按类别和模式存储平均分与评分次数
# 结构：{category: {mode: {completeness, conciseness, count}}}
ratings_db = {}

# 评分数据文件路径，位于 backend/data/ratings.json
RATINGS_FILE = Path(__file__).parent / "data" / "ratings.json"

# ------------------------------
# 数据加载函数
# ------------------------------

def load_news_data() -> None:
    """
    加载新闻数据到全局变量 news_data。
    优先读取 data/news_demo.json；若文件不存在，则生成 5 条 Mock 数据作为兜底。
    """
    global news_data  # 声明使用全局变量

    # 新闻数据文件路径，相对于 main.py 所在目录
    data_file = "data/news_demo.json"

    # 检查新闻数据文件是否存在
    if os.path.exists(data_file):
        # 文件存在，打开并读取 JSON 数据
        with open(data_file, "r", encoding="utf-8") as f:
            raw_data = json.load(f)
        # 将原始字典列表转换为 Pydantic 模型列表
        news_data = [NewsItem(**item) for item in raw_data]
        print(f"✅ 加载新闻数据: {len(news_data)} 篇")
    else:
        # 文件不存在，生成 5 条 Mock 数据，确保前端有数据可用
        mock_news = [
            NewsItem(
                id="mock_001",
                category="体育",
                title="中国代表团在巴黎奥运会再创佳绩",
                content="在刚刚结束的巴黎奥运会上，中国体育代表团表现出色，多个项目实现历史性突破。游泳、田径、乒乓球等传统优势项目继续领跑，年轻运动员更是展现出惊人的竞争力。本届奥运会不仅提升了国家形象，也激励了更多青少年投身体育运动，推动全民健身事业蓬勃发展。",
            ),
            NewsItem(
                id="mock_002",
                category="科技",
                title="人工智能技术加速赋能千行百业",
                content="近年来，人工智能技术发展迅速，已广泛应用于医疗诊断、智能制造、自动驾驶等领域。专家指出，人工智能正在成为新一轮科技革命和产业变革的重要驱动力量。与此同时，数据安全、算法公平等问题也引发社会关注，行业呼唤更完善的监管框架和伦理准则。",
            ),
            NewsItem(
                id="mock_003",
                category="财经",
                title="国内消费市场持续回暖",
                content="最新统计数据显示，国内消费市场呈现稳步回升态势。线上零售、文旅消费、新能源汽车等领域表现亮眼，成为拉动经济增长的重要引擎。分析师认为，随着居民收入预期改善和促消费政策持续发力，下半年消费市场有望继续保持增长势头，为经济复苏提供有力支撑。",
            ),
            NewsItem(
                id="mock_004",
                category="教育",
                title="教育部发布新时代基础教育改革方案",
                content="教育部近日印发新时代基础教育改革实施方案，明确提出减轻学生过重课业负担、提升课堂教学质量、促进教育公平等重点任务。方案强调要深化教育评价改革，注重学生综合素质培养，推动优质教育资源均衡配置，努力让每个孩子都能享有公平而有质量的教育。",
            ),
            NewsItem(
                id="mock_005",
                category="娱乐",
                title="国产科幻电影掀起观影热潮",
                content="近期上映的国产科幻电影凭借精良的特效制作和扣人心弦的剧情，收获了观众和影评人的一致好评。影片不仅展现了我国电影工业的长足进步，也传递了人与自然和谐共生的价值理念。业内人士预测，此类高质量类型片有望带动整个电影市场复苏，激发创作活力。",
            ),
        ]
        # 将 Mock 数据保存到全局变量
        news_data = mock_news
        print(f"⚠️ 使用 Mock 数据: {len(news_data)} 篇")

# ------------------------------
# 评分初始化函数
# ------------------------------

def init_ratings(categories: list):
    """
    初始化评分数据库。
    若 ratings.json 已存在则直接加载；否则为每个类别生成随机初始评分并保存。
    参数：
        categories: 新闻类别列表
    返回：
        评分数据库字典
    """
    # 如果评分文件已存在，直接读取
    if RATINGS_FILE.exists():
        with open(RATINGS_FILE, "r", encoding="utf-8") as f:
            ratings = json.load(f)
        print(f"✅ 加载评分数据: {RATINGS_FILE}")
        return ratings

    # 文件不存在，为每个类别生成随机初始评分
    ratings = {}
    for category in categories:
        ratings[category] = {
            "local": {
                "completeness": round(random.uniform(3.5, 4.5), 2),  # 本地摘要完整性初始分
                "conciseness": round(random.uniform(3.5, 4.5), 2),   # 本地摘要简洁性初始分
                "count": random.randint(10, 50),                      # 初始评分次数
            },
            "api": {
                "completeness": round(random.uniform(3.5, 4.5), 2),  # AI 摘要完整性初始分
                "conciseness": round(random.uniform(3.5, 4.5), 2),   # AI 摘要简洁性初始分
                "count": random.randint(10, 50),                      # 初始评分次数
            },
        }

    # 确保 data 目录存在
    RATINGS_FILE.parent.mkdir(parents=True, exist_ok=True)

    # 保存到 JSON 文件
    with open(RATINGS_FILE, "w", encoding="utf-8") as f:
        json.dump(ratings, f, ensure_ascii=False, indent=2)

    print(f"⚠️ 初始化评分数据: {RATINGS_FILE}")
    return ratings

# ------------------------------
# EWMA 评分更新函数
# ------------------------------

def update_rating(category: str, mode: str, completeness: float, conciseness: float):
    """
    使用 EWMA（指数加权移动平均）更新某类别某模式的评分。
    公式：new = 0.8 * old + 0.2 * user
    更新后自动保存到 ratings.json。
    参数：
        category: 新闻类别
        mode: "local" 或 "api"
        completeness: 用户给出的完整性评分
        conciseness: 用户给出的简洁性评分
    返回：
        更新后的 {completeness, conciseness, count}
    """
    global ratings_db

    # 确保类别和模式记录存在
    category_record = ratings_db.setdefault(category, {})
    mode_record = category_record.setdefault(mode, {
        "completeness": 4.0,
        "conciseness": 4.0,
        "count": 0,
    })

    # EWMA 更新完整性和简洁性评分
    mode_record["completeness"] = round(
        0.8 * mode_record["completeness"] + 0.2 * completeness, 2
    )
    mode_record["conciseness"] = round(
        0.8 * mode_record["conciseness"] + 0.2 * conciseness, 2
    )
    # 评分次数加 1
    mode_record["count"] += 1

    # 确保 data 目录存在
    RATINGS_FILE.parent.mkdir(parents=True, exist_ok=True)

    # 保存更新后的评分数据到文件
    with open(RATINGS_FILE, "w", encoding="utf-8") as f:
        json.dump(ratings_db, f, ensure_ascii=False, indent=2)

    return {
        "completeness": mode_record["completeness"],
        "conciseness": mode_record["conciseness"],
        "total_score": round((mode_record["completeness"] + mode_record["conciseness"]) / 2, 2),
        "count": mode_record["count"],
    }


# ------------------------------
# TextRank 本地摘要函数
# ------------------------------

def textrank_summary(text: str, num_sentences: int = 3) -> str:
    """
    基于 TextRank 思想实现的中文文本摘要。
    通过关键词权重、标题关键词加分、长度惩罚等策略对句子打分，
    选取分数最高的 num_sentences 句，并按原文顺序拼接。
    参数：
        text: 待摘要原始文本
        num_sentences: 返回摘要句子数，默认 3
    返回：
        生成的摘要字符串
    """
    # 1. 分句：按中文句末标点或换行符切分
    sentence_pattern = re.compile(r"[。！？\n]+")
    raw_sentences = sentence_pattern.split(text)

    # 过滤掉长度小于 10 的句子，去除首尾空白
    sentences = [s.strip() for s in raw_sentences if len(s.strip()) >= 10]

    # 如果有效句子不足，直接返回原文前 80 字
    if len(sentences) == 0:
        return text[:80] + "..."

    # 2. 提取全文关键词及其权重
    keywords = jieba.analyse.extract_tags(text, topK=20, withWeight=True)

    # 3. 从文本前 50 字中提取高频词，作为标题/导语关键词用于加分
    head_text = text[:50]
    head_words = set(jieba.cut(head_text))
    # 过滤掉无意义词（单字、纯数字、标点），保留长度 >= 2 的词
    head_words = {w for w in head_words if len(w) >= 2 and not re.match(r"^\d+$", w)}

    # 4. 计算每个句子的得分
    sentence_scores = []
    for sentence in sentences:
        score = 0.0

        # 句子包含的关键词权重累加
        for word, weight in keywords:
            if word in sentence:
                score += weight

        # 标题/导语关键词加分：句子包含这些词额外 +0.5
        for hw in head_words:
            if hw in sentence:
                score += 0.5

        # 长度惩罚：句子太短（<20 字）可能信息量不足，权重减半
        if len(sentence) < 20:
            score *= 0.5

        sentence_scores.append((sentence, score))

    # 5. 按得分降序排序，取前 num_sentences 句
    top_sentences = sorted(sentence_scores, key=lambda x: x[1], reverse=True)[:num_sentences]

    # 6. 按原文顺序拼接这些句子
    top_sentences = sorted(top_sentences, key=lambda x: sentences.index(x[0]))

    # 每句末尾加句号，组合成摘要
    summary = "。".join([s[0] for s in top_sentences]) + "。"
    return summary


# ------------------------------
# AI 摘要函数（DeepSeek / 兼容 OpenAI SDK）
# ------------------------------

# 摘要长度对应的 Prompt 字数要求
LENGTH_REQUIREMENTS = {
    "short": "50字以内",
    "medium": "100-150字",
    "long": "200-300字",
}

async def llm_summary(text: str, length: str = "medium") -> str:
    """
    调用国产大模型 API 生成摘要。
    使用 DeepSeek（兼容 OpenAI SDK），超时 15 秒。
    异常或超时时降级返回原文前 80 字 + 提示文本。

    参数：
        text: 待摘要原始文本
        length: 摘要长度要求，short/medium/long
    返回：
        摘要字符串；失败时返回降级文本
    """
    start_time = time.time()
    input_len = len(text)
    fallback = text[:80] + "...（AI摘要服务暂不可用，已降级为原文节选）"
    log_prefix = f"[llm_summary] input_len={input_len} length={length}"

    # 未配置客户端或 API Key，直接降级
    if not llm_client or not LLM_API_KEY:
        logger.warning(f"{log_prefix} reason=LLM未配置，降级")
        return fallback

    length_desc = LENGTH_REQUIREMENTS.get(length, "100-150字")

    system_prompt = "你是一位资深新闻编辑。请对用户提供的新闻正文生成一段简洁准确的中文摘要。"
    user_prompt = f"""请对以下新闻正文生成一段简洁准确的中文摘要。
要求：
1. 摘要长度 {length_desc}；
2. 保留关键人物、事件、数据；
3. 不添加原文没有的观点或评论；
4. 仅输出摘要文本，不要有任何前缀或解释。

新闻正文：
{text}
"""

    try:
        response = await asyncio.wait_for(
            llm_client.chat.completions.create(
                model=LLM_MODEL,
                messages=[
                    {"role": "system", "content": system_prompt},
                    {"role": "user", "content": user_prompt},
                ],
                temperature=0.5,
                max_tokens=500,
            ),
            timeout=15.0,
        )

        summary = response.choices[0].message.content.strip()
        elapsed_ms = int((time.time() - start_time) * 1000)
        logger.info(
            f"{log_prefix} elapsed_ms={elapsed_ms} output_len={len(summary)} fallback=false"
        )
        return summary

    except asyncio.TimeoutError:
        elapsed_ms = int((time.time() - start_time) * 1000)
        logger.warning(f"{log_prefix} elapsed_ms={elapsed_ms} reason=超时15s，降级")
        return fallback
    except APIError as e:
        elapsed_ms = int((time.time() - start_time) * 1000)
        logger.warning(f"{log_prefix} elapsed_ms={elapsed_ms} reason=APIError: {e}，降级")
        return fallback
    except Exception as e:
        elapsed_ms = int((time.time() - start_time) * 1000)
        logger.warning(
            f"{log_prefix} elapsed_ms={elapsed_ms} reason={type(e).__name__}: {e}，降级"
        )
        return fallback
# ------------------------------
# FastAPI 应用实例
# ------------------------------

@asynccontextmanager
async def lifespan(app: FastAPI):
    # 启动时执行：加载新闻数据
    load_news_data()

    # 启动时执行：初始化评分数据库
    global ratings_db
    categories = list({item.category for item in news_data})
    ratings_db = init_ratings(categories)

    yield
    # 关闭时执行（目前不需要）
    pass

# 创建 FastAPI 应用实例，设置项目标题为“新闻摘要系统”
app = FastAPI(title="新闻摘要系统", lifespan=lifespan)

# 配置 CORS 中间件，允许所有来源、所有请求方法和所有请求头
# 这样鸿蒙 ArkTS 前端才能通过 HTTP 请求访问本后端
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],      # 允许任意来源访问
    allow_methods=["*"],      # 允许 GET、POST 等所有 HTTP 方法
    allow_headers=["*"],      # 允许所有自定义请求头
)


# ------------------------------
# 基础路由
# ------------------------------

# 定义根路由 GET /，用于健康检查，确认服务已启动
@app.get("/")
def read_root():
    # 返回 JSON 数据，表示后端运行正常
    return {"message": "新闻摘要系统运行中", "status": "ok"}

# ------------------------------
# 摘要生成接口
# ------------------------------

# POST /api/summary：根据模式生成文本摘要
@app.post("/api/summary", response_model=SummaryResponse)
async def generate_summary(request: SummaryRequest):
    """
    接收前端传来的文本、摘要模式和摘要长度，返回生成的摘要。
    - mode="local"：使用本地 TextRank 算法
    - mode="api"：使用 AI 摘要（DeepSeek / 兼容 OpenAI SDK）
    - length="short/medium/long"：控制摘要长度
    """
    # 记录开始时间
    start_time = time.time()

    # 本地摘要长度映射：short=1句 / medium=3句 / long=5句
    num_sentences_map = {"short": 1, "medium": 3, "long": 5}

    # 根据模式调用不同摘要函数
    if request.mode == "local":
        num_sentences = num_sentences_map.get(request.length, 3)
        summary_text = textrank_summary(request.text, num_sentences=num_sentences)
    else:
        summary_text = await llm_summary(request.text, request.length)

    # 计算耗时并转换为毫秒
    elapsed_ms = int((time.time() - start_time) * 1000)

    # 返回摘要结果
    return SummaryResponse(
        summary=summary_text,
        mode=request.mode,
        time_ms=elapsed_ms
    )

# ------------------------------
# 双引擎摘要对比接口
# ------------------------------

# POST /api/summary/compare：同时生成本地和 AI 摘要，返回对比结果
@app.post("/api/summary/compare", response_model=CompareSummaryResponse)
async def compare_summary(request: SummaryRequest):
    """
    同时调用本地 TextRank 和 DeepSeek AI 生成摘要，用于对比展示。
    使用 request.length 控制 AI 摘要长度，本地摘要按 length 映射句子数。
    """
    # 本地摘要长度映射
    num_sentences_map = {"short": 1, "medium": 3, "long": 5}
    num_sentences = num_sentences_map.get(request.length, 3)

    # 并行生成本地摘要
    start_local = time.time()
    local_summary = textrank_summary(request.text, num_sentences=num_sentences)
    local_time_ms = int((time.time() - start_local) * 1000)

    # 并行生成 AI 摘要
    start_api = time.time()
    api_summary = await llm_summary(request.text, request.length)
    api_time_ms = int((time.time() - start_api) * 1000)

    return CompareSummaryResponse(
        local=local_summary,
        api=api_summary,
        local_time_ms=local_time_ms,
        api_time_ms=api_time_ms,
    )

# ------------------------------
# 新闻相关 API 路由
# ------------------------------


# 获取新闻列表接口，支持按类别筛选和限制返回数量
@app.get("/api/news", response_model=NewsListResponse)
def get_news_list(category: str = "", limit: int = 20):
    """
    查询新闻列表。
    - category: 可选，按类别筛选新闻
    - limit: 可选，限制返回的最大条数，默认 20
    """
    # 根据类别参数筛选新闻，若未传类别则返回全部
    filtered_news = [
        item for item in news_data
        if not category or item.category == category
    ]

    # 只取前 limit 条，避免一次性返回过多数据
    limited_news = filtered_news[:limit]

    # 将完整新闻对象转换为简要对象，去掉 content 字段，减少传输体积
    brief_list = [
        NewsBrief(id=item.id, category=item.category, title=item.title)
        for item in limited_news
    ]

    # 返回总数和简要新闻列表
    return NewsListResponse(total=len(filtered_news), news=brief_list)


# 根据新闻 ID 获取单条新闻详情
@app.get("/api/news/{news_id}", response_model=NewsItem)
def get_news_detail(news_id: str):
    """
    根据新闻 ID 查询单条新闻的完整信息，包括正文 content。
    若找不到对应新闻，返回 404 错误。
    """
    # 在全局新闻数据中查找匹配 ID 的新闻
    for item in news_data:
        if item.id == news_id:
            # 找到后返回完整新闻对象
            return item

    # 未找到对应新闻，抛出 404 异常
    raise HTTPException(status_code=404, detail="新闻不存在")


# 获取所有新闻类别列表
@app.get("/api/categories")
def get_categories():
    """
    从所有新闻数据中提取类别字段，去重后返回类别列表。
    """
    # 使用集合去重，再转换为列表
    categories = list({item.category for item in news_data})
    # 返回类别列表，便于前端做筛选菜单
    return {"categories": categories}

# ------------------------------
# 评分提交接口
# ------------------------------

# POST /api/rating：接收用户评分并更新 EWMA 平均分
@app.post("/api/rating", response_model=RatingResponse)
def submit_rating(request: RatingRequest):
    """
    接收用户对某条新闻摘要的评分，使用 EWMA 更新平均分。
    """
    new_avg = update_rating(
        request.category,
        request.mode,
        request.completeness,
        request.conciseness,
    )
    return RatingResponse(success=True, new_avg=new_avg)

# ------------------------------
# 评分统计接口
# ------------------------------

# GET /api/stats：返回各类别 local/api 的平均分和评分次数
@app.get("/api/stats")
def get_stats():
    """
    从 ratings_db 动态计算并返回各类别的评分统计。
    local_score / ai_score 为完整性与简洁性的平均分。
    """
    categories = []

    for category, modes in ratings_db.items():
        local = modes.get("local", {})
        api = modes.get("api", {})

        # 本地摘要平均分 = (完整性 + 简洁性) / 2
        local_score = round(
            (local.get("completeness", 0) + local.get("conciseness", 0)) / 2, 2
        )
        # AI 摘要平均分 = (完整性 + 简洁性) / 2
        ai_score = round(
            (api.get("completeness", 0) + api.get("conciseness", 0)) / 2, 2
        )

        categories.append({
            "name": category,
            "local_score": local_score,
            "ai_score": ai_score,
            "local_count": local.get("count", 0),
            "ai_count": api.get("count", 0),
        })

    return {"categories": categories}

# ------------------------------
# 主入口
# ------------------------------

# 当直接运行本文件时，使用 uvicorn 启动服务
# host="0.0.0.0" 表示监听所有网络接口，保证同 WiFi 下的手机可以访问
if __name__ == "__main__":
    uvicorn.run(app, host="0.0.0.0", port=8000)