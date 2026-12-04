#!/usr/bin/env python3
"""生成炽焰龙裔·赤龙骑士高质感 Additive 模型纹理（fBm 噪声 + 炽金龙焰 + 龙纹法阵）。"""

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

MASTER_SIZE = 256
SPECS = {
    "DragonFlameSlash.blp": 128,
    "DragonBreathStream.blp": 128,
    "DragonMeteorCore.blp": 128,
    "DragonRuneAura.blp": 128,
    "DragonEmber.blp": 64,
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
        val += amp * _vnoise(x * freq, y * freq, seed + o * 23)
        norm += amp
        amp *= 0.5
        freq *= 2.04
    return val / max(1e-6, norm)


def _ramp_dragon_fire(t: float) -> tuple[int, int, int]:
    """炽金龙焰色带：赤橙熔岩 -> 烈阳赤金 -> 白金焰心（与破军暗血红拉开色相）。"""
    t = max(0.0, min(1.0, t))
    if t < 0.42:
        k = t / 0.42
        return (int(175 + 80 * k), int(48 + 76 * k), int(10 + 18 * k))
    if t < 0.80:
        k = (t - 0.42) / 0.38
        return (255, int(124 + 98 * k), int(28 + 80 * k))
    k = (t - 0.80) / 0.20
    return (255, int(222 + 33 * k), int(108 + 138 * k))


def _draw_flame_slash() -> Image.Image:
    """赤金龙剑光弧：锐利前锋金边 + 炽焰丝缕尾焰。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    for y in range(MASTER_SIZE):
        v = y / (MASTER_SIZE - 1)
        for x in range(MASTER_SIZE):
            u = x / (MASTER_SIZE - 1)
            n = _fbm(u * 7.0, v * 11.0, 611, 4)
            u_env = math.sin(min(1.0, u / 0.88) * math.pi * 0.5) ** 1.05
            if u > 0.82:
                u_env *= max(0.0, (1.0 - u) / 0.18)
            edge_dist = abs(v - 0.34)
            streak = max(0.0, 1.0 - edge_dist / (0.30 + 0.18 * n)) ** 1.4
            rib = 0.56 + 0.44 * math.sin((v * 20.0 + n * 4.0) * math.pi)
            val = u_env * streak * (0.55 + 0.45 * n) * (0.72 + 0.28 * rib)
            blade_core = max(0.0, 1.0 - abs(v - 0.20) / 0.08) * (u ** 0.65) * (1.0 if u < 0.94 else (1.0 - u) / 0.06)
            energy = min(1.0, val * 1.15 + blade_core * 0.88)
            alpha = int(min(255, max(0.0, energy * 255)))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                r, g, b = _ramp_dragon_fire(min(1.0, val * 0.9 + blade_core * 0.95))
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_breath_stream() -> Image.Image:
    """定向炽焰龙息洪流（沿 v=0->1 纵向喷涌，用于炽焰吐息锥与断龙刺流束）。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    for y in range(MASTER_SIZE):
        v = y / (MASTER_SIZE - 1)
        env_v = math.sin(v * math.pi) ** 0.50
        for x in range(MASTER_SIZE):
            u = (x / (MASTER_SIZE - 1)) * 2.0 - 1.0
            warp = (_fbm(u * 4.5 + 2.0, v * 10.0, 712, 4) - 0.5) * 0.30
            core_stream = math.exp(-(((u + warp) / 0.32) ** 2))
            side_stream = 0.72 * math.exp(-(((abs(u) - 0.52 + warp * 0.6) / 0.14) ** 2))
            noise_tex = _fbm(u * 8.0 + 6.0, v * 14.0, 733, 4)
            energy = min(1.0, (core_stream + side_stream) * (0.68 + 0.52 * noise_tex) * env_v)
            edge_fade = max(0.0, min(1.0, (0.96 - abs(u)) / 0.14))
            energy *= edge_fade
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                r, g, b = _ramp_dragon_fire(min(1.0, core_stream * 0.95 + noise_tex * 0.35))
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_meteor_core() -> Image.Image:
    """陨星龙弹与烬世龙灾爆发裂环。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    cx = (MASTER_SIZE - 1) / 2.0
    for y in range(MASTER_SIZE):
        for x in range(MASTER_SIZE):
            dx = (x - cx) / (MASTER_SIZE * 0.48)
            dy = (y - cx) / (MASTER_SIZE * 0.48)
            rad = math.sqrt(dx * dx + dy * dy)
            if rad >= 0.98:
                px[x, y] = (0, 0, 0, 0)
                continue
            ang = math.atan2(dy, dx)
            n = _fbm(dx * 5.2 + 4.0, dy * 5.2 + 4.0, 811, 4)
            ring_outer = math.exp(-(((rad - (0.78 + (n - 0.5) * 0.08)) / 0.085) ** 2))
            ring_mid = 0.76 * math.exp(-(((rad - 0.48) / 0.075) ** 2))
            core_sun = math.exp(-((rad / 0.26) ** 2)) * 0.92
            spoke = abs(math.sin(ang * 5.0 + n * 1.9)) ** 4.0
            rays = spoke * (1.0 - rad) * 0.85
            energy = min(1.0, (ring_outer + ring_mid + core_sun + rays) * (0.76 + 0.34 * n))
            edge_fade = max(0.0, min(1.0, (0.96 - rad) / 0.10))
            energy *= edge_fade
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                r, g, b = _ramp_dragon_fire(min(1.0, core_sun * 0.95 + ring_outer * 0.75 + rays * 0.6))
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_rune_aura() -> Image.Image:
    """龙威烈域金焰龙纹法阵环。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    cx = (MASTER_SIZE - 1) / 2.0
    for y in range(MASTER_SIZE):
        for x in range(MASTER_SIZE):
            dx = (x - cx) / (MASTER_SIZE * 0.48)
            dy = (y - cx) / (MASTER_SIZE * 0.48)
            rad = math.sqrt(dx * dx + dy * dy)
            if rad >= 0.98 or rad < 0.10:
                px[x, y] = (0, 0, 0, 0)
                continue
            ang = math.atan2(dy, dx)
            n = _fbm(dx * 5.0 + 8.0, dy * 5.0 + 8.0, 911, 4)
            outer_ring = math.exp(-(((rad - 0.84) / 0.055) ** 2))
            inner_ring = math.exp(-(((rad - 0.56) / 0.048) ** 2))
            runes = (math.sin(ang * 8.0 + n * 1.2) * 0.5 + 0.5) ** 3.0 * math.exp(-(((rad - 0.70) / 0.11) ** 2))
            swirl = (math.sin(ang * 3.0 + rad * 9.0 + n * 2.0) * 0.5 + 0.5) ** 2.2 * math.exp(-(((rad - 0.40) / 0.16) ** 2))
            energy = min(1.0, (outer_ring * 0.95 + inner_ring * 0.85 + runes * 0.95 + swirl * 0.7) * (0.78 + 0.32 * n))
            edge_fade = max(0.0, min(1.0, (0.96 - rad) / 0.08)) * max(0.0, min(1.0, (rad - 0.10) / 0.08))
            energy *= edge_fade
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                r, g, b = _ramp_dragon_fire(min(1.0, energy * 1.05))
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_ember() -> Image.Image:
    """ParticleEmitter2 专用高能龙焰火星粒。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    cx = (MASTER_SIZE - 1) / 2.0
    for y in range(MASTER_SIZE):
        for x in range(MASTER_SIZE):
            dx = (x - cx) / (MASTER_SIZE * 0.45)
            dy = (y - cx) / (MASTER_SIZE * 0.45)
            rad = math.sqrt((dx * 1.12) ** 2 + (dy * 0.88) ** 2)
            if rad >= 1.0:
                px[x, y] = (0, 0, 0, 0)
                continue
            halo = (1.0 - rad) ** 2.3
            core = math.exp(-((rad / 0.28) ** 2))
            energy = min(1.0, halo * 0.78 + core * 0.92)
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                r, g, b = _ramp_dragon_fire(min(1.0, core * 0.96 + halo * 0.55))
                px[x, y] = (r, g, b, alpha)
    return img


BUILDERS = {
    "DragonFlameSlash.blp": _draw_flame_slash,
    "DragonBreathStream.blp": _draw_breath_stream,
    "DragonMeteorCore.blp": _draw_meteor_core,
    "DragonRuneAura.blp": _draw_rune_aura,
    "DragonEmber.blp": _draw_ember,
}


def write_texture(name: str) -> None:
    master = BUILDERS[name]()
    master.save(ART / "textures" / f"{name[:-4]}.png")
    size = SPECS[name]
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
    cols, rows = 3, 2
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
    parser = argparse.ArgumentParser(description="生成并校验炽焰龙裔高质感 Additive 贴图")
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
    print(f"完成: {len(TEXTURE_BLPS)} 张龙裔骑士黑底预乘纹理校验通过（总体积 {total_kb:.1f} KB）")


if __name__ == "__main__":
    main()
