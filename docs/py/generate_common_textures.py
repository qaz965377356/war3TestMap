#!/usr/bin/env python3
"""生成通用素材库 8 张共享纹理 BLP1：
- 2 张 256x256 不透明实体图集（CommonEquipAtlas, CommonShopAtlas）
- 6 张 Additive 黑底预乘特效纹理（CommonSlashArc, CommonShockRing, CommonSpellRune, CommonFlameWave, CommonFrostShard, CommonSpark）
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path
from typing import Tuple

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common_library_manifest import ART_DIR, LIB_ROOT, TEXTURE_SPECS
from war3_art_lib import (
    decode_and_verify_blp1,
    premultiply_additive,
    quantize_rgb_keep_alpha,
    write_and_verify_blp,
)


def _hash2(ix: int, iy: int, seed: int) -> float:
    n = (ix * 374761393 + iy * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / 16777215.0


def _vnoise(x: float, y: float, seed: int) -> float:
    ix, iy = math.floor(x), math.floor(y)
    fx, fy = x - ix, y - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)
    a = _hash2(ix, iy, seed)
    b = _hash2(ix + 1, iy, seed)
    c = _hash2(ix, iy + 1, seed)
    d = _hash2(ix + 1, iy + 1, seed)
    return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy


def _fbm(x: float, y: float, seed: int, octaves: int = 4) -> float:
    val, amp, freq, norm = 0.0, 0.5, 1.0, 0.0
    for o in range(octaves):
        val += amp * _vnoise(x * freq, y * freq, seed + o * 17)
        norm += amp
        amp *= 0.5
        freq *= 2.04
    return val / max(1e-6, norm)


def _lerp(c0: Tuple[int, int, int], c1: Tuple[int, int, int], k: float) -> Tuple[int, int, int]:
    k = max(0.0, min(1.0, k))
    return (
        int(c0[0] + (c1[0] - c0[0]) * k),
        int(c0[1] + (c1[1] - c0[1]) * k),
        int(c0[2] + (c1[2] - c0[2]) * k),
    )


def _ramp3(t: float, c0: Tuple[int, int, int], c1: Tuple[int, int, int], c2: Tuple[int, int, int]) -> Tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    if t < 0.55:
        return _lerp(c0, c1, t / 0.55)
    return _lerp(c1, c2, (t - 0.55) / 0.45)


def _fill_tile(img: Image.Image, gx: int, gy: int, tile: int, fn) -> None:
    px = img.load()
    x0, y0 = gx * tile, gy * tile
    for ly in range(tile):
        v = ly / (tile - 1)
        for lx in range(tile):
            u = lx / (tile - 1)
            r, g, b = fn(u, v, lx, ly)
            px[x0 + lx, y0 + ly] = (
                max(0, min(255, int(r))),
                max(0, min(255, int(g))),
                max(0, min(255, int(b))),
                255,
            )


def _draw_equip_atlas() -> Image.Image:
    """256x256 4x4 实体装备材质图集（UV 左上(0,0)->右下(1,1), Blender v 轴向上）。
    网格布局 (col 0..3 从左到右, row 0..3 从上到下):
    row 0: [0] 冷钢剑刃  [1] 暗铁锻面  [2] 鎏金浮雕  [3] 棕色缠革
    row 1: [0] 橡木箱板  [1] 蓝魔宝石  [2] 红熔宝石  [3] 烈阳盾纹
    row 2: [0] 深色青铜  [1] 银白刃锋  [2] 黑曜石纹  [3] 翡翠符纹
    row 3: [0] 暖金锁扣  [1] 红绒布垫  [2] 蓝钢甲片  [3] 古旧羊皮
    """
    img = Image.new("RGBA", (256, 256), (30, 34, 42, 255))
    tile = 64

    def steel_blade(u, v, lx, ly):
        ridge = 1.0 - abs(u - 0.5) * 1.4
        n = _fbm(u * 6, v * 12, 11)
        t = max(0.0, min(1.0, 0.35 + 0.42 * ridge + 0.25 * n))
        return _ramp3(t, (78, 92, 112), (168, 188, 212), (240, 246, 255))

    def dark_iron(u, v, lx, ly):
        n = _fbm(u * 9, v * 9, 23)
        edge = min(u, 1 - u, v, 1 - v)
        bevel = 0.22 if edge < 0.1 else 0.0
        t = max(0.0, min(1.0, 0.20 + 0.55 * n + bevel))
        return _ramp3(t, (36, 40, 48), (78, 84, 96), (138, 146, 160))

    def gold_trim(u, v, lx, ly):
        n = _fbm(u * 8, v * 8, 37)
        band = 0.5 + 0.5 * math.sin(u * math.pi) * math.sin(v * math.pi)
        t = max(0.0, min(1.0, 0.28 + 0.45 * band + 0.28 * n))
        return _ramp3(t, (118, 74, 18), (218, 165, 52), (255, 236, 145))

    def leather_wrap(u, v, lx, ly):
        stripe = abs(math.sin((u * 3.0 + v * 5.0) * math.pi))
        n = _fbm(u * 10, v * 10, 41)
        t = max(0.0, min(1.0, 0.22 + 0.48 * stripe + 0.30 * n))
        return _ramp3(t, (42, 22, 14), (96, 52, 30), (146, 86, 48))

    def oak_plank(u, v, lx, ly):
        grain = 0.5 + 0.5 * math.sin(v * 26.0 + _fbm(u * 4, v * 12, 53) * 4.0)
        seam = 0.15 if (abs(v - 0.33) < 0.035 or abs(v - 0.67) < 0.035) else 1.0
        t = max(0.0, min(1.0, (0.28 + 0.55 * grain) * seam))
        return _ramp3(t, (54, 30, 16), (118, 72, 38), (168, 108, 60))

    def sapphire_gem(u, v, lx, ly):
        d = math.hypot(u - 0.5, v - 0.5)
        facet = max(0.0, 1.0 - d * 1.45)
        spark = max(0.0, 1.0 - math.hypot(u - 0.35, v - 0.32) * 3.2)
        t = min(1.0, 0.25 + 0.60 * facet + 0.55 * spark)
        return _ramp3(t, (18, 48, 130), (45, 148, 245), (205, 246, 255))

    def ruby_gem(u, v, lx, ly):
        d = math.hypot(u - 0.5, v - 0.5)
        facet = max(0.0, 1.0 - d * 1.45)
        spark = max(0.0, 1.0 - math.hypot(u - 0.35, v - 0.32) * 3.2)
        t = min(1.0, 0.25 + 0.60 * facet + 0.55 * spark)
        return _ramp3(t, (85, 10, 18), (218, 36, 48), (255, 198, 160))

    def sun_shield(u, v, lx, ly):
        du, dv = u - 0.5, v - 0.5
        r = math.hypot(du, dv)
        ang = math.atan2(dv, du)
        rays = 0.5 + 0.5 * math.cos(ang * 8.0)
        if r < 0.22:
            return _ramp3(1.0 - r / 0.22, (220, 150, 35), (255, 214, 90), (255, 248, 200))
        if r < 0.42:
            return _ramp3(0.35 + 0.55 * rays, (64, 72, 88), (185, 138, 45), (250, 215, 105))
        return _ramp3(_fbm(u * 8, v * 8, 67), (44, 52, 66), (78, 88, 108), (125, 138, 158))

    def bronze(u, v, lx, ly):
        n = _fbm(u * 8, v * 8, 71)
        return _ramp3(0.25 + 0.65 * n, (66, 42, 22), (146, 98, 52), (212, 156, 86))

    def silver_edge(u, v, lx, ly):
        g = 0.5 + 0.5 * math.sin(u * math.pi)
        return _ramp3(0.35 + 0.65 * g, (130, 146, 168), (205, 222, 240), (252, 254, 255))

    def obsidian(u, v, lx, ly):
        n = _fbm(u * 10, v * 10, 83)
        return _ramp3(n, (22, 24, 34), (48, 52, 74), (92, 98, 134))

    def jade(u, v, lx, ly):
        n = _fbm(u * 8, v * 8, 97)
        return _ramp3(0.2 + 0.75 * n, (16, 68, 48), (44, 168, 118), (165, 245, 205))

    def gold_lock(u, v, lx, ly):
        ring = 1.0 - abs(math.hypot(u - 0.5, v - 0.5) - 0.25) * 4.5
        t = max(0.0, min(1.0, 0.35 + 0.55 * max(0.0, ring)))
        return _ramp3(t, (124, 78, 16), (225, 175, 58), (255, 244, 178))

    def velvet_red(u, v, lx, ly):
        n = _fbm(u * 7, v * 7, 109)
        return _ramp3(0.25 + 0.6 * n, (85, 14, 20), (156, 26, 36), (214, 62, 68))

    def cobalt_plate(u, v, lx, ly):
        n = _fbm(u * 8, v * 8, 113)
        return _ramp3(0.2 + 0.7 * n, (28, 46, 82), (62, 102, 158), (138, 182, 228))

    def parchment(u, v, lx, ly):
        n = _fbm(u * 6, v * 6, 127)
        return _ramp3(0.2 + 0.65 * n, (142, 108, 68), (205, 172, 120), (238, 216, 172))

    grid = [
        [steel_blade, dark_iron, gold_trim, leather_wrap],
        [oak_plank, sapphire_gem, ruby_gem, sun_shield],
        [bronze, silver_edge, obsidian, jade],
        [gold_lock, velvet_red, cobalt_plate, parchment],
    ]
    for gy, row in enumerate(grid):
        for gx, fn in enumerate(row):
            _fill_tile(img, gx, gy, tile, fn)
    return img


def _draw_shop_atlas() -> Image.Image:
    """256x256 4x4 商店建筑纹理图集。"""
    img = Image.new("RGBA", (256, 256), (40, 36, 32, 255))
    tile = 64

    def weathered_wood(u, v, lx, ly):
        grain = 0.5 + 0.5 * math.sin(v * 24.0 + _fbm(u * 5, v * 10, 211) * 4.5)
        seam = 0.25 if abs(v - 0.5) < 0.04 else 1.0
        return _ramp3((0.25 + 0.55 * grain) * seam, (52, 34, 20), (108, 72, 42), (154, 108, 66))

    def masonry_stone(u, v, lx, ly):
        row_idx = int(v * 3.0)
        offset = 0.5 if (row_idx % 2) else 0.0
        brick_u = (u * 2.0 + offset) % 1.0
        brick_v = (v * 3.0) % 1.0
        mortar = (brick_u < 0.07 or brick_u > 0.93 or brick_v < 0.09 or brick_v > 0.91)
        n = _fbm(u * 10, v * 10, 223)
        if mortar:
            return _lerp((42, 46, 52), (62, 66, 74), n)
        return _ramp3(0.25 + 0.65 * n, (76, 82, 92), (122, 130, 142), (168, 176, 188))

    def tent_red_gold(u, v, lx, ly):
        stripe = int(u * 6.0) % 2
        fold = 0.78 + 0.22 * math.sin(u * math.pi * 6.0)
        n = _fbm(u * 8, v * 8, 229)
        if stripe == 0:
            return _ramp3((0.35 + 0.45 * n) * fold, (108, 18, 20), (186, 36, 32), (228, 78, 56))
        return _ramp3((0.35 + 0.45 * n) * fold, (148, 104, 26), (222, 168, 56), (255, 224, 118))

    def tent_arcane_purple(u, v, lx, ly):
        stripe = int(u * 6.0) % 2
        fold = 0.78 + 0.22 * math.sin(u * math.pi * 6.0)
        n = _fbm(u * 8, v * 8, 233)
        if stripe == 0:
            return _ramp3((0.30 + 0.55 * n) * fold, (46, 22, 78), (98, 48, 162), (156, 98, 226))
        return _ramp3((0.35 + 0.45 * n) * fold, (132, 96, 24), (212, 168, 58), (252, 228, 132))

    def rune_pillar(u, v, lx, ly):
        n = _fbm(u * 9, v * 9, 241)
        band = abs(v - 0.5) < 0.14 and (abs((u * 4.0) % 1.0 - 0.5) < 0.18)
        if band:
            return (105, 218, 255)
        return _ramp3(0.2 + 0.65 * n, (58, 66, 78), (104, 116, 134), (152, 168, 188))

    def lantern_glass(u, v, lx, ly):
        d = math.hypot(u - 0.5, v - 0.5)
        t = max(0.0, min(1.0, 1.0 - d * 1.35))
        return _ramp3(t, (186, 92, 18), (255, 198, 72), (255, 248, 205))

    def potion_red_rack(u, v, lx, ly):
        n = _fbm(u * 6, v * 6, 251)
        return _ramp3(0.35 + 0.55 * n, (130, 18, 28), (235, 48, 58), (255, 175, 155))

    def potion_blue_rack(u, v, lx, ly):
        n = _fbm(u * 6, v * 6, 257)
        return _ramp3(0.35 + 0.55 * n, (16, 62, 148), (42, 156, 245), (185, 244, 255))

    def ember_coal(u, v, lx, ly):
        n = _fbm(u * 10, v * 10, 263)
        return _ramp3(n, (32, 16, 14), (196, 52, 16), (255, 188, 58))

    def dark_slate(u, v, lx, ly):
        n = _fbm(u * 8, v * 8, 269)
        return _ramp3(n, (34, 38, 46), (64, 72, 86), (98, 108, 126))

    def brass(u, v, lx, ly):
        n = _fbm(u * 8, v * 8, 271)
        return _ramp3(0.25 + 0.65 * n, (94, 66, 20), (182, 138, 48), (242, 205, 108))

    def gold_trim(u, v, lx, ly):
        n = _fbm(u * 7, v * 7, 277)
        return _ramp3(0.3 + 0.6 * n, (132, 86, 22), (225, 176, 58), (255, 240, 155))

    grid = [
        [weathered_wood, masonry_stone, tent_red_gold, tent_arcane_purple],
        [rune_pillar, lantern_glass, potion_red_rack, potion_blue_rack],
        [ember_coal, dark_slate, brass, gold_trim],
        [weathered_wood, masonry_stone, dark_slate, gold_trim],
    ]
    for gy, row in enumerate(grid):
        for gx, fn in enumerate(row):
            _fill_tile(img, gx, gy, tile, fn)
    return img


def _draw_slash_arc(size: int = 256) -> Image.Image:
    """锋利月牙流光条带（中性白金，方便 GeosetAnim 染成银青/猩红/金橙）。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    for y in range(size):
        v = 1.0 - y / (size - 1)  # v=1 顶部外刃锋芒，v=0 内尾渐隐
        for x in range(size):
            u = x / (size - 1)
            arc_env = max(0.0, math.sin(u * math.pi)) ** 0.72
            n = _fbm(u * 8.0, v * 6.0, 307, 3)
            # 锋芒集中在 v=0.72..0.92 之间
            edge = math.exp(-((v - 0.80) / 0.14) ** 2)
            tail = max(0.0, (v / 0.80)) ** 1.6 * (0.45 + 0.55 * n) if v <= 0.80 else max(0.0, (1.0 - v) / 0.20)
            energy = min(1.0, arc_env * (edge * 0.95 + tail * 0.52))
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                continue
            r, g, b = _ramp3(energy, (150, 190, 230), (225, 240, 255), (255, 255, 255))
            px[x, y] = (r, g, b, alpha)
    return img


def _draw_shock_ring(size: int = 256) -> Image.Image:
    """径向冲击波纹（顶视平面 UV：外环锐利波峰 + 内侧射线）。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    for y in range(size):
        dy = (y / (size - 1)) * 2.0 - 1.0
        for x in range(size):
            dx = (x / (size - 1)) * 2.0 - 1.0
            r = math.hypot(dx, dy)
            if r > 0.98:
                continue
            ang = math.atan2(dy, dx)
            rays = 0.65 + 0.35 * math.sin(ang * 16.0 + _fbm(dx * 5 + 3, dy * 5 + 3, 401) * 2.5)
            outer_ring = math.exp(-((r - 0.82) / 0.085) ** 2)
            inner_ring = 0.55 * math.exp(-((r - 0.52) / 0.09) ** 2)
            energy = min(1.0, (outer_ring + inner_ring) * rays)
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                continue
            rgb = _ramp3(energy, (180, 200, 225), (236, 244, 255), (255, 255, 255))
            px[x, y] = (*rgb, alpha)
    return img


def _draw_spell_rune(size: int = 256) -> Image.Image:
    """同心法阵与几何符文环（顶视 UV，适应预警圈/护盾/冰阵/掉落底座）。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    cx = cy = size * 0.5
    # 外环与内环
    for rad, w, col in [
        (size * 0.44, 9, (255, 255, 255, 245)),
        (size * 0.35, 4, (220, 232, 255, 195)),
        (size * 0.22, 5, (235, 242, 255, 210)),
    ]:
        draw.ellipse((cx - rad, cy - rad, cx + rad, cy + rad), outline=col, width=w)
    # 12 刻度与正六芒星几何
    for i in range(12):
        a = i * math.tau / 12.0
        r0 = size * 0.35
        r1 = size * 0.44
        draw.line(
            (cx + r0 * math.cos(a), cy + r0 * math.sin(a), cx + r1 * math.cos(a), cy + r1 * math.sin(a)),
            fill=(255, 255, 255, 225),
            width=4,
        )
    for rot in (0.0, math.pi / 3.0):
        pts = [
            (cx + size * 0.34 * math.cos(rot + k * math.tau / 3.0), cy + size * 0.34 * math.sin(rot + k * math.tau / 3.0))
            for k in range(3)
        ]
        draw.polygon(pts, outline=(240, 248, 255, 200), width=4)
    glow = img.filter(ImageFilter.GaussianBlur(radius=3.0))
    out = Image.alpha_composite(glow, img)
    return out


def _draw_flame_wave(size: int = 256) -> Image.Image:
    """竖向烈焰/圣光柱条带（v=0 底座 -> v=1 尖端）。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    for y in range(size):
        v = 1.0 - y / (size - 1)
        for x in range(size):
            u = x / (size - 1)
            u_env = max(0.0, math.sin(u * math.pi)) ** 0.85
            v_env = (max(0.0, math.sin(v * math.pi)) ** 0.78) * (1.0 - 0.30 * v)
            n = _fbm(u * 7.0, v * 9.0, 509, 4)
            core = max(0.0, 1.0 - abs(u - 0.5) / 0.20) * v_env
            energy = min(1.0, u_env * v_env * (0.50 + 0.75 * n) + core * 0.65)
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                continue
            rgb = _ramp3(energy, (175, 195, 225), (235, 244, 255), (255, 255, 255))
            px[x, y] = (*rgb, alpha)
    return img


def _draw_frost_shard(size: int = 256) -> Image.Image:
    """多面棱晶切面条带（用于冰刺/奥术水晶/法杖晶核）。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    for y in range(size):
        v = 1.0 - y / (size - 1)
        for x in range(size):
            u = x / (size - 1)
            u_env = max(0.0, math.sin(u * math.pi)) ** 0.70
            v_env = max(0.0, math.sin(v * math.pi)) ** 0.72
            n = _fbm(u * 8.0, v * 8.0, 601, 3)
            facet = abs(math.sin((u * 4.0 + v * 2.0 + n * 0.35) * math.pi))
            ridge = max(0.0, 1.0 - abs(u - 0.5) / 0.14) * v_env
            energy = min(1.0, u_env * v_env * (0.45 + 0.55 * facet) + ridge * 0.80)
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                continue
            rgb = _ramp3(energy, (125, 200, 255), (195, 238, 255), (255, 255, 255))
            px[x, y] = (*rgb, alpha)
    return img


def _draw_spark(size: int = 128) -> Image.Image:
    """柔和径向火星/星尘粒子贴图。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    for y in range(size):
        dy = (y / (size - 1)) * 2.0 - 1.0
        for x in range(size):
            dx = (x / (size - 1)) * 2.0 - 1.0
            r = math.hypot(dx, dy)
            if r >= 1.0:
                continue
            e = max(0.0, (1.0 - r) ** 2.2)
            core = max(0.0, 1.0 - r / 0.28)
            alpha = int(min(255, (e * 0.85 + core * 0.45) * 255))
            if alpha <= 2:
                continue
            rgb = _ramp3(min(1.0, e + core * 0.4), (190, 210, 235), (242, 248, 255), (255, 255, 255))
            px[x, y] = (*rgb, alpha)
    return img


GENERATORS = {
    "CommonEquipAtlas.blp": _draw_equip_atlas,
    "CommonShopAtlas.blp": _draw_shop_atlas,
    "CommonSlashArc.blp": _draw_slash_arc,
    "CommonShockRing.blp": _draw_shock_ring,
    "CommonSpellRune.blp": _draw_spell_rune,
    "CommonFlameWave.blp": _draw_flame_wave,
    "CommonFrostShard.blp": _draw_frost_shard,
    "CommonSpark.blp": _draw_spark,
}


def verify_all() -> None:
    for name, spec in TEXTURE_SPECS.items():
        blp_path = LIB_ROOT / "common" / "textures" / name
        png_path = ART_DIR / "textures" / "final" / f"{Path(name).stem}.png"
        assert blp_path.is_file(), f"缺少纹理 BLP: {blp_path}"
        assert png_path.is_file(), f"缺少纹理 PNG: {png_path}"
        expected = Image.open(png_path).convert("RGBA")
        decode_and_verify_blp1(blp_path, expected)
        if spec["mode"] == "additive":
            a_min, a_max = expected.getchannel("A").getextrema()
            assert a_min == 0 and a_max > 180, f"{name}: Alpha 异常 ({a_min}, {a_max})"
            for r, g, b, a in expected.getdata():
                if a == 0:
                    assert (r, g, b) == (0, 0, 0), f"{name}: Additive 透明像素非纯黑 ({r},{g},{b})"


def main() -> int:
    parser = argparse.ArgumentParser(description="生成/校验通用素材库共享纹理")
    parser.add_argument("--verify", action="store_true", help="生成后执行解码校验")
    parser.add_argument("--verify-only", action="store_true", help="仅校验既有纹理")
    args = parser.parse_args()

    if args.verify_only:
        verify_all()
        print(f"[OK] 通用纹理校验通过: {len(TEXTURE_SPECS)} 张 BLP1")
        return 0

    final_dir = ART_DIR / "textures" / "final"
    final_dir.mkdir(parents=True, exist_ok=True)
    for name, spec in TEXTURE_SPECS.items():
        target = int(spec["size"])
        mode = str(spec["mode"])
        raw_img = GENERATORS[name]().resize((target, target), Image.Resampling.LANCZOS)
        if mode == "additive":
            pre = premultiply_additive(raw_img)
            final_img = quantize_rgb_keep_alpha(pre, zero_transparent_rgb=True)
            has_alpha = True
        else:
            # 实体图集全不透明（alpha=255）
            rgb = raw_img.convert("RGB").convert("RGBA")
            final_img = quantize_rgb_keep_alpha(rgb, zero_transparent_rgb=False)
            has_alpha = False
        final_img.save(final_dir / f"{Path(name).stem}.png")
        blp_out = LIB_ROOT / "common" / "textures" / name
        write_and_verify_blp(blp_out, final_img, fmt="paletted", has_alpha=has_alpha)
        print(f"[TEX] {name} ({target}x{target}, {mode}) -> {blp_out.stat().st_size / 1024:.1f}KB")

    if args.verify:
        verify_all()
        print(f"[OK] 通用纹理生成并校验通过: {len(TEXTURE_SPECS)} 张")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
