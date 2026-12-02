#!/usr/bin/env python3

import argparse
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from vela_asset_manifest import ART, OUT, TEXTURE_BLPS
from war3_art_lib import (
    decode_and_verify_blp1,
    draw_soft_glow,
    hex_to_rgb,
    premultiply_additive,
    quantize_rgb_keep_alpha,
    write_and_verify_blp,
)

MASTER_SIZE = 256
TEX_SIZE = 128

TEXTURES = {
    "VelaOrb.blp": ("#FFFFFF", "Orb"),
    "VelaRunes.blp": ("#E7BD63", "Runes"),
    "VelaNova.blp": ("#C084FC", "Nova"),
    "VelaPrism.blp": ("#B86BFF", "Prism"),
    "VelaBloomFire.blp": ("#FF6B4A", "FireBloom"),
    "VelaBloomFrost.blp": ("#5CE1E6", "FrostBloom"),
    "VelaBloomThunder.blp": ("#C084FC", "ThunderBloom"),
}


def _radial_falloff_mask(img: Image.Image, inner_r: float = 0.0, outer_r: float = 122.0) -> Image.Image:
    rgba = img.convert("RGBA")
    px = rgba.load()
    w, h = rgba.size
    cx, cy = (w - 1) / 2.0, (h - 1) / 2.0
    for y in range(h):
        for x in range(w):
            dist = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            if dist >= outer_r:
                px[x, y] = (0, 0, 0, 0)
            elif dist > inner_r:
                k = 1.0 - (dist - inner_r) / (outer_r - inner_r)
                r, g, b, a = px[x, y]
                px[x, y] = (r, g, b, int(a * k))
    return rgba


def _draw_radial_texture(accent: str, style: str) -> Image.Image:
    """绘制圆形径向法阵/法球纹理（256×256 超采样）。外圈严格对齐半径 106px。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))
    px = img.load()
    ar, ag, ab = hex_to_rgb(accent)
    for y in range(MASTER_SIZE):
        for x in range(MASTER_SIZE):
            dist = (((x - 127.5) ** 2 + (y - 127.5) ** 2) ** 0.5) / 118.0
            if dist < 1.0:
                alpha = int(((1.0 - dist) ** 2.1) * 95)
                px[x, y] = (ar, ag, ab, alpha)

    color = (ar, ag, ab, 255)
    core_white = (255, 250, 240, 255)

    def _glow(draw):
        gcol = (ar, ag, ab, 170)
        draw.ellipse((22, 22, 234, 234), outline=gcol, width=18)
        if style == "Nova":
            draw.ellipse((75, 75, 181, 181), outline=gcol, width=10)
        else:
            draw.ellipse((50, 50, 206, 206), outline=gcol, width=8)
        if style in ("Orb", "Prism"):
            draw.polygon([(128, 50), (168, 128), (128, 206), (88, 128)], outline=gcol, width=14)

    draw_soft_glow(img, _glow, blur_radius=7.0)
    draw = ImageDraw.Draw(img)

    # 外圈半径精确位于 106px（256×256 坐标系）
    draw.ellipse((22, 22, 234, 234), outline=color, width=10)
    if style == "Nova":
        # 内环半径 53px（与 VelaNovaRing 几何 90/180 一致）
        draw.ellipse((75, 75, 181, 181), outline=color, width=6)
    else:
        draw.ellipse((50, 50, 206, 206), outline=color, width=4)

    count = 8 if style == "Prism" else 6
    rune_r = 86 if style in ("Prism", "Runes") else 82
    for i in range(count):
        angle = i * math.tau / count
        x, y = 128 + rune_r * math.cos(angle), 128 + rune_r * math.sin(angle)
        draw.polygon([(x, y - 14), (x + 11, y), (x, y + 14), (x - 11, y)], outline=color, width=4)

    if style == "Orb":
        draw.polygon([(128, 52), (166, 128), (128, 204), (90, 128)], outline=color, width=8)
        draw.line((128, 66, 116, 124, 136, 139, 122, 190), fill=core_white, width=6)
    elif style == "Nova":
        for i in range(4):
            angle = i * math.pi / 2
            x1, y1 = 128 + 48 * math.cos(angle), 128 + 48 * math.sin(angle)
            x2, y2 = 128 + 24 * math.cos(angle), 128 + 24 * math.sin(angle)
            draw.line((x1, y1, x2, y2), fill=core_white, width=7)
    elif style == "Prism":
        gold = (231, 189, 99, 255)
        draw.polygon([(128, 54), (168, 128), (128, 202), (88, 128)], outline=gold, width=7)
        draw.line((128, 64, 128, 192), fill=core_white, width=5)
        draw.line((96, 128, 160, 128), fill=gold, width=4)
    else:
        draw.polygon([(128, 52), (164, 128), (128, 204), (92, 128)], outline=color, width=7)
        draw.line((128, 64, 128, 192), fill=core_white, width=4)

    return _radial_falloff_mask(img, inner_r=108.0, outer_r=124.0)


def _draw_bloom_strip(style: str) -> Image.Image:
    """绘制 3D 局部 UV 专用纵向条带贴图（y=255 为底座 v=0，y=0 为尖端 v=1）。"""
    img = Image.new("RGBA", (MASTER_SIZE, MASTER_SIZE), (0, 0, 0, 0))

    if style == "FireBloom":
        outer = (255, 107, 74, 240)
        mid = (255, 169, 77, 255)
        core = (255, 243, 190, 255)

        def _glow(draw):
            draw.polygon([(128, 14), (206, 178), (166, 242), (90, 242), (50, 178)], fill=(255, 82, 38, 190))

        draw_soft_glow(img, _glow, blur_radius=12.0)
        draw = ImageDraw.Draw(img)
        draw.polygon([(128, 18), (192, 172), (160, 238), (96, 238), (64, 172)], fill=outer)
        draw.polygon([(128, 42), (168, 174), (146, 228), (110, 228), (88, 174)], fill=mid)
        draw.polygon([(128, 72), (148, 174), (136, 218), (120, 218), (108, 174)], fill=core)
        # 顶部两簇火星飞溅
        draw.ellipse((94, 48, 106, 60), fill=mid)
        draw.ellipse((154, 60, 164, 70), fill=core)

    elif style == "FrostBloom":
        body = (92, 225, 230, 240)
        shade = (38, 178, 196, 240)
        edge = (224, 254, 255, 255)

        def _glow(draw):
            draw.polygon([(128, 12), (186, 152), (162, 242), (94, 242), (70, 152)], fill=(92, 225, 230, 175))

        draw_soft_glow(img, _glow, blur_radius=10.0)
        draw = ImageDraw.Draw(img)
        draw.polygon([(128, 14), (180, 154), (158, 240), (128, 240)], fill=shade)
        draw.polygon([(128, 14), (128, 240), (98, 240), (76, 154)], fill=body)
        draw.polygon([(128, 14), (180, 154), (158, 240), (98, 240), (76, 154)], outline=edge, width=5)
        draw.line((128, 18, 128, 236), fill=edge, width=6)
        draw.line((82, 154, 128, 126, 174, 154), fill=edge, width=4)

    elif style == "ThunderBloom":
        aura = (192, 132, 252, 225)
        core = (246, 234, 255, 255)
        spine = [(128, 242), (104, 194), (150, 150), (102, 104), (144, 58), (128, 14)]
        branch_l = [(150, 150), (190, 118), (206, 86)]
        branch_r = [(102, 104), (62, 74), (48, 46)]

        def _glow(draw):
            draw.line(spine, fill=(176, 100, 255, 200), width=26)
            draw.line(branch_l, fill=(176, 100, 255, 160), width=14)
            draw.line(branch_r, fill=(176, 100, 255, 160), width=14)

        draw_soft_glow(img, _glow, blur_radius=10.0)
        draw = ImageDraw.Draw(img)
        draw.line(spine, fill=aura, width=16)
        draw.line(branch_l, fill=aura, width=9)
        draw.line(branch_r, fill=aura, width=9)
        draw.line(spine, fill=core, width=6)
        draw.line(branch_l, fill=core, width=3)
        draw.line(branch_r, fill=core, width=3)
    else:
        raise ValueError(style)

    # 确保条带纹理四周（u=0/1 与 v=0/1 边界）平滑衰减到绝对透明黑
    px = img.load()
    for y in range(MASTER_SIZE):
        vy = min(y, MASTER_SIZE - 1 - y)
        ky = min(1.0, vy / 16.0)
        for x in range(MASTER_SIZE):
            vx = min(x, MASTER_SIZE - 1 - x)
            kx = min(1.0, vx / 22.0)
            k = kx * ky
            if k < 1.0:
                r, g, b, a = px[x, y]
                px[x, y] = (r, g, b, int(a * k))
    return img


def build_texture(accent: str, style: str) -> Image.Image:
    if style in ("FireBloom", "FrostBloom", "ThunderBloom"):
        return _draw_bloom_strip(style)
    return _draw_radial_texture(accent, style)


def write_texture(name: str, accent: str, style: str) -> None:
    master = build_texture(accent, style)
    master.save(ART / "textures" / f"{name[:-4]}.png")
    resized = master.resize((TEX_SIZE, TEX_SIZE), Image.Resampling.LANCZOS)
    premul = premultiply_additive(resized)
    final = quantize_rgb_keep_alpha(premul, zero_transparent_rgb=True)
    final.save(ART / "textures" / "final" / f"{name[:-4]}.png")
    write_and_verify_blp(OUT / "textures" / name, final)


def verify_texture_semantics(name: str) -> None:
    expected = Image.open(ART / "textures" / "final" / f"{name[:-4]}.png").convert("RGBA")
    if expected.size != (TEX_SIZE, TEX_SIZE):
        raise AssertionError(f"{name}: 纹理尺寸应为 {TEX_SIZE}x{TEX_SIZE}，实际为 {expected.size}")
    pixels = list(expected.getdata())
    rgbs = {(r, g, b) for r, g, b, _ in pixels}
    alphas = [a for _, _, _, a in pixels]
    zero_alpha_nonblack = [(r, g, b) for r, g, b, a in pixels if a == 0 and (r, g, b) != (0, 0, 0)]
    if min(alphas) != 0:
        raise AssertionError(f"{name}: alpha_min 必须为 0，实际为 {min(alphas)}")
    if len(rgbs) <= 1:
        raise AssertionError(f"{name}: unique_rgb 必须 > 1，实际为 {len(rgbs)}")
    if zero_alpha_nonblack:
        raise AssertionError(f"{name}: 存在 alpha=0 但 RGB 非黑像素: {zero_alpha_nonblack[:3]}")
    decode_and_verify_blp1(OUT / "textures" / name, expected)


def contact_sheet():
    cols = 4
    rows = 2
    cell = 152
    sheet = Image.new("RGBA", (cols * cell, rows * cell), "#0A0E16")
    draw = ImageDraw.Draw(sheet)
    for index, name in enumerate(TEXTURE_BLPS):
        img = Image.open(ART / "textures" / "final" / f"{name[:-4]}.png").convert("RGBA")
        x = (index % cols) * cell + 12
        y = (index // cols) * cell + 6
        sheet.alpha_composite(img, (x, y))
        draw.text((x, y + TEX_SIZE + 4), name[:-4], fill="#E7BD63")
    sheet.save(ART / "previews" / "vela-textures.png")


def main():
    parser = argparse.ArgumentParser(description="生成并校验维拉模型纹理（128×128 黑底预乘 BLP1）")
    parser.add_argument("--verify", action="store_true")
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    (ART / "textures" / "final").mkdir(parents=True, exist_ok=True)
    (ART / "previews").mkdir(parents=True, exist_ok=True)
    (OUT / "textures").mkdir(parents=True, exist_ok=True)

    if not args.verify_only:
        for name, (accent, style) in TEXTURES.items():
            write_texture(name, accent, style)

    if args.verify or args.verify_only:
        for name in TEXTURE_BLPS:
            verify_texture_semantics(name)

    if not args.verify_only:
        contact_sheet()

    total_kb = sum((OUT / "textures" / name).stat().st_size for name in TEXTURE_BLPS) / 1024.0
    print(f"完成: {len(TEXTURE_BLPS)} 张 128×128 黑底预乘纹理校验通过（总体积 {total_kb:.1f} KB）")


if __name__ == "__main__":
    main()
