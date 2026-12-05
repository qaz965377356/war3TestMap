#!/usr/bin/env python3
"""生成炽焰龙裔·赤龙骑士 256x256 高细节特效贴图集：
- 圣金赤焰龙刃流光（DragonFlameSlash）
- 无缝奔涌真龙吐息洪流（DragonBreathStream）
- 烈阳爆裂火山冲击核（DragonMeteorCore）
- 八芒星圣金龙纹法阵（DragonRuneAura）
- 2x2 序列帧翻涌龙炎火云图集（DragonEmber）
- Blend 暗黑焦陨坑底图（DragonScorch）
- 极锐拉伸圣金彗星火花（DragonSpark）
"""

import argparse
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from dragonknight_asset_manifest import ART, OUT, TEXTURE_BLPS
from war3_art_lib import (
    decode_and_verify_blp1,
    premultiply_additive,
    quantize_rgb_keep_alpha,
    write_and_verify_blp,
)

SPECS = {
    "DragonFlameSlash.blp": (256, True),
    "DragonBreathStream.blp": (256, True),
    "DragonMeteorCore.blp": (256, True),
    "DragonRuneAura.blp": (256, True),
    "DragonEmber.blp": (256, True),     # 4x4 (16 帧) 体积翻涌圣金龙焰图集
    "DragonScorch.blp": (256, False),   # Blend 柔边焦陨坑底图
    "DragonSpark.blp": (64, True),
    "DragonSmoke.blp": (256, False),    # Blend 4x4 (16 帧) 火山灰浓烟图集
}


def _vnoise(x: float, y: float, seed: int) -> float:
    ix, iy = math.floor(x), math.floor(y)
    fx, fy = x - ix, y - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)

    def h(a: int, b: int) -> float:
        n = (a * 374761393 + b * 668265263 + seed * 1442695041) & 0xFFFFFFFF
        n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
        return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0

    a, b, c, d = h(ix, iy), h(ix + 1, iy), h(ix, iy + 1), h(ix + 1, iy + 1)
    return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy


def _fbm(x: float, y: float, seed: int, octaves: int = 3) -> float:
    val, amp, freq, norm = 0.0, 0.54, 1.0, 0.0
    for o in range(octaves):
        val += amp * _vnoise(x * freq, y * freq, seed + o * 23)
        norm += amp
        amp *= 0.48
        freq *= 2.06
    return val / norm


def _ridged(x: float, y: float, seed: int, octaves: int = 3) -> float:
    val, amp, freq, norm = 0.0, 0.55, 1.0, 0.0
    for o in range(octaves):
        n = 1.0 - abs(_vnoise(x * freq, y * freq, seed + o * 37) * 2.0 - 1.0)
        val += amp * (n * n)
        norm += amp
        amp *= 0.48
        freq *= 2.10
    return val / norm


def _ramp_solar_dragon(t: float) -> tuple[int, int, int]:
    """炽焰龙裔专属四阶皇室色带：深绯红龙炎 -> 烈阳琥珀橙 -> 皇室圣金 -> 璀璨白金星核。"""
    if t <= 0.0:
        return (0, 0, 0)
    if t >= 1.0:
        return (255, 252, 238)
    if t < 0.32:
        k = t / 0.32
        return (int(175 + 75 * k), int(28 + 54 * k), int(6 + 10 * k))
    if t < 0.66:
        k = (t - 0.32) / 0.34
        return (255, int(82 + 104 * k), int(16 + 38 * k))
    if t < 0.88:
        k = (t - 0.66) / 0.22
        return (255, int(186 + 52 * k), int(54 + 104 * k))
    k = (t - 0.88) / 0.12
    return (255, int(238 + 16 * k), int(158 + 86 * k))


def _draw_flame_slash(size: int) -> Image.Image:
    """圣金赤龙剑翼/龙焰弧刃流光：璀璨白金锐锋 + 龙羽状燃烧拖尾。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    inv = 1.0 / (size - 1)
    for y in range(size):
        v = y * inv
        for x in range(size):
            u = x * inv
            u_env = (math.sin((u / 0.86) * math.pi * 0.5)) ** 0.80 if u < 0.86 else max(0.0, (1.0 - u) / 0.14) ** 1.25
            n = _fbm(u * 7.2, v * 10.0, 611, 3)
            rn = _ridged(u * 10.5 + n * 1.3, v * 13.5, 631, 3)

            # 皇室白金锋刃线
            razor = math.exp(-(((v - 0.11) / 0.044) ** 2)) * (0.5 + 0.5 * (u ** 0.45)) * u_env
            # 第二道金色羽纹弧
            gold_arc = math.exp(-(((v - (0.26 + (n - 0.5) * 0.06)) / 0.085) ** 2)) * u_env * (0.72 + 0.42 * rn)
            # 龙翼火羽丝缕
            plume_env = max(0.0, 1.0 - max(0.0, v - 0.22) / (0.68 + 0.12 * n))
            if v < 0.08:
                plume_env *= v / 0.08
            plumes = (rn ** 1.35) * plume_env * u_env * (0.65 + 0.35 * math.sin((v * 18.0 + u * 5.0) * math.pi))

            energy = min(1.0, razor * 1.18 + gold_arc * 0.94 + plumes * 0.80)
            energy *= min(1.0, v / 0.04) * min(1.0, (1.0 - v) / 0.06)
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                heat = min(1.0, razor * 1.08 + gold_arc * 0.82 + plumes * 0.50)
                r, g, b = _ramp_solar_dragon(heat)
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_breath_stream(size: int) -> Image.Image:
    """无缝奔涌真龙烈焰洪流（v 方向完全周期无缝，贴在 3D 吐息隧道与炎柱上高速喷涌！）。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    inv = 1.0 / (size - 1)
    for y in range(size):
        v = y * inv
        vp = math.sin(v * math.tau)
        vq = math.cos(v * math.tau)
        for x in range(size):
            u = x * inv
            up = math.sin(u * math.tau)
            uq = math.cos(u * math.tau)
            # 环形双周期噪声，使 u/v 双方向滚动完全无缝！
            n = _fbm(up * 2.4 + uq * 2.4 + 4.0, vp * 3.2 + vq * 3.2 + 4.0, 712, 3)
            rn = _ridged(up * 3.8 + n * 1.2 + 8.0, vp * 4.8 + vq * 4.8 + 8.0, 733, 3)

            # 多道喷射等离子焰丝 + 炽金脉动核
            lanes = (math.sin(u * math.tau * 3.0 + n * 4.2 + vp * 1.6) * 0.5 + 0.5) ** 1.8
            jet = (rn ** 1.25) * (0.55 + 0.55 * lanes)
            # 沿喷射方向的热浪波节
            pulse = 0.72 + 0.28 * math.sin(v * math.tau * 2.0 + n * 3.0)
            energy = min(1.0, (jet * 1.15 + lanes * 0.42) * pulse)
            # 两端留自然透明渐隐避免边缘硬切
            u_fade = math.sin(u * math.pi) ** 0.35
            energy *= u_fade
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                heat = min(1.0, (rn ** 1.6) * 0.92 + lanes * 0.48)
                r, g, b = _ramp_solar_dragon(heat)
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_meteor_core(size: int) -> Image.Image:
    """纯柔边烈阳热浪冲击环（无车轮辐条！专为 XYQuad 扩散爆震环打造）。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cx = (size - 1) * 0.5
    inv_r = 1.0 / (size * 0.48)
    for y in range(size):
        dy = (y - cx) * inv_r
        for x in range(size):
            dx = (x - cx) * inv_r
            rad = math.hypot(dx, dy)
            if rad >= 0.98 or rad < 0.20:
                px[x, y] = (0, 0, 0, 0)
                continue
            n = _fbm(dx * 5.2 + 5.0, dy * 5.2 + 5.0, 811, 3)
            rn = _ridged(dx * 8.0 + 2.0, dy * 8.0 + 2.0, 829, 3)
            r_shift = rad + (n - 0.5) * 0.11
            front = math.exp(-(((r_shift - 0.78) / 0.058) ** 2))
            wake = max(0.0, 1.0 - abs(r_shift - 0.60) / 0.26) ** 2.1 * (0.48 + 0.52 * rn) * 0.58
            energy = min(0.96, front * (0.72 + 0.34 * rn) + wake)
            edge_fade = max(0.0, min(1.0, (0.96 - rad) / 0.12)) * max(0.0, min(1.0, (rad - 0.20) / 0.18))
            energy *= edge_fade
            alpha = int(min(238, energy * 250))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                heat = min(0.88, front * 0.90 + wake * 0.56)
                r, g, b = _ramp_solar_dragon(heat)
                px[x, y] = (r, g, b, alpha)
    return img


def _dist_to_segment(px_: float, py_: float, ax: float, ay: float, bx: float, by: float) -> float:
    vx, vy = bx - ax, by - ay
    wx, wy = px_ - ax, py_ - ay
    c1 = vx * wx + vy * wy
    if c1 <= 0.0:
        return math.hypot(px_ - ax, py_ - ay)
    c2 = vx * vx + vy * vy
    if c2 <= c1:
        return math.hypot(px_ - bx, py_ - by)
    t = c1 / c2
    return math.hypot(px_ - (ax + t * vx), py_ - (ay + t * vy))


def _draw_rune_aura(size: int) -> Image.Image:
    """皇室八芒圣金龙纹法阵（锐利双正方八芒星 + 双层符文光环 + 龙焰饰纹）。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cx = (size - 1) * 0.5
    inv_r = 1.0 / (size * 0.48)

    # 预计算双交错正方形构成经典八芒星边段（半径 0.78）
    star_segs = []
    for rot_deg in (0.0, 45.0):
        pts = []
        for k in range(4):
            a = math.radians(rot_deg + k * 90.0)
            pts.append((0.78 * math.cos(a), 0.78 * math.sin(a)))
        for k in range(4):
            star_segs.append((pts[k][0], pts[k][1], pts[(k + 1) % 4][0], pts[(k + 1) % 4][1]))

    for y in range(size):
        dy = (y - cx) * inv_r
        for x in range(size):
            dx = (x - cx) * inv_r
            rad = math.hypot(dx, dy)
            if rad >= 0.98 or rad < 0.05:
                px[x, y] = (0, 0, 0, 0)
                continue
            ang = math.atan2(dy, dx)
            n = _fbm(dx * 5.0 + 7.0, dy * 5.0 + 7.0, 911, 3)

            # 双层锐利法阵外环与内环
            r_outer = math.exp(-(((rad - 0.87) / 0.032) ** 2))
            r_outer2 = 0.78 * math.exp(-(((rad - 0.78) / 0.022) ** 2))
            r_inner = 0.88 * math.exp(-(((rad - 0.44) / 0.028) ** 2))
            # 外圈 16 枚皇室龙纹符刻
            glyphs = ((math.sin(ang * 16.0) * 0.5 + 0.5) ** 3.5) * math.exp(-(((rad - 0.825) / 0.042) ** 2)) * 0.92
            # 8 枚顶点宝石光点
            nodes = ((math.cos(ang * 8.0) * 0.5 + 0.5) ** 9.0) * math.exp(-(((rad - 0.78) / 0.055) ** 2)) * 1.05

            # 精确八芒星光带
            min_d = 9.0
            for ax, ay, bx, by in star_segs:
                d = _dist_to_segment(dx, dy, ax, ay, bx, by)
                if d < min_d:
                    min_d = d
            star = math.exp(-((min_d / 0.026) ** 2)) * 0.96

            # 内部龙息流光旋纹
            swirl = ((math.sin(ang * 4.0 + rad * 10.0 + n * 2.2) * 0.5 + 0.5) ** 2.6) * math.exp(-(((rad - 0.30) / 0.16) ** 2)) * 0.65

            energy = min(0.98, (r_outer + r_outer2 + r_inner + glyphs + nodes + star + swirl) * (0.80 + 0.24 * n))
            energy *= max(0.0, min(1.0, (0.96 - rad) / 0.07))
            alpha = int(min(240, energy * 252))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                heat = min(0.92, nodes * 0.96 + star * 0.90 + r_outer * 0.88 + glyphs * 0.78 + swirl * 0.58)
                r, g, b = _ramp_solar_dragon(heat)
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_ember_flipbook(size: int) -> Image.Image:
    """4x4 (16 帧) 高亮满格体积圣金龙焰图集（全 16 帧均保持明亮饱满火舌，由 War3 Alpha 控制淡出）。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cell = size // 4
    inv_c = 2.0 / (cell - 1)
    for cy in range(4):
        for cx in range(4):
            frame = cy * 4 + cx
            t = frame / 15.0
            seed = 951 + (frame % 4) * 23
            rise = t * 1.55
            rot = -t * 0.85
            cr, sr = math.cos(rot), math.sin(rot)
            max_r = 0.78 + 0.11 * math.sin(min(1.0, t * 1.2) * math.pi * 0.5)
            for ly in range(cell):
                dy = ly * inv_c - 1.0
                for lx in range(cell):
                    dx = lx * inv_c - 1.0
                    rad = math.hypot(dx, dy)
                    if rad >= 0.97:
                        continue
                    rx = dx * cr - dy * sr
                    ry = dx * sr + dy * cr + rise
                    wx = _fbm(rx * 2.6 + 5.0, ry * 2.6 + 2.0, seed, 2) - 0.5
                    wy = _fbm(rx * 2.6 + 11.0, ry * 2.6 + 7.0, seed + 13, 2) - 0.5
                    turb = _fbm((rx + wx * 0.90) * 3.4 + 4.0, (ry + wy * 0.90) * 3.4 + 3.0, seed + 29, 3)
                    erosion = 0.11 + 0.30 * (t ** 1.15)
                    shape = max(0.0, 1.0 - (rad / max_r) ** 1.85)
                    wisp = max(0.0, (turb * shape * 1.88 - erosion) / max(0.25, 1.0 - erosion))
                    core = math.exp(-((rad / (0.42 - 0.12 * t)) ** 2)) * (0.78 - 0.35 * t)
                    edge = max(0.0, min(1.0, (0.96 - rad) / 0.14))
                    energy = min(0.96, (wisp * 1.18 + core * 0.88) * edge)
                    alpha = int(min(242, energy * 255))
                    if alpha > 2:
                        heat = min(0.86, core * 0.86 + wisp * (0.78 - 0.18 * t))
                        r, g, b = _ramp_solar_dragon(heat)
                        px[cx * cell + lx, cy * cell + ly] = (r, g, b, alpha)
    return img


def _draw_smoke_flipbook(size: int) -> Image.Image:
    """Blend 4x4 (16 帧) 轻盈暖灰火山烟团（半透立体衬托，绝不糊黑遮挡前景火焰）。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cell = size // 4
    inv_c = 2.0 / (cell - 1)
    for cy in range(4):
        for cx in range(4):
            frame = cy * 4 + cx
            t = frame / 15.0
            seed = 1103 + (frame % 4) * 31
            rise = t * 1.20
            max_r = 0.72 + 0.20 * (t ** 0.65)
            for ly in range(cell):
                dy = ly * inv_c - 1.0
                for lx in range(cell):
                    dx = lx * inv_c - 1.0
                    rad = math.hypot(dx, dy)
                    if rad >= 0.96:
                        continue
                    n = _fbm(dx * 2.8 + 6.0, (dy + rise) * 2.8 + 5.0, seed, 3)
                    puff = max(0.0, 1.0 - (rad / max_r) ** 1.9)
                    density = max(0.0, (puff * (0.58 + 0.55 * n) - 0.14 * t))
                    density *= max(0.0, min(1.0, (0.95 - rad) / 0.18))
                    alpha = int(min(150, density * 170))
                    if alpha > 2:
                        ember_glow = max(0.0, (1.0 - t * 1.6)) * math.exp(-((rad / 0.48) ** 2))
                        r = int(min(240, 40 + 195 * ember_glow))
                        g = int(min(150, 32 + 110 * ember_glow))
                        b = int(min(54, 30 + 22 * ember_glow))
                        px[cx * cell + lx, cy * cell + ly] = (r, g, b, alpha)
    return img


def _draw_scorch(size: int) -> Image.Image:
    """Blend 模式暗黑火山灰烬与熔金余烬对比底图。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cx = (size - 1) * 0.5
    inv_r = 1.0 / (size * 0.48)
    for y in range(size):
        dy = (y - cx) * inv_r
        for x in range(size):
            dx = (x - cx) * inv_r
            rad = math.hypot(dx, dy)
            if rad >= 0.96:
                px[x, y] = (0, 0, 0, 0)
                continue
            n = _fbm(dx * 4.6 + 3.0, dy * 4.6 + 3.0, 1021, 3)
            rn = _ridged(dx * 6.8 + 8.0, dy * 6.8 + 8.0, 1039, 3)
            body = max(0.0, 1.0 - (rad / (0.82 + 0.16 * (n - 0.5))) ** 1.75)
            ring = math.exp(-(((rad - 0.76) / 0.10) ** 2)) * 0.62
            a_val = min(1.0, (body * 0.86 + ring * 0.55) * (0.74 + 0.36 * n))
            a_val *= max(0.0, min(1.0, (0.95 - rad) / 0.14))
            alpha = int(min(230, a_val * 230))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                ember = (rn ** 3.2) * (1.0 - rad * 0.45)
                r = int(min(145, 20 + 120 * ember))
                g = int(min(68, 10 + 52 * ember))
                b = int(min(18, 6 + 10 * ember))
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_spark(size: int) -> Image.Image:
    """极锐高能拉伸圣金彗星火花（Tail 粒子专用）。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cx = (size - 1) * 0.5
    inv = 1.0 / (size * 0.46)
    for y in range(size):
        dy = (y - cx) * inv
        for x in range(size):
            dx = (x - cx) * inv
            rad_core = math.hypot(dx * 2.5, dy * 0.88)
            rad_halo = math.hypot(dx * 1.45, dy * 0.95)
            if rad_halo >= 1.0:
                px[x, y] = (0, 0, 0, 0)
                continue
            core = math.exp(-((rad_core / 0.26) ** 2))
            halo = max(0.0, 1.0 - rad_halo) ** 2.3
            energy = min(0.98, core * 1.02 + halo * 0.56)
            alpha = int(min(248, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                r, g, b = _ramp_solar_dragon(min(0.94, core * 0.96 + halo * 0.52))
                px[x, y] = (r, g, b, alpha)
    return img


BUILDERS = {
    "DragonFlameSlash.blp": _draw_flame_slash,
    "DragonBreathStream.blp": _draw_breath_stream,
    "DragonMeteorCore.blp": _draw_meteor_core,
    "DragonRuneAura.blp": _draw_rune_aura,
    "DragonEmber.blp": _draw_ember_flipbook,
    "DragonScorch.blp": _draw_scorch,
    "DragonSpark.blp": _draw_spark,
    "DragonSmoke.blp": _draw_smoke_flipbook,
}


def write_texture(name: str) -> None:
    size, is_additive = SPECS[name]
    img = BUILDERS[name](size)
    img.save(ART / "textures" / f"{name[:-4]}.png")
    prepped = premultiply_additive(img) if is_additive else img
    final = quantize_rgb_keep_alpha(prepped, zero_transparent_rgb=True)
    final.save(ART / "textures" / "final" / f"{name[:-4]}.png")
    write_and_verify_blp(OUT / "textures" / name, final)


def verify_texture(name: str) -> None:
    size, _ = SPECS[name]
    expected = Image.open(ART / "textures" / "final" / f"{name[:-4]}.png").convert("RGBA")
    if expected.size != (size, size):
        raise AssertionError(f"{name}: 尺寸应为 {size}x{size}, 实际 {expected.size}")
    pixels = list(expected.getdata())
    assert min(a for _, _, _, a in pixels) == 0, f"{name}: alpha_min != 0"
    assert len({(r, g, b) for r, g, b, _ in pixels}) > 1, f"{name}: unique_rgb <= 1"
    zero_nonblack = [(r, g, b) for r, g, b, a in pixels if a == 0 and (r, g, b) != (0, 0, 0)]
    if zero_nonblack:
        raise AssertionError(f"{name}: alpha=0 处存在非黑像素: {zero_nonblack[:3]}")
    decode_and_verify_blp1(OUT / "textures" / name, expected)


def contact_sheet() -> None:
    cols, rows = 4, 2
    cell = 160
    sheet = Image.new("RGBA", (cols * cell, rows * cell), "#0A0E16")
    draw = ImageDraw.Draw(sheet)
    for idx, name in enumerate(TEXTURE_BLPS):
        img = Image.open(ART / "textures" / "final" / f"{name[:-4]}.png").convert("RGBA")
        if img.size != (128, 128):
            img = img.resize((128, 128), Image.Resampling.LANCZOS)
        x, y = (idx % cols) * cell + 16, (idx // cols) * cell + 6
        sheet.alpha_composite(img, (x, y))
        draw.text((x, y + 132), name[:-4].replace("Dragon", ""), fill="#E7BD63")
    sheet.save(ART / "previews" / "dragonknight-textures.png")


def main() -> None:
    parser = argparse.ArgumentParser(description="生成并校验炽焰龙裔 256x256 高细节纹理集")
    parser.add_argument("--verify", action="store_true")
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()

    (ART / "textures" / "final").mkdir(parents=True, exist_ok=True)
    (ART / "previews").mkdir(parents=True, exist_ok=True)
    (OUT / "textures").mkdir(parents=True, exist_ok=True)

    if not args.verify_only:
        for name in TEXTURE_BLPS:
            write_texture(name)

    if args.verify or args.verify_only:
        for name in TEXTURE_BLPS:
            verify_texture(name)

    if not args.verify_only:
        contact_sheet()

    total_kb = sum((OUT / "textures" / name).stat().st_size for name in TEXTURE_BLPS) / 1024.0
    print(f"完成: {len(TEXTURE_BLPS)} 张龙裔骑士高细节纹理校验通过（总体积 {total_kb:.1f} KB）")


if __name__ == "__main__":
    main()
