"""协作门禁的契约：不可把注释当依赖，也不可因漏掉测试套件而标绿。"""
import importlib.util
from pathlib import Path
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

    def test_missing_suite_is_not_a_pass_and_extra_suites_are_discovered(self):
        with tempfile.TemporaryDirectory() as td:
            tests = Path(td)
            with self.assertRaisesRegex(ValueError, 'mode_spec.lua'):
                self.gate.find_suites(tests)
            for name in ('mode_spec.lua', 'encounters_spec.lua', 'frontline_spec.lua', 'mountain_spec.lua', 'extra_spec.lua'):
                (tests / name).touch()
            self.assertEqual(len(self.gate.find_suites(tests)), 5)


if __name__ == '__main__':
    unittest.main()
