#!/usr/bin/env python3

import argparse
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from vela_asset_manifest import (
    ART,
    ICON_BLPS,
    ICON_GAME_PATHS,
    icon_resource_path,
)
from war3_art_lib import (
    ICON_GAME_SIZE,
    ICON_HUD_SIZE,
    ICON_JPEG_QUALITY_ACTIVE,
    ICON_JPEG_QUALITY_DISABLED,
    ICON_MASTER_SIZE,
    apply_icon_frame,
    decode_and_verify_blp1,
    decode_blp1_to_rgba,
    disabled_icon_game_path,
    draw_soft_glow,
    finalize_icon,
    hex_to_rgb,
    make_disabled_icon,
    make_obsidian_bg,
    write_and_verify_blp,
)

COLORS = {"Fire": "#FF6B4A", "Frost": "#5CE1E6", "Thunder": "#C084FC"}


def symbol(img, kind, accent):
    """在 256×256（4× 超采样）画布上绘制分层柔光 + 高对比锐利符文剪影。"""
    s = ICON_MASTER_SIZE
    c = s // 2  # 128
    ar, ag, ab = hex_to_rgb(accent)
    color = (ar, ag, ab, 255)
    glow_color = (ar, ag, ab, 175)
    gold = (231, 189, 99, 255)
    bright_core = (255, 245, 214, 255)

    def _draw_motif(draw, *, is_glow: bool):
        col = glow_color if is_glow else color
        sec = (231, 189, 99, 160) if is_glow else gold
        w_scale = 1.65 if is_glow else 1.0

        if kind == "Burst":
            draw.polygon(
                [(128, 52), (168, 122), (128, 196), (88, 122)],
                outline=col,
                width=int(12 * w_scale),
            )
            draw.line((128, 66, 114, 116, 142, 136, 118, 184), fill=sec, width=int(8 * w_scale))
            if not is_glow:
                draw.line((128, 76, 120, 116, 136, 134, 122, 174), fill=bright_core, width=3)
            rays = [
                (128, 30, 0, 26),
                (50, 76, 24, 18),
                (206, 76, -24, 18),
                (46, 182, 28, -16),
                (210, 182, -28, -16),
                (128, 226, 0, -26),
            ]
            for x, y, dx, dy in rays:
                draw.line((x, y, x + dx, y + dy), fill=col, width=int(14 * w_scale))

        elif kind == "Nova":
            draw.ellipse((44, 44, 212, 212), outline=col, width=int(11 * w_scale))
            draw.ellipse((86, 86, 170, 170), outline=sec, width=int(8 * w_scale))
            arrows = [
                ((128, 52), (128, 86), [(116, 72), (140, 72), (128, 90)]),
                ((52, 128), (86, 128), [(72, 116), (72, 140), (90, 128)]),
                ((204, 128), (170, 128), [(184, 116), (184, 140), (166, 128)]),
                ((128, 204), (128, 170), [(116, 184), (140, 184), (128, 166)]),
            ]
            for p0, p1, tip in arrows:
                draw.line((p0[0], p0[1], p1[0], p1[1]), fill=col, width=int(11 * w_scale))
                draw.polygon(tip, fill=col)
            draw.polygon(
                [(128, 94), (142, 120), (168, 128), (142, 140), (128, 166), (114, 140), (88, 128), (114, 120)],
                fill=col,
            )
            if not is_glow:
                draw.polygon(
                    [(128, 108), (134, 124), (148, 128), (134, 134), (128, 148), (122, 134), (108, 128), (122, 124)],
                    fill=bright_core,
                )

        elif kind == "Shift":
            gems = [
                ((98, 28, 158, 88), COLORS["Fire"]),
                ((38, 138, 98, 198), COLORS["Frost"]),
                ((158, 138, 218, 198), COLORS["Thunder"]),
            ]
            for box, element_color in gems:
                er, eg, eb = hex_to_rgb(element_color)
                gcol = (er, eg, eb, 180 if is_glow else 255)
                cx = (box[0] + box[2]) // 2
                cy = (box[1] + box[3]) // 2
                rad = (box[2] - box[0]) // 2
                draw.polygon([(cx, cy - rad), (cx + rad, cy), (cx, cy + rad), (cx - rad, cy)], fill=gcol)
                if not is_glow:
                    draw.polygon(
                        [(cx, cy - rad // 2), (cx + rad // 2, cy), (cx, cy + rad // 2), (cx - rad // 2, cy)],
                        fill=bright_core,
                    )
            draw.arc((44, 44, 212, 212), 206, 334, fill=sec, width=int(10 * w_scale))
            draw.arc((44, 44, 212, 212), 26, 154, fill=sec, width=int(10 * w_scale))
            draw.polygon([(202, 56), (218, 78), (188, 78)], fill=sec)
            draw.polygon([(54, 200), (38, 178), (68, 178)], fill=sec)
            draw.ellipse((114, 114, 142, 142), fill=sec)
            if not is_glow:
                draw.ellipse((121, 121, 135, 135), fill=bright_core)

        elif kind == "PrismStorm":
            draw.polygon([(128, 26), (176, 90), (128, 150), (80, 90)], outline=col, width=int(10 * w_scale))
            draw.line((128, 34, 128, 142), fill=sec, width=int(6 * w_scale))
            if not is_glow:
                draw.line((128, 46, 128, 130), fill=bright_core, width=3)
            for tx, element_color in [(86, COLORS["Fire"]), (128, COLORS["Frost"]), (170, COLORS["Thunder"])]:
                er, eg, eb = hex_to_rgb(element_color)
                bcol = (er, eg, eb, 180 if is_glow else 255)
                draw.line((128, 140, tx, 194), fill=bcol, width=int(10 * w_scale))
            for i in range(8):
                angle = i * math.pi / 4
                x, y = c + 86 * math.cos(angle), 184 + 42 * math.sin(angle)
                rad = 9 if is_glow else 6
                draw.ellipse((x - rad, y - rad, x + rad, y + rad), fill=sec)

        elif kind == "Element":
            draw.polygon([(128, 36), (178, 128), (128, 220), (78, 128)], outline=col, width=int(18 * w_scale))
            draw.line((128, 66, 112, 124, 140, 142, 122, 190), fill=col, width=int(12 * w_scale))
            if not is_glow:
                draw.line((128, 76, 116, 124, 136, 140, 124, 180), fill=bright_core, width=5)

        elif kind == "Prism":
            draw.polygon([(128, 32), (186, 128), (128, 224), (70, 128)], outline=col, width=int(16 * w_scale))
            draw.line((128, 44, 128, 210), fill=sec, width=int(10 * w_scale))
            draw.line((84, 128, 172, 128), fill=sec, width=int(8 * w_scale))
            if not is_glow:
                draw.ellipse((118, 118, 138, 138), fill=bright_core)
        else:
            raise ValueError(kind)

    draw_soft_glow(img, lambda d: _draw_motif(d, is_glow=True), blur_radius=10.0)
    _draw_motif(ImageDraw.Draw(img), is_glow=False)
    return img


def generate(
    *,
    fmt: str = "auto",
    quality: int = ICON_JPEG_QUALITY_ACTIVE,
    disabled_quality: int = ICON_JPEG_QUALITY_DISABLED,
    hud_size: int = ICON_HUD_SIZE,
) -> None:
    cmd_fmt = "jpeg" if fmt == "auto" else fmt
    hud_fmt = "paletted" if fmt == "auto" else fmt

    specs = []
    for kind in ("Burst", "Nova"):
        for element, color in COLORS.items():
            specs.append((f"Vela{kind}{element}", kind, color))
    specs += [
        ("VelaShift", "Shift", COLORS["Thunder"]),
        ("VelaPrismStorm", "PrismStorm", "#B86BFF"),
    ]

    for name, kind, color in specs:
        bg = make_obsidian_bg(color, ICON_MASTER_SIZE)
        motif = symbol(bg, kind, color)
        framed = apply_icon_frame(motif, style="obsidian")
        framed.save(ART / "icons" / f"{name}.png")

        btn_name = f"BTN{name}.blp"
        btn_final = finalize_icon(
            framed,
            opaque=True,
            size=ICON_GAME_SIZE,
            quantize=(cmd_fmt == "paletted"),
        )
        btn_final.save(ART / "icons" / "final" / f"{btn_name[:-4]}.png")
        write_and_verify_blp(
            icon_resource_path(f"vela\\icons\\{btn_name}"),
            btn_final,
            fmt=cmd_fmt,
            quality=quality,
            has_alpha=False,
        )

        dis_game_path = disabled_icon_game_path(btn_name)
        dis_stem = Path(dis_game_path.replace("\\", "/")).stem
        dis_final = make_disabled_icon(btn_final, quantize=(cmd_fmt == "paletted"))
        dis_final.save(ART / "icons" / "final" / f"{dis_stem}.png")
        write_and_verify_blp(
            icon_resource_path(dis_game_path),
            dis_final,
            fmt=cmd_fmt,
            quality=disabled_quality,
            has_alpha=False,
        )

    for element, color in COLORS.items():
        canvas = Image.new("RGBA", (ICON_MASTER_SIZE, ICON_MASTER_SIZE), (0, 0, 0, 0))
        source = symbol(canvas, "Element", color)
        source.save(ART / "icons" / f"VelaElement{element}.png")
        final = finalize_icon(
            source,
            opaque=False,
            size=hud_size,
            quantize=(hud_fmt == "paletted"),
        )
        final.save(ART / "icons" / "final" / f"VelaElement{element}.png")
        write_and_verify_blp(
            icon_resource_path(f"vela\\icons\\VelaElement{element}.blp"),
            final,
            fmt=hud_fmt,
            quality=quality,
            has_alpha=True,
        )

    canvas = Image.new("RGBA", (ICON_MASTER_SIZE, ICON_MASTER_SIZE), (0, 0, 0, 0))
    source = symbol(canvas, "Prism", "#B86BFF")
    source.save(ART / "icons" / "VelaPrism.png")
    final = finalize_icon(
        source,
        opaque=False,
        size=hud_size,
        quantize=(hud_fmt == "paletted"),
    )
    final.save(ART / "icons" / "final" / "VelaPrism.png")
    write_and_verify_blp(
        icon_resource_path("vela\\icons\\VelaPrism.blp"),
        final,
        fmt=hud_fmt,
        quality=quality,
        has_alpha=True,
    )


def contact_sheet():
    cell = 160
    sheet = Image.new("RGBA", (4 * cell, 5 * cell), "#0A0E16")
    draw = ImageDraw.Draw(sheet)
    by_name = {
        Path(gp.replace("\\", "/")).name: icon_resource_path(gp)
        for gp in ICON_GAME_PATHS
    }
    for index, name in enumerate(ICON_BLPS):
        blp_path = by_name[name]
        img = decode_blp1_to_rgba(blp_path)
        img = img.resize((112, 112), Image.Resampling.NEAREST)
        x = (index % 4) * cell
        y = (index // 4) * cell
        sheet.alpha_composite(img, (x + 24, y + 8))
        kb = blp_path.stat().st_size / 1024.0
        short = name[:-4].replace("Vela", "").replace("DISBTN", "DIS:")
        label = f"{short} ({kb:.1f}K)"
        draw.text((x + 6, y + 126), label, fill="#E7BD63")
    sheet.save(ART / "previews" / "vela-icons.png")


def main():
    parser = argparse.ArgumentParser(description="生成并校验维拉技能与状态栏图标")
    parser.add_argument("--verify-only", action="store_true")
    parser.add_argument(
        "--format",
        choices=("auto", "jpeg", "paletted"),
        default="auto",
        help="BLP1 编码：auto 为命令栏用 BLP1 JPEG、HUD 用 32×32 无损调色板",
    )
    parser.add_argument(
        "--quality",
        type=int,
        default=ICON_JPEG_QUALITY_ACTIVE,
        help=f"亮态命令栏图标 JPEG 质量 (默认 {ICON_JPEG_QUALITY_ACTIVE})",
    )
    parser.add_argument(
        "--disabled-quality",
        type=int,
        default=ICON_JPEG_QUALITY_DISABLED,
        help=f"禁用态 DISBTN JPEG 质量 (默认 {ICON_JPEG_QUALITY_DISABLED})",
    )
    parser.add_argument(
        "--hud-size",
        type=int,
        default=ICON_HUD_SIZE,
        help=f"状态栏透明 HUD 图标边长 (默认 {ICON_HUD_SIZE})",
    )
    args = parser.parse_args()
    (ART / "icons" / "final").mkdir(parents=True, exist_ok=True)
    (ART / "previews").mkdir(parents=True, exist_ok=True)

    if not args.verify_only:
        generate(
            fmt=args.format,
            quality=args.quality,
            disabled_quality=args.disabled_quality,
            hud_size=args.hud_size,
        )

    for game_path in ICON_GAME_PATHS:
        path = icon_resource_path(game_path)
        if not path.is_file():
            raise AssertionError(f"缺少图标: {path}")
        expected = Image.open(ART / "icons" / "final" / f"{path.stem}.png").convert("RGBA")
        decode_and_verify_blp1(path, expected)
        if path.name.startswith(("BTN", "DISBTN")):
            alphas = [a for _, _, _, a in expected.getdata()]
            if min(alphas) != 255:
                raise AssertionError(f"命令栏图标存在半透明/透明像素: {path.name} min_alpha={min(alphas)}")

    if not args.verify_only:
        contact_sheet()
    total_kb = sum(icon_resource_path(gp).stat().st_size for gp in ICON_GAME_PATHS) / 1024.0
    print(f"完成: {len(ICON_GAME_PATHS)} 张维拉图标 BLP 校验通过（含 8 张标准 DISBTN 目录, 总计 {total_kb:.1f}KB）")


if __name__ == "__main__":
    main()
