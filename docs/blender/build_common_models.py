"""通用素材库 19 个模型构建脚本（Blender 3.4.1 + export_mdl 3.4）。

包含：
- equip_models (6)：CommonRuneSword, CommonWarAxe, CommonArcaneStaff, CommonKiteShield, CommonLootChest, CommonLootBeam
- shop_models (3)：CommonWeaponShop, CommonPotionShop, CommonRelicAltar
- vfx_pack (10)：VfxSlashHorizontal, VfxSlashCross, VfxSlashHeavyCleave, VfxShockwaveRing,
  VfxShockwaveCone, VfxTelegraphCircle, VfxSpellFireBurst, VfxSpellFrostNova, VfxSpellArcaneOrb, VfxSpellHolyAura

严格遵循：
1. 每模型前执行 bpy.ops.wm.read_factory_settings(use_empty=True)，彻底隔离 Action 与骨骼。
2. 导出 MDL 瞬间解绑 Action 并归零骨骼变换，避免第 0 帧缩放污染静态顶点。
3. 实模 FilterMode None + 阴影光照预览；发光/特效 FilterMode Additive + 黑底发亮预览。
4. 仅向 Additive Layer 注入 Alpha 关键帧与 TVertexAnim，绝不污染实模漫反射图集。
"""

import math
import re
import sys
from pathlib import Path

import addon_utils
import bpy
from mathutils import Euler, Vector

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "docs" / "py"))
from common_library_manifest import ART_DIR, MODEL_SPECS

TEX_EQUIP = r"common\textures\CommonEquipAtlas.blp"
TEX_SHOP = r"common\textures\CommonShopAtlas.blp"
TEX_SLASH = r"common\textures\CommonSlashArc.blp"
TEX_RING = r"common\textures\CommonShockRing.blp"
TEX_RUNE = r"common\textures\CommonSpellRune.blp"
TEX_FLAME = r"common\textures\CommonFlameWave.blp"
TEX_FROST = r"common\textures\CommonFrostShard.blp"
TEX_SPARK = r"common\textures\CommonSpark.blp"


# ---------------------------------------------------------------------------
# 几何与 UV 工具
# ---------------------------------------------------------------------------

def atlas_uv(col: int, row: int, u: float, v: float):
    """4x4 图集 UV：col 0..3 从左到右，row 0..3 从上到下，v=0 底 -> v=1 顶。"""
    bu = (col + 0.05 + 0.90 * u) / 4.0
    bv = 1.0 - (row + 0.05 + 0.90 * (1.0 - v)) / 4.0
    return (bu, bv)


def planar_uv(co, uv_radius: float):
    return (co[0] / (2.0 * uv_radius) + 0.5, co[1] / (2.0 * uv_radius) + 0.5)


def combine(*parts):
    verts, faces, face_uvs = [], [], []
    for pv, pf, pu in parts:
        base = len(verts)
        verts.extend(pv)
        faces.extend(tuple(base + i for i in f) for f in pf)
        face_uvs.extend(pu)
    return verts, faces, face_uvs


def transform_geo(geo, offset=(0.0, 0.0, 0.0), rot_deg=(0.0, 0.0, 0.0), scale=(1.0, 1.0, 1.0)):
    verts, faces, uvs = geo
    rot = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix()
    ox, oy, oz = offset
    sx, sy, sz = scale
    out_v = []
    for x, y, z in verts:
        p = rot @ Vector((x * sx, y * sy, z * sz))
        out_v.append((p.x + ox, p.y + oy, p.z + oz))
    return out_v, list(faces), list(uvs)


def box_part(cx, cy, cz, dx, dy, dz, col, row):
    """生成带 4x4 图集 UV 的长方体（dx/dy/dz 为全尺寸）。"""
    hx, hy, hz = dx * 0.5, dy * 0.5, dz * 0.5
    verts = [
        (cx - hx, cy - hy, cz - hz),
        (cx + hx, cy - hy, cz - hz),
        (cx + hx, cy + hy, cz - hz),
        (cx - hx, cy + hy, cz - hz),
        (cx - hx, cy - hy, cz + hz),
        (cx + hx, cy - hy, cz + hz),
        (cx + hx, cy + hy, cz + hz),
        (cx - hx, cy + hy, cz + hz),
    ]
    faces = [
        (0, 3, 2, 1),  # bottom
        (4, 5, 6, 7),  # top
        (0, 1, 5, 4),  # -y
        (1, 2, 6, 5),  # +x
        (2, 3, 7, 6),  # +y
        (3, 0, 4, 7),  # -x
    ]
    uv_quad = (
        atlas_uv(col, row, 0.0, 0.0),
        atlas_uv(col, row, 1.0, 0.0),
        atlas_uv(col, row, 1.0, 1.0),
        atlas_uv(col, row, 0.0, 1.0),
    )
    return verts, faces, [uv_quad] * len(faces)


def prism_part(segs, r_bot, r_top, z_bot, z_top, col, row, cx=0.0, cy=0.0, cap_top=True, cap_bot=True):
    """生成带图集 UV 的多棱柱/圆台。"""
    verts, faces, uvs = [], [], []
    for i in range(segs):
        a = i * math.tau / segs
        verts.append((cx + r_bot * math.cos(a), cy + r_bot * math.sin(a), z_bot))
    for i in range(segs):
        a = i * math.tau / segs
        verts.append((cx + r_top * math.cos(a), cy + r_top * math.sin(a), z_top))
    for i in range(segs):
        ni = (i + 1) % segs
        u0, u1 = i / segs, (i + 1) / segs
        faces.append((i, ni, segs + ni, segs + i))
        uvs.append((
            atlas_uv(col, row, u0, 0.0),
            atlas_uv(col, row, u1, 0.0),
            atlas_uv(col, row, u1, 1.0),
            atlas_uv(col, row, u0, 1.0),
        ))
    if cap_top and r_top > 0.01:
        tc = len(verts)
        verts.append((cx, cy, z_top))
        for i in range(segs):
            ni = (i + 1) % segs
            faces.append((tc, segs + i, segs + ni))
            uvs.append((atlas_uv(col, row, 0.5, 0.5), atlas_uv(col, row, 0.1, 0.9), atlas_uv(col, row, 0.9, 0.9)))
    if cap_bot and r_bot > 0.01:
        bc = len(verts)
        verts.append((cx, cy, z_bot))
        for i in range(segs):
            ni = (i + 1) % segs
            faces.append((bc, ni, i))
            uvs.append((atlas_uv(col, row, 0.5, 0.5), atlas_uv(col, row, 0.9, 0.1), atlas_uv(col, row, 0.1, 0.1)))
    return verts, faces, uvs


def crystal_part(r_mid, z_bot, z_mid, z_top, segs, col=None, row=None, local_uv=False, cx=0.0, cy=0.0):
    """菱形棱晶，支持图集 UV 或局部条带 UV。"""
    verts = [(cx, cy, z_bot), (cx, cy, z_top)]
    for i in range(segs):
        a = i * math.tau / segs
        verts.append((cx + r_mid * math.cos(a), cy + r_mid * math.sin(a), z_mid))
    faces, uvs = [], []
    for i in range(segs):
        ni = (i + 1) % segs
        u0, u1 = i / segs, (i + 1) / segs
        # 上半
        faces.append((1, 2 + i, 2 + ni))
        # 下半
        faces.append((0, 2 + ni, 2 + i))
        if local_uv:
            uvs.append(((0.5, 0.96), (0.12, 0.45), (0.88, 0.45)))
            uvs.append(((0.5, 0.04), (0.88, 0.45), (0.12, 0.45)))
        else:
            uvs.append((atlas_uv(col, row, 0.5, 1.0), atlas_uv(col, row, u0, 0.5), atlas_uv(col, row, u1, 0.5)))
            uvs.append((atlas_uv(col, row, 0.5, 0.0), atlas_uv(col, row, u1, 0.5), atlas_uv(col, row, u0, 0.5)))
    return verts, faces, uvs


def planar_ring(segs, r_in, r_out, z=14.0, uv_r=220.0):
    verts, faces, uvs = [], [], []
    for i in range(segs):
        a0 = i * math.tau / segs
        a1 = (i + 1) * math.tau / segs
        b = len(verts)
        q = [
            (r_in * math.cos(a0), r_in * math.sin(a0), z),
            (r_out * math.cos(a0), r_out * math.sin(a0), z),
            (r_out * math.cos(a1), r_out * math.sin(a1), z),
            (r_in * math.cos(a1), r_in * math.sin(a1), z),
        ]
        verts.extend(q)
        faces.append((b, b + 1, b + 2, b + 3))
        uvs.append(tuple(planar_uv(c, uv_r) for c in q))
    return verts, faces, uvs


def ring_strip(segs, r_in, r_out, z_in=14.0, z_out=14.0):
    """周向带状环（u 沿圆周 0..1, v 沿半径 0..1），适合旋转流动。"""
    verts, faces, uvs = [], [], []
    for i in range(segs + 1):
        t = i / segs
        a = t * math.tau
        verts.append((r_in * math.cos(a), r_in * math.sin(a), z_in))
        verts.append((r_out * math.cos(a), r_out * math.sin(a), z_out))
    for i in range(segs):
        b = i * 2
        u0, u1 = i / segs, (i + 1) / segs
        faces.append((b, b + 1, b + 3, b + 2))
        uvs.append(((u0, 0.04), (u0, 0.96), (u1, 0.96), (u1, 0.04)))
    return verts, faces, uvs


def slash_arc(segs, r_in, r_out, ang0_deg, ang1_deg, z0, z1, roll_z=18.0):
    verts, faces, uvs = [], [], []
    for i in range(segs + 1):
        t = i / segs
        a = math.radians(ang0_deg + (ang1_deg - ang0_deg) * t)
        z = z0 + (z1 - z0) * t
        oz = z + roll_z * math.sin(t * math.pi)
        verts.append((r_in * math.cos(a), r_in * math.sin(a), z))
        verts.append((r_out * math.cos(a), r_out * math.sin(a), oz))
    for i in range(segs):
        b = i * 2
        u0, u1 = i / segs, (i + 1) / segs
        faces.append((b, b + 1, b + 3, b + 2))
        uvs.append(((u0, 0.04), (u0, 0.96), (u1, 0.96), (u1, 0.04)))
    return verts, faces, uvs


def cone_arc(segs, r_in, r_out, spread_deg=45.0, z=15.0, lift_out=0.0):
    """沿 +X 方向展开的扇形冲击波弧（-spread_deg .. +spread_deg）。"""
    verts, faces, uvs = [], [], []
    for i in range(segs + 1):
        t = i / segs
        a = math.radians(-spread_deg + 2.0 * spread_deg * t)
        verts.append((r_in * math.cos(a), r_in * math.sin(a), z))
        verts.append((r_out * math.cos(a), r_out * math.sin(a), z + lift_out))
    for i in range(segs):
        b = i * 2
        u0, u1 = i / segs, (i + 1) / segs
        faces.append((b, b + 1, b + 3, b + 2))
        uvs.append(((u0, 0.04), (u0, 0.96), (u1, 0.96), (u1, 0.04)))
    return verts, faces, uvs


def vertical_cylinder_band(segs, r_bot, r_top, z_bot, z_top):
    """竖直局部 UV 圆柱/圆锥光柱（u 环绕, v 从下到上）。"""
    verts, faces, uvs = [], [], []
    for i in range(segs + 1):
        t = i / segs
        a = t * math.tau
        verts.append((r_bot * math.cos(a), r_bot * math.sin(a), z_bot))
        verts.append((r_top * math.cos(a), r_top * math.sin(a), z_top))
    for i in range(segs):
        b = i * 2
        u0, u1 = i / segs, (i + 1) / segs
        faces.append((b, b + 1, b + 3, b + 2))
        uvs.append(((u0, 0.03), (u0, 0.97), (u1, 0.97), (u1, 0.03)))
    return verts, faces, uvs


def cross_billboard(width, height, z_bot=0.0):
    """正交十字面片（适合火焰柱/光刃，v=0 底 -> v=1 顶）。"""
    hw = width * 0.5
    v1 = [(-hw, 0, z_bot), (hw, 0, z_bot), (hw, 0, z_bot + height), (-hw, 0, z_bot + height)]
    v2 = [(0, -hw, z_bot), (0, hw, z_bot), (0, hw, z_bot + height), (0, -hw, z_bot + height)]
    uv = ((0.05, 0.03), (0.95, 0.03), (0.95, 0.97), (0.05, 0.97))
    return v1 + v2, [(0, 1, 2, 3), (4, 5, 6, 7)], [uv, uv]


def spike_ring(count, dist, width, height, tilt_out=22.0, z_base=10.0):
    verts, faces, uvs = [], [], []
    for i in range(count):
        a = i * math.tau / count
        ca, sa = math.cos(a), math.sin(a)
        tx, ty = -sa, ca
        cx, cy = dist * ca, dist * sa
        tip = (cx + tilt_out * ca, cy + tilt_out * sa, z_base + height)
        l = (cx - tx * width * 0.5, cy - ty * width * 0.5, z_base)
        r = (cx + tx * width * 0.5, cy + ty * width * 0.5, z_base)
        bi = (cx - ca * width * 0.4, cy - sa * width * 0.4, z_base)
        b = len(verts)
        verts.extend([tip, l, r, bi])
        faces.extend([(b, b + 1, b + 2), (b, b + 2, b + 3), (b, b + 3, b + 1)])
        uv_tri = ((0.5, 0.96), (0.12, 0.04), (0.88, 0.04))
        uvs.extend([uv_tri, uv_tri, uv_tri])
    return verts, faces, uvs


def corridor_strip(x0, x1, half_w, z=15.0, segs=6):
    verts, faces, uvs = [], [], []
    for i in range(segs + 1):
        t = i / segs
        x = x0 + (x1 - x0) * t
        w = half_w * (1.0 - 0.14 * (t ** 2))
        verts.append((x, -w, z))
        verts.append((x, w, z))
    for i in range(segs):
        b = i * 2
        v0, v1 = i / segs, (i + 1) / segs
        faces.append((b, b + 1, b + 3, b + 2))
        uvs.append(((0.03, v0), (0.97, v0), (0.97, v1), (0.03, v1)))
    return verts, faces, uvs


# ---------------------------------------------------------------------------
# 19 个模型几何构建
# ---------------------------------------------------------------------------

def build_model_geos(name: str):
    # === equip_models ===
    if name == "CommonRuneSword":
        # 握柄中心在 (0,0,0)，剑尖朝 +Z
        hilt = combine(
            prism_part(6, 3.2, 3.2, -16, 14, 0, 3),        # 缠革握柄 (col 3, row 0)
            prism_part(8, 7.5, 4.0, -24, -16, 2, 0),       # 鎏金剑首 (col 2, row 0)
            box_part(0, 0, 17, 6, 34, 6, 2, 0),            # 护手横挡
            box_part(0, 17, 18, 8, 8, 8, 2, 0),            # 护手翼尖
            box_part(0, -17, 18, 8, 8, 8, 2, 0),
        )
        # 剑身与剑脊
        blade_v = [
            (-3.2, -7.5, 20), (3.2, -7.5, 20), (0, -9.5, 20), (0, 9.5, 20), (3.2, 7.5, 20), (-3.2, 7.5, 20),
            (-2.4, -5.8, 108), (2.4, -5.8, 108), (0, -7.2, 108), (0, 7.2, 108), (2.4, 5.8, 108), (-2.4, 5.8, 108),
            (0, 0, 134),
        ]
        blade_f = [
            (0, 2, 8, 6), (2, 1, 7, 8), (1, 4, 10, 7), (4, 3, 9, 10), (3, 5, 11, 9), (5, 0, 6, 11),
            (6, 8, 12), (8, 7, 12), (7, 10, 12), (10, 9, 12), (9, 11, 12), (11, 6, 12),
        ]
        blade_uv = [(atlas_uv(0, 0, 0.1, 0.1), atlas_uv(0, 0, 0.9, 0.1), atlas_uv(0, 0, 0.9, 0.9), atlas_uv(0, 0, 0.1, 0.9))] * 6 + \
                   [(atlas_uv(1, 2, 0.2, 0.2), atlas_uv(1, 2, 0.8, 0.2), atlas_uv(1, 2, 0.5, 0.95))] * 6
        g1 = combine(hilt, (blade_v, blade_f, blade_uv))
        # 发光层：护手蓝宝石核心 + 剑脊双面符文流光
        g2 = combine(
            crystal_part(5.5, 11, 17, 23, 6, local_uv=True),
            transform_geo(cross_billboard(15, 92, 24), rot_deg=(0, 0, 0)),
        )
        return g1, g2

    if name == "CommonWarAxe":
        # 握柄中心在 (0,0,0)，斧刃朝 +X/-X 展开以便正视清晰辨识，顶部 +Z=120
        shaft = combine(
            prism_part(6, 3.8, 4.4, -26, 114, 0, 3),
            prism_part(6, 8.0, 4.2, -34, -24, 1, 0),
            prism_part(6, 6.5, 2.0, 112, 130, 2, 0),
            box_part(0, 0, 82, 20, 14, 28, 1, 0),
        )
        axe_parts = []
        for sign in (-1.0, 1.0):
            av = [
                (sign * 8, 0, 70), (sign * 8, 0, 96),
                (sign * 34, -4.5, 52), (sign * 34, 4.5, 52),
                (sign * 42, -5.0, 84), (sign * 42, 5.0, 84),
                (sign * 34, -4.5, 114), (sign * 34, 4.5, 114),
                (sign * 52, 0, 46), (sign * 58, 0, 84), (sign * 50, 0, 120),
            ]
            af = [
                (0, 2, 4, 1), (1, 4, 6), (0, 1, 5, 3), (1, 5, 7),
                (2, 8, 9, 4), (4, 9, 10, 6), (3, 5, 9, 8), (5, 7, 10, 9),
                (0, 3, 8, 2), (1, 6, 10), (1, 10, 7),
            ]
            auv = []
            for idx, f in enumerate(af):
                c, r = (1, 2) if 4 <= idx <= 7 else (1, 0)
                if len(f) == 4:
                    auv.append((atlas_uv(c, r, 0.1, 0.1), atlas_uv(c, r, 0.9, 0.1), atlas_uv(c, r, 0.9, 0.9), atlas_uv(c, r, 0.1, 0.9)))
                else:
                    auv.append((atlas_uv(c, r, 0.1, 0.1), atlas_uv(c, r, 0.9, 0.1), atlas_uv(c, r, 0.5, 0.9)))
            axe_parts.append((av, af, auv))
        g1 = combine(shaft, *axe_parts)
        # 紧贴双刃外缘的熔岩发光弧
        g2 = combine(
            transform_geo(slash_arc(10, 36, 60, -42, 42, 0, 0, roll_z=0), offset=(4, 0, 84), rot_deg=(90, 0, 0)),
            transform_geo(slash_arc(10, 36, 60, 138, 222, 0, 0, roll_z=0), offset=(-4, 0, 84), rot_deg=(90, 0, 0)),
        )
        return g1, g2

    if name == "CommonArcaneStaff":
        staff = combine(
            prism_part(6, 3.0, 3.8, -28, 104, 0, 3),       # 杖身
            prism_part(8, 6.0, 3.2, -36, -26, 2, 0),       # 底部金箍
            prism_part(8, 4.2, 8.5, 96, 110, 2, 0),        # 冠座
            box_part(0, -14, 124, 5, 6, 30, 2, 0),         # 左弯爪
            box_part(0, 14, 124, 5, 6, 30, 2, 0),          # 右弯爪
            box_part(0, -9, 138, 5, 12, 5, 2, 0),
            box_part(0, 9, 138, 5, 12, 5, 2, 0),
        )
        g2 = combine(
            crystal_part(9.5, 112, 126, 142, 6, local_uv=True),
            ring_strip(14, 11, 20, z_in=126, z_out=126),
        )
        return staff, g2

    if name == "CommonKiteShield":
        # 盾面朝 +X，背面握把在 (0,0,0)
        sv = [
            (-3, -24, 24), (-3, 0, 28), (-3, 24, 24),
            (-3, -22, -6), (-3, 0, -4), (-3, 22, -6),
            (-3, 0, -34),
            (5, -24, 24), (7, 0, 28), (5, 24, 24),
            (5, -22, -6), (7, 0, -4), (5, 22, -6),
            (5, 0, -34),
        ]
        sf = [
            # 正面 6 面
            (7, 8, 11, 10), (8, 9, 12, 11), (10, 11, 13), (11, 12, 13),
            # 背面
            (0, 3, 4, 1), (1, 4, 5, 2), (3, 6, 4), (4, 6, 5),
            # 边沿厚度
            (0, 1, 8, 7), (1, 2, 9, 8), (2, 5, 12, 9), (5, 6, 13, 12), (6, 3, 10, 13), (3, 0, 7, 10),
        ]
        suv = []
        for idx, f in enumerate(sf):
            c, r = (3, 1) if idx < 4 else ((2, 0) if idx >= 8 else (1, 0))
            if len(f) == 4:
                suv.append((atlas_uv(c, r, 0.08, 0.92), atlas_uv(c, r, 0.92, 0.92), atlas_uv(c, r, 0.92, 0.08), atlas_uv(c, r, 0.08, 0.08)))
            else:
                suv.append((atlas_uv(c, r, 0.12, 0.85), atlas_uv(c, r, 0.88, 0.85), atlas_uv(c, r, 0.5, 0.1)))
        handle = box_part(-5, 0, 0, 5, 6, 18, 0, 3)
        g1 = combine((sv, sf, suv), handle)
        # 正面微光符文环（紧贴盾面）
        g2 = transform_geo(ring_strip(16, 11, 20, z_in=0.0, z_out=0.0), offset=(8.0, 0, 2), rot_deg=(0, 90, 0))
        return g1, g2

    if name == "CommonLootChest":
        # Bone_Root: 底座与箱体; Bone_Lid: 铰链位于 y=+22, z=38 的盖子
        body = combine(
            box_part(0, 0, 3, 76, 54, 6, 1, 0),            # 底座暗铁框
            box_part(0, 0, 22, 68, 46, 34, 0, 1),          # 橡木箱体 (col 0, row 1)
            box_part(-32, 0, 22, 6, 48, 36, 2, 0),         # 左金箍带
            box_part(32, 0, 22, 6, 48, 36, 2, 0),          # 右金箍带
            box_part(0, 0, 36, 62, 40, 6, 0, 3),           # 内部暖金内衬 (col 0, row 3)
            box_part(0, -24, 34, 14, 5, 14, 0, 3),         # 正面鎏金锁扣
        )
        lid = combine(
            box_part(0, -23, 8, 70, 48, 16, 0, 1),         # 橡木箱盖 (col 0, row 1)
            box_part(-32, -23, 8, 6, 50, 18, 2, 0),
            box_part(32, -23, 8, 6, 50, 18, 2, 0),
            box_part(0, -23, 18, 56, 32, 6, 2, 0),         # 顶部金脊
            box_part(0, -47, 2, 12, 4, 8, 0, 3),           # 上半锁舌
        )
        return body, lid

    if name == "CommonLootBeam":
        g1 = combine(
            planar_ring(24, 24, 88, z=14, uv_r=92),
            ring_strip(16, 40, 62, z_in=16, z_out=22),
        )
        g2 = combine(
            vertical_cylinder_band(14, 26, 18, 14, 210),
            cross_billboard(64, 195, 14),
        )
        return g1, g2

    # === shop_models ===
    if name == "CommonWeaponShop":
        # 石木台基 + 四柱 + 红金斜坡布篷 + 武器展示架 + 铁砧
        base = combine(
            prism_part(8, 138, 128, 0, 16, 1, 0),          # 八角石台 (col 1, row 0)
            box_part(0, -10, 20, 210, 150, 8, 0, 0),       # 木地板
            box_part(-92, -64, 72, 14, 14, 108, 0, 0),     # 前左木柱
            box_part(92, -64, 72, 14, 14, 108, 0, 0),      # 前右木柱
            box_part(-92, 56, 82, 14, 14, 128, 0, 0),      # 后左木柱
            box_part(92, 56, 82, 14, 14, 128, 0, 0),       # 后右木柱
            # 倾斜红金篷顶
            transform_geo(box_part(0, 0, 0, 232, 164, 10, 2, 0), offset=(0, -4, 134), rot_deg=(12, 0, 0)),
            box_part(0, -82, 118, 224, 6, 16, 2, 0),       # 前檐垂布
            # 柜台与武器架
            box_part(-22, -46, 38, 120, 34, 34, 0, 0),     # 木柜台
            box_part(-22, -46, 56, 128, 40, 5, 3, 2),      # 柜台金边
            box_part(-56, 34, 58, 86, 10, 72, 0, 0),       # 武器展示木背板
            # 右侧铁砧与锻炉盆
            box_part(64, -22, 34, 34, 24, 22, 1, 2),       # 铁砧底座
            box_part(64, -22, 49, 48, 22, 12, 1, 2),       # 铁砧砧面
            prism_part(6, 30, 36, 24, 42, 1, 0, cx=64, cy=26),  # 炭炉石盆
            prism_part(6, 26, 22, 36, 44, 0, 2, cx=64, cy=26),  # 炉内炽炭
        )
        # 挂架大剑小样
        sword_prop = transform_geo(box_part(0, 0, 0, 8, 4, 54, 1, 2), offset=(-66, 28, 60), rot_deg=(0, 12, 0))
        axe_prop = transform_geo(box_part(0, 0, 0, 18, 4, 46, 1, 2), offset=(-40, 28, 58), rot_deg=(0, -14, 0))
        g1 = combine(base, sword_prop, axe_prop)
        # Bone_Forge: 炉火上升火焰 + 柜台小灯笼光晕
        g2 = combine(
            transform_geo(cross_billboard(46, 68, 40), offset=(64, 26, 0)),
            transform_geo(crystal_part(8, 106, 114, 122, 6, local_uv=True), offset=(-78, -64, 0)),
        )
        return g1, g2

    if name == "CommonPotionShop":
        # 八角木台 + 紫金尖顶帐篷 + 红蓝药瓶柜台 + 挂灯
        base = combine(
            prism_part(8, 134, 124, 0, 16, 0, 0),          # 八角木台
            prism_part(8, 112, 108, 16, 24, 1, 0),         # 台缘石沿
            # 四角木柱
            box_part(-76, -64, 68, 12, 12, 92, 0, 0),
            box_part(76, -64, 68, 12, 12, 92, 0, 0),
            box_part(-76, 64, 68, 12, 12, 92, 0, 0),
            box_part(76, 64, 68, 12, 12, 92, 0, 0),
            # 紫金双层尖顶帐篷
            prism_part(8, 136, 56, 108, 146, 3, 0),
            prism_part(8, 60, 4, 146, 188, 3, 0),
            prism_part(6, 10, 3, 186, 204, 3, 2),          # 顶金尖
            # 弧形药水柜台与瓶架
            box_part(0, -48, 38, 132, 34, 34, 0, 0),
            box_part(0, 42, 54, 118, 16, 64, 0, 0),
            # 柜台与架上红蓝药瓶
            prism_part(6, 7, 5, 56, 72, 2, 1, cx=-38, cy=-48),
            prism_part(6, 7, 5, 56, 72, 2, 1, cx=-18, cy=-48),
            prism_part(6, 7, 5, 56, 72, 3, 1, cx=18, cy=-48),
            prism_part(6, 7, 5, 56, 72, 3, 1, cx=38, cy=-48),
        )
        # 吊灯 + 魔药晶体流光
        g2 = combine(
            transform_geo(crystal_part(10, 86, 96, 106, 6, local_uv=True), offset=(-58, -64, 0)),
            transform_geo(crystal_part(10, 86, 96, 106, 6, local_uv=True), offset=(58, -64, 0)),
            transform_geo(crystal_part(12, 56, 68, 82, 6, local_uv=True), offset=(0, -48, 0)),
        )
        return base, g2

    if name == "CommonRelicAltar":
        # 双层八角石台 + 四根符文柱 + 中央底座
        pillars = []
        for ang_deg in (45, 135, 225, 315):
            a = math.radians(ang_deg)
            px, py = 86.0 * math.cos(a), 86.0 * math.sin(a)
            pillars.append(prism_part(6, 16, 13, 24, 104, 0, 1, cx=px, cy=py))
            pillars.append(box_part(px, py, 108, 28, 28, 10, 3, 2))
        g1 = combine(
            prism_part(8, 136, 122, 0, 14, 1, 0),
            prism_part(8, 108, 94, 14, 28, 1, 0),
            prism_part(8, 42, 32, 28, 52, 0, 1),           # 中央圣坛基座
            box_part(0, 0, 54, 48, 48, 8, 3, 2),
            *pillars,
        )
        # 地面金色符文阵 z=15 + 悬浮旋转晶体
        g2 = combine(
            planar_ring(24, 34, 126, z=15.0, uv_r=132.0),
            crystal_part(18, 68, 104, 144, 6, local_uv=True),
            ring_strip(16, 26, 38, z_in=104, z_out=104),
        )
        return g1, g2

    # === vfx_pack ===
    if name == "VfxSlashHorizontal":
        g1 = slash_arc(18, 68, 200, -90, 90, 26, 46, roll_z=24)
        g2 = combine(
            slash_arc(16, 105, 196, -82, 82, 34, 38, roll_z=12),
            slash_arc(12, 48, 145, -75, 75, 28, 36, roll_z=-8),
        )
        return g1, g2

    if name == "VfxSlashCross":
        # 两条交叉倾斜 24° 的凌厉猩红斩弧（中心抬高至 z=108，最低点高于地面不穿模）
        arc_a = transform_geo(slash_arc(16, 62, 198, -75, 75, 0, 0, roll_z=14), offset=(0, 0, 108), rot_deg=(24, 0, 0))
        arc_b = transform_geo(slash_arc(16, 62, 198, -75, 75, 0, 0, roll_z=14), offset=(0, 0, 108), rot_deg=(-24, 0, 0))
        g1 = combine(arc_a, arc_b)
        g2 = combine(
            planar_ring(18, 18, 118, z=20, uv_r=124),
            cross_billboard(92, 92, 18),
        )
        return g1, g2

    if name == "VfxSlashHeavyCleave":
        # 垂直竖劈月牙沿 +X 下劈 + 地面裂光带（最低点 >= 14）
        vert_slash = transform_geo(slash_arc(16, 68, 220, -12, 84, 0, 0, roll_z=0), offset=(35, 0, 62), rot_deg=(90, 0, 0))
        g1 = combine(vert_slash, corridor_strip(-15, 240, 86, z=15, segs=6))
        g2 = combine(
            corridor_strip(10, 228, 46, z=18, segs=5),
            transform_geo(cross_billboard(74, 150, 14), offset=(120, 0, 0)),
        )
        return g1, g2

    if name == "VfxShockwaveRing":
        g1 = planar_ring(28, 86, 250, z=14, uv_r=256)
        g2 = combine(
            planar_ring(20, 32, 165, z=17, uv_r=172),
            ring_strip(20, 128, 238, z_in=15, z_out=32),
        )
        return g1, g2

    if name == "VfxShockwaveCone":
        g1 = combine(
            cone_arc(14, 96, 320, spread_deg=45.0, z=14, lift_out=10),
            cone_arc(12, 42, 195, spread_deg=42.0, z=17, lift_out=6),
        )
        g2 = combine(
            cone_arc(14, 150, 305, spread_deg=44.0, z=19, lift_out=18),
            cone_arc(10, 64, 140, spread_deg=38.0, z=16, lift_out=8),
        )
        return g1, g2

    if name == "VfxTelegraphCircle":
        # g1 (Bone_Root): 静态锁定边界环 R=200; g2 (Bone_Layer): 内圈从 0.15 线性扩张至 1.0
        g1 = planar_ring(28, 168, 200, z=14, uv_r=206)
        g2 = planar_ring(24, 14, 196, z=16, uv_r=204)
        return g1, g2

    if name == "VfxSpellFireBurst":
        g1 = combine(
            vertical_cylinder_band(16, 48, 132, 14, 165),
            cross_billboard(150, 185, 14),
        )
        g2 = combine(
            planar_ring(24, 42, 200, z=15, uv_r=206),
            spike_ring(8, 108, 36, 98, tilt_out=34, z_base=14),
        )
        return g1, g2

    if name == "VfxSpellFrostNova":
        g1 = combine(
            planar_ring(24, 40, 220, z=14, uv_r=228),
            planar_ring(18, 18, 128, z=17, uv_r=136),
        )
        g2 = combine(
            spike_ring(8, 138, 38, 118, tilt_out=40, z_base=14),
            spike_ring(4, 62, 28, 86, tilt_out=16, z_base=15),
        )
        return g1, g2

    if name == "VfxSpellArcaneOrb":
        g1 = combine(
            crystal_part(34, 38, 76, 114, 8, local_uv=True),
            ring_strip(16, 42, 78, z_in=76, z_out=76),
        )
        g2 = combine(
            planar_ring(18, 20, 72, z=76, uv_r=76),
            transform_geo(ring_strip(16, 36, 68, z_in=0, z_out=0), offset=(0, 0, 76), rot_deg=(65, 0, 0)),
        )
        return g1, g2

    if name == "VfxSpellHolyAura":
        g1 = combine(
            planar_ring(24, 32, 180, z=14, uv_r=186),
            planar_ring(18, 72, 142, z=16, uv_r=148),
        )
        g2 = combine(
            vertical_cylinder_band(16, 112, 126, 15, 132),
            ring_strip(16, 78, 154, z_in=28, z_out=36),
        )
        return g1, g2

    raise ValueError(f"未知模型: {name}")


# ---------------------------------------------------------------------------
# 动画、后处理与渲染规则
# ---------------------------------------------------------------------------

ANIM_SPECS = {
    # equip_models
    "CommonRuneSword": {
        "seqs": [("Birth", 0, 8, True), ("Stand", 10, 48, False), ("Death", 50, 58, True)],
        "preview": 26,
        "cam": (0, -240, 120, 56, 0),
        "layer1_solid": True,
        "layer2_add": True,
        "tint": {1: (0.28, 0.78, 1.0)},
        "alpha": [(0, 0.3), (266, 0.95), (1600, 0.95), (1933, 0.0)],
        "tracks": {
            "Bone_Root": {"rot": [(0, 0, 0, 0), (1600, 0, 0, 0)]},
            "Bone_Glow": {"scl": [(0, 0.7), (333, 1.08), (966, 0.94), (1600, 1.08), (1933, 0.1)]},
        },
        "attachments": [("Origin Ref", (0, 0, 0))],
    },
    "CommonWarAxe": {
        "seqs": [("Birth", 0, 8, True), ("Stand", 10, 48, False), ("Death", 50, 58, True)],
        "preview": 26,
        "cam": (0, -250, 110, 52, 0),
        "layer1_solid": True,
        "layer2_add": True,
        "tint": {1: (1.0, 0.34, 0.14)},
        "alpha": [(0, 0.3), (266, 0.95), (1600, 0.95), (1933, 0.0)],
        "tracks": {
            "Bone_Root": {"rot": [(0, 0, 0, 0), (1600, 0, 0, 0)]},
            "Bone_Glow": {"scl": [(0, 0.75), (333, 1.06), (966, 0.96), (1600, 1.06), (1933, 0.1)]},
        },
        "attachments": [("Origin Ref", (0, 0, 0))],
    },
    "CommonArcaneStaff": {
        "seqs": [("Birth", 0, 8, True), ("Stand", 10, 48, False), ("Death", 50, 58, True)],
        "preview": 26,
        "cam": (0, -270, 130, 62, 0),
        "layer1_solid": True,
        "layer2_add": True,
        "tint": {1: (0.45, 0.85, 1.0)},
        "alpha": [(0, 0.3), (266, 1.0), (1600, 1.0), (1933, 0.0)],
        "tracks": {
            "Bone_Root": {"rot": [(0, 0, 0, 0), (1600, 0, 0, 0)]},
            "Bone_Crystal": {"rot": [(0, 0, 0, 0), (1600, 0, 0, 360), (1933, 0, 0, 420)], "scl": [(0, 0.5), (333, 1.05), (1600, 1.05), (1933, 0.1)]},
        },
        "attachments": [("Origin Ref", (0, 0, 0))],
    },
    "CommonKiteShield": {
        "seqs": [("Birth", 0, 8, True), ("Stand", 10, 48, False), ("Death", 50, 58, True)],
        "preview": 26,
        "cam": (190, -170, 85, 0, 0),
        "layer1_solid": True,
        "layer2_add": True,
        "tint": {1: (1.0, 0.82, 0.32)},
        "alpha": [(0, 0.3), (266, 0.90), (1600, 0.90), (1933, 0.0)],
        "tracks": {
            "Bone_Root": {"rot": [(0, 0, 0, 0), (1600, 0, 0, 0)]},
            "Bone_Glow": {"scl": [(0, 0.7), (333, 1.05), (966, 0.95), (1600, 1.05), (1933, 0.1)]},
        },
        "attachments": [("Origin Ref", (0, 0, 0))],
    },
    "CommonLootChest": {
        "seqs": [("Birth", 0, 10, True), ("Stand", 12, 42, False), ("Death", 44, 62, True)],
        "preview": 49,
        "cam": (160, -210, 165, 42, 0),
        "layer1_solid": True,
        "layer2_solid": True,
        "bone2_pivot": (0.0, 23.0, 38.0),
        "tracks": {
            "Bone_Root": {"scl": [(0, 0.35), (200, 1.08), (333, 1.0), (1400, 1.0), (2066, 0.96)]},
            "Bone_Lid": {"rot": [(0, 0, 0, 0), (1466, 0, 0, 0), (1766, 48, 0, 0), (2066, 58, 0, 0)]},
        },
        "attachments": [("Origin Ref", (0, 0, 0)), ("Overhead Ref", (0, 0, 72))],
        "collisions": [("CollisionBox", "CUBE", (0, 0, 28), (42, 30, 28))],
        "emitter": {"name": "ChestGold", "rate": 16, "speed": 95, "lat": 25, "grav": 30, "life": 0.65, "w": 46, "l": 36, "c1": (1.0, 0.96, 0.65), "c2": (1.0, 0.78, 0.20), "c3": (0.7, 0.35, 0.04), "scale": (12, 16, 4), "z": 36},
    },
    "CommonLootBeam": {
        "seqs": [("Birth", 0, 8, True), ("Stand", 10, 46, False), ("Death", 48, 56, True)],
        "preview": 26,
        "cam": (0, -260, 160, 88, 0),
        "layer1_add": True,
        "layer2_add": True,
        "tint": {0: (1.0, 0.80, 0.25), 1: (1.0, 0.90, 0.42)},
        "alpha": [(0, 0.0), (266, 0.95), (1533, 0.95), (1866, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1866, (0.0, -1.6, 0.0)),
        "tracks": {
            "Bone_Root": {"rot": [(0, 0, 0, 0), (1533, 0, 0, 240), (1866, 0, 0, 300)], "scl": [(0, 0.25), (266, 1.05), (1533, 1.0), (1866, 0.1)]},
            "Bone_Layer": {"scl": [(0, 0.3), (266, 1.0), (900, 1.12), (1533, 1.0), (1866, 0.1)]},
        },
        "attachments": [("Origin Ref", (0, 0, 0)), ("Overhead Ref", (0, 0, 180))],
        "emitter": {"name": "LootMotes", "rate": 14, "speed": 120, "lat": 16, "grav": 40, "life": 0.75, "w": 55, "l": 55, "c1": (1.0, 0.95, 0.6), "c2": (1.0, 0.72, 0.18), "c3": (0.6, 0.3, 0.04), "scale": (12, 10, 3), "z": 24},
    },
    # === shop_models ===
    "CommonWeaponShop": {
        "seqs": [("Birth", 0, 10, True), ("Stand", 12, 48, False), ("Death", 50, 60, True)],
        "preview": 26,
        "cam": (220, -340, 240, 68, 0),
        "layer1_solid": True,
        "layer2_add": True,
        "tint": {1: (1.0, 0.56, 0.18)},
        "alpha": [(0, 0.0), (266, 0.95), (1600, 0.95), (2000, 0.0)],
        "tracks": {
            "Bone_Root": {"scl": [(0, 0.2), (333, 1.02), (1600, 1.0), (2000, 0.1)]},
            "Bone_Forge": {"scl": [(0, 0.5), (333, 1.08), (966, 0.90), (1600, 1.08), (2000, 0.1)]},
        },
        "attachments": [("Origin Ref", (0, 0, 0)), ("Chest Ref", (0, -40, 60)), ("Overhead Ref", (0, 0, 175))],
        "collisions": [("CollisionBox", "CUBE", (0, 0, 68), (118, 92, 68))],
        "emitter": {"name": "ForgeSparks", "rate": 14, "speed": 95, "lat": 22, "grav": 35, "life": 0.65, "w": 24, "l": 24, "c1": (1.0, 0.92, 0.50), "c2": (1.0, 0.45, 0.10), "c3": (0.5, 0.08, 0.02), "scale": (10, 8, 2), "z": 46, "xy": (64, 26)},
    },
    "CommonPotionShop": {
        "seqs": [("Birth", 0, 10, True), ("Stand", 12, 48, False), ("Death", 50, 60, True)],
        "preview": 26,
        "cam": (210, -330, 250, 76, 0),
        "layer1_solid": True,
        "layer2_add": True,
        "tint": {1: (0.48, 0.88, 1.0)},
        "alpha": [(0, 0.0), (266, 0.95), (1600, 0.95), (2000, 0.0)],
        "tracks": {
            "Bone_Root": {"scl": [(0, 0.2), (333, 1.02), (1600, 1.0), (2000, 0.1)]},
            "Bone_Lantern": {"trn": [(0, 0, 0, 0), (966, 0, 0, 6), (1600, 0, 0, 0)]},
        },
        "attachments": [("Origin Ref", (0, 0, 0)), ("Chest Ref", (0, -42, 62)), ("Overhead Ref", (0, 0, 210))],
        "collisions": [("CollisionBox", "CUBE", (0, 0, 82), (112, 102, 82))],
        "emitter": {"name": "ArcaneDust", "rate": 12, "speed": 75, "lat": 28, "grav": 18, "life": 0.75, "w": 72, "l": 72, "c1": (0.75, 0.95, 1.0), "c2": (0.45, 0.55, 1.0), "c3": (0.25, 0.10, 0.55), "scale": (10, 8, 2), "z": 66},
    },
    "CommonRelicAltar": {
        "seqs": [("Birth", 0, 10, True), ("Stand", 12, 48, False), ("Death", 50, 60, True)],
        "preview": 26,
        "cam": (200, -320, 240, 72, 0),
        "layer1_solid": True,
        "layer2_add": True,
        "tint": {1: (1.0, 0.82, 0.34)},
        "alpha": [(0, 0.0), (266, 0.95), (1600, 0.95), (2000, 0.0)],
        "tracks": {
            "Bone_Root": {"scl": [(0, 0.2), (333, 1.02), (1600, 1.0), (2000, 0.1)]},
            "Bone_Crystal": {"rot": [(0, 0, 0, 0), (1600, 0, 0, 360), (2000, 0, 0, 450)], "trn": [(0, 0, 0, 0), (966, 0, 0, 12), (1600, 0, 0, 0)]},
        },
        "attachments": [("Origin Ref", (0, 0, 0)), ("Chest Ref", (0, 0, 96)), ("Overhead Ref", (0, 0, 175))],
        "collisions": [("CollisionSphere", "SPHERE", (0, 0, 64), (112, 112, 112))],
        "emitter": {"name": "RelicMotes", "rate": 16, "speed": 90, "lat": 24, "grav": 28, "life": 0.70, "w": 68, "l": 68, "c1": (1.0, 0.96, 0.65), "c2": (1.0, 0.78, 0.25), "c3": (0.5, 0.25, 0.05), "scale": (11, 9, 3), "z": 86},
    },
    # === vfx_pack ===
    "VfxSlashHorizontal": {
        "seqs": [("Birth", 0, 5, True), ("Stand", 6, 14, False), ("Death", 15, 21, True)],
        "preview": 9,
        "cam": (20, -320, 260, 34, 20),
        "layer1_add": True,
        "layer2_add": True,
        "tint": {0: (0.78, 0.94, 1.0), 1: (1.0, 1.0, 1.0)},
        "alpha": [(0, 0.25), (66, 1.0), (433, 0.85), (700, 0.0)],
        "uv_scroll": (0, (-0.15, 0.0, 0.0), 700, (0.95, 0.0, 0.0)),
        "tracks": {
            "Bone_Root": {"rot": [(0, 0, 0, -65), (200, 0, 0, 42), (700, 0, 0, 72)], "scl": [(0, 0.45), (200, 1.12), (700, 0.20)]},
            "Bone_Layer": {"rot": [(0, 0, 0, -45), (200, 0, 0, 36), (700, 0, 0, 82)], "scl": [(0, 0.55), (200, 1.18), (700, 0.12)]},
        },
        "emitter": {"name": "SlashSparks", "rate": 46, "speed": 220, "lat": 35, "grav": -90, "life": 0.40, "w": 90, "l": 140, "c1": (0.92, 0.98, 1.0), "c2": (0.45, 0.82, 1.0), "c3": (0.12, 0.30, 0.65), "scale": (14, 10, 3), "z": 32},
    },
    "VfxSlashCross": {
        "seqs": [("Birth", 0, 5, True), ("Stand", 6, 14, False), ("Death", 15, 22, True)],
        "preview": 9,
        "cam": (20, -340, 280, 90, 20),
        "layer1_add": True,
        "layer2_add": True,
        "tint": {0: (1.0, 0.22, 0.16), 1: (1.0, 0.78, 0.36)},
        "alpha": [(0, 0.25), (66, 1.0), (466, 0.85), (733, 0.0)],
        "uv_scroll": (0, (-0.1, 0.0, 0.0), 733, (0.9, 0.0, 0.0)),
        "tracks": {
            "Bone_Root": {"rot": [(0, 0, 0, -24), (200, 0, 0, 12), (733, 0, 0, 32)], "scl": [(0, 0.40), (200, 1.14), (733, 0.18)]},
            "Bone_Layer": {"scl": [(0, 0.25), (166, 1.25), (733, 0.08)]},
        },
        "emitter": {"name": "CrossSparks", "rate": 52, "speed": 240, "lat": 48, "grav": -120, "life": 0.42, "w": 85, "l": 85, "c1": (1.0, 0.90, 0.55), "c2": (1.0, 0.24, 0.12), "c3": (0.45, 0.04, 0.02), "scale": (16, 12, 3), "z": 42},
    },
    "VfxSlashHeavyCleave": {
        "seqs": [("Birth", 0, 6, True), ("Stand", 7, 16, False), ("Death", 17, 25, True)],
        "preview": 10,
        "cam": (110, -400, 290, 75, 110),
        "layer1_add": True,
        "layer2_add": True,
        "tint": {0: (1.0, 0.62, 0.18), 1: (1.0, 0.88, 0.45)},
        "alpha": [(0, 0.25), (66, 1.0), (533, 0.85), (833, 0.0)],
        "uv_scroll": (0, (0.0, -0.1, 0.0), 833, (0.0, 0.9, 0.0)),
        "tracks": {
            "Bone_Root": {"scl": [(0, 0.38), (233, 1.14), (533, 1.05), (833, 0.18)]},
            "Bone_Layer": {"trn": [(0, -40, 0, 0), (233, 25, 0, 0), (833, 55, 0, 0)], "scl": [(0, 0.30), (233, 1.22), (833, 0.12)]},
        },
        "emitter": {"name": "CleaveSparks", "rate": 54, "speed": 250, "lat": 38, "grav": -180, "life": 0.45, "w": 110, "l": 160, "c1": (1.0, 0.94, 0.58), "c2": (1.0, 0.48, 0.12), "c3": (0.45, 0.06, 0.01), "scale": (18, 12, 3), "z": 24, "xy": (80, 0)},
    },
    "VfxShockwaveRing": {
        "seqs": [("Birth", 0, 6, True), ("Stand", 7, 18, False), ("Death", 19, 27, True)],
        "preview": 12,
        "cam": (0, -400, 320, 18, 0),
        "layer1_add": True,
        "layer2_add": True,
        "tint": {0: (1.0, 0.68, 0.22), 1: (1.0, 0.88, 0.46)},
        "alpha": [(0, 0.25), (66, 1.0), (566, 0.85), (900, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 900, (0.85, 0.0, 0.0)),
        "tracks": {
            "Bone_Root": {"scl": [(0, 0.18), (266, 1.02), (600, 1.08), (900, 1.18)]},
            "Bone_Layer": {"rot": [(0, 0, 0, 0), (900, 0, 0, 90)], "scl": [(0, 0.14), (266, 1.12), (900, 1.25)]},
        },
        "emitter": {"name": "RingSparks", "rate": 48, "speed": 210, "lat": 65, "grav": -220, "life": 0.45, "w": 150, "l": 150, "c1": (1.0, 0.92, 0.55), "c2": (1.0, 0.52, 0.14), "c3": (0.45, 0.10, 0.02), "scale": (16, 12, 3), "z": 22},
    },
    "VfxShockwaveCone": {
        "seqs": [("Birth", 0, 6, True), ("Stand", 7, 17, False), ("Death", 18, 25, True)],
        "preview": 11,
        "cam": (140, -440, 340, 20, 150),
        "layer1_add": True,
        "layer2_add": True,
        "tint": {0: (0.45, 0.90, 1.0), 1: (0.88, 0.98, 1.0)},
        "alpha": [(0, 0.20), (66, 1.0), (533, 0.85), (833, 0.0)],
        "uv_scroll": (0, (0.0, -0.2, 0.0), 833, (0.0, 1.1, 0.0)),
        "tracks": {
            "Bone_Root": {"scl": [(0, 0.25), (266, 1.02), (833, 1.14)]},
            "Bone_Layer": {"trn": [(0, -40, 0, 0), (266, 18, 0, 0), (833, 45, 0, 0)], "scl": [(0, 0.22), (266, 1.08), (833, 1.18)]},
        },
        "emitter": {"name": "ConeSparks", "rate": 42, "speed": 260, "lat": 32, "grav": -80, "life": 0.42, "w": 110, "l": 180, "c1": (0.90, 0.98, 1.0), "c2": (0.40, 0.85, 1.0), "c3": (0.12, 0.35, 0.70), "scale": (15, 11, 3), "z": 24, "xy": (140, 0)},
    },
    "VfxTelegraphCircle": {
        "seqs": [("Birth", 0, 6, True), ("Stand", 7, 45, False), ("Death", 46, 54, True)],
        "preview": 26,
        "cam": (0, -340, 360, 15, 0),
        "layer1_add": True,
        "layer2_add": True,
        "tint": {0: (1.0, 0.16, 0.12), 1: (1.0, 0.42, 0.18)},
        "alpha": [(0, 0.0), (166, 0.95), (1500, 0.95), (1800, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1800, (0.5, 0.0, 0.0)),
        "tracks": {
            "Bone_Root": {"scl": [(0, 0.88), (166, 1.0), (1500, 1.0), (1800, 1.05)]},
            "Bone_Layer": {"scl": [(0, 0.15), (200, 0.20), (1500, 1.0), (1800, 1.02)]},
        },
    },
    "VfxSpellFireBurst": {
        "seqs": [("Birth", 0, 6, True), ("Stand", 7, 20, False), ("Death", 21, 30, True)],
        "preview": 11,
        "cam": (0, -380, 260, 62, 0),
        "layer1_add": True,
        "layer2_add": True,
        "tint": {0: (1.0, 0.45, 0.12), 1: (1.0, 0.82, 0.28)},
        "alpha": [(0, 0.25), (66, 1.0), (666, 0.85), (1000, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1000, (0.0, -1.4, 0.0)),
        "tracks": {
            "Bone_Root": {"scl": [(0, 0.25), (233, 1.15), (666, 1.0), (1000, 0.18)]},
            "Bone_Layer": {"rot": [(0, 0, 0, 0), (1000, 0, 0, 60)], "scl": [(0, 0.20), (233, 1.12), (1000, 1.24)]},
        },
        "emitter": {"name": "FireBurst", "rate": 64, "speed": 260, "lat": 48, "grav": -140, "life": 0.50, "w": 130, "l": 130, "c1": (1.0, 0.95, 0.58), "c2": (1.0, 0.42, 0.08), "c3": (0.45, 0.04, 0.01), "scale": (20, 15, 4), "z": 28},
    },
    "VfxSpellFrostNova": {
        "seqs": [("Birth", 0, 7, True), ("Stand", 8, 24, False), ("Death", 25, 34, True)],
        "preview": 14,
        "cam": (0, -400, 280, 48, 0),
        "layer1_add": True,
        "layer2_add": True,
        "tint": {0: (0.42, 0.84, 1.0), 1: (0.78, 0.96, 1.0)},
        "alpha": [(0, 0.20), (100, 1.0), (800, 0.88), (1133, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1133, (0.0, -0.9, 0.0)),
        "tracks": {
            "Bone_Root": {"scl": [(0, 0.20), (266, 1.08), (800, 1.02), (1133, 0.14)]},
            "Bone_Layer": {"trn": [(0, 0, 0, -45), (233, 0, 0, 14), (800, 0, 0, 0), (1133, 0, 0, -52)], "scl": [(0, 0.35), (233, 1.15), (800, 1.0), (1133, 0.14)]},
        },
        "emitter": {"name": "FrostMist", "rate": 44, "speed": 170, "lat": 55, "grav": -120, "life": 0.52, "w": 150, "l": 150, "c1": (0.92, 0.99, 1.0), "c2": (0.42, 0.84, 1.0), "c3": (0.12, 0.35, 0.72), "scale": (18, 13, 3), "z": 26},
    },
    "VfxSpellArcaneOrb": {
        "seqs": [("Birth", 0, 6, True), ("Stand", 7, 37, False), ("Death", 38, 48, True)],
        "preview": 20,
        "cam": (0, -210, 130, 52, 0),
        "layer1_add": True,
        "layer2_add": True,
        "tint": {0: (0.68, 0.42, 1.0), 1: (0.45, 0.90, 1.0)},
        "alpha": [(0, 0.25), (100, 1.0), (1233, 1.0), (1600, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1600, (1.4, 0.0, 0.0)),
        "tracks": {
            "Bone_Root": {"rot": [(0, 0, 0, 0), (1233, 0, 0, 360), (1600, 0, 0, 480)], "scl": [(0, 0.40), (166, 1.05), (1233, 1.0), (1600, 1.35)]},
            "Bone_Layer": {"rot": [(0, 0, 0, 0), (1233, 0, 0, -480), (1600, 0, 0, -640)], "scl": [(0, 0.45), (166, 1.02), (1233, 1.0), (1600, 0.15)]},
        },
        "emitter": {"name": "OrbTrail", "rate": 28, "speed": 110, "lat": 32, "grav": 0, "life": 0.45, "w": 42, "l": 42, "c1": (0.85, 0.95, 1.0), "c2": (0.58, 0.42, 1.0), "c3": (0.25, 0.10, 0.55), "scale": (14, 10, 2), "z": 52},
    },
    "VfxSpellHolyAura": {
        "seqs": [("Birth", 0, 7, True), ("Stand", 8, 44, False), ("Death", 45, 53, True)],
        "preview": 22,
        "cam": (0, -340, 240, 44, 0),
        "layer1_add": True,
        "layer2_add": True,
        "tint": {0: (1.0, 0.85, 0.34), 1: (1.0, 0.96, 0.68)},
        "alpha": [(0, 0.0), (133, 0.95), (1466, 0.95), (1766, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1766, (0.0, -1.2, 0.0)),
        "tracks": {
            "Bone_Root": {"rot": [(0, 0, 0, 0), (1466, 0, 0, 180), (1766, 0, 0, 240)], "scl": [(0, 0.25), (233, 1.04), (1466, 1.0), (1766, 0.14)]},
            "Bone_Layer": {"rot": [(0, 0, 0, 0), (1466, 0, 0, -240), (1766, 0, 0, -320)], "scl": [(0, 0.30), (233, 1.0), (1466, 1.04), (1766, 0.12)]},
        },
        "emitter": {"name": "HolyMotes", "rate": 22, "speed": 105, "lat": 22, "grav": 35, "life": 0.72, "w": 110, "l": 110, "c1": (1.0, 0.98, 0.78), "c2": (1.0, 0.82, 0.32), "c3": (0.7, 0.45, 0.08), "scale": (12, 10, 3), "z": 24},
    },
}


# ---------------------------------------------------------------------------
# Blender 构建、导出与 MDL 后处理
# ---------------------------------------------------------------------------

def make_material(name: str, game_texture: str, *, is_additive: bool, tint=None, two_sided=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    tex_stem = Path(game_texture.replace("\\", "/")).stem
    png_path = ART_DIR / "textures" / "final" / f"{tex_stem}.png"
    image = nodes.new("ShaderNodeTexImage")
    image.image = bpy.data.images.load(str(png_path), check_existing=True)

    output = nodes.new("ShaderNodeOutputMaterial")
    if is_additive:
        mat.blend_method = "BLEND"
        mat.show_transparent_back = True
        emission = nodes.new("ShaderNodeEmission")
        emission.inputs["Strength"].default_value = 1.30
        transparent = nodes.new("ShaderNodeBsdfTransparent")
        add_shader = nodes.new("ShaderNodeAddShader")
        if tint is not None:
            mix = nodes.new("ShaderNodeMixRGB")
            mix.blend_type = "MULTIPLY"
            mix.inputs["Fac"].default_value = 1.0
            mix.inputs["Color2"].default_value = (tint[0], tint[1], tint[2], 1.0)
            links.new(image.outputs["Color"], mix.inputs["Color1"])
            links.new(mix.outputs["Color"], emission.inputs["Color"])
        else:
            links.new(image.outputs["Color"], emission.inputs["Color"])
        links.new(transparent.outputs[0], add_shader.inputs[0])
        links.new(emission.outputs[0], add_shader.inputs[1])
        links.new(add_shader.outputs[0], output.inputs["Surface"])
    else:
        mat.blend_method = "OPAQUE"
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Roughness"].default_value = 0.55
        if "Specular" in bsdf.inputs:
            bsdf.inputs["Specular"].default_value = 0.35
        links.new(image.outputs["Color"], bsdf.inputs["Base Color"])
        links.new(bsdf.outputs["BSDF"], output.inputs["Surface"])

    layer = mat.mdl_layers.add()
    layer.path = game_texture
    if is_additive:
        layer.filter_mode = "Additive"
        layer.unshaded = True
        layer.two_sided = True
        layer.no_depth_set = True
    else:
        layer.filter_mode = "None"
        layer.unshaded = False
        layer.two_sided = two_sided
        layer.no_depth_set = False
    return mat


def make_mesh(name: str, geo, material, bone):
    verts, faces, face_uvs = geo
    mesh = bpy.data.meshes.new(name + "Mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = bone
    obj.data.materials.append(material)
    uv = mesh.uv_layers.new(name="UVMap")
    for p_idx, poly in enumerate(mesh.polygons):
        p_uvs = face_uvs[p_idx]
        for c_idx, l_idx in enumerate(poly.loop_indices):
            uv.data[l_idx].uv = p_uvs[c_idx]
    return obj


def add_sequence(name: str, frame_start: int, frame_end: int, non_loop: bool):
    bpy.context.scene.timeline_markers.new(name, frame=frame_start)
    bpy.context.scene.timeline_markers.new(name, frame=frame_end)
    seq = bpy.context.scene.war3_mdl_sequences.mdl_sequences.add()
    seq.name = name
    seq.seq_name = name
    seq.non_looping = non_loop
    return seq


def fmt_bone_tracks_mdl(track_spec: dict) -> str:
    lines = []
    if "trn" in track_spec:
        keys = track_spec["trn"]
        lines.append(f"\tTranslation {len(keys)} {{")
        lines.append("\t\tLinear,")
        for ms, x, y, z in keys:
            lines.append(f"\t\t{int(ms)}: {{ {x:g}, {y:g}, {z:g} }},")
        lines.append("\t}")
    if "rot" in track_spec:
        keys = track_spec["rot"]
        lines.append(f"\tRotation {len(keys)} {{")
        lines.append("\t\tLinear,")
        for ms, rx, ry, rz in keys:
            q = Euler((math.radians(rx), math.radians(ry), math.radians(rz)), "XYZ").to_quaternion()
            lines.append(f"\t\t{int(ms)}: {{ {q.x:.6f}, {q.y:.6f}, {q.z:.6f}, {q.w:.6f} }},")
        lines.append("\t}")
    if "scl" in track_spec:
        keys = track_spec["scl"]
        lines.append(f"\tScaling {len(keys)} {{")
        lines.append("\t\tLinear,")
        for ms, s in keys:
            lines.append(f"\t\t{int(ms)}: {{ {s:g}, {s:g}, {s:g} }},")
        lines.append("\t}")
    return "\n".join(lines)


def apply_blender_keys(obj, track_spec: dict, fps: float = 30.0):
    def ms_to_frame(ms):
        return round(ms * fps / 1000.0)

    if "rot" in track_spec:
        obj.rotation_mode = "XYZ"
        for ms, rx, ry, rz in track_spec["rot"]:
            obj.rotation_euler = (math.radians(rx), math.radians(ry), math.radians(rz))
            obj.keyframe_insert(data_path="rotation_euler", frame=ms_to_frame(ms))
    if "scl" in track_spec:
        for ms, s in track_spec["scl"]:
            obj.scale = (s, s, s)
            obj.keyframe_insert(data_path="scale", frame=ms_to_frame(ms))
    if "trn" in track_spec:
        base_loc = Vector(obj.location)
        for ms, dx, dy, dz in track_spec["trn"]:
            obj.location = (base_loc.x + dx, base_loc.y + dy, base_loc.z + dz)
            obj.keyframe_insert(data_path="location", frame=ms_to_frame(ms))


def patch_common_mdl(mdl_path: Path, anim: dict):
    text = mdl_path.read_text(encoding="utf-8")

    # 0) 注入每根骨骼各自独立的 Translation/Rotation/Scaling（彻底规避 export_mdl Action 串台）
    for bone_name, tspec in anim.get("tracks", {}).items():
        m = re.search(rf'(Bone\s+"{re.escape(bone_name)}"\s*\{{)(.*?)(^\}})', text, flags=re.MULTILINE | re.DOTALL)
        if not m:
            raise ValueError(f"{mdl_path.name}: 未找到 {bone_name}")
        header, body = m.group(1), m.group(2)
        meta_lines = []
        for line in body.splitlines():
            st = line.strip()
            if st.startswith(("ObjectId", "Parent", "GeosetId", "GeosetAnimId")):
                meta_lines.append("\t" + st)
        tracks_str = fmt_bone_tracks_mdl(tspec)
        new_body = "\n" + "\n".join(meta_lines) + ("\n" + tracks_str if tracks_str else "") + "\n"
        text = text[:m.start()] + header + new_body + m.group(3) + text[m.end():]

    # 1) UV 流动（仅挂载至 Additive Layer）
    uv_scroll = anim.get("uv_scroll")
    if uv_scroll is not None:
        t0, v0, t1, v1 = uv_scroll
        tex_anim_block = (
            "TextureAnims 1 {\n"
            "\tTVertexAnim {\n"
            "\t\tTranslation 2 {\n"
            "\t\t\tLinear,\n"
            f"\t\t\t{int(t0)}: {{ {v0[0]:g}, {v0[1]:g}, {v0[2]:g} }},\n"
            f"\t\t\t{int(t1)}: {{ {v1[0]:g}, {v1[1]:g}, {v1[2]:g} }},\n"
            "\t\t}\n"
            "\t}\n"
            "}\n"
        )
        text = re.sub(r"(Materials\s+\d+\s*\{)", tex_anim_block + r"\1", text, count=1)

        def _attach_tva(match: re.Match) -> str:
            block = match.group(0)
            if "FilterMode Additive," not in block:
                return block
            return re.sub(r"(static TextureID \d+,)", r"\1\n\t\t\tTVertexAnimId 0,", block, count=1)

        text = re.sub(r"Layer\s*\{[^}]*\}", _attach_tva, text)

    # 2) Additive Layer Alpha 淡入淡出（保留实模 FilterMode None 的 static Alpha 1）
    alpha_keys = anim.get("alpha")
    if alpha_keys:
        lines = [f"\t\t\tAlpha {len(alpha_keys)} {{", "\t\t\t\tLinear,"]
        for ms, val in alpha_keys:
            lines.append(f"\t\t\t\t{int(ms)}: {val:g},")
        lines.append("\t\t\t}")
        alpha_block = "\n".join(lines)

        def _replace_alpha(match: re.Match) -> str:
            block = match.group(0)
            if "FilterMode Additive," not in block:
                return block
            return re.sub(r"[ \t]*static Alpha [^,\n]+,", alpha_block, block, count=1)

        text = re.sub(r"Layer\s*\{[^}]*\}", _replace_alpha, text)

    # 3) GeosetAnim 染色（仅对 tint 字典里指定 GeosetId 的 Additive 材质注入 ConstantColor）
    tint_map = anim.get("tint")
    if tint_map:
        mat_matches = list(re.finditer(r"Material\s*\{", text))
        # 从后往前修改，防止下标偏移；同时找到该 Material 块的闭括号
        # 规则：Geoset i 使用 Material i（make_mesh 按顺序建立）
        # 我们按 Material 出现顺序逐个替换
        idx_counter = {"n": 0}

        def _inject_const(match: re.Match) -> str:
            i = idx_counter["n"]
            idx_counter["n"] += 1
            if i in tint_map:
                return "Material {\n\t\tConstantColor,"
            return match.group(0)

        text = re.sub(r"Material\s*\{", _inject_const, text)

        ga_blocks = []
        ga_map = {}
        for g_idx in sorted(tint_map.keys()):
            r, g, b = tint_map[g_idx]
            ga_map[g_idx] = len(ga_blocks)
            ga_blocks.append(
                "GeosetAnim {\n"
                "\tstatic Alpha 1,\n"
                f"\tstatic Color {{ {b:.4f}, {g:.4f}, {r:.4f} }},\n"
                f"\tGeosetId {g_idx},\n"
                "}\n"
            )
        if ga_blocks:
            text = re.sub(r'(?=Bone\s+"[^"]+"\s*\{)', "".join(ga_blocks), text, count=1)
            geo_counter = {"n": 0}

            def _bind_ga(match: re.Match) -> str:
                gi = geo_counter["n"]
                geo_counter["n"] += 1
                if gi in ga_map:
                    return f"GeosetAnimId {ga_map[gi]},"
                return match.group(0)

            text = re.sub(r"GeosetAnimId None,", _bind_ga, text)

    # 4) ParticleEmitter2（复用已有的 CommonSpark 或追加）
    em = anim.get("emitter")
    if em is not None:
        spark_escaped = TEX_SPARK.replace("\\", "\\\\")
        tex_m = re.search(r"Textures\s+(\d+)\s*\{", text)
        if not tex_m:
            raise ValueError(f"{mdl_path.name}: 找不到 Textures 块")
        # 查找 CommonSpark 是否已在纹理表中
        bitmap_images = re.findall(r'Image\s+"([^"]+)"', text)
        if TEX_SPARK in [b.replace("\\\\", "\\") for b in bitmap_images]:
            spark_id = [b.replace("\\\\", "\\") for b in bitmap_images].index(TEX_SPARK)
        else:
            old_tex_count = int(tex_m.group(1))
            spark_id = old_tex_count
            text = text[:tex_m.start()] + f"Textures {old_tex_count + 1} {{" + text[tex_m.end():]
            text = re.sub(
                r"(\n\}\n(?:TextureAnims|Materials))",
                f'\n\tBitmap {{\n\t\tImage "{spark_escaped}",\n\t\tWrapHeight,\n\t\tWrapWidth,\n\t}}\n\\1',
                text,
                count=1,
            )

        text = re.sub(r"(NumBones\s+\d+,)", r"\1\n\tNumParticleEmitters2 1,", text, count=1)
        pp_m = re.search(r"^PivotPoints\s+(\d+)\s*\{", text, flags=re.MULTILINE)
        if not pp_m:
            raise ValueError(f"{mdl_path.name}: 找不到 PivotPoints 块")
        old_pp = int(pp_m.group(1))
        em_obj_id = old_pp
        c1, c2, c3 = em["c1"], em["c2"], em["c3"]
        sc = em["scale"]
        em_block = (
            f'ParticleEmitter2 "{em["name"]}" {{\n'
            f"\tObjectId {em_obj_id},\n"
            "\tParent 0,\n"
            "\tUnshaded,\n"
            "\tSortPrimsFarZ,\n"
            f'\tstatic EmissionRate {em["rate"]},\n'
            f'\tstatic Speed {em["speed"]},\n'
            "\tstatic Variation 0.30,\n"
            f'\tstatic Latitude {em["lat"]},\n'
            f'\tstatic Gravity {em["grav"]},\n'
            f'\tLifeSpan {em["life"]},\n'
            f'\tstatic Width {em["w"]},\n'
            f'\tstatic Length {em["l"]},\n'
            "\tAdditive,\n"
            "\tRows 1,\n"
            "\tColumns 1,\n"
            "\tHead,\n"
            "\tTailLength 1,\n"
            "\tTime 0.45,\n"
            "\tSegmentColor {\n"
            f"\t\tColor {{ {c1[0]:g}, {c1[1]:g}, {c1[2]:g} }},\n"
            f"\t\tColor {{ {c2[0]:g}, {c2[1]:g}, {c2[2]:g} }},\n"
            f"\t\tColor {{ {c3[0]:g}, {c3[1]:g}, {c3[2]:g} }},\n"
            "\t},\n"
            "\tAlpha { 255, 220, 0 },\n"
            f"\tParticleScaling {{ {sc[0]:g}, {sc[1]:g}, {sc[2]:g} }},\n"
            "\tLifeSpanUVAnim { 0, 0, 1 },\n"
            "\tDecayUVAnim { 0, 0, 1 },\n"
            "\tTailUVAnim { 0, 0, 1 },\n"
            "\tTailDecayUVAnim { 0, 0, 1 },\n"
            f"\tTextureID {spark_id},\n"
            "}\n"
        )
        ex, ey = em.get("xy", (0, 0))
        ez = em.get("z", 24)
        text = text[:pp_m.start()] + em_block + f"PivotPoints {old_pp + 1} {{" + text[pp_m.end():]
        text = re.sub(
            r"(^PivotPoints\s+\d+\s*\{.*?)(^\})",
            rf"\1\t{{ {ex:g}, {ey:g}, {ez:g} }},\n\2",
            text,
            count=1,
            flags=re.MULTILINE | re.DOTALL,
        )

    mdl_path.write_text(text, encoding="utf-8")


def setup_preview_lighting(scene, is_solid: bool, cam_loc):
    world = bpy.data.worlds.new("PreviewWorld")
    world.use_nodes = False
    world.color = (0.07, 0.09, 0.13) if is_solid else (0.0, 0.0, 0.0)
    scene.world = world
    scene.view_settings.view_transform = "Standard"

    if is_solid:
        # 主光 + 冷色补光 + 轮廓光，充分体现金属/布篷体积
        lights = [
            ("KeyLight", (240, -260, 360), 3.2, (1.0, 0.94, 0.85)),
            ("FillLight", (-260, -140, 220), 1.4, (0.62, 0.78, 1.0)),
            ("RimLight", (0, 260, 280), 2.2, (1.0, 0.82, 0.56)),
        ]
        for lname, loc, energy, col in lights:
            ldata = bpy.data.lights.new(lname, type="SUN")
            ldata.energy = energy
            ldata.color = col
            lobj = bpy.data.objects.new(lname, ldata)
            scene.collection.objects.link(lobj)
            lobj.location = loc
            lobj.rotation_euler = (Vector((0, 0, 50)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()


def render_preview(name: str, anim: dict, spec: dict, preview_dir: Path, all_verts):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 384
    scene.render.resolution_y = 384
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False

    cx, cy, cz, tz, tx = anim["cam"]
    setup_preview_lighting(scene, bool(spec["is_solid"]), (cx, cy, cz))

    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam = bpy.data.objects.new("PreviewCamera", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (cx, cy, cz)
    cam.rotation_euler = (Vector((tx, 0, tz)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam_data.type = "ORTHO"
    max_r = max(max(((x - tx) ** 2 + y ** 2) ** 0.5, abs(z - tz) * 0.90) for x, y, z in all_verts)
    cam_data.ortho_scale = max(110.0, max_r * 2.35)
    scene.camera = cam

    scene.frame_set(anim["preview"])
    scene.render.filepath = str(preview_dir / f"{name}.png")
    bpy.ops.render.render(write_still=True)


def main():
    for d in (ART_DIR / "models", ART_DIR / "mdl", ART_DIR / "previews"):
        d.mkdir(parents=True, exist_ok=True)

    for spec in MODEL_SPECS:
        name = str(spec["name"])
        anim = ANIM_SPECS[name]

        bpy.ops.wm.read_factory_settings(use_empty=True)
        addon_utils.enable("export_mdl", default_set=False, persistent=False)

        scene = bpy.context.scene
        scene.name = name
        scene.render.fps = 30
        scene.frame_set(0)

        bones_names = list(spec["bones"])
        bone_root = bpy.data.objects.new(bones_names[0], None)
        scene.collection.objects.link(bone_root)
        bone_sub = bpy.data.objects.new(bones_names[1], None)
        scene.collection.objects.link(bone_sub)
        bone_sub.parent = bone_root
        if "bone2_pivot" in anim:
            bone_sub.location = anim["bone2_pivot"]

        # 材质（前两张显式贴图）
        tex1 = str(spec["textures"][0])
        tex2 = str(spec["textures"][1]) if len(spec["textures"]) > 1 else tex1
        tint_map = anim.get("tint", {})
        mat1 = make_material(
            name + "_A",
            tex1,
            is_additive=bool(anim.get("layer1_add", False)),
            tint=tint_map.get(0),
            two_sided=(spec["pack"] == "shop_models"),
        )
        mat2 = make_material(
            name + "_B",
            tex2,
            is_additive=bool(anim.get("layer2_add", False)),
            tint=tint_map.get(1),
            two_sided=(spec["pack"] == "shop_models"),
        )

        g1, g2 = build_model_geos(name)
        make_mesh(name + "_Main", g1, mat1, bone_root)
        make_mesh(name + "_Sub", g2, mat2, bone_sub)

        # 挂点 Attachment（必须保留在导出视图中）
        for att_name, loc in anim.get("attachments", []):
            att = bpy.data.objects.new(att_name, None)
            scene.collection.objects.link(att)
            att.parent = bone_root
            att.location = loc

        # 碰撞体 CollisionShape
        for col_name, dtype, loc, scl in anim.get("collisions", []):
            col_obj = bpy.data.objects.new(col_name, None)
            col_obj.empty_display_type = dtype
            col_obj.empty_display_size = 1.0
            scene.collection.objects.link(col_obj)
            col_obj.parent = bone_root
            col_obj.location = loc
            col_obj.scale = scl

        bpy.context.window_manager.mdl_sequence_refreshing = True
        for s_name, f0, f1, non_loop in anim["seqs"]:
            add_sequence(s_name, f0, f1, non_loop)
        bpy.context.window_manager.mdl_sequence_refreshing = False

        for bname, bobj in ((bones_names[0], bone_root), (bones_names[1], bone_sub)):
            if bname in anim["tracks"]:
                apply_blender_keys(bobj, anim["tracks"][bname])

        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(ART_DIR / "models" / f"{name}.blend"))
        blend1 = ART_DIR / "models" / f"{name}.blend1"
        if blend1.exists():
            blend1.unlink()

        triangles = sum(
            len(p.vertices) - 2
            for o in scene.objects
            if o.type == "MESH"
            for p in o.data.polygons
        )
        geosets = sum(1 for o in scene.objects if o.type == "MESH")
        assert triangles <= int(spec["max_tris"]), (name, triangles, spec["max_tris"])
        assert geosets <= int(spec["max_geosets"]), (name, geosets, spec["max_geosets"])
        print(f"[COMMON-BLD] {name}: tris={triangles}, geosets={geosets}")

        # 导出前解绑 Action 并归零骨骼变换
        saved = {}
        orig_locs = {}
        for b in (bone_root, bone_sub):
            orig_locs[b] = tuple(b.location)
            saved[b] = b.animation_data.action if b.animation_data else None
            if b.animation_data:
                b.animation_data.action = None
            b.rotation_euler = (0.0, 0.0, 0.0)
            b.scale = (1.0, 1.0, 1.0)
            if b is bone_root:
                b.location = (0.0, 0.0, 0.0)
            else:
                b.location = anim.get("bone2_pivot", (0.0, 0.0, 0.0))
        bpy.context.view_layer.update()

        mdl_path = ART_DIR / "mdl" / f"{name}.mdl"
        bpy.ops.export.mdl_exporter(filepath=str(mdl_path), global_scale=1.0, use_skinweights=False)

        for b, act in saved.items():
            b.location = orig_locs[b]
            if b.animation_data and act is not None:
                b.animation_data.action = act
        bpy.context.view_layer.update()

        patch_common_mdl(mdl_path, anim)
        all_v = g1[0] + [tuple(Vector(v) + Vector(bone_sub.location)) for v in g2[0]]
        render_preview(name, anim, spec, ART_DIR / "previews", all_v)


if __name__ == "__main__":
    main()
