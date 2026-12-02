#!/usr/bin/env python3
"""War3 1.27a/KKWE 多英雄及 UI 通用资源构建与校验总流水线。

支持：
1. 自动发现 docs/py/*_asset_manifest.py 下的全部英雄管线；
2. 串行执行 UI 贴图校验、各英雄图标/纹理生成、Blender 建模、MDL->MDX 转换、预览合成、imp.ini 同步、MDX 往返门禁；
3. 全量 scripts/**/*.lua 语法检查。
"""

from __future__ import annotations

import argparse
from pathlib import Path
import shutil
import subprocess
import sys
from typing import List, Optional, Sequence

sys.path.insert(0, str(Path(__file__).resolve().parent))
from war3_art_lib import PROJECT_ROOT, find_blender, find_war3mdlx, validate_mdx_roundtrip


def _run(cmd: Sequence[str], desc: str) -> None:
    print(f"\n==> {desc}")
    subprocess.run(list(cmd), cwd=str(PROJECT_ROOT), check=True)


def discover_heroes() -> List[str]:
    py_dir = PROJECT_ROOT / "docs" / "py"
    heroes = [
        p.name[: -len("_asset_manifest.py")]
        for p in sorted(py_dir.glob("*_asset_manifest.py"))
    ]
    return heroes


def process_hero(hero: str, *, verify_only: bool, py: str) -> None:
    py_dir = PROJECT_ROOT / "docs" / "py"
    art_dir = PROJECT_ROOT / "docs" / "art" / hero
    res_dir = PROJECT_ROOT / "map" / "resource" / hero

    icons_script = py_dir / f"generate_{hero}_icons.py"
    tex_script = py_dir / f"generate_{hero}_textures.py"
    blender_script = PROJECT_ROOT / "docs" / "blender" / f"build_{hero}_effects.py"
    previews_script = py_dir / f"compose_{hero}_previews.py"
    sync_script = py_dir / f"sync_{hero}_imports.py"
    validate_script = py_dir / f"validate_{hero}_models.py"

    if icons_script.is_file():
        cmd = [py, str(icons_script)]
        if verify_only:
            cmd.append("--verify-only")
        _run(cmd, f"[{hero}] {'校验' if verify_only else '生成'}图标 BLP1")

    if tex_script.is_file():
        cmd = [py, str(tex_script), "--verify-only" if verify_only else "--verify"]
        _run(cmd, f"[{hero}] {'校验' if verify_only else '生成并校验'}模型纹理 BLP1")

    if not verify_only:
        if blender_script.is_file():
            blender = find_blender()
            _run(
                [blender, "--background", "--python-exit-code", "1", "--python", str(blender_script)],
                f"[{hero}] Blender 构建模型、预览与 MDL 800",
            )

        mdl_dir = art_dir / "mdl"
        if mdl_dir.is_dir():
            mdls = sorted(mdl_dir.glob("*.mdl"))
            if mdls:
                war3mdlx = find_war3mdlx()
                models_out = res_dir / "models"
                models_out.mkdir(parents=True, exist_ok=True)
                print(f"\n==> [{hero}] war3mdlx 转换 {len(mdls)} 个 MDL -> MDX 800")
                for mdl in mdls:
                    out_mdx = models_out / f"{mdl.stem}.mdx"
                    subprocess.run([war3mdlx, "--mdl2x", "-f", str(mdl), str(out_mdx)], check=True)

        if previews_script.is_file():
            _run([py, str(previews_script)], f"[{hero}] 合成预览图")

        if sync_script.is_file():
            _run([py, str(sync_script)], f"[{hero}] 同步 imp.ini（第一遍）")
            _run([py, str(sync_script)], f"[{hero}] 同步 imp.ini（第二遍幂等确认）")

    if validate_script.is_file():
        _run([py, str(validate_script)], f"[{hero}] 执行完整门禁校验")
    else:
        models_out = res_dir / "models"
        mdx_files = sorted(models_out.glob("*.mdx")) if models_out.is_dir() else []
        if mdx_files:
            war3mdlx = find_war3mdlx()
            print(f"\n==> [{hero}] 执行通用 MDX 往返校验 ({len(mdx_files)} 个模型)")
            for mdx in mdx_files:
                parsed = validate_mdx_roundtrip(mdx, war3mdlx)
                assert parsed["format_version"] == 800, mdx.name
                assert parsed["triangles"] <= 500, (mdx.name, parsed["triangles"])
            print(f"[{hero}] 通用校验通过: {len(mdx_files)} 个 MDX 800")


def check_lua_syntax() -> None:
    luac = shutil.which("luac")
    if not luac:
        print("\n[SKIP] 未找到 luac，跳过 scripts/**/*.lua 语法检查")
        return
    lua_files = sorted((PROJECT_ROOT / "scripts").rglob("*.lua"))
    if not lua_files:
        print("\n[SKIP] scripts/ 下没有 .lua 文件")
        return
    print(f"\n==> 全量 Lua 语法检查 ({len(lua_files)} 个脚本)")
    subprocess.run([luac, "-p", *[str(p) for p in lua_files]], cwd=str(PROJECT_ROOT), check=True)
    print(f"[OK] Lua 语法检查通过: {len(lua_files)} 个脚本")


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(description="War3 多英雄与 UI 资源通用构建及校验总流水线")
    parser.add_argument("--hero", action="append", default=[], help="指定单个或多个英雄键名（如 --hero vela）")
    parser.add_argument("--all", action="store_true", help="处理全部已清单化英雄与 UI 贴图（默认行为）")
    parser.add_argument("--verify-only", action="store_true", help="仅执行校验，不重新生成资源、不改写 imp.ini")
    parser.add_argument("--skip-ui", action="store_true", help="跳过 UI 贴图校验")
    parser.add_argument("--skip-lua", action="store_true", help="跳过全量 Lua 语法检查")
    args = parser.parse_args(argv)

    py = sys.executable
    all_mode = args.all or not args.hero
    heroes = discover_heroes() if all_mode else list(dict.fromkeys(args.hero))
    if not heroes:
        raise FileNotFoundError("未发现任何 docs/py/*_asset_manifest.py 英雄资源清单")

    if all_mode and not args.skip_ui:
        ui_script = PROJECT_ROOT / "docs" / "py" / "generate_ui_textures.py"
        if ui_script.is_file():
            _run([py, str(ui_script), "--verify"], "[UI] 生成并校验 UI 贴图 BLP1")

    for hero in heroes:
        process_hero(hero, verify_only=args.verify_only, py=py)

    if not args.skip_lua:
        check_lua_syntax()

    print("\n总流水线执行完成！")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
