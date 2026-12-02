# Vela QWER Visual Customization Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build and integrate Vela's custom QWER icons, status icons, six lightweight MDX models, and revised spell visuals without changing gameplay behavior.

**Architecture:** Deterministic Python generators produce BLP icons and model textures; a Blender 3.4 script produces editable sources, previews, and MDL files that `war3mdlx` converts to legacy MDX. A pure-Python manifest drives import registration and validation. Lua changes remain local to Vela and the hero status panel.

**Tech Stack:** Python 3.9+, Pillow, openpyxl, Blender 3.4.1, tw1lac/mdl-exporter `3.4`, Rust/Cargo, war3mdlx, Lua 5.3-compatible syntax, War3 1.27a BLP1/MDX 800.

**Design:** `docs/superpowers/specs/2026-12-02-vela-visual-design.md`

## Global Constraints

- Target classic SD War3 1.27a resources: MDX version 800 and BLP1 with complete mipmaps.
- Modify object data only in `物编.xlsx`; never edit generated SLK or map object-data files directly.
- Do not change damage, cooldowns, target filters, resonance/prism state, pull distance, or gameplay timer delays.
- Use only synchronous `Bridge.Effect` paths for spell visuals; do not add local-player branches.
- Keep one persistent orb per Vela hero and at most six visible hit effects per Q/E cast.
- Keep source PNG, MDL, BLEND, and previews under `docs/art/vela/`; only game-loaded BLP/MDX belong under `map/resource/vela/`.
- Use existing element colors: fire `FF6B4A`, frost `5CE1E6`, thunder `C084FC`.
- Do not create git commits; the user has not requested commits.
- Do not claim Windows/KKWE validation passed unless it was actually run.

## File Map

- `docs/py/vela_asset_manifest.py`: canonical filenames and game-relative resource paths.
- `docs/py/generate_vela_icons.py`: 12 PNG source designs, 20 final BLP files, binary verification, contact sheet.
- `docs/py/generate_vela_textures.py`: six model texture PNG/BLP pairs and binary verification.
- `docs/blender/build_vela_effects.py`: six editable BLEND sources, previews, and MDL exports; also supports a minimal pipeline probe.
- `docs/py/validate_vela_models.py`: MDX headers, source geometry budgets, relative texture references, and final file checks.
- `docs/py/sync_vela_imports.py`: idempotently register manifest resources in `map/table/imp.ini`.
- `docs/art/vela/`: editable sources, intermediate MDL, and previews only.
- `map/resource/vela/`: final game resources only.
- `map/table/imp.ini`: game import whitelist.
- `物编.xlsx`: A013–A016 `Art` values only.
- `scripts/ui/panel_hero_status.lua`: Vela element/prism icon paths only.
- `scripts/modules/skills/hero_vela.lua`: model paths, dynamic icons, visual choreography, hit-effect caps.
- `docs/新框架说明.md`: reproducible asset rebuild commands.
- `docs/自定义英雄视觉资源制作流程.md`: reusable environment, asset, integration, and validation workflow for later heroes.

---

### Task 1: Install and Prove the Classic Model Toolchain

**Files:**
- Create outside the repo: `$HOME/Applications/Blender-3.4.1.app`
- Create outside the repo: `$HOME/Library/Application Support/Blender/3.4/scripts/addons/export_mdl/`
- Create: `/tmp/vela-mdl-probe.py`
- Create: `/tmp/vela-mdl-probe.mdl` and `/tmp/vela-mdl-probe.mdx`

**Interfaces:**
- Produces: verified `bpy.ops.export.mdl_exporter` and `war3mdlx` commands used by Task 3.
- Consumes: no project files.

- [x] **Step 1: Install Blender 3.4.1 without replacing any existing Blender**

```bash
mkdir -p "$HOME/Applications" /tmp/vela-toolchain
curl -fL https://download.blender.org/release/Blender3.4/blender-3.4.1-macos-arm64.dmg -o /tmp/vela-toolchain/blender-3.4.1.dmg
hdiutil attach /tmp/vela-toolchain/blender-3.4.1.dmg -mountpoint /tmp/vela-toolchain/mount
ditto /tmp/vela-toolchain/mount/Blender.app "$HOME/Applications/Blender-3.4.1.app"
hdiutil detach /tmp/vela-toolchain/mount
"$HOME/Applications/Blender-3.4.1.app/Contents/MacOS/Blender" --version
```

Expected: version `3.4.1`. Do not bypass macOS security checks if the application is rejected.

- [x] **Step 2: Install the matching exporter and MDX converter**

```bash
git clone --depth 1 --branch 3.4 --single-branch https://github.com/tw1lac/mdl-exporter.git /tmp/vela-toolchain/mdl-exporter
mkdir -p "$HOME/Library/Application Support/Blender/3.4/scripts/addons"
ditto /tmp/vela-toolchain/mdl-exporter/export_mdl "$HOME/Library/Application Support/Blender/3.4/scripts/addons/export_mdl"
brew install rust lua
"$HOME/.cargo/bin/cargo" install War3Mdlx
"$HOME/.cargo/bin/war3mdlx" --version
```

Expected: exporter directory contains `__init__.py`; `war3mdlx` prints its version.

- [x] **Step 3: Register the exporter and verify its exact operator**

```bash
"$HOME/Applications/Blender-3.4.1.app/Contents/MacOS/Blender" --background --python-expr "import addon_utils,bpy; addon_utils.enable('export_mdl',default_set=True,persistent=True); bpy.ops.wm.save_userpref(); print(bpy.ops.export.mdl_exporter.get_rna_type().identifier)"
```

Expected: `WAR3_OT_export_mdl`.

- [x] **Step 4: Convert a minimal one-quad MDL probe**

Create `/tmp/vela-mdl-probe.py`:

```python
import bpy

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
mat = bpy.data.materials.new('ProbeMaterial')
mat.use_nodes = True
layer = mat.mdl_layers.add()
layer.path = r'vela\textures\VelaRunes.blp'
layer.filter_mode = 'Additive'
layer.unshaded = True
layer.two_sided = True
bone = bpy.data.objects.new('Bone_Root', None)
bpy.context.collection.objects.link(bone)
mesh = bpy.data.meshes.new('ProbeMesh')
mesh.from_pydata([(-10,-10,0),(10,-10,0),(10,10,0),(-10,10,0)], [], [(0,1,2,3)])
mesh.update()
obj = bpy.data.objects.new('Probe', mesh)
bpy.context.collection.objects.link(obj)
obj.parent = bone
obj.data.materials.append(mat)
bpy.context.scene.timeline_markers.new('Birth', frame=0)
bpy.context.scene.timeline_markers.new('Birth', frame=1)
bpy.ops.export.mdl_exporter(filepath='/tmp/vela-mdl-probe.mdl', global_scale=1.0, use_skinweights=False)
```

Run:

```bash
"$HOME/Applications/Blender-3.4.1.app/Contents/MacOS/Blender" --background --python /tmp/vela-mdl-probe.py
"$HOME/.cargo/bin/war3mdlx" --mdl2x -f /tmp/vela-mdl-probe.mdl /tmp/vela-mdl-probe.mdx
python3 - <<'PY'
from pathlib import Path
raw = Path('/tmp/vela-mdl-probe.mdx').read_bytes()
assert raw[:4] == b'MDLX'
assert raw[4:8] == b'VERS'
assert int.from_bytes(raw[12:16], 'little') == 800
assert b'vela\\textures\\VelaRunes.blp' in raw
print('MDX 800 probe OK:', len(raw), 'bytes')
PY
```

Expected: `MDX 800 probe OK` and no exporter traceback.

---

### Task 2: Generate and Visually Review Icons and Model Textures

**Files:**
- Create: `docs/py/vela_asset_manifest.py`
- Create: `docs/py/generate_vela_icons.py`
- Create: `docs/py/generate_vela_textures.py`
- Create: `docs/art/vela/icons/*.png`
- Create: `docs/art/vela/textures/*.png`
- Create: `docs/art/vela/previews/vela-icons.png`
- Create: `map/resource/vela/icons/*.blp`
- Create: `map/resource/vela/textures/*.blp`

**Interfaces:**
- Produces: `ICON_BLPS`, `TEXTURE_BLPS`, `MODEL_MDXS`, `GAME_PATHS` in the manifest; Tasks 3–4 consume these exact names.
- BLP encoder interface reused from `generate_ui_textures.py`: `encode_blp1_paletted(img) -> bytes`, `decode_and_verify_blp1(path, img) -> (size, mips, colors)`.

- [x] **Step 1: Add the canonical manifest**

```python
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / 'docs' / 'art' / 'vela'
OUT = ROOT / 'map' / 'resource' / 'vela'
ELEMENTS = ('Fire', 'Frost', 'Thunder')

ICON_BLPS = tuple(
    f'{prefix}Vela{kind}{element}.blp'
    for kind in ('Burst', 'Nova')
    for element in ELEMENTS
    for prefix in ('BTN', 'DISBTN')
) + (
    'BTNVelaShift.blp', 'DISBTNVelaShift.blp',
    'BTNVelaPrismStorm.blp', 'DISBTNVelaPrismStorm.blp',
    'VelaElementFire.blp', 'VelaElementFrost.blp',
    'VelaElementThunder.blp', 'VelaPrism.blp',
)
TEXTURE_BLPS = (
    'VelaOrbFire.blp', 'VelaOrbFrost.blp', 'VelaOrbThunder.blp',
    'VelaRunes.blp', 'VelaNova.blp', 'VelaPrism.blp',
)
MODEL_MDXS = (
    'VelaOrbFire.mdx', 'VelaOrbFrost.mdx', 'VelaOrbThunder.mdx',
    'VelaRuneRing.mdx', 'VelaNovaRing.mdx', 'VelaPrismArray.mdx',
)
GAME_PATHS = (
    tuple(f'vela\\icons\\{name}' for name in ICON_BLPS)
    + tuple(f'vela\\textures\\{name}' for name in TEXTURE_BLPS)
    + tuple(f'vela\\models\\{name}' for name in MODEL_MDXS)
)
assert len(ICON_BLPS) == 20 and len(TEXTURE_BLPS) == 6 and len(MODEL_MDXS) == 6
```

- [x] **Step 2: Implement deterministic icon drawing and verification**

Use a 128×128 RGBA source and a 64×64 quantized final image. Reuse the existing BLP encoder rather than duplicating it:

```python
import argparse
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_ui_textures import encode_blp1_paletted, decode_and_verify_blp1
from vela_asset_manifest import ART, OUT, ICON_BLPS

COLORS = {'Fire': '#FF6B4A', 'Frost': '#5CE1E6', 'Thunder': '#C084FC'}

def rgb(value):
    value = value.lstrip('#')
    return tuple(int(value[i:i+2], 16) for i in (0, 2, 4))

def background(accent):
    img = Image.new('RGBA', (128, 128))
    px = img.load()
    ar, ag, ab = rgb(accent)
    for y in range(128):
        for x in range(128):
            d = min(1.0, ((x-63.5)**2 + (y-63.5)**2) ** 0.5 / 90)
            glow = (1-d) * 0.22
            px[x,y] = (int(16+(ar-16)*glow), int(21+(ag-21)*glow), int(33+(ab-33)*glow), 255)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((3,3,124,124), radius=13, outline='#B5924D', width=3)
    d.rounded_rectangle((7,7,120,120), radius=10, outline='#2E3950', width=2)
    return img

def symbol(img, kind, accent):
    d = ImageDraw.Draw(img)
    c = rgb(accent) + (255,)
    gold = '#E7BD63'
    if kind == 'Burst':
        d.polygon([(64,28),(82,61),(64,96),(46,61)], outline=c, width=6)
        d.line((64,33,58,58,70,67,59,91), fill=gold, width=4)
        for x,y,dx,dy in [(64,15,0,13),(25,38,12,9),(103,38,-12,9),(23,91,14,-8),(105,91,-14,-8),(64,113,0,-13)]:
            d.line((x,y,x+dx,y+dy), fill=c, width=7)
    elif kind == 'Nova':
        d.ellipse((22,22,106,106), outline=c, width=5)
        d.ellipse((43,43,85,85), outline=gold, width=4)
        for x,y,dx,dy in [(64,26,0,17),(26,64,17,0),(102,64,-17,0),(64,102,0,-17)]:
            d.line((x,y,x+dx,y+dy), fill=c, width=6)
        d.polygon([(64,48),(71,61),(84,64),(71,70),(64,83),(57,70),(44,64),(57,61)], fill=c)
    elif kind == 'Shift':
        for box,color in [((50,15,78,43),COLORS['Fire']),((20,69,48,97),COLORS['Frost']),((80,69,108,97),COLORS['Thunder'])]:
            d.polygon([(box[0]+14,box[1]),(box[2],box[1]+14),(box[0]+14,box[3]),(box[0],box[1]+14)], fill=rgb(color)+(255,))
        d.arc((22,22,106,106), 205, 335, fill=gold, width=5)
        d.arc((22,22,106,106), 25, 155, fill=gold, width=5)
        d.ellipse((58,58,70,70), fill=gold)
    elif kind == 'PrismStorm':
        d.polygon([(64,13),(87,45),(64,74),(41,45)], outline=c, width=5)
        d.line((64,17,64,70), fill=gold, width=3)
        for x,color in [(45,COLORS['Fire']),(64,COLORS['Frost']),(83,COLORS['Thunder'])]:
            d.line((64,70,x,96), fill=rgb(color)+(255,), width=5)
        for i in range(8):
            import math
            a = i * math.pi / 4
            x,y = 64+43*math.cos(a), 91+22*math.sin(a)
            d.ellipse((x-3,y-3,x+3,y+3), fill=gold)
    elif kind == 'Element':
        d.polygon([(64,20),(86,64),(64,108),(42,64)], outline=c, width=9)
        d.line((64,34,57,63,69,71,61,94), fill=c, width=6)
    elif kind == 'Prism':
        d.polygon([(64,17),(91,64),(64,111),(37,64)], outline=c, width=8)
        d.line((64,23,64,104), fill=gold, width=5)
        d.line((43,64,85,64), fill=gold, width=4)
    else:
        raise ValueError(kind)
    return img

def finalize(img):
    return img.resize((64,64), Image.Resampling.LANCZOS).quantize(colors=256).convert('RGBA')

def disabled(img):
    gray = ImageEnhance.Color(img).enhance(0.18)
    return ImageEnhance.Brightness(gray).enhance(0.52).quantize(colors=256).convert('RGBA')

def write_blp(name, final):
    final.save(ART / 'icons' / 'final' / f'{name[:-4]}.png')
    path = OUT / 'icons' / name
    path.write_bytes(encode_blp1_paletted(final))
    decode_and_verify_blp1(path, final)

def generate():
    specs = []
    for kind in ('Burst','Nova'):
        for element,color in COLORS.items():
            specs.append((f'Vela{kind}{element}', kind, color))
    specs += [('VelaShift','Shift',COLORS['Thunder']), ('VelaPrismStorm','PrismStorm','#B86BFF')]
    for name,kind,color in specs:
        source = symbol(background(color), kind, color)
        source.save(ART / 'icons' / f'{name}.png')
        final = finalize(source)
        write_blp(f'BTN{name}.blp', final)
        write_blp(f'DISBTN{name}.blp', disabled(final))
    for element,color in COLORS.items():
        source = symbol(Image.new('RGBA',(128,128),(0,0,0,0)), 'Element', color)
        source.save(ART / 'icons' / f'VelaElement{element}.png')
        write_blp(f'VelaElement{element}.blp', finalize(source))
    source = symbol(Image.new('RGBA',(128,128),(0,0,0,0)), 'Prism', '#B86BFF')
    source.save(ART / 'icons' / 'VelaPrism.png')
    write_blp('VelaPrism.blp', finalize(source))

def contact_sheet():
    sheet = Image.new('RGBA',(4*160,3*160),'#0A0E16')
    names = [name for name in ICON_BLPS if not name.startswith('DISBTN')]
    for i,name in enumerate(names):
        source_name = name[3:-4] if name.startswith('BTN') else name[:-4]
        img = Image.open(ART / 'icons' / f'{source_name}.png').convert('RGBA')
        sheet.alpha_composite(img, ((i%4)*160+16,(i//4)*160+16))
    sheet.save(ART / 'previews' / 'vela-icons.png')

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--verify-only', action='store_true')
    args = parser.parse_args()
    (ART / 'icons' / 'final').mkdir(parents=True,exist_ok=True)
    (ART / 'previews').mkdir(parents=True,exist_ok=True)
    (OUT / 'icons').mkdir(parents=True,exist_ok=True)
    if not args.verify_only:
        generate()
    for name in ICON_BLPS:
        path = OUT / 'icons' / name
        assert path.is_file(), path
        expected = Image.open(ART / 'icons' / 'final' / f'{name[:-4]}.png').convert('RGBA')
        decode_and_verify_blp1(path, expected)
    contact_sheet()
    print(f'Validated {len(ICON_BLPS)} Vela icon BLP files')

if __name__ == '__main__':
    main()
```

- [x] **Step 3: Generate six model textures**

Create `generate_vela_textures.py` using the same imports and BLP helpers. Generate 256×256 transparent textures with a soft radial falloff and hard rune strokes: three orb textures using `COLORS`, `VelaRunes` using `#E7BD63`, `VelaNova` using `#C084FC`, and `VelaPrism` using `#B86BFF`. Save PNG sources under `ART/textures`, quantize to 256 colors, encode to `OUT/textures`, save final RGBA under `ART/textures/final`, and run `decode_and_verify_blp1` on every file.

The core drawing routine is:

```python
def texture(accent, style):
    img = Image.new('RGBA',(256,256),(0,0,0,0))
    d = ImageDraw.Draw(img)
    color = rgb(accent) + (255,)
    d.ellipse((20,20,236,236), outline=color, width=10)
    d.ellipse((48,48,208,208), outline=color, width=4)
    for i in range(8 if style == 'Prism' else 6):
        import math
        a = i * math.tau / (8 if style == 'Prism' else 6)
        x,y = 128+82*math.cos(a),128+82*math.sin(a)
        d.polygon([(x,y-14),(x+11,y),(x,y+14),(x-11,y)], outline=color, width=4)
    if style == 'Orb':
        d.polygon([(128,52),(166,128),(128,204),(90,128)], outline=color, width=8)
    return img
```

- [x] **Step 4: Run generation and verify counts**

```bash
python3 docs/py/generate_vela_icons.py
python3 docs/py/generate_vela_icons.py --verify-only
python3 docs/py/generate_vela_textures.py --verify
python3 - <<'PY'
from docs.py.vela_asset_manifest import ICON_BLPS,TEXTURE_BLPS,OUT
for name in ICON_BLPS:
    assert (OUT/'icons'/name).stat().st_size > 1180
for name in TEXTURE_BLPS:
    assert (OUT/'textures'/name).stat().st_size > 1180
print('20 icons + 6 model textures OK')
PY
```

Expected: all commands pass and print `20 icons + 6 model textures OK`.

- [x] **Step 5: Inspect the actual generated images**

Open `docs/art/vela/previews/vela-icons.png` and the six PNG textures with `ReadMediaFile`. Check silhouette readability at 64×64, transparent edges, color consistency, and disabled contrast. Adjust drawing coordinates and regenerate before proceeding if any symbol is clipped or illegible.

---

### Task 3: Build, Convert, and Inspect Six Lightweight Models

**Files:**
- Create: `docs/blender/build_vela_effects.py`
- Create: `docs/py/validate_vela_models.py`
- Create: `docs/art/vela/models/*.blend`
- Create: `docs/art/vela/mdl/*.mdl`
- Create: `docs/art/vela/previews/*.png`
- Create: `map/resource/vela/models/*.mdx`

**Interfaces:**
- Consumes: Task 1's `bpy.ops.export.mdl_exporter`, Task 2's texture paths and manifest.
- Produces: the six `MODEL_MDXS`, each MDX 800, at most 500 triangles and two geosets.

- [x] **Step 1: Implement reusable Blender geometry, material, animation, and export helpers**

The builder must clear the default scene, create one `Bone_Root`, parent all geometry to it, create UVs, configure `mat.mdl_layers`, add paired timeline markers, save a BLEND, export MDL, and render a preview. Start the script with these imports and project paths:

```python
import bpy
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'docs'/'py'))
from vela_asset_manifest import ART, OUT, MODEL_MDXS
```

Use these exact helper interfaces:

```python
def make_material(name, game_texture, preview_png):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    output = nodes.new('ShaderNodeOutputMaterial')
    emission = nodes.new('ShaderNodeEmission')
    image = nodes.new('ShaderNodeTexImage')
    image.image = bpy.data.images.load(str(preview_png), check_existing=True)
    mat.node_tree.links.new(image.outputs['Color'], emission.inputs['Color'])
    mat.node_tree.links.new(emission.outputs[0], output.inputs['Surface'])
    layer = mat.mdl_layers.add()
    layer.path = game_texture
    layer.filter_mode = 'Additive'
    layer.unshaded = True
    layer.two_sided = True
    layer.no_depth_set = True
    return mat

def mesh_object(name, verts, faces, material, bone):
    mesh = bpy.data.meshes.new(name + 'Mesh')
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = bone
    obj.data.materials.append(material)
    uv = mesh.uv_layers.new(name='UVMap')
    for loop in mesh.loops:
        co = mesh.vertices[mesh.loops[loop.index].vertex_index].co
        uv.data[loop.index].uv = (co.x / 256 + 0.5, co.y / 256 + 0.5)
    return obj

def add_sequence(name, start, end, non_looping):
    bpy.context.scene.timeline_markers.new(name, frame=start)
    bpy.context.scene.timeline_markers.new(name, frame=end)
    sequences = bpy.context.scene.war3_mdl_sequences.mdl_sequences
    seq = sequences.get(name)
    if seq is None:
        seq = sequences.add()
        seq.seq_name = name
    seq.non_looping = non_looping

def render_preview(name, preview_dir):
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    camera_data = bpy.data.cameras.new('PreviewCamera')
    camera = bpy.data.objects.new('PreviewCamera', camera_data)
    scene.collection.objects.link(camera)
    camera.location = (0,-400,350)
    camera.rotation_euler = (-camera.location).to_track_quat('-Z','Y').to_euler()
    camera_data.type = 'ORTHO'
    camera_data.ortho_scale = 440
    scene.camera = camera
    scene.frame_set(24)
    scene.render.filepath = str(preview_dir / f'{name}.png')
    bpy.ops.render.render(write_still=True)

def export_model(name, source_dir, mdl_dir):
    bpy.context.scene.render.fps = 30
    bpy.ops.wm.save_as_mainfile(filepath=str(source_dir / f'{name}.blend'))
    assert sum(len(p.vertices)-2 for o in bpy.context.scene.objects if o.type == 'MESH' for p in o.data.polygons) <= 500
    assert sum(len(o.data.materials) for o in bpy.context.scene.objects if o.type == 'MESH') <= 2
    bpy.ops.export.mdl_exporter(filepath=str(mdl_dir / f'{name}.mdl'), global_scale=1.0, use_skinweights=False)
```

- [x] **Step 2: Add the six model builders**

Use direct mesh geometry rather than high-resolution primitives. These complete helpers produce all required shapes:

```python
import math

def octahedron(radius, z=0):
    verts = [(0,0,z+radius),(radius,0,z),(0,radius,z),(-radius,0,z),(0,-radius,z),(0,0,z-radius)]
    faces = [(0,1,2),(0,2,3),(0,3,4),(0,4,1),(5,2,1),(5,3,2),(5,4,3),(5,1,4)]
    return verts, faces

def radial_runes(count, radius, width, height, z=2):
    verts, faces = [], []
    for i in range(count):
        a = i * math.tau / count
        r = (math.cos(a), math.sin(a), 0)
        t = (-math.sin(a), math.cos(a), 0)
        c = (radius*r[0], radius*r[1], z)
        base = len(verts)
        verts += [
            (c[0]+r[0]*height/2,c[1]+r[1]*height/2,z),
            (c[0]+t[0]*width/2,c[1]+t[1]*width/2,z),
            (c[0]-r[0]*height/2,c[1]-r[1]*height/2,z),
            (c[0]-t[0]*width/2,c[1]-t[1]*width/2,z),
        ]
        faces.append((base,base+1,base+2,base+3))
    return verts, faces

def ring_segments(count, inner_radius, outer_radius, z=0):
    verts, faces = [], []
    for i in range(count):
        a0 = i * math.tau / count
        a1 = (i+1) * math.tau / count
        base = len(verts)
        verts += [
            (inner_radius*math.cos(a0),inner_radius*math.sin(a0),z),
            (outer_radius*math.cos(a0),outer_radius*math.sin(a0),z),
            (outer_radius*math.cos(a1),outer_radius*math.sin(a1),z),
            (inner_radius*math.cos(a1),inner_radius*math.sin(a1),z),
        ]
        faces.append((base,base+1,base+2,base+3))
    return verts, faces

def key_root(root, frame, scale, angle):
    root.scale = (scale,scale,scale)
    root.rotation_euler = (0,0,math.radians(angle))
    root.keyframe_insert(data_path='scale',frame=frame)
    root.keyframe_insert(data_path='rotation_euler',frame=frame)

def combine(*parts):
    verts, faces = [], []
    for part_verts,part_faces in parts:
        base = len(verts)
        verts.extend(part_verts)
        faces.extend(tuple(base+i for i in face) for face in part_faces)
    return verts,faces
```

Build each model with this exact geometry, sequence, and texture mapping:

```python
TEXTURES = {
    'VelaOrbFire': r'vela\textures\VelaOrbFire.blp',
    'VelaOrbFrost': r'vela\textures\VelaOrbFrost.blp',
    'VelaOrbThunder': r'vela\textures\VelaOrbThunder.blp',
    'VelaRuneRing': r'vela\textures\VelaRunes.blp',
    'VelaNovaRing': r'vela\textures\VelaNova.blp',
    'VelaPrismArray': r'vela\textures\VelaPrism.blp',
}

def build_geometry(name):
    if name.startswith('VelaOrb'):
        return combine(octahedron(22,0), radial_runes(6,34,7,13,0))
    if name == 'VelaRuneRing':
        return combine(ring_segments(24,136,140), radial_runes(6,116,18,28))
    if name == 'VelaNovaRing':
        return combine(ring_segments(24,176,180), ring_segments(24,88,92), radial_runes(6,132,18,34))
    if name == 'VelaPrismArray':
        return combine(ring_segments(32,186,190), radial_runes(8,158,20,30), octahedron(30,55))
    raise ValueError(name)

def animate_model(name, root):
    key_root(root,0,1,0)
    if name != 'VelaNovaRing':
        key_root(root,1,0.2,0)
    if name.startswith('VelaOrb'):
        key_root(root,8,1,30); key_root(root,10,1,30)
        key_root(root,34,1.08,210); key_root(root,58,1,390)
        key_root(root,60,1,390); key_root(root,68,0.05,420)
        add_sequence('Birth',0,8,True); add_sequence('Stand',10,58,False); add_sequence('Death',60,68,True)
    elif name == 'VelaNovaRing':
        key_root(root,6,0.65,12); key_root(root,8,0.65,12); key_root(root,10,0.68,15)
        key_root(root,12,0.68,15); key_root(root,18,0.05,20)
        add_sequence('Birth',0,6,True); add_sequence('Stand',8,10,False); add_sequence('Death',12,18,True)
    else:
        end = 62 if name == 'VelaPrismArray' else 38
        key_root(root,12,1,45); key_root(root,14,1,45); key_root(root,end,1,405)
        key_root(root,end+2,1,405); key_root(root,end+10,0.05,450)
        add_sequence('Birth',0,12,True); add_sequence('Stand',14,end,False); add_sequence('Death',end+2,end+10,True)
```

Build and preview all six models with this loop:

```python
for name in MODEL_MDXS:
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    bpy.context.scene.timeline_markers.clear()
    bpy.context.scene.war3_mdl_sequences.mdl_sequences.clear()
    bone = bpy.data.objects.new('Bone_Root',None)
    bpy.context.collection.objects.link(bone)
    texture_name = TEXTURES[name].rsplit('\\',1)[-1].replace('.blp','.png')
    material = make_material(name,TEXTURES[name],ART/'textures'/texture_name)
    verts,faces = build_geometry(name)
    mesh_object(name,verts,faces,material,bone)
    animate_model(name,bone)
    export_model(name,ART/'models',ART/'mdl')
    render_preview(name,ART/'previews')
```

Do not use skin weights, particle emitters, lights, or armatures.

- [x] **Step 3: Build and convert all models**

```bash
mkdir -p docs/art/vela/{models,mdl,previews} map/resource/vela/models
"$HOME/Applications/Blender-3.4.1.app/Contents/MacOS/Blender" --background --python docs/blender/build_vela_effects.py
for mdl in docs/art/vela/mdl/*.mdl; do
  name="$(basename "${mdl%.mdl}")"
  "$HOME/.cargo/bin/war3mdlx" --mdl2x -f "$mdl" "map/resource/vela/models/$name.mdx"
done
```

Expected: six BLEND, six MDL, six MDX, and six preview PNG files; no exporter traceback.

- [x] **Step 4: Add and run final-model validation**

`validate_vela_models.py` must import `MODEL_MDXS`, `TEXTURE_BLPS`, and `OUT`, then assert:

```python
from vela_asset_manifest import MODEL_MDXS, TEXTURE_BLPS, OUT

def validate():
    for name in MODEL_MDXS:
        path = OUT / 'models' / name
        raw = path.read_bytes()
        assert raw[:4] == b'MDLX', name
        assert raw[4:8] == b'VERS', name
        assert int.from_bytes(raw[12:16], 'little') == 800, name
        assert len(raw) < 512_000, (name, len(raw))
    blobs = b'\n'.join((OUT/'models'/name).read_bytes() for name in MODEL_MDXS)
    for texture in TEXTURE_BLPS:
        assert f'vela\\textures\\{texture}'.encode() in blobs, texture
    assert b'/Users/' not in blobs and b'C:\\' not in blobs
    print('6 MDX 800 models and 6 relative texture references OK')

if __name__ == '__main__':
    validate()
```

Run:

```bash
python3 docs/py/validate_vela_models.py
```

Expected: `6 MDX 800 models and 6 relative texture references OK`.

- [x] **Step 5: Inspect actual renders and exported structure**

Open every preview with `ReadMediaFile`. Check the orb silhouette, six/eight-rune counts, ring orientation, contraction direction, prism elevation, and clipping. Convert one MDX back to MDL and inspect its sequences and texture path:

```bash
"$HOME/.cargo/bin/war3mdlx" --mdx2l -f map/resource/vela/models/VelaPrismArray.mdx /tmp/VelaPrismArray-roundtrip.mdl
python3 - <<'PY'
from pathlib import Path
text = Path('/tmp/VelaPrismArray-roundtrip.mdl').read_text()
assert 'Version 800' in text
assert r'vela\textures\VelaPrism.blp' in text
assert text.count('Sequences {') == 1
print(text[text.index('Sequences {'):text.index('Sequences {')+500])
PY
```

Expected: Birth/Stand/Death sequence intervals and the relative texture path are present. Regenerate if geometry or animation differs from the design.

---

### Task 4: Register Resources and Replace Static/UI Icons

**Files:**
- Create: `docs/py/sync_vela_imports.py`
- Modify: `map/table/imp.ini`
- Modify: `物编.xlsx` (`技能` rows A013–A016, `Art` only)
- Modify: `scripts/ui/panel_hero_status.lua:21-34`

**Interfaces:**
- Consumes: `GAME_PATHS` and final resources from Tasks 2–3.
- Produces: game-loadable imports and static icon defaults used by Task 5.

- [x] **Step 1: Add idempotent import synchronization**

Implement `sync_vela_imports.py` with this complete core:

```python
from pathlib import Path
from vela_asset_manifest import ROOT, GAME_PATHS

path = ROOT / 'map' / 'table' / 'imp.ini'
lines = path.read_text(encoding='utf-8').splitlines()
existing = {line.strip().strip(',').strip('"') for line in lines}
for game_path in GAME_PATHS:
    assert (ROOT / 'map' / 'resource' / game_path.replace('\\','/')).is_file(), game_path
    if game_path not in existing:
        close = max(i for i,line in enumerate(lines) if line.strip() == '}')
        lines.insert(close, f'"{game_path}",')
path.write_text('\n'.join(lines) + '\n', encoding='utf-8')
print(f'Import whitelist synchronized: {len(GAME_PATHS)} Vela resources')
```

Run twice:

```bash
python3 docs/py/sync_vela_imports.py
python3 docs/py/sync_vela_imports.py
```

Expected: all files exist; the second run adds no duplicates.

- [x] **Step 2: Query and update only the four `Art` cells**

Query A013–A016 with openpyxl before editing, then apply:

```python
from openpyxl import load_workbook
path = '物编.xlsx'
wb = load_workbook(path)
ws = wb['技能']
headers = {cell.column: cell.value for cell in ws[1]}
id_col = next(c for c,v in headers.items() if v and '[customId]' in v)
art_col = next(c for c,v in headers.items() if v and '[Art]' in v)
art = {
    'A013': r'vela\icons\BTNVelaBurstFire.blp',
    'A014': r'vela\icons\BTNVelaShift.blp',
    'A015': r'vela\icons\BTNVelaNovaFire.blp',
    'A016': r'vela\icons\BTNVelaPrismStorm.blp',
}
seen = set()
for row in range(2,ws.max_row+1):
    key = ws.cell(row,id_col).value
    if key in art:
        print(key, ws.cell(row,art_col).value, '->', art[key])
        ws.cell(row,art_col).value = art[key]
        seen.add(key)
assert seen == set(art)
wb.save(path)
```

Reopen with `data_only=True` and assert the four values. Compare `git diff --stat` and workbook cell values to ensure no other object-data field was intentionally changed.

- [x] **Step 3: Replace the status panel paths**

```lua
local ICON_VELA = {
    fire    = [[vela\icons\VelaElementFire.blp]],
    frost   = [[vela\icons\VelaElementFrost.blp]],
    thunder = [[vela\icons\VelaElementThunder.blp]],
}
local ICON_PRISM = [[vela\icons\VelaPrism.blp]]
```

Do not change panel refresh logic, `UiLayoutCfg.elementColors`, or any other icon constant.

- [x] **Step 4: Run static checks**

```bash
luac -p scripts/ui/panel_hero_status.lua
python3 docs/py/generate_ui_textures.py --verify
python3 docs/py/sync_vela_imports.py
```

Expected: Lua syntax passes, all original 26 UI BLP files still verify, and no new import duplicates appear.

---

### Task 5: Integrate Dynamic Icons and Custom Spell Choreography

**Files:**
- Modify: `scripts/modules/skills/hero_vela.lua:19-51,57-81,129-295`

**Interfaces:**
- Consumes: Task 4 resource paths and existing `Bridge.setAbilityArt(u, integerAbilityId, path)`, `Bridge.Util.s2id(stringId)`, and `Bridge.Effect` methods.
- Produces: `syncElementIcons(hero, element)`, `playHitEffect(element, targets, maximum)`, and revised visuals for A013–A016.

- [x] **Step 1: Add canonical Lua paths and dynamic icon synchronization**

Replace `ELEMENT_ORB_FX` and unused ring configuration with:

```lua
local ENABLE_DYNAMIC_ICONS = true
local MAX_HIT_FX = 6
local VFX_RUNE_RING = [[vela\models\VelaRuneRing.mdx]]
local VFX_NOVA_RING = [[vela\models\VelaNovaRing.mdx]]
local VFX_PRISM_ARRAY = [[vela\models\VelaPrismArray.mdx]]
local ELEMENT_ORB_FX = {
    fire = [[vela\models\VelaOrbFire.mdx]],
    frost = [[vela\models\VelaOrbFrost.mdx]],
    thunder = [[vela\models\VelaOrbThunder.mdx]],
}
local ELEMENT_ICONS = {
    fire = {
        q = [[vela\icons\BTNVelaBurstFire.blp]],
        e = [[vela\icons\BTNVelaNovaFire.blp]],
    },
    frost = {
        q = [[vela\icons\BTNVelaBurstFrost.blp]],
        e = [[vela\icons\BTNVelaNovaFrost.blp]],
    },
    thunder = {
        q = [[vela\icons\BTNVelaBurstThunder.blp]],
        e = [[vela\icons\BTNVelaNovaThunder.blp]],
    },
}

local function syncElementIcons(hero, element)
    if not ENABLE_DYNAMIC_ICONS or hero == nil or hero == 0 then
        return
    end
    local icons = ELEMENT_ICONS[element] or ELEMENT_ICONS.fire
    Bridge.setAbilityArt(hero, Bridge.Util.s2id(ABIL.q), icons.q)
    Bridge.setAbilityArt(hero, Bridge.Util.s2id(ABIL.e), icons.e)
end
```

Call `syncElementIcons(hero, el)` inside `Vela.syncOrb` after resolving `el`, before attaching the new persistent orb. This reuses initialization, W, and revival paths.

- [x] **Step 2: Add a visual-only hit cap without changing target processing**

```lua
local function playHitEffect(element, targets, maximum)
    for i = 1, math.min(#targets, maximum or MAX_HIT_FX) do
        Bridge.Effect.onUnit(ELEMENT_FX[element] or ELEMENT_FX.fire, targets[i], "chest", 0.7)
    end
end
```

In Q and E, call this helper once before the existing damage loop. Remove only the old per-target `Bridge.Effect.onUnit` line inside that loop. Keep every `Damage.fire` call and target filter unchanged.

- [x] **Step 3: Replace Q visuals without adding delay**

Use one custom rune ring and one central elemental burst:

```lua
Bridge.Effect.timed(VFX_RUNE_RING, tx, ty, 0.9, { scale = 1.0 }, { core = true })
Bridge.Effect.timed(ELEMENT_FX[element] or ELEMENT_FX.fire, tx, ty, 1.0, 1.55, { core = true })
playHitEffect(element, targets, MAX_HIT_FX)
```

Remove the old caster's duplicate orb, pillar, and `spawnElementRing` calls from Q. Keep the damage loop and floating text unchanged.

- [x] **Step 4: Replace W visuals**

After `Vela.syncOrb(caster, st.element)` and before the existing floating text:

```lua
Bridge.Effect.timed(VFX_RUNE_RING, hx, hy, 0.65, { scale = 0.55, z = 8 }, { core = true })
Bridge.Effect.timed(ELEMENT_FX[st.element] or ELEMENT_FX.fire, hx, hy, 0.5, 0.55, { core = true })
```

Remove the old pillar and six-point ring from W. Do not change element order or state mutation.

- [x] **Step 5: Replace E visuals and remove its visual-only delayed ring**

At the start of E's visual section:

```lua
Bridge.Effect.onUnit(VFX_ARCANE_CAST, caster, "origin", 0.7)
Bridge.Effect.timed(VFX_NOVA_RING, cx, cy, 0.3, { scale = 1.4 }, { core = true })
Bridge.Effect.timed(ELEMENT_FX[element] or ELEMENT_FX.fire, cx, cy, 0.9, 1.65, { core = true })
playHitEffect(element, targets, MAX_HIT_FX)
```

Delete the old outer ring, inner ring, and `Bridge.Timer.after(0.15, ...)` visual block. Pull and damage remain in their original synchronous positions.

- [x] **Step 6: Replace R's telegraph and reduce wave clutter**

Use the custom prism telegraph:

```lua
Bridge.Effect.onUnit(VFX_ARCANE_CAST, caster, "origin", 0.9)
Bridge.Effect.timed(VFX_PRISM_ARRAY, tx, ty, 1.5, { scale = 1.25 }, { core = true })
```

Delete `spawnElementRing(tx, ty, 380, 8, ...)` and each wave's six-point ring. Keep each wave's `ELEMENT_PILLAR_FX`, `ELEMENT_FX`, final `VFX_DOOM`, all `Bridge.Timer.after(0.35 * (w - 1), ...)` delays, damage, prism consumption, and broadcast unchanged. Remove the now-unused `spawnElementRing` helper and `ELEMENT_RING_FX` table.

- [x] **Step 7: Run syntax and behavior-preservation checks**

```bash
luac -p scripts/modules/skills/hero_vela.lua
python3 docs/py/validate_vela_models.py
python3 docs/py/sync_vela_imports.py
git diff -- scripts/modules/skills/hero_vela.lua
```

Expected: syntax passes; every `Damage.fire`, target filter, resonance update, prism update, and gameplay delay remains; only visual calls and supporting declarations differ.

---

### Task 6: Document Rebuilds and Run Final Verification

**Files:**
- Create: `docs/自定义英雄视觉资源制作流程.md`
- Modify: `docs/新框架说明.md:318-341`
- Modify: `docs/superpowers/specs/2026-12-02-vela-visual-design.md:3`
- Verify all files from Tasks 1–5.

**Interfaces:**
- Consumes: every generator and validator above.
- Produces: reproducible commands and an explicit verified/unverified handoff.

- [x] **Step 1: Add exact rebuild commands to the project guide**

Add before object-data export in `docs/新框架说明.md`:

```bash
python3 docs/py/generate_vela_icons.py
python3 docs/py/generate_vela_icons.py --verify-only
python3 docs/py/generate_vela_textures.py --verify
"$HOME/Applications/Blender-3.4.1.app/Contents/MacOS/Blender" --background --python docs/blender/build_vela_effects.py
for mdl in docs/art/vela/mdl/*.mdl; do
  name="$(basename "${mdl%.mdl}")"
  "$HOME/.cargo/bin/war3mdlx" --mdl2x -f "$mdl" "map/resource/vela/models/$name.mdx"
done
python3 docs/py/validate_vela_models.py
python3 docs/py/sync_vela_imports.py
```

Explain that only `map/resource/vela/` is game content and `docs/art/vela/` contains source/intermediate files.

- [x] **Step 2: Run the complete macOS verification suite**

```bash
python3 docs/py/generate_ui_textures.py --verify
python3 docs/py/generate_vela_icons.py --verify-only
python3 docs/py/generate_vela_textures.py --verify
python3 docs/py/validate_vela_models.py
python3 docs/py/sync_vela_imports.py
luac -p scripts/modules/skills/hero_vela.lua
luac -p scripts/ui/panel_hero_status.lua
python3 - <<'PY'
from pathlib import Path
from docs.py.vela_asset_manifest import GAME_PATHS, ROOT
assert len(GAME_PATHS) == 32
for game_path in GAME_PATHS:
    assert (ROOT/'map'/'resource'/game_path.replace('\\','/')).is_file(), game_path
for suffix in ('*.png','*.mdl','*.blend'):
    assert not list((ROOT/'map'/'resource'/'vela').rglob(suffix)), suffix
print('32 game resources present; no source/intermediate files in map/resource/vela')
PY
git status --short
```

Expected: all resource and syntax checks pass; exactly 32 game resources are registered; no generator logs, caches, or temporary probe files appear in the repo.

- [x] **Step 3: Attempt the standard build only if its Windows tools are genuinely available**

Check for `tools/xlsx2slk.exe`, `tools/w3x2lni/w2l.exe`, and a usable Windows/KKWE runtime. If present, run the documented object export, mirror, pack, and game launch steps. If absent, do not substitute a different packer silently and do not mark game validation complete.

- [x] **Step 4: Record the game validation result honestly**

When KKWE is available, verify: normal/disabled icons; dynamic Q/E icons after W; status icons; all three Q/E elements; ordinary and empowered R; death/revival orb cleanup; repeated casts; missing textures; performance; and multiplayer synchronization if testable.

If unavailable, leave the design status as implementation complete pending KKWE visual validation and report these exact unverified items. Do not change the design status to fully game-validated based on Blender previews alone.

- [x] **Step 5: Review the final diff and clean generated detritus**

Inspect `git diff` and `git status --short`. Remove only files created by this work that are not deliverables, including `__pycache__`, temporary contact sheets not intended as previews, logs, and probe outputs inside the repo. Keep the approved PNG/BLEND/MDL sources, previews, final BLP/MDX, design, and plan.
