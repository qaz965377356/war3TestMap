#!/usr/bin/env python3

from pathlib import Path
import sys

from PIL import Image, ImageChops, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from vela_asset_manifest import ART, MODEL_MDXS

PREVIEWS = ART / "previews"
BLOOMS = ("VelaBloomFire", "VelaBloomFrost", "VelaBloomThunder")


def _additive_on_dark(base: Image.Image, *layers: Image.Image) -> Image.Image:
    out = base.convert("RGB")
    for layer in layers:
        out = ImageChops.add(out, layer.convert("RGB"))
    return out


def compose_blooms():
    sheet = Image.new("RGB", (3 * 540, 600), "#0A0E16")
    draw = ImageDraw.Draw(sheet)
    ring = Image.open(PREVIEWS / "VelaRuneRing.png").convert("RGB")
    dark_cell = Image.new("RGB", (512, 512), "#0A0E16")
    for index, name in enumerate(BLOOMS):
        bloom = Image.open(PREVIEWS / f"{name}.png").convert("RGB").resize((384, 384), Image.Resampling.LANCZOS)
        bloom_padded = Image.new("RGB", (512, 512), "#000000")
        bloom_padded.paste(bloom, (64, 64))
        cell = _additive_on_dark(dark_cell, ring, bloom_padded)
        x = index * 540
        sheet.paste(cell, (x + 14, 12))
        draw.text((x + 16, 536), name.replace("VelaBloom", "") + " + RuneRing (Additive)", fill="#E7BD63")
        draw.text((x + 16, 558), "Composition preview; original War3 impacts not rendered", fill="#CBD5E1")
    sheet.save(PREVIEWS / "vela-elemental-blooms.png")


def compose_models():
    sheet = Image.new("RGB", (3 * 256, 3 * 290), "#0A0E16")
    draw = ImageDraw.Draw(sheet)
    dark_tile = Image.new("RGB", (256, 256), "#0A0E16")
    for index, mdx_name in enumerate(MODEL_MDXS):
        name = Path(mdx_name).stem
        img = Image.open(PREVIEWS / f"{name}.png").convert("RGB").resize((256, 256), Image.Resampling.LANCZOS)
        tile = _additive_on_dark(dark_tile, img)
        x, y = (index % 3) * 256, (index // 3) * 290
        sheet.paste(tile, (x, y))
        draw.text((x + 8, y + 260), name, fill="#E7BD63")
    sheet.save(PREVIEWS / "vela-models.png")


def main():
    compose_blooms()
    compose_models()
    print("完成: 元素绽放合成预览与 9 模型总览已生成")


if __name__ == "__main__":
    main()
