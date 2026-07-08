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


# ------------------------------
# 全局数据存储
# ------------------------------

# 用于存储加载后的新闻数据，在应用启动时初始化
news_data: List[NewsItem] = []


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
# FastAPI 应用实例
# ------------------------------

@asynccontextmanager
async def lifespan(app: FastAPI):
    # 启动时执行：加载新闻数据
    load_news_data()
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
# 主入口
# ------------------------------

# 当直接运行本文件时，使用 uvicorn 启动服务
# host="0.0.0.0" 表示监听所有网络接口，保证同 WiFi 下的手机可以访问
if __name__ == "__main__":
    uvicorn.run(app, host="0.0.0.0", port=8000)