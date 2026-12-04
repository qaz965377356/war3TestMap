"""炽焰龙裔·赤龙骑士高动态特效模型构建脚本（Blender 3.4.1 + export_mdl 3.4）。

特性：
1. 每模型构建前强制 bpy.ops.wm.read_factory_settings(use_empty=True)，隔离 Action 与骨骼命名。
2. 导出瞬间解绑 Action 并归零骨骼变换，防止第 0 帧缩放烘焙进静态几何与初始半径。
3. 双骨骼独立轨迹 + TextureAnims UV 流动 + ParticleEmitter2 龙焰火星 + Layer Alpha 淡入淡出。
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
from dragonknight_asset_manifest import ART, MODEL_MDXS

EMBER_TEX = r"dragonknight\textures\DragonEmber.blp"

MODEL_SPECS = {
    "DragonTransformBurst": {
        "tex_a": r"dragonknight\textures\DragonMeteorCore.blp",
        "tex_b": r"dragonknight\textures\DragonFlameSlash.blp",
        "alpha": [(0, 0.25), (66, 1.0), (533, 0.88), (833, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 833, (0.85, 0.60, 0.0)),
        "seqs": [("Birth", 0, 7, True), ("Stand", 8, 17, False), ("Death", 18, 25, True)],
        "preview_frames": (2, 10, 19),
        "cam": (0, -400, 300, 36, 0),
        "emitter": {
            "name": "Ember_Transform",
            "rate": 64,
            "speed": 230,
            "lat": 48,
            "grav": -140,
            "life": 0.48,
            "w": 130,
            "l": 130,
            "c1": (1.0, 0.94, 0.56),
            "c2": (1.0, 0.46, 0.10),
            "c3": (0.45, 0.06, 0.02),
            "scale": (22, 16, 4),
        },
        "bone_tracks": {
            "Bone_Root": {
                "scl": [(0, 0.24), (200, 1.15), (533, 1.05), (833, 1.25)],
                "rot": [(0, 0, 0, 0), (200, 0, 0, 40), (833, 0, 0, 140)],
            },
            "Bone_Layer": {
                "trn": [(0, 0, 0, -25), (200, 0, 0, 38), (533, 0, 0, 18), (833, 0, 0, -35)],
                "scl": [(0, 0.35), (200, 1.22), (833, 0.15)],
                "rot": [(0, 0, 0, -20), (200, 0, 0, -90), (833, 0, 0, -220)],
            },
        },
    },
    "DragonLanceThrust": {
        "tex_a": r"dragonknight\textures\DragonBreathStream.blp",
        "tex_b": r"dragonknight\textures\DragonFlameSlash.blp",
        "alpha": [(0, 0.20), (66, 1.0), (366, 0.90), (633, 0.0)],
        "uv_scroll": (0, (0.0, -0.3, 0.0), 633, (0.0, 1.4, 0.0)),
        "seqs": [("Birth", 0, 6, True), ("Stand", 7, 13, False), ("Death", 14, 19, True)],
        "preview_frames": (2, 7, 15),
        "cam": (110, -340, 260, 22, 110),
        "emitter": {
            "name": "Ember_Lance",
            "rate": 52,
            "speed": 260,
            "lat": 24,
            "grav": -80,
            "life": 0.40,
            "w": 75,
            "l": 160,
            "c1": (1.0, 0.96, 0.68),
            "c2": (1.0, 0.56, 0.14),
            "c3": (0.48, 0.08, 0.02),
            "scale": (18, 14, 4),
        },
        "bone_tracks": {
            "Bone_Root": {
                "trn": [(0, -45, 0, 0), (166, 55, 0, 0), (433, 85, 0, 0), (633, 105, 0, 0)],
                "scl": [(0, 0.45), (166, 1.15), (433, 1.0), (633, 0.18)],
            },
            "Bone_Layer": {
                "rot": [(0, 0, 0, -30), (166, 0, 0, 12), (633, 0, 0, 48)],
                "trn": [(0, 0, 0, 0), (166, 42, 0, 6), (633, 88, 0, 12)],
                "scl": [(0, 0.40), (166, 1.20), (633, 0.15)],
            },
        },
    },
    "DragonBreathCone": {
        "tex_a": r"dragonknight\textures\DragonBreathStream.blp",
        "tex_b": r"dragonknight\textures\DragonFlameSlash.blp",
        "alpha": [(0, 0.20), (66, 1.0), (500, 0.88), (766, 0.0)],
        "uv_scroll": (0, (0.0, -0.2, 0.0), 766, (0.0, 1.8, 0.0)),
        "seqs": [("Birth", 0, 7, True), ("Stand", 8, 16, False), ("Death", 17, 23, True)],
        "preview_frames": (2, 9, 18),
        "cam": (220, -480, 380, 26, 220),
        "emitter": {
            "name": "Ember_Breath",
            "rate": 72,
            "speed": 300,
            "lat": 36,
            "grav": -90,
            "life": 0.45,
            "w": 140,
            "l": 200,
            "c1": (1.0, 0.94, 0.60),
            "c2": (1.0, 0.44, 0.08),
            "c3": (0.42, 0.05, 0.02),
            "scale": (22, 16, 4),
        },
        "bone_tracks": {
            "Bone_Root": {
                "scl": [(0, 0.28), (200, 1.08), (500, 1.04), (766, 0.15)],
                "trn": [(0, -25, 0, 0), (200, 18, 0, 0), (766, 45, 0, 0)],
            },
            "Bone_Layer": {
                "scl": [(0, 0.35), (200, 1.18), (500, 1.10), (766, 0.18)],
                "trn": [(0, 0, 0, 0), (200, 48, 0, 12), (766, 96, 0, 24)],
            },
        },
    },
    "DragonMeteorStrike": {
        "tex_a": r"dragonknight\textures\DragonMeteorCore.blp",
        "tex_b": r"dragonknight\textures\DragonBreathStream.blp",
        "alpha": [(0, 0.25), (66, 1.0), (566, 0.86), (866, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 866, (0.0, 0.95, 0.0)),
        "seqs": [("Birth", 0, 7, True), ("Stand", 8, 17, False), ("Death", 18, 26, True)],
        "preview_frames": (2, 10, 19),
        "cam": (0, -420, 320, 34, 0),
        "emitter": {
            "name": "Ember_Meteor",
            "rate": 62,
            "speed": 220,
            "lat": 52,
            "grav": -240,
            "life": 0.46,
            "w": 150,
            "l": 150,
            "c1": (1.0, 0.92, 0.50),
            "c2": (1.0, 0.42, 0.08),
            "c3": (0.40, 0.05, 0.02),
            "scale": (20, 14, 4),
        },
        "bone_tracks": {
            "Bone_Root": {
                "scl": [(0, 0.25), (233, 1.12), (566, 1.04), (866, 1.18)],
                "rot": [(0, 0, 0, 0), (233, 0, 0, 28), (866, 0, 0, 72)],
            },
            "Bone_Layer": {
                "trn": [(0, 0, 0, 220), (200, 0, 0, 16), (566, 0, 0, 4), (866, 0, 0, -48)],
                "scl": [(0, 0.65), (200, 1.24), (566, 0.95), (866, 0.14)],
            },
        },
    },
    "DragonDomainAura": {
        "tex_a": r"dragonknight\textures\DragonRuneAura.blp",
        "tex_b": r"dragonknight\textures\DragonFlameSlash.blp",
        "alpha": [(0, 0.0), (133, 0.96), (1600, 0.96), (1866, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1866, (1.1, 0.0, 0.0)),
        "seqs": [("Birth", 0, 8, True), ("Stand", 10, 48, False), ("Death", 50, 56, True)],
        "preview_frames": (2, 26, 51),
        "cam": (0, -340, 260, 42, 0),
        "emitter": {
            "name": "Ember_Domain",
            "rate": 22,
            "speed": 125,
            "lat": 28,
            "grav": 52,
            "life": 0.62,
            "w": 115,
            "l": 115,
            "c1": (1.0, 0.88, 0.44),
            "c2": (1.0, 0.42, 0.10),
            "c3": (0.42, 0.06, 0.02),
            "scale": (15, 11, 3),
        },
        "bone_tracks": {
            "Bone_Root": {
                "rot": [(0, 0, 0, 0), (333, 0, 0, 75), (1600, 0, 0, 420), (1866, 0, 0, 500)],
                "scl": [(0, 0.30), (266, 1.06), (933, 0.96), (1600, 1.05), (1866, 0.12)],
            },
            "Bone_Layer": {
                "rot": [(0, 0, 0, 0), (333, 0, 0, -95), (1600, 0, 0, -450), (1866, 0, 0, -540)],
                "trn": [(0, 0, 0, 0), (933, 0, 0, 16), (1600, 0, 0, 0), (1866, 0, 0, 0)],
                "scl": [(0, 0.35), (266, 1.0), (1600, 1.0), (1866, 0.12)],
            },
        },
    },
    "DragonCataclysm": {
        "tex_a": r"dragonknight\textures\DragonMeteorCore.blp",
        "tex_b": r"dragonknight\textures\DragonBreathStream.blp",
        "alpha": [(0, 0.22), (66, 1.0), (766, 0.90), (1100, 0.0)],
        "uv_scroll": (0, (0.0, 0.0, 0.0), 1100, (0.0, -1.6, 0.0)),
        "seqs": [("Birth", 0, 8, True), ("Stand", 9, 23, False), ("Death", 24, 33, True)],
        "preview_frames": (3, 14, 26),
        "cam": (0, -460, 350, 52, 0),
        "emitter": {
            "name": "Ember_DragonCataclysm",
            "rate": 86,
            "speed": 310,
            "lat": 44,
            "grav": -190,
            "life": 0.56,
            "w": 180,
            "l": 180,
            "c1": (1.0, 0.95, 0.58),
            "c2": (1.0, 0.44, 0.08),
            "c3": (0.42, 0.05, 0.02),
            "scale": (26, 20, 5),
        },
        "bone_tracks": {
            "Bone_Root": {
                "scl": [(0, 0.24), (266, 1.15), (766, 1.05), (1100, 0.12)],
                "rot": [(0, 0, 0, 0), (766, 0, 0, 36), (1100, 0, 0, 62)],
            },
            "Bone_Layer": {
                "trn": [(0, 0, 0, -78), (233, 0, 0, 38), (766, 0, 0, 12), (1100, 0, 0, -88)],
                "scl": [(0, 0.30), (233, 1.24), (766, 1.04), (1100, 0.14)],
                "rot": [(0, 0, 0, -24), (233, 0, 0, 14), (1100, 0, 0, 72)],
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
    verts, faces, face_uvs = [], [], []
    for i in range(segs + 1):
        t = i / segs
        ang = math.radians(ang_start_deg + (ang_end_deg - ang_start_deg) * t)
        z = z_start + (z_end - z_start) * t
        outer_z = z + roll_z * math.sin(t * math.pi)
        verts.append((r_in * math.cos(ang), r_in * math.sin(ang), z))
        verts.append((r_out * math.cos(ang), r_out * math.sin(ang), outer_z))
    for i in range(segs):
        b = i * 2
        u0, u1 = i / segs, (i + 1) / segs
        faces.append((b, b + 1, b + 3, b + 2))
        face_uvs.append(((u0, 0.04), (u0, 0.96), (u1, 0.96), (u1, 0.04)))
    return verts, faces, face_uvs


def cone_strip(x0, x1, w0, w1, z0=16, z1=28, segs=6):
    """沿着 +X 方向扩散的扇形/锥形流束（uv: u 沿宽, v 沿长度）。"""
    verts, faces, face_uvs = [], [], []
    for i in range(segs + 1):
        t = i / segs
        x = x0 + (x1 - x0) * t
        w = w0 + (w1 - w0) * t
        z = z0 + (z1 - z0) * t
        verts.append((x, -w, z))
        verts.append((x, w, z))
    for i in range(segs):
        b = i * 2
        v0, v1 = i / segs, (i + 1) / segs
        faces.append((b, b + 1, b + 3, b + 2))
        face_uvs.append(((0.02, v0), (0.98, v0), (0.98, v1), (0.02, v1)))
    return verts, faces, face_uvs


def spike_ring(count, dist, width, height, tilt_out=22.0, z_base=8.0):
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
    if name == "DragonTransformBurst":
        g1 = combine(
            planar_ring(24, 52, 210, z=14, uv_r=218),
            ring_disc(16, 48, 138, z=22, tilt_z=46),
        )
        g2 = combine(
            slash_arc(16, 60, 182, -165, 165, 28, 86, roll_z=24),
            spike_ring(6, 110, 28, 110, tilt_out=36, z_base=10),
        )
        return g1, g2

    if name == "DragonLanceThrust":
        g1 = combine(
            cone_strip(-20, 230, 24, 64, z0=38, z1=44, segs=6),
            cone_strip(20, 250, 12, 34, z0=44, z1=52, segs=5),
        )
        g2 = combine(
            slash_arc(14, 58, 154, -55, 55, 36, 48, roll_z=18),
            ring_disc(12, 18, 68, z=36, tilt_z=18),
        )
        return g1, g2

    if name == "DragonBreathCone":
        g1 = combine(
            cone_strip(0, 440, 36, 170, z0=24, z1=28, segs=7),
            cone_strip(40, 420, 18, 110, z0=42, z1=58, segs=6),
        )
        g2 = combine(
            slash_arc(16, 120, 340, -32, 32, 22, 32, roll_z=18),
            slash_arc(14, 180, 410, -28, 28, 34, 44, roll_z=14),
        )
        return g1, g2

    if name == "DragonMeteorStrike":
        g1 = combine(
            planar_ring(26, 62, 230, z=14, uv_r=238),
            planar_ring(18, 24, 125, z=17, uv_r=238),
        )
        g2 = combine(
            spike_ring(8, 132, 36, 128, tilt_out=38, z_base=10),
            cone_strip(-30, 30, 46, 46, z0=20, z1=140, segs=4),
        )
        return g1, g2

    if name == "DragonDomainAura":
        g1 = combine(
            planar_ring(24, 54, 168, z=14, uv_r=174),
            ring_disc(18, 64, 118, z=26, tilt_z=38),
        )
        g2 = combine(
            slash_arc(16, 72, 146, -155, 155, 24, 72, roll_z=20),
            spike_ring(6, 98, 24, 82, tilt_out=-12, z_base=14),
        )
        return g1, g2

    if name == "DragonCataclysm":
        g1 = combine(
            planar_ring(28, 70, 260, z=14, uv_r=268),
            planar_ring(20, 26, 140, z=18, uv_r=268),
        )
        g2 = combine(
            spike_ring(8, 136, 42, 178, tilt_out=36, z_base=10),
            slash_arc(14, 76, 204, -140, 140, 40, 96, roll_z=22),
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


def patch_dragonknight_mdl(mdl_path: Path, spec: dict):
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
        ember_tex_id = old_tex_count
        text = text[:tex_m.start()] + f"Textures {old_tex_count + 1} {{" + text[tex_m.end():]
        ember_escaped = EMBER_TEX.replace("\\", "\\\\")
        text = re.sub(
            r"(\n\}\nTextureAnims)",
            f"\n\tBitmap {{\n\t\tImage \"{ember_escaped}\",\n\t\tWrapHeight,\n\t\tWrapWidth,\n\t}}\n}}\nTextureAnims",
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
        print(f"[DragonKnight] {name}: triangles={triangles}, geosets={geosets}")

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

        patch_dragonknight_mdl(mdl_path, spec)
        render_previews(name, spec, ART / "previews", g1[0] + g2[0])


if __name__ == "__main__":
    main()
