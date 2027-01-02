#!/usr/bin/env python3
"""重新裁剪游戏内嵌的 Noto Sans SC 子集字体。

用法（在项目根目录）：
    python tools/subset_font.py

行为：
- 扫描项目中的 .gd / .tscn / .tres / .json / .csv / .html 文本，收集全部字符；
- 额外保留可打印 ASCII 与常用中文标点/符号；
- 从 tools/font_source/NotoSansSC-Regular.otf 生成
  assets/fonts/NotoSansSC-Subset.otf，并写出字符清单 tools/font_charset.txt。
- 同时把新子集字体以 base64 内嵌到 export/web_shell.html 的加载页 CSS 标记之间，
  确保 Web 启动加载页（引擎启动前）也有中文字体可用。

新增界面文字后请重新运行本脚本，并提交更新后的子集字体。
"""
from __future__ import annotations

import sys
import base64
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE_FONT = ROOT / "tools" / "font_source" / "NotoSansSC-Regular.otf"
OUTPUT_FONT = ROOT / "assets" / "fonts" / "NotoSansSC-Subset.otf"
CHARSET_FILE = ROOT / "tools" / "font_charset.txt"
HTML_SHELL = ROOT / "export" / "web_shell.html"
LOADING_ART = ROOT / "assets" / "ui" / "loading_art.png"
SCAN_SUFFIXES = {".gd", ".tscn", ".tres", ".json", ".csv", ".html"}
SKIP_DIRS = {".git", ".godot", "build", "tools"}

# 始终保留：可打印 ASCII + 常用中文标点/符号（防止简单文案或输入缺字）
BASE_CHARS = "".join(chr(c) for c in range(0x20, 0x7F)) + (
    "·×–—…“”‘’「」『』《》〈〉、。，：；！？（）【】〔〕￥℃"
)


def collect_chars() -> str:
    chars = set(BASE_CHARS)
    for path in sorted(ROOT.rglob("*")):
        if not path.is_file() or path.suffix.lower() not in SCAN_SUFFIXES:
            continue
        rel_parts = path.relative_to(ROOT).parts
        if any(part in SKIP_DIRS or part.startswith(".") for part in rel_parts[:-1]):
            continue
        try:
            text = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        chars.update(ch for ch in text if ch not in "\r\n\t")
    return "".join(sorted(chars))


def main() -> int:
    if not SOURCE_FONT.is_file():
        print(f"[subset] 找不到源字体: {SOURCE_FONT}", file=sys.stderr)
        return 1

    try:
        from fontTools import subset
    except ImportError:
        print(
            "[subset] 缺少 fonttools，请先执行：python -m pip install fonttools",
            file=sys.stderr,
        )
        return 1

    charset = collect_chars()
    CHARSET_FILE.write_text(charset, encoding="utf-8", newline="\n")
    OUTPUT_FONT.parent.mkdir(parents=True, exist_ok=True)

    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.name_languages = ["*"]
    options.notdef_outline = True
    options.recommended_glyphs = True

    font = subset.load_font(str(SOURCE_FONT), options)
    try:
        subsetter = subset.Subsetter(options=options)
        subsetter.populate(text=charset)
        subsetter.subset(font)
        subset.save_font(font, str(OUTPUT_FONT), options)
    finally:
        font.close()

    embed_font_in_web_shell()
    embed_loading_art_in_web_shell()

    cjk = sum(1 for ch in charset if "\u4e00" <= ch <= "\u9fff")
    print(f"[subset] 字符总数 {len(charset)}（汉字 {cjk}）")
    print(
        f"[subset] 写出 {OUTPUT_FONT.relative_to(ROOT).as_posix()}"
        f"（{OUTPUT_FONT.stat().st_size} 字节）"
    )
    return 0


def embed_font_in_web_shell() -> None:
    if not HTML_SHELL.is_file():
        return
    html = HTML_SHELL.read_text(encoding="utf-8")
    pattern = re.compile(
        r"/\*__LOADING_FONT_START__\*/.*?/\*__LOADING_FONT_END__\*/",
        re.DOTALL,
    )
    if not pattern.search(html):
        print("[subset] 警告：web_shell.html 缺少加载字体标记，未内嵌", file=sys.stderr)
        return
    encoded = base64.b64encode(OUTPUT_FONT.read_bytes()).decode("ascii")
    css = (
        "/*__LOADING_FONT_START__*/"
        "@font-face { font-family: \"QxSubset\"; font-style: normal; font-weight: 400;"
        f" font-display: swap; src: url(data:font/otf;base64,{encoded}) format(\"opentype\"); }}"
        "/*__LOADING_FONT_END__*/"
    )
    HTML_SHELL.write_text(pattern.sub(lambda _m: css, html, count=1), encoding="utf-8", newline="\n")
    print(f"[subset] 已把字体内嵌到 {HTML_SHELL.relative_to(ROOT).as_posix()}")


def embed_loading_art_in_web_shell() -> None:
    """把随机地图/关卡加载插图内嵌到自定义 Web 外壳（避免额外请求与首帧闪烁）。"""
    if not HTML_SHELL.is_file():
        return
    if not LOADING_ART.is_file():
        print(f"[subset] 警告：找不到加载插图 {LOADING_ART}，未内嵌", file=sys.stderr)
        return
    html = HTML_SHELL.read_text(encoding="utf-8")
    pattern = re.compile(
        r"/\*__LOADING_ART_START__\*/.*?/\*__LOADING_ART_END__\*/",
        re.DOTALL,
    )
    if not pattern.search(html):
        print("[subset] 警告：web_shell.html 缺少加载插图标记，未内嵌", file=sys.stderr)
        return
    encoded = base64.b64encode(LOADING_ART.read_bytes()).decode("ascii")
    css = (
        "/*__LOADING_ART_START__*/.ll-art { background-image: url(data:image/png;base64,"
        f"{encoded}); }}/*__LOADING_ART_END__*/"
    )
    HTML_SHELL.write_text(pattern.sub(lambda _m: css, html, count=1), encoding="utf-8", newline="\n")
    print(f"[subset] 已把加载插图内嵌到 {HTML_SHELL.relative_to(ROOT).as_posix()}")


if __name__ == "__main__":
    raise SystemExit(main())
