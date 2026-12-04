#!/usr/bin/env python3

import argparse
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from dragonknight_asset_manifest import (
    ACTIVE_ICON_BLPS,
    ART,
    HUD_ICON_BLPS,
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

COLORS = {
    "BTNDragonLance.blp": "#F59E0B",
    "BTNDragonSweep.blp": "#FB923C",
    "BTNDragonScale.blp": "#EAB308",
    "BTNDragonSlash.blp": "#F97316",
    "BTNDragonBreath.blp": "#FF5722",
    "BTNDragonMeteor.blp": "#EA580C",
    "BTNDragonDomain.blp": "#FBBF24",
    "BTNDragonCataclysm.blp": "#EF4444",
    "BTNDragonFormToggle.blp": "#FF6B2B",
    "BTNDragonFormRevert.blp": "#F59E0B",
    "PASBTNDragonBloodFurnace.blp": "#F97316",
    "DragonKnightHumanHud.blp": "#FBBF24",
    "DragonKnightDragonHud.blp": "#FF5722",
}


def _draw_motif(img: Image.Image, key: str, accent: str) -> None:
    ar, ag, ab = hex_to_rgb(accent)
    main = (ar, ag, ab, 255)
    glow = (ar, ag, ab, 185)
    gold = (242, 200, 108, 255)
    steel = (214, 222, 236, 255)
    crimson = (196, 36, 28, 255)
    core = (255, 248, 220, 255)

    def _paint(draw: ImageDraw.ImageDraw, *, is_glow: bool) -> None:
        c_main = glow if is_glow else main
        c_gold = (242, 200, 108, 165) if is_glow else gold
        c_steel = (214, 222, 236, 155) if is_glow else steel
        c_crim = (196, 36, 28, 165) if is_glow else crimson
        ws = 1.65 if is_glow else 1.0

        if key == "Lance":
            # 炽焰突刺长剑 + 穿透龙焰气浪
            draw.line((56, 200, 198, 58), fill=c_main, width=int(18 * ws))
            blade = [(210, 46), (174, 106), (150, 82)]
            draw.polygon(blade, fill=c_steel if not is_glow else c_main, outline=c_gold, width=int(4 * ws))
            draw.line((78, 178, 188, 68), fill=c_steel, width=int(9 * ws))
            if not is_glow:
                draw.line((88, 168, 196, 60), fill=core, width=4)
            # 十字剑格
            draw.line((68, 148, 108, 188), fill=c_gold, width=int(10 * ws))
            # 突刺冲击环
            draw.arc((114, 54, 214, 154), 195, 345, fill=c_main, width=int(9 * ws))
            draw.arc((134, 72, 196, 134), 210, 330, fill=c_gold, width=int(6 * ws))

        elif key == "Sweep":
            # 360° 龙焰旋斩剑弧
            draw.arc((28, 36, 228, 224), 25, 295, fill=c_main, width=int(22 * ws))
            draw.arc((44, 52, 212, 208), 35, 285, fill=c_gold, width=int(11 * ws))
            if not is_glow:
                draw.arc((54, 62, 202, 198), 45, 270, fill=core, width=5)
            # 斜切大剑
            draw.line((74, 184, 186, 72), fill=c_steel, width=int(10 * ws))
            draw.line((74, 152, 104, 182), fill=c_gold, width=int(9 * ws))

        elif key == "Scale":
            # 龙鳞纹章盾 + 炽金光环
            shield = [(128, 44), (194, 78), (182, 164), (128, 214), (74, 164), (62, 78)]
            draw.polygon(shield, fill=(108, 24, 16, 220) if not is_glow else c_main, outline=c_gold, width=int(6 * ws))
            # 三片叠压龙鳞纹
            for sy in (92, 126, 160):
                draw.arc((84, sy - 24, 172, sy + 20), 10, 170, fill=c_main, width=int(9 * ws))
                draw.arc((92, sy - 20, 164, sy + 14), 20, 160, fill=c_gold, width=int(4 * ws))
            if not is_glow:
                draw.polygon([(128, 72), (144, 102), (128, 128), (112, 102)], fill=core)

        elif key == "Slash":
            # 人形态终极斩龙裂波：双剑气直贯纵裂
            draw.polygon([(46, 208), (206, 48), (184, 114), (114, 184)], fill=c_main)
            draw.polygon([(56, 198), (198, 56), (170, 108), (108, 170)], fill=c_gold)
            if not is_glow:
                draw.line((62, 192, 198, 56), fill=core, width=7)
            draw.arc((36, 44, 216, 224), 205, 330, fill=c_crim, width=int(12 * ws))

        elif key == "Breath":
            # 龙 Q 炽焰吐息：红龙侧首喷吐扇形炽焰洪流
            cone = [(66, 132), (214, 52), (222, 128), (214, 204)]
            draw.polygon(cone, fill=c_main)
            inner = [(80, 132), (202, 82), (208, 132), (202, 182)]
            draw.polygon(inner, fill=c_gold)
            if not is_glow:
                draw.polygon([(90, 132), (190, 110), (194, 132), (190, 154)], fill=core)
            # 龙首剪影与双角
            head = [(36, 108), (82, 92), (96, 126), (76, 156), (42, 150)]
            draw.polygon(head, fill=c_crim, outline=c_gold, width=int(4 * ws))
            draw.polygon([(48, 98), (30, 56), (68, 86)], fill=c_gold)

        elif key == "Meteor":
            # 龙 W 陨星龙弹：三颗拖尾火球轰落焦土冲击波
            meteors = [((84, 92), 26, (50, 40)), ((148, 72), 30, (108, 22)), ((178, 138), 24, (140, 86))]
            for (mx, my), r, (tx, ty) in meteors:
                draw.line((tx, ty, mx, my), fill=c_main, width=int(r * 0.9 * ws))
                draw.ellipse((mx - r, my - r, mx + r, my + r), fill=c_gold, outline=c_main, width=int(4 * ws))
                if not is_glow:
                    draw.ellipse((mx - r // 2, my - r // 2, mx + r // 2, my + r // 2), fill=core)
            draw.arc((36, 166, 220, 228), 0, 180, fill=c_main, width=int(11 * ws))

        elif key == "Domain":
            # 龙 E 龙威烈域：双环炽金龙阵 + 中心龙爪印记
            draw.ellipse((34, 34, 222, 222), outline=c_main, width=int(12 * ws))
            draw.ellipse((56, 56, 200, 200), outline=c_gold, width=int(7 * ws))
            for ang_deg in range(0, 360, 45):
                rad = math.radians(ang_deg)
                x0, y0 = 128 + 66 * math.cos(rad), 128 + 66 * math.sin(rad)
                x1, y1 = 128 + 94 * math.cos(rad), 128 + 94 * math.sin(rad)
                draw.line((x0, y0, x1, y1), fill=c_gold, width=int(7 * ws))
            # 中心四棱龙徽
            draw.polygon([(128, 76), (168, 128), (128, 180), (88, 128)], fill=c_crim, outline=c_gold, width=int(4 * ws))
            if not is_glow:
                draw.polygon([(128, 94), (150, 128), (128, 162), (106, 128)], fill=core)

        elif key == "Cataclysm":
            # 龙 R 烬世龙灾：三道冲天红龙炎柱 + 裂地金环
            pillars = [(74, 186, 28, 108), (128, 194, 38, 146), (182, 186, 28, 108)]
            for px, py, w, h in pillars:
                draw.polygon([(px - w // 2, py), (px, py - h), (px + w // 2, py)], fill=c_main)
                draw.polygon([(px - w // 4, py), (px, py - int(h * 0.82)), (px + w // 4, py)], fill=c_gold)
                if not is_glow:
                    draw.polygon([(px - w // 7, py), (px, py - int(h * 0.65)), (px + w // 7, py)], fill=core)
            draw.arc((32, 154, 224, 224), 0, 180, fill=c_gold, width=int(11 * ws))

        elif key in ("FormToggle", "DragonHud"):
            # D 化龙：展开双翼的红龙纹章
            left_wing = [(126, 122), (78, 66), (34, 88), (54, 140), (96, 148)]
            right_wing = [(130, 122), (178, 66), (222, 88), (202, 140), (160, 148)]
            draw.polygon(left_wing, fill=c_crim, outline=c_gold, width=int(4 * ws))
            draw.polygon(right_wing, fill=c_crim, outline=c_gold, width=int(4 * ws))
            # 龙头与竖瞳火核
            draw.polygon([(128, 46), (154, 104), (128, 206), (102, 104)], fill=c_main, outline=c_gold, width=int(4 * ws))
            if not is_glow:
                draw.polygon([(128, 68), (140, 108), (128, 178), (116, 108)], fill=core)

        elif key in ("FormRevert", "HumanHud"):
            # D 归人 / 人形态 HUD：血精灵骑士利剑 + 回旋收束金环
            draw.arc((40, 40, 216, 216), 30, 320, fill=c_gold, width=int(11 * ws))
            # 竖立骑士重剑
            draw.polygon([(128, 44), (144, 78), (138, 166), (118, 166), (112, 78)], fill=c_steel, outline=c_gold, width=int(3 * ws))
            draw.line((90, 166, 166, 166), fill=c_gold, width=int(12 * ws))
            draw.line((128, 166, 128, 206), fill=c_main, width=int(11 * ws))
            if not is_glow:
                draw.line((128, 56, 128, 158), fill=core, width=5)

        elif key == "BloodFurnace":
            # 被动 龙血熔炉：龙心宝石嵌入灼热熔炉环
            draw.ellipse((46, 46, 210, 210), outline=c_main, width=int(12 * ws))
            draw.polygon([(128, 56), (178, 128), (128, 200), (78, 128)], fill=c_crim, outline=c_gold, width=int(5 * ws))
            draw.polygon([(128, 78), (156, 128), (128, 178), (100, 128)], fill=c_main)
            if not is_glow:
                draw.polygon([(128, 96), (142, 128), (128, 160), (114, 128)], fill=core)

    draw_soft_glow(img, lambda d: _paint(d, is_glow=True), blur_radius=10.0)
    _paint(ImageDraw.Draw(img), is_glow=False)


def _key_for_icon(filename: str) -> str:
    stem = filename[:-4]
    if stem.startswith("PASBTNDragon"):
        return stem[len("PASBTNDragon"):]
    if stem.startswith("BTNDragon"):
        return stem[len("BTNDragon"):]
    if stem.startswith("DragonKnight"):
        return stem[len("DragonKnight"):]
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
            icon_resource_path(f"dragonknight\\icons\\{filename}"),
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
            icon_resource_path(f"dragonknight\\icons\\{filename}"),
            final,
            fmt=hud_fmt,
            quality=quality,
            has_alpha=True,
        )


def contact_sheet() -> None:
    cols, rows = 6, 4
    cell = 156
    sheet = Image.new("RGBA", (cols * cell, rows * cell), "#0A0E16")
    draw = ImageDraw.Draw(sheet)
    by_name = {
        Path(gp.replace("\\", "/")).name: icon_resource_path(gp)
        for gp in ICON_GAME_PATHS
    }
    for idx, name in enumerate(ICON_BLPS):
        blp_path = by_name[name]
        img = decode_blp1_to_rgba(blp_path).resize((104, 104), Image.Resampling.NEAREST)
        x, y = (idx % cols) * cell, (idx // cols) * cell
        sheet.alpha_composite(img, (x + 26, y + 8))
        kb = blp_path.stat().st_size / 1024.0
        short = (
            name[:-4]
            .replace("DragonKnight", "HUD:")
            .replace("Dragon", "")
            .replace("PASBTN", "PAS:")
            .replace("DISPASBTN", "DPAS:")
            .replace("DISBTN", "DIS:")
            .replace("BTN", "")
        )
        draw.text((x + 6, y + 118), f"{short} ({kb:.1f}K)", fill="#E7BD63")
    sheet.save(ART / "previews" / "dragonknight-icons.png")


def main() -> None:
    parser = argparse.ArgumentParser(description="生成并校验炽焰龙裔图标 BLP1")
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
    print(f"完成: {len(ICON_GAME_PATHS)} 张龙裔骑士图标校验通过（总体积 {total_kb:.1f} KB）")


if __name__ == "__main__":
    main()
