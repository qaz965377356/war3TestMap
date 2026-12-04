"""斗神·破军高动态特效模型构建脚本（Blender 3.4.1 + export_mdl 3.4）。

特性：
1. 每模型构建前强制 bpy.ops.wm.read_factory_settings(use_empty=True)，彻底隔离 Action 与骨骼命名。
2. 导出瞬间解绑 Action 并归零骨骼变换，禁止第 0 帧缩放污染静态几何与初始半径。
3. 双骨骼独立轨迹 + TextureAnims UV 流动 + ParticleEmitter2 火星迸射 + Layer Alpha 平滑淡入淡出。
4. 渲染每个模型 Birth / Peak / Afterglow 三帧用于动态演变目检。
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
from war3_art_lib import patch_mdl
from warlord_asset_manifest import ART, MODEL_MDXS

EMBER_TEX = r"warlord\textures\WarlordEmber.blp"

MODEL_SPECS = {
    "WarlordChargeAura": {
        "tex_a": r"warlord\textures\WarlordVortex.blp",
        "tex_b": r"warlord\textures\WarlordQuake.blp",
        "alpha": [(0, 0.0), (100, 0.95), (1700, 1.0), (1966, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1966, (0.0, -1.5, 0.0)),
        "seqs": [("Birth", 0, 10, True), ("Stand", 12, 50, False), ("Death", 52, 59, True)],
        "preview_frames": (2, 26, 54),
        "cam": (0, -320, 260, 0, 22),
        "emitter": {
            "name": "Ember_Charge",
            "rate": 24,
            "speed": -95,  # 负速向心聚拢（或向外微散）
            "lat": 55,
            "grav": -35,
            "life": 0.48,
            "w": 110,
            "l": 110,
            "c1": (1.0, 0.90, 0.45),
            "c2": (1.0, 0.42, 0.10),
            "c3": (0.55, 0.06, 0.02),
            "scale": (14, 18, 4),
        },
        "bone_tracks": {
            "Bone_Root": {
                "rot": [(0, 0, 0, 0), (400, 0, 0, 120), (1666, 0, 0, 480), (1966, 0, 0, 560)],
                "scl": [(0, 0.35), (333, 1.05), (900, 0.95), (1666, 1.08), (1966, 0.15)],
            },
            "Bone_Layer": {
                "rot": [(0, 0, 0, 0), (400, 0, 0, -160), (1666, 0, 0, -640), (1966, 0, 0, -760)],
                "scl": [(0, 1.25), (333, 0.92), (1000, 1.10), (1666, 0.85), (1966, 0.08)],
            },
        },
    },
    "WarlordChargePreview": {
        "tex_a": r"warlord\textures\WarlordFissure.blp",
        "tex_b": r"warlord\textures\WarlordFissure.blp",
        "alpha": [(0, 0.0), (100, 0.95), (1800, 1.0), (2066, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 2066, (0.0, -1.8, 0.0)),
        "seqs": [("Birth", 0, 8, True), ("Stand", 10, 54, False), ("Death", 56, 62, True)],
        "preview_frames": (2, 28, 57),
        "cam": (220, -480, 420, 14, 220),
        "emitter": None,
        "bone_tracks": {
            "Bone_Root": {
                "scl": [(0, 0.25), (266, 1.0), (1800, 1.0), (2066, 0.08)],
            },
            "Bone_Layer": {
                "scl": [(0, 0.50), (266, 1.04), (900, 0.96), (1800, 1.06), (2066, 0.10)],
                "trn": [(0, 0, 0, 0), (900, 14, 0, 0), (1800, 0, 0, 0), (2066, 0, 0, 0)],
            },
        },
    },
    "WarlordCleaveArc": {
        "tex_a": r"warlord\textures\WarlordSlash.blp",
        "tex_b": r"warlord\textures\WarlordSlash.blp",
        "alpha": [(0, 0.15), (66, 1.0), (366, 0.90), (633, 0.0)],
        "uv_scroll": (0, (-0.2, 0.0, 0.0), 633, (0.85, 0.0, 0.0)),
        "seqs": [("Birth", 0, 6, True), ("Stand", 7, 13, False), ("Death", 14, 19, True)],
        "preview_frames": (2, 7, 15),
        "cam": (40, -340, 290, 32, 40),
        "emitter": {
            "name": "Ember_Cleave",
            "rate": 68,
            "speed": 260,
            "lat": 32,
            "grav": -120,
            "life": 0.42,
            "w": 90,
            "l": 180,
            "c1": (1.0, 0.94, 0.62),
            "c2": (1.0, 0.48, 0.12),
            "c3": (0.45, 0.05, 0.01),
            "scale": (22, 16, 4),
        },
        "bone_tracks": {
            "Bone_Root": {
                # 巨斧猛劈过冲扫掠（-68° -> +46°）
                "rot": [(0, 0, 0, -68), (200, 0, 0, 38), (433, 0, 0, 48), (633, 0, 0, 56)],
                "scl": [(0, 0.55), (200, 1.18), (433, 1.08), (633, 0.25)],
            },
            "Bone_Layer": {
                # 外刃流光向前飞掠拉长
                "rot": [(0, 0, 0, -45), (200, 0, 0, 25), (633, 0, 0, 65)],
                "trn": [(0, 0, 0, 0), (200, 45, 0, 8), (633, 95, 0, 16)],
                "scl": [(0, 0.45), (200, 1.25), (633, 0.15)],
            },
        },
    },
    "WarlordQuakeRing": {
        "tex_a": r"warlord\textures\WarlordQuake.blp",
        "tex_b": r"warlord\textures\WarlordFissure.blp",
        "alpha": [(0, 0.25), (66, 1.0), (566, 0.85), (866, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 866, (0.0, 0.65, 0.0)),
        "seqs": [("Birth", 0, 7, True), ("Stand", 8, 17, False), ("Death", 18, 26, True)],
        "preview_frames": (2, 10, 19),
        "cam": (0, -420, 320, 28, 0),
        "emitter": {
            "name": "Ember_Quake",
            "rate": 58,
            "speed": 210,
            "lat": 52,
            "grav": -260,
            "life": 0.46,
            "w": 160,
            "l": 160,
            "c1": (1.0, 0.88, 0.46),
            "c2": (1.0, 0.36, 0.08),
            "c3": (0.35, 0.05, 0.02),
            "scale": (20, 14, 4),
        },
        "bone_tracks": {
            "Bone_Root": {
                "scl": [(0, 0.22), (233, 1.12), (566, 1.06), (866, 1.20)],
                "rot": [(0, 0, 0, 0), (233, 0, 0, 18), (866, 0, 0, 45)],
            },
            "Bone_Layer": {
                # 8 根裂地尖刺猛然冲起后下沉碎裂
                "trn": [(0, 0, 0, -55), (200, 0, 0, 22), (566, 0, 0, 0), (866, 0, 0, -68)],
                "scl": [(0, 0.35), (200, 1.18), (566, 1.0), (866, 0.15)],
            },
        },
    },
    "WarlordCataclysm": {
        "tex_a": r"warlord\textures\WarlordFissure.blp",
        "tex_b": r"warlord\textures\WarlordSlash.blp",
        "alpha": [(0, 0.20), (66, 1.0), (766, 0.90), (1100, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1100, (0.0, -1.6, 0.0)),
        "seqs": [("Birth", 0, 8, True), ("Stand", 9, 23, False), ("Death", 24, 33, True)],
        "preview_frames": (3, 14, 26),
        "cam": (0, -450, 340, 48, 0),
        "emitter": {
            "name": "Ember_Cataclysm",
            "rate": 85,
            "speed": 310,
            "lat": 42,
            "grav": -220,
            "life": 0.55,
            "w": 170,
            "l": 170,
            "c1": (1.0, 0.95, 0.58),
            "c2": (1.0, 0.40, 0.08),
            "c3": (0.40, 0.04, 0.01),
            "scale": (26, 20, 5),
        },
        "bone_tracks": {
            "Bone_Root": {
                "scl": [(0, 0.24), (266, 1.16), (766, 1.05), (1100, 0.12)],
                "rot": [(0, 0, 0, 0), (766, 0, 0, 32), (1100, 0, 0, 54)],
            },
            "Bone_Layer": {
                # 熔岩刃柱喷涌冲天再收回大地
                "trn": [(0, 0, 0, -80), (233, 0, 0, 34), (766, 0, 0, 8), (1100, 0, 0, -90)],
                "scl": [(0, 0.30), (233, 1.24), (766, 1.02), (1100, 0.12)],
                "rot": [(0, 0, 0, -25), (233, 0, 0, 12), (1100, 0, 0, 68)],
            },
        },
    },
    "WarlordBloodAura": {
        "tex_a": r"warlord\textures\WarlordVortex.blp",
        "tex_b": r"warlord\textures\WarlordSlash.blp",
        "alpha": [(0, 0.0), (133, 0.95), (1600, 0.95), (1866, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1866, (1.2, 0.0, 0.0)),
        "seqs": [("Birth", 0, 8, True), ("Stand", 10, 48, False), ("Death", 50, 56, True)],
        "preview_frames": (2, 26, 51),
        "cam": (0, -320, 240, 44, 0),
        "emitter": {
            "name": "Ember_BloodAura",
            "rate": 18,
            "speed": 135,
            "lat": 26,
            "grav": 45,
            "life": 0.65,
            "w": 95,
            "l": 95,
            "c1": (1.0, 0.55, 0.30),
            "c2": (0.95, 0.14, 0.08),
            "c3": (0.35, 0.02, 0.02),
            "scale": (14, 10, 3),
        },
        "bone_tracks": {
            "Bone_Root": {
                "rot": [(0, 0, 0, 0), (333, 0, 0, 80), (1600, 0, 0, 440), (1866, 0, 0, 520)],
                "scl": [(0, 0.30), (266, 1.06), (933, 0.94), (1600, 1.04), (1866, 0.12)],
            },
            "Bone_Layer": {
                "rot": [(0, 0, 0, 0), (333, 0, 0, -100), (1600, 0, 0, -460), (1866, 0, 0, -560)],
                "trn": [(0, 0, 0, 0), (933, 0, 0, 14), (1600, 0, 0, 0), (1866, 0, 0, 0)],
                "scl": [(0, 0.35), (266, 1.0), (1600, 1.0), (1866, 0.12)],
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
    emission.inputs["Strength"].default_value = 1.25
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


def ring_disc(segs, r_in, r_out, z=14, tilt_z=0.0):
    verts, faces, face_uvs = [], [], []
    for i in range(segs):
        a0 = i * math.tau / segs
        a1 = (i + 1) * math.tau / segs
        u0, u1 = i / segs, (i + 1) / segs
        base = len(verts)
        verts.extend([
            (r_in * math.cos(a0), r_in * math.sin(a0), z),
            (r_out * math.cos(a0), r_out * math.sin(a0), z + tilt_z),
            (r_out * math.cos(a1), r_out * math.sin(a1), z + tilt_z),
            (r_in * math.cos(a1), r_in * math.sin(a1), z),
        ])
        faces.append((base, base + 1, base + 2, base + 3))
        face_uvs.append(((u0, 0.02), (u0, 0.98), (u1, 0.98), (u1, 0.02)))
    return verts, faces, face_uvs


def planar_ring(segs, r_in, r_out, z=14, uv_r=220):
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


def slash_arc(segs, r_in, r_out, ang_start_deg, ang_end_deg, z_start, z_end, roll_z=18.0):
    """生成带局部流光 UV（u 沿弧长 0->1，v 沿刀宽 0->1）的三维倾斜斩弧。"""
    verts, faces, face_uvs = [], [], []
    for i in range(segs + 1):
        t = i / segs
        ang = math.radians(ang_start_deg + (ang_end_deg - ang_start_deg) * t)
        z = z_start + (z_end - z_start) * t
        # 弧面随挥动中段微翘
        outer_z = z + roll_z * math.sin(t * math.pi)
        verts.append((r_in * math.cos(ang), r_in * math.sin(ang), z))
        verts.append((r_out * math.cos(ang), r_out * math.sin(ang), outer_z))
    for i in range(segs):
        b = i * 2
        u0, u1 = i / segs, (i + 1) / segs
        faces.append((b, b + 1, b + 3, b + 2))
        # WarlordSlash 纹理 y=0 在顶部（v=1 为外刃锋芒）
        face_uvs.append(((u0, 0.04), (u0, 0.96), (u1, 0.96), (u1, 0.04)))
    return verts, faces, face_uvs


def corridor_strip(x0, x1, half_w, z=15, segs=6):
    """沿着 +X 方向延展的地面裂地矩形带（uv: u 沿宽度 0..1, v 沿长度 0..1）。"""
    verts, faces, face_uvs = [], [], []
    for i in range(segs + 1):
        t = i / segs
        x = x0 + (x1 - x0) * t
        # 前端略收尖增强破阵锋芒感
        w = half_w * (1.0 - 0.12 * (t ** 2))
        verts.append((x, -w, z))
        verts.append((x, w, z))
    for i in range(segs):
        b = i * 2
        v0, v1 = i / segs, (i + 1) / segs
        faces.append((b, b + 1, b + 3, b + 2))
        face_uvs.append(((0.02, v0), (0.98, v0), (0.98, v1), (0.02, v1)))
    return verts, faces, face_uvs


def spike_ring(count, dist, width, height, tilt_out=22.0, z_base=8.0):
    """生成带局部立面 UV 的破土焰刺环（底座 v=0 -> 尖端 v=1）。"""
    verts, faces, face_uvs = [], [], []
    for i in range(count):
        ang = i * math.tau / count
        ca, sa = math.cos(ang), math.sin(ang)
        tx, ty = -sa, ca
        cx, cy = dist * ca, dist * sa
        tip = (cx + tilt_out * ca, cy + tilt_out * sa, z_base + height)
        l = (cx - tx * width * 0.5, cy - ty * width * 0.5, z_base)
        r = (cx + tx * width * 0.5, cy + ty * width * 0.5, z_base)
        b_in = (cx - ca * width * 0.35, cy - sa * width * 0.35, z_base)
        b = len(verts)
        verts.extend([tip, l, r, b_in])
        faces.extend([(b, b + 1, b + 2), (b, b + 2, b + 3), (b, b + 3, b + 1)])
        uv_tri = ((0.5, 0.96), (0.12, 0.05), (0.88, 0.05))
        face_uvs.extend([uv_tri, uv_tri, uv_tri])
    return verts, faces, face_uvs


def build_geometries(name):
    if name == "WarlordChargeAura":
        g1 = combine(
            planar_ring(24, 34, 128, z=15, uv_r=132),
            ring_disc(16, 46, 108, z=32, tilt_z=26),
        )
        g2 = combine(
            planar_ring(20, 62, 148, z=16, uv_r=154),
            spike_ring(6, 78, 22, 68, tilt_out=-18, z_base=14),
        )
        return g1, g2

    if name == "WarlordChargePreview":
        g1 = corridor_strip(-20, 420, 118, z=14, segs=6)
        g2 = corridor_strip(20, 390, 68, z=18, segs=5)
        return g1, g2

    if name == "WarlordCleaveArc":
        g1 = combine(
            slash_arc(18, 66, 204, -85, 78, 24, 52, roll_z=28),
            slash_arc(14, 92, 185, -65, 65, 42, 18, roll_z=-14),
        )
        g2 = slash_arc(16, 118, 232, -72, 72, 32, 38, roll_z=16)
        return g1, g2

    if name == "WarlordQuakeRing":
        g1 = combine(
            planar_ring(28, 80, 240, z=14, uv_r=248),
            planar_ring(20, 32, 130, z=17, uv_r=248),
        )
        g2 = combine(
            spike_ring(8, 148, 36, 115, tilt_out=42, z_base=10),
            spike_ring(4, 72, 28, 86, tilt_out=18, z_base=12),
        )
        return g1, g2

    if name == "WarlordCataclysm":
        # 十字地裂大底盘 + 上冲熔岩焰柱与破阵刃柱
        g1 = combine(
            corridor_strip(-220, 220, 125, z=14, segs=6),
            corridor_strip(-180, 180, 95, z=16, segs=5),
        )
        # 交叉十字第二条旋转 90°
        cross_v, cross_f, cross_u = corridor_strip(-190, 190, 105, z=15, segs=5)
        rot_v = [(-y, x, z) for (x, y, z) in cross_v]
        g1 = combine(g1, (rot_v, cross_f, cross_u))
        g2 = combine(
            spike_ring(8, 120, 44, 165, tilt_out=38, z_base=10),
            slash_arc(14, 72, 200, -140, 140, 38, 92, roll_z=22),
        )
        return g1, g2

    if name == "WarlordBloodAura":
        g1 = combine(
            planar_ring(24, 38, 134, z=14, uv_r=140),
            ring_disc(18, 52, 98, z=28, tilt_z=48),
        )
        g2 = combine(
            slash_arc(16, 62, 122, -160, 160, 26, 76, roll_z=18),
            spike_ring(6, 84, 24, 78, tilt_out=-10, z_base=14),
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
            # MDL Quaternion 顺序为 { x, y, z, w }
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


def patch_warlord_mdl(mdl_path: Path, spec: dict):
    """在基础 MDL 上注入独立双骨骼轨道、UV 流动 TextureAnims 与 ParticleEmitter2 火星粒子。"""
    text = mdl_path.read_text(encoding="utf-8")

    # 1) 注入每根骨骼独立的 Translation/Rotation/Scaling（彻底规避 export_mdl Action 串台）
    for bone_name, tspec in spec["bone_tracks"].items():
        m = re.search(rf'(Bone\s+"{re.escape(bone_name)}"\s*\{{)(.*?)(^\}})', text, flags=re.MULTILINE | re.DOTALL)
        if not m:
            raise ValueError(f"{mdl_path.name}: 未找到 {bone_name}")
        header = m.group(1)
        body = m.group(2)
        # 提取 ObjectId / GeosetId / GeosetAnimId 等元信息行，丢弃旧关键帧块
        meta_lines = []
        for line in body.splitlines():
            st = line.strip()
            if st.startswith(("ObjectId", "Parent", "GeosetId", "GeosetAnimId")):
                meta_lines.append("\t" + st)
        new_body = "\n" + "\n".join(meta_lines) + "\n" + fmt_bone_tracks_mdl(tspec) + "\n"
        text = text[:m.start()] + header + new_body + m.group(3) + text[m.end():]

    # 2) TextureAnims（UV 流动）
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
    # 挂到前 2 个 Layer（每个 Material 的 Layer）
    text = re.sub(r"(static TextureID \d+,)", r"\1\n\t\t\tTVertexAnimId 0,", text)

    # 3) ParticleEmitter2（高能火花迸射）
    em = spec.get("emitter")
    if em is not None:
        # 把 Ember 贴图追加进 Textures 列表
        tex_m = re.search(r"Textures\s+(\d+)\s*\{", text)
        if not tex_m:
            raise ValueError(f"{mdl_path.name}: 找不到 Textures 块")
        old_tex_count = int(tex_m.group(1))
        ember_tex_id = old_tex_count
        text = text[:tex_m.start()] + f"Textures {old_tex_count + 1} {{" + text[tex_m.end():]
        # 在 TextureAnims 前插入新 Bitmap
        ember_escaped = EMBER_TEX.replace("\\", "\\\\")
        text = re.sub(
            r"(\n\}\nTextureAnims)",
            f"\n\tBitmap {{\n\t\tImage \"{ember_escaped}\",\n\t\tWrapHeight,\n\t\tWrapWidth,\n\t}}\n}}\nTextureAnims",
            text,
            count=1,
        )
        # 先更新 Model 块 NumParticleEmitters2，再查找 PivotPoints 位置（避免下标错位）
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
            f"\tTextureID {ember_tex_id},\n"
            "}\n"
        )
        text = text[:pp_m.start()] + em_block + f"PivotPoints {old_pp + 1} {{" + text[pp_m.end():]
        text = re.sub(
            r"(^PivotPoints\s+\d+\s*\{.*?)(^\})",
            r"\1\t{ 0, 0, 24 },\n\2",
            text,
            count=1,
            flags=re.MULTILINE | re.DOTALL,
        )

    mdl_path.write_text(text, encoding="utf-8")

    # 4) 给所有 Layer 注入 Alpha 淡入淡出（逐 Material 处理）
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
    scene.render.resolution_x = 384
    scene.render.resolution_y = 384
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
    max_r = max(max(((x - tx) ** 2 + y ** 2) ** 0.5, abs(z) * 0.75) for x, y, z in all_verts)
    cam_data.ortho_scale = max(140, max_r * 2.30)
    scene.camera = cam

    for tag, frame_no in zip(("birth", "peak", "after"), spec["preview_frames"]):
        scene.frame_set(frame_no)
        scene.render.filepath = str(preview_dir / f"{name}_{tag}.png")
        bpy.ops.render.render(write_still=True)

    # 峰值帧同时作为主预览图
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
        print(f"[Warlord] {name}: triangles={triangles}, geosets={geosets}")

        # 解绑 Action 并归零骨骼后导出 MDL（防止第 0 帧缩放烘焙进顶点）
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

        patch_warlord_mdl(mdl_path, spec)
        render_previews(name, spec, ART / "previews", g1[0] + g2[0])


if __name__ == "__main__":
    main()
