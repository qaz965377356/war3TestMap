#!/usr/bin/env python3

from pathlib import Path
import sys

from PIL import Image, ImageChops, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from dragonknight_asset_manifest import ART, MODEL_MDXS

PREVIEWS = ART / "previews"


def _on_dark(layer: Image.Image) -> Image.Image:
    base = Image.new("RGB", layer.size, "#0A0E16")
    return ImageChops.add(base, layer.convert("RGB"))


def compose_models():
    cols, rows = 3, 2
    sheet = Image.new("RGB", (cols * 256, rows * 290), "#0A0E16")
    draw = ImageDraw.Draw(sheet)
    for idx, mdx_name in enumerate(MODEL_MDXS):
        name = Path(mdx_name).stem
        img = Image.open(PREVIEWS / f"{name}.png").convert("RGB").resize((256, 256), Image.Resampling.LANCZOS)
        tile = _on_dark(img)
        x, y = (idx % cols) * 256, (idx // cols) * 290
        sheet.paste(tile, (x, y))
        draw.text((x + 8, y + 260), name, fill="#E7BD63")
    sheet.save(PREVIEWS / "dragonknight-models.png")


def compose_dynamics():
    """合成每个模型 Birth / Peak / Afterglow 三帧动态演变接触表。"""
    cell = 200
    cols = 4
    rows = len(MODEL_MDXS)
    sheet = Image.new("RGB", (cols * cell, rows * (cell + 26)), "#0A0E16")
    draw = ImageDraw.Draw(sheet)
    for r, mdx_name in enumerate(MODEL_MDXS):
        name = Path(mdx_name).stem
        y = r * (cell + 26)
        draw.text((10, y + 88), name.replace("Dragon", ""), fill="#E7BD63")
        for c, tag in enumerate(("birth", "peak", "after"), start=1):
            img = Image.open(PREVIEWS / f"{name}_{tag}.png").convert("RGB").resize((cell, cell), Image.Resampling.LANCZOS)
            tile = _on_dark(img)
            x = c * cell
            sheet.paste(tile, (x, y))
            draw.text((x + 8, y + cell + 4), f"{tag}", fill="#CBD5E1")
    sheet.save(PREVIEWS / "dragonknight-dynamics.png")


def main():
    compose_models()
    compose_dynamics()
    print("完成: 龙裔骑士 6 模型总览与 Birth/Peak/Afterglow 动态演变图已生成")


if __name__ == "__main__":
    main()
