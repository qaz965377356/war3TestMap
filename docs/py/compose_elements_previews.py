#!/usr/bin/env python3
"""将 11 个元素定制特效的 Peak 帧渲染图合成为预览表，便于一目检查五系剪影与底色。"""

from pathlib import Path
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from elements_asset_manifest import ART, MODEL_MDXS


def main() -> None:
    prev_dir = ART / "previews"
    cols = 4
    rows = (len(MODEL_MDXS) + cols - 1) // cols
    cell_w, cell_h = 220, 240
    sheet = Image.new("RGBA", (cols * cell_w, rows * cell_h), "#07090E")
    draw = ImageDraw.Draw(sheet)

    for idx, mdx_name in enumerate(MODEL_MDXS):
        stem = Path(mdx_name).stem
        img_path = prev_dir / f"{stem}.png"
        if not img_path.is_file():
            raise FileNotFoundError(f"缺少预览图: {img_path}")
        img = Image.open(img_path).convert("RGBA").resize((200, 200), Image.Resampling.LANCZOS)
        x = (idx % cols) * cell_w + 10
        y = (idx // cols) * cell_h + 6
        sheet.alpha_composite(img, (x, y))
        draw.text((x + 6, y + 206), stem.replace("Element", ""), fill="#E7BD63")

    out_path = prev_dir / "elements_sheet.png"
    sheet.save(out_path)
    print(f"完成: 预览合图已保存 -> {out_path}")


if __name__ == "__main__":
    main()
