#!/usr/bin/env python3

from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from dragonknight_asset_manifest import (
    GAME_PATHS,
    RESOURCE_ROOT,
    ROOT,
    is_dragonknight_managed_import,
)
from war3_art_lib import sync_imp_ini


def sync():
    imp_path = ROOT / "map" / "table" / "imp.ini"
    sync_imp_ini(
        imp_path,
        RESOURCE_ROOT,
        GAME_PATHS,
        remove_predicate=is_dragonknight_managed_import,
    )
    print(f"完成: {len(GAME_PATHS)} 个龙裔骑士资源已同步至 imp.ini，旧废弃路径已清理且无重复项")


if __name__ == "__main__":
    sync()
