#!/usr/bin/env python3

import argparse
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_ui_textures import decode_and_verify_blp1, encode_blp1_paletted
from vela_asset_manifest import ART, OUT, TEXTURE_BLPS

TEXTURES = {
    "VelaOrbFire.blp": ("#FF6B4A", "Orb"),
    "VelaOrbFrost.blp": ("#5CE1E6", "Orb"),
    "VelaOrbThunder.blp": ("#C084FC", "Orb"),
    "VelaRunes.blp": ("#E7BD63", "Runes"),
    "VelaNova.blp": ("#C084FC", "Nova"),
    "VelaPrism.blp": ("#B86BFF", "Prism"),
    "VelaBloomFire.blp": ("#FF6B4A", "FireBloom"),
    "VelaBloomFrost.blp": ("#5CE1E6", "FrostBloom"),
    "VelaBloomThunder.blp": ("#C084FC", "ThunderBloom"),
}


def rgb(value):
    value = value.lstrip("#")
    return tuple(int(value[i : i + 2], 16) for i in (0, 2, 4))


def texture(accent, style):
    img = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    px = img.load()
    r, g, b = rgb(accent)
    for y in range(256):
        for x in range(256):
            distance = ((x - 127.5) ** 2 + (y - 127.5) ** 2) ** 0.5 / 127.5
            alpha = int(max(0.0, 1.0 - distance) ** 2 * 82)
            px[x, y] = (r, g, b, alpha)
    draw = ImageDraw.Draw(img)
    color = (r, g, b, 255)
    draw.ellipse((20, 20, 236, 236), outline=color, width=10)
    draw.ellipse((48, 48, 208, 208), outline=color, width=4)
    count = 8 if style == "Prism" else 6
    for i in range(count):
        angle = i * math.tau / count
        x, y = 128 + 82 * math.cos(angle), 128 + 82 * math.sin(angle)
        draw.polygon([(x, y - 14), (x + 11, y), (x, y + 14), (x - 11, y)], outline=color, width=4)
    if style == "Orb":
        draw.polygon([(128, 52), (166, 128), (128, 204), (90, 128)], outline=color, width=8)
        draw.line((128, 66, 116, 124, 136, 139, 122, 190), fill=color, width=5)
    elif style == "Nova":
        for i in range(4):
            angle = i * math.pi / 2
            x1, y1 = 128 + 48 * math.cos(angle), 128 + 48 * math.sin(angle)
            x2, y2 = 128 + 25 * math.cos(angle), 128 + 25 * math.sin(angle)
            draw.line((x1, y1, x2, y2), fill=color, width=8)
    elif style == "FireBloom":
        for i in range(6):
            angle = i * math.tau / 6
            x, y = 128 + 72 * math.cos(angle), 128 + 72 * math.sin(angle)
            draw.polygon([(x, y - 30), (x + 16, y + 4), (x, y + 22), (x - 12, y + 4)], outline=color, width=6)
        draw.polygon([(128, 70), (145, 128), (128, 186), (111, 128)], outline=color, width=8)
    elif style == "FrostBloom":
        for i in range(6):
            angle = i * math.tau / 6
            x1, y1 = 128 + 30 * math.cos(angle), 128 + 30 * math.sin(angle)
            x2, y2 = 128 + 106 * math.cos(angle), 128 + 106 * math.sin(angle)
            draw.line((x1, y1, x2, y2), fill=color, width=8)
            draw.polygon([(x2, y2 - 15), (x2 + 12, y2), (x2, y2 + 15), (x2 - 12, y2)], outline=color, width=4)
        draw.polygon([(128, 70), (151, 128), (128, 186), (105, 128)], outline=color, width=7)
    elif style == "ThunderBloom":
        for i in range(6):
            angle = i * math.tau / 6
            points = []
            for j, radius in enumerate((20, 48, 42, 82, 72, 112)):
                spoke_angle = angle + (0.09 if j % 2 else -0.09)
                points.append((128 + radius * math.cos(spoke_angle), 128 + radius * math.sin(spoke_angle)))
            draw.line(points, fill=color, width=6)
        draw.polygon([(128, 65), (151, 128), (128, 191), (105, 128)], outline=color, width=7)
    else:
        draw.polygon([(128, 50), (164, 128), (128, 206), (92, 128)], outline=color, width=7)
        draw.line((128, 62, 128, 194), fill=color, width=4)
    return img


def write_texture(name, accent, style):
    source = texture(accent, style)
    source.save(ART / "textures" / f"{name[:-4]}.png")
    final = source.quantize(colors=256, method=Image.Quantize.FASTOCTREE).convert("RGBA")
    final.save(ART / "textures" / "final" / f"{name[:-4]}.png")
    path = OUT / "textures" / name
    path.write_bytes(encode_blp1_paletted(final))
    decode_and_verify_blp1(path, final)


def contact_sheet():
    sheet = Image.new("RGBA", (3 * 272, 3 * 272), "#0A0E16")
    for index, name in enumerate(TEXTURE_BLPS):
        img = Image.open(ART / "textures" / "final" / f"{name[:-4]}.png").convert("RGBA")
        sheet.alpha_composite(img, ((index % 3) * 272 + 8, (index // 3) * 272 + 8))
    sheet.save(ART / "previews" / "vela-textures.png")


def main():
    parser = argparse.ArgumentParser(description="生成并校验维拉模型纹理")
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
            expected = Image.open(ART / "textures" / "final" / f"{name[:-4]}.png").convert("RGBA")
            decode_and_verify_blp1(OUT / "textures" / name, expected)
    if not args.verify_only:
        contact_sheet()
    print(f"完成: {len(TEXTURE_BLPS)} 张维拉模型纹理校验通过")


if __name__ == "__main__":
    main()
