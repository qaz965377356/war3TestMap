#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""static-async-check 辅助扫描器。

在 Lua 代码中定位异步入口、本地玩家读取与异步上下文禁用操作，
输出「文件:行号、所在函数、代码行」供 AI 逐项复核。

用法:
    python scan_async_calls.py [路径...] [选项]

示例:
    python scan_async_calls.py scripts/game
    python scan_async_calls.py scripts --context 2
    python scan_async_calls.py scripts --json > async_scan.json
    python scan_async_calls.py scripts --category forbidden async_entry

说明:
    - 只做文本定位，不判断调用上下文，命中结果必须结合 SKILL.md 第二至第四步人工复核。
    - 自动识别 `if ... GetLocalPlayer() ... then ... end` 分支，并把分支内的命中标记为异步作用域。
    - 额外标记把 `GetLocalPlayer()` 传给 Create/Add 类接口的写法，如 `jass.CreateUnit(GetLocalPlayer(), ...)`。
    - 默认扫描 `scripts/game`（不存在时扫描 `scripts`）；相对路径优先按当前目录解析，其次按项目根目录解析。
    - 默认跳过注释行（以 -- 或 ---@ 开头的行）。
    - 默认排除 map/、.agents/、thirdparty/、scripts/engine/、scripts/cocos/，避免构建副本与引擎/API 定义干扰。
"""

from __future__ import annotations

import argparse
import fnmatch
import json
import re
import sys
from pathlib import Path
from typing import Iterable

# ==================== 匹配规则 ====================

# 每个分类下的规则: (子类型, 正则)
PATTERNS: dict[str, list[tuple[str, re.Pattern[str]]]] = {
    "async_entry": [
        ("界面回调", re.compile(r"SetCallback_Mouse\w*")),
        ("界面回调", re.compile(r"\bSetMouseEvent\s*\(")),
        ("界面回调", re.compile(r"\bDzFrameSetScriptByCode\s*\(")),
        ("界面回调", re.compile(r"\bXMFrameSetScriptByCode\s*\(")),
        ("界面动画回调", re.compile(r"Set(?:Frame|Widget)Animname(?:Start|End)Callback")),
        ("Cocos 触摸", re.compile(r"\b(?:addTouchEventListener|addClickEventListener|CCNodeEvent\.RegisterScript)\b")),
        ("每帧回调", re.compile(r"\b(?:AddUpdateCallback|XMFrameSetUpdateCallbackByCode)\s*\(")),
        ("硬件事件", re.compile(r"\bXMTriggerRegister(?:Mouse|MouseMove|MouseWheel|Key|WindowResize)EventByCode\b")),
        ("硬件事件", re.compile(r"\bXMRegister(?:Mouse|Key|MouseMove|MouseWheel|WindowResize|WindowSetFocus|WindowKillFocus)EventByCode\b")),
        ("硬件事件", re.compile(r"\bXMTriggerRegister(?:MouseUnder|MouseLeave)EventTrg\b")),
        ("异步计时器", re.compile(r"\b(?:TimerAsyn\.(?:Once|Loop|Count)|lapi\.AsynTimerStart|xmapi\.XMAsynTimerStart)\s*\(")),
        ("异步触发器", re.compile(r"\b(?:XMTriggerExecuteA|XMExecuteTrigger|ExecuteTriggerA|ConditionalTriggerExecuteA)\s*\(")),
        ("JASS 运行函数", re.compile(r"\b(?:ExecuteFunc|TriggerExecuteWait|TriggerExecute)\s*\(")),
    ],
    "local_player": [
        ("本地玩家", re.compile(r"\b(?:GetLocalPlayer|XMGetLocalPlayer|IsLocalPlayer|IsLocalPlayerId)\s*\(")),
        (
            "本地选中/鼠标键盘",
            re.compile(
                r"\b(?:GetPlayerSelectMainUnit|GetUnitUnderMouse|GetItemUnderMouse|GetMouseXY|"
                r"GetMouseXYRelative|GetMouseTerrainXYZ|GetMouseFocus|GetTriggerKey|GetWheelDelta|"
                r"IsKeyDown|GetKeyState|GetWindowSize|GetClientSize|DzIsWindowActive|DzIsWindowMode)\s*\("
            ),
        ),
        ("同步随机数", re.compile(r"\b(?:math\.random|math\.randomseed|GetRandomInt|GetRandomReal)\s*\(")),
    ],
    "forbidden": [
        ("本地玩家作创建参数", re.compile(r"\b\w*(?:Create|Add)\w*\s*\([^)]*GetLocalPlayer\s*\(")),
        ("同步计时器", re.compile(r"\bTimer\.(?:Once|Loop|Count)\s*\(")),
        ("同步计时器", re.compile(r"\b(?:lapi\.TimerStart|Timer\.TimerStart|xmapi\.XMTimerStart)\s*\(")),
        ("注册触发器", re.compile(r"\b(?:CreateTrigger|TriggerAddAction|TriggerAddCondition|TriggerRegister\w*|DzTriggerRegister\w*)\s*\(")),
        ("创建单位", re.compile(r"\b(?:CreateUnit\w*|XMCreateUnit\w*)\s*\(")),
        ("创建/删除物品、可破坏物", re.compile(r"\b(?:CreateItem\w*|CreateDestructable\w*|RemoveItem|RemoveDestructable)\s*\(")),
        ("创建/销毁特效、闪电", re.compile(r"\b(?:AddSpecialEffect\w*|XMAddSpecialEffect\w*|DestroyEffect|AddLightning\w*)\s*\(")),
        ("删除单位", re.compile(r"\b(?:RemoveUnit|KillUnit)\s*\(")),
    ],
}

CATEGORY_TITLES = {
    "async_entry": "异步入口",
    "local_player": "本地玩家 / 本地输入 / 同步随机数",
    "forbidden": "异步上下文禁用操作",
}

DEFAULT_EXCLUDES = [
    "map/**",
    ".agents/**",
    "thirdparty/**",
    "scripts/engine/**",
    "scripts/cocos/**",
    "**/.git/**",
    "**/node_modules/**",
    "**/__pycache__/**",
]


def detect_project_root() -> Path:
    """从脚本位置向上寻找包含 scripts 目录的项目根，找不到时使用当前目录。"""
    for parent in Path(__file__).resolve().parents:
        if (parent / "scripts").is_dir():
            return parent
    return Path.cwd()


PROJECT_ROOT = detect_project_root()
DEFAULT_SCAN_PATH = "scripts/game" if (PROJECT_ROOT / "scripts/game").is_dir() else "scripts"

FUNC_PATTERNS = [
    re.compile(r"^\s*(?:local\s+)?function\s+([A-Za-z_][\w.:]*)\s*\("),
    re.compile(r"^\s*([A-Za-z_][\w.:]*)\s*=\s*function\s*\("),
]

DEFINITION_PATTERN = re.compile(r"^\s*(?:local\s+)?function\s|^\s*[A-Za-z_][\w.:]*\s*=\s*function\b")

LOCAL_IF_PATTERN = re.compile(r"\bif\b[^\n]*\b(?:XMGetLocalPlayer|GetLocalPlayer|IsLocalPlayer|IsLocalPlayerId)\s*\([^\n]*\bthen\b")


# ==================== 工具函数 ====================


def _safe_stdout() -> None:
    """尽量把标准输出切换为 UTF-8，避免 Windows 控制台中文乱码。"""
    if hasattr(sys.stdout, "reconfigure"):
        try:
            sys.stdout.reconfigure(encoding="utf-8")
        except Exception:
            pass


def find_enclosing_function(lines: list[str], index: int, max_scan: int = 120) -> str:
    """向上查找匹配行所在的函数名，找不到返回 "-"。"""
    start = max(0, index - max_scan)
    for i in range(index, start - 1, -1):
        for pattern in FUNC_PATTERNS:
            m = pattern.match(lines[i])
            if m:
                return m.group(1)
    return "-"


def is_comment(stripped: str) -> bool:
    """判断是否为纯注释行。"""
    return stripped.startswith("--")


def is_definition(stripped: str) -> bool:
    """判断是否为函数定义行，避免把函数名本身当作调用命中。"""
    return bool(DEFINITION_PATTERN.match(stripped))


def find_local_blocks(lines: list[str]) -> list[dict]:
    """找出 `if ... GetLocalPlayer() ... then` 分支的行范围（0-based，含首尾）。"""
    blocks: list[dict] = []
    for index, code in enumerate(lines):
        stripped = code.strip()
        if not stripped or is_comment(stripped):
            continue
        if LOCAL_IF_PATTERN.search(code):
            blocks.append({"start": index, "end": find_block_end(lines, index)})
    return blocks


def find_block_end(lines: list[str], start: int) -> int:
    """按缩进估算 if 分支的结束行；判断不出时退化为文件末尾。"""
    header = lines[start]
    indent = len(header) - len(header.lstrip())
    for index in range(start + 1, len(lines)):
        stripped = lines[index].strip()
        if not stripped or is_comment(stripped):
            continue
        cur_indent = len(lines[index]) - len(lines[index].lstrip())
        if cur_indent > indent:
            continue
        if re.match(r"end\b", stripped):
            return index
        if re.match(r"(?:else|elseif)\b", stripped):
            continue
        return index - 1
    return len(lines) - 1


def scope_for_blocks(blocks: list[dict], index: int) -> str:
    """返回命中行所在的 GetLocalPlayer 分支范围，未命中返回空串。"""
    for block in blocks:
        if block["start"] <= index <= block["end"]:
            return f"L{block['start'] + 1}-L{block['end'] + 1}"
    return ""


def resolve_path(raw: str) -> Path:
    """解析扫描路径：优先当前目录，其次项目根目录。"""
    path = Path(raw)
    if path.is_absolute() or path.exists():
        return path
    candidate = PROJECT_ROOT / raw
    return candidate if candidate.exists() else path


def iter_files(paths: Iterable[str], include: str, excludes: list[str], base: Path) -> Iterable[tuple[Path, str]]:
    """遍历待扫描的 Lua 文件，返回 (绝对路径, 展示用相对路径)。"""
    for raw in paths:
        path = resolve_path(raw)
        if not path.exists():
            print(f"[warn] 路径不存在: {raw}", file=sys.stderr)
            continue
        candidates = [path] if path.is_file() else sorted(path.rglob(include))
        for file in candidates:
            if not file.is_file():
                continue
            try:
                rel = file.resolve().relative_to(base.resolve())
            except ValueError:
                rel = file
            rel_posix = rel.as_posix()
            if any(fnmatch.fnmatch(rel_posix, pattern) or fnmatch.fnmatch(file.name, pattern) for pattern in excludes):
                continue
            yield file, rel_posix


def scan_file(file: Path, display: str, selected: list[str], context: int) -> tuple[list[dict], int]:
    """扫描单个文件，返回命中列表与代码行缓存。"""
    try:
        text = file.read_text(encoding="utf-8", errors="ignore")
    except OSError as exc:
        print(f"[warn] 读取失败: {display}: {exc}", file=sys.stderr)
        return [], 0

    lines = text.splitlines()
    matches: list[dict] = []
    blocks = find_local_blocks(lines)

    for index, code in enumerate(lines):
        stripped = code.strip()
        if not stripped or is_comment(stripped) or is_definition(stripped):
            continue
        scope = scope_for_blocks(blocks, index)
        for category in selected:
            for kind, pattern in PATTERNS[category]:
                if pattern.search(code):
                    matches.append(
                        {
                            "category": category,
                            "kind": kind,
                            "file": display,
                            "line": index + 1,
                            "function": find_enclosing_function(lines, index),
                            "scope": scope,
                            "code": stripped,
                            "context": _context_lines(lines, index, context),
                        }
                    )
                    break

    # 把 `if ... GetLocalPlayer() ... then ... end` 分支本身也作为异步入口输出
    if "async_entry" in selected:
        for block in blocks:
            index = block["start"]
            matches.append(
                {
                    "category": "async_entry",
                    "kind": "GetLocalPlayer 分支",
                    "file": display,
                    "line": index + 1,
                    "function": find_enclosing_function(lines, index),
                    "scope": f"L{index + 1}-L{block['end'] + 1}",
                    "code": lines[index].strip(),
                    "context": _context_lines(lines, index, context),
                }
            )

    return matches, len(lines)


def _context_lines(lines: list[str], index: int, context: int) -> list[dict]:
    """截取命中行附近的上下文。"""
    if context <= 0:
        return []
    start = max(0, index - context)
    end = min(len(lines), index + context + 1)
    return [{"line": i + 1, "code": lines[i]} for i in range(start, end)]


def escape_markdown(text: str) -> str:
    """转义 Markdown 表格中的竖线。"""
    return text.replace("|", "\\|")


def print_markdown(matches: list[dict], paths: list[str], files_scanned: int, selected: list[str]) -> None:
    """输出 Markdown 报告。"""
    counts = {category: sum(1 for m in matches if m["category"] == category) for category in selected}

    print("# 静态异步扫描结果")
    print()
    print(f"- 扫描路径: {', '.join(paths)}")
    print(f"- 扫描文件: {files_scanned}")
    total = sum(counts.values())
    detail = "，".join(f"{category}={counts[category]}" for category in selected)
    print(f"- 命中总数: {total}（{detail}）")
    print()

    for category in selected:
        rows = [m for m in matches if m["category"] == category]
        print(f"## {category} {CATEGORY_TITLES[category]}（{len(rows)}）")
        print()
        if not rows:
            print("无命中。")
            print()
            continue
        print("| 文件:行 | 类型 | 所在函数 | 作用域 | 代码 |")
        print("|---|---|---|---|---|")
        for row in rows:
            code = row["code"]
            if len(code) > 200:
                code = code[:200] + "…"
            scope = row.get("scope") or "-"
            print(
                f"| `{row['file']}:{row['line']}` | {row['kind']} | `{row['function']}` | {scope} | `{escape_markdown(code)}` |"
            )
        print()

    if any(m["context"] for m in matches):
        print("## 上下文")
        print()
        for row in matches:
            if not row["context"]:
                continue
            print(f"### `{row['file']}:{row['line']}`")
            print()
            print("```lua")
            for item in row["context"]:
                print(f"{item['line']:>5} | {item['code']}")
            print("```")
            print()


def print_json(matches: list[dict], paths: list[str], files_scanned: int, selected: list[str]) -> None:
    """输出 JSON 报告，便于后续工具处理。"""
    counts = {category: sum(1 for m in matches if m["category"] == category) for category in selected}
    payload = {
        "paths": paths,
        "files_scanned": files_scanned,
        "counts": counts,
        "matches": matches,
    }
    print(json.dumps(payload, ensure_ascii=False, indent=2))


def main() -> int:
    """入口函数。"""
    _safe_stdout()

    parser = argparse.ArgumentParser(
        description="静态异步检查辅助扫描器：定位异步入口、本地玩家读取与禁用写操作。"
    )
    parser.add_argument(
        "paths",
        nargs="*",
        default=None,
        help=f"待扫描的文件或目录，默认 {DEFAULT_SCAN_PATH}",
    )
    parser.add_argument("--include", default="*.lua", help="目录扫描时的文件匹配，默认 *.lua")
    parser.add_argument("--exclude", nargs="*", default=DEFAULT_EXCLUDES, help="排除的 glob 模式")
    parser.add_argument(
        "--category",
        nargs="+",
        choices=sorted(PATTERNS),
        default=list(PATTERNS),
        help="只输出指定分类",
    )
    parser.add_argument("--context", type=int, default=0, help="每条命中附带上下文行数，默认 0")
    parser.add_argument("--json", action="store_true", help="输出 JSON 而不是 Markdown")
    args = parser.parse_args()

    base = PROJECT_ROOT
    selected = list(dict.fromkeys(args.category))
    scan_paths = args.paths or [DEFAULT_SCAN_PATH]
    matches: list[dict] = []
    files_scanned = 0

    for file, display in iter_files(scan_paths, args.include, args.exclude, base):
        file_matches, _ = scan_file(file, display, selected, args.context)
        matches.extend(file_matches)
        files_scanned += 1

    matches.sort(key=lambda m: (selected.index(m["category"]), m["file"], m["line"]))

    if args.json:
        print_json(matches, scan_paths, files_scanned, selected)
    else:
        print_markdown(matches, scan_paths, files_scanned, selected)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
