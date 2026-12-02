#!/usr/bin/env python3
"""生成并校验「烈阳守望」自定义 UI 所需的 War3 1.27a BLP1 无损调色板贴图。

规格：
  - magic = b"BLP1"
  - compression = 1 (Paletted / Uncompressed)
  - flags = 8 (每像素 8-bit Alpha 通道)
  - pictureType = 4 (indexList + alphaList), pictureSubType = 1 (完整 mipmap 链至 1x1)
  - 256 色 BGRA 调色板 (1024 字节) 紧跟 156 字节文件头
  - 全部尺寸严格为 2 的幂；垂直渐变 / 纯色块设计，横向拉伸无变形
"""

from __future__ import annotations

import argparse
from pathlib import Path
import sys
from typing import List, Sequence, Tuple

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from war3_art_lib import (
    build_mipmap_chain,
    decode_and_verify_blp1,
    encode_blp1_paletted,
    is_pow2,
)


PROJECT_ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = PROJECT_ROOT / "map" / "resource" / "ui"

ColorRGB = Tuple[int, int, int]


def hex_to_rgb(hex_str: str) -> ColorRGB:
    s = hex_str.lstrip("#")
    if len(s) != 6:
        raise ValueError(f"无效颜色值: {hex_str}")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))


def lerp_rgb(c1: ColorRGB, c2: ColorRGB, t: float) -> ColorRGB:
    return (
        int(round(c1[0] + (c2[0] - c1[0]) * t)),
        int(round(c1[1] + (c2[1] - c1[1]) * t)),
        int(round(c1[2] + (c2[2] - c1[2]) * t)),
    )


def make_vertical_gradient(
    w: int, h: int, stops: Sequence[str], alpha: int = 255
) -> Image.Image:
    """生成纵向多段线性渐变 RGBA 图像（横向保持均匀以防止拉伸畸变）。"""
    rgb_stops = [hex_to_rgb(s) for s in stops]
    img = Image.new("RGBA", (w, h))
    pixels = img.load()
    if len(rgb_stops) == 1 or h == 1:
        r, g, b = rgb_stops[0]
        for y in range(h):
            for x in range(w):
                pixels[x, y] = (r, g, b, alpha)
        return img

    seg_count = len(rgb_stops) - 1
    for y in range(h):
        pos = (y / (h - 1)) * seg_count
        idx = min(int(pos), seg_count - 1)
        local_t = pos - idx
        r, g, b = lerp_rgb(rgb_stops[idx], rgb_stops[idx + 1], local_t)
        for x in range(w):
            pixels[x, y] = (r, g, b, alpha)
    return img


# 26 张贴图清单（与 scripts/config/ui_layout_cfg.lua 严格对应）
TEXTURES: List[Tuple[str, int, int, List[str], int]] = [
    # 填充渐变 (16x64, fill_scrim 为 16x16)
    ("fill_obsidian.blp",     16, 64, ["#101521", "#0A0E16"], 255),
    ("fill_obsidian_hud.blp", 16, 64, ["#101521", "#0A0E16"], 244),
    ("fill_header.blp",       16, 64, ["#1C2436", "#121724"], 255),
    ("fill_slate.blp",        16, 64, ["#182030", "#121723"], 255),
    ("fill_slate_hover.blp",  16, 64, ["#243047", "#1B2436"], 255),
    ("fill_inset.blp",        16, 64, ["#0B0F18", "#090C14"], 255),
    ("fill_btn_gold.blp",     16, 64, ["#C28E34", "#8F631B"], 255),
    ("fill_btn_green.blp",    16, 64, ["#166534", "#14532D"], 255),
    ("fill_btn_red.blp",      16, 64, ["#3B1A20", "#261116"], 255),
    ("fill_tab_active.blp",   16, 64, ["#2D2516", "#1F1A10"], 255),
    ("fill_scrim.blp",        16, 16, ["#05080F"],            165),
    # 语义进度条 (16x32)
    ("bar_track.blp",         16, 32, ["#070A10"],            255),
    ("bar_hp.blp",            16, 32, ["#34D399", "#16A34A", "#15803D"], 255),
    ("bar_mp.blp",            16, 32, ["#60A5FA", "#2563EB", "#1D4ED8"], 255),
    ("bar_gold.blp",          16, 32, ["#FDE047", "#F59E0B"], 255),
    ("bar_flame.blp",         16, 32, ["#FB7185", "#F97316", "#FACC15"], 255),
    # 纯色描边与品质光带 (16x16)
    ("border_gold.blp",       16, 16, ["#B5924D"],            255),
    ("border_gold_bright.blp",16, 16, ["#FFD166"],            255),
    ("border_slate.blp",      16, 16, ["#2E3950"],            255),
    ("border_dim.blp",        16, 16, ["#222B3D"],            255),
    ("accent_white.blp",      16, 16, ["#CBD5E1"],            255),
    ("accent_green.blp",      16, 16, ["#4ADE80"],            255),
    ("accent_blue.blp",       16, 16, ["#38BDF8"],            255),
    ("accent_purple.blp",     16, 16, ["#C084FC"],            255),
    ("accent_orange.blp",     16, 16, ["#F59E0B"],            255),
    ("accent_red.blp",        16, 16, ["#EF4444"],            255),
]


def main() -> int:
    parser = argparse.ArgumentParser(description="生成与校验 War3 BLP1 UI 贴图")
    parser.add_argument("--verify", action="store_true", help="生成后执行二进制反解校验")
    args = parser.parse_args()

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    total_bytes = 0

    for filename, w, h, stops, alpha in TEXTURES:
        img = make_vertical_gradient(w, h, stops, alpha)
        blob = encode_blp1_paletted(img)
        out_path = OUT_DIR / filename
        out_path.write_bytes(blob)
        total_bytes += len(blob)
        if args.verify:
            size, mips, colors = decode_and_verify_blp1(out_path, img)
            print(f"[OK] {filename:24s} {w:2d}x{h:<2d} mips={mips} colors={colors:2d} size={size:5d}B")
        else:
            print(f"[GEN] {filename:24s} {w:2d}x{h:<2d} size={len(blob):5d}B")

    print(f"完成: 共 {len(TEXTURES)} 张贴图, 总体积 {total_bytes / 1024:.1f} KB -> {OUT_DIR}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
