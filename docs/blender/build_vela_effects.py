import math
import sys
from pathlib import Path

import addon_utils
import bpy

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
}
UV_RADII = {
    "VelaOrbFire": 44,
    "VelaOrbFrost": 44,
    "VelaOrbThunder": 44,
    "VelaRuneRing": 166,
    "VelaNovaRing": 214,
    "VelaPrismArray": 226,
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
    camera.location = (0, -400, 350)
    camera.rotation_euler = (-camera.location).to_track_quat("-Z", "Y").to_euler()
    camera_data.type = "ORTHO"
    max_radius = max(abs(x) + abs(y) for x, y, _ in verts)
    camera_data.ortho_scale = max(105, max_radius * 2.35)
    scene.camera = camera
    scene.frame_set(4 if name == "VelaNovaRing" else 24)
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


def build_geometry(name):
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
