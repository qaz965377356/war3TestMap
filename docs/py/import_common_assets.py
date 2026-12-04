#!/usr/bin/env python3
"""按分包将 assets/common 中的素材幂等导入到当前地图或任意 scaffold 新图工程。"""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path
from typing import List, Set

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_resource_imports import audit_resources
from common_library_manifest import LIB_ROOT, ROOT
from war3_art_lib import sync_imp_ini


def load_manifest() -> dict:
    path = LIB_ROOT / "manifest.json"
    if not path.is_file():
        raise FileNotFoundError(f"未找到通用素材清单: {path}")
    return json.loads(path.read_text(encoding="utf-8"))


def collect_pack_files(manifest: dict, packs: List[str]) -> List[str]:
    pack_set = set(packs)
    unknown = pack_set - set(manifest["packs"].keys())
    if unknown:
        raise ValueError(f"未知分包: {', '.join(sorted(unknown))}")

    files: Set[str] = set()
    for item in manifest["icons"]:
        if item["pack"] in pack_set:
            files.update(item["files"])
    for item in manifest["models"]:
        if item["pack"] in pack_set:
            files.update(item["files"])
    return sorted(files, key=str.casefold)


def import_packs(
    packs: List[str],
    *,
    target_dir: Path = ROOT,
    dry_run: bool = False,
) -> List[str]:
    manifest = load_manifest()
    rel_paths = collect_pack_files(manifest, packs)
    res_root = target_dir / "map" / "resource"
    imp_path = target_dir / "map" / "table" / "imp.ini"

    if dry_run:
        return rel_paths

    res_root.mkdir(parents=True, exist_ok=True)
    for rel in rel_paths:
        norm = rel.replace("\\", "/")
        src = LIB_ROOT / norm
        dst = res_root / norm
        if not src.is_file():
            raise FileNotFoundError(f"素材库文件缺失: {src}")
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dst)

    if not imp_path.is_file():
        imp_path.parent.mkdir(parents=True, exist_ok=True)
        imp_path.write_text('import = {\n}\n', encoding="utf-8")

    lower_set = {p.lower() for p in rel_paths}
    sync_imp_ini(
        imp_path,
        res_root,
        rel_paths,
        remove_predicate=lambda norm: norm.lower() in lower_set,
    )

    issues = audit_resources(res_root, imp_path)
    if issues:
        raise AssertionError("导入后资源闭合检查失败:\n" + "\n".join(issues))
    return rel_paths


def main() -> int:
    parser = argparse.ArgumentParser(description="按分包导入通用 War3 素材库到地图工程")
    parser.add_argument("--list", action="store_true", help="列出所有可用分包及文件数")
    parser.add_argument("--pack", action="append", default=[], help="指定要导入的分包（可多次传入）")
    parser.add_argument("--all", action="store_true", help="导入全部 4 个分包")
    parser.add_argument("--target", type=Path, default=ROOT, help="目标地图工程根目录（默认当前仓库）")
    parser.add_argument("--dry-run", action="store_true", help="仅打印将要导入的文件，不改写磁盘")
    args = parser.parse_args()

    manifest = load_manifest()
    if args.list:
        for pid, pinfo in manifest["packs"].items():
            files = collect_pack_files(manifest, [pid])
            print(f"{pid:14s} ({len(files):2d} files) - {pinfo['name']}: {pinfo['desc']}")
        return 0

    packs = list(manifest["packs"].keys()) if args.all else list(dict.fromkeys(args.pack))
    if not packs:
        parser.error("请使用 --list、--pack <name> 或 --all")

    imported = import_packs(packs, target_dir=args.target.resolve(), dry_run=args.dry_run)
    prefix = "[DRY-RUN]" if args.dry_run else "[IMPORTED]"
    print(f"{prefix} 分包 {','.join(packs)} -> {len(imported)} 个文件 (目标: {args.target.resolve()})")
    for p in imported:
        print(f"  - {p}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
