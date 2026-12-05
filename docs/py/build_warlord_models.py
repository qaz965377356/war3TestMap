#!/usr/bin/env python3
"""斗神·破军高细节 3D 特效模型构建器（纯 Python MDX 800 管线）。

每个模型包含：
- Blend 暗黑焦痕/血影底层（在亮地形上依然高对比、不发灰发糊）
- 3~4 Geoset 立体建模（斜脊新月斩波、球面冲击波罩、双螺旋血焰丝带、非对称熔岩岩牙、冲天火山炎柱）
- 3 骨骼独立动画曲线（Bone_Root / Bone_Layer / Bone_Flare），平面圆盘绝不挂线性 UV 滚动
- 2 个爆发关键帧 ParticleEmitter2（拉伸 Tail 金属火花 + 2x2 序列帧血焰火云）
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import mdx800_codec as codec
import vfx_geometry_lib as vg
from warlord_asset_manifest import ART, MODEL_MDXS, OUT, TEXTURE_BLPS

TEX_SLASH = r"warlord\textures\WarlordSlash.blp"
TEX_FISSURE = r"warlord\textures\WarlordFissure.blp"
TEX_QUAKE = r"warlord\textures\WarlordQuake.blp"
TEX_VORTEX = r"warlord\textures\WarlordVortex.blp"
TEX_EMBER = r"warlord\textures\WarlordEmber.blp"
TEX_SCORCH = r"warlord\textures\WarlordScorch.blp"
TEX_SPARK = r"warlord\textures\WarlordSpark.blp"
TEX_SMOKE = r"warlord\textures\WarlordSmoke.blp"


def build_warlord_specs() -> dict[str, dict]:
    specs: dict[str, dict] = {}

    # ------------------------------------------------------------------
    # 1. WarlordChargeAura: 【纯粒子+双螺旋RIBB蓄力重构】柔底血印 + 世界空间双旋焰带 + 向心星火 + 4x4血焰
    # ------------------------------------------------------------------
    specs["WarlordChargeAura"] = {
        "name": "WarlordChargeAura",
        "sequences": [("Birth", 0, 300, True), ("Stand", 333, 1666, False), ("Death", 1700, 1966, True)],
        "preview_ms": (180, 960, 1780),
        "cam": (0, -340, 265, 52, 0),
        "preview_ortho": 225.0,
        "bounds_radius": 260.0,
        "textures": [TEX_SCORCH, TEX_VORTEX, TEX_SLASH, TEX_SPARK, TEX_EMBER, TEX_SMOKE],
        "tex_anims": [
            [(0, 0.0, 0.0, 0.0), (1966, -2.0, 0.0, 0.0)],
        ],
        "materials": [
            {"tex_id": 0, "filter_mode": "Blend", "alpha": [(0, 0.0), (160, 0.56), (1666, 0.58), (1966, 0.0)]},
            {"tex_id": 1, "filter_mode": "Additive", "alpha": [(0, 0.0), (160, 0.64), (1666, 0.68), (1966, 0.0)]},
            {"tex_id": 2, "filter_mode": "Additive", "tex_anim_id": 0, "alpha": [(0, 0.0), (150, 0.88), (1666, 0.88), (1966, 0.0)]},
        ],
        "bones": [
            {
                "name": "Bone_Root", "parent": None, "pivot": (0, 0, 0),
                "rot": [(0, 0, 0, 0), (1666, 0, 0, 360), (1966, 0, 0, 420)],
                "scl": [(0, 0.35), (266, 1.0), (1666, 1.06), (1966, 0.14)],
            },
            {
                "name": "Bone_Layer", "parent": 0, "pivot": (0, 0, 24),
                "trn": [(0, 0, 0, 0), (833, 0, 0, 56), (1666, 0, 0, 12), (1966, 0, 0, 0)],
                "rot": [(0, 0, 0, 0), (833, 0, 0, -540), (1666, 0, 0, -1080), (1966, 0, 0, -1200)],
            },
            {"name": "Bone_OrbitA", "parent": 1, "pivot": (108, 0, 32)},
            {"name": "Bone_OrbitB", "parent": 1, "pivot": (-108, 0, 56)},
        ],
        "geosets": [
            {"geo": vg.planar_disc(24, 0, 138, z=12, uv_r=145), "material_id": 0, "bone_id": 0},
            {"geo": vg.planar_disc(24, 34, 132, z=15, uv_r=140), "material_id": 1, "bone_id": 0},
        ],
        "ribbons": [
            {
                "name": "Rib_ChargeSwirlA", "parent": 2, "pivot": (108, 0, 32),
                "height_above": 16, "height_below": 14, "alpha": 0.88, "color": (1.0, 1.0, 1.0),
                "rate": 46, "life": 0.34, "material_id": 2, "grav": 30.0,
                "visibility": [(0, 1), (1680, 0), (1966, 0)],
            },
            {
                "name": "Rib_ChargeSwirlB", "parent": 3, "pivot": (-108, 0, 56),
                "height_above": 16, "height_below": 14, "alpha": 0.86, "color": (1.0, 1.0, 1.0),
                "rate": 46, "life": 0.34, "material_id": 2, "grav": 30.0,
                "visibility": [(0, 1), (1680, 0), (1966, 0)],
            },
        ],
        "emitters": [
            {
                "name": "Em_ChargeSmoke", "parent": 0, "pivot": (0, 0, 22), "tex_id": 5,
                "filter_mode": "Blend", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 65, "variation": 0.40, "lat": 48, "grav": 55, "life": 0.65, "time": 0.42,
                "rate": [(0, 0), (120, 22), (1666, 24), (1740, 0)], "w": 110, "l": 110, "tail_length": 0.0,
                "c1": (0.85, 0.45, 0.38), "c2": (0.38, 0.22, 0.22), "c3": (0.14, 0.12, 0.14),
                "alpha": (102, 54, 0), "scale": (43, 77, 104),
            },
            {
                "name": "Em_ChargeFlame", "parent": 0, "pivot": (0, 0, 24), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 115, "variation": 0.38, "lat": 36, "grav": 115, "life": 0.54, "time": 0.44,
                "rate": [(0, 0), (120, 44), (1666, 50), (1740, 0)], "w": 105, "l": 105, "tail_length": 0.0,
                "c1": (1.0, 0.74, 0.24), "c2": (1.0, 0.30, 0.04), "c3": (0.78, 0.08, 0.02),
                "alpha": (195, 145, 0), "scale": (42, 70, 34),
            },
            {
                "name": "Em_ChargeSparks", "parent": 0, "pivot": (0, 0, 32), "tex_id": 3,
                "filter_mode": "Additive", "head_or_tail": "Tail", "rows": 1, "cols": 1,
                "speed": -190, "variation": 0.35, "lat": 58, "grav": 105, "life": 0.48, "time": 0.44,
                "rate": [(0, 0), (120, 42), (1666, 48), (1740, 0)], "w": 145, "l": 145, "tail_length": 0.54,
                "c1": (1.0, 0.86, 0.42), "c2": (1.0, 0.36, 0.08), "c3": (0.52, 0.05, 0.02),
                "alpha": (225, 165, 0), "scale": (15, 10, 3),
            },
        ],
    }

    # ------------------------------------------------------------------
    # 2. WarlordChargePreview: 断岳斩蓄力走廊预警（焦黑边界 + 推进箭纹 + 前端冲击弧）
    # ------------------------------------------------------------------
    specs["WarlordChargePreview"] = {
        "name": "WarlordChargePreview",
        "sequences": [("Birth", 0, 233, True), ("Stand", 266, 1800, False), ("Death", 1833, 2066, True)],
        "preview_ms": (120, 950, 1920),
        "cam": (210, -490, 430, 16, 210),
        "textures": [TEX_SCORCH, TEX_FISSURE, TEX_SLASH, TEX_SPARK],
        "tex_anims": [
            [(0, 0.0, 0.0, 0.0), (2066, 0.0, -3.2, 0.0)],
            [(0, 0.0, 0.0, 0.0), (2066, -1.8, 0.0, 0.0)],
        ],
        "materials": [
            {"tex_id": 0, "filter_mode": "Blend", "alpha": [(0, 0.0), (133, 0.62), (1800, 0.66), (2066, 0.0)]},
            {"tex_id": 1, "filter_mode": "Additive", "tex_anim_id": 0, "alpha": [(0, 0.0), (100, 0.90), (1800, 0.94), (2066, 0.0)]},
            {"tex_id": 2, "filter_mode": "Additive", "tex_anim_id": 1, "alpha": [(0, 0.0), (100, 0.86), (1800, 0.90), (2066, 0.0)]},
        ],
        "bones": [
            {
                "name": "Bone_Root", "parent": None,
                "scl": [(0, 0.30, 0.60, 1.0), (233, 1.0, 1.0, 1.0), (1800, 1.0, 1.0, 1.0), (2066, 0.12, 0.12, 0.12)],
            },
            {
                "name": "Bone_Layer", "parent": 0,
                "trn": [(0, 0, 0, 0), (900, 18, 0, 0), (1800, 0, 0, 0), (2066, 0, 0, 0)],
                "scl": [(0, 0.50, 0.85, 1.0), (233, 1.02, 1.02, 1.0), (1033, 0.98, 1.06, 1.0), (1800, 1.04, 1.02, 1.0), (2066, 0.10, 0.10, 0.10)],
            },
            {
                "name": "Bone_Flare", "parent": 0,
                "scl": [(0, 0.65), (233, 1.0), (1033, 1.08), (1800, 1.0), (2066, 0.08)],
            },
        ],
        "geosets": [
            {"geo": vg.corridor_strip(-20, 440, 134, 118, z0=13, z1=13, segs=8), "material_id": 0, "bone_id": 0},
            {"geo": vg.combine(
                vg.corridor_strip(-10, 435, 126, 108, z0=16, z1=16, segs=10),
                vg.corridor_strip(10, 415, 68, 52, z0=20, z1=20, segs=8),
            ), "material_id": 1, "bone_id": 1},
            {"geo": vg.combine(
                vg.vertical_ribbon_x(0, 420, -108, 14, 34, 48, segs=8),
                vg.vertical_ribbon_x(0, 420, 108, 14, 34, 48, segs=8),
                vg.beveled_slash_wave(14, 355, 432, -18, 18, 18, 18, arch_z=16, ridge_h=12),
            ), "material_id": 2, "bone_id": 2},
        ],
        "emitters": [
            {
                "name": "Em_PreviewSparks", "parent": 0, "pivot": (200, 0, 20), "tex_id": 3,
                "filter_mode": "Additive", "head_or_tail": "Tail", "rows": 1, "cols": 1,
                "speed": 140, "variation": 0.4, "lat": 25, "grav": 80, "life": 0.42, "time": 0.44,
                "rate": [(0, 0), (120, 30), (1800, 34), (1860, 0)], "w": 170, "l": 360, "tail_length": 0.48,
                "c1": (1.0, 0.86, 0.40), "c2": (1.0, 0.32, 0.06), "c3": (0.45, 0.04, 0.02),
                "alpha": (225, 165, 0), "scale": (14, 9, 3),
            },
        ],
    }

    # ------------------------------------------------------------------
    # 3. WarlordCleaveArc: 【体素粒子+RIBB动态刀光重构】彻底告别拉伸面片！
    #    高速挥斧骨骼 + 世界空间双 RIBB 刀光/血影条带 + 4x4 暗烟/血焰 + Tail 切向火花 + XYQuad 震波
    # ------------------------------------------------------------------
    specs["WarlordCleaveArc"] = {
        "name": "WarlordCleaveArc",
        "sequences": [("Birth", 0, 200, True), ("Stand", 233, 466, False), ("Death", 500, 733, True)],
        "preview_ms": (110, 225, 480),
        "cam": (55, -360, 290, 42, 55),
        "preview_ortho": 270.0,
        "bounds_radius": 340.0,
        "textures": [TEX_SCORCH, TEX_SLASH, TEX_QUAKE, TEX_SPARK, TEX_EMBER, TEX_SMOKE],
        "tex_anims": [
            [(0, 0.0, 0.0, 0.0), (733, 0.6, 0.0, 0.0)],
        ],
        "materials": [
            {"tex_id": 0, "filter_mode": "Blend", "alpha": [(0, 0.0), (80, 0.36), (420, 0.24), (733, 0.0)]},
            {"tex_id": 1, "filter_mode": "Additive", "tex_anim_id": 0, "alpha": [(0, 0.94), (240, 0.92), (480, 0.50), (733, 0.0)]},
            {"tex_id": 1, "filter_mode": "Additive", "alpha": [(0, 0.90), (120, 0.82), (240, 0.0), (733, 0.0)]},
        ],
        "bones": [
            {"name": "Bone_Root", "parent": None, "pivot": (0, 0, 0), "scl": [(0, 0.75), (160, 1.05), (733, 1.0)]},
            {
                # 巨斧挥斩主臂（-102° -> +82° 高速爆发过冲）
                "name": "Bone_Layer", "parent": 0, "pivot": (0, 0, 48),
                "rot": [(0, 0, 0, -102), (110, 0, 0, 14), (205, 0, 0, 82), (466, 0, 0, 92), (733, 0, 0, 98)],
            },
            # 外锋刃尖枢轴（倾斜 48° 朝向魔兽 45° 俯视镜头，让动态 RIBB 刀光锋芒毕露！）
            {"name": "Bone_TipOuter", "parent": 1, "pivot": (195, 0, 50), "rot": [(0, 48, 0, 0), (733, 48, 0, 0)]},
            # 中刃血影枢轴（半径 130）
            {"name": "Bone_TipMid", "parent": 1, "pivot": (130, 0, 44), "rot": [(0, 42, 0, 0), (733, 42, 0, 0)]},
            # 切向外喷火花方向骨（+Z 朝外上方，令火花沿斧刃切向四溅）
            {"name": "Bone_SparkAim", "parent": 2, "pivot": (195, 0, 50), "rot": [(0, 0, 78, 12), (733, 0, 78, 12)]},
        ],
        "geosets": [
            # 柔边暗焦影衬托 + 240ms 瞬闪白金斧刃核（确保远镜头瞬间辨识挥砍轨迹）
            {"geo": vg.translate_geo(vg.planar_disc(24, 0, 185, z=12, uv_r=195), 95, 0, 0), "material_id": 0, "bone_id": 0},
            {"geo": vg.beveled_slash_wave(14, 138, 208, -32, 32, 42, 48, arch_z=12, ridge_h=14), "material_id": 2, "bone_id": 1},
        ],
        "ribbons": [
            {
                "name": "Rib_OuterPlasmaBlade", "parent": 2, "pivot": (195, 0, 50),
                "height_above": 50, "height_below": 42, "alpha": 0.92, "color": (1.0, 1.0, 1.0),
                "rate": 80, "life": 0.28, "material_id": 1, "grav": 0.0,
                "visibility": [(0, 1), (220, 0), (733, 0)],
            },
            {
                "name": "Rib_InnerFlameBlade", "parent": 3, "pivot": (130, 0, 44),
                "height_above": 40, "height_below": 34, "alpha": 0.88, "color": (1.0, 1.0, 1.0),
                "rate": 68, "life": 0.30, "material_id": 1, "grav": 10.0,
                "visibility": [(0, 1), (220, 0), (733, 0)],
            },
        ],
        "emitters": [
            {
                # 1) Blend 4x4 轻烟衬托：点缀刀锋体积，不糊暗画面
                "name": "Em_SlashSmoke", "parent": 3, "pivot": (130, 0, 42), "tex_id": 5,
                "filter_mode": "Blend", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 95, "variation": 0.45, "lat": 65, "grav": 42, "life": 0.56, "time": 0.42,
                "rate": [(0, 42), (185, 34), (225, 0), (733, 0)], "w": 60, "l": 60, "tail_length": 0.0,
                "c1": (0.85, 0.55, 0.45), "c2": (0.45, 0.28, 0.28), "c3": (0.18, 0.14, 0.16),
                "alpha": (102, 54, 0), "scale": (50, 92, 118),
            },
            {
                # 2) Additive 4x4 16帧饱满血焰刃风
                "name": "Em_SlashFire", "parent": 2, "pivot": (195, 0, 50), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 175, "variation": 0.42, "lat": 60, "grav": 55, "life": 0.52, "time": 0.44,
                "rate": [(0, 185), (200, 175), (240, 0), (733, 0)], "w": 68, "l": 68, "tail_length": 0.0,
                "c1": (1.0, 0.74, 0.24), "c2": (1.0, 0.30, 0.04), "c3": (0.78, 0.08, 0.02),
                "alpha": (225, 175, 0), "scale": (68, 126, 152),
            },
            {
                # 3) Tail 高速切向迸射金属火花
                "name": "Em_SlashSparks", "parent": 4, "pivot": (195, 0, 50), "tex_id": 3,
                "filter_mode": "Additive", "head_or_tail": "Tail", "rows": 1, "cols": 1,
                "speed": 640, "variation": 0.40, "lat": 48, "grav": -540, "life": 0.48, "time": 0.44,
                "rate": [(0, 185), (195, 175), (235, 0), (733, 0)], "w": 55, "l": 55, "tail_length": 0.62,
                "c1": (1.0, 0.86, 0.42), "c2": (1.0, 0.42, 0.06), "c3": (0.80, 0.10, 0.02),
                "alpha": (235, 185, 0), "scale": (20, 13, 4),
            },
            {
                # 4) XYQuad 贴地瞬爆冲击波环（无几何棱边！）
                "name": "Em_SlashShockXY", "parent": 0, "pivot": (115, 0, 18), "tex_id": 2,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 1, "cols": 1, "xy_quad": True,
                "speed": 0, "variation": 0.1, "lat": 5, "grav": 0, "life": 0.34, "time": 0.42,
                "rate": [(0, 0), (55, 16), (140, 0), (733, 0)], "w": 20, "l": 20, "tail_length": 0.0,
                "c1": (1.0, 0.78, 0.28), "c2": (1.0, 0.36, 0.05), "c3": (0.78, 0.10, 0.02),
                "alpha": (210, 145, 0), "scale": (95, 250, 330),
            },
            {
                # 5) 滞空余烬星火缓缓飘散
                "name": "Em_SlashCinders", "parent": 2, "pivot": (195, 0, 48), "tex_id": 3,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 1, "cols": 1,
                "speed": 115, "variation": 0.50, "lat": 75, "grav": 85, "life": 0.65, "time": 0.44,
                "rate": [(0, 46), (200, 48), (240, 0), (733, 0)], "w": 60, "l": 60, "tail_length": 0.0,
                "c1": (1.0, 0.84, 0.40), "c2": (1.0, 0.34, 0.06), "c3": (0.50, 0.04, 0.02),
                "alpha": (225, 165, 0), "scale": (14, 9, 3),
            },
        ],
    }

    # ------------------------------------------------------------------
    # 4. WarlordQuakeRing: 【纯粒子震撼砸地重构】彻底移除车轮盘与 15 根三角刺！
    #    柔边焦坑 + XYQuad 湍流气浪波 + Blend 翻涌尘烟冲击环 + 4x4 爆裂岩浆火环 + Tail 飞溅岩火雨 + 核心闪光
    # ------------------------------------------------------------------
    specs["WarlordQuakeRing"] = {
        "name": "WarlordQuakeRing",
        "sequences": [("Birth", 0, 233, True), ("Stand", 266, 566, False), ("Death", 600, 900, True)],
        "preview_ms": (90, 240, 620),
        "cam": (0, -460, 340, 56, 0),
        "preview_ortho": 295.0,
        "bounds_radius": 390.0,
        "textures": [TEX_SCORCH, TEX_QUAKE, TEX_SPARK, TEX_EMBER, TEX_SMOKE],
        "tex_anims": [
            [(0, 0.0, 0.0, 0.0), (900, 0.2, 0.0, 0.0)],
        ],
        "materials": [
            {"tex_id": 0, "filter_mode": "Blend", "alpha": [(0, 0.0), (55, 0.42), (580, 0.30), (900, 0.0)]},
        ],
        "bones": [
            {"name": "Bone_Root", "parent": None, "pivot": (0, 0, 0), "scl": [(0, 0.35), (160, 1.06), (566, 1.02), (900, 0.90)]},
            {"name": "Bone_Layer", "parent": 0, "pivot": (0, 0, 18), "rot": [(0, 0, 0, 0), (900, 0, 0, 90)]},
        ],
        "geosets": [
            # 仅保留柔边黑曜焦坑，零三角尖刺、零辐射车轮盘！
            {"geo": vg.planar_disc(26, 0, 245, z=12, uv_r=255), "material_id": 0, "bone_id": 0},
        ],
        "emitters": [
            {
                # 1) XYQuad 纯柔边湍流血焰冲击气浪环
                "name": "Em_QuakeShockXY", "parent": 0, "pivot": (0, 0, 18), "tex_id": 1,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 1, "cols": 1, "xy_quad": True,
                "speed": 0, "variation": 0.1, "lat": 4, "grav": 0, "life": 0.44, "time": 0.42,
                "rate": [(0, 18), (150, 9), (230, 0), (900, 0)], "w": 20, "l": 20, "tail_length": 0.0,
                "c1": (1.0, 0.78, 0.28), "c2": (1.0, 0.36, 0.05), "c3": (0.78, 0.10, 0.02),
                "alpha": (220, 150, 0), "scale": (82, 295, 405),
            },
            {
                # 2) Blend 4x4 轻烟冲击环（点缀轮廓，绝不糊暗地面）
                "name": "Em_QuakeDustSmoke", "parent": 0, "pivot": (0, 0, 24), "tex_id": 4,
                "filter_mode": "Blend", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 310, "variation": 0.42, "lat": 82, "grav": 40, "life": 0.72, "time": 0.42,
                "rate": [(0, 38), (170, 30), (250, 0), (900, 0)], "w": 115, "l": 115, "tail_length": 0.0,
                "c1": (0.90, 0.56, 0.42), "c2": (0.44, 0.28, 0.26), "c3": (0.16, 0.13, 0.15),
                "alpha": (102, 54, 0), "scale": (56, 115, 158),
            },
            {
                # 3) Additive 4x4 径向爆散滚滚熔岩火环
                "name": "Em_QuakeFireRing", "parent": 0, "pivot": (0, 0, 24), "tex_id": 3,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 360, "variation": 0.40, "lat": 80, "grav": -40, "life": 0.68, "time": 0.44,
                "rate": [(0, 152), (240, 122), (360, 0), (900, 0)], "w": 100, "l": 100, "tail_length": 0.0,
                "c1": (1.0, 0.74, 0.24), "c2": (1.0, 0.30, 0.04), "c3": (0.78, 0.08, 0.02),
                "alpha": (225, 175, 0), "scale": (70, 142, 172),
            },
            {
                # 4) Tail 高抛碎岩熔岩火花喷溅
                "name": "Em_QuakeSparks", "parent": 0, "pivot": (0, 0, 30), "tex_id": 2,
                "filter_mode": "Additive", "head_or_tail": "Tail", "rows": 1, "cols": 1,
                "speed": 580, "variation": 0.44, "lat": 62, "grav": -660, "life": 0.62, "time": 0.44,
                "rate": [(0, 175), (200, 145), (295, 0), (900, 0)], "w": 125, "l": 125, "tail_length": 0.60,
                "c1": (1.0, 0.86, 0.42), "c2": (1.0, 0.42, 0.06), "c3": (0.80, 0.10, 0.02),
                "alpha": (235, 185, 0), "scale": (20, 13, 4),
            },
            {
                # 5) 砸地瞬间核心烈金点闪
                "name": "Em_QuakeFlash", "parent": 0, "pivot": (0, 0, 38), "tex_id": 3,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "head_uv": (0, 3, 1), "head_decay_uv": (4, 7, 1),
                "speed": 15, "variation": 0.1, "lat": 10, "grav": 0, "life": 0.25, "time": 0.34,
                "rate": [(0, 18), (95, 0), (900, 0)], "w": 20, "l": 20, "tail_length": 0.0,
                "c1": (1.0, 0.86, 0.38), "c2": (1.0, 0.56, 0.14), "c3": (0.82, 0.16, 0.03),
                "alpha": (205, 115, 0), "scale": (80, 190, 50),
            },
        ],
    }

    # ------------------------------------------------------------------
    # 5. WarlordCataclysm: 【体素火山喷发重构】零圆柱管体、零纸片尖刺！
    #    6 层粒子交响（XYQuad 裂地震波 + Blend 火山暗烟蘑菇云 + 4x4 冲天熔岩喷柱 + 径向火浪 + Tail 岩浆雨）+ 双螺旋 RIBB 焰藤
    # ------------------------------------------------------------------
    specs["WarlordCataclysm"] = {
        "name": "WarlordCataclysm",
        "sequences": [("Birth", 0, 266, True), ("Stand", 300, 800, False), ("Death", 833, 1166, True)],
        "preview_ms": (110, 340, 760),
        "cam": (0, -520, 380, 110, 0),
        "preview_ortho": 325.0,
        "bounds_radius": 440.0,
        "textures": [TEX_SCORCH, TEX_QUAKE, TEX_SLASH, TEX_SPARK, TEX_EMBER, TEX_SMOKE],
        "tex_anims": [
            [(0, 0.0, 0.0, 0.0), (1166, 1.4, 0.0, 0.0)],
        ],
        "materials": [
            {"tex_id": 0, "filter_mode": "Blend", "alpha": [(0, 0.0), (66, 0.42), (760, 0.30), (1166, 0.0)]},
            {"tex_id": 2, "filter_mode": "Additive", "tex_anim_id": 0, "alpha": [(0, 0.94), (580, 0.88), (960, 0.0), (1166, 0.0)]},
        ],
        "bones": [
            {"name": "Bone_Root", "parent": None, "pivot": (0, 0, 0), "scl": [(0, 0.35), (180, 1.08), (800, 1.04), (1166, 0.85)]},
            {
                # 螺旋喷发主轴：高速自转并冲天抬升，拉出双股螺旋熔岩焰藤！
                "name": "Bone_Layer", "parent": 0, "pivot": (0, 0, 18),
                "trn": [(0, 0, 0, 0), (320, 0, 0, 285), (600, 0, 0, 355), (1166, 0, 0, 380)],
                "rot": [(0, 0, 0, 0), (320, 0, 0, 420), (600, 0, 0, 620), (1166, 0, 0, 720)],
                "scl": [(0, 1.15, 1.15, 1.0), (320, 0.65, 0.65, 1.0), (600, 0.45, 0.45, 1.0), (1166, 0.30, 0.30, 1.0)],
            },
            {"name": "Bone_HelixA", "parent": 1, "pivot": (135, 0, 18)},
            {"name": "Bone_HelixB", "parent": 1, "pivot": (-135, 0, 18)},
        ],
        "geosets": [
            # 仅保留一块柔边暗黑焦坑底图，拒绝任何生硬圆柱或尖刺几何体！
            {"geo": vg.planar_disc(28, 0, 275, z=12, uv_r=285), "material_id": 0, "bone_id": 0},
        ],
        "ribbons": [
            {
                "name": "Rib_MagmaHelixA", "parent": 2, "pivot": (135, 0, 18),
                "height_above": 37, "height_below": 37, "alpha": 0.92, "color": (1.0, 1.0, 1.0),
                "rate": 56, "life": 0.44, "material_id": 1, "grav": 40.0,
                "visibility": [(0, 1), (620, 0), (1166, 0)],
            },
            {
                "name": "Rib_MagmaHelixB", "parent": 3, "pivot": (-135, 0, 18),
                "height_above": 37, "height_below": 37, "alpha": 0.92, "color": (1.0, 1.0, 1.0),
                "rate": 56, "life": 0.44, "material_id": 1, "grav": 40.0,
                "visibility": [(0, 1), (620, 0), (1166, 0)],
            },
        ],
        "emitters": [
            {
                # 1) XYQuad 贴地双重扩张裂地震波
                "name": "Em_CataShockXY", "parent": 0, "pivot": (0, 0, 18), "tex_id": 1,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 1, "cols": 1, "xy_quad": True,
                "speed": 0, "variation": 0.1, "lat": 4, "grav": 0, "life": 0.48, "time": 0.42,
                "rate": [(0, 20), (220, 11), (380, 0), (1166, 0)], "w": 24, "l": 24, "tail_length": 0.0,
                "c1": (1.0, 0.78, 0.28), "c2": (1.0, 0.36, 0.05), "c3": (0.78, 0.10, 0.02),
                "alpha": (220, 150, 0), "scale": (90, 325, 450),
            },
            {
                # 2) Blend 4x4 轻透火山暗烟云（仅做体积对比衬托，绝不遮盖烈焰！）
                "name": "Em_CataDarkSmoke", "parent": 0, "pivot": (0, 0, 28), "tex_id": 5,
                "filter_mode": "Blend", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 245, "variation": 0.45, "lat": 68, "grav": 58, "life": 0.82, "time": 0.42,
                "rate": [(0, 46), (280, 32), (420, 0), (1166, 0)], "w": 135, "l": 135, "tail_length": 0.0,
                "c1": (0.95, 0.58, 0.42), "c2": (0.48, 0.28, 0.26), "c3": (0.16, 0.13, 0.15),
                "alpha": (102, 54, 0), "scale": (61, 124, 166),
            },
            {
                # 3) Additive 4x4 冲天熔岩火柱喷流
                "name": "Em_CataGeyser", "parent": 0, "pivot": (0, 0, 24), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 580, "variation": 0.38, "lat": 22, "grav": -220, "life": 0.78, "time": 0.44,
                "rate": [(0, 160), (460, 134), (620, 0), (1166, 0)], "w": 96, "l": 96, "tail_length": 0.0,
                "c1": (1.0, 0.74, 0.24), "c2": (1.0, 0.30, 0.04), "c3": (0.78, 0.08, 0.02),
                "alpha": (225, 175, 0), "scale": (74, 160, 195),
            },
            {
                # 4) Additive 4x4 贴地径向外爆滚滚火浪
                "name": "Em_CataRadialBlast", "parent": 0, "pivot": (0, 0, 26), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 395, "variation": 0.40, "lat": 84, "grav": -50, "life": 0.68, "time": 0.44,
                "rate": [(0, 135), (380, 110), (520, 0), (1166, 0)], "w": 115, "l": 115, "tail_length": 0.0,
                "c1": (1.0, 0.72, 0.22), "c2": (0.98, 0.28, 0.04), "c3": (0.74, 0.08, 0.02),
                "alpha": (210, 155, 0), "scale": (70, 146, 178),
            },
            {
                # 5) Tail 高速喷泉式熔岩火花雨
                "name": "Em_CataSparks", "parent": 0, "pivot": (0, 0, 38), "tex_id": 3,
                "filter_mode": "Additive", "head_or_tail": "Tail", "rows": 1, "cols": 1,
                "speed": 740, "variation": 0.42, "lat": 52, "grav": -650, "life": 0.72, "time": 0.44,
                "rate": [(0, 205), (400, 165), (540, 0), (1166, 0)], "w": 150, "l": 150, "tail_length": 0.62,
                "c1": (1.0, 0.86, 0.42), "c2": (1.0, 0.42, 0.06), "c3": (0.80, 0.10, 0.02),
                "alpha": (235, 185, 0), "scale": (22, 14, 4),
            },
            {
                # 6) 爆发核心烈金点闪
                "name": "Em_CataCoreFlash", "parent": 0, "pivot": (0, 0, 44), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "head_uv": (0, 3, 1), "head_decay_uv": (4, 7, 1),
                "speed": 20, "variation": 0.1, "lat": 12, "grav": 0, "life": 0.25, "time": 0.34,
                "rate": [(0, 20), (105, 9), (145, 0), (1166, 0)], "w": 24, "l": 24, "tail_length": 0.0,
                "c1": (1.0, 0.86, 0.38), "c2": (1.0, 0.56, 0.14), "c3": (0.82, 0.16, 0.03),
                "alpha": (205, 115, 0), "scale": (92, 220, 58),
            },
        ],
    }

    # ------------------------------------------------------------------
    # 6. WarlordBloodAura: 【纯粒子+双螺旋RIBB狂暴斗气重构】轻盈锐利、零糊团
    # ------------------------------------------------------------------
    specs["WarlordBloodAura"] = {
        "name": "WarlordBloodAura",
        "sequences": [("Birth", 0, 266, True), ("Stand", 300, 1600, False), ("Death", 1633, 1900, True)],
        "preview_ms": (160, 940, 1740),
        "cam": (0, -340, 255, 62, 0),
        "preview_ortho": 225.0,
        "bounds_radius": 260.0,
        "textures": [TEX_SCORCH, TEX_VORTEX, TEX_SLASH, TEX_SPARK, TEX_EMBER, TEX_SMOKE],
        "tex_anims": [
            [(0, 0.0, 0.0, 0.0), (1900, 2.0, 0.0, 0.0)],
        ],
        "materials": [
            {"tex_id": 0, "filter_mode": "Blend", "alpha": [(0, 0.0), (160, 0.52), (1600, 0.52), (1900, 0.0)]},
            {"tex_id": 1, "filter_mode": "Additive", "alpha": [(0, 0.0), (140, 0.62), (1600, 0.62), (1900, 0.0)]},
            {"tex_id": 2, "filter_mode": "Additive", "tex_anim_id": 0, "alpha": [(0, 0.0), (140, 0.88), (1600, 0.88), (1900, 0.0)]},
        ],
        "bones": [
            {
                "name": "Bone_Root", "parent": None, "pivot": (0, 0, 0),
                "rot": [(0, 0, 0, 0), (1600, 0, 0, 360), (1900, 0, 0, 420)],
                "scl": [(0, 0.35), (266, 1.02), (1600, 1.02), (1900, 0.14)],
            },
            {
                "name": "Bone_Layer", "parent": 0, "pivot": (0, 0, 32),
                "trn": [(0, 0, 0, 0), (800, 0, 0, 72), (1600, 0, 0, 10), (1900, 0, 0, 0)],
                "rot": [(0, 0, 0, 0), (800, 0, 0, 520), (1600, 0, 0, 1040), (1900, 0, 0, 1180)],
            },
            {"name": "Bone_AuraRibA", "parent": 1, "pivot": (96, 0, 42)},
            {"name": "Bone_AuraRibB", "parent": 1, "pivot": (-96, 0, 70)},
        ],
        "geosets": [
            {"geo": vg.planar_disc(24, 0, 134, z=12, uv_r=140), "material_id": 0, "bone_id": 0},
            {"geo": vg.planar_disc(24, 30, 128, z=15, uv_r=136), "material_id": 1, "bone_id": 0},
        ],
        "ribbons": [
            {
                "name": "Rib_BloodAuraA", "parent": 2, "pivot": (96, 0, 42),
                "height_above": 16, "height_below": 14, "alpha": 0.88, "color": (1.0, 1.0, 1.0),
                "rate": 46, "life": 0.36, "material_id": 2, "grav": 42.0,
                "visibility": [(0, 1), (1620, 0), (1900, 0)],
            },
            {
                "name": "Rib_BloodAuraB", "parent": 3, "pivot": (-96, 0, 70),
                "height_above": 16, "height_below": 14, "alpha": 0.86, "color": (1.0, 1.0, 1.0),
                "rate": 46, "life": 0.36, "material_id": 2, "grav": 42.0,
                "visibility": [(0, 1), (1620, 0), (1900, 0)],
            },
        ],
        "emitters": [
            {
                "name": "Em_BloodSmoke", "parent": 0, "pivot": (0, 0, 26), "tex_id": 5,
                "filter_mode": "Blend", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 70, "variation": 0.40, "lat": 36, "grav": 68, "life": 0.68, "time": 0.42,
                "rate": [(0, 0), (133, 20), (1600, 22), (1680, 0)], "w": 100, "l": 100, "tail_length": 0.0,
                "c1": (0.85, 0.38, 0.34), "c2": (0.36, 0.18, 0.18), "c3": (0.14, 0.10, 0.12),
                "alpha": (102, 54, 0), "scale": (41, 74, 100),
            },
            {
                "name": "Em_BloodAuraMist", "parent": 0, "pivot": (0, 0, 28), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 125, "variation": 0.38, "lat": 30, "grav": 115, "life": 0.62, "time": 0.44,
                "rate": [(0, 0), (133, 38), (1600, 42), (1680, 0)], "w": 96, "l": 96, "tail_length": 0.0,
                "c1": (1.0, 0.74, 0.24), "c2": (1.0, 0.30, 0.04), "c3": (0.78, 0.08, 0.02),
                "alpha": (195, 145, 0), "scale": (42, 70, 32),
            },
            {
                "name": "Em_BloodRiseSparks", "parent": 0, "pivot": (0, 0, 26), "tex_id": 3,
                "filter_mode": "Additive", "head_or_tail": "Tail", "rows": 1, "cols": 1,
                "speed": 230, "variation": 0.35, "lat": 24, "grav": 145, "life": 0.60, "time": 0.44,
                "rate": [(0, 0), (133, 34), (1600, 38), (1680, 0)], "w": 110, "l": 110, "tail_length": 0.54,
                "c1": (1.0, 0.84, 0.40), "c2": (0.98, 0.18, 0.06), "c3": (0.42, 0.02, 0.02),
                "alpha": (225, 165, 0), "scale": (15, 10, 3),
            },
        ],
    }

    return specs


def load_tex_images() -> dict[str, Image.Image]:
    mapping = {}
    for blp_name in TEXTURE_BLPS:
        png = ART / "textures" / "final" / (blp_name[:-4] + ".png")
        mapping[f"warlord\\textures\\{blp_name}"] = Image.open(png).convert("RGBA")
    return mapping


def compose_previews() -> None:
    # 1) 3x2 主预览网格 warlord-models.png
    cols, rows = 3, 2
    cell = 256
    sheet = Image.new("RGB", (cols * cell, rows * cell + 36), "#0A0E16")
    draw = ImageDraw.Draw(sheet)
    for idx, mdx_name in enumerate(MODEL_MDXS):
        stem = mdx_name[:-4]
        img = Image.open(ART / "previews" / f"{stem}.png").convert("RGB").resize((240, 240), Image.Resampling.LANCZOS)
        x = (idx % cols) * cell + 8
        y = (idx // cols) * cell + 8
        sheet.paste(img, (x, y))
        draw.text((x + 6, y + 242), stem.replace("Warlord", ""), fill="#E7BD63")
    sheet.save(ART / "previews" / "warlord-models.png")

    # 2) Birth / Peak / Afterglow 三帧动态演变图 warlord-dynamics.png
    tile = 224
    pad = 12
    label_w = 156
    w = label_w + 3 * (tile + pad) + pad
    h = len(MODEL_MDXS) * (tile + pad) + pad
    dyn = Image.new("RGB", (w, h), "#080B12")
    dd = ImageDraw.Draw(dyn)
    for r, mdx_name in enumerate(MODEL_MDXS):
        stem = mdx_name[:-4]
        y0 = pad + r * (tile + pad)
        dd.text((12, y0 + tile // 2 - 8), stem.replace("Warlord", ""), fill="#E7BD63")
        for c, tag in enumerate(("birth", "peak", "after")):
            x0 = label_w + pad + c * (tile + pad)
            im = Image.open(ART / "previews" / f"{stem}_{tag}.png").convert("RGB").resize((tile, tile), Image.Resampling.LANCZOS)
            dyn.paste(im, (x0, y0))
            dd.text((x0 + 6, y0 + tile - 16), tag, fill="#B8C2D4")
    dyn.save(ART / "previews" / "warlord-dynamics.png")


def main() -> None:
    (ART / "mdl").mkdir(parents=True, exist_ok=True)
    (ART / "previews").mkdir(parents=True, exist_ok=True)
    (OUT / "models").mkdir(parents=True, exist_ok=True)

    specs = build_warlord_specs()
    tex_imgs = load_tex_images()

    for mdx_name in MODEL_MDXS:
        stem = mdx_name[:-4]
        spec = specs[stem]
        mdl_text, mdx_bytes = codec.compile_model(spec)

        mdl_path = ART / "mdl" / f"{stem}.mdl"
        mdx_path = OUT / "models" / mdx_name
        mdl_path.write_text(mdl_text, encoding="utf-8")
        mdx_path.write_bytes(mdx_bytes)

        parsed = codec.parse_mdx_binary(mdx_bytes)
        print(
            f"[Warlord] {stem}: tris={parsed['triangles']} geos={parsed['geosets']} "
            f"bones={len(parsed['bones'])} emitters={parsed['emitters']} size={len(mdx_bytes)/1024:.1f}KB"
        )

        # 渲染 Birth / Peak / Afterglow 三帧预览
        for tag, t_ms in zip(("birth", "peak", "after"), spec["preview_ms"]):
            frame = codec.render_vfx_frame(spec, tex_imgs, t_ms, spec["cam"], size=320)
            frame.save(ART / "previews" / f"{stem}_{tag}.png")
            if tag == "peak":
                frame.save(ART / "previews" / f"{stem}.png")

    compose_previews()
    print("[Warlord] 全部 6 个高细节 MDX 800 模型与动态预览图生成完毕！")


if __name__ == "__main__":
    main()
