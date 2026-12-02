# Vela Elemental Impact Enhancement Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add visually distinct fire, frost, and thunder bloom models with strong impact, combine them with original War3 elemental effects, and integrate them into Vela's Q/W/E/R without changing gameplay.

**Architecture:** Extend the existing deterministic texture and Blender generators with three new models and previews. Reuse the canonical manifest, import synchronizer, MDX validator, and Vela visual entry points. Keep the user's established inline execution preference.

**Tech Stack:** Python/Pillow, Blender 3.4.1, tw1lac/mdl-exporter 3.4, war3mdlx 1.1.0, MDX 800, BLP1, Lua.

**Design:** `docs/superpowers/specs/2026-12-02-vela-elemental-impact-design.md`

## Global Constraints

- Add `VelaBloomFire.mdx`, `VelaBloomFrost.mdx`, `VelaBloomThunder.mdx` and three matching textures.
- Final counts: 20 icons, 9 textures, 9 models, 38 imported resources.
- Each new model: independent Scene, one material, Birth/Stand/Death exactly once, at most 500 triangles.
- Preserve all damage, target filters, resonance/prism state, pull formulas, and gameplay delays.
- Keep sources under `docs/art/vela/`; only final BLP/MDX under `map/resource/vela/`.
- Do not commit this enhancement unless the user separately requests it.
- Do not claim KKWE validation without running it.

---

### Task 1: Manifest and Elemental Textures

**Files:**
- Modify: `docs/py/vela_asset_manifest.py`
- Modify: `docs/py/generate_vela_textures.py`
- Create: three texture PNG/BLP pairs under the established source/output directories.

**Interfaces:**
- Produces: `VelaBloomFire.blp`, `VelaBloomFrost.blp`, `VelaBloomThunder.blp` in `TEXTURE_BLPS`; three matching names in `MODEL_MDXS`.

- [x] **Step 1: Extend the manifest and expected counts**

Add the three texture/model names, then change assertions to:

```python
assert len(ICON_BLPS) == 20
assert len(TEXTURE_BLPS) == 9
assert len(MODEL_MDXS) == 9
assert len(GAME_PATHS) == 38
```

- [x] **Step 2: Add three texture definitions and distinct symbols**

```python
TEXTURES.update({
    'VelaBloomFire.blp': ('#FF6B4A', 'FireBloom'),
    'VelaBloomFrost.blp': ('#5CE1E6', 'FrostBloom'),
    'VelaBloomThunder.blp': ('#C084FC', 'ThunderBloom'),
})
```

Extend `texture()` after its existing Orb/Nova branches. Use these complete symbol blocks:

```python
    elif style == 'FireBloom':
        for i in range(6):
            a = i * math.tau / 6
            x,y = 128+72*math.cos(a),128+72*math.sin(a)
            draw.polygon([(x,y-30),(x+16,y+4),(x,y+22),(x-12,y+4)], outline=color, width=6)
        draw.polygon([(128,70),(145,128),(128,186),(111,128)], outline=color, width=8)
    elif style == 'FrostBloom':
        for i in range(6):
            a = i * math.tau / 6
            x1,y1 = 128+30*math.cos(a),128+30*math.sin(a)
            x2,y2 = 128+106*math.cos(a),128+106*math.sin(a)
            draw.line((x1,y1,x2,y2), fill=color, width=8)
            draw.polygon([(x2,y2-15),(x2+12,y2),(x2,y2+15),(x2-12,y2)], outline=color, width=4)
        draw.polygon([(128,70),(151,128),(128,186),(105,128)], outline=color, width=7)
    elif style == 'ThunderBloom':
        for i in range(6):
            a = i * math.tau / 6
            points = []
            for j,radius in enumerate((20,48,42,82,72,112)):
                aa = a + (0.09 if j%2 else -0.09)
                points.append((128+radius*math.cos(aa),128+radius*math.sin(aa)))
            draw.line(points, fill=color, width=6)
        draw.polygon([(128,65),(151,128),(128,191),(105,128)], outline=color, width=7)
```

Place these branches before the existing final `else` so Prism behavior remains unchanged.

- [x] **Step 3: Generate and inspect**

Run:

```bash
python3 docs/py/generate_vela_textures.py --verify
```

Expected: 9 BLP files pass. Open `docs/art/vela/previews/vela-textures.png` and the three new source PNG files with `ReadMediaFile`; adjust clipped symbols before modeling.

---

### Task 2: Bloom Geometry, Animation, Conversion, and Previews

**Files:**
- Modify: `docs/blender/build_vela_effects.py`
- Modify: `docs/py/validate_vela_models.py`
- Create: `docs/py/compose_vela_previews.py`
- Create: three BLEND/MDL/MDX models and preview PNG files.

**Interfaces:**
- Reuses: `combine`, `octahedron`, `radial_runes`, `mesh_object`, `add_sequence`, `key_root`, `render_preview`, `export_model`.
- Produces: `build_bloom_geometry(name)` and bloom handling in `animate_model(name, root)`.

- [x] **Step 1: Add reusable ribbon and crystal geometry**

```python
def ribbon_path(points, widths, tangent):
    verts, faces = [], []
    for point,width in zip(points,widths):
        verts += [
            (point[0]+tangent[0]*width/2,point[1]+tangent[1]*width/2,point[2]),
            (point[0]-tangent[0]*width/2,point[1]-tangent[1]*width/2,point[2]),
        ]
    for i in range(len(points)-1):
        a = i*2
        if widths[i] == 0:
            faces.append((a,a+1,a+3))
        elif widths[i+1] == 0:
            faces.append((a,a+1,a+2))
        else:
            faces.append((a,a+1,a+3,a+2))
    return verts,faces

def crystal_at(angle, distance, radius, height):
    cx,cy = distance*math.cos(angle),distance*math.sin(angle)
    lean = radius*1.4
    verts = [
        (cx+lean*math.cos(angle),cy+lean*math.sin(angle),height),
        (cx+radius,cy, height*0.32),
        (cx,cy+radius, height*0.32),
        (cx-radius,cy, height*0.32),
        (cx,cy-radius, height*0.32),
        (cx,cy,0),
    ]
    faces = [(0,1,2),(0,2,3),(0,3,4),(0,4,1),(5,2,1),(5,3,2),(5,4,3),(5,1,4)]
    return verts,faces
```

- [x] **Step 2: Implement three distinct bloom builders**

```python
def build_bloom_geometry(name):
    if name == 'VelaBloomFire':
        parts = [octahedron(26,38), radial_runes(12,105,5,10,10)]
        for i in range(6):
            a = i*math.tau/6
            points = []
            for radius,z in ((24,5),(38,24),(50,52),(58,82),(72,112)):
                points.append((radius*math.cos(a),radius*math.sin(a),z))
            parts.append(ribbon_path(points,(16,25,22,11,0),(-math.sin(a),math.cos(a),0)))
        return combine(*parts)
    if name == 'VelaBloomFrost':
        parts = [octahedron(24,24), radial_runes(12,108,7,15,5)]
        for i in range(6):
            height = (86,116,98,132,92,122)[i]
            parts.append(crystal_at(i*math.tau/6,46,13,height))
        return combine(*parts)
    if name == 'VelaBloomThunder':
        parts = [octahedron(27,38), radial_runes(8,102,10,18,24)]
        for i in range(6):
            a = i*math.tau/6
            points = []
            for j,(radius,z) in enumerate(((18,38),(42,52),(62,34),(82,48),(103,23),(126,36))):
                aa = a + (0.12 if j%2 else -0.12)
                points.append((radius*math.cos(aa),radius*math.sin(aa),z))
            parts.append(ribbon_path(points,(9,8,7,6,5,0),(1,0,0)))
        return combine(*parts)
    raise ValueError(name)
```

Add these calls at the start of `build_geometry(name)`:

```python
    if name.startswith('VelaBloom'):
        return build_bloom_geometry(name)
```

- [x] **Step 3: Add textures, UV radii, and impact animation**

Extend `TEXTURES` with matching `vela\textures\<name>.blp` paths and set `UV_RADII` to Fire 88, Frost 120, Thunder 150. At the start of `animate_model`, after the shared frame-0 key, use:

```python
    if name.startswith('VelaBloom'):
        key_root(root,1,0.08,0)
        key_root(root,4,1.16,24)
        key_root(root,6,1.0,42)
        key_root(root,8,1.04,55)
        key_root(root,12,1.0,82)
        key_root(root,14,1.0,82)
        key_root(root,20,0.03,150)
        add_sequence('Birth',0,6,True)
        add_sequence('Stand',6,12,False)
        add_sequence('Death',14,20,True)
        bpy.context.window_manager.mdl_sequence_refreshing = False
        return
```

Keep the shared guard set to True before this branch and False before return. For bloom previews only, aim the camera at Z=35 so tall fire/frost geometry is not clipped.

- [x] **Step 4: Build, convert, and validate**

```bash
"$HOME/Applications/Blender-3.4.1.app/Contents/MacOS/Blender" --background --python docs/blender/build_vela_effects.py
for mdl in docs/art/vela/mdl/*.mdl; do
  name="$(basename "${mdl%.mdl}")"
  "$HOME/.cargo/bin/war3mdlx" --mdl2x -f "$mdl" "map/resource/vela/models/$name.mdx"
done
python3 docs/py/validate_vela_models.py
```

Make validator output counts dynamic with `len(MODEL_MDXS)` and `len(TEXTURE_BLPS)`. Expected: 9 MDX 800, three unique sequences each, 9 relative texture references.

- [x] **Step 5: Generate composite previews and inspect**

Create `compose_vela_previews.py` using Pillow. Overlay each 512×512 bloom preview over `VelaRuneRing.png`, resizing blooms to 384×384 and centering them; label the result as a composition preview. Also rebuild `vela-models.png` as a 3×3 sheet from all `MODEL_MDXS`.

Run:

```bash
python3 docs/py/compose_vela_previews.py
```

Open `vela-elemental-blooms.png` and `vela-models.png` with `ReadMediaFile`. Fire must show six rising petals, frost six vertical crystals, thunder six jagged ribbons. Adjust geometry and rerun if any element is only a recolored core.

---

### Task 3: Integrate Bloom Effects into Q/W/E/R

**Files:**
- Modify: `scripts/modules/skills/hero_vela.lua`

**Interfaces:**
- Produces: `ELEMENT_BLOOM_FX` mapping `fire/frost/thunder` to the three model paths.

- [x] **Step 1: Add the Lua mapping**

```lua
local ELEMENT_BLOOM_FX = {
    fire = [[vela\models\VelaBloomFire.mdx]],
    frost = [[vela\models\VelaBloomFrost.mdx]],
    thunder = [[vela\models\VelaBloomThunder.mdx]],
}
```

- [x] **Step 2: Integrate Q and W**

Q adds after its rune ring:

```lua
Bridge.Effect.timed(ELEMENT_BLOOM_FX[element] or ELEMENT_BLOOM_FX.fire, tx, ty, 1.1, { scale = 1.15 }, { core = true })
```

W replaces its standalone original `ELEMENT_FX` call with:

```lua
Bridge.Effect.timed(ELEMENT_BLOOM_FX[st.element] or ELEMENT_BLOOM_FX.fire, hx, hy, 0.55, { scale = 0.45, z = 12 }, { core = true })
```

- [x] **Step 3: Integrate E and R**

E adds after its Nova ring:

```lua
Bridge.Effect.timed(ELEMENT_BLOOM_FX[element] or ELEMENT_BLOOM_FX.fire, cx, cy, 1.0, { scale = 1.5 }, { core = true })
```

Each R wave adds after its pillar and before the original `ELEMENT_FX`:

```lua
Bridge.Effect.timed(ELEMENT_BLOOM_FX[element] or ELEMENT_BLOOM_FX.fire, tx, ty, 1.1, { scale = 1.55 }, { core = true })
```

Reduce that original R `ELEMENT_FX` scale from 2.2 to 1.6 to control overdraw. Do not change its 1.2-second duration or any timer.

- [x] **Step 4: Update comments and run the Lua harness**

Update Q/W/E/R header comments to mention element bloom. Run `luac -p` and the existing `/tmp/vela_logic_harness.lua`. Adjust only harness assertions that assumed a fixed visual call position; add assertions that Q/E and each R wave use the current element bloom. All damage and delay assertions must remain unchanged.

---

### Task 4: Imports, Reuse Documentation, and Final Verification

**Files:**
- Modify: `docs/自定义英雄视觉资源制作流程.md`
- Modify: `docs/新框架说明.md`
- Modify: `.agents/skills/building-war3-models/SKILL.md`
- Modify: `.agents/skills/building-war3-models/references/cross-platform.md`
- Modify: `docs/superpowers/specs/2026-12-02-vela-elemental-impact-design.md`
- Modify: `map/table/imp.ini` through the synchronizer only.

- [x] **Step 1: Synchronize 38 imports**

```bash
python3 docs/py/sync_vela_imports.py
python3 docs/py/sync_vela_imports.py
```

Expected: 38 resources, each escaped INI path exactly once.

- [x] **Step 2: Update reusable counts and preview commands**

Replace Vela's old 32-resource/6-model/6-texture counts with 38/9/9 in the framework guide, workflow, and skill. Add:

```bash
python3 docs/py/compose_vela_previews.py
```

Document the three bloom models, their roles in Q/W/E/R, and the fact that Blender previews do not include original War3 effects unless explicitly composited.

- [x] **Step 3: Run all checks**

```bash
python3 docs/py/generate_ui_textures.py --verify
python3 docs/py/generate_vela_icons.py --verify-only
python3 docs/py/generate_vela_textures.py --verify-only
python3 docs/py/validate_vela_models.py
python3 docs/py/sync_vela_imports.py
python3 docs/py/compose_vela_previews.py
luac -p scripts/modules/skills/hero_vela.lua
luac -p scripts/ui/panel_hero_status.lua
LUA_PATH='./scripts/?.lua;./scripts/?/init.lua;;' lua /tmp/vela_logic_harness.lua
git diff --check
git status --short
```

Assert all 38 resources exist and are registered once; no PNG/MDL/BLEND/BLEND1 exists under `map/resource/vela/`; generated source backups are removed.

- [x] **Step 4: Record final status**

Set the enhancement design status to implementation and macOS verification complete, pending KKWE visual/gameplay/multiplayer validation. Report the three previews and exact unverified game items. Do not commit automatically.

---

### Task 5: Match Effect Radius and Add Positional Audio

**Files:**
- Modify: `scripts/modules/skills/hero_vela.lua`
- Modify: `scripts/bridge/engine_bridge.lua`
- Modify: `docs/自定义英雄视觉资源制作流程.md`
- Modify: `.agents/skills/building-war3-models/SKILL.md`
- Modify: `.agents/skills/building-war3-models/references/cross-platform.md`
- Modify: `docs/superpowers/specs/2026-12-02-vela-elemental-impact-design.md`

- [x] **Step 1: Share Q/E/R radii between targeting and visuals**

Use `AREA_Q=260`, `AREA_E=380`, `AREA_R=420` in `enumInRange`. Scale RuneRing/NovaRing/PrismArray by area divided by measured radii 140/180/190. Scale fire/frost/thunder blooms by area divided by 110/115.5/126. W stays small because it has no area damage.

- [x] **Step 2: Add throttled positional audio**

Add `Bridge.PlaySoundAt(path, x, y, z, cooldown)` using 3D `CreateSound`, `SetSoundPosition`, distance parameters, volume 105, `StartSound`, and `KillSoundWhenDone`. Vela uses FlameStrike/FrostNova/ChainLightning for fire/frost/thunder and Starfall for R's opening. Play once per cast or wave, never per target.

- [x] **Step 3: Verify actual call parameters**

Extend `/tmp/vela_logic_harness.lua` to record `enumInRange` radii, timed-effect scales, and sound paths. Assert Q/E/R radii and all model-scale formulas, plus one sound for Q/W/E and one opening plus one per wave for R. Run `luac -p` on both modified Lua files and execute the harness.

- [x] **Step 4: Update reusable guidance and rerun all checks**

Document the radius formula and positional-audio rules in the workflow and skill. Run all BLP/MDX/import/Lua checks, remove BLEND1 files, run `git diff --check`, and leave KKWE sound-path/playback/multiplayer checks explicitly unverified.
