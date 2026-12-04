#!/usr/bin/env python3
"""生成五系元素附着 / 武器附魔 / 反应聚爆高对比度 Additive 黑底预乘纹理。"""

import argparse
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from elements_asset_manifest import ART, OUT, TEXTURE_BLPS
from war3_art_lib import (
    decode_and_verify_blp1,
    premultiply_additive,
    quantize_rgb_keep_alpha,
    write_and_verify_blp,
)

MASTER_SIZE = 256
SPECS = {
    "ElemFire.blp": 128,
    "ElemFrost.blp": 128,
    "ElemWater.blp": 128,
    "ElemThunder.blp": 128,
    "ElemLight.blp": 128,
    "ElemReactRing.blp": 128,
    "ElemSpark.blp": 64,
}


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
        val += amp * _vnoise(x * freq, y * freq, seed + o * 19)
        norm += amp
        amp *= 0.5
        freq *= 2.03
    return val / max(1e-6, norm)


def _lerp_rgb(c0: tuple[int, int, int], c1: tuple[int, int, int], k: float) -> tuple[int, int, int]:
    k = max(0.0, min(1.0, k))
    return (
        int(c0[0] + (c1[0] - c0[0]) * k),
        int(c0[1] + (c1[1] - c0[1]) * k),
        int(c0[2] + (c1[2] - c0[2]) * k),
    )


def _ramp3(t: float, c_low: tuple[int, int, int], c_mid: tuple[int, int, int], c_hi: tuple[int, int, int]) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    if t < 0.55:
        return _lerp_rgb(c_low, c_mid, t / 0.55)
    return _lerp_rgb(c_mid, c_hi, (t - 0.55) / 0.45)


def _draw_fire() -> Image.Image:
    """炽橙金火焰条带（局部 UV：v 轴向上，u 轴环绕）。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    for y in range(MASTER_SIZE):
        v = y / (MASTER_SIZE - 1)
        for x in range(MASTER_SIZE):
            u = x / (MASTER_SIZE - 1)
            n = _fbm(u * 6.5, v * 8.0 - 1.5, 101, 4)
            u_env = max(0.0, math.sin(u * math.pi)) ** 0.85
            v_env = (max(0.0, math.sin(v * math.pi)) ** 0.9) * (0.4 + 0.6 * (1.0 - v * 0.45))
            flame = max(0.0, u_env * v_env * (0.55 + 0.75 * n))
            core = max(0.0, 1.0 - abs(u - 0.5) / 0.16) * max(0.0, 1.0 - abs(v - 0.42) / 0.36)
            energy = min(1.0, flame * 1.15 + core * 0.75)
            alpha = int(min(255, max(0.0, energy * 255)))
            if alpha <= 2:
                continue
            r, g, b = _ramp3(energy, (210, 42, 8), (255, 130, 24), (255, 242, 180))
            px[x, y] = (r, g, b, alpha)
    return img


def _draw_frost() -> Image.Image:
    """冰蓝锋利晶簇切面纹理（高对比棱线 + 霜雾）。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    for y in range(MASTER_SIZE):
        v = y / (MASTER_SIZE - 1)
        for x in range(MASTER_SIZE):
            u = x / (MASTER_SIZE - 1)
            n = _fbm(u * 8.0, v * 8.0, 203, 3)
            u_env = max(0.0, math.sin(u * math.pi)) ** 0.75
            v_env = max(0.0, math.sin(v * math.pi)) ** 0.75
            facet = abs(math.sin((u * 3.0 + v * 2.0 + n * 0.35) * math.pi))
            ridge = max(0.0, 1.0 - abs(u - 0.5) / 0.14) * v_env
            energy = min(1.0, u_env * v_env * (0.50 + 0.50 * facet) + ridge * 0.85)
            alpha = int(min(255, max(0.0, energy * 255)))
            if alpha <= 2:
                continue
            r, g, b = _ramp3(energy, (40, 145, 235), (125, 222, 255), (238, 252, 255))
            px[x, y] = (r, g, b, alpha)
    return img


def _draw_water() -> Image.Image:
    """湛蓝清透水波高光纹理（丝滑波纹 + 亮青水芯）。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    for y in range(MASTER_SIZE):
        v = y / (MASTER_SIZE - 1)
        for x in range(MASTER_SIZE):
            u = x / (MASTER_SIZE - 1)
            n = _fbm(u * 5.0, v * 7.0, 307, 4)
            u_env = max(0.0, math.sin(u * math.pi)) ** 0.9
            v_env = max(0.0, math.sin(v * math.pi)) ** 0.9
            ripple = 0.55 + 0.45 * math.sin((v * 8.0 + n * 3.2) * math.pi)
            specular = max(0.0, 1.0 - ((u - 0.48) ** 2 / 0.04 + (v - 0.48) ** 2 / 0.08))
            energy = min(1.0, u_env * v_env * (0.45 + 0.55 * ripple) + specular * 0.65)
            alpha = int(min(255, max(0.0, energy * 255)))
            if alpha <= 2:
                continue
            r, g, b = _ramp3(energy, (18, 95, 225), (65, 195, 255), (215, 250, 255))
            px[x, y] = (r, g, b, alpha)
    return img


def _draw_thunder() -> Image.Image:
    """紫金锐利闪电脉络（高对比折线核心 + 电紫光晕）。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    for y in range(MASTER_SIZE):
        v = y / (MASTER_SIZE - 1)
        for x in range(MASTER_SIZE):
            u = x / (MASTER_SIZE - 1)
            n = _fbm(u * 10.0, v * 12.0, 409, 3)
            u_env = max(0.0, math.sin(u * math.pi)) ** 0.85
            v_env = max(0.0, math.sin(v * math.pi)) ** 0.85
            # 锐利中心闪电弧
            arc_u = 0.5 + 0.14 * math.sin(v * math.pi * 5.0) + 0.08 * (n - 0.5)
            bolt = max(0.0, 1.0 - abs(u - arc_u) / 0.13) ** 1.6
            halo = u_env * v_env * (0.35 + 0.55 * n)
            energy = min(1.0, halo * 0.72 + bolt * 1.10 * v_env)
            alpha = int(min(255, max(0.0, energy * 255)))
            if alpha <= 2:
                continue
            r, g, b = _ramp3(energy, (118, 52, 235), (215, 165, 255), (255, 248, 195))
            px[x, y] = (r, g, b, alpha)
    return img


def _draw_light() -> Image.Image:
    """圣金纯白光辉射线（十字光束 + 暖金边 + 白金芯）。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    for y in range(MASTER_SIZE):
        v = y / (MASTER_SIZE - 1)
        for x in range(MASTER_SIZE):
            u = x / (MASTER_SIZE - 1)
            u_env = max(0.0, math.sin(u * math.pi)) ** 0.8
            v_env = max(0.0, math.sin(v * math.pi)) ** 0.8
            beam = max(0.0, 1.0 - abs(u - 0.5) / 0.22) ** 1.3
            ray = 0.7 + 0.3 * math.sin(v * math.pi * 6.0)
            energy = min(1.0, u_env * v_env * 0.58 + beam * v_env * ray * 0.85)
            alpha = int(min(255, max(0.0, energy * 255)))
            if alpha <= 2:
                continue
            r, g, b = _ramp3(energy, (235, 175, 55), (255, 228, 130), (255, 254, 235))
            px[x, y] = (r, g, b, alpha)
    return img


def _draw_react_ring() -> Image.Image:
    """顶视极坐标星纹聚爆符文环（外环 + 八芒星刻度 + 边缘严格归零）。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    half = (MASTER_SIZE - 1) * 0.5
    for y in range(MASTER_SIZE):
        dy = (y - half) / half
        for x in range(MASTER_SIZE):
            dx = (x - half) / half
            r = math.hypot(dx, dy)
            if r >= 0.98:
                continue
            ang = math.atan2(dy, dx)
            ring_outer = math.exp(-((r - 0.78) / 0.085) ** 2)
            ring_inner = math.exp(-((r - 0.52) / 0.055) ** 2) * 0.75
            star8 = (max(0.0, math.cos(ang * 4.0)) ** 4) * math.exp(-((r - 0.68) / 0.19) ** 2)
            core = math.exp(-(r / 0.24) ** 2) * 0.85
            edge_fade = max(0.0, min(1.0, (0.98 - r) / 0.10))
            energy = min(1.0, (ring_outer + ring_inner + star8 * 0.8 + core) * edge_fade)
            alpha = int(min(255, max(0.0, energy * 255)))
            if alpha <= 2:
                continue
            cr, cg, cb = _ramp3(energy, (150, 215, 255), (255, 225, 165), (255, 255, 250))
            px[x, y] = (cr, cg, cb, alpha)
    return img


def _draw_spark() -> Image.Image:
    """64x64 柔和白核星芒光点（供 ParticleEmitter2 按各系 SegmentColor 染色）。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    half = (MASTER_SIZE - 1) * 0.5
    for y in range(MASTER_SIZE):
        dy = (y - half) / half
        for x in range(MASTER_SIZE):
            dx = (x - half) / half
            r = math.hypot(dx, dy)
            if r >= 0.96:
                continue
            glow = math.exp(-(r / 0.34) ** 2)
            cross = (max(0.0, 1.0 - abs(dx) / 0.14) * max(0.0, 1.0 - abs(dy) / 0.85)
                     + max(0.0, 1.0 - abs(dy) / 0.14) * max(0.0, 1.0 - abs(dx) / 0.85)) * 0.7
            edge = max(0.0, min(1.0, (0.96 - r) / 0.14))
            energy = min(1.0, (glow + cross) * edge)
            alpha = int(min(255, max(0.0, energy * 255)))
            if alpha <= 2:
                continue
            v = int(195 + 60 * energy)
            px[x, y] = (255, v, int(v * 0.95), alpha)
    return img


BUILDERS = {
    "ElemFire.blp": _draw_fire,
    "ElemFrost.blp": _draw_frost,
    "ElemWater.blp": _draw_water,
    "ElemThunder.blp": _draw_thunder,
    "ElemLight.blp": _draw_light,
    "ElemReactRing.blp": _draw_react_ring,
    "ElemSpark.blp": _draw_spark,
}


def write_texture(name: str) -> None:
    size = SPECS[name]
    master = BUILDERS[name]()
    resized = master.resize((size, size), Image.Resampling.LANCZOS)
    premul = premultiply_additive(resized)
    final = quantize_rgb_keep_alpha(premul, zero_transparent_rgb=True)
    final.save(ART / "textures" / "final" / f"{name[:-4]}.png")
    write_and_verify_blp(OUT / "textures" / name, final)


def verify_texture(name: str) -> None:
    size = SPECS[name]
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
    sheet = Image.new("RGBA", (cols * cell, rows * cell), "#080B12")
    draw = ImageDraw.Draw(sheet)
    for idx, name in enumerate(TEXTURE_BLPS):
        img = Image.open(ART / "textures" / "final" / f"{name[:-4]}.png").convert("RGBA")
        if img.size != (128, 128):
            img = img.resize((128, 128), Image.Resampling.LANCZOS)
        x, y = (idx % cols) * cell + 16, (idx // cols) * cell + 6
        sheet.alpha_composite(img, (x, y))
        draw.text((x, y + 132), name[:-4], fill="#E7BD63")
    sheet.save(ART / "previews" / "elements-textures.png")


def main() -> None:
    parser = argparse.ArgumentParser(description="生成并校验五系元素 Additive 贴图")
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
    print(f"完成: {len(TEXTURE_BLPS)} 张元素黑底预乘纹理校验通过（总体积 {total_kb:.1f} KB）")


if __name__ == "__main__":
    main()
