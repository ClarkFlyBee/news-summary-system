# 导入 os 模块，用于文件路径操作和目录遍历
import os
# 导入 json 模块，用于将处理结果输出为 JSON 文件
import json
# 导入 re 模块，用于正文开头来源标记的正则清洗
import re
# 导入 sys 模块，用于读取命令行参数
import sys


# ------------------------------
# 常量定义
# ------------------------------

# 需要保留的新闻类别列表（与项目前端分类保持一致）
TARGET_CATEGORIES = ["体育", "科技", "财经", "教育", "娱乐", "社会", "时政"]

# 每个类别最多处理的文件数量
SAMPLES_PER_CAT = 50

# THUCNews 解压后的根目录路径
# 可以从命令行参数传入，例如：python backend/preprocess_thucnews.py D:\THUCNews
# 否则使用下方默认路径（使用前请修改为自己的实际路径）
INPUT_DIR = sys.argv[1] if len(sys.argv) > 1 else r"D:\THUCNews"

# 输出目录，预处理后的 JSON 文件将保存到这里
# 由于脚本从项目根目录执行 python backend/preprocess_thucnews.py，因此使用相对项目根目录的路径
OUTPUT_DIR = "backend\data"


# ------------------------------
# 数据提取函数
# ------------------------------

def extract_news_from_file(filepath: str, category: str):
    """
    从单个 .txt 文件中提取新闻标题和正文。
    参数：
        filepath: 文件完整路径
        category: 文件所属类别名称
    返回：
        提取成功返回包含 id、category、title、content 的字典；失败返回 None
    """
    try:
        # 使用 UTF-8 编码打开文件，读取全部内容
        with open(filepath, "r", encoding="utf-8") as f:
            lines = f.readlines()
    except Exception:
        # 文件无法以 UTF-8 打开则直接丢弃
        return None

    # 收集所有非空行，用于定位标题
    non_empty_lines = [line.strip() for line in lines if line.strip()]

    # 如果文件中没有任何非空内容，则丢弃
    if not non_empty_lines:
        return None

    # 第一行非空内容作为标题
    title = non_empty_lines[0]

    # 找到标题在原文件中的位置，其后的所有内容作为正文
    title_found = False
    content_lines = []
    for line in lines:
        if title_found:
            content_lines.append(line)
        elif line.strip() == title:
            title_found = True

    content = "".join(content_lines)

    # 生成新闻 ID，格式为：类别_文件名（不含扩展名）
    filename_no_ext = os.path.splitext(os.path.basename(filepath))[0]
    news_id = f"{category}_{filename_no_ext}"

    return {
        "id": news_id,
        "category": category,
        "title": title,
        "content": content,
    }


# ------------------------------
# 文本清洗函数
# ------------------------------

def clean_text(title: str, content: str):
    """
    清洗标题和正文内容。
    清洗规则：
        - 标题去除首尾空白
        - 正文去除首尾空白行
        - 删除正文第一段开头的常见来源标记（全角/半角括号、方括号等）
        - 合并连续空行
    参数：
        title: 原始标题
        content: 原始正文
    返回：
        清洗后的 title, content
    """
    # 标题去除首尾空白
    title = title.strip()

    # 将正文按行拆分
    lines = content.splitlines()

    # 去除正文开头的空行
    while lines and lines[0].strip() == "":
        lines.pop(0)

    # 去除正文末尾的空行
    while lines and lines[-1].strip() == "":
        lines.pop()

    # 如果正文有内容，处理第一段，删除开头的来源标记
    if lines:
        first_para = lines[0]

        # 去除开头全角或半角圆括号包裹且包含"讯"的来源标记，如（新华社讯）、(新华社讯)
        first_para = re.sub(r"^[（(].*?讯.*?[）)]\s*", "", first_para)

        # 去除开头全角或半角方括号包裹的来源标记，如【央视网】、[央视网]
        first_para = re.sub(r"^[【\[].*?[】\]]\s*", "", first_para)

        # 去除开头单独的"讯"字，如"讯 本报记者..."
        first_para = re.sub(r"^讯\s*", "", first_para)

        lines[0] = first_para

    # 合并连续空行：多个连续空行合并为一个空行
    cleaned_lines = []
    for line in lines:
        if line.strip() == "":
            # 只有当上一个保留行不是空行时，才保留这个空行
            if not cleaned_lines or cleaned_lines[-1].strip() != "":
                cleaned_lines.append(line)
        else:
            cleaned_lines.append(line)

    # 重新用换行符组合正文
    content = "\n".join(cleaned_lines)

    return title, content


# ------------------------------
# 过滤函数
# ------------------------------

def filter_news(title: str, content: str):
    """
    判断一条新闻是否符合保留条件。
    参数：
        title: 清洗后的标题
        content: 清洗后的正文
    返回：
        符合条件返回 True，否则返回 False
    """
    # 标题为空则丢弃
    if not title or title.strip() == "":
        return False

    # 正文长度小于 100 字则丢弃
    if len(content) < 100:
        return False

    return True


# ------------------------------
# 主函数
# ------------------------------

def main():
    """
    主函数：遍历目标类别文件夹，采样、提取、清洗、过滤并保存为 JSON。
    """
    # 用于收集所有有效新闻样本的列表
    all_news = []

    # 遍历每个目标类别
    for category in TARGET_CATEGORIES:
        # 构造当前类别的文件夹路径
        cat_dir = os.path.join(INPUT_DIR, category)

        # 如果类别目录不存在，打印警告并跳过
        if not os.path.isdir(cat_dir):
            print(f"⚠️ 类别目录不存在，已跳过: {cat_dir}")
            continue

        # 获取该目录下所有 .txt 文件
        txt_files = [f for f in os.listdir(cat_dir) if f.endswith(".txt")]

        # 按文件名中的数字排序，保证采样顺序稳定
        txt_files.sort(key=lambda x: int(os.path.splitext(x)[0]))

        # 取前 SAMPLES_PER_CAT 个文件
        selected_files = txt_files[:SAMPLES_PER_CAT]

        valid_count = 0  # 当前类别有效样本计数

        # 逐个处理选中的文件
        for filename in selected_files:
            filepath = os.path.join(cat_dir, filename)

            # 从文件中提取原始新闻数据
            raw_news = extract_news_from_file(filepath, category)
            if raw_news is None:
                continue

            # 清洗标题和正文
            title, content = clean_text(raw_news["title"], raw_news["content"])

            # 根据规则判断是否保留
            if not filter_news(title, content):
                continue

            # 构造最终输出样本，包含长度字段
            news_item = {
                "id": raw_news["id"],
                "category": category,
                "title": title,
                "content": content,
                "title_len": len(title),
                "content_len": len(content),
            }

            # 加入总列表
            all_news.append(news_item)
            valid_count += 1

        # 打印当前类别的处理统计
        print(f"处理类别: {category}, 原始文件: {len(selected_files)}, 有效样本: {valid_count}")

    # 确保输出目录存在，不存在则自动创建
    os.makedirs(OUTPUT_DIR, exist_ok=True)

    # 构造输出文件路径
    output_path = os.path.join(OUTPUT_DIR, "news_demo.json")

    # 将结果写入 JSON 文件：UTF-8 编码、无 ASCII 转义、缩进 2 个空格
    with open(output_path, "w", encoding="utf-8") as f:
        json.dump(all_news, f, ensure_ascii=False, indent=2)

    # 打印最终统计信息
    print(f"总计有效样本: {len(all_news)}")
    print(f"数据已保存到: {output_path}")


# 脚本入口：当直接运行本文件时执行主函数
if __name__ == "__main__":
    main()