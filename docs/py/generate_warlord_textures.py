#!/usr/bin/env python3
"""生成斗神·破军 256x256 高细节特效贴图集：
- 炽血白金刀锋斩波（WarlordSlash）
- 定向战纹熔岩裂隙（WarlordFissure）
- 非对称破碎黑曜岩裂坑与冲击波（WarlordQuake）
- 狂暴血焰螺旋气旋（WarlordVortex）
- 2x2 序列帧翻涌火焰云图集（WarlordEmber）
- Blend 暗黑血焦痕对比底图（WarlordScorch）
- 极锐拉伸金属火花粒子（WarlordSpark）
"""

import argparse
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from war3_art_lib import (
    decode_and_verify_blp1,
    premultiply_additive,
    quantize_rgb_keep_alpha,
    write_and_verify_blp,
)
from warlord_asset_manifest import ART, OUT, TEXTURE_BLPS

SPECS = {
    "WarlordSlash.blp": (256, True),
    "WarlordFissure.blp": (256, True),
    "WarlordQuake.blp": (256, True),
    "WarlordVortex.blp": (256, True),
    "WarlordEmber.blp": (256, True),    # 4x4 (16 帧) 体积翻涌血焰图集
    "WarlordScorch.blp": (256, False),  # Blend 柔边焦陨坑底图
    "WarlordSpark.blp": (64, True),
    "WarlordSmoke.blp": (256, False),   # Blend 4x4 (16 帧) 翻涌火山暗烟图集
}


def _vnoise(x: float, y: float, seed: int) -> float:
    ix = math.floor(x)
    iy = math.floor(y)
    fx = x - ix
    fy = y - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)

    def h(a: int, b: int) -> float:
        n = (a * 374761393 + b * 668265263 + seed * 1442695041) & 0xFFFFFFFF
        n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
        return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0

    a = h(ix, iy)
    b = h(ix + 1, iy)
    c = h(ix, iy + 1)
    d = h(ix + 1, iy + 1)
    return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy


def _fbm(x: float, y: float, seed: int, octaves: int = 3) -> float:
    val = 0.0
    amp = 0.54
    freq = 1.0
    norm = 0.0
    for o in range(octaves):
        val += amp * _vnoise(x * freq, y * freq, seed + o * 31)
        norm += amp
        amp *= 0.48
        freq *= 2.08
    return val / norm


def _ridged(x: float, y: float, seed: int, octaves: int = 3) -> float:
    """锐利山脊噪声：用于裂隙闪电纹与锯齿焰丝。"""
    val = 0.0
    amp = 0.55
    freq = 1.0
    norm = 0.0
    for o in range(octaves):
        n = 1.0 - abs(_vnoise(x * freq, y * freq, seed + o * 29) * 2.0 - 1.0)
        val += amp * (n * n)
        norm += amp
        amp *= 0.48
        freq *= 2.12
    return val / norm


def _ramp_blood_magma(t: float) -> tuple[int, int, int]:
    """斗神·破军专属高对比四阶色带：深动脉血红 -> 炽血猩红 -> 熔岩烈橙 -> 刺眼白金刃心。"""
    if t <= 0.0:
        return (0, 0, 0)
    if t >= 1.0:
        return (255, 250, 232)
    if t < 0.34:
        k = t / 0.34
        return (int(135 + 100 * k), int(6 + 18 * k), int(10 + 14 * k))
    if t < 0.68:
        k = (t - 0.34) / 0.34
        return (int(235 + 20 * k), int(24 + 98 * k), int(24 + 14 * k))
    if t < 0.88:
        k = (t - 0.68) / 0.20
        return (255, int(122 + 96 * k), int(38 + 86 * k))
    k = (t - 0.88) / 0.12
    return (255, int(218 + 34 * k), int(124 + 114 * k))


def _draw_slash(size: int) -> Image.Image:
    """锐利高动态血焰巨斧刃波：v=0 外锋白金寒芒 -> 中段撕裂血焰 -> v=1 锯齿破风尾焰。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    inv = 1.0 / (size - 1)
    for y in range(size):
        v = y * inv
        for x in range(size):
            u = x * inv
            # u 方向：前锋猛锐在 u=0.86，后段渐细拖尾
            if u < 0.86:
                u_env = (math.sin((u / 0.86) * math.pi * 0.5)) ** 0.85
            else:
                u_env = max(0.0, (1.0 - u) / 0.14) ** 1.3
            # 领域扭曲制造高速劈风丝缕
            n1 = _fbm(u * 7.5, v * 9.0, 101, 3)
            r1 = _ridged(u * 11.0 + n1 * 1.4, v * 14.0, 137, 3)

            # 1) 极锐外刃白金锋线（v ~ 0.12）
            razor = math.exp(-(((v - 0.12) / 0.048) ** 2)) * (0.45 + 0.55 * (u ** 0.5)) * u_env
            # 2) 次级血金能量骨脊（v ~ 0.28）
            spine = math.exp(-(((v - (0.27 + (n1 - 0.5) * 0.08)) / 0.11) ** 2)) * u_env * (0.65 + 0.45 * r1)
            # 3) 撕裂后曳烈焰丝（v ~ 0.35..0.92）
            wake_env = max(0.0, 1.0 - max(0.0, v - 0.25) / (0.62 + 0.14 * n1))
            if v < 0.10:
                wake_env *= v / 0.10
            streaks = (r1 ** 1.4) * wake_env * u_env * (0.55 + 0.45 * math.sin((v * 26.0 + n1 * 5.0) * math.pi) * 0.5 + 0.25)

            energy = min(1.0, razor * 1.15 + spine * 0.92 + streaks * 0.78)
            edge_fade = min(1.0, v / 0.04) * min(1.0, (1.0 - v) / 0.06)
            energy *= edge_fade
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                heat = min(1.0, razor * 1.05 + spine * 0.72 + streaks * 0.42)
                r, g, b = _ramp_blood_magma(heat)
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_fissure(size: int) -> Image.Image:
    """定向战纹熔岩裂隙与蓄力箭阵走廊（无缝纵向 v 可滚动）。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    inv = 1.0 / (size - 1)
    for y in range(size):
        v = y * inv
        for x in range(size):
            u = x * inv * 2.0 - 1.0  # -1..1
            au = abs(u)
            if au >= 0.97:
                px[x, y] = (0, 0, 0, 0)
                continue
            # 无缝周期纵向坐标，确保 UV 滚动零接缝
            vp = math.sin(v * math.tau)
            vq = math.cos(v * math.tau)
            warp = (_fbm(u * 4.2 + 3.0, vp * 2.2 + vq * 2.2 + 5.0, 211, 3) - 0.5) * 0.24
            r_tex = _ridged(u * 8.0 + 2.0, vp * 3.0 + vq * 3.0 + 7.0, 223, 3)

            # 主干锯齿岩浆裂口
            c_main = math.exp(-(((u + warp) / 0.065) ** 2))
            # 双侧分叉支裂纹
            c_side = 0.80 * math.exp(-(((au - 0.36 - 0.14 * math.sin(v * math.tau * 2.0) + warp * 0.6) / 0.045) ** 2))
            # 战意推进尖括号箭纹（chevrons 朝前推进）
            chev_phase = ((v * 3.0 - au * 0.65) % 1.0)
            chevron = math.exp(-(((chev_phase - 0.5) / 0.085) ** 2)) * max(0.0, 1.0 - au / 0.85) * 0.62
            # 两侧清晰边界战纹导轨
            rail = math.exp(-(((au - 0.84) / 0.055) ** 2)) * (0.72 + 0.28 * r_tex)
            rail_tick = math.exp(-(((au - 0.74) / 0.028) ** 2)) * (0.5 + 0.5 * math.sin(v * math.tau * 6.0)) * 0.55

            energy = min(1.0, (c_main * 1.05 + c_side * 0.88 + chevron + rail + rail_tick) * (0.68 + 0.45 * r_tex))
            edge_fade = max(0.0, min(1.0, (0.96 - au) / 0.10))
            energy *= edge_fade
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                heat = min(1.0, c_main * 0.98 + c_side * 0.82 + chevron * 0.70 + rail * 0.55)
                r, g, b = _ramp_blood_magma(heat)
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_quake(size: int) -> Image.Image:
    """纯柔边湍流血焰气浪冲击环（无辐条车轮纹！专为 XYQuad 贴地瞬爆扩散打造）。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cx = (size - 1) * 0.5
    inv_r = 1.0 / (size * 0.48)
    for y in range(size):
        dy = (y - cx) * inv_r
        for x in range(size):
            dx = (x - cx) * inv_r
            rad = math.hypot(dx, dy)
            if rad >= 0.98 or rad < 0.22:
                px[x, y] = (0, 0, 0, 0)
                continue
            n = _fbm(dx * 5.4 + 4.0, dy * 5.4 + 4.0, 409, 3)
            rn = _ridged(dx * 8.2 + 9.0, dy * 8.2 + 9.0, 421, 3)
            # 撕裂感外扩气浪锋面（前锐后柔羽化拖尾，绝无几何辐条）
            r_shift = rad + (n - 0.5) * 0.11
            front = math.exp(-(((r_shift - 0.78) / 0.068) ** 2))
            wake = max(0.0, 1.0 - abs(r_shift - 0.62) / 0.24) ** 2.2 * (0.45 + 0.55 * rn) * 0.68
            energy = min(1.0, (front * (0.72 + 0.40 * rn) + wake))
            edge_fade = max(0.0, min(1.0, (0.96 - rad) / 0.12)) * max(0.0, min(1.0, (rad - 0.22) / 0.18))
            energy *= edge_fade
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                heat = min(1.0, front * 0.98 + wake * 0.58)
                r, g, b = _ramp_blood_magma(heat)
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_vortex(size: int) -> Image.Image:
    """狂暴血焰螺旋气旋与战体法印（锐利螺旋丝缕 + 灼热双环）。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cx = (size - 1) * 0.5
    inv_r = 1.0 / (size * 0.48)
    for y in range(size):
        dy = (y - cx) * inv_r
        for x in range(size):
            dx = (x - cx) * inv_r
            rad = math.hypot(dx, dy)
            if rad >= 0.98 or rad < 0.06:
                px[x, y] = (0, 0, 0, 0)
                continue
            ang = math.atan2(dy, dx)
            n = _fbm(dx * 5.8 + 11.0, dy * 5.8 + 11.0, 509, 3)
            rn = _ridged(dx * 8.0 + 3.0, dy * 8.0 + 3.0, 521, 3)

            # 5 条锐利旋臂血焰流
            swirl = (math.sin(ang * 5.0 + rad * 13.5 + n * 2.8) * 0.5 + 0.5) ** 3.2
            swirl2 = (math.sin(ang * 3.0 - rad * 9.0 + rn * 2.0) * 0.5 + 0.5) ** 3.6
            band = math.exp(-(((rad - 0.58) / 0.25) ** 2))
            outer_rim = math.exp(-(((rad - 0.86) / 0.038) ** 2)) * (0.75 + 0.35 * rn)
            inner_rim = math.exp(-(((rad - 0.30) / 0.036) ** 2)) * 0.82
            # 战斧锯齿符文环
            glyph = (math.sin(ang * 8.0 + 0.4) * 0.5 + 0.5) ** 5.0 * math.exp(-(((rad - 0.74) / 0.065) ** 2)) * 0.85

            energy = min(1.0, ((swirl * 1.15 + swirl2 * 0.70) * band + outer_rim + inner_rim + glyph) * (0.72 + 0.40 * rn))
            edge_fade = max(0.0, min(1.0, (0.96 - rad) / 0.08)) * max(0.0, min(1.0, (rad - 0.06) / 0.08))
            energy *= edge_fade
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                heat = min(1.0, outer_rim * 0.95 + glyph * 0.85 + swirl * band * 0.85 + inner_rim * 0.70)
                r, g, b = _ramp_blood_magma(heat)
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_ember_flipbook(size: int) -> Image.Image:
    """4x4 (16 帧) 高亮满格体积血焰图集（Rows 4, Columns 4）：
    全 16 帧均保持高亮度饱满火舌（不在贴图内预衰减至 0，交由 War3 Alpha 控制淡出！），
    搭配 LifeSpanUVAnim {0,7,1} + DecayUVAnim {8,15,1} 在实机远镜头下极度耀眼。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cell = size // 4
    inv_c = 2.0 / (cell - 1)
    for cy in range(4):
        for cx in range(4):
            frame = cy * 4 + cx
            t = frame / 15.0
            seed = 601 + (frame % 4) * 19
            rise = t * 1.55
            rot = t * 0.85
            cr, sr = math.cos(rot), math.sin(rot)
            # 满格饱满半径（0.82 -> 0.94），让每个粒子在远镜头下足够醒目
            max_r = 0.82 + 0.12 * math.sin(min(1.0, t * 1.2) * math.pi * 0.5)
            for ly in range(cell):
                dy = ly * inv_c - 1.0
                for lx in range(cell):
                    dx = lx * inv_c - 1.0
                    rad = math.hypot(dx, dy)
                    if rad >= 0.97:
                        continue
                    rx = dx * cr - dy * sr
                    ry = dx * sr + dy * cr + rise
                    wx = _fbm(rx * 2.6 + 3.0, ry * 2.6 + 1.0, seed, 2) - 0.5
                    wy = _fbm(rx * 2.6 + 9.0, ry * 2.6 + 6.0, seed + 11, 2) - 0.5
                    turb = _fbm((rx + wx * 0.90) * 3.4 + 5.0, (ry + wy * 0.90) * 3.4 + 2.0, seed + 23, 3)
                    # 温和侵蚀：后期拆成跃动火舌但依然保持明亮发光！
                    erosion = 0.08 + 0.28 * (t ** 1.15)
                    shape = max(0.0, 1.0 - (rad / max_r) ** 1.85)
                    wisp = max(0.0, (turb * shape * 1.85 - erosion) / max(0.25, 1.0 - erosion))
                    core = math.exp(-((rad / (0.50 - 0.14 * t)) ** 2)) * (1.0 - 0.45 * t)
                    edge = max(0.0, min(1.0, (0.96 - rad) / 0.14))
                    energy = min(1.0, (wisp * 1.35 + core * 1.15) * edge)
                    alpha = int(min(255, energy * 255))
                    if alpha > 2:
                        heat = min(1.0, core * 1.15 + wisp * (0.96 - 0.22 * t))
                        r, g, b = _ramp_blood_magma(heat)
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
            seed = 809 + (frame % 4) * 29
            rise = t * 1.15
            max_r = 0.72 + 0.20 * (t ** 0.65)
            for ly in range(cell):
                dy = ly * inv_c - 1.0
                for lx in range(cell):
                    dx = lx * inv_c - 1.0
                    rad = math.hypot(dx, dy)
                    if rad >= 0.96:
                        continue
                    n = _fbm(dx * 2.9 + 4.0, (dy + rise) * 2.9 + 4.0, seed, 3)
                    puff = max(0.0, 1.0 - (rad / max_r) ** 1.9)
                    density = max(0.0, (puff * (0.58 + 0.55 * n) - 0.14 * t))
                    density *= max(0.0, min(1.0, (0.95 - rad) / 0.18))
                    # 柔和通透上限 155，避免黑糊压暗地面
                    alpha = int(min(155, density * 175))
                    if alpha > 2:
                        ember_glow = max(0.0, (1.0 - t * 1.6)) * math.exp(-((rad / 0.48) ** 2))
                        r = int(min(235, 38 + 185 * ember_glow))
                        g = int(min(115, 28 + 75 * ember_glow))
                        b = int(min(54, 30 + 20 * ember_glow))
                        px[cx * cell + lx, cy * cell + ly] = (r, g, b, alpha)
    return img


def _draw_scorch(size: int) -> Image.Image:
    """Blend 模式暗黑黑曜焦痕与深动脉血影底图（为 Additive 烈焰提供强烈明暗反差！）。"""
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
            n = _fbm(dx * 4.8 + 2.0, dy * 4.8 + 2.0, 709, 3)
            rn = _ridged(dx * 7.0 + 6.0, dy * 7.0 + 6.0, 719, 3)
            # 焦黑中心 + 撕裂外缘
            body = max(0.0, 1.0 - (rad / (0.82 + 0.16 * (n - 0.5))) ** 1.7)
            ring = math.exp(-(((rad - 0.74) / 0.11) ** 2)) * 0.65
            a_val = min(1.0, (body * 0.88 + ring * 0.55) * (0.72 + 0.38 * n))
            a_val *= max(0.0, min(1.0, (0.95 - rad) / 0.14))
            alpha = int(min(235, a_val * 235))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                # 黑曜炭底 + 暗血红裂隙暗红微光
                ember = (rn ** 3.2) * (1.0 - rad * 0.5)
                r = int(min(130, 18 + 108 * ember))
                g = int(min(32, 6 + 22 * ember))
                b = int(min(22, 8 + 10 * ember))
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_spark(size: int) -> Image.Image:
    """极锐高能拉伸金属/熔岩火花（用于 Tail 粒子高速迸射）。"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cx = (size - 1) * 0.5
    inv = 1.0 / (size * 0.46)
    for y in range(size):
        dy = (y - cx) * inv
        for x in range(size):
            dx = (x - cx) * inv
            # 竖向针状高光核 + 柔晕
            rad_core = math.hypot(dx * 2.2, dy * 0.85)
            rad_halo = math.hypot(dx * 1.4, dy * 0.95)
            if rad_halo >= 1.0:
                px[x, y] = (0, 0, 0, 0)
                continue
            core = math.exp(-((rad_core / 0.28) ** 2))
            halo = max(0.0, 1.0 - rad_halo) ** 2.4
            energy = min(1.0, core * 1.05 + halo * 0.65)
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                r, g, b = _ramp_blood_magma(min(1.0, core * 1.02 + halo * 0.55))
                px[x, y] = (r, g, b, alpha)
    return img


BUILDERS = {
    "WarlordSlash.blp": _draw_slash,
    "WarlordFissure.blp": _draw_fissure,
    "WarlordQuake.blp": _draw_quake,
    "WarlordVortex.blp": _draw_vortex,
    "WarlordEmber.blp": _draw_ember_flipbook,
    "WarlordScorch.blp": _draw_scorch,
    "WarlordSpark.blp": _draw_spark,
    "WarlordSmoke.blp": _draw_smoke_flipbook,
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
        draw.text((x, y + 132), name[:-4].replace("Warlord", ""), fill="#E7BD63")
    sheet.save(ART / "previews" / "warlord-textures.png")


def main() -> None:
    parser = argparse.ArgumentParser(description="生成并校验斗神·破军 256x256 高细节纹理集")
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
    print(f"完成: {len(TEXTURE_BLPS)} 张破军高细节纹理校验通过（总体积 {total_kb:.1f} KB）")


if __name__ == "__main__":
    main()
