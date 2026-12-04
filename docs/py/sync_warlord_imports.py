#!/usr/bin/env python3

from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from war3_art_lib import sync_imp_ini
from warlord_asset_manifest import GAME_PATHS, RESOURCE_ROOT, ROOT, is_warlord_managed_import


def sync():
    imp_path = ROOT / "map" / "table" / "imp.ini"
    sync_imp_ini(
        imp_path,
        RESOURCE_ROOT,
        GAME_PATHS,
        remove_predicate=is_warlord_managed_import,
    )
    print(f"完成: {len(GAME_PATHS)} 个破军资源已同步至 imp.ini，旧废弃路径已清理且无重复项")


if __name__ == "__main__":
    sync()
