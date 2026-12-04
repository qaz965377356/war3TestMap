#!/usr/bin/env python3
"""通用 War3 1.27a 素材库端到端验收测试（资产校验、清单/图鉴、按包幂等导入与闭合）。"""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "docs" / "py"))

from check_resource_imports import audit_resources
from common_library_manifest import ICON_SPECS, LIB_ROOT, MODEL_SPECS, PACKS
from import_common_assets import collect_pack_files, import_packs, load_manifest
from validate_common_assets import validate


class CommonAssetLibraryTest(unittest.TestCase):
    def test_library_assets_and_catalog(self) -> None:
        validate()
        manifest = load_manifest()
        self.assertEqual(set(manifest["packs"].keys()), set(PACKS.keys()))
        self.assertEqual(len(manifest["icons"]), len(ICON_SPECS))
        self.assertEqual(len(manifest["models"]), len(MODEL_SPECS))

        catalog = (LIB_ROOT / "catalog.html").read_text(encoding="utf-8")
        self.assertIn("data:image/png;base64,", catalog)
        self.assertIn("CommonWeaponShop", catalog)
        self.assertIn("VfxTelegraphCircle", catalog)

    def test_idempotent_pack_import_and_audit_closure(self) -> None:
        manifest = load_manifest()
        with tempfile.TemporaryDirectory() as td:
            target = Path(td)
            (target / "map" / "resource").mkdir(parents=True)
            (target / "map" / "table").mkdir(parents=True)
            (target / "map" / "table" / "imp.ini").write_text('import = {\n}\n', encoding="utf-8")

            # 1. dry-run 不写入文件
            dry_files = import_packs(["vfx_pack"], target_dir=target, dry_run=True)
            self.assertEqual(len(dry_files), len(collect_pack_files(manifest, ["vfx_pack"])))
            self.assertEqual(list((target / "map" / "resource").rglob("*")), [])

            # 2. 单包导入 + 重复导入幂等
            first = import_packs(["equip_icons"], target_dir=target)
            imp_once = (target / "map" / "table" / "imp.ini").read_text(encoding="utf-8")
            second = import_packs(["equip_icons"], target_dir=target)
            imp_twice = (target / "map" / "table" / "imp.ini").read_text(encoding="utf-8")
            self.assertEqual(first, second)
            self.assertEqual(imp_once, imp_twice)
            self.assertEqual(audit_resources(target / "map" / "resource", target / "map" / "table" / "imp.ini"), [])

            # 3. 全包导入后仍保持资源与 imp.ini 闭合、零重复
            all_imported = import_packs(list(PACKS.keys()), target_dir=target)
            self.assertGreaterEqual(len(all_imported), 50)
            self.assertEqual(audit_resources(target / "map" / "resource", target / "map" / "table" / "imp.ini"), [])


if __name__ == "__main__":
    unittest.main(verbosity=2)
