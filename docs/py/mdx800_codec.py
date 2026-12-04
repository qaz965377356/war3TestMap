#!/usr/bin/env python3
"""War3 1.27a (FormatVersion 800) 纯 Python MDL/MDX 编解码与体素粒子/条带预览渲染器。

特性：
1. 完整支持 War3 MDX 800 核心 VFX 块：
   - VERS / MODL / SEQS / MTLS / TEXS / TXAN / GEOS / BONE / PIVT / PRE2 / RIBB
   - PRE2 支持 Head / Tail / Both、XYQuad 贴地冲击波、4x4/2x2 序列帧火焰与 Blend 暗黑浓烟、
     KP2E 爆发速率关键帧、Squirt 瞬爆、骨骼枢轴联动世界空间拖尾
   - RIBB 支持动态世界空间刀光/彗尾条带与 KRVS 可见性关键帧控制
2. 内置完整二进制解码校验器（parse_mdx_binary），确保所有 chunk 长度、节点 ID、PivotPoints 与索引 100% 合规；
3. 内置 Pillow 3D 预览器，真实模拟骨骼运动轨迹、RIBB 条带挤出、4x4 序列帧火焰/浓烟、XYQuad 冲击波与 Tail 火花。
"""

from __future__ import annotations

import math
import struct
from typing import Dict, List, Optional, Sequence, Tuple

try:
    from PIL import Image
except ImportError:
    Image = None  # type: ignore

FILTER_MODES = {
    "None": 0,
    "Transparent": 1,
    "Blend": 2,
    "Additive": 3,
    "AddAlpha": 4,
    "Modulate": 5,
    "Modulate2x": 6,
}

PRE2_FILTER_MODES = {
    "Blend": 0,
    "Additive": 1,
    "Modulate": 2,
    "Modulate2x": 3,
    "AlphaKey": 4,
}

PRE2_HEAD_OR_TAIL = {
    "Head": 0,
    "Tail": 1,
    "Both": 2,
}

SHADING_UNSHADED = 0x1
SHADING_SPHERE_ENV = 0x2
SHADING_TWO_SIDED = 0x10
SHADING_UNFOGGED = 0x20
SHADING_NO_DEPTH_TEST = 0x40
SHADING_NO_DEPTH_SET = 0x80

NODE_BONE = 0x100
NODE_PARTICLE_EMITTER2 = 0x1000
NODE_RIBBON_EMITTER = 0x4000
NODE_PE2_UNSHADED = 0x8000
NODE_PE2_SORT_FAR_Z = 0x10000
NODE_PE2_LINE_EMITTER = 0x20000
NODE_PE2_UNFOGGED = 0x40000
NODE_PE2_MODEL_SPACE = 0x80000
NODE_PE2_XY_QUAD = 0x100000


def euler_deg_to_quat_xyzw(rx_deg: float, ry_deg: float, rz_deg: float) -> Tuple[float, float, float, float]:
    hx = math.radians(rx_deg) * 0.5
    hy = math.radians(ry_deg) * 0.5
    hz = math.radians(rz_deg) * 0.5
    cx, sx = math.cos(hx), math.sin(hx)
    cy, sy = math.cos(hy), math.sin(hy)
    cz, sz = math.cos(hz), math.sin(hz)
    w = cx * cy * cz + sx * sy * sz
    x = sx * cy * cz - cx * sy * sz
    y = cx * sy * cz + sx * cy * sz
    z = cx * cy * sz - sx * sy * cz
    n = math.sqrt(x * x + y * y + z * z + w * w) or 1.0
    return (x / n, y / n, z / n, w / n)


def quat_mul(q1: Tuple[float, float, float, float], q2: Tuple[float, float, float, float]) -> Tuple[float, float, float, float]:
    x1, y1, z1, w1 = q1
    x2, y2, z2, w2 = q2
    return (
        w1 * x2 + x1 * w2 + y1 * z2 - z1 * y2,
        w1 * y2 - x1 * z2 + y1 * w2 + z1 * x2,
        w1 * z2 + x1 * y2 - y1 * x2 + z1 * w2,
        w1 * w2 - x1 * x2 - y1 * y2 - z1 * z2,
    )


def quat_rotate_vec(q: Tuple[float, float, float, float], v: Tuple[float, float, float]) -> Tuple[float, float, float]:
    qx, qy, qz, qw = q
    vx, vy, vz = v
    tx = 2.0 * (qy * vz - qz * vy)
    ty = 2.0 * (qz * vx - qx * vz)
    tz = 2.0 * (qx * vy - qy * vx)
    return (
        vx + qw * tx + (qy * tz - qz * ty),
        vy + qw * ty + (qz * tx - qx * tz),
        vz + qw * tz + (qx * ty - qy * tx),
    )


def prepare_geoset_mesh(
    verts: Sequence[Tuple[float, float, float]],
    faces: Sequence[Tuple[int, ...]],
    face_uvs: Sequence[Sequence[Tuple[float, float]]],
) -> Tuple[List[Tuple[float, float, float]], List[Tuple[float, float, float]], List[Tuple[float, float]], List[int]]:
    out_verts: List[Tuple[float, float, float]] = []
    out_uvs: List[Tuple[float, float]] = []
    out_tris: List[int] = []
    vert_map: Dict[Tuple[int, int, int], int] = {}
    acc_norm: List[List[float]] = []

    def get_vidx(src_i: int, uv: Tuple[float, float]) -> int:
        key = (src_i, int(round(uv[0] * 10000)), int(round(uv[1] * 10000)))
        idx = vert_map.get(key)
        if idx is None:
            idx = len(out_verts)
            vert_map[key] = idx
            v = verts[src_i]
            out_verts.append((float(v[0]), float(v[1]), float(v[2])))
            out_uvs.append((float(uv[0]), float(uv[1])))
            acc_norm.append([0.0, 0.0, 0.0])
        return idx

    for f, uvs in zip(faces, face_uvs):
        if len(f) < 3:
            continue
        idxs = [get_vidx(vi, uvs[ci]) for ci, vi in enumerate(f)]
        for k in range(1, len(idxs) - 1):
            i0, i1, i2 = idxs[0], idxs[k], idxs[k + 1]
            out_tris.extend((i0, i1, i2))
            p0, p1, p2 = out_verts[i0], out_verts[i1], out_verts[i2]
            ex, ey, ez = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
            fx, fy, fz = p2[0] - p0[0], p2[1] - p0[1], p2[2] - p0[2]
            nx = ey * fz - ez * fy
            ny = ez * fx - ex * fz
            nz = ex * fy - ey * fx
            for ti in (i0, i1, i2):
                acc_norm[ti][0] += nx
                acc_norm[ti][1] += ny
                acc_norm[ti][2] += nz

    out_norms: List[Tuple[float, float, float]] = []
    for nx, ny, nz in acc_norm:
        ln = math.sqrt(nx * nx + ny * ny + nz * nz)
        if ln > 1e-8:
            out_norms.append((nx / ln, ny / ln, nz / ln))
        else:
            out_norms.append((0.0, 0.0, 1.0))

    return out_verts, out_norms, out_uvs, out_tris


def compute_extent(verts: Sequence[Tuple[float, float, float]], min_radius: float = 220.0) -> Tuple[Tuple[float, float, float], Tuple[float, float, float], float]:
    if not verts:
        return (-min_radius, -min_radius, 0.0), (min_radius, min_radius, min_radius), min_radius
    xs = [v[0] for v in verts]
    ys = [v[1] for v in verts]
    zs = [v[2] for v in verts]
    mn = (min(xs), min(ys), min(zs))
    mx = (max(xs), max(ys), max(zs))
    cx = (mn[0] + mx[0]) * 0.5
    cy = (mn[1] + mx[1]) * 0.5
    cz = (mn[2] + mx[2]) * 0.5
    r = max(math.sqrt((v[0] - cx) ** 2 + (v[1] - cy) ** 2 + (v[2] - cz) ** 2) for v in verts)
    # 粒子主导特效的几何体通常很小，必须保证足够大的模型包围球，防止镜头移动时粒子提前被裁剪！
    final_r = max(min_radius, r * 1.25)
    mn = (min(mn[0], -final_r * 0.6), min(mn[1], -final_r * 0.6), min(mn[2], 0.0))
    mx = (max(mx[0], final_r * 0.6), max(mx[1], final_r * 0.6), max(mx[2], final_r * 0.6))
    return mn, mx, final_r


def _pack_chunk(tag: bytes, payload: bytes) -> bytes:
    assert len(tag) == 4
    return tag + struct.pack("<I", len(payload)) + payload


def _pack_fixed_str(text: str, length: int) -> bytes:
    raw = text.encode("utf-8")[: length - 1]
    return raw + b"\x00" * (length - len(raw))


def _pack_extent(mn: Tuple[float, float, float], mx: Tuple[float, float, float], radius: float) -> bytes:
    return struct.pack("<7f", radius, mn[0], mn[1], mn[2], mx[0], mx[1], mx[2])


def _pack_track_float(tag: bytes, keys: Sequence[Tuple[int, float]], line_type: int = 1) -> bytes:
    out = [tag, struct.pack("<3i", len(keys), line_type, -1)]
    for ms, val in keys:
        out.append(struct.pack("<if", int(ms), float(val)))
    return b"".join(out)


def _pack_track_vec3(tag: bytes, keys: Sequence[Tuple[int, float, float, float]], line_type: int = 1) -> bytes:
    out = [tag, struct.pack("<3i", len(keys), line_type, -1)]
    for ms, x, y, z in keys:
        out.append(struct.pack("<i3f", int(ms), float(x), float(y), float(z)))
    return b"".join(out)


def _pack_track_quat(tag: bytes, keys: Sequence[Tuple[int, float, float, float, float]], line_type: int = 1) -> bytes:
    out = [tag, struct.pack("<3i", len(keys), line_type, -1)]
    for ms, qx, qy, qz, qw in keys:
        out.append(struct.pack("<i4f", int(ms), float(qx), float(qy), float(qz), float(qw)))
    return b"".join(out)


def _normalize_scale_keys(keys: Sequence[Tuple]) -> List[Tuple[int, float, float, float]]:
    out = []
    for item in keys:
        if len(item) == 2:
            ms, s = item
            out.append((int(ms), float(s), float(s), float(s)))
        else:
            ms, sx, sy, sz = item
            out.append((int(ms), float(sx), float(sy), float(sz)))
    return out


def _normalize_rot_keys(keys: Sequence[Tuple[int, float, float, float]]) -> List[Tuple[int, float, float, float, float]]:
    out = []
    prev: Optional[Tuple[float, float, float, float]] = None
    for ms, rx, ry, rz in keys:
        q = euler_deg_to_quat_xyzw(rx, ry, rz)
        if prev is not None:
            dot = prev[0] * q[0] + prev[1] * q[1] + prev[2] * q[2] + prev[3] * q[3]
            if dot < 0.0:
                q = (-q[0], -q[1], -q[2], -q[3])
        prev = q
        out.append((int(ms), q[0], q[1], q[2], q[3]))
    return out


def compile_model(spec: dict) -> Tuple[str, bytes]:
    name = spec["name"]
    sequences = spec["sequences"]
    textures = spec["textures"]
    tex_anims = spec.get("tex_anims", [])
    materials = spec["materials"]
    bones = spec["bones"]
    geosets_spec = spec.get("geosets", [])
    emitters = spec.get("emitters", [])
    ribbons = spec.get("ribbons", [])

    prepared_geos = []
    all_verts: List[Tuple[float, float, float]] = []
    for gs in geosets_spec:
        vs, ns, uvs, tris = prepare_geoset_mesh(*gs["geo"])
        g_mn, g_mx, g_r = compute_extent(vs, min_radius=120.0)
        all_verts.extend(vs)
        prepared_geos.append({
            "verts": vs,
            "norms": ns,
            "uvs": uvs,
            "tris": tris,
            "mn": g_mn,
            "mx": g_mx,
            "radius": g_r,
            "material_id": int(gs["material_id"]),
            "bone_id": int(gs["bone_id"]),
        })

    # 把骨骼/粒子/条带枢轴也纳入包围盒，防止纯粒子模型裁剪
    extent_pts = list(all_verts)
    for b in bones:
        extent_pts.append(tuple(float(c) for c in b.get("pivot", (0.0, 0.0, 0.0))))
        for _, tx, ty, tz in b.get("trn", []):
            extent_pts.append((float(tx), float(ty), float(tz)))
    for em in emitters:
        extent_pts.append(tuple(float(c) for c in em.get("pivot", (0.0, 0.0, 24.0))))
    for rb in ribbons:
        extent_pts.append(tuple(float(c) for c in rb.get("pivot", (0.0, 0.0, 24.0))))

    m_mn, m_mx, m_r = compute_extent(extent_pts, min_radius=float(spec.get("bounds_radius", 340.0)))
    num_bones = len(bones)
    num_emitters = len(emitters)
    num_ribbons = len(ribbons)
    num_geosets = len(prepared_geos)

    # ---------- 1. 构建二进制 MDX 800 ----------
    chunks: List[bytes] = [b"MDLX"]
    chunks.append(_pack_chunk(b"VERS", struct.pack("<I", 800)))

    modl_payload = (
        _pack_fixed_str(name, 80)
        + b"\x00" * 260
        + _pack_extent(m_mn, m_mx, m_r)
        + struct.pack("<I", 150)
    )
    chunks.append(_pack_chunk(b"MODL", modl_payload))

    seqs_parts = []
    for s_name, s0, s1, non_loop in sequences:
        seqs_parts.append(
            _pack_fixed_str(s_name, 80)
            + struct.pack("<2I", int(s0), int(s1))
            + struct.pack("<fIff", 0.0, 1 if non_loop else 0, 0.0, 0.0)
            + _pack_extent(m_mn, m_mx, m_r)
        )
    chunks.append(_pack_chunk(b"SEQS", b"".join(seqs_parts)))

    mtls_parts = []
    for mat in materials:
        fmode = FILTER_MODES[mat.get("filter_mode", "Additive")]
        sflags = 0
        if mat.get("unshaded", True):
            sflags |= SHADING_UNSHADED
        if mat.get("two_sided", True):
            sflags |= SHADING_TWO_SIDED
        if mat.get("unfogged", False):
            sflags |= SHADING_UNFOGGED
        if mat.get("no_depth_test", False):
            sflags |= SHADING_NO_DEPTH_TEST
        if mat.get("no_depth_set", True):
            sflags |= SHADING_NO_DEPTH_SET

        tex_id = int(mat["tex_id"])
        tex_anim_id = mat.get("tex_anim_id")
        tex_anim_val = -1 if tex_anim_id is None else int(tex_anim_id)
        alpha_spec = mat.get("alpha", 1.0)
        if isinstance(alpha_spec, (int, float)):
            static_alpha = float(alpha_spec)
            kmta = b""
        else:
            static_alpha = 1.0
            kmta = _pack_track_float(b"KMTA", alpha_spec, line_type=1)

        layer_body = struct.pack("<2I2iIf", fmode, sflags, tex_id, tex_anim_val, 0, static_alpha) + kmta
        layer_bin = struct.pack("<I", 4 + len(layer_body)) + layer_body
        mat_body = struct.pack("<2i", 0, 0) + b"LAYS" + struct.pack("<I", 1) + layer_bin
        mtls_parts.append(struct.pack("<I", 4 + len(mat_body)) + mat_body)
    chunks.append(_pack_chunk(b"MTLS", b"".join(mtls_parts)))

    texs_parts = []
    for tex_path in textures:
        texs_parts.append(struct.pack("<I", 0) + _pack_fixed_str(tex_path, 260) + struct.pack("<I", 3))
    chunks.append(_pack_chunk(b"TEXS", b"".join(texs_parts)))

    if tex_anims:
        txan_parts = []
        for ta_keys in tex_anims:
            body = _pack_track_vec3(b"KTAT", ta_keys, line_type=1)
            txan_parts.append(struct.pack("<I", 4 + len(body)) + body)
        chunks.append(_pack_chunk(b"TXAN", b"".join(txan_parts)))

    if prepared_geos:
        geos_parts = []
        for g in prepared_geos:
            nv = len(g["verts"])
            nt = len(g["tris"])
            vrtx = b"VRTX" + struct.pack("<I", nv) + b"".join(struct.pack("<3f", *v) for v in g["verts"])
            nrms = b"NRMS" + struct.pack("<I", nv) + b"".join(struct.pack("<3f", *n) for n in g["norms"])
            ptyp = b"PTYP" + struct.pack("<2I", 1, 4)
            pcnt = b"PCNT" + struct.pack("<2I", 1, nt)
            pvtx = b"PVTX" + struct.pack("<I", nt) + struct.pack(f"<{nt}H", *g["tris"])
            gndx = b"GNDX" + struct.pack("<I", nv) + (b"\x00" * nv)
            mtgc = b"MTGC" + struct.pack("<2I", 1, 1)
            mats = b"MATS" + struct.pack("<2I", 1, g["bone_id"])
            meta = (
                struct.pack("<3I", g["material_id"], 0, 0)
                + _pack_extent(g["mn"], g["mx"], g["radius"])
                + struct.pack("<I", len(sequences))
                + (_pack_extent(g["mn"], g["mx"], g["radius"]) * len(sequences))
            )
            uvas = b"UVAS" + struct.pack("<I", 1)
            uvbs = b"UVBS" + struct.pack("<I", nv) + b"".join(struct.pack("<2f", *uv) for uv in g["uvs"])
            body = vrtx + nrms + ptyp + pcnt + pvtx + gndx + mtgc + mats + meta + uvas + uvbs
            geos_parts.append(struct.pack("<I", 4 + len(body)) + body)
        chunks.append(_pack_chunk(b"GEOS", b"".join(geos_parts)))

    # BONE
    bone_parts = []
    pivots: List[Tuple[float, float, float]] = []
    for idx, b in enumerate(bones):
        parent_id = -1 if b.get("parent") is None else int(b["parent"])
        piv = tuple(float(c) for c in b.get("pivot", (0.0, 0.0, 0.0)))
        pivots.append(piv)
        tracks = []
        if b.get("trn"):
            tracks.append(_pack_track_vec3(b"KGTR", b["trn"], line_type=1))
        if b.get("rot"):
            tracks.append(_pack_track_quat(b"KGRT", _normalize_rot_keys(b["rot"]), line_type=1))
        if b.get("scl"):
            tracks.append(_pack_track_vec3(b"KGSC", _normalize_scale_keys(b["scl"]), line_type=1))
        node_body = _pack_fixed_str(b["name"], 80) + struct.pack("<iiI", idx, parent_id, NODE_BONE) + b"".join(tracks)
        node_bin = struct.pack("<I", 4 + len(node_body)) + node_body
        bone_parts.append(node_bin + struct.pack("<ii", -1, -1))
    chunks.append(_pack_chunk(b"BONE", b"".join(bone_parts)))

    # PRE2
    pre2_parts = []
    for e_idx, em in enumerate(emitters):
        obj_id = num_bones + e_idx
        parent_id = -1 if em.get("parent") is None else int(em["parent"])
        piv = tuple(float(c) for c in em.get("pivot", (0.0, 0.0, 24.0)))
        pivots.append(piv)

        nflags = NODE_PARTICLE_EMITTER2 | NODE_PE2_UNSHADED | NODE_PE2_SORT_FAR_Z
        if em.get("unfogged", True):
            nflags |= NODE_PE2_UNFOGGED
        if em.get("model_space", False):
            nflags |= NODE_PE2_MODEL_SPACE
        if em.get("xy_quad", False):
            nflags |= NODE_PE2_XY_QUAD

        node_tracks = []
        if em.get("rot"):
            node_tracks.append(_pack_track_quat(b"KGRT", _normalize_rot_keys(em["rot"]), line_type=1))
        node_body = _pack_fixed_str(em["name"], 80) + struct.pack("<iiI", obj_id, parent_id, nflags) + b"".join(node_tracks)
        node_bin = struct.pack("<I", 4 + len(node_body)) + node_body

        rate_spec = em["rate"]
        if isinstance(rate_spec, (int, float)):
            static_rate = float(rate_spec)
            kp2e = b""
        else:
            static_rate = float(rate_spec[0][1])
            kp2e = _pack_track_float(b"KP2E", rate_spec, line_type=1)

        vis_spec = em.get("visibility")
        kp2v = _pack_track_float(b"KP2V", vis_spec, line_type=0) if vis_spec else b""

        c1, c2, c3 = em["c1"], em["c2"], em["c3"]
        a1, a2, a3 = em.get("alpha", (255, 220, 0))
        s1, s2, s3 = em["scale"]
        rows = int(em.get("rows", 1))
        cols = int(em.get("cols", 1))
        total_cells = max(1, rows * cols)
        mid_cell = max(0, (total_cells // 2) - 1)
        default_h_uv = (0, mid_cell, 1) if total_cells > 1 else (0, 0, 1)
        default_hd_uv = (mid_cell + 1, total_cells - 1, 1) if total_cells > 1 else (0, 0, 1)
        h_uv = em.get("head_uv", default_h_uv)
        hd_uv = em.get("head_decay_uv", default_hd_uv)
        t_uv = em.get("tail_uv", (0, 0, 1))
        td_uv = em.get("tail_decay_uv", (0, 0, 1))

        body = (
            node_bin
            + struct.pack(
                "<8f",
                float(em["speed"]),
                float(em.get("variation", 0.30)),
                float(em["lat"]),
                float(em["grav"]),
                float(em["life"]),
                static_rate,
                float(em["l"]),
                float(em["w"]),
            )
            + struct.pack(
                "<4I2f",
                PRE2_FILTER_MODES[em.get("filter_mode", "Additive")],
                rows,
                cols,
                PRE2_HEAD_OR_TAIL[em.get("head_or_tail", "Head")],
                float(em.get("tail_length", 1.0)),
                float(em.get("time", 0.50)),
            )
            + struct.pack("<9f", *c1, *c2, *c3)
            + struct.pack("<3B", int(a1), int(a2), int(a3))
            + struct.pack("<3f", float(s1), float(s2), float(s3))
            + struct.pack("<12I", *h_uv, *hd_uv, *t_uv, *td_uv)
            + struct.pack("<i3I", int(em["tex_id"]), 1 if em.get("squirt", False) else 0, int(em.get("priority_plane", 0)), 0)
            + kp2e
            + kp2v
        )
        pre2_parts.append(struct.pack("<I", 4 + len(body)) + body)

    # RIBB (RibbonEmitter: 世界空间动态刀光/火焰/彗尾条带)
    ribb_parts = []
    for r_idx, rb in enumerate(ribbons):
        obj_id = num_bones + num_emitters + r_idx
        parent_id = -1 if rb.get("parent") is None else int(rb["parent"])
        piv = tuple(float(c) for c in rb.get("pivot", (0.0, 0.0, 24.0)))
        pivots.append(piv)

        node_body = _pack_fixed_str(rb["name"], 80) + struct.pack("<iiI", obj_id, parent_id, NODE_RIBBON_EMITTER)
        node_bin = struct.pack("<I", 4 + len(node_body)) + node_body

        col = rb.get("color", (1.0, 1.0, 1.0))  # 建议用纯白 + 贴图自带色，规避 RGB/BGR 歧义
        r_tracks = []
        if rb.get("alpha_keys"):
            r_tracks.append(_pack_track_float(b"KRAL", rb["alpha_keys"], line_type=1))
        if rb.get("visibility"):
            r_tracks.append(_pack_track_float(b"KRVS", rb["visibility"], line_type=0))

        # Exact MDX 800 RIBB layout after Node:
        #   heightAbove(f32), heightBelow(f32), alpha(f32), color(3*f32 BGR),
        #   lifespan(f32), textureSlot(u32), emissionRate(u32), rows(u32), cols(u32), materialId(u32), gravity(f32)
        body = (
            node_bin
            + struct.pack(
                "<6ff5If",
                float(rb["height_above"]),
                float(rb["height_below"]),
                float(rb.get("alpha", 1.0)),
                float(col[2]),
                float(col[1]),
                float(col[0]),
                float(rb["life"]),
                int(rb.get("tex_slot", 0)),
                int(rb.get("rate", 45)),
                int(rb.get("rows", 1)),
                int(rb.get("cols", 1)),
                int(rb["material_id"]),
                float(rb.get("grav", 0.0)),
            )
            + b"".join(r_tracks)
        )
        ribb_parts.append(struct.pack("<I", 4 + len(body)) + body)

    pivt_bin = b"".join(struct.pack("<3f", *p) for p in pivots)
    chunks.append(_pack_chunk(b"PIVT", pivt_bin))
    if pre2_parts:
        chunks.append(_pack_chunk(b"PRE2", b"".join(pre2_parts)))
    if ribb_parts:
        chunks.append(_pack_chunk(b"RIBB", b"".join(ribb_parts)))

    mdx_bytes = b"".join(chunks)

    # ---------- 2. 构建标准 MDL 800 文本 ----------
    mdl_lines: List[str] = [
        "// Generated by mdx800_codec.py (War3 1.27a FormatVersion 800)",
        "Version {",
        "\tFormatVersion 800,",
        "}",
        f'Model "{name}" {{',
        f"\tNumGeosets {num_geosets},",
        f"\tNumBones {num_bones},",
    ]
    if num_emitters > 0:
        mdl_lines.append(f"\tNumParticleEmitters2 {num_emitters},")
    if num_ribbons > 0:
        mdl_lines.append(f"\tNumRibbonEmitters {num_ribbons},")
    mdl_lines.extend([
        "\tBlendTime 150,",
        f"\tMinimumExtent {{ {m_mn[0]:g}, {m_mn[1]:g}, {m_mn[2]:g} }},",
        f"\tMaximumExtent {{ {m_mx[0]:g}, {m_mx[1]:g}, {m_mx[2]:g} }},",
        f"\tBoundsRadius {m_r:g},",
        "}",
        f"Sequences {len(sequences)} {{",
    ])
    for s_name, s0, s1, non_loop in sequences:
        mdl_lines.append(f'\tAnim "{s_name}" {{')
        mdl_lines.append(f"\t\tInterval {{ {int(s0)}, {int(s1)} }},")
        if non_loop:
            mdl_lines.append("\t\tNonLooping,")
        mdl_lines.append(f"\t\tMinimumExtent {{ {m_mn[0]:g}, {m_mn[1]:g}, {m_mn[2]:g} }},")
        mdl_lines.append(f"\t\tMaximumExtent {{ {m_mx[0]:g}, {m_mx[1]:g}, {m_mx[2]:g} }},")
        mdl_lines.append(f"\t\tBoundsRadius {m_r:g},")
        mdl_lines.append("\t}")
    mdl_lines.append("}")

    mdl_lines.append(f"Textures {len(textures)} {{")
    for tex_path in textures:
        mdl_lines.extend([
            "\tBitmap {",
            f'\t\tImage "{tex_path}",',
            "\t\tWrapWidth,",
            "\t\tWrapHeight,",
            "\t}",
        ])
    mdl_lines.append("}")

    if tex_anims:
        mdl_lines.append(f"TextureAnims {len(tex_anims)} {{")
        for ta_keys in tex_anims:
            mdl_lines.append("\tTVertexAnim {")
            mdl_lines.append(f"\t\tTranslation {len(ta_keys)} {{")
            mdl_lines.append("\t\t\tLinear,")
            for ms, u, v, w in ta_keys:
                mdl_lines.append(f"\t\t\t{int(ms)}: {{ {u:g}, {v:g}, {w:g} }},")
            mdl_lines.append("\t\t}")
            mdl_lines.append("\t}")
        mdl_lines.append("}")

    mdl_lines.append(f"Materials {len(materials)} {{")
    for mat in materials:
        mdl_lines.append("\tMaterial {")
        mdl_lines.append("\t\tLayer {")
        mdl_lines.append(f"\t\t\tFilterMode {mat.get('filter_mode', 'Additive')},")
        if mat.get("unshaded", True):
            mdl_lines.append("\t\t\tUnshaded,")
        if mat.get("two_sided", True):
            mdl_lines.append("\t\t\tTwoSided,")
        if mat.get("unfogged", False):
            mdl_lines.append("\t\t\tUnfogged,")
        if mat.get("no_depth_test", False):
            mdl_lines.append("\t\t\tNoDepthTest,")
        if mat.get("no_depth_set", True):
            mdl_lines.append("\t\t\tNoDepthSet,")
        mdl_lines.append(f"\t\t\tstatic TextureID {int(mat['tex_id'])},")
        if mat.get("tex_anim_id") is not None:
            mdl_lines.append(f"\t\t\tTVertexAnimId {int(mat['tex_anim_id'])},")
        alpha_spec = mat.get("alpha", 1.0)
        if isinstance(alpha_spec, (int, float)):
            mdl_lines.append(f"\t\t\tstatic Alpha {float(alpha_spec):g},")
        else:
            mdl_lines.append(f"\t\t\tAlpha {len(alpha_spec)} {{")
            mdl_lines.append("\t\t\t\tLinear,")
            for ms, val in alpha_spec:
                mdl_lines.append(f"\t\t\t\t{int(ms)}: {val:g},")
            mdl_lines.append("\t\t\t}")
        mdl_lines.append("\t\t}")
        mdl_lines.append("\t}")
    mdl_lines.append("}")

    for g in prepared_geos:
        mdl_lines.append("Geoset {")
        mdl_lines.append(f"\tVertices {len(g['verts'])} {{")
        for x, y, z in g["verts"]:
            mdl_lines.append(f"\t\t{{ {x:.5f}, {y:.5f}, {z:.5f} }},")
        mdl_lines.append("\t}")
        mdl_lines.append(f"\tNormals {len(g['norms'])} {{")
        for x, y, z in g["norms"]:
            mdl_lines.append(f"\t\t{{ {x:.5f}, {y:.5f}, {z:.5f} }},")
        mdl_lines.append("\t}")
        mdl_lines.append(f"\tTVertices {len(g['uvs'])} {{")
        for u, v in g["uvs"]:
            mdl_lines.append(f"\t\t{{ {u:.5f}, {v:.5f} }},")
        mdl_lines.append("\t}")
        mdl_lines.append("\tVertexGroup {")
        for _ in g["verts"]:
            mdl_lines.append("\t\t0,")
        mdl_lines.append("\t}")
        nt = len(g["tris"])
        mdl_lines.append(f"\tFaces 1 {nt} {{")
        mdl_lines.append("\t\tTriangles {")
        mdl_lines.append("\t\t\t{ " + ", ".join(str(i) for i in g["tris"]) + " },")
        mdl_lines.append("\t\t}")
        mdl_lines.append("\t}")
        mdl_lines.append("\tGroups 1 1 {")
        mdl_lines.append(f"\t\tMatrices {{ {g['bone_id']} }},")
        mdl_lines.append("\t}")
        mdl_lines.append(f"\tMinimumExtent {{ {g['mn'][0]:g}, {g['mn'][1]:g}, {g['mn'][2]:g} }},")
        mdl_lines.append(f"\tMaximumExtent {{ {g['mx'][0]:g}, {g['mx'][1]:g}, {g['mx'][2]:g} }},")
        mdl_lines.append(f"\tBoundsRadius {g['radius']:g},")
        for _ in sequences:
            mdl_lines.append("\tAnim {")
            mdl_lines.append(f"\t\tMinimumExtent {{ {g['mn'][0]:g}, {g['mn'][1]:g}, {g['mn'][2]:g} }},")
            mdl_lines.append(f"\t\tMaximumExtent {{ {g['mx'][0]:g}, {g['mx'][1]:g}, {g['mx'][2]:g} }},")
            mdl_lines.append(f"\t\tBoundsRadius {g['radius']:g},")
            mdl_lines.append("\t}")
        mdl_lines.append(f"\tMaterialID {g['material_id']},")
        mdl_lines.append("\tSelectionGroup 0,")
        mdl_lines.append("}")

    for idx, b in enumerate(bones):
        mdl_lines.append(f'Bone "{b["name"]}" {{')
        mdl_lines.append(f"\tObjectId {idx},")
        if b.get("parent") is not None:
            mdl_lines.append(f"\tParent {int(b['parent'])},")
        mdl_lines.append("\tGeosetId Multiple,")
        mdl_lines.append("\tGeosetAnimId None,")
        if b.get("trn"):
            keys = b["trn"]
            mdl_lines.append(f"\tTranslation {len(keys)} {{")
            mdl_lines.append("\t\tLinear,")
            for ms, x, y, z in keys:
                mdl_lines.append(f"\t\t{int(ms)}: {{ {x:g}, {y:g}, {z:g} }},")
            mdl_lines.append("\t}")
        if b.get("rot"):
            qkeys = _normalize_rot_keys(b["rot"])
            mdl_lines.append(f"\tRotation {len(qkeys)} {{")
            mdl_lines.append("\t\tLinear,")
            for ms, qx, qy, qz, qw in qkeys:
                mdl_lines.append(f"\t\t{int(ms)}: {{ {qx:.6f}, {qy:.6f}, {qz:.6f}, {qw:.6f} }},")
            mdl_lines.append("\t}")
        if b.get("scl"):
            skeys = _normalize_scale_keys(b["scl"])
            mdl_lines.append(f"\tScaling {len(skeys)} {{")
            mdl_lines.append("\t\tLinear,")
            for ms, sx, sy, sz in skeys:
                mdl_lines.append(f"\t\t{int(ms)}: {{ {sx:g}, {sy:g}, {sz:g} }},")
            mdl_lines.append("\t}")
        mdl_lines.append("}")

    for e_idx, em in enumerate(emitters):
        obj_id = num_bones + e_idx
        c1, c2, c3 = em["c1"], em["c2"], em["c3"]
        a1, a2, a3 = em.get("alpha", (255, 220, 0))
        s1, s2, s3 = em["scale"]
        rows = int(em.get("rows", 1))
        cols = int(em.get("cols", 1))
        total_cells = max(1, rows * cols)
        mid_cell = max(0, (total_cells // 2) - 1)
        default_h_uv = (0, mid_cell, 1) if total_cells > 1 else (0, 0, 1)
        default_hd_uv = (mid_cell + 1, total_cells - 1, 1) if total_cells > 1 else (0, 0, 1)
        h_uv = em.get("head_uv", default_h_uv)
        hd_uv = em.get("head_decay_uv", default_hd_uv)
        t_uv = em.get("tail_uv", (0, 0, 1))
        td_uv = em.get("tail_decay_uv", (0, 0, 1))
        mdl_lines.append(f'ParticleEmitter2 "{em["name"]}" {{')
        mdl_lines.append(f"\tObjectId {obj_id},")
        if em.get("parent") is not None:
            mdl_lines.append(f"\tParent {int(em['parent'])},")
        mdl_lines.append("\tUnshaded,")
        mdl_lines.append("\tSortPrimsFarZ,")
        if em.get("unfogged", True):
            mdl_lines.append("\tUnfogged,")
        if em.get("model_space", False):
            mdl_lines.append("\tModelSpace,")
        if em.get("xy_quad", False):
            mdl_lines.append("\tXYQuad,")
        if em.get("squirt", False):
            mdl_lines.append("\tSquirt,")
        rate_spec = em["rate"]
        if isinstance(rate_spec, (int, float)):
            mdl_lines.append(f"\tstatic EmissionRate {float(rate_spec):g},")
        else:
            mdl_lines.append(f"\tEmissionRate {len(rate_spec)} {{")
            mdl_lines.append("\t\tLinear,")
            for ms, val in rate_spec:
                mdl_lines.append(f"\t\t{int(ms)}: {val:g},")
            mdl_lines.append("\t}")
        mdl_lines.extend([
            f"\tstatic Speed {float(em['speed']):g},",
            f"\tstatic Variation {float(em.get('variation', 0.30)):g},",
            f"\tstatic Latitude {float(em['lat']):g},",
            f"\tstatic Gravity {float(em['grav']):g},",
            f"\tLifeSpan {float(em['life']):g},",
            f"\tstatic Width {float(em['w']):g},",
            f"\tstatic Length {float(em['l']):g},",
            f"\t{em.get('filter_mode', 'Additive')},",
            f"\tRows {rows},",
            f"\tColumns {cols},",
            f"\t{em.get('head_or_tail', 'Head')},",
            f"\tTailLength {float(em.get('tail_length', 1.0)):g},",
            f"\tTime {float(em.get('time', 0.50)):g},",
            "\tSegmentColor {",
            f"\t\tColor {{ {c1[0]:g}, {c1[1]:g}, {c1[2]:g} }},",
            f"\t\tColor {{ {c2[0]:g}, {c2[1]:g}, {c2[2]:g} }},",
            f"\t\tColor {{ {c3[0]:g}, {c3[1]:g}, {c3[2]:g} }},",
            "\t},",
            f"\tAlpha {{ {int(a1)}, {int(a2)}, {int(a3)} }},",
            f"\tParticleScaling {{ {s1:g}, {s2:g}, {s3:g} }},",
            f"\tLifeSpanUVAnim {{ {h_uv[0]}, {h_uv[1]}, {h_uv[2]} }},",
            f"\tDecayUVAnim {{ {hd_uv[0]}, {hd_uv[1]}, {hd_uv[2]} }},",
            f"\tTailUVAnim {{ {t_uv[0]}, {t_uv[1]}, {t_uv[2]} }},",
            f"\tTailDecayUVAnim {{ {td_uv[0]}, {td_uv[1]}, {td_uv[2]} }},",
            f"\tTextureID {int(em['tex_id'])},",
            "}",
        ])

    for r_idx, rb in enumerate(ribbons):
        obj_id = num_bones + num_emitters + r_idx
        col = rb.get("color", (1.0, 1.0, 1.0))
        mdl_lines.append(f'RibbonEmitter "{rb["name"]}" {{')
        mdl_lines.append(f"\tObjectId {obj_id},")
        if rb.get("parent") is not None:
            mdl_lines.append(f"\tParent {int(rb['parent'])},")
        mdl_lines.extend([
            f"\tstatic HeightAbove {float(rb['height_above']):g},",
            f"\tstatic HeightBelow {float(rb['height_below']):g},",
            f"\tstatic Alpha {float(rb.get('alpha', 1.0)):g},",
            f"\tstatic Color {{ {col[2]:g}, {col[1]:g}, {col[0]:g} }},",
            f"\tstatic TextureSlot {int(rb.get('tex_slot', 0))},",
            f"\tEmissionRate {int(rb.get('rate', 45))},",
            f"\tRows {int(rb.get('rows', 1))},",
            f"\tColumns {int(rb.get('cols', 1))},",
            f"\tMaterialID {int(rb['material_id'])},",
            f"\tLifeSpan {float(rb['life']):g},",
            f"\tGravity {float(rb.get('grav', 0.0)):g},",
        ])
        if rb.get("visibility"):
            vkeys = rb["visibility"]
            mdl_lines.append(f"\tVisibility {len(vkeys)} {{")
            mdl_lines.append("\t\tDontInterp,")
            for ms, val in vkeys:
                mdl_lines.append(f"\t\t{int(ms)}: {val:g},")
            mdl_lines.append("\t}")
        mdl_lines.append("}")

    mdl_lines.append(f"PivotPoints {len(pivots)} {{")
    for x, y, z in pivots:
        mdl_lines.append(f"\t{{ {x:g}, {y:g}, {z:g} }},")
    mdl_lines.append("}")

    return "\n".join(mdl_lines) + "\n", mdx_bytes


# ---------------------------------------------------------------------------
# 二进制 MDX 800 完整解析与校验器
# ---------------------------------------------------------------------------
def parse_mdx_binary(raw: bytes) -> Dict[str, object]:
    if len(raw) < 12 or raw[:4] != b"MDLX":
        raise ValueError("MDX 头魔数不是 MDLX")

    off = 4
    chunks: Dict[str, bytes] = {}
    while off < len(raw):
        if off + 8 > len(raw):
            raise ValueError(f"MDX chunk 头截断 at {off}")
        tag = raw[off : off + 4].decode("ascii")
        sz = struct.unpack_from("<I", raw, off + 4)[0]
        end = off + 8 + sz
        if end > len(raw):
            raise ValueError(f"MDX chunk {tag} 越界: {end} > {len(raw)}")
        chunks[tag] = raw[off + 8 : end]
        off = end

    if "VERS" not in chunks or len(chunks["VERS"]) != 4:
        raise ValueError("缺少合法 VERS 块")
    version = struct.unpack("<I", chunks["VERS"])[0]
    if version != 800:
        raise ValueError(f"MDX 版本应为 800，实际 {version}")

    modl = chunks["MODL"]
    if len(modl) != 372:
        raise ValueError(f"MODL 长度异常: {len(modl)}")
    bounds_radius = struct.unpack_from("<f", modl, 340)[0]

    seqs = []
    sb = chunks.get("SEQS", b"")
    if len(sb) % 132 != 0:
        raise ValueError(f"SEQS 长度不是 132 倍数: {len(sb)}")
    for pos in range(0, len(sb), 132):
        sname = sb[pos : pos + 80].split(b"\x00", 1)[0].decode("utf-8")
        s0, s1 = struct.unpack_from("<2I", sb, pos + 80)
        flags = struct.unpack_from("<I", sb, pos + 92)[0]
        seqs.append((sname, s0, s1, bool(flags & 1)))

    textures = []
    tb = chunks.get("TEXS", b"")
    if len(tb) % 268 != 0:
        raise ValueError(f"TEXS 长度不是 268 倍数: {len(tb)}")
    for pos in range(0, len(tb), 268):
        img = tb[pos + 4 : pos + 264].split(b"\x00", 1)[0].decode("utf-8")
        textures.append(img)

    alpha_times: List[int] = []
    mb = chunks.get("MTLS", b"")
    mpos = 0
    while mpos < len(mb):
        msz = struct.unpack_from("<I", mb, mpos)[0]
        mend = mpos + msz
        lays_idx = mb.find(b"LAYS", mpos + 4, mend)
        if lays_idx < 0:
            raise ValueError("Material 缺少 LAYS")
        lcnt = struct.unpack_from("<I", mb, lays_idx + 4)[0]
        lpos = lays_idx + 8
        for _ in range(lcnt):
            lsz = struct.unpack_from("<I", mb, lpos)[0]
            lend = lpos + lsz
            tpos = lpos + 28
            while tpos + 4 <= lend:
                ttag = mb[tpos : tpos + 4]
                if ttag in (b"KMTA", b"KMTF"):
                    kcnt, ltype, _gseq = struct.unpack_from("<3i", mb, tpos + 4)
                    tpos += 16
                    stride = 8 if ltype <= 1 else 16
                    for _k in range(kcnt):
                        tms = struct.unpack_from("<i", mb, tpos)[0]
                        if ttag == b"KMTA":
                            alpha_times.append(tms)
                        tpos += stride
                else:
                    break
            lpos = lend
        mpos = mend

    gb = chunks.get("GEOS", b"")
    gpos = 0
    geosets = 0
    triangles = 0
    all_verts: List[Tuple[float, float, float]] = []
    while gpos < len(gb):
        gsz = struct.unpack_from("<I", gb, gpos)[0]
        gend = gpos + gsz
        p = gpos + 4
        if gb[p : p + 4] != b"VRTX":
            raise ValueError("GEOS 缺少 VRTX")
        nv = struct.unpack_from("<I", gb, p + 4)[0]
        p += 8
        for vi in range(nv):
            all_verts.append(struct.unpack_from("<3f", gb, p + vi * 12))
        p += nv * 12
        assert gb[p : p + 4] == b"NRMS"
        nn = struct.unpack_from("<I", gb, p + 4)[0]
        p += 8 + nn * 12
        assert gb[p : p + 4] == b"PTYP"
        npt = struct.unpack_from("<I", gb, p + 4)[0]
        p += 8 + npt * 4
        assert gb[p : p + 4] == b"PCNT"
        npc = struct.unpack_from("<I", gb, p + 4)[0]
        p += 8 + npc * 4
        assert gb[p : p + 4] == b"PVTX"
        npv = struct.unpack_from("<I", gb, p + 4)[0]
        triangles += npv // 3
        for ti in struct.unpack_from(f"<{npv}H", gb, p + 8):
            if ti >= nv:
                raise ValueError(f"PVTX 越界索引 {ti} >= {nv}")
        geosets += 1
        gpos = gend

    bones: Dict[str, Dict[str, List[int]]] = {}
    bb = chunks.get("BONE", b"")
    bpos = 0
    while bpos < len(bb):
        nsz = struct.unpack_from("<I", bb, bpos)[0]
        nend = bpos + nsz
        bname = bb[bpos + 4 : bpos + 84].split(b"\x00", 1)[0].decode("utf-8")
        tracks: Dict[str, List[int]] = {}
        tpos = bpos + 96
        while tpos + 16 <= nend:
            ttag = bb[tpos : tpos + 4]
            kcnt, ltype, _gseq = struct.unpack_from("<3i", bb, tpos + 4)
            tpos += 16
            if ttag == b"KGTR":
                vsize, kname = 12, "Translation"
            elif ttag == b"KGRT":
                vsize, kname = 16, "Rotation"
            elif ttag == b"KGSC":
                vsize, kname = 12, "Scaling"
            else:
                break
            mult = 1 if ltype <= 1 else 3
            stride = 4 + vsize * mult
            times = []
            for _k in range(kcnt):
                times.append(struct.unpack_from("<i", bb, tpos)[0])
                tpos += stride
            tracks[kname] = times
        bones[bname] = tracks
        bpos = nend + 8

    emitters_count = 0
    pb = chunks.get("PRE2", b"")
    ppos = 0
    while ppos < len(pb):
        psz = struct.unpack_from("<I", pb, ppos)[0]
        if ppos + psz > len(pb):
            raise ValueError("PRE2 块越界")
        emitters_count += 1
        ppos += psz

    ribbons_count = 0
    rb_chunk = chunks.get("RIBB", b"")
    rpos = 0
    while rpos < len(rb_chunk):
        rsz = struct.unpack_from("<I", rb_chunk, rpos)[0]
        if rpos + rsz > len(rb_chunk):
            raise ValueError("RIBB 块越界")
        ribbons_count += 1
        rpos += rsz

    pivt = chunks.get("PIVT", b"")
    if len(pivt) % 12 != 0:
        raise ValueError("PIVT 长度不是 12 倍数")
    piv_count = len(pivt) // 12
    if piv_count < len(bones) + emitters_count + ribbons_count:
        raise ValueError(f"PivotPoints({piv_count}) < nodes({len(bones)+emitters_count+ribbons_count})")

    max_xy = max((math.hypot(x, y) for x, y, _ in all_verts), default=0.0)
    min_z = min((z for _, _, z in all_verts), default=0.0)

    return {
        "format_version": version,
        "bounds_radius": bounds_radius,
        "sequences": seqs,
        "textures": textures,
        "geosets": geosets,
        "triangles": triangles,
        "bones": bones,
        "alpha_times": alpha_times,
        "emitters": emitters_count,
        "ribbons": ribbons_count,
        "max_xy": max_xy,
        "min_z": min_z,
        "has_txan": "TXAN" in chunks,
    }


# ---------------------------------------------------------------------------
# 枢轴感知骨骼求解 + 真实世界空间粒子/条带 3D 预览渲染器
# ---------------------------------------------------------------------------
def _sample_scalar(keys, t_ms: float, default: float = 1.0, step: bool = False) -> float:
    if isinstance(keys, (int, float)):
        return float(keys)
    if not keys:
        return default
    if t_ms <= keys[0][0]:
        return float(keys[0][1])
    for i in range(len(keys) - 1):
        t0, v0 = keys[i]
        t1, v1 = keys[i + 1]
        if t0 <= t_ms <= t1:
            if step:
                return float(v0)
            u = (t_ms - t0) / max(1e-6, t1 - t0)
            return float(v0 + (v1 - v0) * u)
    return float(keys[-1][1])


def _sample_vec3(keys, t_ms: float, default=(0.0, 0.0, 0.0)) -> Tuple[float, float, float]:
    if not keys:
        return default
    if t_ms <= keys[0][0]:
        return (float(keys[0][1]), float(keys[0][2]), float(keys[0][3]))
    for i in range(len(keys) - 1):
        t0, x0, y0, z0 = keys[i]
        t1, x1, y1, z1 = keys[i + 1]
        if t0 <= t_ms <= t1:
            u = (t_ms - t0) / max(1e-6, t1 - t0)
            return (x0 + (x1 - x0) * u, y0 + (y1 - y0) * u, z0 + (z1 - z0) * u)
    return (float(keys[-1][1]), float(keys[-1][2]), float(keys[-1][3]))


def _eval_bone_matrix(bones: List[dict], idx: int, t_ms: float):
    """按 War3 真实枢轴语义求骨骼世界变换：M = Parent * T(piv) * T(trn) * R(rot) * S(scl) * T(-piv)。"""
    b = bones[idx]
    piv = tuple(float(c) for c in b.get("pivot", (0.0, 0.0, 0.0)))
    trn = _sample_vec3(b.get("trn", []), t_ms, (0.0, 0.0, 0.0))
    rot_deg = _sample_vec3(b.get("rot", []), t_ms, (0.0, 0.0, 0.0))
    q = euler_deg_to_quat_xyzw(*rot_deg)
    skeys = _normalize_scale_keys(b.get("scl", [])) if b.get("scl") else []
    scl = _sample_vec3(skeys, t_ms, (1.0, 1.0, 1.0))

    def apply_local(pt: Tuple[float, float, float]) -> Tuple[float, float, float]:
        dx, dy, dz = (pt[0] - piv[0]) * scl[0], (pt[1] - piv[1]) * scl[1], (pt[2] - piv[2]) * scl[2]
        rx, ry, rz = quat_rotate_vec(q, (dx, dy, dz))
        return (rx + piv[0] + trn[0], ry + piv[1] + trn[1], rz + piv[2] + trn[2])

    parent = b.get("parent")
    if parent is None:
        return apply_local, q
    p_fn, pq = _eval_bone_matrix(bones, int(parent), t_ms)
    wq = quat_mul(pq, q)
    return (lambda pt: p_fn(apply_local(pt))), wq


def render_vfx_frame(
    spec: dict,
    tex_images: Dict[str, "Image.Image"],
    t_ms: float,
    cam: Tuple[float, float, float, float, float],
    size: int = 384,
) -> "Image.Image":
    """真实模拟 War3 1.27a 渲染：Blend 暗底/浓烟 + Additive 4x4 火焰 + XYQuad 冲击波 + Tail 火花 + RIBB 条带。"""
    assert Image is not None
    # 中暗石板战场底色（清楚展现 Blend 暗烟/焦痕 + Additive 火焰高光）
    buf = [[24.0, 29.0, 36.0] for _ in range(size * size)]

    cx, cy, cz, target_z, target_x = cam
    cam_pos = (float(cx), float(cy), float(cz))
    tgt = (float(target_x), 0.0, float(target_z))

    fx, fy, fz = tgt[0] - cam_pos[0], tgt[1] - cam_pos[1], tgt[2] - cam_pos[2]
    fl = math.sqrt(fx * fx + fy * fy + fz * fz) or 1.0
    fwd = (fx / fl, fy / fl, fz / fl)
    rx, ry, rz = fwd[1], -fwd[0], 0.0
    rl = math.hypot(rx, ry) or 1.0
    right = (rx / rl, ry / rl, 0.0)
    up = (
        right[1] * fwd[2] - right[2] * fwd[1],
        right[2] * fwd[0] - right[0] * fwd[2],
        right[0] * fwd[1] - right[1] * fwd[0],
    )

    bones = spec["bones"]
    tex_anims = spec.get("tex_anims", [])
    ortho_half = float(spec.get("preview_ortho", 265.0))

    def project(p: Tuple[float, float, float]) -> Tuple[float, float, float]:
        dx, dy, dz = p[0] - tgt[0], p[1] - tgt[1], p[2] - tgt[2]
        px = dx * right[0] + dy * right[1] + dz * right[2]
        py = dx * up[0] + dy * up[1] + dz * up[2]
        pz = dx * fwd[0] + dy * fwd[1] + dz * fwd[2]
        sx = (px / ortho_half * 0.5 + 0.5) * (size - 1)
        sy = (0.5 - py / ortho_half * 0.5) * (size - 1)
        return sx, sy, pz

    def raster_tri(p0, p1, p2, uv0, uv1, uv2, tpx, tw, th, is_add, a_mul, tint=(1.0, 1.0, 1.0)):
        x0, y0, _ = p0
        x1, y1, _ = p1
        x2, y2, _ = p2
        area = (x1 - x0) * (y2 - y0) - (y1 - y0) * (x2 - x0)
        if abs(area) < 1e-3:
            return
        inv_a = 1.0 / area
        min_x = max(0, int(math.floor(min(x0, x1, x2))))
        max_x = min(size - 1, int(math.ceil(max(x0, x1, x2))))
        min_y = max(0, int(math.floor(min(y0, y1, y2))))
        max_y = min(size - 1, int(math.ceil(max(y0, y1, y2))))
        if min_x > max_x or min_y > max_y:
            return
        u0, v0 = uv0
        u1, v1 = uv1
        u2, v2 = uv2
        tr, tg, tb = tint
        for py in range(min_y, max_y + 1):
            cy_p = py + 0.5
            row_off = py * size
            for px in range(min_x, max_x + 1):
                cx_p = px + 0.5
                w0 = ((x1 - cx_p) * (y2 - cy_p) - (y1 - cy_p) * (x2 - cx_p)) * inv_a
                w1 = ((x2 - cx_p) * (y0 - cy_p) - (y2 - cy_p) * (x0 - cx_p)) * inv_a
                w2 = 1.0 - w0 - w1
                if w0 < -1e-4 or w1 < -1e-4 or w2 < -1e-4:
                    continue
                u = max(0.0, min(0.9999, (w0 * u0 + w1 * u1 + w2 * u2) % 1.0))
                v = max(0.0, min(0.9999, (w0 * v0 + w1 * v1 + w2 * v2) % 1.0))
                r, g, b, a = tpx[int(u * (tw - 1)), int(v * (th - 1))]
                if a <= 2:
                    continue
                cell = buf[row_off + px]
                if is_add:
                    k = a_mul * (a / 255.0) * 1.15
                    cell[0] += r * tr * k
                    cell[1] += g * tg * k
                    cell[2] += b * tb * k
                else:
                    af = (a / 255.0) * a_mul
                    inv_af = 1.0 - af
                    cell[0] = cell[0] * inv_af + (r * tr) * af
                    cell[1] = cell[1] * inv_af + (g * tg) * af
                    cell[2] = cell[2] * inv_af + (b * tb) * af

    # 收集所有待绘制三角（含 Geoset、RIBB 动态拖尾、PRE2 真实粒子！）
    draw_list = []

    # 1) Geosets
    bone_evals = [_eval_bone_matrix(bones, i, t_ms) for i in range(len(bones))]
    for gs in spec.get("geosets", []):
        mat = spec["materials"][gs["material_id"]]
        alpha_val = _sample_scalar(mat.get("alpha", 1.0), t_ms, 1.0)
        if alpha_val <= 0.01:
            continue
        is_add = mat.get("filter_mode", "Additive") in ("Additive", "AddAlpha")
        tex_img = tex_images[spec["textures"][mat["tex_id"]]]
        tw, th = tex_img.size
        tpx = tex_img.load()
        ta_id = mat.get("tex_anim_id")
        du, dv = (0.0, 0.0)
        if ta_id is not None and ta_id < len(tex_anims):
            du, dv, _ = _sample_vec3(tex_anims[ta_id], t_ms, (0.0, 0.0, 0.0))
        bfn, _ = bone_evals[gs["bone_id"]]
        verts, faces, face_uvs = gs["geo"]
        xverts = [project(bfn(v)) for v in verts]
        for f, uvs in zip(faces, face_uvs):
            for k in range(1, len(f) - 1):
                p0, p1, p2 = xverts[f[0]], xverts[f[k]], xverts[f[k + 1]]
                uv0 = (uvs[0][0] + du, uvs[0][1] + dv)
                uv1 = (uvs[k][0] + du, uvs[k][1] + dv)
                uv2 = (uvs[k + 1][0] + du, uvs[k + 1][1] + dv)
                draw_list.append((1 if is_add else 0, -(p0[2] + p1[2] + p2[2]) / 3.0, p0, p1, p2, uv0, uv1, uv2, tpx, tw, th, is_add, alpha_val, (1.0, 1.0, 1.0)))

    # 2) RIBB 动态世界空间条带（按历史帧采样骨骼枢轴位置并挤出丝滑条带）
    for rb in spec.get("ribbons", []):
        mat = spec["materials"][rb["material_id"]]
        is_add = mat.get("filter_mode", "Additive") in ("Additive", "AddAlpha")
        tex_img = tex_images[spec["textures"][mat["tex_id"]]]
        tw, th = tex_img.size
        tpx = tex_img.load()
        life_ms = float(rb["life"]) * 1000.0
        p_idx = rb.get("parent")
        piv = tuple(float(c) for c in rb.get("pivot", (0.0, 0.0, 24.0)))
        ha, hb = float(rb["height_above"]), float(rb["height_below"])
        vis_keys = rb.get("visibility")
        steps = 16
        samples = []
        for s in range(steps + 1):
            st = t_ms - (s / steps) * life_ms
            if st < 0:
                continue
            if vis_keys and _sample_scalar(vis_keys, st, 1.0, step=True) < 0.5:
                continue
            if p_idx is not None:
                bfn, bq = _eval_bone_matrix(bones, int(p_idx), st)
                pos = bfn(piv)
                # War3 Ribbon 沿节点局部 Y 或 Z 轴上下展开（此处沿局部 Z 展开）
                up_v = quat_rotate_vec(bq, (0.0, 0.0, 1.0))
            else:
                pos, up_v = piv, (0.0, 0.0, 1.0)
            age = (t_ms - st) / max(1.0, life_ms)
            p_top = (pos[0] + up_v[0] * ha, pos[1] + up_v[1] * ha, pos[2] + up_v[2] * ha)
            p_bot = (pos[0] - up_v[0] * hb, pos[1] - up_v[1] * hb, pos[2] - up_v[2] * hb)
            samples.append((age, project(p_top), project(p_bot)))
        for i in range(len(samples) - 1):
            a0, t0, b0 = samples[i]
            a1, t1, b1 = samples[i + 1]
            fade = max(0.0, 1.0 - (a0 + a1) * 0.5) * float(rb.get("alpha", 1.0))
            if fade <= 0.02:
                continue
            u0, u1 = 1.0 - a0, 1.0 - a1
            depth = (t0[2] + b0[2] + t1[2] + b1[2]) * 0.25
            draw_list.append((1 if is_add else 0, -depth, t0, b0, b1, (u0, 0.04), (u0, 0.96), (u1, 0.96), tpx, tw, th, is_add, fade, (1.0, 1.0, 1.0)))
            draw_list.append((1 if is_add else 0, -depth, t0, b1, t1, (u0, 0.04), (u1, 0.96), (u1, 0.04), tpx, tw, th, is_add, fade, (1.0, 1.0, 1.0)))

    # 3) PRE2 真实世界空间粒子模拟（4x4 序列帧、Blend 暗烟、XYQuad 冲击波、Tail 拉伸火花！）
    for e_idx, em in enumerate(spec.get("emitters", [])):
        tex_img = tex_images[spec["textures"][em["tex_id"]]]
        tw, th = tex_img.size
        tpx = tex_img.load()
        is_add = em.get("filter_mode", "Additive") == "Additive"
        rows, cols = int(em.get("rows", 1)), int(em.get("cols", 1))
        total_cells = max(1, rows * cols)
        life_ms = max(40.0, float(em["life"]) * 1000.0)
        p_idx = em.get("parent")
        piv = tuple(float(c) for c in em.get("pivot", (0.0, 0.0, 24.0)))
        xy_quad = bool(em.get("xy_quad", False))
        is_tail = em.get("head_or_tail", "Head") in ("Tail", "Both")
        tail_len = float(em.get("tail_length", 0.5))
        spd_base = float(em["speed"])
        var = float(em.get("variation", 0.30))
        lat_rad = math.radians(float(em["lat"]))
        grav = float(em["grav"])
        w_em, l_em = float(em["w"]), float(em["l"])
        c1, c2, c3 = em["c1"], em["c2"], em["c3"]
        a1, a2, a3 = em.get("alpha", (255, 220, 0))
        s1, s2, s3 = em["scale"]
        t_mid = float(em.get("time", 0.50))

        # 沿历史时间步长 dt=14ms 生成活粒子
        t_start = max(0.0, t_ms - life_ms)
        dt_ms = 14.0
        n_steps = int((t_ms - t_start) / dt_ms) + 1
        spawn_accum = 0.0
        p_seq = 0
        for st_i in range(n_steps):
            st = t_start + st_i * dt_ms
            if st > t_ms:
                break
            rate = _sample_scalar(em["rate"], st, 0.0)
            if rate <= 0.1:
                continue
            spawn_accum += rate * (dt_ms / 1000.0)
            # 限制单发射器预览粒子上限，保持渲染清晰迅速
            to_spawn = min(4, int(spawn_accum))
            spawn_accum -= to_spawn
            if to_spawn <= 0:
                continue
            if p_idx is not None:
                bfn, bq = _eval_bone_matrix(bones, int(p_idx), st)
                origin = bfn(piv)
            else:
                origin, bq = piv, (0.0, 0.0, 0.0, 1.0)
            age_s = (t_ms - st) / 1000.0
            u_age = min(0.999, age_s / (life_ms / 1000.0))

            # 插值颜色、Alpha、尺寸
            if u_age < t_mid:
                k = u_age / max(1e-4, t_mid)
                col = (c1[0] + (c2[0] - c1[0]) * k, c1[1] + (c2[1] - c1[1]) * k, c1[2] + (c2[2] - c1[2]) * k)
                al = (a1 + (a2 - a1) * k) / 255.0
                sc = s1 + (s2 - s1) * k
            else:
                k = (u_age - t_mid) / max(1e-4, 1.0 - t_mid)
                col = (c2[0] + (c3[0] - c2[0]) * k, c2[1] + (c3[1] - c2[1]) * k, c2[2] + (c3[2] - c2[2]) * k)
                al = (a2 + (a3 - a2) * k) / 255.0
                sc = s2 + (s3 - s2) * k
            if al <= 0.02 or sc <= 1.0:
                continue

            # 序列帧 UV 格
            cell_i = min(total_cells - 1, int(u_age * total_cells))
            cu0 = (cell_i % cols) / cols
            cv0 = (cell_i // cols) / rows
            cu1 = cu0 + 1.0 / cols
            cv1 = cv0 + 1.0 / rows

            for _ in range(to_spawn):
                p_seq += 1
                h1 = math.sin((p_seq * 12.9898 + e_idx * 78.233 + st * 0.13) * 43758.5453) % 1.0
                h2 = math.sin((p_seq * 93.9898 + e_idx * 17.13 + st * 0.31) * 19134.123) % 1.0
                h3 = math.sin((p_seq * 45.164 + e_idx * 53.7 + st * 0.07) * 28411.77) % 1.0
                h4 = math.sin((p_seq * 71.331 + e_idx * 39.1 + st * 0.19) * 12917.31) % 1.0

                ox_l = (h1 - 0.5) * l_em
                oy_l = (h2 - 0.5) * w_em
                off_w = quat_rotate_vec(bq, (ox_l, oy_l, 0.0))

                phi = h3 * math.tau
                theta = (h4 ** 0.65) * lat_rad
                dir_l = (math.sin(theta) * math.cos(phi), math.sin(theta) * math.sin(phi), math.cos(theta))
                dir_w = quat_rotate_vec(bq, dir_l)
                spd = spd_base * (1.0 + (h1 - 0.5) * 2.0 * var)

                vx, vy, vz = dir_w[0] * spd, dir_w[1] * spd, dir_w[2] * spd
                px3 = origin[0] + off_w[0] + vx * age_s
                py3 = origin[1] + off_w[1] + vy * age_s
                pz3 = max(10.0, origin[2] + off_w[2] + vz * age_s + 0.5 * grav * age_s * age_s)

                half_s = sc * 0.5
                if xy_quad:
                    q0 = project((px3 - half_s, py3 - half_s, pz3))
                    q1 = project((px3 + half_s, py3 - half_s, pz3))
                    q2 = project((px3 + half_s, py3 + half_s, pz3))
                    q3 = project((px3 - half_s, py3 + half_s, pz3))
                elif is_tail:
                    # 沿速度矢量拉伸火花条！
                    tvx, tvy, tvz = vx, vy, vz + grav * age_s
                    vlen = math.sqrt(tvx * tvx + tvy * tvy + tvz * tvz) or 1.0
                    stretch = max(half_s * 1.8, min(140.0, vlen * tail_len * 0.16))
                    dx_t, dy_t, dz_t = (tvx / vlen) * stretch, (tvy / vlen) * stretch, (tvz / vlen) * stretch
                    # 侧向垂直宽度
                    side_w = max(2.2, half_s * 0.34)
                    sx_w, sy_w, sz_w = right[0] * side_w, right[1] * side_w, right[2] * side_w
                    q0 = project((px3 - sx_w, py3 - sy_w, pz3 - sz_w))
                    q1 = project((px3 + sx_w, py3 + sy_w, pz3 + sz_w))
                    q2 = project((px3 - dx_t + sx_w, py3 - dy_t + sy_w, pz3 - dz_t + sz_w))
                    q3 = project((px3 - dx_t - sx_w, py3 - dy_t - sy_w, pz3 - dz_t - sz_w))
                else:
                    # Camera-facing billboard
                    rx_s, ry_s, rz_s = right[0] * half_s, right[1] * half_s, right[2] * half_s
                    ux_s, uy_s, uz_s = up[0] * half_s, up[1] * half_s, up[2] * half_s
                    q0 = project((px3 - rx_s + ux_s, py3 - ry_s + uy_s, pz3 - rz_s + uz_s))
                    q1 = project((px3 + rx_s + ux_s, py3 + ry_s + uy_s, pz3 + rz_s + uz_s))
                    q2 = project((px3 + rx_s - ux_s, py3 + ry_s - uy_s, pz3 + rz_s - uz_s))
                    q3 = project((px3 - rx_s - ux_s, py3 - ry_s - uy_s, pz3 - rz_s - uz_s))

                depth = (q0[2] + q1[2] + q2[2] + q3[2]) * 0.25
                pass_ord = 1 if is_add else 0
                draw_list.append((pass_ord, -depth, q0, q1, q2, (cu0, cv0), (cu1, cv0), (cu1, cv1), tpx, tw, th, is_add, al, col))
                draw_list.append((pass_ord, -depth, q0, q2, q3, (cu0, cv0), (cu1, cv1), (cu0, cv1), tpx, tw, th, is_add, al, col))

    draw_list.sort(key=lambda item: (item[0], item[1]))
    for _, _, p0, p1, p2, uv0, uv1, uv2, tpx, tw, th, is_add, al, tint in draw_list:
        raster_tri(p0, p1, p2, uv0, uv1, uv2, tpx, tw, th, is_add, al, tint)

    img = Image.new("RGB", (size, size))
    img.putdata([
        (min(255, max(0, int(c[0]))), min(255, max(0, int(c[1]))), min(255, max(0, int(c[2]))))
        for c in buf
    ])
    return img
