// 新闻摘要系统前后端交互的数据模型定义

// 新闻列表项 / 详情项
export interface NewsItem {
  id: string;
  title: string;
  category: string;
  content?: string; // 列表接口可能不返回正文
}

// 摘要生成请求
export interface SummaryRequest {
  text: string;
  mode: 'local' | 'api';
  length?: 'short' | 'medium' | 'long'; // 摘要长度：short 简短 / medium 标准 / long 详细
}

// 摘要生成响应
export interface SummaryResponse {
  summary: string;
  mode: 'local' | 'api';
  time_ms: number;
}

// 双引擎摘要对比响应（新增）
export interface CompareSummaryResponse {
  local: string;
  api: string;
  local_time_ms: number;
  api_time_ms: number;
}

// 评分提交请求
export interface RatingRequest {
  news_id: string;
  category: string;
  mode: 'local' | 'api';
  completeness: number;
  conciseness: number;
}

// 新平均分
export interface AvgScore {
  completeness: number;
  conciseness: number;
  count: number;
}

// 新闻列表接口响应
export interface NewsListResponse {
  total: number;
  news: NewsItem[];
}

// 评分提交响应
export interface RatingResponse {
  success: boolean;
  new_avg: AvgScore;
}

// 某类别的评分统计
export interface CategoryStats {
  name: string;
  local_score: number;
  ai_score: number;
  local_count: number;
  ai_count: number;
}

// 统计接口响应
export interface StatsData {
  categories: CategoryStats[];
}

// 类别列表接口响应
export interface CategoriesResponse {
  categories: string[];
}