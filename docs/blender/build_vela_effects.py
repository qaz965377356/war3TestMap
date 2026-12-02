import math
import sys
from pathlib import Path

import addon_utils
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "docs" / "py"))
from vela_asset_manifest import ART, MODEL_MDXS

addon_utils.enable("export_mdl", default_set=True, persistent=True)

TEXTURES = {
    "VelaOrbFire": r"vela\textures\VelaOrbFire.blp",
    "VelaOrbFrost": r"vela\textures\VelaOrbFrost.blp",
    "VelaOrbThunder": r"vela\textures\VelaOrbThunder.blp",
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
    "VelaRuneRing": 166,
    "VelaNovaRing": 214,
    "VelaPrismArray": 226,
    "VelaBloomFire": 88,
    "VelaBloomFrost": 120,
    "VelaBloomThunder": 150,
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
    transparent = nodes.new("ShaderNodeBsdfTransparent")
    mix = nodes.new("ShaderNodeMixShader")
    image = nodes.new("ShaderNodeTexImage")
    image.image = bpy.data.images.load(str(preview_png), check_existing=True)
    mat.node_tree.links.new(image.outputs["Color"], emission.inputs["Color"])
    mat.node_tree.links.new(image.outputs["Alpha"], mix.inputs[0])
    mat.node_tree.links.new(transparent.outputs[0], mix.inputs[1])
    mat.node_tree.links.new(emission.outputs[0], mix.inputs[2])
    mat.node_tree.links.new(mix.outputs[0], output.inputs["Surface"])
    layer = mat.mdl_layers.add()
    layer.path = game_texture
    layer.filter_mode = "Additive"
    layer.unshaded = True
    layer.two_sided = True
    layer.no_depth_set = True
    return mat


def mesh_object(name, verts, faces, material, bone, uv_radius):
    mesh = bpy.data.meshes.new(name + "Mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = bone
    obj.data.materials.append(material)
    uv = mesh.uv_layers.new(name="UVMap")
    for loop in mesh.loops:
        co = mesh.vertices[mesh.loops[loop.index].vertex_index].co
        uv.data[loop.index].uv = (co.x / (2 * uv_radius) + 0.5, co.y / (2 * uv_radius) + 0.5)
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
    scene.render.film_transparent = True
    camera_data = bpy.data.cameras.new("PreviewCamera")
    camera = bpy.data.objects.new("PreviewCamera", camera_data)
    scene.collection.objects.link(camera)
    target_z = 35 if name.startswith("VelaBloom") else 0
    camera.location = (0, -400, 350 + target_z)
    camera.rotation_euler = (Vector((0, 0, target_z)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera_data.type = "ORTHO"
    max_radius = max(max((x * x + y * y) ** 0.5, abs(z) * 0.75) for x, y, z in verts)
    camera_data.ortho_scale = max(105, max_radius * 2.35)
    scene.camera = camera
    scene.frame_set(4 if name == "VelaNovaRing" or name.startswith("VelaBloom") else 24)
    scene.render.filepath = str(preview_dir / f"{name}.png")
    bpy.ops.render.render(write_still=True)


def export_model(name, source_dir, mdl_dir):
    bpy.context.scene.render.fps = 30
    bpy.ops.wm.save_as_mainfile(filepath=str(source_dir / f"{name}.blend"))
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
    bpy.ops.export.mdl_exporter(
        filepath=str(mdl_dir / f"{name}.mdl"),
        global_scale=1.0,
        use_skinweights=False,
    )


def octahedron(radius, z=0):
    verts = [
        (0, 0, z + radius),
        (radius, 0, z),
        (0, radius, z),
        (-radius, 0, z),
        (0, -radius, z),
        (0, 0, z - radius),
    ]
    faces = [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 1), (5, 2, 1), (5, 3, 2), (5, 4, 3), (5, 1, 4)]
    return verts, faces


def radial_runes(count, radius, width, height, z=2):
    verts, faces = [], []
    for i in range(count):
        angle = i * math.tau / count
        radial = (math.cos(angle), math.sin(angle), 0)
        tangent = (-math.sin(angle), math.cos(angle), 0)
        center = (radius * radial[0], radius * radial[1], z)
        base = len(verts)
        verts += [
            (center[0] + radial[0] * height / 2, center[1] + radial[1] * height / 2, z),
            (center[0] + tangent[0] * width / 2, center[1] + tangent[1] * width / 2, z),
            (center[0] - radial[0] * height / 2, center[1] - radial[1] * height / 2, z),
            (center[0] - tangent[0] * width / 2, center[1] - tangent[1] * width / 2, z),
        ]
        faces.append((base, base + 1, base + 2, base + 3))
    return verts, faces


def ring_segments(count, inner_radius, outer_radius, z=0):
    verts, faces = [], []
    for i in range(count):
        angle0 = i * math.tau / count
        angle1 = (i + 1) * math.tau / count
        base = len(verts)
        verts += [
            (inner_radius * math.cos(angle0), inner_radius * math.sin(angle0), z),
            (outer_radius * math.cos(angle0), outer_radius * math.sin(angle0), z),
            (outer_radius * math.cos(angle1), outer_radius * math.sin(angle1), z),
            (inner_radius * math.cos(angle1), inner_radius * math.sin(angle1), z),
        ]
        faces.append((base, base + 1, base + 2, base + 3))
    return verts, faces


def key_root(root, frame, scale, angle):
    root.scale = (scale, scale, scale)
    root.rotation_euler = (0, 0, math.radians(angle))
    root.keyframe_insert(data_path="scale", frame=frame)
    root.keyframe_insert(data_path="rotation_euler", frame=frame)


def combine(*parts):
    verts, faces = [], []
    for part_verts, part_faces in parts:
        base = len(verts)
        verts.extend(part_verts)
        faces.extend(tuple(base + i for i in face) for face in part_faces)
    return verts, faces


def ribbon_path(points, widths, tangent):
    verts, faces = [], []
    for point, width in zip(points, widths):
        verts += [
            (point[0] + tangent[0] * width / 2, point[1] + tangent[1] * width / 2, point[2]),
            (point[0] - tangent[0] * width / 2, point[1] - tangent[1] * width / 2, point[2]),
        ]
    for i in range(len(points) - 1):
        base = i * 2
        if widths[i] == 0:
            faces.append((base, base + 1, base + 3))
        elif widths[i + 1] == 0:
            faces.append((base, base + 1, base + 2))
        else:
            faces.append((base, base + 1, base + 3, base + 2))
    return verts, faces


def crystal_at(angle, distance, radius, height):
    cx, cy = distance * math.cos(angle), distance * math.sin(angle)
    lean = radius * 1.4
    verts = [
        (cx + lean * math.cos(angle), cy + lean * math.sin(angle), height),
        (cx + radius, cy, height * 0.32),
        (cx, cy + radius, height * 0.32),
        (cx - radius, cy, height * 0.32),
        (cx, cy - radius, height * 0.32),
        (cx, cy, 0),
    ]
    faces = [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 1), (5, 2, 1), (5, 3, 2), (5, 4, 3), (5, 1, 4)]
    return verts, faces


def build_bloom_geometry(name):
    if name == "VelaBloomFire":
        parts = [octahedron(26, 38), radial_runes(12, 105, 5, 10, 10)]
        for i in range(6):
            angle = i * math.tau / 6
            points = []
            for radius, z in ((24, 5), (38, 24), (50, 52), (58, 82), (72, 112)):
                points.append((radius * math.cos(angle), radius * math.sin(angle), z))
            parts.append(ribbon_path(points, (16, 25, 22, 11, 0), (-math.sin(angle), math.cos(angle), 0)))
        return combine(*parts)
    if name == "VelaBloomFrost":
        parts = [octahedron(24, 24), radial_runes(12, 108, 7, 15, 5)]
        for i in range(6):
            height = (86, 116, 98, 132, 92, 122)[i]
            parts.append(crystal_at(i * math.tau / 6, 46, 13, height))
        return combine(*parts)
    if name == "VelaBloomThunder":
        parts = [octahedron(27, 38), radial_runes(8, 102, 10, 18, 24)]
        for i in range(6):
            angle = i * math.tau / 6
            points = []
            for j, (radius, z) in enumerate(((18, 38), (42, 52), (62, 34), (82, 48), (103, 23), (126, 36))):
                spoke_angle = angle + (0.12 if j % 2 else -0.12)
                points.append((radius * math.cos(spoke_angle), radius * math.sin(spoke_angle), z))
            parts.append(ribbon_path(points, (9, 8, 7, 6, 5, 0), (-math.sin(angle), math.cos(angle), 0)))
        return combine(*parts)
    raise ValueError(name)


def build_geometry(name):
    if name.startswith("VelaBloom"):
        return build_bloom_geometry(name)
    if name.startswith("VelaOrb"):
        return combine(octahedron(22, 0), radial_runes(6, 34, 7, 13, 0))
    if name == "VelaRuneRing":
        return combine(ring_segments(24, 136, 140), radial_runes(6, 116, 18, 28))
    if name == "VelaNovaRing":
        return combine(
            ring_segments(24, 176, 180),
            ring_segments(24, 88, 92),
            radial_runes(6, 132, 18, 34),
        )
    if name == "VelaPrismArray":
        return combine(
            ring_segments(32, 186, 190),
            radial_runes(8, 158, 20, 30),
            octahedron(30, 55),
        )
    raise ValueError(name)


def animate_model(name, root):
    bpy.context.window_manager.mdl_sequence_refreshing = True
    key_root(root, 0, 1, 0)
    if name.startswith("VelaBloom"):
        key_root(root, 1, 0.08, 0)
        key_root(root, 4, 1.16, 24)
        key_root(root, 6, 1.0, 42)
        key_root(root, 8, 1.04, 55)
        key_root(root, 12, 1.0, 82)
        key_root(root, 14, 1.0, 82)
        key_root(root, 20, 0.03, 150)
        add_sequence("Birth", 0, 6, True)
        add_sequence("Stand", 6, 12, False)
        add_sequence("Death", 14, 20, True)
        bpy.context.window_manager.mdl_sequence_refreshing = False
        return
    if name != "VelaNovaRing":
        key_root(root, 1, 0.2, 0)
    if name.startswith("VelaOrb"):
        key_root(root, 8, 1, 30)
        key_root(root, 10, 1, 30)
        key_root(root, 34, 1.08, 210)
        key_root(root, 58, 1, 390)
        key_root(root, 60, 1, 390)
        key_root(root, 68, 0.05, 420)
        add_sequence("Birth", 0, 8, True)
        add_sequence("Stand", 10, 58, False)
        add_sequence("Death", 60, 68, True)
    elif name == "VelaNovaRing":
        key_root(root, 6, 0.65, 12)
        key_root(root, 8, 0.65, 12)
        key_root(root, 10, 0.68, 15)
        key_root(root, 12, 0.68, 15)
        key_root(root, 18, 0.05, 20)
        add_sequence("Birth", 0, 6, True)
        add_sequence("Stand", 8, 10, False)
        add_sequence("Death", 12, 18, True)
    else:
        end = 62 if name == "VelaPrismArray" else 38
        key_root(root, 12, 1, 45)
        key_root(root, 14, 1, 45)
        key_root(root, end, 1, 405)
        key_root(root, end + 2, 1, 405)
        key_root(root, end + 10, 0.05, 450)
        add_sequence("Birth", 0, 12, True)
        add_sequence("Stand", 14, end, False)
        add_sequence("Death", end + 2, end + 10, True)
    bpy.context.window_manager.mdl_sequence_refreshing = False


def main():
    for directory in (ART / "models", ART / "mdl", ART / "previews"):
        directory.mkdir(parents=True, exist_ok=True)
    for mdx_name in MODEL_MDXS:
        name = Path(mdx_name).stem
        scene = bpy.data.scenes.new(name)
        bpy.context.window.scene = scene
        for old_scene in list(bpy.data.scenes):
            if old_scene != scene:
                bpy.data.scenes.remove(old_scene)
        scene.render.fps = 30
        scene.frame_set(0)
        bone = bpy.data.objects.new("Bone_Root", None)
        bpy.context.collection.objects.link(bone)
        texture_name = TEXTURES[name].rsplit("\\", 1)[-1].replace(".blp", ".png")
        material = make_material(name, TEXTURES[name], ART / "textures" / texture_name)
        verts, faces = build_geometry(name)
        mesh_object(name, verts, faces, material, bone, UV_RADII[name])
        animate_model(name, bone)
        export_model(name, ART / "models", ART / "mdl")
        render_preview(name, ART / "previews", verts)
        print(f"[Vela] built {name}")


if __name__ == "__main__":
    main()
