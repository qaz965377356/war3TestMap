#!/usr/bin/env python3
"""通用 War3 1.27a/KKWE 外部/AI PNG 图标转制与校验 CLI。

支持将单张 PNG 或目录内全部 PNG 裁切为正方形、套用指定边框、
降采样并编码为紧凑 BLP1（命令栏默认 64×64 BLP1 JPEG、HUD 默认 32×32 无损调色板），
自动将 DISBTN/DISPASBTN 写入 map/resource/ReplaceableTextures/CommandButtonsDisabled/，
同时按真实 BLP1 反解像素生成接触表预览用于人工检查。
"""

from __future__ import annotations

import argparse
from pathlib import Path
import sys
from typing import List

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from war3_art_lib import (
    ICON_JPEG_QUALITY_ACTIVE,
    ICON_JPEG_QUALITY_DISABLED,
    PROJECT_ROOT,
    convert_external_icon,
    decode_blp1_to_rgba,
    sync_imp_ini,
)


DEFAULT_FRAME_BY_KIND = {
    "btn": "obsidian",
    "pasbtn": "pasbtn",
    "atcbtn": "atcbtn",
    "hud": "hud",
}


def build_contact_sheet(
    game_paths: List[str],
    art_dir: Path,
    resource_root: Path,
    sheet_path: Path,
) -> None:
    if not game_paths:
        return
    cols = min(4, len(game_paths))
    rows = (len(game_paths) + cols - 1) // cols
    cell = 160
    sheet = Image.new("RGBA", (cols * cell, rows * cell), "#0A0E16")
    draw = ImageDraw.Draw(sheet)
    for idx, game_path in enumerate(game_paths):
        blp_file = resource_root / game_path.replace("\\", "/")
        stem = blp_file.stem
        if blp_file.is_file():
            img = decode_blp1_to_rgba(blp_file)
            kb = blp_file.stat().st_size / 1024.0
            label = f"{stem[:15]} ({kb:.1f}K)"
        else:
            final_png = art_dir / "icons" / "final" / f"{stem}.png"
            if not final_png.is_file():
                continue
            img = Image.open(final_png).convert("RGBA")
            label = stem[:22]
        img = img.resize((112, 112), Image.Resampling.NEAREST)
        x = (idx % cols) * cell
        y = (idx // cols) * cell
        sheet.alpha_composite(img, (x + 24, y + 8))
        draw.text((x + 6, y + 126), label, fill="#E7BD63")
    sheet_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(sheet_path)


def main() -> int:
    parser = argparse.ArgumentParser(description="将外部/AI PNG 图标批量转为 War3 BLP1（默认紧凑模式）")
    parser.add_argument("--input", required=True, type=Path, help="输入 PNG 文件或目录")
    parser.add_argument("--name", help="单文件模式下的图标基名（默认取源文件名）")
    parser.add_argument(
        "--kind",
        choices=("btn", "pasbtn", "atcbtn", "hud"),
        default="btn",
        help="图标类型：btn/pasbtn/atcbtn 会自动生成 DIS*；hud 保持透明底",
    )
    parser.add_argument(
        "--frame",
        choices=("auto", "obsidian", "classic", "pasbtn", "atcbtn", "hud"),
        default="auto",
        help="边框样式（默认按 --kind 自动选择）",
    )
    parser.add_argument(
        "--format",
        choices=("auto", "jpeg", "paletted"),
        default="auto",
        help="BLP1 编码：auto 为命令栏用 BLP1 JPEG、hud 用 32×32 无损调色板",
    )
    parser.add_argument(
        "--quality",
        type=int,
        default=ICON_JPEG_QUALITY_ACTIVE,
        help=f"BLP1 JPEG 亮态压缩质量 (1..95，默认 {ICON_JPEG_QUALITY_ACTIVE})",
    )
    parser.add_argument(
        "--disabled-quality",
        type=int,
        default=ICON_JPEG_QUALITY_DISABLED,
        help=f"BLP1 JPEG 禁用态压缩质量 (1..95，默认 {ICON_JPEG_QUALITY_DISABLED})",
    )
    parser.add_argument(
        "--size",
        type=int,
        default=None,
        help="可选目标像素边长（2 的幂；默认命令栏 64，hud 32）",
    )
    parser.add_argument("--group", required=True, help="资源分组目录名（如 vela、hawke、items）")
    parser.add_argument("--art-dir", type=Path, help="源文件与预览输出目录（默认 docs/art/<group>）")
    parser.add_argument("--resource-root", type=Path, help="游戏资源根目录（默认 map/resource）")
    parser.add_argument("--sync-imp", action="store_true", help="同步登记生成的 BLP 到 map/table/imp.ini")
    parser.add_argument("--imp-path", type=Path, help="imp.ini 路径（默认 map/table/imp.ini）")
    args = parser.parse_args()

    src: Path = args.input.resolve()
    art_dir = (args.art_dir or (PROJECT_ROOT / "docs" / "art" / args.group)).resolve()
    resource_root = (args.resource_root or (PROJECT_ROOT / "map" / "resource")).resolve()
    imp_path = (args.imp_path or (PROJECT_ROOT / "map" / "table" / "imp.ini")).resolve()
    frame = DEFAULT_FRAME_BY_KIND[args.kind] if args.frame == "auto" else args.frame

    if src.is_file():
        files = [(src, args.name or src.stem)]
    elif src.is_dir():
        if args.name:
            raise ValueError("目录批量模式下不可指定 --name")
        pngs = sorted(p for p in src.iterdir() if p.is_file() and p.suffix.lower() == ".png")
        if not pngs:
            raise FileNotFoundError(f"目录下没有 PNG 文件: {src}")
        files = [(p, p.stem) for p in pngs]
    else:
        raise FileNotFoundError(f"输入路径不存在: {src}")

    generated: List[str] = []
    for png_path, item_name in files:
        rels = convert_external_icon(
            png_path,
            name=item_name,
            kind=args.kind,
            frame=frame,
            group=args.group,
            art_dir=art_dir,
            resource_root=resource_root,
            fmt=args.format,
            quality=args.quality,
            disabled_quality=args.disabled_quality,
            size=args.size,
        )
        generated.extend(rels)
        size_parts = [
            f"{rel} ({(resource_root / rel.replace(chr(92), '/')).stat().st_size / 1024:.2f}KB)"
            for rel in rels
        ]
        print(f"[ICON] {png_path.name} -> {', '.join(size_parts)}")

    total_kb = sum(
        (resource_root / rel.replace("\\", "/")).stat().st_size for rel in generated
    ) / 1024.0
    sheet_path = art_dir / "previews" / f"{args.group}-icons-cli.png"
    build_contact_sheet(generated, art_dir, resource_root, sheet_path)
    print(f"[PREVIEW] 接触表已保存 ({len(generated)} 图标, 合计 {total_kb:.1f}KB): {sheet_path}")

    if args.sync_imp:
        gen_lower = {g.lower() for g in generated}
        sync_imp_ini(
            imp_path,
            resource_root,
            generated,
            remove_predicate=lambda norm: norm.lower() in gen_lower,
        )
        print(f"[IMP] 已同步 {len(generated)} 条记录至 {imp_path}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
