"""对称地形设计器与烘焙门禁测试（纯标准库 unittest）。"""

import importlib.util
import json
from pathlib import Path
import shutil
import struct
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
DESIGNER_PATH = ROOT / "docs" / "py" / "terrain_designer.py"


def load_designer():
    spec = importlib.util.spec_from_file_location("terrain_designer", DESIGNER_PATH)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


class TerrainDesignerTest(unittest.TestCase):
    def setUp(self):
        self.td = load_designer()

    def test_repo_baked_terrain_passes_audit(self):
        issues = self.td.audit_terrain()
        self.assertEqual(issues, [], f"仓库地形产物未通过审计: {issues}")

    def test_verified_doodads_exist_in_w3data_and_respect_numvar(self):
        doodad_path = ROOT / "w3data" / "DoodadData.json"
        dest_path = ROOT / "w3data" / "DestructableData.json"
        if not doodad_path.is_file() or not dest_path.is_file():
            self.skipTest("w3data 目录缺失")
        doodad_db = json.loads(doodad_path.read_text(encoding="utf-8-sig"))
        dest_db = json.loads(dest_path.read_text(encoding="utf-8-sig"))
        for did, (vmin, vmax) in self.td.VERIFIED_DOODADS.items():
            rec = doodad_db.get(did) or dest_db.get(did)
            self.assertIsNotNone(rec, f"VERIFIED_DOODADS 包含不存在的装饰物/可破坏物 ID: {did}")
            num_var = int(rec.get("numVar", 1))
            self.assertGreaterEqual(vmin, 0, f"{did} 最小变体不能为负")
            self.assertLess(vmax, num_var, f"{did} 最大变体 {vmax} 超出原版 numVar={num_var}")

    def test_w3e_wpm_doo_roundtrip_and_bake(self):
        bp = self.td.load_blueprint()
        computed = self.td.compute_terrain(bp)
        w3e_bytes = self.td.encode_w3e(computed)
        wpm_bytes = self.td.encode_wpm(computed)
        doo_bytes = self.td.encode_doo(computed)
        w3r_bytes = self.td.encode_w3r(computed)

        w3e = self.td.decode_w3e(w3e_bytes)
        self.assertEqual((w3e["mx"], w3e["my"]), (53, 53))
        self.assertEqual(w3e["tileset"], "L")
        self.assertEqual(len(w3e["cells"]), 53 * 53)

        ww, wh, wpm = self.td.decode_wpm(wpm_bytes)
        self.assertEqual((ww, wh), (208, 208))
        self.assertEqual(len(wpm), 208 * 208)

        doodads = self.td.decode_doo(doo_bytes)
        self.assertEqual(len(doodads), len(computed["doodads"]))
        self.assertGreater(len(w3r_bytes), 20)

    def _copy_baked_to_temp(self, tmpdir: Path):
        map_dir = tmpdir / "map"
        map_dir.mkdir(parents=True, exist_ok=True)
        for name in ("war3map.w3e", "war3map.wpm", "war3map.doo", "war3map.w3r", "war3map.shd"):
            shutil.copy2(ROOT / "map" / "map" / name, map_dir / name)
        minimap = tmpdir / "war3mapMap.blp"
        shutil.copy2(ROOT / "map" / "resource" / "war3mapMap.blp", minimap)
        return map_dir, minimap

    def test_rejects_broken_symmetry_in_wpm_and_doo(self):
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td)
            map_dir, minimap = self._copy_baked_to_temp(tmp)

            # 破坏 WPM 单侧对称性
            wpm_path = map_dir / "war3map.wpm"
            raw = bytearray(wpm_path.read_bytes())
            raw[16 + 100 * 208 + 50] ^= self.td.WPM_UNBUILDABLE
            wpm_path.write_bytes(bytes(raw))
            issues = self.td.audit_terrain(map_dir, minimap)
            self.assertTrue(any("非左右镜像对称" in s for s in issues))

            # 恢复 WPM，测试 DOO 单侧删去一个非中轴装饰物
            shutil.copy2(ROOT / "map" / "map" / "war3map.wpm", wpm_path)
            doo_path = map_dir / "war3map.doo"
            doodads = self.td.decode_doo(doo_path.read_bytes())
            drop_idx = next(i for i, d in enumerate(doodads) if abs(d["x"]) > 100.0)
            kept = [d for i, d in enumerate(doodads) if i != drop_idx]
            buf = bytearray(b"W3do" + struct.pack("<III", 8, 11, len(kept)))
            for idx, d in enumerate(kept, start=1):
                buf.extend(d["id"].encode("ascii"))
                buf.extend(struct.pack("<IfffffffBBiiI", d["var"], d["x"], d["y"], d["z"], d["angle"], d["scale"], d["scale"], d["scale"], 2, 100, -1, 0, idx))
            buf.extend(struct.pack("<II", 0, 0))
            doo_path.write_bytes(bytes(buf))
            issues2 = self.td.audit_terrain(map_dir, minimap)
            self.assertTrue(any("缺少镜像对称项" in s for s in issues2))

    def test_rejects_blocked_bridge_and_unflyable_bit(self):
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td)
            map_dir, minimap = self._copy_baked_to_temp(tmp)
            wpm_path = map_dir / "war3map.wpm"
            raw = bytearray(wpm_path.read_bytes())
            # 对称封堵整条运河中线（py=138）
            py = 138
            for px in range(208):
                raw[16 + py * 208 + px] = self.td.WPM_BLOCKED
            wpm_path.write_bytes(bytes(raw))
            issues = self.td.audit_terrain(map_dir, minimap)
            self.assertTrue(any("不可达地标" in s for s in issues))
            self.assertTrue(any("可通行宽度不足" in s for s in issues))

            # 测 0x04 禁飞位拦截
            shutil.copy2(ROOT / "map" / "map" / "war3map.wpm", wpm_path)
            raw = bytearray(wpm_path.read_bytes())
            raw[16 + 100 * 208 + 103] |= self.td.WPM_UNFLYABLE
            raw[16 + 100 * 208 + 104] |= self.td.WPM_UNFLYABLE
            wpm_path.write_bytes(bytes(raw))
            issues2 = self.td.audit_terrain(map_dir, minimap)
            self.assertTrue(any("0x04" in s for s in issues2))

    def test_rejects_unverified_tile_and_landmark_encroachment(self):
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td)
            map_dir, minimap = self._copy_baked_to_temp(tmp)

            # 替换地砖为未核验 ID
            w3e_path = map_dir / "war3map.w3e"
            w3e_raw = w3e_path.read_bytes().replace(b"Ldrt", b"Zbad", 1)
            w3e_path.write_bytes(w3e_raw)
            issues = self.td.audit_terrain(map_dir, minimap)
            self.assertTrue(any("未核验地砖" in s for s in issues))

            # 在烈阳城堡正中心对称附近放置树墙测试净空拦截
            shutil.copy2(ROOT / "map" / "map" / "war3map.w3e", w3e_path)
            doo_path = map_dir / "war3map.doo"
            doodads = self.td.decode_doo(doo_path.read_bytes())
            doodads.append({"id": "LTlt", "var": 0, "x": 50.0, "y": -350.0, "z": 296.0, "angle": 0.0, "scale": 1.0})
            doodads.append({"id": "LTlt", "var": 0, "x": -50.0, "y": -350.0, "z": 296.0, "angle": 3.14, "scale": 1.0})
            buf = bytearray(b"W3do" + struct.pack("<III", 8, 11, len(doodads)))
            for idx, d in enumerate(doodads, start=1):
                buf.extend(d["id"].encode("ascii"))
                buf.extend(struct.pack("<IfffffffBBiiI", d["var"], d["x"], d["y"], d["z"], d["angle"], d["scale"], d["scale"], d["scale"], 2, 100, -1, 0, idx))
            buf.extend(struct.pack("<II", 0, 0))
            doo_path.write_bytes(bytes(buf))
            issues2 = self.td.audit_terrain(map_dir, minimap)
            self.assertTrue(any("侵入地标" in s for s in issues2))


if __name__ == "__main__":
    unittest.main()
