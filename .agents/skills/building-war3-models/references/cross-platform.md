# macOS 与 Windows 的 War3 模型制作、规范与命令

## 1. 工具版本与发现

| 工具 | 版本 | 作用 |
| --- | --- | --- |
| Blender | 3.4.1 | 几何、UV、材质、动画、预览 |
| tw1lac/mdl-exporter | `3.4` 分支 | 导出 MDL FormatVersion 800 |
| war3mdlx | 1.1.0 | MDL ↔ MDX |
| Python | 3.9+，Pillow、openpyxl | BLP1、后处理、校验、物编 |
| Lua | 5.3/5.5（语法检查） | `luac -p` 检查与逻辑桩测试 |

通用基础库 `docs/py/war3_art_lib.py` 会自动查找环境变量 `BLENDER` / `WAR3MDLX` 或默认安装路径；不要在未重跑探针前升级 Blender 或导出器。

## 2. macOS 安装

Apple Silicon 使用 `macos-arm64.dmg`；Intel Mac 改用同目录 `blender-3.4.1-macos-x64.dmg`。

```bash
mkdir -p "$HOME/Applications" /tmp/war3-art-tools
curl -fL https://download.blender.org/release/Blender3.4/blender-3.4.1-macos-arm64.dmg \
  -o /tmp/war3-art-tools/blender.dmg
hdiutil attach /tmp/war3-art-tools/blender.dmg -mountpoint /tmp/war3-art-tools/mount
ditto /tmp/war3-art-tools/mount/Blender.app "$HOME/Applications/Blender-3.4.1.app"
hdiutil detach /tmp/war3-art-tools/mount

git clone --depth 1 --branch 3.4 --single-branch \
  https://github.com/tw1lac/mdl-exporter.git /tmp/war3-art-tools/mdl-exporter
mkdir -p "$HOME/Library/Application Support/Blender/3.4/scripts/addons"
ditto /tmp/war3-art-tools/mdl-exporter/export_mdl \
  "$HOME/Library/Application Support/Blender/3.4/scripts/addons/export_mdl"

brew install rust lua
cargo install War3Mdlx --version 1.1.0 --locked
python3 -m pip install Pillow openpyxl

"$HOME/Applications/Blender-3.4.1.app/Contents/MacOS/Blender" --background --python-exit-code 1 \
  --python-expr "import addon_utils,bpy; addon_utils.enable('export_mdl',default_set=True,persistent=True); bpy.ops.wm.save_userpref(); print(bpy.ops.export.mdl_exporter.get_rna_type().identifier)"
```

## 3. Windows 安装

- Blender 3.4.1 Windows x64：https://download.blender.org/release/Blender3.4/blender-3.4.1-windows-x64.msi
- Rust：`winget install Rustlang.Rustup` 并安装 stable toolchain。

```powershell
git clone --depth 1 --branch 3.4 --single-branch `
  https://github.com/tw1lac/mdl-exporter.git "$env:TEMP\mdl-exporter"
$addons = "$env:APPDATA\Blender Foundation\Blender\3.4\scripts\addons"
New-Item -ItemType Directory -Force $addons | Out-Null
Copy-Item -Recurse -Force "$env:TEMP\mdl-exporter\export_mdl" "$addons\export_mdl"
cargo install War3Mdlx --version 1.1.0 --locked
py -3 -m pip install Pillow openpyxl

$env:BLENDER = "C:\Program Files\Blender Foundation\Blender 3.4\blender.exe"
& $env:BLENDER --background --python-exit-code 1 --python-expr "import addon_utils,bpy; addon_utils.enable('export_mdl',default_set=True,persistent=True); bpy.ops.wm.save_userpref(); print(bpy.ops.export.mdl_exporter.get_rna_type().identifier)"
```

## 4. 单面片探针

运行脚本前始终传 `--python-exit-code 1`（否则 Blender 脚本抛异常仍返回 0）。

```python
import tempfile
from pathlib import Path
import addon_utils, bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
addon_utils.enable("export_mdl", default_set=False, persistent=False)

probe_output = str(Path(tempfile.gettempdir()) / "war3-probe.mdl")
mat = bpy.data.materials.new("ProbeMaterial")
layer = mat.mdl_layers.add()
layer.path = r"vela\textures\VelaRunes.blp"
layer.filter_mode = "Additive"
layer.unshaded = True
layer.two_sided = True

bone = bpy.data.objects.new("Bone_Root", None)
bpy.context.collection.objects.link(bone)
mesh = bpy.data.meshes.new("ProbeMesh")
mesh.from_pydata([(-10, -10, 12), (10, -10, 12), (10, 10, 12), (-10, 10, 12)], [], [(0, 1, 2, 3)])
mesh.update()
obj = bpy.data.objects.new("Probe", mesh)
bpy.context.collection.objects.link(obj)
obj.parent = bone
obj.data.materials.append(mat)

bpy.context.scene.timeline_markers.new("Birth", frame=0)
bpy.context.scene.timeline_markers.new("Birth", frame=1)
bpy.ops.export.mdl_exporter(filepath=probe_output, global_scale=1.0, use_skinweights=False)
```

执行后用 `war3mdlx --mdl2x` 和 `--mdx2l` 完成往返验证。

## 5. 一键构建与自动校验命令

项目已提供多英雄通用总流水线 `docs/py/build_war3_assets.py`（自动发现 `docs/py/*_asset_manifest.py` 并串联 UI、各英雄美术及全量 `luac` 检查）和维拉快捷入口 `docs/py/build_vela_assets.py`：

```bash
# macOS / Windows 全项目通用构建与全量校验（UI + 全部英雄 + scripts/**/*.lua）
python3 docs/py/build_war3_assets.py --all          # Windows 可用 py -3
python3 docs/py/build_war3_assets.py --all --verify-only

# 指定单个英雄构建或校验（例如维拉）
python3 docs/py/build_war3_assets.py --hero vela
python3 docs/py/build_war3_assets.py --hero vela --verify-only
python3 docs/py/build_vela_assets.py --verify-only

# 单独校验模块
python3 docs/py/validate_vela_models.py
python3 docs/py/generate_ui_textures.py --verify
luac -p scripts/bridge/engine_bridge.lua
luac -p scripts/modules/skills/hero_vela.lua
luac -p scripts/ui/panel_hero_status.lua
```

## 6. 建模、贴图、UV 与 Blender 导出深层要点

### 6.1 多模型隔离与归零导出（防止动画串台与缩放烘焙）
1. 在批量脚本的每个模型循环开头调用：
   ```python
   bpy.ops.wm.read_factory_settings(use_empty=True)
   addon_utils.enable("export_mdl", default_set=False, persistent=False)
   bpy.context.preferences.filepaths.save_version = 0  # 不产出 .blend1
   ```
   原因：`tw1lac/mdl-exporter 3.4` 在 `use_actions=False` 时写死取 `bpy.data.actions[0]`。不清整库会导致后继模型全部导出首个模型的动画，且 `Bone_Root` 会变成 `Bone_Root_001`..`_008`。
2. 调用 `bpy.ops.export.mdl_exporter` 之前暂存并解绑 `bone.animation_data.action = None`，将骨骼 `location/rotation_euler/scale` 置为单位变换并 `bpy.context.view_layer.update()`，导出后立即恢复再去保存 `.blend` 和渲染预览。原因：`export_mdl` 在 `BpySceneObjects.py` 会把父骨骼当前帧的 `matrix_world` 直接烘焙到网格顶点坐标并反向乘进旋转轨道，若第 0 帧为 `0.15` 倍缩小时直接导出，静态网格与范围就会被缩成 `0.15` 倍。
3. 成长/爆发型模型在 `frame 0` 直接从小比例（如 `0.12~0.18`）起步，不在 `frame 0` 设 `1.0` 再在 `frame 1` 跳回 `0.12`（否则游戏内 0ms 会闪一下满尺寸）。

### 6.2 `FilterMode` 选型、黑底预乘与 BLP1 量化
| `FilterMode` | 适用场景 | 贴图底色要求 |
| --- | --- | --- |
| `Additive` | 法阵、光环、火焰、闪电、冰晶绽放 | **透明区 RGB 必须预乘到纯黑 `(0,0,0)`** |
| `AddAlpha` | 需要叠加高亮同时靠 Alpha 裁切边缘 | 同样建议黑底预乘，兼容各种查看器 |
| `Blend` | 烟雾、实体半透薄膜 | 常规直通 RGBA + 8-bit Alpha |
| `Transparent` | 锐利镂空、草叶、符文片 | 1-bit Alpha 阈值边缘 |

- BLP1 编码调用 `war3_art_lib.premultiply_additive` + `war3_art_lib.quantize_rgb_keep_alpha(zero_transparent_rgb=True)`：Alpha 保存在独立 `alphaList` 字节流中，绝不能和 RGB 一起进 `FASTOCTREE`（否则会导致 `alpha_min > 0` 产生全图底雾）。
- Blender 预览材质使用 `ShaderNodeEmission` + `ShaderNodeAddShader(TransparentBSDF, Emission)`，并把渲染 World 设为纯黑 `(0,0,0)`、`film_transparent = False`、`view_transform = 'Standard'`；如果贴图透明区忘记置黑，预览图会整块发亮，不再被 Alpha 遮掩。

### 6.3 贴图复用（`GeosetAnim`）、淡入淡出（`Layer Alpha`）与包体预算
- 同构异色特效（如火/冰/雷法球）**禁止复制 3 张几乎相同的 256×256 贴图**：共用 1 张 128×128 白底贴图 + 通过 `war3_art_lib.patch_mdl(..., geoset_color_rgb=...)` 注入 `ConstantColor` 和 `GeosetAnim { static Color { b, g, r }, GeosetId 0 }`（MDL 未传 `--mdl-rgb` 时顺序为 **BGR**）。
- 所有特效通过 `patch_mdl(..., alpha_keys=[(0, 0.0), (66, 1.0), ...])` 注入 `Layer Alpha` 关键帧，使出生和消亡顺滑淡入淡出。
- 单张简单法阵/条带贴图优先用 `128×128`（约 44KB），复杂大法阵才用 `256×256`（约 176KB）。

### 6.4 3D 局部 UV、地面防穿模与方向性模型规范
- **UV 分工**：地面圆环使用顶视平面 UV（`UV 半径 = 几何外半径 × 贴图半边像素 ÷ 纹理圆环半径像素`）；竖向火焰瓣、立体冰晶柱、锯齿雷带与弹道必须采用局部 `(u, v)` 条带 UV，且注意 `export_mdl` 会执行 `uv[1] = 1 - uv[1]` 翻转（PNG 顶部 `y=0` 对应 Blender UV `v=1` 即尖端，PNG 底部对应 `v=0` 即底座）。
- **地面 Z-fighting**：地面法阵/预警圈网格默认抬高 `z = 12..20` 脱离地表平面。
- **方向性模型与坐标系**：
  - Blender/War3 中面向角 `0°` 对齐 +X（正东）还是 +Y（正北）需与游戏侧统一。当前项目 [scripts/xg/effect.lua](../../../scripts/xg/effect.lua) 设定 `Effect.YAW_OFFSET_DEG = -270`（即默认 War3 特效朝向 270° 南向）。制作方向性弹道/斩击/扇形冲击波模型时，保持模型前向朝 `-Y`（南向）或在接入代码显式校准 `yawDeg` 并在 KKWE 实测朝向。
  - **挂点与视锥裁切**：常用单位挂点为 `origin`（脚底）、`chest`（胸口）、`overhead`（头顶）、`weapon`（武器）、`head`；MDL 需确保 `BoundsRadius` 覆盖真实活动半径（否则模型移到屏幕边缘会整块闪烁消失）。

### 6.5 `tw1lac/mdl-exporter 3.4` 进阶能力与已知坑
- 支持导出：`ParticleEmitter2`、`Billboard`（公告板朝向镜头）、`EventObject`（如 `SND*` / `UBR*`）、骨骼层级。
- 上游已知缺陷（修改脚本或排错时留意）：
  1. `BpySceneObjects.py:113` 存在 `particle_settings.emtitter_type == 'RibbonEmitter'` 拼写错误，导致原生 `RibbonEmitter` 无法导出，条带拖尾建议用带局部 UV 的动态网格条带或 `ParticleEmitter2` 替代；
  2. `from_scene.py:82` 将 `use_skinweights` 与 `use_const_color` 实参顺序传反，因此 `ConstantColor` / `GeosetAnim` 建议统一在 MDL 导出后由 `war3_art_lib.patch_mdl` 注入并经 `war3mdlx` 往返校验。

## 7. 游戏内使用、范围、音效与同步规则

### 7.1 `Bridge.Effect` 生命周期与高度陷阱
- 限时/一次性技能特效走 `Bridge.Effect.timed(path, x, y, duration, optsOrScale, { core = true })` 或 `Bridge.Effect.onUnit(...)`；
- 常驻或持续移动特效走 `Bridge.Effect.attach(...)` / `Bridge.Effect.create(...)`，并统一登记表在切换、死亡、复活、游戏结束时调用 `Bridge.Effect.destroy(fx)`；
- **严禁把微小的地面抬高值（如 `{ z = 8 }`）传给 `Bridge.Effect.timed/create` 的 `opts.z`**：`EXSetEffectZ` 接收的是**世界绝对 Z 坐标**而非相对地形高度，在有高程起伏或高地斜坡上会把特效直接埋进地下。需要脱离地表时在建模阶段抬升顶点 `z=12..20`，或结合地形高度采样 `GetLocationZ` 后再相加。

### 7.2 范围约束
```text
模型缩放 = 技能实际作用半径 ÷ MDL 顶点实测最大 XY 半径
```
- 维拉 Q/E/R 作用半径 260/380/420；符文环/收缩环/棱镜星阵为 140/180/190；火/冰/雷绽放为 110/115.5/126。
- `validate_vela_models.py` 会直接解析 `hero_vela.lua` 常量并与导出 MDL 实测顶点半径比对（容差 `<= 0.5`）。

### 7.3 音效与联机确定性时钟
- 播放 3D 位置音效走 `Bridge.PlaySoundAt(path, x, y, z, cooldown)`（按施法/波次触发，不按命中目标数触发）。
- **原版 WAV 路径必须可核验**：War3 1.27a MPQ 技能音效位于 `Abilities\Spells\<种族>\<技能>\*.wav`（如 `Abilities\Spells\Human\FlameStrike\FlameStrikeBirth1.wav`、`Abilities\Spells\Undead\FrostNova\FrostNovaTarget1.wav`、`Abilities\Spells\Orc\ChainLightning\ChainLightning1.wav`、`Abilities\Spells\NightElf\Starfall\StarfallCaster1.wav`），不得凭空猜测 `Sound\Spells\...`。
- **自制音效格式**：3D 空间音效必须使用 **单声道（Mono）PCM WAV**（立体声 WAV 在 War3 中无法正常做 3D 空间衰减）；2D 界面音效可用立体声 WAV 或 MP3。
- **联机防异步**：`scripts/bridge/engine_bridge.lua` 中音效节流与非核心特效并发熔断使用基于全局常驻计时器 `TimerGetElapsed` 的 `syncNow()`，禁止用本地 `os.clock()` 决定是否创建 `Sound`/`Effect` Handle。

## 8. 导入、物编与打包边界

- `map/table/imp.ini` 写入双反斜杠，运行 `sync_vela_imports.py` 两次验证幂等性与自动清理废弃路径。
- 修改 `物编.xlsx` 后，在 Windows 使用 `tools/xlsx2slk.exe -x .\物编.xlsx -o .\map\map` 导出并 `tools/w3x2lni/w2l.exe obj .\map` 打包；`validate_vela_models.py` 检测到 `map/map/war3map.w3a` 未含最新 `BTNVela*` 时会输出 `[WARN]` 提醒。
- macOS 缺少 `tools/` 与 KKWE 时，仅可声称完成资源与源码静态验证，必须明确保留 Windows 打包与 KKWE 实测验收项。
