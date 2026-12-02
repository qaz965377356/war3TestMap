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
import struct
import sys
from typing import Dict, List, Sequence, Tuple

from PIL import Image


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


def is_pow2(n: int) -> bool:
    return n > 0 and (n & (n - 1)) == 0


def build_mipmap_chain(img: Image.Image) -> List[Image.Image]:
    """生成从 level 0 到 1x1 的完整 mipmap 链。"""
    chain = [img]
    w, h = img.size
    while w > 1 or h > 1:
        nw = max(1, w // 2)
        nh = max(1, h // 2)
        chain.append(img.resize((nw, nh), Image.Resampling.BILINEAR))
        w, h = nw, nh
    return chain


def encode_blp1_paletted(img: Image.Image) -> bytes:
    """将 RGBA Image 编码为 War3 1.27a BLP1 (compression=1, flags=8, pictureType=4)。"""
    w, h = img.size
    if not (is_pow2(w) and is_pow2(h)):
        raise ValueError(f"BLP 尺寸必须为 2 的幂: {w}x{h}")
    if w > 512 or h > 512:
        raise ValueError(f"BLP 尺寸过大: {w}x{h}")

    mips = build_mipmap_chain(img.convert("RGBA"))
    if len(mips) > 16:
        raise ValueError(f"Mipmap 层数超过 16: {len(mips)}")

    # 收集全部 mipmap 的唯一 RGB 颜色；<=256 色时走无损 1:1 映射
    unique_rgb: List[ColorRGB] = []
    rgb_to_idx: Dict[ColorRGB, int] = {}
    for m in mips:
        for r, g, b, _ in m.getdata():
            rgb = (r, g, b)
            if rgb not in rgb_to_idx:
                if len(unique_rgb) < 256:
                    rgb_to_idx[rgb] = len(unique_rgb)
                    unique_rgb.append(rgb)
                else:
                    # 超过 256 色时回退至最近欧氏距离颜色（当前 UI 渐变 <= 128 色，不会触发）
                    best_i = 0
                    best_d = 1 << 30
                    for idx, pr in enumerate(unique_rgb):
                        d = (r - pr[0]) ** 2 + (g - pr[1]) ** 2 + (b - pr[2]) ** 2
                        if d < best_d:
                            best_d = d
                            best_i = idx
                    rgb_to_idx[rgb] = best_i

    # 256 x 4 BGRA 调色板（每项 4 字节；alpha 设为 255，实际每像素透明度由 alphaList 提供）
    palette_bytes = bytearray(256 * 4)
    for i, (r, g, b) in enumerate(unique_rgb):
        palette_bytes[i * 4 : i * 4 + 4] = struct.pack("<4B", b, g, r, 255)

    # 构建各 mipmap 数据块 (indexList + alphaList)
    header_size = 28 + 64 + 64  # 156
    data_start = header_size + len(palette_bytes)  # 1180
    offsets = [0] * 16
    sizes = [0] * 16
    chunks: List[bytes] = []
    cursor = data_start

    for level, m in enumerate(mips):
        mw, mh = m.size
        indices = bytearray(mw * mh)
        alphas = bytearray(mw * mh)
        for pos, (r, g, b, a) in enumerate(m.getdata()):
            indices[pos] = rgb_to_idx[(r, g, b)]
            alphas[pos] = a
        chunk = bytes(indices) + bytes(alphas)
        offsets[level] = cursor
        sizes[level] = len(chunk)
        chunks.append(chunk)
        cursor += len(chunk)

    header = struct.pack(
        "<4s6I",
        b"BLP1",
        1,   # compression: 1 = paletted / uncompressed
        8,   # flags: 8-bit alpha channel
        w,
        h,
        4,   # pictureType: 4 = paletted indexList + alphaList
        1,   # pictureSubType: 1 = mipmap enabled
    )
    offset_table = struct.pack("<16I", *offsets)
    size_table = struct.pack("<16I", *sizes)
    return header + offset_table + size_table + bytes(palette_bytes) + b"".join(chunks)


def decode_and_verify_blp1(
    path: Path, expected_img: Image.Image
) -> Tuple[int, int, int]:
    """严格按 War3 1.27a BLP1 规格反解并比对像素与 Alpha。"""
    raw = path.read_bytes()
    if len(raw) < 1180:
        raise AssertionError(f"{path.name}: 文件过小 ({len(raw)} bytes)")

    magic, comp, flags, w, h, ptype, psub = struct.unpack("<4s6I", raw[:28])
    if magic != b"BLP1":
        raise AssertionError(f"{path.name}: 魔数异常 {magic!r}")
    if (comp, flags, ptype, psub) != (1, 8, 4, 1):
        raise AssertionError(
            f"{path.name}: 头字段异常 comp={comp} flags={flags} ptype={ptype} psub={psub}"
        )
    if (w, h) != expected_img.size:
        raise AssertionError(f"{path.name}: 尺寸不匹配 {w}x{h} != {expected_img.size}")

    offsets = struct.unpack("<16I", raw[28:92])
    sizes = struct.unpack("<16I", raw[92:156])
    palette = [
        struct.unpack("<4B", raw[156 + i * 4 : 156 + (i + 1) * 4]) for i in range(256)
    ]

    # 验证完整 mipmap 链直至 1x1
    mw, mh = w, h
    mip_count = 0
    for level in range(16):
        if offsets[level] == 0:
            break
        expected_size = mw * mh * 2
        if sizes[level] != expected_size:
            raise AssertionError(
                f"{path.name}: mip {level} 长度异常 {sizes[level]} != {expected_size}"
            )
        end = offsets[level] + sizes[level]
        if end > len(raw):
            raise AssertionError(f"{path.name}: mip {level} 越界 {end} > {len(raw)}")
        mip_count += 1
        if mw == 1 and mh == 1:
            break
        mw = max(1, mw // 2)
        mh = max(1, mh // 2)

    if mw != 1 or mh != 1:
        raise AssertionError(f"{path.name}: mipmap 链未收敛至 1x1 (停在 {mw}x{mh})")

    # 校验 level 0 全像素 RGBA 精确还原
    off0 = offsets[0]
    npx = w * h
    idx_bytes = raw[off0 : off0 + npx]
    alp_bytes = raw[off0 + npx : off0 + npx * 2]
    exp_pixels = list(expected_img.convert("RGBA").getdata())
    for i in range(npx):
        b, g, r, _ = palette[idx_bytes[i]]
        a = alp_bytes[i]
        er, eg, eb, ea = exp_pixels[i]
        if abs(r - er) > 1 or abs(g - eg) > 1 or abs(b - eb) > 1 or a != ea:
            raise AssertionError(
                f"{path.name}: 像素 {i} 失配 got={(r, g, b, a)} expected={(er, eg, eb, ea)}"
            )

    return len(raw), mip_count, len(set(idx_bytes))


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
