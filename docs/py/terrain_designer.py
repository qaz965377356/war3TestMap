#!/usr/bin/env python3
"""烈阳守望对称地形设计器、离线烘焙器与只读门禁。

核心功能（--verify-only / --designer-html / --bake 几何与二进制）仅依赖 Python 3 标准库；
生成 war3mapMap.blp 与可视化预览 PNG 时按需懒加载 Pillow 与 war3_art_lib。
"""

from __future__ import annotations

import argparse
import collections
import json
import math
import os
from pathlib import Path
import struct
import sys
from typing import Any, Dict, List, Optional, Sequence, Tuple

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_BLUEPRINT = ROOT / "docs" / "terrain" / "blueprint_sunwatch_symmetric.json"
DEFAULT_DESIGNER_HTML = ROOT / "docs" / "terrain" / "designer.html"
DEFAULT_PREVIEW_PNG = ROOT / "docs" / "art" / "terrain_preview.png"
DEFAULT_DIAG_PNG = ROOT / "docs" / "art" / "terrain_diagnostic.png"

# 经核验的 War3 1.27a 原生标准地砖 / 悬崖 / 装饰物白名单
VERIFIED_TILES = {
    "Ldrt", "Ldro", "Ldrg", "Lrok", "Lgrs", "Lgrd",
    "Yhdg", "Ybtl", "Ysqd", "Yrtl", "Ywmb", "Yblm", "Ydrt", "Ydtr", "Ygsb",
    "Vcbp", "Vstp", "Vgrs", "Vgrt", "Vdrt", "Vdrr", "Vrck",
}
VERIFIED_CLIFFS = {"CLdi", "CLgr"}
VERIFIED_DOODADS = {
    "LTlt": (0, 9),
    "YTst": (0, 1),
    "YTft": (0, 1),
    "YOlp": (0, 0),
    "YPbs": (0, 0),
    "ZPfw": (0, 4),
    "LRrk": (0, 9),
    "LPfp": (0, 2),
}
CLEAN_VARIATION_TILES = {"Yhdg", "Ybtl", "Ysqd", "Yrtl", "Ywmb", "Yblm"}

# WPM 位掩码常量
WPM_BUILDABLE_WALKABLE = 0x00
WPM_UNWALKABLE = 0x02
WPM_UNFLYABLE = 0x04
WPM_UNBUILDABLE = 0x08
WPM_BLOCKED = WPM_UNWALKABLE | WPM_UNBUILDABLE  # 0x0A

# Doodad 阻塞半径（用于 WPM 不可通行掩码与地标净空检查）
DOODAD_BLOCK_RADIUS = {
    "LTlt": 80.0,
    "YTst": 72.0,
    "YTft": 72.0,
    "YOlp": 36.0,
    "LRrk": 64.0,
    "YPbs": 0.0,
    "ZPfw": 0.0,
    "LPfp": 0.0,
}

TILE_COLORS = {
    "Ldrt": (122, 96, 68),
    "Ldro": (94, 72, 52),
    "Ldrg": (96, 114, 62),
    "Lrok": (88, 92, 96),
    "Lgrs": (74, 126, 56),
    "Lgrd": (52, 94, 44),
    "Yhdg": (64, 134, 62),
    "Vcbp": (132, 124, 114),
    "Ybtl": (152, 116, 94),
    "Ysqd": (176, 174, 166),
    "Yrtl": (196, 188, 170),
    "Ywmb": (228, 226, 218),
    "Yblm": (58, 62, 74),
}


def deterministic_hash_01(ix: int, iy: int, salt: int = 1337) -> float:
    n = (ix * 374761393 + iy * 668265263 + salt * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    n = n ^ (n >> 16)
    return (n & 0xFFFF) / 65535.0


def dist_point_to_segment(px: float, py: float, x1: float, y1: float, x2: float, y2: float) -> float:
    dx = x2 - x1
    dy = y2 - y1
    seg_len2 = dx * dx + dy * dy
    if seg_len2 <= 1e-6:
        return math.hypot(px - x1, py - y1)
    t = max(0.0, min(1.0, ((px - x1) * dx + (py - y1) * dy) / seg_len2))
    return math.hypot(px - (x1 + t * dx), py - (y1 + t * dy))


def smoothstep(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def shape_signed_distance(shape: Dict[str, Any], x: float, y: float, grid: Dict[str, Any]) -> float:
    """返回点 (x, y) 到形状边界的有符号距离（<=0 表示在形状内部，越大越靠外）。"""
    kind = shape["shape"]
    if kind == "full":
        return -9999.0
    if kind == "perimeter_band":
        half_span = (grid["cells"] * grid["tile_size"]) * 0.5
        inner = half_span - float(shape["inner_offset"])
        return inner - max(abs(x), abs(y))
    if kind == "rect":
        dx = abs(x - float(shape["cx"])) - float(shape["hx"])
        dy = abs(y - float(shape["cy"])) - float(shape["hy"])
        return max(dx, dy)
    if kind == "circle":
        return math.hypot(x - float(shape["cx"]), y - float(shape["cy"])) - float(shape["radius"])
    if kind == "octagon":
        dx = abs(x - float(shape["cx"]))
        dy = abs(y - float(shape["cy"]))
        r = float(shape["radius"])
        return max(dx, dy, (dx + dy) * 0.70710678) - r
    if kind == "capsule":
        return dist_point_to_segment(
            x, y,
            float(shape["x1"]), float(shape["y1"]),
            float(shape["x2"]), float(shape["y2"]),
        ) - float(shape["radius"])
    raise ValueError(f"未知地形形状类型: {kind}")


def mirror_shape_variants(shape: Dict[str, Any]) -> List[Dict[str, Any]]:
    if not shape.get("mirror"):
        return [shape]
    mirrored = dict(shape)
    if "cx" in mirrored:
        mirrored["cx"] = -float(mirrored["cx"])
    if "x1" in mirrored:
        mirrored["x1"] = -float(mirrored["x1"])
    if "x2" in mirrored:
        mirrored["x2"] = -float(mirrored["x2"])
    return [shape, mirrored]


def load_blueprint(path: Path = DEFAULT_BLUEPRINT) -> Dict[str, Any]:
    bp = json.loads(path.read_text(encoding="utf-8"))
    grid = bp["grid"]
    for t in grid["ground_tiles"]:
        if t not in VERIFIED_TILES:
            raise ValueError(f"蓝图包含未核验地砖 ID: {t}")
    for c in grid["cliff_tiles"]:
        if c not in VERIFIED_CLIFFS:
            raise ValueError(f"蓝图包含未核验悬崖 ID: {c}")
    for grp in bp["doodad_groups"]:
        did = grp["id"]
        if did not in VERIFIED_DOODADS:
            raise ValueError(f"蓝图包含未核验装饰物 ID: {did}")
    return bp


def is_on_bridge(bridges: Sequence[Dict[str, Any]], x: float, y: float) -> Optional[Dict[str, Any]]:
    for br in bridges:
        centers = [float(br["x_center"])]
        if br.get("mirror") and abs(float(br["x_center"])) > 1e-6:
            centers.append(-float(br["x_center"]))
        for cx in centers:
            if abs(x - cx) <= float(br["half_width"]) and float(br["y_min"]) <= y <= float(br["y_max"]):
                return br
    return None


def compute_terrain(bp: Dict[str, Any]) -> Dict[str, Any]:
    """根据蓝图计算严格左右对称的地形网格、装饰物列表、寻路与阴影。"""
    grid = bp["grid"]
    cells = int(grid["cells"])
    mx = cells + 1
    my = cells + 1
    ts = float(grid["tile_size"])
    ox, oy = float(grid["origin"][0]), float(grid["origin"][1])
    base_z = float(grid["base_z"])
    water_z = float(grid["water_z"])
    riverbed_z = float(grid["riverbed_z"])
    ground_tiles = list(grid["ground_tiles"])
    tile_index = {t: i for i, t in enumerate(ground_tiles)}
    cliff_tiles = list(grid["cliff_tiles"])
    bridges = bp["canal"]["bridges"]
    enforce_mirror = bool(bp.get("symmetry", {}).get("enforce_mirror", True))

    half_span = cells * ts * 0.5
    perim_rings = int(bp["cliffs"]["perimeter_rings"])
    bastions = bp["cliffs"]["bastions"]

    # 1. 悬崖层级与类型（仅正交边界围墙与四角堡垒为 layer=3，内部全平 layer=2）
    layer_grid = [[2] * mx for _ in range(my)]
    cliff_tex_grid = [[0] * mx for _ in range(my)]
    for iy in range(my):
        wy = oy + iy * ts
        for ix in range(mx):
            wx = ox + ix * ts
            is_cliff = False
            ctex = 0
            if ix <= perim_rings or ix >= mx - 1 - perim_rings or iy <= perim_rings or iy >= my - 1 - perim_rings:
                is_cliff = True
                ctex = 1
            else:
                ax = abs(wx)
                for b in bastions:
                    if ax >= float(b["x_abs_min"]) and float(b["y_min"]) <= wy <= float(b["y_max"]):
                        is_cliff = True
                        ctex = int(b.get("cliff_tex", 1))
                        break
            if is_cliff:
                layer_grid[iy][ix] = 3
                cliff_tex_grid[iy][ix] = ctex

    # 2. 水体、高程、地砖、荒芜
    gh_grid = [[8192] * mx for _ in range(my)]
    wh_grid = [[8192] * mx for _ in range(my)]
    gt_grid = [[0] * mx for _ in range(my)]
    var_grid = [[0] * mx for _ in range(my)]
    water_grid = [[0] * mx for _ in range(my)]
    blight_grid = [[0] * mx for _ in range(my)]
    world_z_grid = [[base_z] * mx for _ in range(my)]

    canal_y0 = float(bp["canal"]["water_y_min"])
    canal_y1 = float(bp["canal"]["water_y_max"])
    bank_pad = float(bp["canal"]["bank_slope_pad"])
    blight_cfg = bp["blight"]

    expanded_elevs = []
    for e in bp["elevations"]:
        expanded_elevs.extend(mirror_shape_variants(e))

    expanded_layers = []
    for lyr in bp["tile_layers"]:
        for v in mirror_shape_variants(lyr):
            expanded_layers.append(v)

    wh_raw = (8192 + round((water_z + 89.6) * 4.0)) & 0x3FFF

    for iy in range(my):
        wy = oy + iy * ts
        for ix in range(mx):
            wx = ox + ix * ts
            # 以 |wx| 做镜像采样确保严格左右对称
            sx = abs(wx) if enforce_mirror else wx
            layer = layer_grid[iy][ix]

            # 高程计算
            z_off = 0.0
            for e in expanded_elevs:
                d = shape_signed_distance(e, wx, wy, grid)
                ramp_w = float(e.get("ramp_width", 192.0))
                if d <= 0.0:
                    z_off = max(z_off, float(e["z_offset"]))
                elif d < ramp_w:
                    w = 1.0 - smoothstep(d / ramp_w)
                    z_off = max(z_off, float(e["z_offset"]) * w)

            # 运河挖掘与拱桥抬升
            br = is_on_bridge(bridges, wx, wy)
            is_water = 0
            if br is not None:
                br_mid = 0.5 * (float(br["y_min"]) + float(br["y_max"]))
                br_half_len = 0.5 * (float(br["y_max"]) - float(br["y_min"]))
                u = abs(wy - br_mid) / max(1.0, br_half_len)
                if u < 1.0:
                    z_off = max(z_off, float(br["arch_z"]) * (1.0 - u * u))
            elif layer == 2:
                if canal_y0 <= wy <= canal_y1:
                    is_water = 1
                    dist_to_bank = min(wy - canal_y0, canal_y1 - wy)
                    depth_t = smoothstep(min(1.0, dist_to_bank / 160.0))
                    target_z = base_z - (base_z - riverbed_z) * (0.45 + 0.55 * depth_t)
                    z_off = min(z_off, target_z - base_z)
                else:
                    dist_to_canal = min(abs(wy - canal_y0), abs(wy - canal_y1))
                    if dist_to_canal < bank_pad:
                        slope_t = 1.0 - smoothstep(dist_to_canal / bank_pad)
                        bank_dip = -42.0 * slope_t
                        z_off = min(z_off, bank_dip)

            # 微妙对称微地形起伏（仅野外草地）
            if layer == 2 and is_water == 0 and abs(z_off) < 1.0:
                ripple = math.sin(sx * 0.0045) * math.cos(wy * 0.0045) * 4.0
                z_off += ripple

            world_z = base_z + z_off + (layer - 2) * 128.0
            local_z = world_z - (layer - 2) * 128.0
            gh = max(1000, min(16000, 8192 + round(local_z * 4.0)))

            # 地砖选择
            tile_name = ground_tiles[0]
            var_mode = "noise"
            for lyr in expanded_layers:
                if lyr.get("exclude_bridges") and br is not None:
                    continue
                if shape_signed_distance(lyr, wx, wy, grid) <= 0.0:
                    tile_name = lyr["tile"]
                    var_mode = lyr.get("var_mode", "noise")

            # 桥面覆盖细腻石板与白大理石中轴、砖石镶边
            if br is not None and layer == 2:
                br_centers = [float(br["x_center"])]
                if br.get("mirror") and abs(float(br["x_center"])) > 1e-6:
                    br_centers.append(-float(br["x_center"]))
                cx = min(br_centers, key=lambda c: abs(wx - c))
                dx = abs(wx - cx)
                if wy < float(br["y_min"]) + 96.0 or wy > float(br["y_max"]) - 96.0:
                    if dx <= float(br["axis_half_width"]):
                        tile_name = br["axis_tile"]
                    else:
                        tile_name = br["plaza_tile"]
                else:
                    if dx <= float(br["axis_half_width"]):
                        tile_name = br["axis_tile"]
                    elif dx >= float(br["half_width"]) - float(br["curb_width"]):
                        tile_name = br["curb_tile"]
                    else:
                        tile_name = br["deck_tile"]
                var_mode = "clean"

            # 荒芜覆盖（北境亡灵领地 + 边路刷怪台）
            is_blight = 0
            if wy >= float(blight_cfg["y_full"]):
                is_blight = 1
            elif wy >= float(blight_cfg["y_edge"]) and sx <= 768.0:
                is_blight = 1
            elif wy >= float(blight_cfg["flank_y_min"]) and sx >= float(blight_cfg["flank_x_abs_min"]):
                is_blight = 1

            # 纹理变体（以镜像坐标索引，保持左右视觉纹理也高度和谐）
            if tile_name in CLEAN_VARIATION_TILES or var_mode == "clean":
                var_idx = 0
            else:
                mx_ix = min(ix, mx - 1 - ix) if enforce_mirror else ix
                var_idx = int(deterministic_hash_01(mx_ix, iy, 91) * 15.99)

            gh_grid[iy][ix] = gh
            wh_grid[iy][ix] = wh_raw
            gt_grid[iy][ix] = tile_index[tile_name]
            var_grid[iy][ix] = var_idx
            water_grid[iy][ix] = is_water
            blight_grid[iy][ix] = is_blight
            world_z_grid[iy][ix] = (gh - 8192) / 4.0 + (layer - 2) * 128.0

    def sample_world_z(x: float, y: float) -> float:
        fx = max(0.0, min(float(cells), (x - ox) / ts))
        fy = max(0.0, min(float(cells), (y - oy) / ts))
        x0 = min(cells - 1, int(math.floor(fx)))
        y0 = min(cells - 1, int(math.floor(fy)))
        tx = fx - x0
        ty = fy - y0
        z00 = world_z_grid[y0][x0]
        z10 = world_z_grid[y0][x0 + 1]
        z01 = world_z_grid[y0 + 1][x0]
        z11 = world_z_grid[y0 + 1][x0 + 1]
        return (z00 * (1 - tx) + z10 * tx) * (1 - ty) + (z01 * (1 - tx) + z11 * tx) * ty

    # 3. 装饰物列表生成（先生成右半区/全图候选，再强制左-右严格镜像并做地标与桥梁净空剔除）
    landmarks = bp["landmarks"]
    doodads: List[Dict[str, Any]] = []
    seen_coords = set()

    def is_clear_for_doodad(did: str, x: float, y: float) -> bool:
        if abs(x) > half_span - 96.0 or abs(y) > half_span - 96.0:
            return False
        # 水道与桥面保护（仅 LPfp 飘浮睡莲可放水中，其余禁止落水或落桥面）
        if did != "LPfp" and is_on_bridge(bridges, x, y) is not None:
            return False
        if did != "LPfp" and (canal_y0 - 48.0 <= y <= canal_y1 + 48.0) and abs(x) < 2750.0:
            return False
        # 地标净空（两侧镜像均需满足）
        extra_pad = 64.0 if DOODAD_BLOCK_RADIUS.get(did, 0.0) > 0 else 28.0
        for lm in landmarks:
            r = float(lm["clearance"]) + extra_pad
            if math.hypot(x - float(lm["x"]), y - float(lm["y"])) < r:
                return False
            if math.hypot(-x - float(lm["x"]), y - float(lm["y"])) < r:
                return False
        return True

    def add_mirrored_doodad(did: str, x: float, y: float, var: int, scale: float, angle: Optional[float] = None) -> None:
        x = round(float(x), 2)
        y = round(float(y), 2)
        if x < -1.0:
            x = abs(x)
        if not is_clear_for_doodad(did, x, y):
            return
        v_min, v_max = VERIFIED_DOODADS[did]
        var = max(v_min, min(v_max, int(var)))
        ang = float(angle) if angle is not None else (deterministic_hash_01(int(x), int(y), 77) * math.pi * 2.0)

        def emit_one(px: float, py: float, pang: float) -> None:
            key = (did, round(px, 1), round(py, 1))
            if key in seen_coords:
                return
            seen_coords.add(key)
            doodads.append({
                "id": did,
                "var": var,
                "x": px,
                "y": py,
                "z": round(sample_world_z(px, py), 2),
                "angle": pang % (math.pi * 2.0),
                "scale": round(scale, 3),
            })

        if abs(x) <= 1.0:
            emit_one(0.0, y, ang)
        else:
            emit_one(x, y, ang)
            emit_one(-x, y, math.pi - ang)

    for grp in bp["doodad_groups"]:
        did = grp["id"]
        kind = grp["kind"]
        if kind == "explicit_mirrored":
            for pt in grp["points"]:
                add_mirrored_doodad(
                    did,
                    float(pt["x"]),
                    float(pt["y"]),
                    int(pt.get("var", 0)),
                    float(pt.get("scale", 1.0)),
                    pt.get("angle"),
                )
        elif kind == "grid_ring":
            x = float(grp["x_abs_min"])
            while x <= float(grp["x_abs_max"]) + 1e-6:
                y = float(grp["y_min"])
                while y <= float(grp["y_max"]) + 1e-6:
                    h = deterministic_hash_01(int(x), int(y), 17)
                    pool = grp["var_pool"]
                    v = pool[int(h * len(pool)) % len(pool)]
                    sc = float(grp["scale_min"]) + h * (float(grp["scale_max"]) - float(grp["scale_min"]))
                    add_mirrored_doodad(did, x, y, v, sc)
                    y += float(grp["step_y"])
                x += float(grp["step_x"])
        elif kind == "grid_band":
            for y0, y1 in grp["y_bands"]:
                x = float(grp["x_abs_min"])
                while x <= float(grp["x_abs_max"]) + 1e-6:
                    y = float(y0)
                    while y <= float(y1) + 1e-6:
                        h = deterministic_hash_01(int(x), int(y), 29)
                        pool = grp["var_pool"]
                        v = pool[int(h * len(pool)) % len(pool)]
                        sc = float(grp["scale_min"]) + h * (float(grp["scale_max"]) - float(grp["scale_min"]))
                        add_mirrored_doodad(did, x, y, v, sc)
                        y += float(grp["step_y"])
                    x += float(grp["step_x"])
        else:
            raise ValueError(f"未知 doodad_group kind: {kind}")

    # 4. 208x208 通行图 WPM 生成（严格对称）
    wpm_w = cells * 4
    wpm_h = cells * 4
    sub_size = ts / 4.0  # 32.0 码

    expanded_unbuild = []
    for uz in bp.get("unbuildable_zones", []):
        expanded_unbuild.extend(mirror_shape_variants(uz))

    wpm = bytearray(wpm_w * wpm_h)
    for py in range(wpm_h):
        wy = oy + (py + 0.5) * sub_size
        ty = min(cells - 1, py // 4)
        for px in range(wpm_w):
            wx = ox + (px + 0.5) * sub_size
            tx = min(cells - 1, px // 4)
            # 若 4 个角点存在 layer!=2 或全水，则不可走不可造
            corners_layer = (
                layer_grid[ty][tx],
                layer_grid[ty][tx + 1],
                layer_grid[ty + 1][tx],
                layer_grid[ty + 1][tx + 1],
            )
            corners_water = (
                water_grid[ty][tx],
                water_grid[ty][tx + 1],
                water_grid[ty + 1][tx],
                water_grid[ty + 1][tx + 1],
            )
            if any(l != 2 for l in corners_layer):
                wpm[py * wpm_w + px] = WPM_BLOCKED
                continue

            br = is_on_bridge(bridges, wx, wy)
            if br is None and (canal_y0 - 32.0 <= wy <= canal_y1 + 32.0) and any(w == 1 for w in corners_water):
                wpm[py * wpm_w + px] = WPM_BLOCKED
                continue

            # 道路、桥面、高台坡道与主城核心区标为不可建造但可通行 (0x08)，其余平整草地/广场侧翼可建塔 (0x00)
            flag = WPM_BUILDABLE_WALKABLE
            if br is not None:
                flag = WPM_UNBUILDABLE
            else:
                for uz in expanded_unbuild:
                    if shape_signed_distance(uz, wx, wy, grid) <= 0.0:
                        flag = WPM_UNBUILDABLE
                        break
            wpm[py * wpm_w + px] = flag

    # 装饰物碰撞写入 WPM（并保证对称索引 px 与 wpm_w-1-px 一致）
    for d in doodads:
        r = DOODAD_BLOCK_RADIUS.get(d["id"], 0.0)
        if r <= 0.0:
            continue
        dx, dy = d["x"], d["y"]
        px0 = max(0, int(math.floor((dx - r - ox) / sub_size)))
        px1 = min(wpm_w - 1, int(math.floor((dx + r - ox) / sub_size)))
        py0 = max(0, int(math.floor((dy - r - oy) / sub_size)))
        py1 = min(wpm_h - 1, int(math.floor((dy + r - oy) / sub_size)))
        for py in range(py0, py1 + 1):
            wy = oy + (py + 0.5) * sub_size
            for px in range(px0, px1 + 1):
                wx = ox + (px + 0.5) * sub_size
                if math.hypot(wx - dx, wy - dy) <= r:
                    wpm[py * wpm_w + px] = WPM_BLOCKED
                    if enforce_mirror:
                        wpm[py * wpm_w + (wpm_w - 1 - px)] = WPM_BLOCKED

    # 5. 烘焙阴影图 SHD（悬崖东南侧投影 + 树木投影）
    shd = bytearray(wpm_w * wpm_h)
    cliff_cast = int(bp.get("shadows", {}).get("cliff_cast_cells", 3))
    for py in range(wpm_h):
        ty = min(cells, py // 4)
        for px in range(wpm_w):
            tx = min(cells, px // 4)
            # 来自西北方向（-X, +Y）的悬崖阴影投向东南（+X, -Y）
            in_shadow = False
            for step in range(1, cliff_cast + 1):
                sx_c = max(0, tx - step)
                sy_c = min(cells, ty + step)
                if layer_grid[sy_c][sx_c] > layer_grid[ty][tx]:
                    in_shadow = True
                    break
            if in_shadow:
                shd[py * wpm_w + px] = 0xFF

    tree_rad = float(bp.get("shadows", {}).get("tree_shadow_radius", 110.0))
    sh_ox, sh_oy = bp.get("shadows", {}).get("tree_shadow_offset", [55.0, -55.0])
    for d in doodads:
        if d["id"] not in ("LTlt", "YTst", "YTft"):
            continue
        cx = d["x"] + float(sh_ox)
        cy = d["y"] + float(sh_oy)
        r = tree_rad * float(d["scale"])
        px0 = max(0, int(math.floor((cx - r - ox) / sub_size)))
        px1 = min(wpm_w - 1, int(math.floor((cx + r - ox) / sub_size)))
        py0 = max(0, int(math.floor((cy - r - oy) / sub_size)))
        py1 = min(wpm_h - 1, int(math.floor((cy + r - oy) / sub_size)))
        for py in range(py0, py1 + 1):
            wy = oy + (py + 0.5) * sub_size
            for px in range(px0, px1 + 1):
                wx = ox + (px + 0.5) * sub_size
                if math.hypot(wx - cx, wy - cy) <= r:
                    shd[py * wpm_w + px] = 0xFF

    return {
        "blueprint": bp,
        "mx": mx,
        "my": my,
        "ox": ox,
        "oy": oy,
        "ts": ts,
        "ground_tiles": ground_tiles,
        "cliff_tiles": cliff_tiles,
        "gh": gh_grid,
        "wh": wh_grid,
        "gt": gt_grid,
        "var": var_grid,
        "water": water_grid,
        "blight": blight_grid,
        "layer": layer_grid,
        "cliff_tex": cliff_tex_grid,
        "world_z": world_z_grid,
        "wpm_w": wpm_w,
        "wpm_h": wpm_h,
        "wpm": bytes(wpm),
        "shd": bytes(shd),
        "doodads": doodads,
        "regions": bp["regions"],
    }


def encode_w3e(t: Dict[str, Any]) -> bytes:
    grid = t["blueprint"]["grid"]
    buf = bytearray()
    buf.extend(b"W3E!")
    buf.extend(struct.pack("<I", 11))
    buf.extend(grid["tileset"].encode("ascii")[:1])
    buf.extend(struct.pack("<I", 1))
    buf.extend(struct.pack("<I", len(t["ground_tiles"])))
    for gt in t["ground_tiles"]:
        buf.extend(gt.encode("ascii"))
    buf.extend(struct.pack("<I", len(t["cliff_tiles"])))
    for ct in t["cliff_tiles"]:
        buf.extend(ct.encode("ascii"))
    buf.extend(struct.pack("<IIff", t["mx"], t["my"], t["ox"], t["oy"]))
    for iy in range(t["my"]):
        for ix in range(t["mx"]):
            gh = t["gh"][iy][ix]
            wh = t["wh"][iy][ix] & 0x3FFF
            f1 = (t["gt"][iy][ix] & 0x0F) | (0x20 if t["blight"][iy][ix] else 0) | (0x40 if t["water"][iy][ix] else 0)
            f2 = t["var"][iy][ix] & 0x1F
            f3 = (t["layer"][iy][ix] & 0x0F) | ((t["cliff_tex"][iy][ix] & 0x0F) << 4)
            buf.extend(struct.pack("<HHBBB", gh, wh, f1, f2, f3))
    return bytes(buf)


def encode_wpm(t: Dict[str, Any]) -> bytes:
    header = b"MP3W" + struct.pack("<III", 0, t["wpm_w"], t["wpm_h"])
    return header + t["wpm"]


def encode_doo(t: Dict[str, Any]) -> bytes:
    doodads = t["doodads"]
    buf = bytearray()
    buf.extend(b"W3do")
    buf.extend(struct.pack("<III", 8, 11, len(doodads)))
    for idx, d in enumerate(doodads, start=1):
        buf.extend(d["id"].encode("ascii"))
        buf.extend(struct.pack(
            "<IfffffffBBiiI",
            int(d["var"]),
            float(d["x"]),
            float(d["y"]),
            float(d["z"]),
            float(d["angle"]),
            float(d["scale"]),
            float(d["scale"]),
            float(d["scale"]),
            2,    # flags: visible + solid
            100,  # life %
            -1,   # item table pointer
            0,    # number of item sets
            idx,  # unique object id
        ))
    buf.extend(struct.pack("<II", 0, 0))
    return bytes(buf)


def encode_w3r(t: Dict[str, Any]) -> bytes:
    regions = t["regions"]
    buf = bytearray()
    buf.extend(struct.pack("<II", 5, len(regions)))
    for idx, r in enumerate(regions):
        l, b, ri, top = [float(v) for v in r["bounds"]]
        buf.extend(struct.pack("<ffff", l, b, ri, top))
        buf.extend(r["name"].encode("utf-8") + b"\x00")
        buf.extend(struct.pack("<I", idx))
        buf.extend(b"\x00\x00\x00\x00")  # weather
        buf.extend(b"\x00")              # ambient sound
        cr, cg, cb, ca = [int(v) & 0xFF for v in r.get("color", [100, 180, 255, 255])]
        buf.extend(struct.pack("<4B", cb, cg, cr, ca))
    return bytes(buf)


def decode_w3e(raw: bytes) -> Dict[str, Any]:
    if len(raw) < 33 or raw[:4] != b"W3E!":
        raise ValueError("war3map.w3e 文件头无效")
    pos = 4
    ver, = struct.unpack_from("<I", raw, pos); pos += 4
    tileset = chr(raw[pos]); pos += 1
    custom, ng = struct.unpack_from("<II", raw, pos); pos += 8
    gtiles = [raw[pos + 4 * i:pos + 4 * i + 4].decode("ascii") for i in range(ng)]
    pos += 4 * ng
    nc, = struct.unpack_from("<I", raw, pos); pos += 4
    ctiles = [raw[pos + 4 * i:pos + 4 * i + 4].decode("ascii") for i in range(nc)]
    pos += 4 * nc
    mx, my, ox, oy = struct.unpack_from("<IIff", raw, pos); pos += 16
    expected = pos + mx * my * 7
    if len(raw) != expected:
        raise ValueError(f"war3map.w3e 字节长度异常: {len(raw)} != {expected}")
    cells = []
    for _ in range(mx * my):
        gh, wh, f1, f2, f3 = struct.unpack_from("<HHBBB", raw, pos); pos += 7
        cells.append({
            "gh": gh,
            "wh": wh,
            "gt": f1 & 0x0F,
            "ramp": bool(f1 & 0x10),
            "blight": bool(f1 & 0x20),
            "water": bool(f1 & 0x40),
            "boundary": bool((f1 & 0x80) or (wh & 0x8000)),
            "var": f2 & 0x1F,
            "layer": f3 & 0x0F,
            "cliff_tex": (f3 >> 4) & 0x0F,
        })
    return {
        "ver": ver, "tileset": tileset, "custom": custom,
        "gtiles": gtiles, "ctiles": ctiles,
        "mx": mx, "my": my, "ox": ox, "oy": oy, "cells": cells,
    }


def decode_wpm(raw: bytes) -> Tuple[int, int, bytes]:
    if len(raw) < 16 or raw[:4] != b"MP3W":
        raise ValueError("war3map.wpm 文件头无效")
    ver, w, h = struct.unpack_from("<III", raw, 4)
    if len(raw) != 16 + w * h:
        raise ValueError(f"war3map.wpm 长度异常: {len(raw)} != {16 + w * h}")
    return w, h, raw[16:]


def decode_doo(raw: bytes) -> List[Dict[str, Any]]:
    if len(raw) < 24 or raw[:4] != b"W3do":
        raise ValueError("war3map.doo 文件头无效")
    ver, sub, count = struct.unpack_from("<III", raw, 4)
    expected = 16 + count * 50 + 8
    if len(raw) != expected:
        raise ValueError(f"war3map.doo 长度异常: {len(raw)} != {expected}")
    pos = 16
    items = []
    for _ in range(count):
        did = raw[pos:pos + 4].decode("ascii", errors="replace")
        var, x, y, z, ang, sx, sy, sz, flags, life, ip, ns, oid = struct.unpack_from("<IfffffffBBiiI", raw, pos + 4)
        pos += 50
        items.append({"id": did, "var": var, "x": x, "y": y, "z": z, "angle": ang, "scale": sx, "oid": oid})
    return items


def audit_terrain(
    map_dir: Path = ROOT / "map" / "map",
    minimap_path: Path = ROOT / "map" / "resource" / "war3mapMap.blp",
    blueprint_path: Path = DEFAULT_BLUEPRINT,
) -> List[str]:
    """纯标准库只读审计：二进制结构、白名单、严格镜像对称、寻路连通、桥宽与地标净空。"""
    issues: List[str] = []
    bp = json.loads(blueprint_path.read_text(encoding="utf-8"))

    w3e_path = map_dir / "war3map.w3e"
    wpm_path = map_dir / "war3map.wpm"
    doo_path = map_dir / "war3map.doo"
    w3r_path = map_dir / "war3map.w3r"
    shd_path = map_dir / "war3map.shd"

    for p in (w3e_path, wpm_path, doo_path, w3r_path, shd_path, minimap_path):
        if not p.is_file():
            issues.append(f"缺少地形产物文件: {p}")
    if issues:
        return issues

    try:
        w3e = decode_w3e(w3e_path.read_bytes())
    except ValueError as exc:
        return [str(exc)]

    for t in w3e["gtiles"]:
        if t not in VERIFIED_TILES:
            issues.append(f"war3map.w3e 包含未核验地砖: {t}")
    for c in w3e["ctiles"]:
        if c not in VERIFIED_CLIFFS:
            issues.append(f"war3map.w3e 包含未核验悬崖: {c}")

    mx, my = w3e["mx"], w3e["my"]
    cells = w3e["cells"]
    ox, oy = w3e["ox"], w3e["oy"]
    ts = float(bp["grid"]["tile_size"])
    perim = int(bp["cliffs"]["perimeter_rings"])
    bastions = bp["cliffs"]["bastions"]

    # 1. W3E 严格对称与安全悬崖检查
    for iy in range(my):
        wy = oy + iy * ts
        for ix in range(mx // 2 + 1):
            ix_m = mx - 1 - ix
            c1 = cells[iy * mx + ix]
            c2 = cells[iy * mx + ix_m]
            if c1["gt"] != c2["gt"] or c1["layer"] != c2["layer"] or c1["water"] != c2["water"] or c1["blight"] != c2["blight"]:
                issues.append(f"W3E 非对称格子: ({ix},{iy}) vs ({ix_m},{iy})")
                break
            if abs(c1["gh"] - c2["gh"]) > 1:
                issues.append(f"W3E 高度未镜像: ({ix},{iy}) gh={c1['gh']} vs {c2['gh']}")
                break
        if issues:
            break

    for iy in range(my):
        wy = oy + iy * ts
        for ix in range(mx):
            wx = ox + ix * ts
            c = cells[iy * mx + ix]
            if c["ramp"]:
                issues.append(f"W3E 不应启用斜坡旗标: ({ix},{iy})")
                break
            if c["layer"] != 2:
                in_perim = ix <= perim or ix >= mx - 1 - perim or iy <= perim or iy >= my - 1 - perim
                in_bastion = any(abs(wx) >= float(b["x_abs_min"]) and float(b["y_min"]) <= wy <= float(b["y_max"]) for b in bastions)
                if not (in_perim or in_bastion):
                    issues.append(f"W3E 战区内出现非法悬崖层 {c['layer']}: ({wx:.0f},{wy:.0f})")
                    break
        if issues:
            break

    # 2. WPM 校验（对称、无 0x04 禁飞、膨胀 BFS 连通、桥宽、可建塔占比）
    try:
        ww, wh, wpm = decode_wpm(wpm_path.read_bytes())
    except ValueError as exc:
        return issues + [str(exc)]

    if len(shd_path.read_bytes()) != ww * wh:
        issues.append(f"war3map.shd 尺寸不匹配: {len(shd_path.read_bytes())} != {ww * wh}")

    for py in range(wh):
        row_off = py * ww
        for px in range(ww):
            v = wpm[row_off + px]
            if v & WPM_UNFLYABLE:
                issues.append(f"WPM 存在禁飞标记 0x04: ({px},{py})")
                break
            if v != wpm[row_off + (ww - 1 - px)]:
                issues.append(f"WPM 非左右镜像对称: ({px},{py}) vs ({ww - 1 - px},{py})")
                break
        if issues:
            break

    sub_size = ts / 4.0
    # 膨胀 3 格半径（96 码半宽）做大体型英雄/憎恶寻路连通测试
    inflated_ok = bytearray(ww * wh)
    margin = 2  # 5x5 邻域可通行（160 码宽度无阻挡）
    for py in range(margin, wh - margin):
        for px in range(margin, ww - margin):
            ok = True
            for dy in range(-margin, margin + 1):
                base = (py + dy) * ww
                for dx in range(-margin, margin + 1):
                    if wpm[base + px + dx] & WPM_UNWALKABLE:
                        ok = False
                        break
                if not ok:
                    break
            if ok:
                inflated_ok[py * ww + px] = 1

    def world_to_sub(wx: float, wy: float) -> Tuple[int, int]:
        return (
            max(0, min(ww - 1, int(math.floor((wx - ox) / sub_size)))),
            max(0, min(wh - 1, int(math.floor((wy - oy) / sub_size)))),
        )

    hub_lm = next(lm for lm in bp["landmarks"] if lm.get("role") == "hub")
    hx, hy = world_to_sub(float(hub_lm["x"]), float(hub_lm["y"]))
    if not inflated_ok[hy * ww + hx]:
        issues.append(f"枢纽地标 {hub_lm['name']} 附近膨胀寻路不可达")
    else:
        visited = bytearray(ww * wh)
        q = collections.deque([(hx, hy)])
        visited[hy * ww + hx] = 1
        while q:
            cx, cy = q.popleft()
            for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                if 0 <= nx < ww and 0 <= ny < wh:
                    idx = ny * ww + nx
                    if inflated_ok[idx] and not visited[idx]:
                        visited[idx] = 1
                        q.append((nx, ny))

        for lm in bp["landmarks"]:
            if lm.get("role") == "decor":
                continue
            sx, sy = world_to_sub(float(lm["x"]), float(lm["y"]))
            # 允许在点位 3 格内找到可达点（因部分点位于主城基座外沿）
            reached = any(
                0 <= sx + dx < ww and 0 <= sy + dy < wh and visited[(sy + dy) * ww + (sx + dx)]
                for dy in range(-3, 4) for dx in range(-3, 4)
            )
            if not reached:
                issues.append(f"膨胀 BFS 不可达地标: {lm['name']} ({lm['x']},{lm['y']})")

    # 校验三座桥梁实际可通行宽度
    canal_mid_py = int(round((1088.0 - oy) / sub_size))
    for br in bp["canal"]["bridges"]:
        centers = [float(br["x_center"])]
        if br.get("mirror") and abs(float(br["x_center"])) > 1e-6:
            centers.append(-float(br["x_center"]))
        for cx in centers:
            px0 = int(math.floor((cx - float(br["half_width"]) - ox) / sub_size))
            px1 = int(math.floor((cx + float(br["half_width"]) - ox) / sub_size))
            walk_cols = sum(1 for px in range(px0, px1) if not (wpm[canal_mid_py * ww + px] & WPM_UNWALKABLE))
            if walk_cols * sub_size < float(br["half_width"]) * 2.0 - 32.0:
                issues.append(f"桥梁 {br['name']} (x={cx}) 可通行宽度不足: {walk_cols * sub_size:.0f}")

    # 校验主城防御环带（420..1600 码）可建塔比例 >= 25%
    buildable_ring = 0
    total_ring = 0
    for py in range(wh):
        wy = oy + (py + 0.5) * sub_size
        for px in range(ww):
            wx = ox + (px + 0.5) * sub_size
            d = math.hypot(wx - float(hub_lm["x"]), wy - float(hub_lm["y"]))
            if 420.0 <= d <= 1600.0:
                total_ring += 1
                if wpm[py * ww + px] == WPM_BUILDABLE_WALKABLE:
                    buildable_ring += 1
    if total_ring == 0 or (buildable_ring / total_ring) < 0.25:
        issues.append(f"主城防御环带可建塔空间不足 25%: {buildable_ring}/{total_ring}")

    # 3. 装饰物 DOO 白名单、镜像对称与地标净空检查
    try:
        doodads = decode_doo(doo_path.read_bytes())
    except ValueError as exc:
        return issues + [str(exc)]

    by_id: Dict[str, List[Tuple[float, float]]] = {}
    for d in doodads:
        did = d["id"]
        if did not in VERIFIED_DOODADS:
            issues.append(f"war3map.doo 包含未核验装饰物: {did}")
            continue
        vmin, vmax = VERIFIED_DOODADS[did]
        if not (vmin <= d["var"] <= vmax):
            issues.append(f"war3map.doo {did} var={d['var']} 超出安全范围 {vmin}..{vmax}")
        by_id.setdefault(did, []).append((d["x"], d["y"]))
        for lm in bp["landmarks"]:
            if math.hypot(d["x"] - float(lm["x"]), d["y"] - float(lm["y"])) < float(lm["clearance"]):
                issues.append(f"装饰物 {did} ({d['x']:.0f},{d['y']:.0f}) 侵入地标 {lm['name']} 净空")

    for did, pts in by_id.items():
        for x, y in pts:
            if abs(x) <= 1.0:
                continue
            if not any(abs(ox_ - (-x)) <= 1.5 and abs(oy_ - y) <= 1.5 for ox_, oy_ in pts):
                issues.append(f"装饰物 {did} ({x:.1f},{y:.1f}) 缺少镜像对称项")
                break

    # 4. 校验 W3R 保留原 5 个区域名称
    w3r_raw = w3r_path.read_bytes()
    if len(w3r_raw) < 8:
        issues.append("war3map.w3r 文件损坏")
    else:
        for req_name in ("zone_core_base", "zone_enemy_fort", "zone_lane_west", "zone_lane_mid", "zone_lane_east"):
            if req_name.encode("utf-8") not in w3r_raw:
                issues.append(f"war3map.w3r 缺少必需区域: {req_name}")

    # 5. 纯标准库校验 war3mapMap.blp BLP1 JPEG 合法性
    blp_raw = minimap_path.read_bytes()
    if len(blp_raw) < 160 or blp_raw[:4] != b"BLP1":
        issues.append("war3mapMap.blp 不是有效 BLP1 文件")
    else:
        comp, flags, bw, bh, ptype, sub = struct.unpack_from("<6I", blp_raw, 4)
        off0 = struct.unpack_from("<I", blp_raw, 28)[0]
        sz0 = struct.unpack_from("<I", blp_raw, 92)[0]
        if (bw, bh) != (256, 256) or comp != 0:
            issues.append(f"war3mapMap.blp 尺寸或编码异常: {bw}x{bh} comp={comp}")
        elif off0 + sz0 > len(blp_raw) or blp_raw[160:162] != b"\xff\xd8" or blp_raw[off0 + sz0 - 2:off0 + sz0] != b"\xff\xd9":
            issues.append("war3mapMap.blp JPEG 头部或 mip0 标记无效")

    return issues


def render_terrain_image(t: Dict[str, Any], size: int = 1024, annotate: bool = True):
    """按需懒加载 Pillow 绘制高清地形鸟瞰图或 256x256 小地图。"""
    from PIL import Image, ImageDraw

    mx, my = t["mx"], t["my"]
    cells = mx - 1
    ox, oy, ts = t["ox"], t["oy"], t["ts"]
    span = cells * ts
    gtiles = t["ground_tiles"]
    wpm = t["wpm"]
    shd = t["shd"]
    ww, wh = t["wpm_w"], t["wpm_h"]

    # 逐像素（基于 208x208 精细网格采样再放大）渲染底图
    base_img = Image.new("RGB", (ww, wh))
    px_data = base_img.load()
    for py in range(wh):
        iy_img = wh - 1 - py  # 北(+Y)在上
        wy = oy + (py + 0.5) * (ts / 4.0)
        fy = max(0.0, min(float(cells), (wy - oy) / ts))
        cy = min(cells - 1, int(fy))
        ty = fy - cy
        for px in range(ww):
            wx = ox + (px + 0.5) * (ts / 4.0)
            fx = max(0.0, min(float(cells), (wx - ox) / ts))
            cx = min(cells - 1, int(fx))
            tx = fx - cx

            # 邻近顶点地砖
            ix_n = min(cells, int(round(fx)))
            iy_n = min(cells, int(round(fy)))
            tname = gtiles[t["gt"][iy_n][ix_n]]
            r, g, b = TILE_COLORS.get(tname, (90, 110, 70))

            # 荒芜紫灰染色
            if t["blight"][iy_n][ix_n]:
                r = int(r * 0.62 + 34)
                g = int(g * 0.54 + 26)
                b = int(b * 0.72 + 44)

            # 水面染色
            if (wpm[py * ww + px] & WPM_UNWALKABLE) and t["water"][iy_n][ix_n] and t["layer"][iy_n][ix_n] == 2:
                r, g, b = 36, 98, 148

            # 悬崖边缘明暗坡度
            if t["layer"][iy_n][ix_n] >= 3:
                r = int(r * 0.78)
                g = int(g * 0.76)
                b = int(b * 0.80)
            else:
                # 基于世界高度差做立体法线明暗
                zx0 = t["world_z"][cy][cx]
                zx1 = t["world_z"][cy][cx + 1]
                zy1 = t["world_z"][cy + 1][cx]
                slope_shade = max(-0.22, min(0.22, ((zx0 - zx1) + (zy1 - zx0)) * 0.0025))
                mul = 1.0 + slope_shade
                r = max(0, min(255, int(r * mul)))
                g = max(0, min(255, int(g * mul)))
                b = max(0, min(255, int(b * mul)))

            # 烘焙阴影叠加
            if shd[py * ww + px] > 0:
                r = int(r * 0.72)
                g = int(g * 0.74)
                b = int(b * 0.80)

            px_data[px, iy_img] = (r, g, b)

    img = base_img.resize((size, size), Image.Resampling.BILINEAR)
    draw = ImageDraw.Draw(img, "RGBA")

    def to_px(wx: float, wy: float) -> Tuple[float, float]:
        return ((wx - ox) / span) * size, (1.0 - (wy - oy) / span) * size

    # 装饰物绘制
    for d in t["doodads"]:
        x, y = to_px(d["x"], d["y"])
        did = d["id"]
        if did == "LTlt":
            rad = max(2, int(size / 145))
            draw.ellipse((x - rad, y - rad, x + rad, y + rad), fill=(26, 72, 34, 220))
        elif did == "YTst":
            rad = max(2, int(size / 150))
            draw.ellipse((x - rad, y - rad, x + rad, y + rad), fill=(48, 118, 48, 230))
        elif did == "YTft":
            rad = max(2, int(size / 150))
            draw.ellipse((x - rad, y - rad, x + rad, y + rad), fill=(214, 152, 46, 235))
        elif did == "YOlp":
            rad = max(2, int(size / 260))
            draw.ellipse((x - rad - 2, y - rad - 2, x + rad + 2, y + rad + 2), fill=(255, 210, 90, 95))
            draw.ellipse((x - rad, y - rad, x + rad, y + rad), fill=(255, 240, 150, 255))
        elif did == "LRrk":
            rad = max(2, int(size / 180))
            draw.rectangle((x - rad, y - rad, x + rad, y + rad), fill=(115, 118, 124, 230))
        elif did == "YPbs":
            rad = max(1, int(size / 260))
            draw.ellipse((x - rad, y - rad, x + rad, y + rad), fill=(56, 138, 56, 200))
        elif did == "ZPfw":
            rad = max(1, int(size / 300))
            draw.ellipse((x - rad, y - rad, x + rad, y + rad), fill=(240, 200, 90, 210))
        elif did == "LPfp":
            rad = max(1, int(size / 260))
            draw.ellipse((x - rad, y - rad, x + rad, y + rad), fill=(88, 150, 82, 200))

    if annotate:
        # 优先使用系统 CJK 字体避免预览图中文变成方块；找不到则退回 ASCII 标签
        from PIL import ImageFont
        font = None
        for fp in (
            "/System/Library/Fonts/PingFang.ttc",
            "/System/Library/Fonts/STHeiti Light.ttc",
            "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
        ):
            if Path(fp).is_file():
                try:
                    font = ImageFont.truetype(fp, max(10, int(size / 80)))
                    break
                except OSError:
                    pass
        # 对称轴参考线与地标标注
        cx_line = size * 0.5
        draw.line([(cx_line, 0), (cx_line, size)], fill=(255, 235, 120, 70), width=1)
        for lm in t["blueprint"]["landmarks"]:
            lx, ly = to_px(float(lm["x"]), float(lm["y"]))
            r_px = (float(lm["clearance"]) / span) * size
            draw.ellipse((lx - r_px, ly - r_px, lx + r_px, ly + r_px), outline=(255, 220, 90, 110), width=1)
            draw.ellipse((lx - 4, ly - 4, lx + 4, ly + 4), fill=(255, 230, 110, 240), outline=(20, 20, 20, 255))
            label = lm["name"] if font is not None else lm["name"].encode("ascii", "ignore").decode("ascii").strip() or "Node"
            draw.text((lx + 6, ly - 6), label, fill=(255, 248, 220, 245), font=font)

    return img


def render_diagnostic_image(t: Dict[str, Any], out_path: Path) -> None:
    """生成 2x2 诊断拼图：成品预览 / 高度阶梯 / WPM 通行与建塔 / 对称与区域边界。"""
    from PIL import Image, ImageDraw

    cell_sz = 512
    sheet = Image.new("RGB", (cell_sz * 2, cell_sz * 2), (18, 20, 24))
    p1 = render_terrain_image(t, size=cell_sz, annotate=False)

    # Panel 2: 高程热力图
    mx, my = t["mx"], t["my"]
    p2_raw = Image.new("RGB", (mx, my))
    p2_px = p2_raw.load()
    for iy in range(my):
        for ix in range(mx):
            z = t["world_z"][iy][ix]
            norm = max(0.0, min(1.0, (z - 96.0) / 360.0))
            c = (int(40 + 200 * norm), int(70 + 150 * (1.0 - abs(norm - 0.5) * 2.0)), int(190 * (1.0 - norm) + 40))
            p2_px[ix, my - 1 - iy] = c
    p2 = p2_raw.resize((cell_sz, cell_sz), Image.Resampling.NEAREST)

    # Panel 3: WPM 通行与可建塔掩码
    ww, wh = t["wpm_w"], t["wpm_h"]
    wpm = t["wpm"]
    p3_raw = Image.new("RGB", (ww, wh))
    p3_px = p3_raw.load()
    for py in range(wh):
        for px in range(ww):
            v = wpm[py * ww + px]
            if v & WPM_UNWALKABLE:
                col = (185, 58, 58)
            elif v & WPM_UNBUILDABLE:
                col = (95, 145, 210)
            else:
                col = (72, 175, 92)
            p3_px[px, wh - 1 - py] = col
    p3 = p3_raw.resize((cell_sz, cell_sz), Image.Resampling.NEAREST)

    # Panel 4: 区域边界 + 地标净空 + 对称中轴
    p4 = render_terrain_image(t, size=cell_sz, annotate=True)
    d4 = ImageDraw.Draw(p4, "RGBA")
    ox, oy = t["ox"], t["oy"]
    span = (mx - 1) * t["ts"]
    for r in t["regions"]:
        l, b, ri, top = r["bounds"]
        x0 = ((l - ox) / span) * cell_sz
        x1 = ((ri - ox) / span) * cell_sz
        y0 = (1.0 - (top - oy) / span) * cell_sz
        y1 = (1.0 - (b - oy) / span) * cell_sz
        cr, cg, cb, _ = r.get("color", [120, 200, 255, 255])
        d4.rectangle((x0, y0, x1, y1), outline=(cr, cg, cb, 220), width=2)

    sheet.paste(p1, (0, 0))
    sheet.paste(p2, (cell_sz, 0))
    sheet.paste(p3, (0, cell_sz))
    sheet.paste(p4, (cell_sz, cell_sz))

    ds = ImageDraw.Draw(sheet, "RGBA")
    titles = [
        (12, 10, "1. Exquisite Citadel Terrain + Shadows"),
        (cell_sz + 12, 10, "2. Elevation & Canal Depth"),
        (12, cell_sz + 10, "3. WPM Pathing (Green=Buildable, Blue=Road, Red=Blocked)"),
        (cell_sz + 12, cell_sz + 10, "4. W3R Regions, Mirror Axis & Landmarks"),
    ]
    for tx, ty, label in titles:
        ds.rectangle((tx - 4, ty - 2, tx + len(label) * 7 + 8, ty + 16), fill=(12, 14, 18, 190))
        ds.text((tx, ty), label, fill=(255, 240, 180, 255))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path)


def generate_designer_html(bp: Dict[str, Any], out_path: Path) -> None:
    """生成纯静态自包含交互式地形设计器（无需后台服务，浏览器打开即用）。"""
    bp_json = json.dumps(bp, ensure_ascii=False, indent=2)
    colors_json = json.dumps(TILE_COLORS, ensure_ascii=False)
    html = f"""<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8" />
<title>烈阳守望 · 对称地形设计器</title>
<style>
  :root {{ --bg: #0f131a; --panel: #171d27; --border: #2c374b; --gold: #f0c96b; --text: #e6ecf5; --muted: #93a1b8; }}
  * {{ box-sizing: border-box; }}
  body {{ margin: 0; font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", "Segoe UI", sans-serif; background: var(--bg); color: var(--text); display: grid; grid-template-columns: 360px 1fr; height: 100vh; overflow: hidden; }}
  aside {{ background: var(--panel); border-right: 1px solid var(--border); display: flex; flex-direction: column; padding: 14px; gap: 10px; overflow: hidden; }}
  h1 {{ margin: 0; font-size: 16px; color: var(--gold); letter-spacing: 0.5px; }}
  .sub {{ font-size: 12px; color: var(--muted); line-height: 1.4; }}
  .toggles {{ display: grid; grid-template-columns: 1fr 1fr; gap: 6px; font-size: 12px; background: #11161f; padding: 8px; border-radius: 6px; border: 1px solid var(--border); }}
  .toggles label {{ display: flex; align-items: center; gap: 6px; cursor: pointer; }}
  .btns {{ display: flex; gap: 8px; flex-wrap: wrap; }}
  button {{ background: #263142; color: var(--text); border: 1px solid #3c4b66; border-radius: 6px; padding: 6px 10px; font-size: 12px; cursor: pointer; }}
  button.primary {{ background: #6b5320; border-color: var(--gold); color: #fff5d6; }}
  textarea {{ flex: 1; width: 100%; background: #0c1016; color: #c7d4ea; border: 1px solid var(--border); border-radius: 6px; padding: 8px; font-family: ui-monospace, SFMono-Regular, Menlo, monospace; font-size: 11px; resize: none; }}
  main {{ position: relative; display: flex; flex-direction: column; align-items: center; justify-content: center; padding: 16px; background: radial-gradient(circle at center, #18202c 0%, #0d1016 100%); }}
  canvas {{ max-width: calc(100vh - 80px); max-height: calc(100vh - 80px); width: 100%; height: auto; aspect-ratio: 1 / 1; border: 1px solid #3a465c; border-radius: 8px; box-shadow: 0 18px 48px rgba(0,0,0,0.55); cursor: crosshair; }}
  .hud {{ margin-top: 10px; font-size: 12px; color: var(--gold); background: rgba(16, 20, 28, 0.85); border: 1px solid var(--border); padding: 6px 12px; border-radius: 999px; }}
  .err {{ color: #ff7a7a; font-size: 12px; min-height: 16px; }}
</style>
</head>
<body>
<aside>
  <h1>烈阳守望 · 对称地形设计器</h1>
  <div class="sub">编辑下方蓝图 JSON 后点「应用预览」即可实时查看对称地貌、运河石桥、可建塔区与地标净空；导出 JSON 替换 <code>docs/terrain/blueprint_sunwatch_symmetric.json</code> 后运行 <code>python3 docs/py/terrain_designer.py --bake --preview</code> 烘焙。</div>
  <div class="toggles">
    <label><input type="checkbox" id="lyTerrain" checked /> 12 槽地砖</label>
    <label><input type="checkbox" id="lyCanal" checked /> 运河与三桥</label>
    <label><input type="checkbox" id="lyBlight" checked /> 北境荒芜</label>
    <label><input type="checkbox" id="lyDoodads" checked /> 镜像装饰物</label>
    <label><input type="checkbox" id="lyRegions" checked /> W3R 区域框</label>
    <label><input type="checkbox" id="lyLandmarks" checked /> 玩法地标与净空</label>
    <label><input type="checkbox" id="lyAxis" checked /> X=0 对称轴</label>
  </div>
  <div class="btns">
    <button class="primary" id="btnApply">应用预览</button>
    <button id="btnReset">重置蓝图</button>
    <button id="btnDownload">导出 JSON</button>
  </div>
  <div class="err" id="errBox"></div>
  <textarea id="jsonInput" spellcheck="false"></textarea>
</aside>
<main>
  <canvas id="mapCanvas" width="832" height="832"></canvas>
  <div class="hud" id="hoverHud">移动鼠标查看世界坐标、地砖、水体、悬崖与最近地标</div>
</main>
<script>
const INITIAL_BP = {bp_json};
const TILE_COLORS = {colors_json};
const canvas = document.getElementById('mapCanvas');
const ctx = canvas.getContext('2d');
const jsonInput = document.getElementById('jsonInput');
const errBox = document.getElementById('errBox');
const hoverHud = document.getElementById('hoverHud');
let currentBp = structuredClone(INITIAL_BP);
jsonInput.value = JSON.stringify(currentBp, null, 2);

function distSeg(px, py, x1, y1, x2, y2) {{
  const dx = x2 - x1, dy = y2 - y1, l2 = dx*dx + dy*dy;
  if (l2 < 1e-6) return Math.hypot(px - x1, py - y1);
  const t = Math.max(0, Math.min(1, ((px - x1)*dx + (py - y1)*dy) / l2));
  return Math.hypot(px - (x1 + t*dx), py - (y1 + t*dy));
}}
function signedDist(s, x, y, grid) {{
  if (s.shape === 'full') return -9999;
  if (s.shape === 'perimeter_band') return (grid.cells * grid.tile_size * 0.5 - s.inner_offset) - Math.max(Math.abs(x), Math.abs(y));
  if (s.shape === 'rect') return Math.max(Math.abs(x - s.cx) - s.hx, Math.abs(y - s.cy) - s.hy);
  if (s.shape === 'circle') return Math.hypot(x - s.cx, y - s.cy) - s.radius;
  if (s.shape === 'octagon') {{ const dx = Math.abs(x - s.cx), dy = Math.abs(y - s.cy); return Math.max(dx, dy, (dx + dy) * 0.7071) - s.radius; }}
  if (s.shape === 'capsule') return distSeg(x, y, s.x1, s.y1, s.x2, s.y2) - s.radius;
  return 9999;
}}
function expandMirror(list) {{
  const out = [];
  for (const s of list) {{
    out.push(s);
    if (s.mirror) {{
      const m = Object.assign({{}}, s);
      if ('cx' in m) m.cx = -m.cx;
      if ('x1' in m) m.x1 = -m.x1;
      if ('x2' in m) m.x2 = -m.x2;
      out.push(m);
    }}
  }}
  return out;
}}
function bridgeAt(bp, x, y) {{
  for (const br of bp.canal.bridges) {{
    const cs = br.mirror && Math.abs(br.x_center) > 1e-6 ? [br.x_center, -br.x_center] : [br.x_center];
    for (const cx of cs) {{
      if (Math.abs(x - cx) <= br.half_width && y >= br.y_min && y <= br.y_max) return br;
    }}
  }}
  return null;
}}
function render() {{
  const bp = currentBp, g = bp.grid, cells = g.cells, mx = cells + 1, ts = g.tile_size;
  const ox = g.origin[0], oy = g.origin[1], span = cells * ts;
  const layers = expandMirror(bp.tile_layers);
  const step = canvas.width / cells;
  ctx.fillStyle = '#0e1218';
  ctx.fillRect(0, 0, canvas.width, canvas.height);

  for (let iy = 0; iy < cells; iy++) {{
    const wy = oy + (iy + 0.5) * ts;
    for (let ix = 0; ix < cells; ix++) {{
      const wx = ox + (ix + 0.5) * ts;
      const inPerim = ix < bp.cliffs.perimeter_rings || ix >= cells - bp.cliffs.perimeter_rings || iy < bp.cliffs.perimeter_rings || iy >= cells - bp.cliffs.perimeter_rings;
      const inBast = bp.cliffs.bastions.some(b => Math.abs(wx) >= b.x_abs_min && wy >= b.y_min && wy <= b.y_max);
      const isCliff = inPerim || inBast;
      const br = bridgeAt(bp, wx, wy);
      let tile = g.ground_tiles[0];
      if (document.getElementById('lyTerrain').checked) {{
        for (const lyr of layers) {{
          if (lyr.exclude_bridges && br) continue;
          if (signedDist(lyr, wx, wy, g) <= 0) tile = lyr.tile;
        }}
        if (br && document.getElementById('lyCanal').checked) {{
          const cs = br.mirror && Math.abs(br.x_center) > 1e-6 ? [br.x_center, -br.x_center] : [br.x_center];
          const cx = cs.reduce((a, b) => Math.abs(wx - a) < Math.abs(wx - b) ? a : b);
          const dx = Math.abs(wx - cx);
          tile = dx <= br.axis_half_width ? br.axis_tile : (dx >= br.half_width - br.curb_width ? br.curb_tile : br.deck_tile);
        }}
      }}
      let [r, gr, b] = TILE_COLORS[tile] || [80, 110, 70];
      if (document.getElementById('lyBlight').checked && (wy >= bp.blight.y_full || (wy >= bp.blight.y_edge && Math.abs(wx) <= 768) || (wy >= bp.blight.flank_y_min && Math.abs(wx) >= bp.blight.flank_x_abs_min))) {{
        r = Math.round(r * 0.62 + 34); gr = Math.round(gr * 0.54 + 26); b = Math.round(b * 0.72 + 44);
      }}
      if (document.getElementById('lyCanal').checked && !br && !isCliff && wy >= bp.canal.water_y_min && wy <= bp.canal.water_y_max) {{
        r = 36; gr = 98; b = 148;
      }}
      if (isCliff) {{ r = Math.round(r * 0.68); gr = Math.round(gr * 0.66); b = Math.round(b * 0.70); }}
      ctx.fillStyle = `rgb(${{r}},${{gr}},${{b}})`;
      ctx.fillRect(ix * step, canvas.height - (iy + 1) * step, step + 0.6, step + 0.6);
    }}
  }}
  const toPx = (wx, wy) => [((wx - ox) / span) * canvas.width, (1 - (wy - oy) / span) * canvas.height];

  if (document.getElementById('lyDoodads').checked) {{
    const pts = [];
    for (const grp of bp.doodad_groups) {{
      if (grp.kind === 'explicit_mirrored') {{
        for (const p of grp.points) {{
          pts.push([grp.id, p.x, p.y]);
          if (Math.abs(p.x) > 1) pts.push([grp.id, -p.x, p.y]);
        }}
      }}
    }}
    for (const [id, x, y] of pts) {{
      const [px, py] = toPx(x, y);
      ctx.beginPath();
      ctx.arc(px, py, id === 'YOlp' ? 3 : 5, 0, Math.PI * 2);
      ctx.fillStyle = id === 'YTft' ? '#e5a238' : id === 'YOlp' ? '#fff08a' : id === 'YTst' ? '#3f9c46' : id === 'ZPfw' ? '#f5cf6e' : '#3a6e42';
      ctx.fill();
    }}
  }}
  if (document.getElementById('lyRegions').checked) {{
    for (const rg of bp.regions) {{
      const [l, b, ri, t] = rg.bounds;
      const [x0, y0] = toPx(l, t), [x1, y1] = toPx(ri, b);
      ctx.strokeStyle = `rgba(${{rg.color[0]}},${{rg.color[1]}},${{rg.color[2]}},0.75)`;
      ctx.lineWidth = 1.5;
      ctx.strokeRect(x0, y0, x1 - x0, y1 - y0);
    }}
  }}
  if (document.getElementById('lyLandmarks').checked) {{
    ctx.font = '11px sans-serif';
    for (const lm of bp.landmarks) {{
      const [px, py] = toPx(lm.x, lm.y);
      const rp = (lm.clearance / span) * canvas.width;
      ctx.beginPath(); ctx.arc(px, py, rp, 0, Math.PI * 2);
      ctx.strokeStyle = 'rgba(255, 224, 102, 0.55)'; ctx.lineWidth = 1; ctx.stroke();
      ctx.beginPath(); ctx.arc(px, py, 3.5, 0, Math.PI * 2);
      ctx.fillStyle = '#ffe373'; ctx.fill();
      ctx.fillStyle = '#fff5cf'; ctx.fillText(lm.name, px + 6, py + 3);
    }}
  }}
  if (document.getElementById('lyAxis').checked) {{
    ctx.beginPath(); ctx.moveTo(canvas.width / 2, 0); ctx.lineTo(canvas.width / 2, canvas.height);
    ctx.strokeStyle = 'rgba(255, 230, 120, 0.45)'; ctx.setLineDash([6, 4]); ctx.stroke(); ctx.setLineDash([]);
  }}
}}
canvas.addEventListener('mousemove', (ev) => {{
  const rect = canvas.getBoundingClientRect();
  const g = currentBp.grid, span = g.cells * g.tile_size;
  const wx = g.origin[0] + ((ev.clientX - rect.left) / rect.width) * span;
  const wy = g.origin[1] + (1 - (ev.clientY - rect.top) / rect.height) * span;
  let near = ''; let best = 1e9;
  for (const lm of currentBp.landmarks) {{
    const d = Math.hypot(wx - lm.x, wy - lm.y);
    if (d < best) {{ best = d; near = `${{lm.name}} (${{Math.round(d)}}码)`; }}
  }}
  hoverHud.textContent = `世界坐标 X=${{Math.round(wx)}}, Y=${{Math.round(wy)}} | 最近地标: ${{near}}`;
}});
document.querySelectorAll('.toggles input').forEach(el => el.addEventListener('change', render));
document.getElementById('btnApply').addEventListener('click', () => {{
  try {{ currentBp = JSON.parse(jsonInput.value); errBox.textContent = ''; render(); }}
  catch (e) {{ errBox.textContent = 'JSON 解析失败: ' + e.message; }}
}});
document.getElementById('btnReset').addEventListener('click', () => {{
  currentBp = structuredClone(INITIAL_BP);
  jsonInput.value = JSON.stringify(currentBp, null, 2);
  errBox.textContent = ''; render();
}});
document.getElementById('btnDownload').addEventListener('click', () => {{
  const blob = new Blob([jsonInput.value], {{ type: 'application/json' }});
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = 'blueprint_sunwatch_symmetric.json';
  a.click();
}});
render();
</script>
</body>
</html>
"""
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(html, encoding="utf-8")


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(description="烈阳守望对称地形设计器与离线烘焙器")
    parser.add_argument("--blueprint", type=Path, default=DEFAULT_BLUEPRINT)
    parser.add_argument("--map-dir", type=Path, default=ROOT / "map" / "map")
    parser.add_argument("--minimap-out", type=Path, default=ROOT / "map" / "resource" / "war3mapMap.blp")
    parser.add_argument("--bake", action="store_true", help="烘焙 war3map.{w3e,wpm,w3r,doo,shd} 与小地图")
    parser.add_argument("--skip-minimap", action="store_true", help="跳过 war3mapMap.blp 编码")
    parser.add_argument("--preview", action="store_true", help="输出高分辨率地形与诊断预览 PNG")
    parser.add_argument("--designer-html", action="store_true", help="生成交互式浏览器设计器 HTML")
    parser.add_argument("--verify-only", action="store_true", help="纯标准库只读校验对称性、寻路、净空与小地图")
    args = parser.parse_args(argv)

    if not (args.bake or args.preview or args.designer_html or args.verify_only):
        parser.print_help()
        return 0

    bp = load_blueprint(args.blueprint)

    if args.designer_html:
        generate_designer_html(bp, DEFAULT_DESIGNER_HTML)
        print(f"[OK] 生成交互式设计器: {DEFAULT_DESIGNER_HTML.relative_to(ROOT)}")

    computed = None
    if args.bake or args.preview:
        computed = compute_terrain(bp)

    if args.bake and computed is not None:
        args.map_dir.mkdir(parents=True, exist_ok=True)
        (args.map_dir / "war3map.w3e").write_bytes(encode_w3e(computed))
        (args.map_dir / "war3map.wpm").write_bytes(encode_wpm(computed))
        (args.map_dir / "war3map.doo").write_bytes(encode_doo(computed))
        (args.map_dir / "war3map.w3r").write_bytes(encode_w3r(computed))
        (args.map_dir / "war3map.shd").write_bytes(computed["shd"])
        print(f"[OK] 已烘焙 w3e/wpm/doo/w3r/shd（装饰物 {len(computed['doodads'])} 个）-> {args.map_dir.relative_to(ROOT)}")

        if not args.skip_minimap:
            sys.path.insert(0, str(ROOT / "docs" / "py"))
            import war3_art_lib

            mm_img = render_terrain_image(computed, size=256, annotate=False)
            blp_bytes = war3_art_lib.encode_blp1_jpeg(mm_img, quality=78, has_alpha=False)
            args.minimap_out.parent.mkdir(parents=True, exist_ok=True)
            args.minimap_out.write_bytes(blp_bytes)
            war3_art_lib.decode_and_verify_blp1(args.minimap_out, mm_img)
            print(f"[OK] 已生成高清小地图 BLP1 -> {args.minimap_out.relative_to(ROOT)}")

    if args.preview and computed is not None:
        render_terrain_image(computed, size=1024, annotate=True).save(DEFAULT_PREVIEW_PNG)
        render_diagnostic_image(computed, DEFAULT_DIAG_PNG)
        print(f"[OK] 已输出预览图: {DEFAULT_PREVIEW_PNG.relative_to(ROOT)} 与 {DEFAULT_DIAG_PNG.relative_to(ROOT)}")

    if args.verify_only:
        issues = audit_terrain(args.map_dir, args.minimap_out, args.blueprint)
        if issues:
            print("[FAIL] 地形校验未通过：\n" + "\n".join(issues), file=sys.stderr)
            return 1
        print("[OK] 地形对称性、寻路连通、地标净空与小地图校验全部通过。")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
