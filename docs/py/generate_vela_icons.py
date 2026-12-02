#!/usr/bin/env python3

import argparse
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_ui_textures import decode_and_verify_blp1, encode_blp1_paletted
from vela_asset_manifest import ART, ICON_BLPS, OUT

COLORS = {"Fire": "#FF6B4A", "Frost": "#5CE1E6", "Thunder": "#C084FC"}


def rgb(value):
    value = value.lstrip("#")
    return tuple(int(value[i : i + 2], 16) for i in (0, 2, 4))


def background(accent):
    img = Image.new("RGBA", (128, 128))
    px = img.load()
    ar, ag, ab = rgb(accent)
    for y in range(128):
        for x in range(128):
            distance = min(1.0, ((x - 63.5) ** 2 + (y - 63.5) ** 2) ** 0.5 / 90)
            glow = (1 - distance) * 0.22
            px[x, y] = (
                int(16 + (ar - 16) * glow),
                int(21 + (ag - 21) * glow),
                int(33 + (ab - 33) * glow),
                255,
            )
    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle((3, 3, 124, 124), radius=13, outline="#B5924D", width=3)
    draw.rounded_rectangle((7, 7, 120, 120), radius=10, outline="#2E3950", width=2)
    return img


def symbol(img, kind, accent):
    draw = ImageDraw.Draw(img)
    color = rgb(accent) + (255,)
    gold = "#E7BD63"
    if kind == "Burst":
        draw.polygon([(64, 28), (82, 61), (64, 96), (46, 61)], outline=color, width=6)
        draw.line((64, 33, 58, 58, 70, 67, 59, 91), fill=gold, width=4)
        rays = [
            (64, 15, 0, 13),
            (25, 38, 12, 9),
            (103, 38, -12, 9),
            (23, 91, 14, -8),
            (105, 91, -14, -8),
            (64, 113, 0, -13),
        ]
        for x, y, dx, dy in rays:
            draw.line((x, y, x + dx, y + dy), fill=color, width=7)
    elif kind == "Nova":
        draw.ellipse((22, 22, 106, 106), outline=color, width=5)
        draw.ellipse((43, 43, 85, 85), outline=gold, width=4)
        for x, y, dx, dy in [(64, 26, 0, 17), (26, 64, 17, 0), (102, 64, -17, 0), (64, 102, 0, -17)]:
            draw.line((x, y, x + dx, y + dy), fill=color, width=6)
        draw.polygon(
            [(64, 48), (71, 61), (84, 64), (71, 70), (64, 83), (57, 70), (44, 64), (57, 61)],
            fill=color,
        )
    elif kind == "Shift":
        gems = [
            ((50, 15, 78, 43), COLORS["Fire"]),
            ((20, 69, 48, 97), COLORS["Frost"]),
            ((80, 69, 108, 97), COLORS["Thunder"]),
        ]
        for box, element_color in gems:
            draw.polygon(
                [(box[0] + 14, box[1]), (box[2], box[1] + 14), (box[0] + 14, box[3]), (box[0], box[1] + 14)],
                fill=rgb(element_color) + (255,),
            )
        draw.arc((22, 22, 106, 106), 205, 335, fill=gold, width=5)
        draw.arc((22, 22, 106, 106), 25, 155, fill=gold, width=5)
        draw.polygon([(101, 28), (108, 39), (94, 39)], fill=gold)
        draw.polygon([(27, 100), (20, 89), (34, 89)], fill=gold)
        draw.ellipse((58, 58, 70, 70), fill=gold)
    elif kind == "PrismStorm":
        draw.polygon([(64, 13), (87, 45), (64, 74), (41, 45)], outline=color, width=5)
        draw.line((64, 17, 64, 70), fill=gold, width=3)
        for x, element_color in [(45, COLORS["Fire"]), (64, COLORS["Frost"]), (83, COLORS["Thunder"])]:
            draw.line((64, 70, x, 96), fill=rgb(element_color) + (255,), width=5)
        for i in range(8):
            angle = i * math.pi / 4
            x, y = 64 + 43 * math.cos(angle), 91 + 22 * math.sin(angle)
            draw.ellipse((x - 3, y - 3, x + 3, y + 3), fill=gold)
    elif kind == "Element":
        draw.polygon([(64, 20), (86, 64), (64, 108), (42, 64)], outline=color, width=9)
        draw.line((64, 34, 57, 63, 69, 71, 61, 94), fill=color, width=6)
    elif kind == "Prism":
        draw.polygon([(64, 17), (91, 64), (64, 111), (37, 64)], outline=color, width=8)
        draw.line((64, 23, 64, 104), fill=gold, width=5)
        draw.line((43, 64, 85, 64), fill=gold, width=4)
    else:
        raise ValueError(kind)
    return img


def finalize(img):
    resized = img.resize((64, 64), Image.Resampling.LANCZOS)
    return resized.quantize(colors=256, method=Image.Quantize.FASTOCTREE).convert("RGBA")


def disabled(img):
    gray = ImageEnhance.Color(img).enhance(0.18)
    dark = ImageEnhance.Brightness(gray).enhance(0.52)
    return dark.quantize(colors=256, method=Image.Quantize.FASTOCTREE).convert("RGBA")


def write_blp(name, final):
    final.save(ART / "icons" / "final" / f"{name[:-4]}.png")
    path = OUT / "icons" / name
    path.write_bytes(encode_blp1_paletted(final))
    decode_and_verify_blp1(path, final)


def generate():
    specs = []
    for kind in ("Burst", "Nova"):
        for element, color in COLORS.items():
            specs.append((f"Vela{kind}{element}", kind, color))
    specs += [
        ("VelaShift", "Shift", COLORS["Thunder"]),
        ("VelaPrismStorm", "PrismStorm", "#B86BFF"),
    ]
    for name, kind, color in specs:
        source = symbol(background(color), kind, color)
        source.save(ART / "icons" / f"{name}.png")
        final = finalize(source)
        write_blp(f"BTN{name}.blp", final)
        write_blp(f"DISBTN{name}.blp", disabled(final))
    for element, color in COLORS.items():
        source = symbol(Image.new("RGBA", (128, 128), (0, 0, 0, 0)), "Element", color)
        source.save(ART / "icons" / f"VelaElement{element}.png")
        write_blp(f"VelaElement{element}.blp", finalize(source))
    source = symbol(Image.new("RGBA", (128, 128), (0, 0, 0, 0)), "Prism", "#B86BFF")
    source.save(ART / "icons" / "VelaPrism.png")
    write_blp("VelaPrism.blp", finalize(source))


def contact_sheet():
    cell = 160
    sheet = Image.new("RGBA", (4 * cell, 5 * cell), "#0A0E16")
    draw = ImageDraw.Draw(sheet)
    for index, name in enumerate(ICON_BLPS):
        img = Image.open(ART / "icons" / "final" / f"{name[:-4]}.png").convert("RGBA")
        img = img.resize((112, 112), Image.Resampling.NEAREST)
        x = (index % 4) * cell
        y = (index // 4) * cell
        sheet.alpha_composite(img, (x + 24, y + 8))
        label = name[:-4].replace("Vela", "")
        draw.text((x + 8, y + 126), label, fill="#E7BD63")
    sheet.save(ART / "previews" / "vela-icons.png")


def main():
    parser = argparse.ArgumentParser(description="生成并校验维拉技能与状态栏图标")
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    (ART / "icons" / "final").mkdir(parents=True, exist_ok=True)
    (ART / "previews").mkdir(parents=True, exist_ok=True)
    (OUT / "icons").mkdir(parents=True, exist_ok=True)
    if not args.verify_only:
        generate()
    for name in ICON_BLPS:
        path = OUT / "icons" / name
        if not path.is_file():
            raise AssertionError(f"缺少图标: {path}")
        expected = Image.open(ART / "icons" / "final" / f"{name[:-4]}.png").convert("RGBA")
        decode_and_verify_blp1(path, expected)
    if not args.verify_only:
        contact_sheet()
    print(f"完成: {len(ICON_BLPS)} 张维拉图标 BLP 校验通过")


if __name__ == "__main__":
    main()
