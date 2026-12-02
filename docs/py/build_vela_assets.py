#!/usr/bin/env python3
"""维拉视觉资源一键跨平台构建与校验流水线。"""

from __future__ import annotations

import argparse
from pathlib import Path
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from vela_asset_manifest import ART, OUT, ROOT
from war3_art_lib import find_blender, find_war3mdlx


def _run(cmd, desc: str) -> None:
    print(f"\n==> {desc}")
    subprocess.run(cmd, cwd=str(ROOT), check=True)


def main() -> int:
    parser = argparse.ArgumentParser(description="一键生成、转换、同步并校验全部维拉视觉资源")
    parser.add_argument("--verify-only", action="store_true", help="跳过重新生成，仅执行校验")
    args = parser.parse_args()

    py = sys.executable

    if not args.verify_only:
        _run([py, "docs/py/generate_vela_icons.py"], "1/7 生成 20 张维拉图标 (BTN + 标准目录 DISBTN + 状态栏)")
        _run([py, "docs/py/generate_vela_textures.py", "--verify"], "2/7 生成并校验 7 张 128×128 黑底预乘纹理")

        blender = find_blender()
        _run([blender, "--background", "--python-exit-code", "1", "--python", "docs/blender/build_vela_effects.py"], "3/7 Blender 独立重置构建 9 个模型与 MDL")

        war3mdlx = find_war3mdlx()
        (OUT / "models").mkdir(parents=True, exist_ok=True)
        print("\n==> 4/7 war3mdlx 批量转换 MDL -> MDX 800")
        for mdl in sorted((ART / "mdl").glob("*.mdl")):
            out_mdx = OUT / "models" / f"{mdl.stem}.mdx"
            subprocess.run([war3mdlx, "--mdl2x", "-f", str(mdl), str(out_mdx)], check=True)

        _run([py, "docs/py/compose_vela_previews.py"], "5/7 合成 9 模型总览与元素绽放预览图")
        _run([py, "docs/py/sync_vela_imports.py"], "6/7 同步 imp.ini（第一遍）")
        _run([py, "docs/py/sync_vela_imports.py"], "6/7 同步 imp.ini（第二遍幂等确认）")
    else:
        _run([py, "docs/py/generate_vela_icons.py", "--verify-only"], "校验图标")
        _run([py, "docs/py/generate_vela_textures.py", "--verify-only"], "校验纹理")

    _run([py, "docs/py/validate_vela_models.py"], "7/7 执行全量 MDX 往返、动画、半径、图标与 imp.ini 门禁校验")
    print("\n维拉一键构建与校验完成！")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
