"""协作门禁的契约：不可把注释当依赖，也不可因漏掉测试套件而标绿。"""
import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
GATE = ROOT / "docs" / "py" / "check_gameplay.py"


class GameplayGateTest(unittest.TestCase):
    def setUp(self):
        self.assertTrue(GATE.is_file(), "缺少团队统一检查入口")
        spec = importlib.util.spec_from_file_location("gameplay_gate", GATE)
        self.gate = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(self.gate)

    def test_only_executable_literal_imports_count(self):
        text = '''-- require "modules.fake"
--[=[ require("ui.fake") ]=]
local tip = [==[ require 'modes.decoy' ]==]
local msg = "require 'ui.fake'"
local good = require 'core.event_bus'
local bad = require -- 注释可以在调用中间
  ("modules/defense")
local hud = require [=[ui.hud_top_bar]=]
'''
        self.assertEqual(list(self.gate.literal_imports(text)),
                         [(5, 'core.event_bus'), (6, 'modules.defense'), (8, 'ui.hud_top_bar')])

    def test_core_and_bridge_cannot_reach_gameplay(self):
        with tempfile.TemporaryDirectory() as td:
            scripts = Path(td) / 'scripts'
            for sub, content in {'core/clock.lua': 'return require "modes.defense"',
                                 'bridge/engine_bridge.lua': 'return require("ui.health")',
                                 'xg/timer.lua': 'return require "modules.defense"',
                                 'modules/client.lua': 'return require "ui.health"'}.items():
                p = scripts / sub; p.parent.mkdir(parents=True, exist_ok=True); p.write_text(content, encoding='utf-8')
            found = self.gate.layer_errors(scripts)
            self.assertEqual(len(found), 3)
            self.assertTrue(any('core/clock.lua:1' in s and 'modes.defense' in s for s in found))

    def test_five_layer_and_cross_mode_boundaries(self):
        with tempfile.TemporaryDirectory() as td:
            scripts = Path(td) / 'scripts'
            cases = {
                'core/bad_cfg.lua': 'return require "config.items_cfg"',
                'core/bad_sys.lua': 'return require "systems.relic_system"',
                'systems/bad_mod.lua': 'return require "modules.defense"',
                'ui_core/bad_ui.lua': 'return require "ui.panel_pet"',
                'modes/roguelike.lua': 'local a = require "systems.draft_system"\nlocal b = require "modes.defense"',
                'systems/good.lua': 'return require "core.entity"',
                'ui_core/good.lua': 'return require "config.ui_layout_cfg"',
            }
            for sub, content in cases.items():
                p = scripts / sub
                p.parent.mkdir(parents=True, exist_ok=True)
                p.write_text(content, encoding='utf-8')
            found = self.gate.layer_errors(scripts)
            self.assertEqual(len(found), 5, f"unexpected issues: {found}")
            self.assertTrue(any('core/bad_cfg.lua:1' in s and 'config.items_cfg' in s for s in found))
            self.assertTrue(any('core/bad_sys.lua:1' in s and 'systems.relic_system' in s for s in found))
            self.assertTrue(any('systems/bad_mod.lua:1' in s and 'modules.defense' in s for s in found))
            self.assertTrue(any('ui_core/bad_ui.lua:1' in s and 'ui.panel_pet' in s for s in found))
            self.assertTrue(any('modes/roguelike.lua:2' in s and 'modes.defense' in s for s in found))

    def test_missing_suite_is_not_a_pass_and_extra_suites_are_discovered(self):
        with tempfile.TemporaryDirectory() as td:
            tests = Path(td)
            with self.assertRaisesRegex(ValueError, 'mode_spec.lua'):
                self.gate.find_suites(tests)
            for name in (
                'mode_spec.lua', 'encounters_spec.lua', 'frontline_spec.lua', 'mountain_spec.lua',
                'framework_core_spec.lua', 'archive_meta_spec.lua', 'multi_genre_spec.lua', 'extra_spec.lua',
            ):
                (tests / name).touch()
            self.assertEqual(len(self.gate.find_suites(tests)), 8)

    def test_scaffold_new_map_produces_passing_project(self):
        scaffold = ROOT / "docs" / "py" / "scaffold_new_map.py"
        if not scaffold.is_file():
            self.skipTest("scaffold_new_map.py not created yet")
        with tempfile.TemporaryDirectory() as td:
            out_dir = Path(td) / "tower_climb"
            subprocess.run(
                [sys.executable, str(scaffold), "--name", "tower_climb", "--genre", "roguelike", "--out", str(out_dir)],
                cwd=ROOT,
                check=True,
                capture_output=True,
                text=True,
            )
            self.assertTrue((out_dir / "AGENTS.md").is_file(), "exported project missing AGENTS.md")
            self.assertTrue((out_dir / "agent.md").is_file(), "exported project missing agent.md")
            self.assertTrue(
                (out_dir / "docs" / "通用框架规范与新图工作流.md").is_file(),
                "exported project missing workflow manual",
            )
            subprocess.run(
                [sys.executable, str(out_dir / "docs" / "py" / "check_gameplay.py")],
                cwd=out_dir,
                check=True,
                capture_output=True,
                text=True,
            )


RESOURCE_GATE = ROOT / "docs" / "py" / "check_resource_imports.py"


def make_mdx(version=800, texture=r"vela\textures\VelaOrb.blp", texs_size=None):
    def chunk(tag, payload):
        return tag + len(payload).to_bytes(4, "little") + payload
    record = b""
    if texture is not None:
        encoded = texture.encode("utf-8")
        record = (0).to_bytes(4, "little") + encoded + b"\0" * (260 - len(encoded)) + (0).to_bytes(4, "little")
    if texs_size is not None:
        return b"MDLX" + chunk(b"VERS", version.to_bytes(4, "little")) + b"TEXS" + texs_size.to_bytes(4, "little") + record
    return b"MDLX" + chunk(b"VERS", version.to_bytes(4, "little")) + chunk(b"TEXS", record)


class ResourceGateTest(unittest.TestCase):
    def setUp(self):
        spec = importlib.util.spec_from_file_location("resource_gate", RESOURCE_GATE)
        self.gate = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(self.gate)

    def test_reads_mdx800_texs_and_rejects_bad_binary(self):
        self.assertEqual(self.gate.parse_mdx_textures(make_mdx()), [r"vela\textures\VelaOrb.blp"])
        with self.assertRaisesRegex(ValueError, "800"):
            self.gate.parse_mdx_textures(make_mdx(version=900))
        with self.assertRaisesRegex(ValueError, "TEXS"):
            self.gate.parse_mdx_textures(make_mdx(texs_size=3))

    def test_accepts_complete_imports(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td) / "resource"
            model = root / "vela" / "models" / "VelaOrbFire.mdx"
            texture = root / "vela" / "textures" / "VelaOrb.blp"
            model.parent.mkdir(parents=True); texture.parent.mkdir(parents=True)
            model.write_bytes(make_mdx()); texture.write_bytes(b"blp")
            imp = Path(td) / "imp.ini"
            imp.write_text('import = {\n"main.lua",\n"vela\\\\models\\\\VelaOrbFire.mdx",\n"vela\\\\textures\\\\VelaOrb.blp",\n}', encoding="utf-8")
            self.assertEqual(self.gate.audit_resources(root, imp), [])

    def test_rejects_missing_texture_import_duplicate_and_traversal(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td) / "resource"
            model = root / "vela" / "models" / "Bad.mdx"
            model.parent.mkdir(parents=True)
            model.write_bytes(make_mdx(texture=r"..\outside.blp"))
            imp = Path(td) / "imp.ini"
            imp.write_text('import = {\n"vela\\\\models\\\\Bad.mdx",\n"VELA/models/Bad.mdx",\n}', encoding="utf-8")
            issues = self.gate.audit_resources(root, imp)
            self.assertTrue(any("重复" in issue for issue in issues))
            self.assertTrue(any("穿越" in issue for issue in issues))

    def test_rejects_absolute_texture_path(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td) / "resource"
            model = root / "vela" / "models" / "Bad.mdx"
            model.parent.mkdir(parents=True)
            model.write_bytes(make_mdx(texture=r"C:\outside.blp"))
            imp = Path(td) / "imp.ini"
            imp.write_text('import = {\n"vela\\\\models\\\\Bad.mdx",\n}', encoding="utf-8")
            issues = self.gate.audit_resources(root, imp)
            self.assertTrue(any("绝对或空路径" in issue for issue in issues))

    def test_rejects_missing_model_registration_and_texture_file(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td) / "resource"
            model = root / "vela" / "models" / "VelaOrbFire.mdx"
            model.parent.mkdir(parents=True); model.write_bytes(make_mdx())
            imp = Path(td) / "imp.ini"; imp.write_text("import = {\n}", encoding="utf-8")
            issues = self.gate.audit_resources(root, imp)
            self.assertTrue(any("模型未登记" in issue for issue in issues))
            self.assertTrue(any("贴图不存在" in issue for issue in issues))
            self.assertTrue(any("贴图未登记" in issue for issue in issues))


if __name__ == '__main__':
    unittest.main()
