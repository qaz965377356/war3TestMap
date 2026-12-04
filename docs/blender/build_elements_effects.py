"""五系元素附着 / 武器附魔 / 反应聚爆定制 3D 特效构建脚本（Blender 3.4.1 + export_mdl 3.4）。

特性：
1. 每模型构建前强制 bpy.ops.wm.read_factory_settings(use_empty=True)，隔离 Action 与骨骼命名。
2. 导出瞬间解绑 Action 并归零骨骼变换，防止第 0 帧缩放烘焙进静态几何。
3. 双骨骼 Bone_Root + Bone_Layer + TextureAnims UV 流动 + 轻量 ParticleEmitter2 + Layer Alpha。
4. 常驻类模型（ElementMark* / ElementEnchant*）Stand 周期全程保持 Alpha >= 0.94 且旋转闭合无跳帧。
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
from elements_asset_manifest import ART, MODEL_MDXS

SPARK_TEX = r"elements\textures\ElemSpark.blp"

# 常驻模型统一时间轴：Birth 0..200ms (0..6f), Stand 233..1200ms (7..36f), Death 1233..1500ms (37..45f)
PERSIST_SEQS = [("Birth", 0, 6, True), ("Stand", 7, 36, False), ("Death", 37, 45, True)]
PERSIST_ALPHA = [(0, 0.0), (166, 1.0), (233, 0.96), (716, 1.0), (1200, 0.96), (1233, 0.96), (1500, 0.0)]
PERSIST_FRAMES = (2, 18, 42)

# 反应聚爆时间轴：Birth 0..200ms (0..6f), Stand 233..500ms (7..15f), Death 533..800ms (16..24f)
BURST_SEQS = [("Birth", 0, 6, True), ("Stand", 7, 15, False), ("Death", 16, 24, True)]
BURST_ALPHA = [(0, 0.25), (66, 1.0), (466, 0.88), (800, 0.0)]
BURST_FRAMES = (2, 10, 19)

# 常驻标准闭合动画轨道
def _persist_tracks(rot_z_dir=1, bob_z=3.0, pulse=1.08):
    s_root = rot_z_dir * 360
    s_layer = -rot_z_dir * 360
    return {
        "Bone_Root": {
            "trn": [(0, 0, 0, -6), (200, 0, 0, 0), (233, 0, 0, 0), (716, 0, 0, bob_z), (1200, 0, 0, 0), (1500, 0, 0, 8)],
            "scl": [(0, 0.25), (200, 1.10), (233, 1.0), (716, pulse), (1200, 1.0), (1500, 0.12)],
            "rot": [(0, 0, 0, 0), (233, 0, 0, 0), (716, 0, 0, s_root * 0.5), (1200, 0, 0, s_root), (1500, 0, 0, s_root + rot_z_dir * 45)],
        },
        "Bone_Layer": {
            "scl": [(0, 0.30), (200, 1.05), (233, 1.0), (716, 0.94), (1200, 1.0), (1500, 0.10)],
            "rot": [(0, 0, 0, 0), (233, 0, 0, 0), (716, 0, 0, s_layer * 0.5), (1200, 0, 0, s_layer), (1500, 0, 0, s_layer - rot_z_dir * 60)],
        },
    }


MODEL_SPECS = {
    # ==================== 5 系敌方头顶 3D 徽记 (overhead) ====================
    "ElementMarkFire": {
        "tex_a": r"elements\textures\ElemFire.blp",
        "tex_b": r"elements\textures\ElemFire.blp",
        "alpha": PERSIST_ALPHA,
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1500, (0.0, 1.2, 0.0)),
        "seqs": PERSIST_SEQS,
        "preview_frames": PERSIST_FRAMES,
        "cam": (0, -145, 95, 22, 0),
        "emitter": {
            "name": "Spark_MarkFire", "rate": 14, "speed": 42, "lat": 26, "grav": -25, "life": 0.45,
            "w": 18, "l": 18, "c1": (1.0, 0.92, 0.55), "c2": (1.0, 0.42, 0.08), "c3": (0.45, 0.05, 0.01),
            "scale": (9, 6, 2), "z": 16,
        },
        "bone_tracks": _persist_tracks(rot_z_dir=1, bob_z=4.0, pulse=1.10),
    },
    "ElementMarkFrost": {
        "tex_a": r"elements\textures\ElemFrost.blp",
        "tex_b": r"elements\textures\ElemFrost.blp",
        "alpha": PERSIST_ALPHA,
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1500, (0.4, 0.4, 0.0)),
        "seqs": PERSIST_SEQS,
        "preview_frames": PERSIST_FRAMES,
        "cam": (0, -145, 95, 22, 0),
        "emitter": {
            "name": "Spark_MarkFrost", "rate": 12, "speed": 22, "lat": 48, "grav": 18, "life": 0.50,
            "w": 22, "l": 22, "c1": (0.92, 0.99, 1.0), "c2": (0.42, 0.85, 1.0), "c3": (0.08, 0.35, 0.65),
            "scale": (8, 5, 1.5), "z": 24,
        },
        "bone_tracks": _persist_tracks(rot_z_dir=1, bob_z=3.0, pulse=1.06),
    },
    "ElementMarkWater": {
        "tex_a": r"elements\textures\ElemWater.blp",
        "tex_b": r"elements\textures\ElemWater.blp",
        "alpha": PERSIST_ALPHA,
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1500, (0.9, 0.0, 0.0)),
        "seqs": PERSIST_SEQS,
        "preview_frames": PERSIST_FRAMES,
        "cam": (0, -145, 95, 20, 0),
        "emitter": {
            "name": "Spark_MarkWater", "rate": 12, "speed": 26, "lat": 42, "grav": 22, "life": 0.48,
            "w": 20, "l": 20, "c1": (0.85, 0.98, 1.0), "c2": (0.24, 0.72, 1.0), "c3": (0.04, 0.25, 0.60),
            "scale": (8, 5, 1.5), "z": 20,
        },
        "bone_tracks": _persist_tracks(rot_z_dir=-1, bob_z=4.5, pulse=1.08),
    },
    "ElementMarkThunder": {
        "tex_a": r"elements\textures\ElemThunder.blp",
        "tex_b": r"elements\textures\ElemThunder.blp",
        "alpha": PERSIST_ALPHA,
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1500, (0.0, 1.6, 0.0)),
        "seqs": PERSIST_SEQS,
        "preview_frames": PERSIST_FRAMES,
        "cam": (0, -145, 95, 22, 0),
        "emitter": {
            "name": "Spark_MarkThunder", "rate": 16, "speed": 48, "lat": 60, "grav": 0, "life": 0.32,
            "w": 24, "l": 24, "c1": (1.0, 0.98, 0.72), "c2": (0.72, 0.42, 1.0), "c3": (0.28, 0.08, 0.52),
            "scale": (9, 6, 1.5), "z": 22,
        },
        "bone_tracks": _persist_tracks(rot_z_dir=1, bob_z=2.0, pulse=1.10),
    },
    "ElementMarkLight": {
        "tex_a": r"elements\textures\ElemLight.blp",
        "tex_b": r"elements\textures\ElemLight.blp",
        "alpha": PERSIST_ALPHA,
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1500, (0.0, 0.9, 0.0)),
        "seqs": PERSIST_SEQS,
        "preview_frames": PERSIST_FRAMES,
        "cam": (0, -145, 95, 22, 0),
        "emitter": {
            "name": "Spark_MarkLight", "rate": 12, "speed": 24, "lat": 45, "grav": -12, "life": 0.50,
            "w": 20, "l": 20, "c1": (1.0, 1.0, 0.90), "c2": (1.0, 0.86, 0.36), "c3": (0.55, 0.38, 0.08),
            "scale": (9, 5, 1.5), "z": 22,
        },
        "bone_tracks": _persist_tracks(rot_z_dir=-1, bob_z=3.5, pulse=1.08),
    },

    # ==================== 5 系轻量化周身 / 武器附魔流光 ====================
    "ElementEnchantFire": {
        "tex_a": r"elements\textures\ElemFire.blp",
        "tex_b": r"elements\textures\ElemFire.blp",
        "alpha": PERSIST_ALPHA,
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1500, (1.4, 0.6, 0.0)),
        "seqs": PERSIST_SEQS,
        "preview_frames": PERSIST_FRAMES,
        "cam": (0, -135, 85, 4, 0),
        "emitter": {
            "name": "Spark_EnchFire", "rate": 10, "speed": 28, "lat": 32, "grav": -18, "life": 0.42,
            "w": 18, "l": 18, "c1": (1.0, 0.90, 0.50), "c2": (1.0, 0.40, 0.06), "c3": (0.40, 0.04, 0.01),
            "scale": (7, 4, 1.5), "z": 6,
        },
        "bone_tracks": _persist_tracks(rot_z_dir=1, bob_z=2.0, pulse=1.06),
    },
    "ElementEnchantFrost": {
        "tex_a": r"elements\textures\ElemFrost.blp",
        "tex_b": r"elements\textures\ElemFrost.blp",
        "alpha": PERSIST_ALPHA,
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1500, (1.2, 0.0, 0.0)),
        "seqs": PERSIST_SEQS,
        "preview_frames": PERSIST_FRAMES,
        "cam": (0, -135, 85, 4, 0),
        "emitter": {
            "name": "Spark_EnchFrost", "rate": 10, "speed": 18, "lat": 48, "grav": 14, "life": 0.45,
            "w": 18, "l": 18, "c1": (0.90, 0.98, 1.0), "c2": (0.40, 0.82, 1.0), "c3": (0.06, 0.30, 0.60),
            "scale": (7, 4, 1.5), "z": 6,
        },
        "bone_tracks": _persist_tracks(rot_z_dir=-1, bob_z=1.5, pulse=1.05),
    },
    "ElementEnchantWater": {
        "tex_a": r"elements\textures\ElemWater.blp",
        "tex_b": r"elements\textures\ElemWater.blp",
        "alpha": PERSIST_ALPHA,
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1500, (1.3, 0.0, 0.0)),
        "seqs": PERSIST_SEQS,
        "preview_frames": PERSIST_FRAMES,
        "cam": (0, -135, 85, 4, 0),
        "emitter": {
            "name": "Spark_EnchWater", "rate": 10, "speed": 20, "lat": 45, "grav": 16, "life": 0.45,
            "w": 18, "l": 18, "c1": (0.82, 0.98, 1.0), "c2": (0.20, 0.68, 1.0), "c3": (0.03, 0.22, 0.55),
            "scale": (7, 4, 1.5), "z": 6,
        },
        "bone_tracks": _persist_tracks(rot_z_dir=1, bob_z=2.0, pulse=1.06),
    },
    "ElementEnchantThunder": {
        "tex_a": r"elements\textures\ElemThunder.blp",
        "tex_b": r"elements\textures\ElemThunder.blp",
        "alpha": PERSIST_ALPHA,
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1500, (1.8, 0.8, 0.0)),
        "seqs": PERSIST_SEQS,
        "preview_frames": PERSIST_FRAMES,
        "cam": (0, -135, 85, 4, 0),
        "emitter": {
            "name": "Spark_EnchThunder", "rate": 12, "speed": 36, "lat": 65, "grav": 0, "life": 0.30,
            "w": 20, "l": 20, "c1": (1.0, 0.96, 0.72), "c2": (0.72, 0.42, 1.0), "c3": (0.25, 0.06, 0.48),
            "scale": (7, 4, 1.5), "z": 6,
        },
        "bone_tracks": _persist_tracks(rot_z_dir=1, bob_z=1.5, pulse=1.08),
    },
    "ElementEnchantLight": {
        "tex_a": r"elements\textures\ElemLight.blp",
        "tex_b": r"elements\textures\ElemLight.blp",
        "alpha": PERSIST_ALPHA,
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1500, (1.1, 0.0, 0.0)),
        "seqs": PERSIST_SEQS,
        "preview_frames": PERSIST_FRAMES,
        "cam": (0, -135, 85, 4, 0),
        "emitter": {
            "name": "Spark_EnchLight", "rate": 10, "speed": 22, "lat": 42, "grav": -10, "life": 0.45,
            "w": 18, "l": 18, "c1": (1.0, 1.0, 0.90), "c2": (1.0, 0.86, 0.34), "c3": (0.50, 0.35, 0.08),
            "scale": (7, 4, 1.5), "z": 6,
        },
        "bone_tracks": _persist_tracks(rot_z_dir=-1, bob_z=2.0, pulse=1.06),
    },

    # ==================== 元素反应瞬发聚爆符文星环 ====================
    "ElementReactBurst": {
        "tex_a": r"elements\textures\ElemReactRing.blp",
        "tex_b": r"elements\textures\ElemLight.blp",
        "alpha": BURST_ALPHA,
        "uv_scroll": (0, (0.0, 0.0, 0.0), 800, (0.6, 0.6, 0.0)),
        "seqs": BURST_SEQS,
        "preview_frames": BURST_FRAMES,
        "cam": (0, -240, 185, 24, 0),
        "emitter": {
            "name": "Spark_ReactBurst", "rate": 48, "speed": 180, "lat": 55, "grav": -90, "life": 0.42,
            "w": 75, "l": 75, "c1": (1.0, 0.98, 0.85), "c2": (0.75, 0.88, 1.0), "c3": (0.35, 0.42, 0.70),
            "scale": (14, 10, 2), "z": 24,
        },
        "bone_tracks": {
            "Bone_Root": {
                "scl": [(0, 0.25), (166, 1.12), (466, 1.05), (800, 1.28)],
                "rot": [(0, 0, 0, 0), (166, 0, 0, 35), (800, 0, 0, 125)],
            },
            "Bone_Layer": {
                "trn": [(0, 0, 0, -10), (166, 0, 0, 24), (466, 0, 0, 12), (800, 0, 0, -18)],
                "scl": [(0, 0.30), (166, 1.18), (800, 0.16)],
                "rot": [(0, 0, 0, 0), (166, 0, 0, -55), (800, 0, 0, -165)],
            },
        },
    },
}


def make_material(name, game_texture, preview_png):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.blend_method = "BLEND"
    mat.show_transparent_back = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    output = nodes.new("ShaderNodeOutputMaterial")
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Strength"].default_value = 1.35
    transparent = nodes.new("ShaderNodeBsdfTransparent")
    add_shader = nodes.new("ShaderNodeAddShader")
    image = nodes.new("ShaderNodeTexImage")
    image.image = bpy.data.images.load(str(preview_png), check_existing=True)

    mat.node_tree.links.new(image.outputs["Color"], emission.inputs["Color"])
    mat.node_tree.links.new(transparent.outputs[0], add_shader.inputs[0])
    mat.node_tree.links.new(emission.outputs[0], add_shader.inputs[1])
    mat.node_tree.links.new(add_shader.outputs[0], output.inputs["Surface"])

    layer = mat.mdl_layers.add()
    layer.path = game_texture
    layer.filter_mode = "Additive"
    layer.unshaded = True
    layer.two_sided = True
    layer.no_depth_set = True
    return mat


def planar_uv(co, uv_radius):
    return (co[0] / (2.0 * uv_radius) + 0.5, co[1] / (2.0 * uv_radius) + 0.5)


def combine(*parts):
    verts, faces, face_uvs = [], [], []
    for pv, pf, pu in parts:
        base = len(verts)
        verts.extend(pv)
        faces.extend(tuple(base + i for i in f) for f in pf)
        face_uvs.extend(pu)
    return verts, faces, face_uvs


def make_mesh(name, geo, material, bone):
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


def _rot_pt(pt, yaw_rad=0.0, tilt_x_rad=0.0, offset=(0.0, 0.0, 0.0)):
    x, y, z = pt
    if tilt_x_rad != 0.0:
        cx, sx = math.cos(tilt_x_rad), math.sin(tilt_x_rad)
        y, z = y * cx - z * sx, y * sx + z * cx
    if yaw_rad != 0.0:
        cz, sz = math.cos(yaw_rad), math.sin(yaw_rad)
        x, y = x * cz - y * sz, x * sz + y * cz
    return (x + offset[0], y + offset[1], z + offset[2])


def _quad_strip(pts_l, pts_r):
    verts, faces, face_uvs = [], [], []
    n = len(pts_l) - 1
    for i in range(len(pts_l)):
        verts.append(pts_l[i])
        verts.append(pts_r[i])
    for i in range(n):
        b = i * 2
        v0, v1 = i / n, (i + 1) / n
        faces.append((b, b + 1, b + 3, b + 2))
        face_uvs.append(((0.04, v0), (0.96, v0), (0.96, v1), (0.04, v1)))
    return verts, faces, face_uvs


def ring_disc(segs, r_in, r_out, z=14, tilt_z=0.0, tilt_x_deg=0.0):
    verts, faces, face_uvs = [], [], []
    tx = math.radians(tilt_x_deg)
    for i in range(segs):
        a0 = i * math.tau / segs
        a1 = (i + 1) * math.tau / segs
        u0, u1 = i / segs, (i + 1) / segs
        base = len(verts)
        verts.extend([
            _rot_pt((r_in * math.cos(a0), r_in * math.sin(a0), z), 0.0, tx),
            _rot_pt((r_out * math.cos(a0), r_out * math.sin(a0), z + tilt_z), 0.0, tx),
            _rot_pt((r_out * math.cos(a1), r_out * math.sin(a1), z + tilt_z), 0.0, tx),
            _rot_pt((r_in * math.cos(a1), r_in * math.sin(a1), z), 0.0, tx),
        ])
        faces.append((base, base + 1, base + 2, base + 3))
        face_uvs.append(((u0, 0.04), (u0, 0.96), (u1, 0.96), (u1, 0.04)))
    return verts, faces, face_uvs


def planar_ring(segs, r_in, r_out, z=16, uv_r=112):
    verts, faces, face_uvs = [], [], []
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
        face_uvs.append(tuple(planar_uv(c, uv_r) for c in q))
    return verts, faces, face_uvs


def bipyramid(sides, r, z_mid, z_top, z_bot):
    verts, faces, face_uvs = [], [], []
    top = (0.0, 0.0, z_top)
    bot = (0.0, 0.0, z_bot)
    for i in range(sides):
        a0 = i * math.tau / sides
        a1 = (i + 1) * math.tau / sides
        p0 = (r * math.cos(a0), r * math.sin(a0), z_mid)
        p1 = (r * math.cos(a1), r * math.sin(a1), z_mid)
        b = len(verts)
        verts.extend([top, p0, p1, bot])
        faces.extend([(b, b + 1, b + 2), (b + 3, b + 2, b + 1)])
        face_uvs.extend([
            ((0.5, 0.96), (0.08, 0.35), (0.92, 0.35)),
            ((0.5, 0.04), (0.92, 0.35), (0.08, 0.35)),
        ])
    return verts, faces, face_uvs


def helix_ribbon(segs, r, width, z0, z1, turns=1.0, phase_deg=0.0):
    pts_l, pts_r = [], []
    p0 = math.radians(phase_deg)
    for i in range(segs + 1):
        t = i / segs
        ang = p0 + t * math.tau * turns
        cx, cy = r * math.cos(ang), r * math.sin(ang)
        z = z0 + (z1 - z0) * t
        nx, ny = math.cos(ang), math.sin(ang)
        pts_l.append((cx - nx * width * 0.25, cy - ny * width * 0.25, z - width * 0.5))
        pts_r.append((cx + nx * width * 0.25, cy + ny * width * 0.25, z + width * 0.5))
    return _quad_strip(pts_l, pts_r)


def flame_petals(count, r_base, width, height):
    parts = []
    for k in range(count):
        yaw = k * math.tau / count
        pts_l, pts_r = [], []
        segs = 5
        for i in range(segs + 1):
            t = i / segs
            w = width * math.sin(t * math.pi) ** 0.75 + width * 0.2 * (1.0 - t)
            r = r_base * (1.0 - t * 0.75) + 4.0 * math.sin(t * math.pi)
            z = 6.0 + height * t
            pts_l.append(_rot_pt((r, -w * 0.5, z), yaw))
            pts_r.append(_rot_pt((r, w * 0.5, z), yaw))
        parts.append(_quad_strip(pts_l, pts_r))
    return combine(*parts)


def frost_snowflake(arms, r_in, r_out, width, z_mid):
    parts = []
    for k in range(arms):
        yaw = k * math.tau / arms
        pts_l = [
            _rot_pt((r_in, -width * 0.45, z_mid), yaw),
            _rot_pt(((r_in + r_out) * 0.55, -width * 0.65, z_mid + 3.0), yaw),
            _rot_pt((r_out, -0.5, z_mid), yaw),
        ]
        pts_r = [
            _rot_pt((r_in, width * 0.45, z_mid), yaw),
            _rot_pt(((r_in + r_out) * 0.55, width * 0.65, z_mid + 3.0), yaw),
            _rot_pt((r_out, 0.5, z_mid), yaw),
        ]
        parts.append(_quad_strip(pts_l, pts_r))
    return combine(*parts)


def zigzag_bolt(pts_yz, width, yaw_deg=0.0):
    yaw = math.radians(yaw_deg)
    pts_l, pts_r = [], []
    for y, z in pts_yz:
        pts_l.append(_rot_pt((-width * 0.5, y - width * 0.35, z), yaw))
        pts_r.append(_rot_pt((width * 0.5, y + width * 0.35, z), yaw))
    return _quad_strip(pts_l, pts_r)


def four_star_blades(r_max, width, z_mid):
    parts = []
    for k in range(4):
        yaw = k * math.pi * 0.5
        pts_l = [
            _rot_pt((2.0, -width * 0.38, z_mid), yaw),
            _rot_pt((r_max * 0.45, -width * 0.55, z_mid + 4.0), yaw),
            _rot_pt((r_max, -0.5, z_mid), yaw),
        ]
        pts_r = [
            _rot_pt((2.0, width * 0.38, z_mid), yaw),
            _rot_pt((r_max * 0.45, width * 0.55, z_mid + 4.0), yaw),
            _rot_pt((r_max, 0.5, z_mid), yaw),
        ]
        parts.append(_quad_strip(pts_l, pts_r))
    return combine(*parts)


def build_geometries(name):
    # ---- 5 系敌方头顶 3D 徽记 ----
    if name == "ElementMarkFire":
        g1 = combine(
            flame_petals(3, 18.0, 18.0, 44.0),
            bipyramid(6, 10.0, 22.0, 44.0, 8.0),
        )
        g2 = combine(
            ring_disc(12, 10.0, 22.0, z=8.0, tilt_z=12.0),
            flame_petals(3, 12.0, 12.0, 34.0),
        )
        return g1, g2

    if name == "ElementMarkFrost":
        g1 = combine(
            bipyramid(6, 12.0, 26.0, 50.0, 4.0),
            frost_snowflake(6, 8.0, 28.0, 7.0, 26.0),
        )
        g2 = combine(
            ring_disc(6, 15.0, 24.0, z=24.0, tilt_z=4.0),
        )
        return g1, g2

    if name == "ElementMarkWater":
        # 立体泪滴水珠 + 底部双层涟漪环
        g1 = combine(
            bipyramid(8, 14.0, 22.0, 52.0, 10.0),
            bipyramid(8, 9.0, 26.0, 46.0, 14.0),
        )
        g2 = combine(
            ring_disc(16, 12.0, 26.0, z=8.0, tilt_z=2.0, tilt_x_deg=14.0),
            ring_disc(14, 18.0, 28.0, z=11.0, tilt_z=1.0, tilt_x_deg=-10.0),
        )
        return g1, g2

    if name == "ElementMarkThunder":
        bolt_pts = [(-8.0, 4.0), (9.0, 19.0), (-7.0, 30.0), (10.0, 48.0)]
        g1 = combine(
            zigzag_bolt(bolt_pts, 11.0, 0.0),
            zigzag_bolt(bolt_pts, 11.0, 90.0),
        )
        g2 = combine(
            ring_disc(12, 16.0, 24.0, z=24.0, tilt_z=5.0, tilt_x_deg=28.0),
            ring_disc(12, 16.0, 24.0, z=24.0, tilt_z=5.0, tilt_x_deg=-28.0),
        )
        return g1, g2

    if name == "ElementMarkLight":
        g1 = combine(
            bipyramid(4, 11.0, 26.0, 52.0, 6.0),
            four_star_blades(28.0, 9.0, 26.0),
        )
        g2 = combine(
            ring_disc(16, 14.0, 24.0, z=25.0, tilt_z=3.0, tilt_x_deg=18.0),
            ring_disc(16, 14.0, 24.0, z=25.0, tilt_z=3.0, tilt_x_deg=-18.0),
        )
        return g1, g2

    # ---- 5 系轻量化周身 / 武器附魔流光 ----
    if name == "ElementEnchantFire":
        g1 = combine(
            helix_ribbon(10, 18.0, 11.0, -10.0, 22.0, turns=0.85, phase_deg=0.0),
            helix_ribbon(10, 18.0, 11.0, -10.0, 22.0, turns=0.85, phase_deg=180.0),
        )
        g2 = ring_disc(12, 10.0, 22.0, z=4.0, tilt_z=10.0)
        return g1, g2

    if name == "ElementEnchantFrost":
        g1 = combine(
            ring_disc(6, 13.0, 22.0, z=4.0, tilt_z=4.0, tilt_x_deg=22.0),
            ring_disc(6, 13.0, 22.0, z=4.0, tilt_z=4.0, tilt_x_deg=-22.0),
        )
        g2 = frost_snowflake(6, 9.0, 23.0, 5.5, 4.0)
        return g1, g2

    if name == "ElementEnchantWater":
        g1 = combine(
            helix_ribbon(12, 19.0, 10.0, -8.0, 16.0, turns=1.0, phase_deg=0.0),
            helix_ribbon(12, 19.0, 10.0, -8.0, 16.0, turns=1.0, phase_deg=180.0),
        )
        g2 = ring_disc(14, 11.0, 23.0, z=3.0, tilt_z=3.0, tilt_x_deg=12.0)
        return g1, g2

    if name == "ElementEnchantThunder":
        g1 = combine(
            ring_disc(10, 14.0, 23.0, z=5.0, tilt_z=4.0, tilt_x_deg=32.0),
            ring_disc(10, 14.0, 23.0, z=5.0, tilt_z=4.0, tilt_x_deg=-32.0),
        )
        g2 = helix_ribbon(8, 17.0, 9.0, -8.0, 18.0, turns=0.75, phase_deg=45.0)
        return g1, g2

    if name == "ElementEnchantLight":
        g1 = combine(
            ring_disc(14, 13.0, 22.0, z=5.0, tilt_z=3.0, tilt_x_deg=20.0),
            ring_disc(14, 13.0, 22.0, z=5.0, tilt_z=3.0, tilt_x_deg=-20.0),
        )
        g2 = four_star_blades(22.0, 7.0, 5.0)
        return g1, g2

    # ---- 元素反应瞬发聚爆符文星环 ----
    if name == "ElementReactBurst":
        g1 = combine(
            planar_ring(24, 24.0, 110.0, z=16.0, uv_r=115.0),
            ring_disc(16, 36.0, 88.0, z=20.0, tilt_z=24.0),
        )
        g2 = combine(
            flame_petals(6, 56.0, 22.0, 78.0),
            ring_disc(16, 44.0, 98.0, z=26.0, tilt_z=32.0),
        )
        return g1, g2

    raise ValueError(name)


def add_sequence(name, start, end, non_looping):
    bpy.context.scene.timeline_markers.new(name, frame=start)
    bpy.context.scene.timeline_markers.new(name, frame=end)
    seq = bpy.context.scene.war3_mdl_sequences.mdl_sequences.add()
    seq.name = name
    seq.seq_name = name
    seq.non_looping = non_looping


def apply_blender_keys(bone, track_spec):
    for ms, x, y, z in track_spec.get("trn", []):
        f = round(ms * 30 / 1000.0)
        bone.location = (x, y, z)
        bone.keyframe_insert("location", frame=f)
    for ms, rx, ry, rz in track_spec.get("rot", []):
        f = round(ms * 30 / 1000.0)
        bone.rotation_euler = (math.radians(rx), math.radians(ry), math.radians(rz))
        bone.keyframe_insert("rotation_euler", frame=f)
    for ms, s in track_spec.get("scl", []):
        f = round(ms * 30 / 1000.0)
        bone.scale = (s, s, s)
        bone.keyframe_insert("scale", frame=f)


def fmt_bone_tracks_mdl(track_spec):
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


def patch_elements_mdl(mdl_path: Path, spec: dict):
    text = mdl_path.read_text(encoding="utf-8")

    for bone_name, tspec in spec["bone_tracks"].items():
        m = re.search(rf'(Bone\s+"{re.escape(bone_name)}"\s*\{{)(.*?)(^\}})', text, flags=re.MULTILINE | re.DOTALL)
        if not m:
            raise ValueError(f"{mdl_path.name}: 未找到 {bone_name}")
        header = m.group(1)
        body = m.group(2)
        meta_lines = []
        for line in body.splitlines():
            st = line.strip()
            if st.startswith(("ObjectId", "Parent", "GeosetId", "GeosetAnimId")):
                meta_lines.append("\t" + st)
        new_body = "\n" + "\n".join(meta_lines) + "\n" + fmt_bone_tracks_mdl(tspec) + "\n"
        text = text[:m.start()] + header + new_body + m.group(3) + text[m.end():]

    t0, v0, t1, v1 = spec["uv_scroll"]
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
    text = re.sub(r"(static TextureID \d+,)", r"\1\n\t\t\tTVertexAnimId 0,", text)

    em = spec.get("emitter")
    if em is not None:
        tex_m = re.search(r"Textures\s+(\d+)\s*\{", text)
        if not tex_m:
            raise ValueError(f"{mdl_path.name}: 找不到 Textures 块")
        old_tex_count = int(tex_m.group(1))
        spark_tex_id = old_tex_count
        text = text[:tex_m.start()] + f"Textures {old_tex_count + 1} {{" + text[tex_m.end():]
        spark_escaped = SPARK_TEX.replace("\\", "\\\\")
        text = re.sub(
            r"(\n\}\nTextureAnims)",
            f"\n\tBitmap {{\n\t\tImage \"{spark_escaped}\",\n\t\tWrapHeight,\n\t\tWrapWidth,\n\t}}\n}}\nTextureAnims",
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
        pz = em.get("z", 16)
        em_block = (
            f'ParticleEmitter2 "{em["name"]}" {{\n'
            f"\tObjectId {em_obj_id},\n"
            "\tParent 0,\n"
            "\tUnshaded,\n"
            "\tSortPrimsFarZ,\n"
            f'\tstatic EmissionRate {em["rate"]},\n'
            f'\tstatic Speed {em["speed"]},\n'
            "\tstatic Variation 0.25,\n"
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
            f"\tTextureID {spark_tex_id},\n"
            "}\n"
        )
        text = text[:pp_m.start()] + em_block + f"PivotPoints {old_pp + 1} {{" + text[pp_m.end():]
        text = re.sub(
            r"(^PivotPoints\s+\d+\s*\{.*?)(^\})",
            rf"\1\t{{ 0, 0, {pz} }},\n\2",
            text,
            count=1,
            flags=re.MULTILINE | re.DOTALL,
        )

    mdl_path.write_text(text, encoding="utf-8")

    raw = mdl_path.read_text(encoding="utf-8")
    alpha_keys = spec["alpha"]
    lines = [f"\t\t\tAlpha {len(alpha_keys)} {{", "\t\t\t\tLinear,"]
    for ms, val in alpha_keys:
        lines.append(f"\t\t\t\t{int(ms)}: {val:g},")
    lines.append("\t\t\t}")
    alpha_block = "\n".join(lines)
    raw = re.sub(r"[ \t]*static Alpha [^,\n]+,", alpha_block, raw)
    mdl_path.write_text(raw, encoding="utf-8")


def render_previews(name, spec, preview_dir, all_verts):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 256
    scene.render.resolution_y = 256
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("PreviewWorld")
    world.use_nodes = False
    world.color = (0.0, 0.0, 0.0)
    scene.world = world
    scene.view_settings.view_transform = "Standard"

    cx, cy, cz, tz, tx = spec["cam"]
    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam = bpy.data.objects.new("PreviewCamera", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (cx, cy, cz)
    cam.rotation_euler = (Vector((tx, 0, tz)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam_data.type = "ORTHO"
    max_r = max(max(((x - tx) ** 2 + y ** 2) ** 0.5, abs(z - tz) * 0.9) for x, y, z in all_verts)
    cam_data.ortho_scale = max(62, max_r * 2.35)
    scene.camera = cam

    for tag, frame_no in zip(("birth", "peak", "after"), spec["preview_frames"]):
        scene.frame_set(frame_no)
        scene.render.filepath = str(preview_dir / f"{name}_{tag}.png")
        bpy.ops.render.render(write_still=True)

    scene.frame_set(spec["preview_frames"][1])
    scene.render.filepath = str(preview_dir / f"{name}.png")
    bpy.ops.render.render(write_still=True)


def main():
    for d in (ART / "models", ART / "mdl", ART / "previews"):
        d.mkdir(parents=True, exist_ok=True)

    for mdx_name in MODEL_MDXS:
        name = Path(mdx_name).stem
        spec = MODEL_SPECS[name]

        bpy.ops.wm.read_factory_settings(use_empty=True)
        addon_utils.enable("export_mdl", default_set=False, persistent=False)

        scene = bpy.context.scene
        scene.name = name
        scene.render.fps = 30
        scene.frame_set(0)

        bone_root = bpy.data.objects.new("Bone_Root", None)
        scene.collection.objects.link(bone_root)
        bone_layer = bpy.data.objects.new("Bone_Layer", None)
        scene.collection.objects.link(bone_layer)
        bone_layer.parent = bone_root

        tex_a = spec["tex_a"]
        tex_b = spec["tex_b"]
        png_a = ART / "textures" / "final" / (tex_a.rsplit("\\", 1)[-1].replace(".blp", ".png"))
        png_b = ART / "textures" / "final" / (tex_b.rsplit("\\", 1)[-1].replace(".blp", ".png"))
        mat_a = make_material(name + "_A", tex_a, png_a)
        mat_b = make_material(name + "_B", tex_b, png_b)

        g1, g2 = build_geometries(name)
        make_mesh(name + "_Main", g1, mat_a, bone_root)
        make_mesh(name + "_Accent", g2, mat_b, bone_layer)

        bpy.context.window_manager.mdl_sequence_refreshing = True
        for s_name, f0, f1, non_loop in spec["seqs"]:
            add_sequence(s_name, f0, f1, non_loop)
        bpy.context.window_manager.mdl_sequence_refreshing = False

        apply_blender_keys(bone_root, spec["bone_tracks"]["Bone_Root"])
        apply_blender_keys(bone_layer, spec["bone_tracks"]["Bone_Layer"])

        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(ART / "models" / f"{name}.blend"))
        blend1 = ART / "models" / f"{name}.blend1"
        if blend1.exists():
            blend1.unlink()

        triangles = sum(
            len(p.vertices) - 2
            for o in scene.objects
            if o.type == "MESH"
            for p in o.data.polygons
        )
        geosets = sum(1 for o in scene.objects if o.type == "MESH")
        assert triangles <= 500, (name, triangles)
        assert geosets <= 2, (name, geosets)
        print(f"[Elements] {name}: triangles={triangles}, geosets={geosets}")

        saved = {}
        for b in (bone_root, bone_layer):
            saved[b] = b.animation_data.action if b.animation_data else None
            if b.animation_data:
                b.animation_data.action = None
            b.location = (0.0, 0.0, 0.0)
            b.rotation_euler = (0.0, 0.0, 0.0)
            b.scale = (1.0, 1.0, 1.0)
        bpy.context.view_layer.update()

        mdl_path = ART / "mdl" / f"{name}.mdl"
        bpy.ops.export.mdl_exporter(filepath=str(mdl_path), global_scale=1.0, use_skinweights=False)

        for b, act in saved.items():
            if b.animation_data and act is not None:
                b.animation_data.action = act
        bpy.context.view_layer.update()

        patch_elements_mdl(mdl_path, spec)
        render_previews(name, spec, ART / "previews", g1[0] + g2[0])


if __name__ == "__main__":
    main()
