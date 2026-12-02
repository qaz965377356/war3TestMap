import math
import sys
from pathlib import Path

import addon_utils
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "docs" / "py"))
from vela_asset_manifest import ART, MODEL_MDXS
from war3_art_lib import hex_to_unit_rgb, patch_mdl

TEXTURES = {
    "VelaOrbFire": r"vela\textures\VelaOrb.blp",
    "VelaOrbFrost": r"vela\textures\VelaOrb.blp",
    "VelaOrbThunder": r"vela\textures\VelaOrb.blp",
    "VelaRuneRing": r"vela\textures\VelaRunes.blp",
    "VelaNovaRing": r"vela\textures\VelaNova.blp",
    "VelaPrismArray": r"vela\textures\VelaPrism.blp",
    "VelaBloomFire": r"vela\textures\VelaBloomFire.blp",
    "VelaBloomFrost": r"vela\textures\VelaBloomFrost.blp",
    "VelaBloomThunder": r"vela\textures\VelaBloomThunder.blp",
}
UV_RADII = {
    "VelaOrbFire": 44,
    "VelaOrbFrost": 44,
    "VelaOrbThunder": 44,
    "VelaRuneRing": 169,
    "VelaNovaRing": 217,
    "VelaPrismArray": 229,
}
GEOSET_COLORS = {
    "VelaOrbFire": hex_to_unit_rgb("#FF6B4A"),
    "VelaOrbFrost": hex_to_unit_rgb("#5CE1E6"),
    "VelaOrbThunder": hex_to_unit_rgb("#C084FC"),
}
ALPHA_TIMINGS = {
    "VelaOrbFire": [(0, 0.0), (66, 1.0), (2000, 1.0), (2266, 0.0)],
    "VelaOrbFrost": [(0, 0.0), (66, 1.0), (2000, 1.0), (2266, 0.0)],
    "VelaOrbThunder": [(0, 0.0), (66, 1.0), (2000, 1.0), (2266, 0.0)],
    "VelaRuneRing": [(0, 0.0), (100, 1.0), (1333, 1.0), (1600, 0.0)],
    "VelaNovaRing": [(0, 0.2), (66, 1.0), (400, 1.0), (600, 0.0)],
    "VelaPrismArray": [(0, 0.0), (100, 1.0), (2133, 1.0), (2400, 0.0)],
    "VelaBloomFire": [(0, 0.0), (66, 1.0), (533, 1.0), (733, 0.0)],
    "VelaBloomFrost": [(0, 0.0), (66, 1.0), (533, 1.0), (733, 0.0)],
    "VelaBloomThunder": [(0, 0.0), (66, 1.0), (533, 1.0), (733, 0.0)],
}


def make_material(name, game_texture, preview_png, tint_rgb=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.blend_method = "BLEND"
    mat.show_transparent_back = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    output = nodes.new("ShaderNodeOutputMaterial")
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Strength"].default_value = 1.1
    transparent = nodes.new("ShaderNodeBsdfTransparent")
    add_shader = nodes.new("ShaderNodeAddShader")
    image = nodes.new("ShaderNodeTexImage")
    image.image = bpy.data.images.load(str(preview_png), check_existing=True)

    if tint_rgb is not None:
        mul = nodes.new("ShaderNodeMixRGB")
        mul.blend_type = "MULTIPLY"
        mul.inputs["Fac"].default_value = 1.0
        mul.inputs["Color2"].default_value = (tint_rgb[0], tint_rgb[1], tint_rgb[2], 1.0)
        mat.node_tree.links.new(image.outputs["Color"], mul.inputs["Color1"])
        mat.node_tree.links.new(mul.outputs["Color"], emission.inputs["Color"])
    else:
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


def mesh_object(name, verts, faces, face_uvs, material, bone):
    mesh = bpy.data.meshes.new(name + "Mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = bone
    obj.data.materials.append(material)
    uv = mesh.uv_layers.new(name="UVMap")
    for poly_idx, poly in enumerate(mesh.polygons):
        p_uvs = face_uvs[poly_idx]
        for corner_idx, loop_idx in enumerate(poly.loop_indices):
            uv.data[loop_idx].uv = p_uvs[corner_idx]
    return obj


def add_sequence(name, start, end, non_looping):
    bpy.context.scene.timeline_markers.new(name, frame=start)
    bpy.context.scene.timeline_markers.new(name, frame=end)
    seq = bpy.context.scene.war3_mdl_sequences.mdl_sequences.add()
    seq.name = name
    seq.seq_name = name
    seq.non_looping = non_looping


def render_preview(name, preview_dir, verts):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("PreviewWorld")
    world.use_nodes = False
    world.color = (0.0, 0.0, 0.0)
    scene.world = world
    scene.view_settings.view_transform = "Standard"

    camera_data = bpy.data.cameras.new("PreviewCamera")
    camera = bpy.data.objects.new("PreviewCamera", camera_data)
    scene.collection.objects.link(camera)
    target_z = 38 if name.startswith("VelaBloom") else (12 if name.endswith(("Ring", "Array")) else 0)
    camera.location = (0, -400, 350 + target_z)
    camera.rotation_euler = (Vector((0, 0, target_z)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera_data.type = "ORTHO"
    max_radius = max(max((x * x + y * y) ** 0.5, abs(z) * 0.75) for x, y, z in verts)
    camera_data.ortho_scale = max(105, max_radius * 2.35)
    scene.camera = camera

    if name == "VelaNovaRing":
        scene.frame_set(3)
    elif name.startswith("VelaBloom"):
        scene.frame_set(4)
    else:
        scene.frame_set(24)

    scene.render.filepath = str(preview_dir / f"{name}.png")
    bpy.ops.render.render(write_still=True)


def export_model(name, source_dir, mdl_dir, bone):
    bpy.context.scene.render.fps = 30
    bpy.context.preferences.filepaths.save_version = 0
    blend_path = source_dir / f"{name}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
    blend1 = source_dir / f"{name}.blend1"
    if blend1.exists():
        blend1.unlink()

    triangles = sum(
        len(p.vertices) - 2
        for obj in bpy.context.scene.objects
        if obj.type == "MESH"
        for p in obj.data.polygons
    )
    materials = sum(len(obj.data.materials) for obj in bpy.context.scene.objects if obj.type == "MESH")
    assert triangles <= 500, (name, triangles)
    assert materials <= 2, (name, materials)
    print(f"[Vela] {name}: triangles={triangles}, materials={materials}")

    # export_mdl 导出网格时会直接烘焙父级当前帧的 matrix_world；
    # 导出瞬间解绑 action 并归零骨骼变换（action 仍保留在 bpy.data.actions[0]），确保静态几何与初始范围不被第 0 帧缩放污染。
    saved_action = bone.animation_data.action if bone.animation_data else None
    if bone.animation_data:
        bone.animation_data.action = None
    bone.location = (0.0, 0.0, 0.0)
    bone.rotation_euler = (0.0, 0.0, 0.0)
    bone.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()

    mdl_path = mdl_dir / f"{name}.mdl"
    bpy.ops.export.mdl_exporter(
        filepath=str(mdl_path),
        global_scale=1.0,
        use_skinweights=False,
    )
    if bone.animation_data and saved_action is not None:
        bone.animation_data.action = saved_action
    bpy.context.view_layer.update()

    patch_mdl(
        mdl_path,
        alpha_keys=ALPHA_TIMINGS[name],
        geoset_color_rgb=GEOSET_COLORS.get(name),
    )


def combine(*parts):
    verts, faces, face_uvs = [], [], []
    for part_verts, part_faces, part_uvs in parts:
        base = len(verts)
        verts.extend(part_verts)
        faces.extend(tuple(base + i for i in face) for face in part_faces)
        face_uvs.extend(part_uvs)
    return verts, faces, face_uvs


def octahedron(radius, z=0, *, uv_radius=None):
    verts = [
        (0, 0, z + radius),
        (radius, 0, z),
        (0, radius, z),
        (-radius, 0, z),
        (0, -radius, z),
        (0, 0, z - radius),
    ]
    faces = [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 1), (5, 2, 1), (5, 3, 2), (5, 4, 3), (5, 1, 4)]
    if uv_radius is not None:
        face_uvs = [tuple(planar_uv(verts[i], uv_radius) for i in f) for f in faces]
    else:
        face_uvs = [((0.5, 0.78), (0.34, 0.48), (0.66, 0.48)) for _ in faces]
    return verts, faces, face_uvs


def radial_runes(count, radius, width, height, z=14, *, uv_radius=None):
    verts, faces, face_uvs = [], [], []
    for i in range(count):
        angle = i * math.tau / count
        radial = (math.cos(angle), math.sin(angle), 0)
        tangent = (-math.sin(angle), math.cos(angle), 0)
        center = (radius * radial[0], radius * radial[1], z)
        base = len(verts)
        quad = [
            (center[0] + radial[0] * height / 2, center[1] + radial[1] * height / 2, z),
            (center[0] + tangent[0] * width / 2, center[1] + tangent[1] * width / 2, z),
            (center[0] - radial[0] * height / 2, center[1] - radial[1] * height / 2, z),
            (center[0] - tangent[0] * width / 2, center[1] - tangent[1] * width / 2, z),
        ]
        verts.extend(quad)
        faces.append((base, base + 1, base + 2, base + 3))
        if uv_radius is not None:
            face_uvs.append(tuple(planar_uv(co, uv_radius) for co in quad))
        else:
            face_uvs.append(((0.5, 0.72), (0.68, 0.50), (0.50, 0.28), (0.32, 0.50)))
    return verts, faces, face_uvs


def ring_segments(count, inner_radius, outer_radius, z=12, *, uv_radius):
    verts, faces, face_uvs = [], [], []
    for i in range(count):
        angle0 = i * math.tau / count
        angle1 = (i + 1) * math.tau / count
        base = len(verts)
        quad = [
            (inner_radius * math.cos(angle0), inner_radius * math.sin(angle0), z),
            (outer_radius * math.cos(angle0), outer_radius * math.sin(angle0), z),
            (outer_radius * math.cos(angle1), outer_radius * math.sin(angle1), z),
            (inner_radius * math.cos(angle1), inner_radius * math.sin(angle1), z),
        ]
        verts.extend(quad)
        faces.append((base, base + 1, base + 2, base + 3))
        face_uvs.append(tuple(planar_uv(co, uv_radius) for co in quad))
    return verts, faces, face_uvs


def ribbon_path(points, widths, tangent):
    """生成带局部条带 UV（u 沿宽度，v 从 0 到底部到 1 至尖端）的条带网格。"""
    verts, faces, face_uvs = [], [], []
    n = len(points)
    v_coords = [i / max(1, n - 1) for i in range(n)]
    for point, width in zip(points, widths):
        verts += [
            (point[0] + tangent[0] * width / 2, point[1] + tangent[1] * width / 2, point[2]),
            (point[0] - tangent[0] * width / 2, point[1] - tangent[1] * width / 2, point[2]),
        ]
    for i in range(n - 1):
        base = i * 2
        v0 = v_coords[i]
        v1 = v_coords[i + 1]
        if widths[i] == 0:
            faces.append((base, base + 1, base + 3))
            face_uvs.append(((0.5, v0), (0.05, v1), (0.95, v1)))
        elif widths[i + 1] == 0:
            faces.append((base, base + 1, base + 2))
            face_uvs.append(((0.05, v0), (0.95, v0), (0.5, v1)))
        else:
            faces.append((base, base + 1, base + 3, base + 2))
            face_uvs.append(((0.05, v0), (0.95, v0), (0.95, v1), (0.05, v1)))
    return verts, faces, face_uvs


def crystal_at(angle, distance, radius, height):
    """生成带局部立面 UV 的四棱锥冰晶（底座 v=0.04 -> 尖端 v=0.96）。"""
    cx, cy = distance * math.cos(angle), distance * math.sin(angle)
    lean = radius * 1.35
    verts = [
        (cx + lean * math.cos(angle), cy + lean * math.sin(angle), height),
        (cx + radius, cy, height * 0.34),
        (cx, cy + radius, height * 0.34),
        (cx - radius, cy, height * 0.34),
        (cx, cy - radius, height * 0.34),
        (cx, cy, 8),
    ]
    faces = [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 1), (5, 2, 1), (5, 3, 2), (5, 4, 3), (5, 1, 4)]
    face_uvs = [
        ((0.5, 0.96), (0.14, 0.36), (0.86, 0.36)),
        ((0.5, 0.96), (0.14, 0.36), (0.86, 0.36)),
        ((0.5, 0.96), (0.14, 0.36), (0.86, 0.36)),
        ((0.5, 0.96), (0.14, 0.36), (0.86, 0.36)),
        ((0.5, 0.04), (0.86, 0.36), (0.14, 0.36)),
        ((0.5, 0.04), (0.86, 0.36), (0.14, 0.36)),
        ((0.5, 0.04), (0.86, 0.36), (0.14, 0.36)),
        ((0.5, 0.04), (0.86, 0.36), (0.14, 0.36)),
    ]
    return verts, faces, face_uvs


def build_bloom_geometry(name):
    if name == "VelaBloomFire":
        parts = [octahedron(24, 38), radial_runes(12, 105, 5, 10, 14)]
        for i in range(6):
            angle = i * math.tau / 6
            points = []
            for radius, z in ((22, 8), (38, 28), (52, 56), (62, 86), (76, 118)):
                points.append((radius * math.cos(angle), radius * math.sin(angle), z))
            tang = (-math.sin(angle), math.cos(angle), 0)
            rad_cross = (math.cos(angle) * 0.72, math.sin(angle) * 0.72, 0)
            widths = (22, 34, 30, 16, 0)
            parts.append(ribbon_path(points, widths, tang))
            parts.append(ribbon_path(points, widths, rad_cross))
        return combine(*parts)

    if name == "VelaBloomFrost":
        parts = [octahedron(24, 32), radial_runes(12, 108, 7, 15, 12)]
        for i in range(6):
            height = (92, 124, 104, 138, 98, 128)[i]
            parts.append(crystal_at(i * math.tau / 6, 48, 14, height))
        return combine(*parts)

    if name == "VelaBloomThunder":
        parts = [octahedron(26, 38), radial_runes(8, 102, 10, 18, 24)]
        for i in range(6):
            angle = i * math.tau / 6
            points = []
            for j, (radius, z) in enumerate(((18, 38), (42, 54), (62, 34), (82, 50), (103, 24), (126, 36))):
                spoke_angle = angle + (0.12 if j % 2 else -0.12)
                points.append((radius * math.cos(spoke_angle), radius * math.sin(spoke_angle), z))
            tang = (-math.sin(angle), math.cos(angle), 0)
            vert_fin = (0, 0, 1)
            parts.append(ribbon_path(points, (28, 24, 20, 16, 12, 0), tang))
            parts.append(ribbon_path(points, (20, 18, 15, 12, 8, 0), vert_fin))
        return combine(*parts)

    raise ValueError(name)


def build_geometry(name):
    if name.startswith("VelaBloom"):
        return build_bloom_geometry(name)
    uv_r = UV_RADII[name]
    if name.startswith("VelaOrb"):
        return combine(
            octahedron(22, 0, uv_radius=uv_r),
            radial_runes(6, 34, 7, 13, 0, uv_radius=uv_r),
        )
    if name == "VelaRuneRing":
        return combine(
            ring_segments(24, 134, 140, z=12, uv_radius=uv_r),
            radial_runes(6, 116, 18, 28, z=14, uv_radius=uv_r),
        )
    if name == "VelaNovaRing":
        return combine(
            ring_segments(24, 174, 180, z=12, uv_radius=uv_r),
            ring_segments(24, 87, 92, z=12, uv_radius=uv_r),
            radial_runes(6, 132, 18, 34, z=14, uv_radius=uv_r),
        )
    if name == "VelaPrismArray":
        return combine(
            ring_segments(32, 184, 190, z=12, uv_radius=uv_r),
            radial_runes(8, 158, 20, 30, z=14, uv_radius=uv_r),
            octahedron(30, 55),
        )
    raise ValueError(name)


def key_root(root, frame, scale, angle):
    root.scale = (scale, scale, scale)
    root.rotation_euler = (0, 0, math.radians(angle))
    root.keyframe_insert(data_path="scale", frame=frame)
    root.keyframe_insert(data_path="rotation_euler", frame=frame)


def animate_model(name, root):
    bpy.context.window_manager.mdl_sequence_refreshing = True
    if name.startswith("VelaBloom"):
        key_root(root, 0, 0.12, 0)
        key_root(root, 4, 1.16, 24)
        key_root(root, 6, 1.0, 42)
        key_root(root, 8, 1.0, 42)
        key_root(root, 11, 1.05, 62)
        key_root(root, 14, 1.0, 82)
        key_root(root, 16, 1.0, 82)
        key_root(root, 22, 0.04, 150)
        add_sequence("Birth", 0, 6, True)
        add_sequence("Stand", 8, 14, False)
        add_sequence("Death", 16, 22, True)
    elif name.startswith("VelaOrb"):
        key_root(root, 0, 0.15, 0)
        key_root(root, 5, 1.12, 20)
        key_root(root, 8, 1.0, 30)
        key_root(root, 10, 1.0, 30)
        key_root(root, 34, 1.08, 210)
        key_root(root, 58, 1.0, 390)
        key_root(root, 60, 1.0, 390)
        key_root(root, 68, 0.05, 420)
        add_sequence("Birth", 0, 8, True)
        add_sequence("Stand", 10, 58, False)
        add_sequence("Death", 60, 68, True)
    elif name == "VelaNovaRing":
        # E 技能：外圈向内快速收缩聚怪
        key_root(root, 0, 1.0, 0)
        key_root(root, 6, 0.55, 18)
        key_root(root, 8, 0.55, 18)
        key_root(root, 10, 0.58, 22)
        key_root(root, 12, 0.58, 22)
        key_root(root, 18, 0.05, 36)
        add_sequence("Birth", 0, 6, True)
        add_sequence("Stand", 8, 10, False)
        add_sequence("Death", 12, 18, True)
    elif name == "VelaRuneRing":
        key_root(root, 0, 0.18, 0)
        key_root(root, 8, 1.08, 30)
        key_root(root, 12, 1.0, 45)
        key_root(root, 14, 1.0, 45)
        key_root(root, 26, 1.03, 225)
        key_root(root, 38, 1.0, 405)
        key_root(root, 40, 1.0, 405)
        key_root(root, 48, 0.08, 450)
        add_sequence("Birth", 0, 12, True)
        add_sequence("Stand", 14, 38, False)
        add_sequence("Death", 40, 48, True)
    else:  # VelaPrismArray
        key_root(root, 0, 0.15, 0)
        key_root(root, 8, 1.08, 30)
        key_root(root, 12, 1.0, 45)
        key_root(root, 14, 1.0, 45)
        key_root(root, 38, 1.04, 225)
        key_root(root, 62, 1.0, 405)
        key_root(root, 64, 1.0, 405)
        key_root(root, 72, 0.05, 450)
        add_sequence("Birth", 0, 12, True)
        add_sequence("Stand", 14, 62, False)
        add_sequence("Death", 64, 72, True)
    bpy.context.window_manager.mdl_sequence_refreshing = False


def main():
    for directory in (ART / "models", ART / "mdl", ART / "previews"):
        directory.mkdir(parents=True, exist_ok=True)
    for mdx_name in MODEL_MDXS:
        name = Path(mdx_name).stem
        # 每模型前彻底重置 bpy.data（防止 export_mdl 固定取 bpy.data.actions[0] 导致动画串台）
        bpy.ops.wm.read_factory_settings(use_empty=True)
        addon_utils.enable("export_mdl", default_set=False, persistent=False)

        scene = bpy.context.scene
        scene.name = name
        scene.render.fps = 30
        scene.frame_set(0)

        bone = bpy.data.objects.new("Bone_Root", None)
        bpy.context.collection.objects.link(bone)

        texture_name = TEXTURES[name].rsplit("\\", 1)[-1].replace(".blp", ".png")
        preview_png = ART / "textures" / "final" / texture_name
        material = make_material(name, TEXTURES[name], preview_png, tint_rgb=GEOSET_COLORS.get(name))

        verts, faces, face_uvs = build_geometry(name)
        mesh_object(name, verts, faces, face_uvs, material, bone)
        animate_model(name, bone)
        export_model(name, ART / "models", ART / "mdl", bone)
        render_preview(name, ART / "previews", verts)
        print(f"[Vela] built {name}")


if __name__ == "__main__":
    main()
