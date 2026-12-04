#!/usr/bin/env python3
"""合成通用素材库 5 张接触表预览图，方便人工目检与图鉴展示。"""

from __future__ import annotations

import sys
from pathlib import Path
from typing import List, Tuple

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common_library_manifest import ART_DIR, ICON_SPECS, LIB_ROOT, MODEL_SPECS, TEXTURE_SPECS
from war3_art_lib import decode_blp1_to_rgba


def _draw_grid(
    items: List[Tuple[str, str, Image.Image]],
    cols: int,
    cell_w: int,
    cell_h: int,
    thumb_size: Tuple[int, int],
    bg: str,
    title: str,
    out_path: Path,
) -> None:
    if not items:
        return
    rows = (len(items) + cols - 1) // cols
    header_h = 38
    sheet = Image.new("RGBA", (cols * cell_w, header_h + rows * cell_h), bg)
    draw = ImageDraw.Draw(sheet)
    draw.text((14, 10), title, fill="#F2C864")

    tw, th = thumb_size
    for idx, (label_top, label_sub, img) in enumerate(items):
        cx = (idx % cols) * cell_w
        cy = header_h + (idx // cols) * cell_h
        thumb = img.convert("RGBA").resize((tw, th), Image.Resampling.LANCZOS)
        px = cx + (cell_w - tw) // 2
        py = cy + 10
        draw.rectangle((px - 2, py - 2, px + tw + 1, py + th + 1), outline="#2A3446", width=1)
        sheet.alpha_composite(thumb, (px, py))
        draw.text((cx + 10, py + th + 6), label_top, fill="#E8EEF8")
        if label_sub:
            draw.text((cx + 10, py + th + 22), label_sub, fill="#9AA7BA")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path)
    print(f"[SHEET] {out_path.name} ({len(items)} 项)")


def compose_all() -> None:
    previews = ART_DIR / "previews"
    previews.mkdir(parents=True, exist_ok=True)

    # 1. 装备图标（亮态 + 禁用态并排）
    icon_items = []
    for sp in ICON_SPECS:
        iid = sp["id"]
        btn = decode_blp1_to_rgba(LIB_ROOT / "common" / "icons" / f"BTN{iid}.blp").resize((96, 96), Image.Resampling.NEAREST)
        dis = decode_blp1_to_rgba(LIB_ROOT / "ReplaceableTextures" / "CommandButtonsDisabled" / f"DISBTN{iid}.blp").resize((96, 96), Image.Resampling.NEAREST)
        pair = Image.new("RGBA", (200, 96), (12, 16, 24, 255))
        pair.alpha_composite(btn, (0, 0))
        pair.alpha_composite(dis, (104, 0))
        kb_b = (LIB_ROOT / "common" / "icons" / f"BTN{iid}.blp").stat().st_size / 1024.0
        kb_d = (LIB_ROOT / "ReplaceableTextures" / "CommandButtonsDisabled" / f"DISBTN{iid}.blp").stat().st_size / 1024.0
        icon_items.append((f"BTN{iid}", f"{kb_b:.1f}K / DIS {kb_d:.1f}K", pair))
    _draw_grid(icon_items, 4, 232, 152, (200, 96), "#0A0E16", "equip_icons (16 BTN + DISBTN BLP1)", previews / "common-equip-icons.png")

    # 2. 共享纹理
    tex_items = []
    for tname, tspec in TEXTURE_SPECS.items():
        img = decode_blp1_to_rgba(LIB_ROOT / "common" / "textures" / tname)
        kb = (LIB_ROOT / "common" / "textures" / tname).stat().st_size / 1024.0
        tex_items.append((tname, f"{tspec['size']}px {tspec['mode']} ({kb:.1f}K)", img))
    _draw_grid(tex_items, 4, 210, 224, (168, 168), "#090D14", "common/textures (8 Shared BLP1)", previews / "common-textures.png")

    # 3. equip_models / shop_models / vfx_pack
    for pack, fname, cols, title in [
        ("equip_models", "common-equip-models.png", 3, "equip_models (6 MDX 800)"),
        ("shop_models", "common-shop-models.png", 3, "shop_models (3 MDX 800)"),
        ("vfx_pack", "common-vfx-pack.png", 5, "vfx_pack (10 MDX 800)"),
    ]:
        items = []
        for sp in MODEL_SPECS:
            if sp["pack"] != pack:
                continue
            name = str(sp["name"])
            img = Image.open(previews / f"{name}.png").convert("RGBA")
            kb = (LIB_ROOT / "common" / "models" / f"{name}.mdx").stat().st_size / 1024.0
            items.append((name, f"R={int(sp['ref_radius'])} | {kb:.1f}K", img))
        _draw_grid(items, cols, 256, 268, (224, 224), "#080B12", title, previews / fname)


if __name__ == "__main__":
    compose_all()
