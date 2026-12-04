#!/usr/bin/env python3
"""五系元素特效资源构建与全量校验快捷入口（委托至通用 build_war3_assets.py）。"""

from pathlib import Path
import subprocess
import sys

BUILD_SCRIPT = Path(__file__).resolve().with_name("build_war3_assets.py")


if __name__ == "__main__":
    raise SystemExit(
        subprocess.call(
            [sys.executable, str(BUILD_SCRIPT), "--hero", "elements", "--skip-ui", *sys.argv[1:]]
        )
    )
