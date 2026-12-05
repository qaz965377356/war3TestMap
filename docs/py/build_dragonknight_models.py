#!/usr/bin/env python3
"""炽焰龙裔·赤龙骑士高细节 3D 特效模型构建器（纯 Python MDX 800 管线）。

每个模型包含：
- Blend 暗黑火山灰焦痕底层（高明暗反差、拒绝泛白糊成一团）
- 3~4 Geoset 立体建模（龙翼展开剪影、破空音爆龙枪、拱形龙息火焰隧道、天降陨星彗尾、八芒星龙纹圣域、冲天龙灾炎柱）
- 3 骨骼独立动画曲线（Bone_Root / Bone_Layer / Bone_Flare），平面法阵圆盘绝不挂线性 UV 滚动
- 2 个爆发关键帧 ParticleEmitter2（拉伸 Tail 圣金彗星火花 + 2x2 序列帧龙焰火云）
"""

from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import mdx800_codec as codec
import vfx_geometry_lib as vg
from dragonknight_asset_manifest import ART, MODEL_MDXS, OUT, TEXTURE_BLPS

TEX_SLASH = r"dragonknight\textures\DragonFlameSlash.blp"
TEX_STREAM = r"dragonknight\textures\DragonBreathStream.blp"
TEX_METEOR = r"dragonknight\textures\DragonMeteorCore.blp"
TEX_RUNE = r"dragonknight\textures\DragonRuneAura.blp"
TEX_EMBER = r"dragonknight\textures\DragonEmber.blp"
TEX_SCORCH = r"dragonknight\textures\DragonScorch.blp"
TEX_SPARK = r"dragonknight\textures\DragonSpark.blp"
TEX_SMOKE = r"dragonknight\textures\DragonSmoke.blp"


def build_dragonknight_specs() -> dict[str, dict]:
    specs: dict[str, dict] = {}

    # ------------------------------------------------------------------
    # 1. DragonTransformBurst: 【双翼动态RIBB展开 + 体积龙炎觉醒爆裂重构】零贴图羽片与圆罩！
    # ------------------------------------------------------------------
    specs["DragonTransformBurst"] = {
        "name": "DragonTransformBurst",
        "sequences": [("Birth", 0, 233, True), ("Stand", 266, 600, False), ("Death", 633, 900, True)],
        "preview_ms": (110, 280, 650),
        "cam": (0, -470, 345, 90, 0),
        "preview_ortho": 295.0,
        "bounds_radius": 380.0,
        "textures": [TEX_SCORCH, TEX_RUNE, TEX_SLASH, TEX_METEOR, TEX_SPARK, TEX_EMBER, TEX_SMOKE],
        "tex_anims": [
            [(0, 0.0, 0.0, 0.0), (900, 1.5, 0.0, 0.0)],
        ],
        "materials": [
            {"tex_id": 0, "filter_mode": "Blend", "alpha": [(0, 0.0), (66, 0.42), (580, 0.30), (900, 0.0)]},
            {"tex_id": 1, "filter_mode": "Additive", "alpha": [(0, 0.25), (75, 0.88), (560, 0.72), (900, 0.0)]},
            {"tex_id": 2, "filter_mode": "Additive", "tex_anim_id": 0, "alpha": [(0, 0.94), (420, 0.88), (780, 0.0), (900, 0.0)]},
        ],
        "bones": [
            {"name": "Bone_Root", "parent": None, "pivot": (0, 0, 0), "scl": [(0, 0.30), (180, 1.08), (600, 1.04), (900, 0.92)]},
            {
                "name": "Bone_Layer", "parent": 0, "pivot": (0, 0, 38),
                "trn": [(0, 0, 0, 0), (240, 0, 0, 130), (600, 0, 0, 190), (900, 0, 0, 210)],
                "rot": [(0, 0, 0, 0), (300, 0, 0, 280), (900, 0, 0, 520)],
            },
            # 左/右龙翼翼尖展开骨：高速向两侧斜上方展开，用 RIBB 实时划出炽焰巨龙双翼！
            {
                "name": "Bone_WingL", "parent": 0, "pivot": (0, 0, 48),
                "trn": [(0, 0, 16, 0), (140, -25, 195, 135), (290, -55, 255, 195), (900, -65, 275, 210)],
                "rot": [(0, 35, 0, 0), (290, 35, 0, 0), (900, 35, 0, 0)],
            },
            {
                "name": "Bone_WingR", "parent": 0, "pivot": (0, 0, 48),
                "trn": [(0, 0, -16, 0), (140, -25, -195, 135), (290, -55, -255, 195), (900, -65, -275, 210)],
                "rot": [(0, -35, 0, 0), (290, -35, 0, 0), (900, -35, 0, 0)],
            },
        ],
        "geosets": [
            {"geo": vg.planar_disc(26, 0, 225, z=12, uv_r=235), "material_id": 0, "bone_id": 0},
            {"geo": vg.planar_disc(28, 0, 215, z=15, uv_r=225), "material_id": 1, "bone_id": 0},
        ],
        "ribbons": [
            {
                "name": "Rib_DragonWingL", "parent": 2, "pivot": (0, 0, 48),
                "height_above": 39, "height_below": 34, "alpha": 0.92, "color": (1.0, 1.0, 1.0),
                "rate": 62, "life": 0.28, "material_id": 2, "grav": 18.0,
                "visibility": [(0, 1), (285, 0), (900, 0)],
            },
            {
                "name": "Rib_DragonWingR", "parent": 3, "pivot": (0, 0, 48),
                "height_above": 39, "height_below": 34, "alpha": 0.92, "color": (1.0, 1.0, 1.0),
                "rate": 62, "life": 0.28, "material_id": 2, "grav": 18.0,
                "visibility": [(0, 1), (285, 0), (900, 0)],
            },
        ],
        "emitters": [
            {
                "name": "Em_TransformShockXY", "parent": 0, "pivot": (0, 0, 18), "tex_id": 3,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 1, "cols": 1, "xy_quad": True,
                "speed": 0, "variation": 0.1, "lat": 4, "grav": 0, "life": 0.42, "time": 0.42,
                "rate": [(0, 18), (150, 9), (220, 0), (900, 0)], "w": 20, "l": 20, "tail_length": 0.0,
                "c1": (1.0, 0.86, 0.32), "c2": (1.0, 0.44, 0.06), "c3": (0.82, 0.12, 0.02),
                "alpha": (220, 150, 0), "scale": (82, 290, 405),
            },
            {
                "name": "Em_TransformSmoke", "parent": 0, "pivot": (0, 0, 26), "tex_id": 6,
                "filter_mode": "Blend", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 225, "variation": 0.42, "lat": 72, "grav": 60, "life": 0.72, "time": 0.42,
                "rate": [(0, 40), (180, 30), (260, 0), (900, 0)], "w": 115, "l": 115, "tail_length": 0.0,
                "c1": (0.95, 0.72, 0.42), "c2": (0.42, 0.28, 0.24), "c3": (0.14, 0.12, 0.14),
                "alpha": (102, 54, 0), "scale": (52, 110, 150),
            },
            {
                "name": "Em_TransformFire", "parent": 0, "pivot": (0, 0, 32), "tex_id": 5,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 310, "variation": 0.40, "lat": 66, "grav": 52, "life": 0.68, "time": 0.44,
                "rate": [(0, 155), (260, 125), (370, 0), (900, 0)], "w": 110, "l": 110, "tail_length": 0.0,
                "c1": (1.0, 0.86, 0.30), "c2": (1.0, 0.46, 0.06), "c3": (0.85, 0.14, 0.02),
                "alpha": (225, 175, 0), "scale": (68, 138, 168),
            },
            {
                "name": "Em_TransformSparks", "parent": 0, "pivot": (0, 0, 44), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Tail", "rows": 1, "cols": 1,
                "speed": 610, "variation": 0.40, "lat": 62, "grav": -380, "life": 0.60, "time": 0.44,
                "rate": [(0, 185), (220, 145), (330, 0), (900, 0)], "w": 135, "l": 135, "tail_length": 0.62,
                "c1": (1.0, 0.90, 0.42), "c2": (1.0, 0.50, 0.08), "c3": (0.85, 0.14, 0.02),
                "alpha": (235, 185, 0), "scale": (21, 14, 4),
            },
        ],
    }

    # ------------------------------------------------------------------
    # 2. DragonLanceThrust: 【高速突刺RIBB龙枪 + 音爆火焰喷射重构】零扁平交叉条片！
    # ------------------------------------------------------------------
    specs["DragonLanceThrust"] = {
        "name": "DragonLanceThrust",
        "sequences": [("Birth", 0, 166, True), ("Stand", 200, 433, False), ("Death", 466, 666, True)],
        "preview_ms": (95, 210, 460),
        "cam": (145, -370, 275, 48, 145),
        "preview_ortho": 255.0,
        "bounds_radius": 350.0,
        "textures": [TEX_SCORCH, TEX_STREAM, TEX_SLASH, TEX_SPARK, TEX_EMBER, TEX_SMOKE],
        "tex_anims": [
            [(0, 0.0, 0.0, 0.0), (666, 1.8, 0.0, 0.0)],
        ],
        "materials": [
            {"tex_id": 0, "filter_mode": "Blend", "alpha": [(0, 0.0), (50, 0.45), (380, 0.30), (666, 0.0)]},
            {"tex_id": 1, "filter_mode": "Additive", "alpha": [(0, 0.94), (175, 0.92), (280, 0.0), (666, 0.0)]},
            {"tex_id": 2, "filter_mode": "Additive", "tex_anim_id": 0, "alpha": [(0, 0.94), (220, 0.88), (520, 0.0), (666, 0.0)]},
        ],
        "bones": [
            {"name": "Bone_Root", "parent": None, "pivot": (0, 0, 0), "scl": [(0, 0.75), (140, 1.04), (666, 1.0)]},
            {
                # 突刺枪尖骨：沿 +X 轴 150ms 极速破空贯穿，同时绕 X 轴自转！
                "name": "Bone_Layer", "parent": 0, "pivot": (0, 0, 50),
                "trn": [(0, -15, 0, 0), (150, 295, 0, 0), (380, 325, 0, 0), (666, 335, 0, 0)],
                "rot": [(0, 0, 88, 0), (150, 220, 88, 0), (666, 320, 88, 0)],
                "scl": [(0, 0.90), (150, 1.15), (260, 0.12), (666, 0.05)],
            },
            # 水平/竖直双交叉 RIBB 枪影附着骨
            {"name": "Bone_SpearRibH", "parent": 1, "pivot": (0, 0, 50), "rot": [(0, 0, 0, 0), (666, 0, 0, 0)]},
            {"name": "Bone_SpearRibV", "parent": 1, "pivot": (0, 0, 50), "rot": [(0, 90, 0, 0), (666, 90, 0, 0)]},
        ],
        "geosets": [
            {"geo": vg.translate_geo(vg.planar_disc(22, 0, 135, z=12, uv_r=145), 145, 0, 0), "material_id": 0, "bone_id": 0},
            # 紧凑高能棱面龙枪矛尖（仅 85 长，极速贯穿后瞬间消隐）
            {"geo": vg.spearhead_3d(x_base=-25, x_tip=65, r_base=24, z_center=50, facets=6), "material_id": 1, "bone_id": 1},
        ],
        "ribbons": [
            {
                "name": "Rib_SpearCoreH", "parent": 2, "pivot": (0, 0, 50),
                "height_above": 24, "height_below": 24, "alpha": 0.92, "color": (1.0, 1.0, 1.0),
                "rate": 72, "life": 0.22, "material_id": 2, "grav": 0.0,
                "visibility": [(0, 1), (170, 0), (666, 0)],
            },
            {
                "name": "Rib_SpearCoreV", "parent": 3, "pivot": (0, 0, 50),
                "height_above": 24, "height_below": 24, "alpha": 0.88, "color": (1.0, 1.0, 1.0),
                "rate": 72, "life": 0.22, "material_id": 2, "grav": 0.0,
                "visibility": [(0, 1), (170, 0), (666, 0)],
            },
        ],
        "emitters": [
            {
                "name": "Em_LanceSmoke", "parent": 1, "pivot": (0, 0, 50), "tex_id": 5,
                "filter_mode": "Blend", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 90, "variation": 0.40, "lat": 48, "grav": 42, "life": 0.50, "time": 0.42,
                "rate": [(0, 36), (155, 30), (185, 0), (666, 0)], "w": 32, "l": 32, "tail_length": 0.0,
                "c1": (0.90, 0.65, 0.42), "c2": (0.40, 0.26, 0.24), "c3": (0.14, 0.12, 0.14),
                "alpha": (102, 54, 0), "scale": (38, 74, 104),
            },
            {
                "name": "Em_LanceFlame", "parent": 1, "pivot": (0, 0, 50), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 180, "variation": 0.38, "lat": 38, "grav": 30, "life": 0.50, "time": 0.44,
                "rate": [(0, 148), (170, 135), (205, 0), (666, 0)], "w": 34, "l": 34, "tail_length": 0.0,
                "c1": (1.0, 0.86, 0.30), "c2": (1.0, 0.46, 0.06), "c3": (0.85, 0.14, 0.02),
                "alpha": (225, 175, 0), "scale": (52, 98, 122),
            },
            {
                "name": "Em_LanceSparks", "parent": 1, "pivot": (0, 0, 50), "tex_id": 3,
                "filter_mode": "Additive", "head_or_tail": "Tail", "rows": 1, "cols": 1,
                "speed": 720, "variation": 0.35, "lat": 28, "grav": -160, "life": 0.44, "time": 0.44,
                "rate": [(0, 165), (175, 160), (210, 0), (666, 0)], "w": 34, "l": 34, "tail_length": 0.62,
                "c1": (1.0, 0.90, 0.42), "c2": (1.0, 0.50, 0.08), "c3": (0.85, 0.14, 0.02),
                "alpha": (235, 185, 0), "scale": (20, 13, 4),
            },
        ],
    }

    # ------------------------------------------------------------------
    # 3. DragonBreathCone: 【纯体积粒子喷射龙息重构】彻底移除锥形拉伸网格管体！
    #    前向俯仰骨骼（+Z 直指 +X）驱动真实喷火器级 4x4 龙焰洪流 + Blend 火山浓烟 + Tail 彗星火花 + XYQuad 灼地火浪 + 双 RIBB 龙魂流光
    # ------------------------------------------------------------------
    specs["DragonBreathCone"] = {
        "name": "DragonBreathCone",
        "sequences": [("Birth", 0, 200, True), ("Stand", 233, 566, False), ("Death", 600, 866, True)],
        "preview_ms": (110, 340, 650),
        "cam": (220, -520, 370, 52, 220),
        "preview_ortho": 310.0,
        "bounds_radius": 520.0,
        "textures": [TEX_SCORCH, TEX_SLASH, TEX_METEOR, TEX_SPARK, TEX_EMBER, TEX_SMOKE],
        "tex_anims": [
            [(0, 0.0, 0.0, 0.0), (866, 2.0, 0.0, 0.0)],
        ],
        "materials": [
            {"tex_id": 0, "filter_mode": "Blend", "alpha": [(0, 0.0), (80, 0.46), (540, 0.36), (866, 0.0)]},
            {"tex_id": 1, "filter_mode": "Additive", "tex_anim_id": 0, "alpha": [(0, 0.90), (360, 0.86), (680, 0.0), (866, 0.0)]},
        ],
        "bones": [
            # Bone_Root 固定地面原点
            {"name": "Bone_Root", "parent": None, "pivot": (0, 0, 0), "scl": [(0, 0.65), (180, 1.05), (866, 1.0)]},
            {
                # 喷火口骨骼：绕 Y 轴俯仰 +88°，令局部 +Z 轴直接沿 +X 轴水平向前猛喷！
                "name": "Bone_Layer", "parent": 0, "pivot": (24, 0, 52),
                "rot": [(0, 0, 88, 0), (866, 0, 88, 0)],
            },
            {
                # 沿 +X 轴前冲扫荡骨：带动地面灼热火浪与双股龙魂 RIBB 向前疾驰
                "name": "Bone_SweepFwd", "parent": 0, "pivot": (25, 0, 48),
                "trn": [(0, 0, 0, 0), (340, 440, 0, -6), (620, 495, 0, -8), (866, 510, 0, -8)],
                "rot": [(0, 0, 0, 0), (340, 260, 0, 0), (866, 420, 0, 0)],
            },
            {"name": "Bone_RibbonA", "parent": 2, "pivot": (25, 36, 54)},
            {"name": "Bone_RibbonB", "parent": 2, "pivot": (25, -36, 54)},
        ],
        "geosets": [
            # 仅保留极淡的地面焦烟衬托，完全移除圆锥管体网格！
            {"geo": vg.translate_geo(vg.planar_disc(24, 0, 175, z=12, uv_r=185), 220, 0, 0), "material_id": 0, "bone_id": 0},
        ],
        "ribbons": [
            {
                "name": "Rib_DragonSoulA", "parent": 3, "pivot": (25, 36, 54),
                "height_above": 20, "height_below": 20, "alpha": 0.88, "color": (1.0, 1.0, 1.0),
                "rate": 58, "life": 0.24, "material_id": 1, "grav": 18.0,
                "visibility": [(0, 1), (360, 0), (866, 0)],
            },
            {
                "name": "Rib_DragonSoulB", "parent": 4, "pivot": (25, -36, 54),
                "height_above": 20, "height_below": 20, "alpha": 0.88, "color": (1.0, 1.0, 1.0),
                "rate": 58, "life": 0.24, "material_id": 1, "grav": 18.0,
                "visibility": [(0, 1), (360, 0), (866, 0)],
            },
        ],
        "emitters": [
            {
                # 1) Blend 4x4 轻烟衬托（点缀龙息深度，绝不遮盖火流）
                "name": "Em_BreathSmoke", "parent": 1, "pivot": (24, 0, 52), "tex_id": 5,
                "filter_mode": "Blend", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 690, "variation": 0.35, "lat": 24, "grav": 78, "life": 0.64, "time": 0.42,
                "rate": [(0, 40), (380, 32), (460, 0), (866, 0)], "w": 36, "l": 36, "tail_length": 0.0,
                "c1": (0.95, 0.72, 0.42), "c2": (0.42, 0.28, 0.24), "c3": (0.14, 0.12, 0.14),
                "alpha": (102, 54, 0), "scale": (48, 112, 162),
            },
            {
                # 2) Additive 4x4 烈金龙息核心高速洪流（14° 紧束高速喷火！）
                "name": "Em_BreathCoreJet", "parent": 1, "pivot": (24, 0, 52), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 880, "variation": 0.28, "lat": 14, "grav": 32, "life": 0.58, "time": 0.44,
                "rate": [(0, 168), (400, 145), (490, 0), (866, 0)], "w": 30, "l": 30, "tail_length": 0.0,
                "c1": (1.0, 0.86, 0.30), "c2": (1.0, 0.46, 0.06), "c3": (0.85, 0.14, 0.02),
                "alpha": (225, 175, 0), "scale": (58, 130, 165),
            },
            {
                # 3) Additive 4x4 外层翻卷猩红龙焰浪涌（26° 扩散翻滚火云！）
                "name": "Em_BreathOuterPlume", "parent": 1, "pivot": (24, 0, 50), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 640, "variation": 0.36, "lat": 26, "grav": 95, "life": 0.68, "time": 0.44,
                "rate": [(0, 128), (400, 110), (490, 0), (866, 0)], "w": 42, "l": 42, "tail_length": 0.0,
                "c1": (1.0, 0.80, 0.26), "c2": (0.98, 0.38, 0.05), "c3": (0.78, 0.10, 0.02),
                "alpha": (205, 155, 0), "scale": (64, 142, 180),
            },
            {
                # 4) Tail 超音速向前激射的圣金火星群
                "name": "Em_BreathSparks", "parent": 1, "pivot": (24, 0, 52), "tex_id": 3,
                "filter_mode": "Additive", "head_or_tail": "Tail", "rows": 1, "cols": 1,
                "speed": 1020, "variation": 0.32, "lat": 22, "grav": -160, "life": 0.48, "time": 0.44,
                "rate": [(0, 175), (400, 150), (480, 0), (866, 0)], "w": 36, "l": 36, "tail_length": 0.60,
                "c1": (1.0, 0.90, 0.42), "c2": (1.0, 0.50, 0.08), "c3": (0.85, 0.14, 0.02),
                "alpha": (235, 185, 0), "scale": (20, 13, 4),
            },
            {
                # 5) XYQuad 贴地热浪环沿吐息前冲方向绽放
                "name": "Em_BreathGroundWave", "parent": 2, "pivot": (25, 0, 18), "tex_id": 2,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 1, "cols": 1, "xy_quad": True,
                "speed": 20, "variation": 0.2, "lat": 8, "grav": 0, "life": 0.38, "time": 0.42,
                "rate": [(0, 16), (340, 13), (400, 0), (866, 0)], "w": 32, "l": 32, "tail_length": 0.0,
                "c1": (1.0, 0.84, 0.30), "c2": (1.0, 0.42, 0.06), "c3": (0.80, 0.12, 0.02),
                "alpha": (210, 145, 0), "scale": (60, 175, 235),
            },
        ],
    }

    # ------------------------------------------------------------------
    # 4. DragonMeteorStrike: 【天降陨星彗尾 + 热核体积爆裂重构】彻底告别车轮圆环与三角刺！
    #    阶段 1 (0..180ms): 紧凑熔岩陨星体 + 双 RIBB 彗星尾 + 4x4 拖尾火烟俯冲砸地
    #    阶段 2 (180ms+): 4 层体积爆裂（XYQuad 冲击波 + Blend 蘑菇烟云 + 4x4 爆裂火球 + Tail 星火风暴）
    # ------------------------------------------------------------------
    specs["DragonMeteorStrike"] = {
        "name": "DragonMeteorStrike",
        "sequences": [("Birth", 0, 233, True), ("Stand", 266, 633, False), ("Death", 666, 966, True)],
        "preview_ms": (115, 315, 660),
        "cam": (0, -490, 355, 95, 0),
        "preview_ortho": 315.0,
        "bounds_radius": 440.0,
        "textures": [TEX_SCORCH, TEX_METEOR, TEX_SLASH, TEX_SPARK, TEX_EMBER, TEX_SMOKE],
        "tex_anims": [
            [(0, 0.0, 0.0, 0.0), (966, 1.8, 0.0, 0.0)],
        ],
        "materials": [
            {"tex_id": 0, "filter_mode": "Blend", "alpha": [(0, 0.0), (165, 0.0), (195, 0.44), (650, 0.32), (966, 0.0)]},
            {"tex_id": 2, "filter_mode": "Additive", "tex_anim_id": 0, "alpha": [(0, 0.94), (185, 0.92), (260, 0.0), (966, 0.0)]},
            {"tex_id": 0, "filter_mode": "Blend", "alpha": [(0, 0.48), (190, 0.38), (320, 0.0), (966, 0.0)]},
        ],
        "bones": [
            {"name": "Bone_Root", "parent": None, "pivot": (0, 0, 0), "scl": [(0, 0.35), (175, 0.35), (210, 1.08), (966, 1.0)]},
            {
                # 陨星俯冲骨：高空 (-165, 0, 440) -> 180ms 狠狠砸地 (0, 0, 18) 后瞬间消隐！
                "name": "Bone_Layer", "parent": None, "pivot": (0, 0, 20),
                "trn": [(0, -165, 0, 420), (180, 0, 0, 0), (220, 0, 0, -25), (966, 0, 0, -25)],
                "rot": [(0, 0, 22, 0), (180, 160, 22, 220), (966, 160, 22, 220)],
                "scl": [(0, 1.0), (175, 1.12), (195, 0.02), (966, 0.02)],
            },
        ],
        "geosets": [
            # 1) 撞击焦黑弹坑（180ms 才出现，无车轮锯齿！）
            {"geo": vg.planar_disc(26, 0, 245, z=12, uv_r=255), "material_id": 0, "bone_id": 0},
            # 2) 紧凑炽白陨石火核（仅半径 36，零拉长锥体！）
            {"geo": vg.meteor_comet_3d(r_core=36, tail_h=95, segs=10), "material_id": 1, "bone_id": 1},
        ],
        "ribbons": [
            {
                "name": "Rib_CometCore", "parent": 1, "pivot": (0, 0, 20),
                "height_above": 30, "height_below": 30, "alpha": 0.92, "color": (1.0, 1.0, 1.0),
                "rate": 65, "life": 0.22, "material_id": 1, "grav": 0.0,
                "visibility": [(0, 1), (185, 0), (966, 0)],
            },
            {
                "name": "Rib_CometContrail", "parent": 1, "pivot": (0, 0, 20),
                "height_above": 39, "height_below": 39, "alpha": 0.74, "color": (1.0, 1.0, 1.0),
                "rate": 52, "life": 0.28, "material_id": 2, "grav": 25.0,
                "visibility": [(0, 1), (185, 0), (966, 0)],
            },
        ],
        "emitters": [
            {
                # 1) 坠落期：4x4 炽焰彗星拖尾火云
                "name": "Em_MeteorTrailFire", "parent": 1, "pivot": (0, 0, 24), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 95, "variation": 0.40, "lat": 42, "grav": 30, "life": 0.42, "time": 0.44,
                "rate": [(0, 130), (170, 125), (190, 0), (966, 0)], "w": 36, "l": 36, "tail_length": 0.0,
                "c1": (1.0, 0.86, 0.30), "c2": (1.0, 0.46, 0.06), "c3": (0.85, 0.14, 0.02),
                "alpha": (225, 175, 0), "scale": (56, 100, 44),
            },
            {
                # 2) 坠落期：Blend 4x4 轻盈高空焦烟尾迹
                "name": "Em_MeteorTrailSmoke", "parent": 1, "pivot": (0, 0, 28), "tex_id": 5,
                "filter_mode": "Blend", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 65, "variation": 0.45, "lat": 48, "grav": 48, "life": 0.52, "time": 0.42,
                "rate": [(0, 36), (170, 32), (185, 0), (966, 0)], "w": 40, "l": 40, "tail_length": 0.0,
                "c1": (0.90, 0.65, 0.42), "c2": (0.42, 0.28, 0.25), "c3": (0.14, 0.12, 0.14),
                "alpha": (102, 54, 0), "scale": (47, 92, 126),
            },
            {
                # 3) 撞击期(180ms)：XYQuad 贴地烈阳冲击波
                "name": "Em_ImpactShockXY", "parent": 0, "pivot": (0, 0, 18), "tex_id": 1,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 1, "cols": 1, "xy_quad": True,
                "speed": 0, "variation": 0.1, "lat": 4, "grav": 0, "life": 0.46, "time": 0.42,
                "rate": [(0, 0), (172, 0), (182, 20), (330, 9), (400, 0), (966, 0)], "w": 22, "l": 22, "tail_length": 0.0,
                "c1": (1.0, 0.86, 0.32), "c2": (1.0, 0.44, 0.06), "c3": (0.82, 0.12, 0.02),
                "alpha": (220, 150, 0), "scale": (85, 315, 440),
            },
            {
                # 4) 撞击期(180ms)：Blend 4x4 轻盈火山灰烟云（点缀轮廓，不遮火球）
                "name": "Em_ImpactSmoke", "parent": 0, "pivot": (0, 0, 26), "tex_id": 5,
                "filter_mode": "Blend", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 310, "variation": 0.45, "lat": 78, "grav": 65, "life": 0.76, "time": 0.42,
                "rate": [(0, 0), (172, 0), (182, 48), (340, 34), (430, 0), (966, 0)], "w": 145, "l": 145, "tail_length": 0.0,
                "c1": (0.96, 0.72, 0.44), "c2": (0.44, 0.28, 0.24), "c3": (0.15, 0.12, 0.14),
                "alpha": (102, 54, 0), "scale": (65, 134, 178),
            },
            {
                # 5) 撞击期(180ms)：Additive 4x4 爆裂炽金火球蘑菇云
                "name": "Em_ImpactFireball", "parent": 0, "pivot": (0, 0, 28), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 420, "variation": 0.42, "lat": 74, "grav": 42, "life": 0.72, "time": 0.44,
                "rate": [(0, 0), (172, 0), (182, 185), (400, 135), (510, 0), (966, 0)], "w": 145, "l": 145, "tail_length": 0.0,
                "c1": (1.0, 0.86, 0.30), "c2": (1.0, 0.46, 0.06), "c3": (0.85, 0.14, 0.02),
                "alpha": (225, 175, 0), "scale": (76, 162, 196),
            },
            {
                # 6) 撞击期(180ms)：Tail 星爆级圣金彗星火花雨
                "name": "Em_ImpactSparks", "parent": 0, "pivot": (0, 0, 34), "tex_id": 3,
                "filter_mode": "Additive", "head_or_tail": "Tail", "rows": 1, "cols": 1,
                "speed": 740, "variation": 0.42, "lat": 64, "grav": -580, "life": 0.66, "time": 0.44,
                "rate": [(0, 0), (172, 0), (182, 220), (380, 160), (480, 0), (966, 0)], "w": 150, "l": 150, "tail_length": 0.64,
                "c1": (1.0, 0.90, 0.42), "c2": (1.0, 0.50, 0.08), "c3": (0.85, 0.14, 0.02),
                "alpha": (235, 185, 0), "scale": (22, 15, 4),
            },
            {
                # 7) 撞击瞬间核心烈金点闪
                "name": "Em_ImpactCoreFlash", "parent": 0, "pivot": (0, 0, 48), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "head_uv": (0, 3, 1), "head_decay_uv": (4, 7, 1),
                "speed": 20, "variation": 0.1, "lat": 10, "grav": 0, "life": 0.25, "time": 0.34,
                "rate": [(0, 0), (174, 0), (182, 22), (275, 10), (315, 0), (966, 0)], "w": 24, "l": 24, "tail_length": 0.0,
                "c1": (1.0, 0.86, 0.38), "c2": (1.0, 0.56, 0.14), "c3": (0.82, 0.16, 0.03),
                "alpha": (205, 115, 0), "scale": (92, 220, 58),
            },
        ],
    }

    # ------------------------------------------------------------------
    # 5. DragonDomainAura: 【圣金八芒地面法阵 + 双旋RIBB金焰 + 粒子升腾重构】清透灵动！
    # ------------------------------------------------------------------
    specs["DragonDomainAura"] = {
        "name": "DragonDomainAura",
        "sequences": [("Birth", 0, 266, True), ("Stand", 300, 1600, False), ("Death", 1633, 1900, True)],
        "preview_ms": (160, 940, 1740),
        "cam": (0, -370, 275, 58, 0),
        "preview_ortho": 245.0,
        "bounds_radius": 290.0,
        "textures": [TEX_SCORCH, TEX_RUNE, TEX_SLASH, TEX_SPARK, TEX_EMBER],
        "tex_anims": [
            [(0, 0.0, 0.0, 0.0), (1900, 1.8, 0.0, 0.0)],
        ],
        "materials": [
            {"tex_id": 0, "filter_mode": "Blend", "alpha": [(0, 0.0), (150, 0.48), (1600, 0.48), (1900, 0.0)]},
            {"tex_id": 1, "filter_mode": "Additive", "alpha": [(0, 0.0), (140, 0.82), (1600, 0.82), (1900, 0.0)]},
            {"tex_id": 2, "filter_mode": "Additive", "tex_anim_id": 0, "alpha": [(0, 0.0), (140, 0.88), (1600, 0.88), (1900, 0.0)]},
        ],
        "bones": [
            {
                "name": "Bone_Root", "parent": None, "pivot": (0, 0, 0),
                "rot": [(0, 0, 0, 0), (1600, 0, 0, 240), (1900, 0, 0, 290)],
                "scl": [(0, 0.32), (266, 1.04), (1600, 1.04), (1900, 0.14)],
            },
            {
                "name": "Bone_Layer", "parent": 0, "pivot": (0, 0, 28),
                "trn": [(0, 0, 0, 0), (800, 0, 0, 68), (1600, 0, 0, 8), (1900, 0, 0, 0)],
                "rot": [(0, 0, 0, 0), (800, 0, 0, -480), (1600, 0, 0, -960), (1900, 0, 0, -1100)],
            },
            {"name": "Bone_DomainRibA", "parent": 1, "pivot": (132, 0, 36)},
            {"name": "Bone_DomainRibB", "parent": 1, "pivot": (-132, 0, 62)},
        ],
        "geosets": [
            {"geo": vg.planar_disc(26, 0, 188, z=12, uv_r=196), "material_id": 0, "bone_id": 0},
            {"geo": vg.planar_disc(28, 0, 184, z=15, uv_r=192), "material_id": 1, "bone_id": 0},
        ],
        "ribbons": [
            {
                "name": "Rib_DomainGoldA", "parent": 2, "pivot": (132, 0, 36),
                "height_above": 16, "height_below": 14, "alpha": 0.88, "color": (1.0, 1.0, 1.0),
                "rate": 46, "life": 0.38, "material_id": 2, "grav": 36.0,
                "visibility": [(0, 1), (1620, 0), (1900, 0)],
            },
            {
                "name": "Rib_DomainGoldB", "parent": 3, "pivot": (-132, 0, 62),
                "height_above": 16, "height_below": 14, "alpha": 0.86, "color": (1.0, 1.0, 1.0),
                "rate": 46, "life": 0.38, "material_id": 2, "grav": 36.0,
                "visibility": [(0, 1), (1620, 0), (1900, 0)],
            },
        ],
        "emitters": [
            {
                "name": "Em_DomainSparks", "parent": 0, "pivot": (0, 0, 26), "tex_id": 3,
                "filter_mode": "Additive", "head_or_tail": "Tail", "rows": 1, "cols": 1,
                "speed": 200, "variation": 0.35, "lat": 24, "grav": 135, "life": 0.66, "time": 0.44,
                "rate": [(0, 0), (133, 36), (1600, 40), (1680, 0)], "w": 155, "l": 155, "tail_length": 0.54,
                "c1": (1.0, 0.90, 0.42), "c2": (1.0, 0.50, 0.08), "c3": (0.45, 0.06, 0.02),
                "alpha": (225, 165, 0), "scale": (14, 9.5, 3),
            },
            {
                "name": "Em_DomainFlame", "parent": 0, "pivot": (0, 0, 22), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 105, "variation": 0.35, "lat": 28, "grav": 95, "life": 0.68, "time": 0.44,
                "rate": [(0, 0), (133, 32), (1600, 36), (1680, 0)], "w": 145, "l": 145, "tail_length": 0.0,
                "c1": (1.0, 0.86, 0.30), "c2": (1.0, 0.46, 0.06), "c3": (0.85, 0.14, 0.02),
                "alpha": (195, 145, 0), "scale": (42, 68, 30),
            },
        ],
    }

    # ------------------------------------------------------------------
    # 6. DragonCataclysm: 【纯粒子+三螺旋RIBB冲天龙灾炎柱重构】彻底清除 762 面圆柱/三角刺/车轮盘！
    #    6 层体素火山核爆 + 3 股冲天盘旋圣金龙焰 RIBB（420 高度）+ 柔边湍流 XYQuad 冲击气浪
    # ------------------------------------------------------------------
    specs["DragonCataclysm"] = {
        "name": "DragonCataclysm",
        "sequences": [("Birth", 0, 266, True), ("Stand", 300, 800, False), ("Death", 833, 1166, True)],
        "preview_ms": (110, 350, 780),
        "cam": (0, -560, 405, 135, 0),
        "preview_ortho": 350.0,
        "bounds_radius": 480.0,
        "textures": [TEX_SCORCH, TEX_METEOR, TEX_SLASH, TEX_SPARK, TEX_EMBER, TEX_SMOKE],
        "tex_anims": [
            [(0, 0.0, 0.0, 0.0), (1166, 2.0, 0.0, 0.0)],
        ],
        "materials": [
            {"tex_id": 0, "filter_mode": "Blend", "alpha": [(0, 0.0), (66, 0.42), (780, 0.30), (1166, 0.0)]},
            {"tex_id": 2, "filter_mode": "Additive", "tex_anim_id": 0, "alpha": [(0, 0.94), (620, 0.88), (980, 0.0), (1166, 0.0)]},
        ],
        "bones": [
            {"name": "Bone_Root", "parent": None, "pivot": (0, 0, 0), "scl": [(0, 0.35), (180, 1.08), (800, 1.04), (1166, 0.88)]},
            {
                # 三螺旋龙炎主轴：极速旋升至 410 高度，拉出三股盘旋金焰真龙带！
                "name": "Bone_Layer", "parent": 0, "pivot": (0, 0, 18),
                "trn": [(0, 0, 0, 0), (340, 0, 0, 340), (640, 0, 0, 415), (1166, 0, 0, 440)],
                "rot": [(0, 0, 0, 0), (340, 0, 0, 480), (640, 0, 0, 700), (1166, 0, 0, 820)],
                "scl": [(0, 1.20, 1.20, 1.0), (340, 0.68, 0.68, 1.0), (640, 0.45, 0.45, 1.0), (1166, 0.30, 0.30, 1.0)],
            },
            {"name": "Bone_SpiralA", "parent": 1, "pivot": (145, 0, 18)},
            {"name": "Bone_SpiralB", "parent": 1, "pivot": (-72, 125, 18)},
            {"name": "Bone_SpiralC", "parent": 1, "pivot": (-72, -125, 18)},
        ],
        "geosets": [
            # 仅保留一块柔边黑曜焦坑，彻底零圆柱体、零三角刺、零辐条车轮！
            {"geo": vg.planar_disc(28, 0, 285, z=12, uv_r=295), "material_id": 0, "bone_id": 0},
        ],
        "ribbons": [
            {
                "name": "Rib_DragonPillarA", "parent": 2, "pivot": (145, 0, 18),
                "height_above": 39, "height_below": 39, "alpha": 0.92, "color": (1.0, 1.0, 1.0),
                "rate": 56, "life": 0.46, "material_id": 1, "grav": 45.0,
                "visibility": [(0, 1), (640, 0), (1166, 0)],
            },
            {
                "name": "Rib_DragonPillarB", "parent": 3, "pivot": (-72, 125, 18),
                "height_above": 39, "height_below": 39, "alpha": 0.92, "color": (1.0, 1.0, 1.0),
                "rate": 56, "life": 0.46, "material_id": 1, "grav": 45.0,
                "visibility": [(0, 1), (640, 0), (1166, 0)],
            },
            {
                "name": "Rib_DragonPillarC", "parent": 4, "pivot": (-72, -125, 18),
                "height_above": 39, "height_below": 39, "alpha": 0.92, "color": (1.0, 1.0, 1.0),
                "rate": 56, "life": 0.46, "material_id": 1, "grav": 45.0,
                "visibility": [(0, 1), (640, 0), (1166, 0)],
            },
        ],
        "emitters": [
            {
                # 1) XYQuad 纯柔边烈阳气浪冲击环（无任何车轮辐条！）
                "name": "Em_DCataShockXY", "parent": 0, "pivot": (0, 0, 18), "tex_id": 1,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 1, "cols": 1, "xy_quad": True,
                "speed": 0, "variation": 0.1, "lat": 4, "grav": 0, "life": 0.50, "time": 0.42,
                "rate": [(0, 20), (240, 12), (400, 0), (1166, 0)], "w": 24, "l": 24, "tail_length": 0.0,
                "c1": (1.0, 0.86, 0.32), "c2": (1.0, 0.44, 0.06), "c3": (0.82, 0.12, 0.02),
                "alpha": (220, 150, 0), "scale": (92, 340, 465),
            },
            {
                # 2) Blend 4x4 轻透火山灰暗烟云（不糊暗画面）
                "name": "Em_DCataSmoke", "parent": 0, "pivot": (0, 0, 30), "tex_id": 5,
                "filter_mode": "Blend", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 285, "variation": 0.44, "lat": 62, "grav": 72, "life": 0.84, "time": 0.42,
                "rate": [(0, 48), (300, 34), (440, 0), (1166, 0)], "w": 145, "l": 145, "tail_length": 0.0,
                "c1": (0.96, 0.72, 0.42), "c2": (0.44, 0.28, 0.24), "c3": (0.14, 0.12, 0.14),
                "alpha": (102, 54, 0), "scale": (65, 134, 178),
            },
            {
                # 3) Additive 4x4 430 高度冲天烈金圣龙炎柱喷流
                "name": "Em_DCataPillarJet", "parent": 0, "pivot": (0, 0, 24), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 680, "variation": 0.36, "lat": 20, "grav": -190, "life": 0.80, "time": 0.44,
                "rate": [(0, 165), (480, 138), (640, 0), (1166, 0)], "w": 100, "l": 100, "tail_length": 0.0,
                "c1": (1.0, 0.86, 0.30), "c2": (1.0, 0.46, 0.06), "c3": (0.85, 0.14, 0.02),
                "alpha": (225, 175, 0), "scale": (78, 168, 204),
            },
            {
                # 4) Additive 4x4 贴地爆散龙焰火浪
                "name": "Em_DCataRadialWave", "parent": 0, "pivot": (0, 0, 26), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "speed": 420, "variation": 0.40, "lat": 84, "grav": -40, "life": 0.70, "time": 0.44,
                "rate": [(0, 138), (400, 112), (540, 0), (1166, 0)], "w": 115, "l": 115, "tail_length": 0.0,
                "c1": (1.0, 0.80, 0.26), "c2": (0.98, 0.38, 0.05), "c3": (0.78, 0.10, 0.02),
                "alpha": (210, 155, 0), "scale": (72, 150, 184),
            },
            {
                # 5) Tail 焚天冲空圣金彗星火花暴雨
                "name": "Em_DCataSparks", "parent": 0, "pivot": (0, 0, 44), "tex_id": 3,
                "filter_mode": "Additive", "head_or_tail": "Tail", "rows": 1, "cols": 1,
                "speed": 780, "variation": 0.42, "lat": 48, "grav": -580, "life": 0.74, "time": 0.44,
                "rate": [(0, 215), (420, 175), (560, 0), (1166, 0)], "w": 160, "l": 160, "tail_length": 0.64,
                "c1": (1.0, 0.90, 0.42), "c2": (1.0, 0.50, 0.08), "c3": (0.85, 0.14, 0.02),
                "alpha": (235, 185, 0), "scale": (22, 15, 4),
            },
            {
                # 6) 爆发核心烈金点闪
                "name": "Em_DCataCoreFlash", "parent": 0, "pivot": (0, 0, 52), "tex_id": 4,
                "filter_mode": "Additive", "head_or_tail": "Head", "rows": 4, "cols": 4,
                "head_uv": (0, 3, 1), "head_decay_uv": (4, 7, 1),
                "speed": 20, "variation": 0.1, "lat": 12, "grav": 0, "life": 0.25, "time": 0.34,
                "rate": [(0, 22), (110, 10), (155, 0), (1166, 0)], "w": 24, "l": 24, "tail_length": 0.0,
                "c1": (1.0, 0.86, 0.38), "c2": (1.0, 0.56, 0.14), "c3": (0.82, 0.16, 0.03),
                "alpha": (205, 115, 0), "scale": (92, 220, 58),
            },
        ],
    }

    return specs


def load_tex_images() -> dict[str, Image.Image]:
    mapping = {}
    for blp_name in TEXTURE_BLPS:
        png = ART / "textures" / "final" / (blp_name[:-4] + ".png")
        mapping[f"dragonknight\\textures\\{blp_name}"] = Image.open(png).convert("RGBA")
    return mapping


def compose_previews() -> None:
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
        draw.text((x + 6, y + 242), stem.replace("Dragon", ""), fill="#E7BD63")
    sheet.save(ART / "previews" / "dragonknight-models.png")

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
        dd.text((12, y0 + tile // 2 - 8), stem.replace("Dragon", ""), fill="#E7BD63")
        for c, tag in enumerate(("birth", "peak", "after")):
            x0 = label_w + pad + c * (tile + pad)
            im = Image.open(ART / "previews" / f"{stem}_{tag}.png").convert("RGB").resize((tile, tile), Image.Resampling.LANCZOS)
            dyn.paste(im, (x0, y0))
            dd.text((x0 + 6, y0 + tile - 16), tag, fill="#B8C2D4")
    dyn.save(ART / "previews" / "dragonknight-dynamics.png")


def main() -> None:
    (ART / "mdl").mkdir(parents=True, exist_ok=True)
    (ART / "previews").mkdir(parents=True, exist_ok=True)
    (OUT / "models").mkdir(parents=True, exist_ok=True)

    specs = build_dragonknight_specs()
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
            f"[DragonKnight] {stem}: tris={parsed['triangles']} geos={parsed['geosets']} "
            f"bones={len(parsed['bones'])} emitters={parsed['emitters']} size={len(mdx_bytes)/1024:.1f}KB"
        )

        for tag, t_ms in zip(("birth", "peak", "after"), spec["preview_ms"]):
            frame = codec.render_vfx_frame(spec, tex_imgs, t_ms, spec["cam"], size=320)
            frame.save(ART / "previews" / f"{stem}_{tag}.png")
            if tag == "peak":
                frame.save(ART / "previews" / f"{stem}.png")

    compose_previews()
    print("[DragonKnight] 全部 6 个高细节 MDX 800 模型与动态预览图生成完毕！")


if __name__ == "__main__":
    main()
