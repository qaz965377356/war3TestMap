#!/usr/bin/env python3

import argparse
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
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
from warlord_asset_manifest import (
    ACTIVE_ICON_BLPS,
    ART,
    HUD_ICON_BLPS,
    ICON_BLPS,
    ICON_GAME_PATHS,
    icon_resource_path,
)

COLORS = {
    "BTNWarlordChargeCleave.blp": "#FF8C3B",
    "BTNWarlordLeapSlam.blp": "#F59E0B",
    "BTNWarlordBloodStance.blp": "#EF4444",
    "BTNWarlordCataclysm.blp": "#FF5722",
    "PASBTNWarlordBloodArmor.blp": "#DC2626",
    "WarlordBloodHud.blp": "#EF4444",
    "WarlordChargeHud.blp": "#FBBF24",
}


def _draw_motif(img: Image.Image, key: str, accent: str) -> None:
    ar, ag, ab = hex_to_rgb(accent)
    main = (ar, ag, ab, 255)
    glow = (ar, ag, ab, 180)
    gold = (231, 189, 99, 255)
    steel = (196, 206, 222, 255)
    dark_steel = (92, 102, 120, 255)
    core = (255, 245, 214, 255)

    def _paint(draw: ImageDraw.ImageDraw, *, is_glow: bool) -> None:
        c_main = glow if is_glow else main
        c_gold = (231, 189, 99, 165) if is_glow else gold
        c_steel = (220, 226, 236, 150) if is_glow else steel
        ws = 1.65 if is_glow else 1.0

        if key in ("ChargeCleave", "ChargeHud"):
            # 炽金弧斩 + 厚重巨斧刃劈下
            draw.arc((28, 34, 228, 234), 210, 345, fill=c_main, width=int(26 * ws))
            draw.arc((44, 50, 212, 218), 220, 338, fill=c_gold, width=int(14 * ws))
            if not is_glow:
                draw.arc((54, 60, 202, 208), 232, 326, fill=core, width=6)
            # 斧柄与斧头（从右上向左下劈落）
            draw.line((74, 186, 178, 72), fill=(160, 96, 52, 220), width=int(12 * ws))
            blade = [(126, 62), (206, 48), (218, 122), (170, 140), (144, 106)]
            draw.polygon(blade, fill=c_steel if not is_glow else c_main, outline=c_gold, width=int(4 * ws))
            if not is_glow:
                draw.line((204, 52, 214, 120), fill=core, width=6)
            # 地面裂隙提示蓄力冲击
            draw.line((54, 208, 128, 194, 202, 206), fill=c_main, width=int(8 * ws))

        elif key == "LeapSlam":
            # 抛物线跃起轨迹 + 落地碎甲震环
            draw.arc((40, 28, 216, 198), 195, 345, fill=c_gold, width=int(12 * ws))
            # 砸地巨斧剪影
            draw.line((128, 52, 128, 174), fill=(168, 102, 54, 230), width=int(13 * ws))
            head = [(74, 86), (128, 104), (182, 86), (170, 148), (128, 134), (86, 148)]
            draw.polygon(head, fill=c_steel if not is_glow else c_main, outline=c_gold, width=int(4 * ws))
            # 地面冲击震波与裂痕
            draw.arc((36, 152, 220, 226), 0, 180, fill=c_main, width=int(12 * ws))
            draw.line((56, 188, 96, 176), fill=c_main, width=int(9 * ws))
            draw.line((200, 188, 160, 176), fill=c_main, width=int(9 * ws))
            draw.line((128, 176, 114, 214), fill=c_gold, width=int(7 * ws))
            draw.line((128, 176, 144, 214), fill=c_gold, width=int(7 * ws))

        elif key == "BloodStance":
            # 狂战双角重盔 / 血燃战徽 + 烈焰升腾气旋
            draw.arc((34, 34, 222, 222), 140, 400, fill=c_main, width=int(14 * ws))
            # 双角战斧盾核心
            shield = [(128, 48), (192, 84), (176, 172), (128, 212), (80, 172), (64, 84)]
            draw.polygon(shield, fill=(84, 18, 22, 210) if not is_glow else c_main, outline=c_gold, width=int(6 * ws))
            # 血燃裂纹符文
            draw.polygon([(128, 72), (160, 126), (128, 186), (96, 126)], fill=c_main)
            if not is_glow:
                draw.polygon([(128, 88), (144, 126), (128, 166), (112, 126)], fill=core)
            # 两侧升腾怒焰角
            draw.polygon([(58, 78), (36, 36), (86, 62)], fill=c_gold)
            draw.polygon([(198, 78), (220, 36), (170, 62)], fill=c_gold)

        elif key == "Cataclysm":
            # 三段递进斩波 + 天崩熔岩裂峰
            arcs = [
                ((64, 90, 192, 218), 215, 325, 11),
                ((42, 62, 214, 234), 212, 328, 14),
                ((22, 34, 234, 246), 210, 330, 18),
            ]
            for box, a0, a1, w in arcs:
                draw.arc(box, a0, a1, fill=c_main, width=int(w * ws))
            # 中心重劈纵裂与上冲熔岩柱
            draw.polygon([(128, 36), (150, 142), (128, 216), (106, 142)], fill=c_gold)
            if not is_glow:
                draw.polygon([(128, 56), (138, 142), (128, 198), (118, 142)], fill=core)
            draw.polygon([(70, 212), (96, 148), (110, 212)], fill=c_main)
            draw.polygon([(186, 212), (160, 148), (146, 212)], fill=c_main)

        elif key in ("BloodArmor", "BloodHud"):
            # 厚重血铠胸甲 + 中心燃烧血核
            armor = [(64, 62), (104, 46), (128, 66), (152, 46), (192, 62), (180, 152), (128, 208), (76, 152)]
            draw.polygon(
                armor,
                fill=(dark_steel if not is_glow else c_main),
                outline=c_gold,
                width=int(6 * ws),
            )
            if not is_glow:
                # 胸甲斜切金属亮面
                draw.polygon([(78, 72), (126, 76), (126, 194), (86, 146)], fill=(122, 132, 152, 255))
            # 熔岩血核
            draw.polygon([(128, 84), (158, 128), (128, 178), (98, 128)], fill=c_main)
            if not is_glow:
                draw.polygon([(128, 100), (142, 128), (128, 160), (114, 128)], fill=core)
            # 血脉纹路
            draw.line((128, 128, 82, 92), fill=c_gold, width=int(6 * ws))
            draw.line((128, 128, 174, 92), fill=c_gold, width=int(6 * ws))

    draw_soft_glow(img, lambda d: _paint(d, is_glow=True), blur_radius=10.0)
    _paint(ImageDraw.Draw(img), is_glow=False)


def _key_for_icon(filename: str) -> str:
    stem = filename[:-4]
    if stem.startswith("PASBTNWarlord"):
        return stem[len("PASBTNWarlord"):]
    if stem.startswith("BTNWarlord"):
        return stem[len("BTNWarlord"):]
    if stem.startswith("Warlord"):
        return stem[len("Warlord"):]
    raise ValueError(filename)


def generate(*, fmt: str, quality: int, disabled_quality: int, hud_size: int) -> None:
    btn_fmt = "jpeg" if fmt == "auto" else fmt
    hud_fmt = "paletted" if fmt == "auto" else fmt

    for filename in ACTIVE_ICON_BLPS:
        accent = COLORS[filename]
        key = _key_for_icon(filename)
        canvas = make_obsidian_bg(accent, ICON_MASTER_SIZE)
        _draw_motif(canvas, key, accent)
        frame_style = "pasbtn" if filename.startswith("PASBTN") else "obsidian"
        framed = apply_icon_frame(canvas, style=frame_style)
        framed.save(ART / "icons" / f"{filename[:-4]}.png")

        final = finalize_icon(
            framed,
            opaque=True,
            size=ICON_GAME_SIZE,
            quantize=(btn_fmt == "paletted"),
        )
        final.save(ART / "icons" / "final" / f"{filename[:-4]}.png")
        write_and_verify_blp(
            icon_resource_path(f"warlord\\icons\\{filename}"),
            final,
            fmt=btn_fmt,
            quality=quality,
            has_alpha=False,
        )

        dis_game_path = disabled_icon_game_path(filename)
        dis_stem = Path(dis_game_path.replace("\\", "/")).stem
        dis_img = make_disabled_icon(final, quantize=(btn_fmt == "paletted"))
        dis_img.save(ART / "icons" / "final" / f"{dis_stem}.png")
        write_and_verify_blp(
            icon_resource_path(dis_game_path),
            dis_img,
            fmt=btn_fmt,
            quality=disabled_quality,
            has_alpha=False,
        )

    for filename in HUD_ICON_BLPS:
        accent = COLORS[filename]
        key = _key_for_icon(filename)
        canvas = Image.new("RGBA", (ICON_MASTER_SIZE, ICON_MASTER_SIZE), (0, 0, 0, 0))
        _draw_motif(canvas, key, accent)
        canvas.save(ART / "icons" / f"{filename[:-4]}.png")
        final = finalize_icon(
            canvas,
            opaque=False,
            size=hud_size,
            quantize=(hud_fmt == "paletted"),
        )
        final.save(ART / "icons" / "final" / f"{filename[:-4]}.png")
        write_and_verify_blp(
            icon_resource_path(f"warlord\\icons\\{filename}"),
            final,
            fmt=hud_fmt,
            quality=quality,
            has_alpha=True,
        )


def contact_sheet() -> None:
    cols, rows = 4, 3
    cell = 160
    sheet = Image.new("RGBA", (cols * cell, rows * cell), "#0A0E16")
    draw = ImageDraw.Draw(sheet)
    by_name = {
        Path(gp.replace("\\", "/")).name: icon_resource_path(gp)
        for gp in ICON_GAME_PATHS
    }
    for idx, name in enumerate(ICON_BLPS):
        blp_path = by_name[name]
        img = decode_blp1_to_rgba(blp_path).resize((112, 112), Image.Resampling.NEAREST)
        x, y = (idx % cols) * cell, (idx // cols) * cell
        sheet.alpha_composite(img, (x + 24, y + 8))
        kb = blp_path.stat().st_size / 1024.0
        short = name[:-4].replace("Warlord", "").replace("PASBTN", "PAS:").replace("DISPASBTN", "DPAS:").replace("DISBTN", "DIS:").replace("BTN", "")
        draw.text((x + 6, y + 126), f"{short} ({kb:.1f}K)", fill="#E7BD63")
    sheet.save(ART / "previews" / "warlord-icons.png")


def main() -> None:
    parser = argparse.ArgumentParser(description="生成并校验斗神·破军图标 BLP1")
    parser.add_argument("--verify-only", action="store_true")
    parser.add_argument("--format", choices=("auto", "jpeg", "paletted"), default="auto")
    parser.add_argument("--quality", type=int, default=ICON_JPEG_QUALITY_ACTIVE)
    parser.add_argument("--disabled-quality", type=int, default=ICON_JPEG_QUALITY_DISABLED)
    parser.add_argument("--hud-size", type=int, default=ICON_HUD_SIZE)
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

    for gp in ICON_GAME_PATHS:
        path = icon_resource_path(gp)
        if not path.is_file():
            raise AssertionError(f"缺少图标: {path}")
        expected = Image.open(ART / "icons" / "final" / f"{path.stem}.png").convert("RGBA")
        decode_and_verify_blp1(path, expected)

    if not args.verify_only:
        contact_sheet()

    total_kb = sum(icon_resource_path(gp).stat().st_size for gp in ICON_GAME_PATHS) / 1024.0
    print(f"完成: {len(ICON_GAME_PATHS)} 张破军图标校验通过（总体积 {total_kb:.1f} KB）")


if __name__ == "__main__":
    main()
