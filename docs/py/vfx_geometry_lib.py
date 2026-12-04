#!/usr/bin/env python3
"""War3 高细节 3D 技能特效几何基元库（纯数学生成，Blender 与纯 Python 管线通用）。"""

from __future__ import annotations

import math
from typing import List, Sequence, Tuple

GeoData = Tuple[
    List[Tuple[float, float, float]],
    List[Tuple[int, ...]],
    List[Tuple[Tuple[float, float], ...]],
]


def combine(*parts: GeoData) -> GeoData:
    verts: List[Tuple[float, float, float]] = []
    faces: List[Tuple[int, ...]] = []
    face_uvs: List[Tuple[Tuple[float, float], ...]] = []
    for pv, pf, pu in parts:
        base = len(verts)
        verts.extend(pv)
        faces.extend(tuple(base + i for i in f) for f in pf)
        face_uvs.extend(pu)
    return verts, faces, face_uvs


def translate_geo(geo: GeoData, dx: float, dy: float, dz: float) -> GeoData:
    vs, fs, uvs = geo
    return ([(x + dx, y + dy, z + dz) for x, y, z in vs], list(fs), list(uvs))


def rotate_z_geo(geo: GeoData, deg: float) -> GeoData:
    vs, fs, uvs = geo
    rad = math.radians(deg)
    ca, sa = math.cos(rad), math.sin(rad)
    return ([(x * ca - y * sa, x * sa + y * ca, z) for x, y, z in vs], list(fs), list(uvs))


def planar_disc(segs: int, r_in: float, r_out: float, z: float = 14.0, uv_r: float = 220.0) -> GeoData:
    """顶视平面 UV 地面法阵/裂坑底盘（不可挂线性 UV 滚动）。"""
    verts, faces, face_uvs = [], [], []
    if r_in <= 0.5:
        verts.append((0.0, 0.0, z))
        for i in range(segs):
            a = i * math.tau / segs
            verts.append((r_out * math.cos(a), r_out * math.sin(a), z))
        for i in range(segs):
            i1 = 1 + i
            i2 = 1 + ((i + 1) % segs)
            faces.append((0, i1, i2))
            p0, p1, p2 = verts[0], verts[i1], verts[i2]
            face_uvs.append(tuple((p[0] / (2.0 * uv_r) + 0.5, 0.5 - p[1] / (2.0 * uv_r)) for p in (p0, p1, p2)))
        return verts, faces, face_uvs

    for i in range(segs):
        a0 = i * math.tau / segs
        a1 = (i + 1) * math.tau / segs
        base = len(verts)
        q = [
            (r_in * math.cos(a0), r_in * math.sin(a0), z),
            (r_out * math.cos(a0), r_out * math.sin(a0), z),
            (r_out * math.cos(a1), r_out * math.sin(a1), z),
            (r_in * math.cos(a1), r_in * math.sin(a1), z),
        ]
        verts.extend(q)
        faces.append((base, base + 1, base + 2, base + 3))
        face_uvs.append(tuple((c[0] / (2.0 * uv_r) + 0.5, 0.5 - c[1] / (2.0 * uv_r)) for c in q))
    return verts, faces, face_uvs


def radial_ring(segs: int, r_in: float, r_out: float, z_in: float = 16.0, z_out: float = 28.0, u_reps: float = 1.0) -> GeoData:
    """环向条带 UV 圆环（u 沿圆周可无缝滚动，v 从内缘 0.04 到外缘 0.96）。"""
    verts, faces, face_uvs = [], [], []
    for i in range(segs):
        a0 = i * math.tau / segs
        a1 = (i + 1) * math.tau / segs
        u0 = (i / segs) * u_reps
        u1 = ((i + 1) / segs) * u_reps
        base = len(verts)
        verts.extend([
            (r_in * math.cos(a0), r_in * math.sin(a0), z_in),
            (r_out * math.cos(a0), r_out * math.sin(a0), z_out),
            (r_out * math.cos(a1), r_out * math.sin(a1), z_out),
            (r_in * math.cos(a1), r_in * math.sin(a1), z_in),
        ])
        faces.append((base, base + 1, base + 2, base + 3))
        face_uvs.append(((u0, 0.04), (u0, 0.96), (u1, 0.96), (u1, 0.04)))
    return verts, faces, face_uvs


def shock_dome(
    segs_u: int,
    segs_v: int,
    radius: float,
    height: float,
    z_base: float = 12.0,
    top_hole_ratio: float = 0.14,
    u_reps: float = 2.0,
) -> GeoData:
    """三维球面冲击波能量罩（爆发瞬间向外撑开，极具立体打击感）。"""
    verts, faces, face_uvs = [], [], []
    for iv in range(segs_v + 1):
        tv = iv / segs_v
        phi = tv * (math.pi * 0.5 * (1.0 - top_hole_ratio))
        r = radius * math.cos(phi)
        z = z_base + height * math.sin(phi)
        for iu in range(segs_u + 1):
            ang = (iu / segs_u) * math.tau
            verts.append((r * math.cos(ang), r * math.sin(ang), z))
    stride = segs_u + 1
    for iv in range(segs_v):
        v0 = 0.05 + 0.90 * (iv / segs_v)
        v1 = 0.05 + 0.90 * ((iv + 1) / segs_v)
        for iu in range(segs_u):
            u0 = (iu / segs_u) * u_reps
            u1 = ((iu + 1) / segs_u) * u_reps
            a = iv * stride + iu
            b = a + 1
            c = a + stride + 1
            d = a + stride
            faces.append((a, b, c, d))
            face_uvs.append(((u0, v0), (u1, v0), (u1, v1), (u0, v1)))
    return verts, faces, face_uvs


def beveled_slash_wave(
    segs: int,
    r_in: float,
    r_out: float,
    ang_start_deg: float,
    ang_end_deg: float,
    z_start: float,
    z_end: float,
    arch_z: float = 24.0,
    ridge_h: float = 18.0,
    edge_drop: float = 8.0,
) -> GeoData:
    """三维带中脊厚度的立体新月斩波（3 条弧线构成双斜面立体刃锋，告别扁纸片）。"""
    verts, faces, face_uvs = [], [], []
    r_mid = r_in + (r_out - r_in) * 0.64
    for i in range(segs + 1):
        t = i / segs
        ang = math.radians(ang_start_deg + (ang_end_deg - ang_start_deg) * t)
        ca, sa = math.cos(ang), math.sin(ang)
        # 刃宽在首尾收尖，中段最宽最锐利
        taper = math.sin(t * math.pi) ** 0.45
        ri = r_out - (r_out - r_in) * (0.25 + 0.75 * taper)
        rm = ri + (r_out - ri) * 0.66
        z_base = z_start + (z_end - z_start) * t + arch_z * math.sin(t * math.pi)
        rh = ridge_h * (0.3 + 0.7 * taper)
        verts.append((ri * ca, ri * sa, z_base))
        verts.append((rm * ca, rm * sa, z_base + rh))
        verts.append((r_out * ca, r_out * sa, z_base + rh * 0.35 - edge_drop))

    for i in range(segs):
        b = i * 3
        u0, u1 = i / segs, (i + 1) / segs
        # 内斜坡（拖尾火焰 -> 高亮刃脊）
        faces.append((b, b + 1, b + 4, b + 3))
        face_uvs.append(((u0, 0.94), (u0, 0.34), (u1, 0.34), (u1, 0.94)))
        # 外斜坡（高亮刃脊 -> 极锐白金锋刃 v=0.04）
        faces.append((b + 1, b + 2, b + 5, b + 4))
        face_uvs.append(((u0, 0.34), (u0, 0.04), (u1, 0.04), (u1, 0.34)))
    return verts, faces, face_uvs


def helical_ribbon(
    segs: int,
    r_bot: float,
    r_top: float,
    z_bot: float,
    z_top: float,
    turns: float = 1.25,
    width: float = 28.0,
    phase_deg: float = 0.0,
    radial_flare: float = 0.0,
) -> GeoData:
    """盘旋升腾的三维螺旋能量丝带（可挂纵向/横向 UV 流动）。"""
    verts, faces, face_uvs = [], [], []
    phase = math.radians(phase_deg)
    for i in range(segs + 1):
        t = i / segs
        ang = phase + t * turns * math.tau
        ca, sa = math.cos(ang), math.sin(ang)
        r = r_bot + (r_top - r_bot) * t + radial_flare * math.sin(t * math.pi)
        z = z_bot + (z_top - z_bot) * t
        taper = 0.35 + 0.65 * math.sin(t * math.pi) ** 0.55
        hw = width * 0.5 * taper
        verts.append(((r - hw * 0.35) * ca, (r - hw * 0.35) * sa, z - hw))
        verts.append(((r + hw * 0.35) * ca, (r + hw * 0.35) * sa, z + hw))

    for i in range(segs):
        b = i * 2
        u0, u1 = i / segs, (i + 1) / segs
        faces.append((b, b + 1, b + 3, b + 2))
        face_uvs.append(((u0, 0.06), (u0, 0.94), (u1, 0.94), (u1, 0.06)))
    return verts, faces, face_uvs


def volcanic_pillar(
    segs_ang: int,
    segs_h: int,
    r_bot: float,
    r_mid: float,
    r_top: float,
    z_bot: float = 10.0,
    z_top: float = 340.0,
    twist_deg: float = 85.0,
    u_reps: float = 2.0,
) -> GeoData:
    """冲天扭转的三维炎柱/熔岩喷流管体（下宽收腰上扬，立体感极强）。"""
    verts, faces, face_uvs = [], [], []
    for ih in range(segs_h + 1):
        th = ih / segs_h
        z = z_bot + (z_top - z_bot) * th
        # 二次贝塞尔轮廓：底部喇叭口 -> 中段收束高能 -> 顶端爆发扩散
        r = (1 - th) ** 2 * r_bot + 2 * (1 - th) * th * r_mid + (th ** 2) * r_top
        tw = math.radians(twist_deg * th)
        for ia in range(segs_ang + 1):
            ang = (ia / segs_ang) * math.tau + tw
            verts.append((r * math.cos(ang), r * math.sin(ang), z))
    stride = segs_ang + 1
    for ih in range(segs_h):
        v0 = ih / segs_h
        v1 = (ih + 1) / segs_h
        for ia in range(segs_ang):
            u0 = (ia / segs_ang) * u_reps
            u1 = ((ia + 1) / segs_ang) * u_reps
            a = ih * stride + ia
            b = a + 1
            c = a + stride + 1
            d = a + stride
            faces.append((a, b, c, d))
            face_uvs.append(((u0, v0), (u1, v0), (u1, v1), (u0, v1)))
    return verts, faces, face_uvs


def fluted_breath_tunnel(
    segs_ang: int,
    segs_len: int,
    x0: float,
    x1: float,
    r0: float,
    r1: float,
    z0: float = 42.0,
    z1: float = 36.0,
    arc_deg: float = 220.0,
    u_reps: float = 2.0,
) -> GeoData:
    """沿 +X 轴向前喷涌的三维拱形龙息火焰隧道（立体拱顶+波动焰纹，彻底告别单薄平面三角）。"""
    verts, faces, face_uvs = [], [], []
    half_arc = math.radians(arc_deg * 0.5)
    for il in range(segs_len + 1):
        tl = il / segs_len
        x = x0 + (x1 - x0) * tl
        # 中前段略鼓胀呈现喷射气浪
        bulge = 1.0 + 0.14 * math.sin(tl * math.pi)
        r = (r0 + (r1 - r0) * (tl ** 0.85)) * bulge
        zc = z0 + (z1 - z0) * tl
        for ia in range(segs_ang + 1):
            ta = ia / segs_ang
            ang = -half_arc + ta * (2.0 * half_arc)
            # 拱顶朝 +Z，左右朝 ±Y
            y = r * math.sin(ang)
            z = max(14.0, zc + r * 0.58 * math.cos(ang))
            verts.append((x, y, z))
    stride = segs_ang + 1
    for il in range(segs_len):
        v0 = il / segs_len
        v1 = (il + 1) / segs_len
        for ia in range(segs_ang):
            u0 = (ia / segs_ang) * u_reps
            u1 = ((ia + 1) / segs_ang) * u_reps
            a = il * stride + ia
            b = a + 1
            c = a + stride + 1
            d = a + stride
            faces.append((a, b, c, d))
            face_uvs.append(((u0, v0), (u1, v0), (u1, v1), (u0, v1)))
    return verts, faces, face_uvs


def mach_ring_x(
    x_pos: float,
    z_center: float,
    r_in: float,
    r_out: float,
    segs: int = 16,
    cone_dx: float = 28.0,
) -> GeoData:
    """垂直于 +X 突刺/吐息方向的音爆冲击锥环（突破音障感）。"""
    verts, faces, face_uvs = [], [], []
    for i in range(segs):
        a0 = i * math.tau / segs
        a1 = (i + 1) * math.tau / segs
        u0, u1 = i / segs, (i + 1) / segs
        base = len(verts)
        verts.extend([
            (x_pos, r_in * math.cos(a0), max(12.0, z_center + r_in * math.sin(a0))),
            (x_pos - cone_dx, r_out * math.cos(a0), max(12.0, z_center + r_out * math.sin(a0))),
            (x_pos - cone_dx, r_out * math.cos(a1), max(12.0, z_center + r_out * math.sin(a1))),
            (x_pos, r_in * math.cos(a1), max(12.0, z_center + r_in * math.sin(a1))),
        ])
        faces.append((base, base + 1, base + 2, base + 3))
        face_uvs.append(((u0, 0.06), (u0, 0.94), (u1, 0.94), (u1, 0.06)))
    return verts, faces, face_uvs


def jagged_magma_fangs(
    count: int,
    dist: float,
    width: float,
    height: float,
    tilt_out: float = 36.0,
    z_base: float = 8.0,
    seed: int = 7,
) -> GeoData:
    """非对称多面雕刻的破土熔岩岩牙/焰棘（高矮错落、带脊棱厚度，拒绝纸片三角刺）。"""
    verts, faces, face_uvs = [], [], []
    for i in range(count):
        # 确定性伪随机扰动，打破机械等分感
        h_var = 0.72 + 0.56 * (((i * 37 + seed * 13) % 11) / 10.0)
        r_var = 0.86 + 0.28 * (((i * 53 + seed * 7) % 9) / 8.0)
        ang = (i + 0.14 * math.sin(i * 2.3 + seed)) * math.tau / count
        ca, sa = math.cos(ang), math.sin(ang)
        tx, ty = -sa, ca
        cx, cy = dist * r_var * ca, dist * r_var * sa
        hh = height * h_var
        hw = width * (0.45 + 0.15 * h_var)
        # 底部 4 点（菱形厚底）+ 中部折脊 2 点 + 锐利外斜尖顶
        tip = (cx + tilt_out * h_var * ca, cy + tilt_out * h_var * sa, z_base + hh)
        mid_out = (cx + (tilt_out * 0.55 + hw * 0.5) * ca, cy + (tilt_out * 0.55 + hw * 0.5) * sa, z_base + hh * 0.52)
        b_l = (cx - tx * hw, cy - ty * hw, z_base)
        b_r = (cx + tx * hw, cy + ty * hw, z_base)
        b_out = (cx + ca * hw * 0.85, cy + sa * hw * 0.85, z_base)
        b_in = (cx - ca * hw * 0.75, cy - sa * hw * 0.75, z_base)
        b = len(verts)
        verts.extend([tip, mid_out, b_l, b_r, b_out, b_in])
        faces.extend([
            (b, b + 2, b + 1),
            (b, b + 1, b + 3),
            (b + 1, b + 2, b + 4),
            (b + 1, b + 4, b + 3),
            (b, b + 3, b + 5),
            (b, b + 5, b + 2),
        ])
        uv_top = ((0.50, 0.04), (0.12, 0.52), (0.88, 0.52))
        uv_low = ((0.50, 0.48), (0.12, 0.96), (0.88, 0.96))
        face_uvs.extend([uv_top, uv_top, uv_low, uv_low, uv_top, uv_top])
    return verts, faces, face_uvs


def corridor_strip(
    x0: float,
    x1: float,
    half_w0: float,
    half_w1: float,
    z0: float = 15.0,
    z1: float = 15.0,
    segs: int = 8,
    arch_h: float = 0.0,
) -> GeoData:
    """沿 +X 轴延展的地面/空中带状特效（u 沿宽度 0..1，v 沿长度 0..1）。"""
    verts, faces, face_uvs = [], [], []
    for i in range(segs + 1):
        t = i / segs
        x = x0 + (x1 - x0) * t
        w = half_w0 + (half_w1 - half_w0) * t
        z = z0 + (z1 - z0) * t + arch_h * math.sin(t * math.pi)
        verts.append((x, -w, z))
        verts.append((x, w, z))
    for i in range(segs):
        b = i * 2
        v0, v1 = i / segs, (i + 1) / segs
        faces.append((b, b + 1, b + 3, b + 2))
        face_uvs.append(((0.02, v0), (0.98, v0), (0.98, v1), (0.02, v1)))
    return verts, faces, face_uvs


def vertical_ribbon_x(
    x0: float,
    x1: float,
    y_off: float,
    z_bot: float,
    z_top0: float,
    z_top1: float,
    segs: int = 8,
    wave_y: float = 0.0,
) -> GeoData:
    """沿 +X 方向竖立的立体火幕/能量刃鳍。"""
    verts, faces, face_uvs = [], [], []
    for i in range(segs + 1):
        t = i / segs
        x = x0 + (x1 - x0) * t
        y = y_off + wave_y * math.sin(t * math.pi * 2.0)
        zt = z_top0 + (z_top1 - z_top0) * t
        verts.append((x, y, z_bot))
        verts.append((x, y, zt))
    for i in range(segs):
        b = i * 2
        v0, v1 = i / segs, (i + 1) / segs
        faces.append((b, b + 1, b + 3, b + 2))
        face_uvs.append(((0.06, v0), (0.94, v0), (0.94, v1), (0.06, v1)))
    return verts, faces, face_uvs


def spearhead_3d(x_base: float, x_tip: float, r_base: float, z_center: float = 48.0, facets: int = 6) -> GeoData:
    """三维棱面龙枪能量矛头（沿 +X 刺出）。"""
    verts, faces, face_uvs = [], [], []
    tip_i = 0
    verts.append((x_tip, 0.0, z_center))
    mid_x = x_base + (x_tip - x_base) * 0.30
    for i in range(facets):
        ang = i * math.tau / facets
        verts.append((mid_x, r_base * math.cos(ang), z_center + r_base * math.sin(ang)))
    tail_i = len(verts)
    verts.append((x_base, 0.0, z_center))
    for i in range(facets):
        i1 = 1 + i
        i2 = 1 + ((i + 1) % facets)
        u0, u1 = i / facets, (i + 1) / facets
        faces.append((tip_i, i1, i2))
        face_uvs.append(((0.5, 0.04), (u0, 0.55), (u1, 0.55)))
        faces.append((tail_i, i2, i1))
        face_uvs.append(((0.5, 0.96), (u1, 0.55), (u0, 0.55)))
    return verts, faces, face_uvs


def meteor_comet_3d(r_core: float = 46.0, tail_h: float = 280.0, segs: int = 12) -> GeoData:
    """天降炽焰陨星核 + 长拖尾彗星焰锥（以原点为撞击底端）。"""
    # 1) 陨石多面火球核
    verts, faces, face_uvs = [], [], []
    rings = 5
    for ir in range(rings + 1):
        phi = -math.pi * 0.5 + (ir / rings) * math.pi
        rr = r_core * math.cos(phi)
        zz = r_core + r_core * math.sin(phi)
        for ia in range(segs + 1):
            ang = (ia / segs) * math.tau
            verts.append((rr * math.cos(ang), rr * math.sin(ang), zz))
    stride = segs + 1
    for ir in range(rings):
        v0, v1 = ir / rings, (ir + 1) / rings
        for ia in range(segs):
            u0, u1 = ia / segs, (ia + 1) / segs
            a = ir * stride + ia
            faces.append((a, a + 1, a + stride + 1, a + stride))
            face_uvs.append(((u0, v0), (u1, v0), (u1, v1), (u0, v1)))
    core_geo = (verts, faces, face_uvs)
    # 2) 后曳彗尾火焰锥（略微倾斜增加天降动势）
    tail_geo = volcanic_pillar(segs, 5, r_core * 1.15, r_core * 0.72, r_core * 0.10, z_bot=r_core * 0.5, z_top=tail_h, twist_deg=110.0, u_reps=2.0)
    return combine(core_geo, tail_geo)


def dragon_wings_3d(span: float = 225.0, height: float = 175.0, z_base: float = 42.0) -> GeoData:
    """左右展开的炽焰巨龙双翼能量剪影（变身/觉醒视觉名场面）。"""
    parts = []
    for side in (-1.0, 1.0):
        segs = 10
        verts, faces, face_uvs = [], [], []
        for i in range(segs + 1):
            t = i / segs
            y = side * (26.0 + (span - 26.0) * (t ** 0.88))
            x_front = 35.0 * math.sin(t * math.pi) - 42.0 * (t ** 1.4)
            x_back = x_front - (65.0 + 45.0 * math.sin(t * math.pi * 0.85)) * (1.0 - 0.55 * t)
            # 翼骨上扬再外展
            z_top = z_base + height * (math.sin(t * math.pi * 0.72) ** 0.75)
            z_bot = z_base + height * 0.25 * math.sin(t * math.pi * 0.8) - 18.0 * t
            verts.append((x_front, y, z_top))
            verts.append((x_back, y * 0.94, max(16.0, z_bot)))
        for i in range(segs):
            b = i * 2
            u0, u1 = i / segs, (i + 1) / segs
            faces.append((b, b + 1, b + 3, b + 2))
            face_uvs.append(((u0, 0.04), (u0, 0.94), (u1, 0.94), (u1, 0.04)))
        parts.append((verts, faces, face_uvs))
    return combine(*parts)


def starburst_cross(radius: float = 110.0, z_center: float = 52.0) -> GeoData:
    """三向正交三维星芒闪光片（击中/爆发瞬间高亮中心闪光）。"""
    r = radius
    verts = [
        (-r, 0, z_center - r * 0.55), (r, 0, z_center - r * 0.55), (r, 0, z_center + r * 0.55), (-r, 0, z_center + r * 0.55),
        (0, -r, z_center - r * 0.55), (0, r, z_center - r * 0.55), (0, r, z_center + r * 0.55), (0, -r, z_center + r * 0.55),
        (-r * 0.85, -r * 0.85, z_center), (r * 0.85, -r * 0.85, z_center), (r * 0.85, r * 0.85, z_center), (-r * 0.85, r * 0.85, z_center),
    ]
    faces = [(0, 1, 2, 3), (4, 5, 6, 7), (8, 9, 10, 11)]
    uv_q = ((0.02, 0.02), (0.98, 0.02), (0.98, 0.98), (0.02, 0.98))
    return verts, faces, [uv_q, uv_q, uv_q]
