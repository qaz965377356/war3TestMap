#!/usr/bin/env python3
"""炽焰龙裔·赤龙骑士视觉资源一键构建与校验入口（委托至通用总流水线 build_war3_assets.py）。"""

from __future__ import annotations

from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_war3_assets


def main() -> int:
    return build_war3_assets.main(["--hero", "dragonknight", *sys.argv[1:]])


if __name__ == "__main__":
    raise SystemExit(main())
