# macOS 与 Windows 的 War3 模型制作命令

## 1. 工具版本

| 工具 | 版本 | 作用 |
| --- | --- | --- |
| Blender | 3.4.1 | 几何、UV、材质、动画、预览 |
| tw1lac/mdl-exporter | `3.4` 分支 | 导出 MDL FormatVersion 800 |
| war3mdlx | 1.1.0 | MDL ↔ MDX |
| Python | 3.9+，Pillow、openpyxl | BLP、物编、校验 |
| Lua | 项目兼容版本；语法检查可用较新版本 | Lua 检查 |

不要在未重跑探针的情况下升级 Blender 或更换导出器。

## 2. macOS 安装

Apple Silicon 使用 `macos-arm64.dmg`；Intel Mac 改用同目录的 `blender-3.4.1-macos-x64.dmg`，其他版本保持一致。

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
```

注册插件：

```bash
"$HOME/Applications/Blender-3.4.1.app/Contents/MacOS/Blender" --background \
  --python-expr "import addon_utils,bpy; addon_utils.enable('export_mdl',default_set=True,persistent=True); bpy.ops.wm.save_userpref(); print(bpy.ops.export.mdl_exporter.get_rna_type().identifier)"
```

设置本次终端变量：

```bash
BLENDER="$HOME/Applications/Blender-3.4.1.app/Contents/MacOS/Blender"
WAR3MDLX="$HOME/.cargo/bin/war3mdlx"
PYTHON=python3
```

## 3. Windows 安装

下载并安装到固定位置：

- Blender 3.4.1 Windows x64：https://download.blender.org/release/Blender3.4/blender-3.4.1-windows-x64.msi
- 默认示例路径：`C:\Program Files\Blender Foundation\Blender 3.4\blender.exe`
- Rust 可使用 `winget install Rustlang.Rustup`，随后 `rustup toolchain install stable`。

在 PowerShell 安装插件和转换器：

```powershell
git clone --depth 1 --branch 3.4 --single-branch `
  https://github.com/tw1lac/mdl-exporter.git "$env:TEMP\mdl-exporter"
$addons = "$env:APPDATA\Blender Foundation\Blender\3.4\scripts\addons"
New-Item -ItemType Directory -Force $addons | Out-Null
Copy-Item -Recurse -Force "$env:TEMP\mdl-exporter\export_mdl" "$addons\export_mdl"
cargo install War3Mdlx --version 1.1.0 --locked
py -3 -m pip install Pillow openpyxl
```

注册插件：

```powershell
$env:BLENDER = "C:\Program Files\Blender Foundation\Blender 3.4\blender.exe"
& $env:BLENDER --background --python-expr "import addon_utils,bpy; addon_utils.enable('export_mdl',default_set=True,persistent=True); bpy.ops.wm.save_userpref(); print(bpy.ops.export.mdl_exporter.get_rna_type().identifier)"
$env:WAR3MDLX = "$HOME\.cargo\bin\war3mdlx.exe"
```

如果 Blender 安装位置不同，只调整 `$env:BLENDER`，不要改变插件版本。

## 4. 单面片探针

创建 `/tmp/war3-probe.py`（macOS）或 `$env:TEMP\war3-probe.py`（Windows）：

```python
import tempfile
from pathlib import Path
import bpy

probe_output = str(Path(tempfile.gettempdir()) / 'war3-probe.mdl')
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
mat = bpy.data.materials.new('ProbeMaterial')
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
bpy.ops.export.mdl_exporter(filepath=probe_output, global_scale=1.0, use_skinweights=False)
print(probe_output)
```

脚本会把探针 MDL 写到系统临时目录的 `war3-probe.mdl`。运行 Blender 脚本后转换：

macOS：

```bash
PROBE_DIR="${TMPDIR:-/tmp}"
"$BLENDER" --background --python /tmp/war3-probe.py
"$WAR3MDLX" --mdl2x -f "$PROBE_DIR/war3-probe.mdl" /tmp/war3-probe.mdx
"$WAR3MDLX" --mdx2l -f /tmp/war3-probe.mdx /tmp/war3-probe-roundtrip.mdl
```

Windows PowerShell：

```powershell
& $env:BLENDER --background --python "$env:TEMP\war3-probe.py"
& $env:WAR3MDLX --mdl2x -f "$env:TEMP\war3-probe.mdl" "$env:TEMP\war3-probe.mdx"
& $env:WAR3MDLX --mdx2l -f "$env:TEMP\war3-probe.mdx" "$env:TEMP\war3-probe-roundtrip.mdl"
```

探针成功后再制作正式模型。探针只证明单面片和转换通路，不证明多序列正确；正式模型必须另外检查每个预期序列的唯一性。

## 5. 正式模型构建与转换

项目维拉实例：

macOS：

```bash
"$BLENDER" --background --python docs/blender/build_vela_effects.py
mkdir -p map/resource/vela/models
for mdl in docs/art/vela/mdl/*.mdl; do
  name="$(basename "${mdl%.mdl}")"
  "$WAR3MDLX" --mdl2x -f "$mdl" "map/resource/vela/models/$name.mdx"
done
"$PYTHON" docs/py/validate_vela_models.py
"$PYTHON" docs/py/compose_vela_previews.py
```

Windows PowerShell：

```powershell
& $env:BLENDER --background --python docs/blender/build_vela_effects.py
New-Item -ItemType Directory -Force map\resource\vela\models | Out-Null
Get-ChildItem docs\art\vela\mdl\*.mdl | ForEach-Object {
  $out = Join-Path "map\resource\vela\models" ($_.BaseName + ".mdx")
  & $env:WAR3MDLX --mdl2x -f $_.FullName $out
}
py -3 docs/py/validate_vela_models.py
py -3 docs/py/compose_vela_previews.py
```

Blender 导出调用：

```python
bpy.ops.export.mdl_exporter(
    filepath=output_mdl,
    global_scale=1.0,
    use_skinweights=False,
)
```

## 6. 最终 MDX 校验

版本字段不能读错位置：

```python
from pathlib import Path

raw = Path('map/resource/vela/models/VelaPrismArray.mdx').read_bytes()
assert raw[:4] == b'MDLX'
assert raw[4:8] == b'VERS'
assert int.from_bytes(raw[8:12], 'little') == 4
assert int.from_bytes(raw[12:16], 'little') == 800
for sequence in (b'Birth\0', b'Stand\0', b'Death\0'):
    assert raw.count(sequence) == 1, sequence
assert b'vela\\textures\\VelaPrism.blp' in raw
assert b'/Users/' not in raw and b'C:\\' not in raw
```

往返转换：

macOS：

```bash
"$WAR3MDLX" --mdx2l -f \
  map/resource/vela/models/VelaPrismArray.mdx /tmp/VelaPrismArray-roundtrip.mdl
```

Windows PowerShell：

```powershell
& $env:WAR3MDLX --mdx2l -f `
  map\resource\vela\models\VelaPrismArray.mdx "$env:TEMP\VelaPrismArray-roundtrip.mdl"
```

检查往返 MDL：`FormatVersion 800`、预期 `Sequences N {`、每个序列名数量和相对贴图路径。

## 7. 项目接入

```text
源文件：docs/art/<hero>/
最终文件：map/resource/<hero>/
清单：docs/py/<hero>_asset_manifest.py
导入表：map/table/imp.ini
物编：物编.xlsx
```

路径规则：

- 纯 Lua 创建的特效模型只需要资源导入和 Lua 路径，不强制新增或修改物编；只有绑定物编 Art 字段、图标或新增对象时才修改 `物编.xlsx`。
- MDL/MDX 纹理、Lua、物编：`vela\textures\VelaPrism.blp`，单反斜杠。
- `imp.ini`：`"vela\\textures\\VelaPrism.blp",`，双反斜杠。
- 不写 `/Users/...`、盘符或本机绝对路径。
- 不在 `map/resource/<hero>/` 留 PNG、MDL、BLEND、BLEND1。

维拉同步与检查：

macOS：

```bash
"$PYTHON" docs/py/sync_vela_imports.py
"$PYTHON" docs/py/generate_vela_icons.py --verify-only
"$PYTHON" docs/py/generate_vela_textures.py --verify
luac -p scripts/modules/skills/hero_vela.lua
luac -p scripts/ui/panel_hero_status.lua
```

Windows PowerShell：

```powershell
py -3 docs/py/sync_vela_imports.py
py -3 docs/py/generate_vela_icons.py --verify-only
py -3 docs/py/generate_vela_textures.py --verify
luac -p scripts/modules/skills/hero_vela.lua
luac -p scripts/ui/panel_hero_status.lua
```

Windows 再按 `docs/新框架说明.md` 使用项目 `tools/xlsx2slk.exe` 和 `tools/w3x2lni/w2l.exe` 完成物编导出、打包和 KKWE 开图。`tools/` 被 Git 忽略，新克隆或新机器必须先向项目维护者获取与该地图匹配的 KKWE 工具目录；它不包含在 skill 或仓库中。缺少该目录时，只能完成资源与源码验证，不能声称打包或游戏验收通过。macOS 没有这些工具时，同样必须保留游戏内验收项。

Windows 的 `luac` 命令要求已有 Lua 可执行文件并加入 PATH，可先运行 `where.exe luac` 检查；不要假定 Rust 会安装 Lua。

## 8. 范围与音效

范围必须使用可计算约束：

```text
模型缩放 = 技能实际作用半径 ÷ 模型最大 XY 半径
```

- 从最终 MDL 的顶点计算模型最大 XY 半径；伤害筛选与视觉缩放共用技能半径常量。
- 维拉 Q/E/R 为 260/380/420；符文环/收缩环/棱镜星阵为 140/180/190；火/冰/雷绽放为 110/115.5/126。
- 原版中心爆裂只负责命中质感，自定义最外层法阵负责范围边界。
- 无范围技能不强制放大，例如 W 保持小型切换反馈。

音效使用项目的 3D 位置接口：

```lua
Bridge.PlaySoundAt(path, x, y, z, cooldown)
```

该接口带同路径节流、3D 位置、距离衰减、105/127 音量和播放结束回收。Q/W/E 每次施法一次当前元素音效；R 开场一次星落，每波一次当前元素音效。不要按命中目标数量播放。原版音效路径、音量与传播距离必须进入 KKWE 试听，文件存在性不能由 Lua 桩证明。

## 9. 风格、力量感与组合验收

技术格式正确不等于美术效果成立。建模前为每个技能写一张分工表：

| 字段 | 必须明确的内容 |
| --- | --- |
| 机制与元素 | 伤害/控制机制、元素材质、技能实际半径 |
| 原创模型 | 专属剪影、符文/棱镜、范围边界、绽放或收缩方式 |
| 原版效果 | 具体模型路径、负责的元素材质和中心重击，不重复制造第二道范围圈 |
| 动画节奏 | 预警/展开/过冲/命中/收束或残留，以及原创与原版的共同爆发帧 |
| 音效 | 具体原版音效路径、3D 位置、触发事件、音量与传播距离 |
| 验证 | 范围计算、调用次数、KKWE 遮挡/亮度/性能/多人检查 |

美术约束：

- 保留魔兽式符文、硬边几何、元素材质和清晰剪影；底色克制，元素色集中，避免现代霓虹和全屏泛白。
- 火/冰/雷等不同元素不能只共用几何后换色。火强调上升焰瓣，冰强调立体晶簇，雷强调折线电弧；其他元素也先确定独特轮廓。
- 力量感来自快速展开、适当过冲、原版重击、声音峰值与收束，不来自无限放大、堆透明度或逐目标重复播放。
- 原创与原版可以组合，也可以在某一层单独使用，但必须记录分工；不得让双方在同一时点重复做两个互相遮挡的中心命中。
- 原创合成预览不包含原版效果时，只能证明原创模型的轮廓和构图，不能证明最终组合效果。

KKWE 组合验收：

1. 原创与原版在设计的爆发帧共同到达峰值，或按设计明确错开。
2. 最外层边界与实际作用半径一致，中心重击不遮挡单位血条和轮廓。
3. 同一命中没有重复爆裂、重复音效或无意义的双倍透明度。
4. 声音元素与视觉元素一致，音量/距离合理，音效次数不随目标数增长。
5. 连续施法、多目标、迷雾和镜头移动下仍清晰，无明显掉帧或句柄残留。

## 10. 建模检查点

- 每模型独立 Scene，避免共享时间线状态。
- 网格父节点使用 `Bone_Root`，材质写 `material.mdl_layers`。
- 轻量模型 ≤500 三角面、≤2 geoset，纹理 ≤256×256。
- UV 按几何半径和纹理真实圆环半径对齐；透明区会导致外圈消失。
- 动画同时设置 `seq.name` 与 `seq.seq_name`。
- 构建期间 `bpy.context.window_manager.mdl_sequence_refreshing = True`，完成后恢复 `False`，避免重复序列。
- 新特效默认采用维拉的三段式：Birth 非循环、Stand 循环、Death 非循环；一次性爆裂也用这套安全默认，再在 KKWE 调整。Birth/Stand/Death 是否在创建/销毁时播放，以 KKWE 实测为准，不用通用经验替代验证。
- 清理自动生成的 `*.blend1`，不要把中间文件打进地图。
