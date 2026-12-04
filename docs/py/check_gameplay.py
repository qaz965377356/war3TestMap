#!/usr/bin/env python3
"""玩法代码的只读本地门禁；既不启动 KKWE，也不导出物编或改写资源。"""
from pathlib import Path
import os
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
REQUIRED_SUITES = {
    'mode_spec.lua', 'encounters_spec.lua', 'frontline_spec.lua', 'mountain_spec.lua',
    'framework_core_spec.lua', 'archive_meta_spec.lua', 'multi_genre_spec.lua',
}
# 只识别字面量 require，而非执行代码或声称可分析动态加载。先跳过 Lua 注释、字符串。
TOKEN = re.compile(r'''(?P<comment>--\[(?P<ce>=*)\[.*?\](?P=ce)\]|--[^\r\n]*)
    |(?P<space>\s+)|(?P<quoted>"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')
    |(?P<long>\[(?P<se>=*)\[.*?\](?P=se)\])|(?P<word>[A-Za-z_][A-Za-z_0-9]*)|(?P<symbol>.)''',
                   re.DOTALL | re.VERBOSE)


def literal_imports(text):
    """返回源码中的 (require 所在行, 模块名)，包括函数内部的延迟 require。"""
    tokens = []
    line = 1
    for m in TOKEN.finditer(text):
        raw = m.group()
        if m.group('comment') is None and m.group('space') is None:
            if m.group('quoted') is not None:
                token = ('string', raw[1:-1])
            elif m.group('long') is not None:
                width = len(m.group('se')) + 2
                token = ('string', raw[width:-width])
            else:
                token = ('code', raw)
            tokens.append((*token, line))
        line += raw.count('\n')
    for i, (kind, value, lineno) in enumerate(tokens):
        if (kind, value) != ('code', 'require'):
            continue
        j = i + 1
        if j < len(tokens) and tokens[j][:2] == ('code', '('):
            j += 1
        if j < len(tokens) and tokens[j][0] == 'string':
            yield lineno, tokens[j][1].replace('/', '.')


LAYER_FORBIDDEN = {
    'xg': {'bridge', 'core', 'systems', 'ui_core', 'modules', 'modes', 'ui', 'config'},
    'bridge': {'core', 'systems', 'ui_core', 'modules', 'modes', 'ui', 'config'},
    'core': {'systems', 'ui_core', 'modules', 'modes', 'ui', 'config'},
    'systems': {'modules', 'modes', 'ui'},
    'ui_core': {'modules', 'modes', 'ui'},
}


def layer_errors(scripts):
    issues = []
    for layer, forbidden in LAYER_FORBIDDEN.items():
        layer_dir = scripts / layer
        if not layer_dir.exists():
            continue
        for path in sorted(layer_dir.rglob('*.lua')):
            for line, name in literal_imports(path.read_text(encoding='utf-8')):
                top = name.split('.', 1)[0]
                if top in forbidden:
                    issues.append(f"{path.relative_to(scripts).as_posix()}:{line}: {layer} 不得导入 {name}")

    modes_dir = scripts / 'modes'
    if modes_dir.exists():
        for path in sorted(modes_dir.rglob('*.lua')):
            rel = path.relative_to(modes_dir)
            owner = path.stem if len(rel.parts) == 1 else rel.parts[0]
            for line, name in literal_imports(path.read_text(encoding='utf-8')):
                parts = name.split('.')
                if len(parts) >= 2 and parts[0] == 'modes' and parts[1] != owner:
                    issues.append(
                        f"{path.relative_to(scripts).as_posix()}:{line}: mode({owner}) 不得跨模式导入 {name}"
                    )
    return issues


def find_suites(tests):
    found = sorted(tests.glob('*_spec.lua'))
    missing = REQUIRED_SUITES - {p.name for p in found}
    if missing:
        raise ValueError('未找到必跑的回归套件：' + ', '.join(sorted(missing)))
    return found


def main():
    issues = layer_errors(ROOT / 'scripts')
    if issues:
        raise ValueError('违反共享层边界：\n' + '\n'.join(issues))
    suites = find_suites(ROOT / 'tests')
    lua = shutil.which(os.environ.get('LUA', 'lua'))
    luac = shutil.which(os.environ.get('LUAC', 'luac'))
    if not lua or not luac:
        raise ValueError('需要 lua 和 luac；在 PATH 中安装 Lua 5.3，或设置 LUA/ LUAC 为对应的可执行文件。')
    for exe in (lua, luac):
        print(f'工具：{exe}', flush=True)
        subprocess.run([exe, '-v'], cwd=ROOT, check=True)
    lua_files = sorted((ROOT / 'scripts').rglob('*.lua')) + sorted((ROOT / 'tests').rglob('*.lua'))
    for path in lua_files:
        subprocess.run([luac, '-p', str(path)], cwd=ROOT, check=True)
    print(f'[OK] 共享层依赖、{len(lua_files)} 个 Lua 文件语法', flush=True)
    subprocess.run([sys.executable, '-I', '-B', 'tests/test_gameplay_check.py'], cwd=ROOT, check=True)
    subprocess.run([sys.executable, '-I', '-B', 'tests/test_terrain_designer.py'], cwd=ROOT, check=True)
    subprocess.run([sys.executable, '-I', '-B', 'docs/py/check_resource_imports.py'], cwd=ROOT, check=True)
    subprocess.run([sys.executable, '-I', '-B', 'docs/py/terrain_designer.py', '--verify-only'], cwd=ROOT, check=True)
    for path in suites:
        print(f'\n运行 {path.name}', flush=True)
        subprocess.run([lua, str(path)], cwd=ROOT, check=True)
    print(f'\n[OK] {len(suites)} 套 Lua 回归全部执行。KKWE 单人和双端进图仍需单独验收。')


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        print(f'[FAIL] {exc}', file=sys.stderr)
        sys.exit(1)
