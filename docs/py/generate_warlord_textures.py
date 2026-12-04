#!/usr/bin/env python3
"""生成斗神·破军高质感 Additive 模型纹理（fBm 噪声 + 非对称刀锋流光 + 锯齿熔岩裂隙）。"""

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

MASTER_SIZE = 256
SPECS = {
    "WarlordSlash.blp": 128,
    "WarlordFissure.blp": 128,
    "WarlordQuake.blp": 128,
    "WarlordVortex.blp": 128,
    "WarlordEmber.blp": 64,
}


def _hash2(ix: int, iy: int, seed: int) -> float:
    n = (ix * 374761393 + iy * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / 16777215.0


def _vnoise(x: float, y: float, seed: int) -> float:
    ix = math.floor(x)
    iy = math.floor(y)
    fx = x - ix
    fy = y - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)
    a = _hash2(ix, iy, seed)
    b = _hash2(ix + 1, iy, seed)
    c = _hash2(ix, iy + 1, seed)
    d = _hash2(ix + 1, iy + 1, seed)
    return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy


def _fbm(x: float, y: float, seed: int, octaves: int = 4) -> float:
    val = 0.0
    amp = 0.5
    freq = 1.0
    norm = 0.0
    for o in range(octaves):
        val += amp * _vnoise(x * freq, y * freq, seed + o * 17)
        norm += amp
        amp *= 0.5
        freq *= 2.05
    return val / max(1e-6, norm)


def _ramp_fire(t: float) -> tuple[int, int, int]:
    """暗血红 -> 烈焰橙 -> 炽白金的三阶热力色带。"""
    t = max(0.0, min(1.0, t))
    if t < 0.45:
        k = t / 0.45
        return (int(120 + 135 * k), int(18 + 68 * k), int(12 + 18 * k))
    if t < 0.82:
        k = (t - 0.45) / 0.37
        return (255, int(86 + 130 * k), int(30 + 75 * k))
    k = (t - 0.82) / 0.18
    return (255, int(216 + 38 * k), int(105 + 140 * k))


def _draw_slash() -> Image.Image:
    """非对称巨斧弧斩条带：u(0..1)=拖尾长度方向，v(0..1)=刃宽截面（前锋炽白锐边 + 后曳撕裂烈焰）。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    for y in range(MASTER_SIZE):
        v = y / (MASTER_SIZE - 1)  # 0 顶部外刃 -> 1 内侧拖尾
        for x in range(MASTER_SIZE):
            u = x / (MASTER_SIZE - 1)  # 0 尾 -> 1 锋头
            n = _fbm(u * 6.5, v * 10.0, 101, 4)
            # 锋头在 u=0.88 处达峰值，尾端渐变消散
            u_env = math.sin(min(1.0, u / 0.90) * math.pi * 0.5) ** 1.1
            if u > 0.84:
                u_env *= max(0.0, (1.0 - u) / 0.16)
            # 边缘噪声撕裂丝缕
            edge_dist = abs(v - 0.36)
            streak = max(0.0, 1.0 - edge_dist / (0.30 + 0.18 * n))
            streak = streak ** 1.45
            # 多道细锐刀纹
            rib = 0.55 + 0.45 * math.sin((v * 22.0 + n * 4.5) * math.pi)
            val = u_env * streak * (0.52 + 0.48 * n) * (0.72 + 0.28 * rib)
            # 锋刃极亮高光带
            blade_core = max(0.0, 1.0 - abs(v - 0.22) / 0.085) * (u ** 0.7) * (1.0 if u < 0.94 else (1.0 - u) / 0.06)
            energy = min(1.0, val * 1.15 + blade_core * 0.85)
            alpha = int(min(255, max(0.0, energy * 255)))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                r, g, b = _ramp_fire(min(1.0, val * 0.9 + blade_core * 0.95))
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_fissure() -> Image.Image:
    """定向地裂熔岩纹：沿纵向轴线分叉的锯齿岩浆裂缝与热浪外晕（用于地面蓄力预览与天崩冲击）。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    for y in range(MASTER_SIZE):
        v = y / (MASTER_SIZE - 1)  # 0=后端 -> 1=前端
        env_v = math.sin(v * math.pi) ** 0.55
        for x in range(MASTER_SIZE):
            u = (x / (MASTER_SIZE - 1)) * 2.0 - 1.0  # -1..1
            warp = (_fbm(u * 4.0 + 3.0, v * 9.0, 202, 4) - 0.5) * 0.26
            dist_main = abs(u + warp)
            # 主干熔岩裂口 + 两条斜生支裂纹
            crack1 = math.exp(-((dist_main / 0.085) ** 2))
            branch_a = abs((u - 0.34 * math.sin(v * 7.5 + 0.6)) + warp * 0.7)
            crack2 = 0.78 * math.exp(-((branch_a / 0.055) ** 2))
            branch_b = abs((u + 0.38 * math.cos(v * 6.5)) + warp * 0.7)
            crack3 = 0.72 * math.exp(-((branch_b / 0.055) ** 2))

            noise_tex = _fbm(u * 7.0 + 8.0, v * 12.0, 303, 3)
            # 外圈边框导引线（清晰告知玩家蓄力作用走廊）
            rail = max(0.0, 1.0 - abs(abs(u) - 0.82) / 0.09) * 0.52 * (0.7 + 0.3 * noise_tex)
            glow = math.exp(-((abs(u) / 0.52) ** 2)) * 0.30 * noise_tex
            energy = min(1.0, (max(crack1, crack2, crack3) * (0.75 + 0.40 * noise_tex) + rail + glow) * env_v)
            # 左右边缘强衰减到 0
            edge_fade = max(0.0, min(1.0, (0.96 - abs(u)) / 0.12))
            energy *= edge_fade
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                r, g, b = _ramp_fire(min(1.0, max(crack1, crack2, crack3) * 0.95 + rail * 0.35))
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_quake() -> Image.Image:
    """辐射震地裂环：中心硬边冲击波 + 12 道不规则断裂射线 + 内环热浪。"""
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
            n = _fbm(dx * 5.0 + 5.0, dy * 5.0 + 5.0, 404, 4)
            # 主冲击环（半径 ~0.82）+ 内次环（半径 ~0.46）
            ring_outer = math.exp(-(((rad - (0.80 + (n - 0.5) * 0.07)) / 0.085) ** 2))
            ring_inner = 0.72 * math.exp(-(((rad - (0.48 + (n - 0.5) * 0.05)) / 0.065) ** 2))
            # 放射裂隙齿纹
            spoke = abs(math.sin(ang * 6.0 + n * 1.8)) ** 5.0
            radial_fade = math.sin(min(1.0, rad / 0.92) * math.pi) ** 0.7
            rays = spoke * radial_fade * 0.85
            energy = min(1.0, (ring_outer + ring_inner + rays) * (0.75 + 0.35 * n))
            edge_fade = max(0.0, min(1.0, (0.96 - rad) / 0.10))
            energy *= edge_fade
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                r, g, b = _ramp_fire(min(1.0, ring_outer * 0.95 + rays * 0.75 + ring_inner * 0.5))
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_vortex() -> Image.Image:
    """蓄力聚能/燃血气旋：螺旋向心聚拢的高温能量丝缕。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    cx = (MASTER_SIZE - 1) / 2.0
    for y in range(MASTER_SIZE):
        for x in range(MASTER_SIZE):
            dx = (x - cx) / (MASTER_SIZE * 0.48)
            dy = (y - cx) / (MASTER_SIZE * 0.48)
            rad = math.sqrt(dx * dx + dy * dy)
            if rad >= 0.98 or rad < 0.08:
                px[x, y] = (0, 0, 0, 0)
                continue
            ang = math.atan2(dy, dx)
            n = _fbm(dx * 5.0 + 9.0, dy * 5.0 + 9.0, 505, 4)
            swirl = math.sin(ang * 4.0 + rad * 10.5 + n * 2.4) * 0.5 + 0.5
            swirl = swirl ** 2.2
            ring = math.exp(-(((rad - 0.62) / 0.24) ** 2))
            core_ring = math.exp(-(((rad - 0.84) / 0.065) ** 2)) * 0.85
            energy = min(1.0, (swirl * ring * 1.25 + core_ring) * (0.72 + 0.42 * n))
            edge_fade = max(0.0, min(1.0, (0.96 - rad) / 0.10)) * max(0.0, min(1.0, (rad - 0.08) / 0.10))
            energy *= edge_fade
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                r, g, b = _ramp_fire(min(1.0, energy * 1.05))
                px[x, y] = (r, g, b, alpha)
    return img


def _draw_ember() -> Image.Image:
    """ParticleEmitter2 专用柔边高能火星余烬粒子贴图。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    cx = (MASTER_SIZE - 1) / 2.0
    for y in range(MASTER_SIZE):
        for x in range(MASTER_SIZE):
            dx = (x - cx) / (MASTER_SIZE * 0.45)
            dy = (y - cx) / (MASTER_SIZE * 0.45)
            # 略拉长的火星核
            rad = math.sqrt((dx * 1.15) ** 2 + (dy * 0.85) ** 2)
            if rad >= 1.0:
                px[x, y] = (0, 0, 0, 0)
                continue
            halo = (1.0 - rad) ** 2.4
            core = math.exp(-((rad / 0.30) ** 2))
            energy = min(1.0, halo * 0.8 + core * 0.9)
            alpha = int(min(255, energy * 255))
            if alpha <= 2:
                px[x, y] = (0, 0, 0, 0)
            else:
                r, g, b = _ramp_fire(min(1.0, core * 0.95 + halo * 0.55))
                px[x, y] = (r, g, b, alpha)
    return img


BUILDERS = {
    "WarlordSlash.blp": _draw_slash,
    "WarlordFissure.blp": _draw_fissure,
    "WarlordQuake.blp": _draw_quake,
    "WarlordVortex.blp": _draw_vortex,
    "WarlordEmber.blp": _draw_ember,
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
        draw.text((x, y + 132), name[:-4].replace("Warlord", ""), fill="#E7BD63")
    sheet.save(ART / "previews" / "warlord-textures.png")


def main() -> None:
    parser = argparse.ArgumentParser(description="生成并校验斗神·破军高质感 Additive 贴图")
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
    print(f"完成: {len(TEXTURE_BLPS)} 张破军黑底预乘纹理校验通过（总体积 {total_kb:.1f} KB）")


if __name__ == "__main__":
    main()
