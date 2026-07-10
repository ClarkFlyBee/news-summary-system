// 统一封装后端 HTTP 接口调用

import http from '@ohos.net.http';
import {
  NewsItem,
  NewsListResponse,
  SummaryResponse,
  CompareSummaryResponse,
  RatingRequest,
  RatingResponse,
  StatsData,
  CategoriesResponse,
  SummaryRequest
} from '../model/NewsModel';
// 后端地址占位符，联调时，到 AppConfig.ets 中替换为实际 IP
import {BASE_URL} from './AppConfig'

// 封装 GET 请求
async function httpGet<T>(url: string): Promise<T> {
  const httpRequest = http.createHttp();
  try {
    const response = await httpRequest.request(url, {
      method: http.RequestMethod.GET,
      header: {
        'Content-Type': 'application/json'
      },
      connectTimeout: 10000,
      readTimeout: 10000
    });

    httpRequest.destroy();

    if (response.responseCode === 200) {
      return JSON.parse(response.result.toString()) as T;
    } else {
      throw new Error(`HTTP ${response.responseCode}: ${response.result}`);
    }
  } catch (error) {
    httpRequest.destroy();
    // 统一包装为 Error 实例，避免报错
    throw new Error(error instanceof Error ? error.message : String(error));
  }
}

// 封装 POST 请求
async function httpPost<T>(url: string, body: object): Promise<T> {
  const httpRequest = http.createHttp();
  try {
    const response = await httpRequest.request(url, {
      method: http.RequestMethod.POST,
      header: {
        'Content-Type': 'application/json'
      },
      extraData: JSON.stringify(body),
      connectTimeout: 10000,
      readTimeout: 10000
    });

    httpRequest.destroy();

    if (response.responseCode === 200) {
      return JSON.parse(response.result.toString()) as T;
    } else {
      throw new Error(`HTTP ${response.responseCode}: ${response.result}`);
    }
  } catch(error){
    httpRequest.destroy();
    throw new Error(error instanceof Error ? error.message : String(error));
  }
}

// 获取新闻列表
export async function getNewsList(category?: string, limit?: number): Promise<NewsItem[]> {
  let url = `${BASE_URL}/api/news`;
  const params: string[] = [];

  if (category) {
    params.push(`category=${encodeURIComponent(category)}`);
  }
  if (limit !== undefined) {
    params.push(`limit=${limit}`);
  }
  if (params.length > 0) {
    url += `?${params.join('&')}`;
  }

  // ArkTS 不允许直接再类型参数位置写对象字面量类型，必须先用一个具名 interface 声明
  const data = await httpGet<NewsListResponse>(url);
  return data.news;
}

// 获取新闻详情
export async function getNewsDetail(id: string): Promise<NewsItem> {
  const url = `${BASE_URL}/api/news/${encodeURIComponent(id)}`;
  return await httpGet<NewsItem>(url);
}

// 获取类别列表
export async function getCategories(): Promise<string[]> {
  const url = `${BASE_URL}/api/categories`;
  const data = await httpGet<CategoriesResponse>(url);
  return data.categories;
}

// 生成摘要
export async function generateSummary(
  text: string,
  mode: 'local' | 'api',
  length: 'short' | 'medium' | 'long' = 'medium'
): Promise<SummaryResponse> {
  const url = `${BASE_URL}/api/summary`;
  const request: SummaryRequest = {text, mode, length};
  return await httpPost<SummaryResponse>(url, request);
}

// 双引擎摘要对比
export async function compareSummary(
  text: string,
  length: 'short' | 'medium' | 'long' = 'medium'
): Promise<CompareSummaryResponse> {
  const url = `${BASE_URL}/api/summary/compare`;
  // mode 字段后端在 compare 接口中忽略，这里只是为了复用 SummaryRequest 类型
  const request: SummaryRequest = { text, mode: 'local', length };
  return await httpPost<CompareSummaryResponse>(url, request);
}
// 提交评分
export async function submitRating(req: RatingRequest): Promise<RatingResponse> {
  const url = `${BASE_URL}/api/rating`;
  return await httpPost<RatingResponse>(url, req);
}

// 获取评分统计
export async function getStats(): Promise<StatsData> {
  const url = `${BASE_URL}/api/stats`;
  return await httpGet<StatsData>(url);
}