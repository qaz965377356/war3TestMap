#!/usr/bin/env python3

from pathlib import Path

from PIL import Image, ImageDraw

from vela_asset_manifest import ART, MODEL_MDXS

PREVIEWS = ART / "previews"
BLOOMS = ("VelaBloomFire", "VelaBloomFrost", "VelaBloomThunder")


def compose_blooms():
    sheet = Image.new("RGBA", (3 * 540, 600), "#0A0E16")
    draw = ImageDraw.Draw(sheet)
    ring = Image.open(PREVIEWS / "VelaRuneRing.png").convert("RGBA")
    for index, name in enumerate(BLOOMS):
        bloom = Image.open(PREVIEWS / f"{name}.png").convert("RGBA").resize((384, 384), Image.Resampling.LANCZOS)
        cell = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
        cell.alpha_composite(ring)
        cell.alpha_composite(bloom, (64, 64))
        x = index * 540
        sheet.alpha_composite(cell, (x + 14, 12))
        draw.text((x + 16, 536), name.replace("VelaBloom", "") + " + RuneRing", fill="#E7BD63")
        draw.text((x + 16, 558), "Composition preview; original War3 impacts not rendered", fill="#CBD5E1")
    sheet.save(PREVIEWS / "vela-elemental-blooms.png")


def compose_models():
    sheet = Image.new("RGBA", (3 * 256, 3 * 290), "#0A0E16")
    draw = ImageDraw.Draw(sheet)
    for index, mdx_name in enumerate(MODEL_MDXS):
        name = Path(mdx_name).stem
        img = Image.open(PREVIEWS / f"{name}.png").convert("RGBA").resize((256, 256), Image.Resampling.LANCZOS)
        x, y = (index % 3) * 256, (index // 3) * 290
        sheet.alpha_composite(img, (x, y))
        draw.text((x + 8, y + 260), name, fill="#E7BD63")
    sheet.save(PREVIEWS / "vela-models.png")


def main():
    compose_blooms()
    compose_models()
    print("完成: 元素绽放合成预览与 9 模型总览已生成")


if __name__ == "__main__":
    main()
