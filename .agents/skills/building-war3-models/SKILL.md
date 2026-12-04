---
name: building-war3-models
description: Use when creating, exporting, converting, or integrating custom Warcraft III 1.27a/KKWE 3D effect models with Blender on macOS or Windows, especially for MDL/MDX 800, Additive/AddAlpha textures, GeosetAnim tinting, Layer Alpha fades, imp.ini paths, Bridge.Effect usage, deterministic sync timers, or repeatable cross-platform builds.
---

# War3 特效建模与游戏内使用

> 图标绘制、外部 PNG 转制与游戏内图标接入请使用配套技能 `.agents/skills/building-war3-icons/SKILL.md`。

## 核心原则

使用**已验证的固定工具链**，不要在交付前临时换最新版 Blender 或未经验证的转换器：

```text
Blender 3.4.1 + tw1lac/mdl-exporter 3.4
  → MDL FormatVersion 800 (+ Layer Alpha / GeosetAnim 后处理)
  → war3mdlx 1.1.0 (MDL → MDX 800 + --mdx2l 往返校验)
  → map/resource/<hero>/ + map/table/imp.ini
  → Bridge.Effect / Bridge.PlaySoundAt (syncNow 同步时钟)
  → KKWE 游戏内验收
```

开始制作前，阅读 [references/cross-platform.md](references/cross-platform.md) 获取 macOS/Windows 安装、坐标朝向、贴图/材质规格与自动校验命令。项目完整脚本与规范见 `docs/自定义英雄视觉资源制作流程.md`、`docs/py/war3_art_lib.py`、`docs/py/build_war3_assets.py`、`docs/py/build_vela_assets.py`。

## 何时使用

- 用 Blender 新建技能特效、法阵、弹道、斩击、召唤或 Buff 特效模型。
- 把 BLEND/MDL/OBJ 等来源转成 War3 1.27a 可用的 MDX 800。
- 在 Lua 中通过 `Bridge.Effect` 与 `Bridge.PlaySoundAt` 挂载、缩放、朝向旋转或回收特效与音效。
- 遇到动画串台、第 0 帧缩放烘焙/闪现、模型不可见、贴图发灰亮块、地形穿模、绿色方块或多人不同步。

不适用于纯图标制作（使用 `building-war3-icons`）或只修改现成物编字段（直接维护 `物编.xlsx` 并导出）。

## 必须遵守

1. **先探针后正式模型**：先导出单个面片并完成 MDL→MDX→往返转换，再批量建模；调用 Blender 必须加 `--python-exit-code 1` 防止脚本异常返回退出码 0。
2. **多模型构建强制整库重置**：每构建一个模型前必须执行 `bpy.ops.wm.read_factory_settings(use_empty=True)` 并重新 `addon_utils.enable("export_mdl", default_set=False, persistent=False)`。仅切换 `Scene` 会残留 `bpy.data.actions`，而 `export_mdl` 在 `use_actions=False` 时固定取 `bpy.data.actions[0]`，导致后继模型全部动画串台与 `Bone_Root_001` 污染。
3. **导出瞬间保持骨骼零变换**：`export_mdl` 导出网格时会直接烘焙父级在当前帧的 `matrix_world`。若第 0 帧包含缩小关键帧，导出前必须暂存并解绑 `bone.animation_data.action = None`、将骨骼归零为单位变换后再导出 MDL，随后恢复再保存 `.blend` 与渲染预览；成长型动画第 0 帧直接从小比例起步，不写第 0 帧满尺寸跳变。
4. **固定经典格式与路径唯一来源**：War3 1.27a 仅用 MDX 800 与 BLP1；源文件（PNG/BLEND/MDL）放 `docs/art/<hero>/`，游戏资源（BLP/MDX）放 `map/resource/<hero>/`；清单集中于 `docs/py/<hero>_asset_manifest.py`，Lua/MDL/物编写单反斜杠，`imp.ini` 写双反斜杠。
5. **Additive 黑底预乘与 RGB 独立量化**：`FilterMode Additive` 贴图必须把透明/半透区 RGB 按 Alpha 预乘到纯黑 `(0,0,0)`；BLP1 编码必须走 `war3_art_lib.quantize_rgb_keep_alpha`（仅量化 RGB、保留完整 8-bit Alpha），禁止把 RGBA 一起喂给 `FASTOCTREE`。Blender 预览材质用 `ShaderNodeEmission + ShaderNodeAddShader` 配纯黑世界暴露底色隐患。
6. **区分平面 UV 与 3D 局部 UV，复用贴图控包体**：地面法阵使用顶视平面 UV 并抬升 `z=12..20` 防 Z-fighting；竖向火焰瓣、冰晶柱、折线闪电等 3D 网格必须使用局部 `(u, v)` 条带贴图；同构异色特效共用一张白底贴图 + `GeosetAnim` `ConstantColor` 染色，并用 `Layer Alpha` 做平滑淡入淡出。
7. **先定义风格、分工、范围与音效**：建模前写明元素剪影、原创（轮廓/范围）与原版（材质/重击）分工、共同爆发帧、范围常数和音效；伤害筛选与模型缩放共用技能半径常量（`缩放 = 作用半径 ÷ MDL 最大 XY 半径`）。
8. **同步安全与游戏内使用约束**：
   - 特效生命周期由 `Bridge.Effect.timed/attach/create/destroy` 统一管理（切换/死亡/复活全回收）；
   - 禁止把相对地面高度偏移传给 `EXSetEffectZ`（它是世界绝对高度，斜坡/高地会埋入地下）；
   - 原版音效路径必须来自已验证的 MPQ listfile（如 `Abilities\Spells\...`，禁靠猜测）；自制 3D 音效用单声道 WAV、2D 用立体声 WAV；
   - 禁止用 `os.clock()` 门控会分配同步 Handle（`CreateSound`/`AddSpecialEffect`）的逻辑，必须走 `engine_bridge.lua` 的确定性游戏时钟 `syncNow()`。

## 快速执行

| 阶段 | 必做动作 | 通过证据 |
| --- | --- | --- |
| 环境 | 安装 Blender 3.4.1、3.4 导出器、war3mdlx | 单面片成功往返 |
| 表现设计 | 写元素剪影、原创/原版分工、爆发帧、范围常量、音效 | 有组合分工表，不靠换色堆亮度 |
| 纹理 | `premultiply_additive` + `quantize_rgb_keep_alpha`，≤128/256px | `alpha_min==0`，`alpha==0` 全纯黑，BLP1 反解通过 |
| 建模与导出 | 每模型重置整库、归零导出、地面 `z>=12`、3D 局部 UV、淡入淡出 | ≤500 面、≤2 geoset、骨骼唯一为 `Bone_Root` |
| 转换与门禁 | `build_war3_assets.py --all` / `--hero <h>` | UI + MDX 800 往返 + 动画 + 半径 + `luac` 全过 |
| 同步与 Lua | `sync_imp_ini` 两遍无重、检查 `物编.xlsx`/`.w3a`、`Bridge.Effect` | `luac -p` 与逻辑桩通过，无 `os.clock()` 门控 |
| 游戏验收 | Windows `xlsx2slk` + `w2l` 打包并进 KKWE 实测 | 视觉、节奏、音量、禁用态与多人无异常 |

## 项目实例（维拉与总流水线）

- 多英雄及 UI 通用总流水线：`docs/py/build_war3_assets.py`（支持 `--all`、`--hero <h>`、`--verify-only`）
- 维拉一键入口：`docs/py/build_vela_assets.py`（委托至总流水线）
- 通用基础库：`docs/py/war3_art_lib.py`
- 资源清单（36 项：20 图标 + 7 纹理 + 9 模型）：`docs/py/vela_asset_manifest.py`
- 纹理生成（128×128 黑底预乘，共 306.7KB）：`docs/py/generate_vela_textures.py`
- Blender 建模导出：`docs/blender/build_vela_effects.py`
- 全量门禁校验：`docs/py/validate_vela_models.py`
- 幂等导入同步（含旧路径清理）：`docs/py/sync_vela_imports.py`
- 预览合成：`docs/py/compose_vela_previews.py`
- 游戏内接入：`scripts/modules/skills/hero_vela.lua`、`scripts/bridge/engine_bridge.lua`

## 常见错误

| 错误 | 正确处理 |
| --- | --- |
| 只新建 Scene 不清空 `bpy.data` | 每模型前 `read_factory_settings(use_empty=True)`，防止所有模型全套第 1 个 Action |
| `frame 0` 缩放到 0.1 并直接导出 MDL | 导出前解绑 action 并归零骨骼变换，防止小缩放烘焙进静态几何 |
| 把 `RGBA` 直接交给 `FASTOCTREE` | 使用 `quantize_rgb_keep_alpha` 与 `premultiply_additive`，透明角严格 `(0,0,0)` |
| 3D 竖向条带/晶柱使用顶视平面 UV | 3D 部件用局部 `(u, v)` 条带贴图，地面圆环才用顶视 UV |
| 地面环顶点放在 `z=0` 或传小 `z` 给 `EXSetEffectZ` | 模型内地面环抬高 `z=12..20`；不给 `EXSetEffectZ` 传相对偏移当绝对世界高度 |
| `Additive` 只设缩放消失无 `Alpha` 渐变 | 通过 `patch_mdl` 注入 `Layer Alpha` 关键帧平滑淡入淡出 |
| 使用 `RibbonEmitter` 或 `ConstantColor` 导出失效 | 注意 `export_mdl 3.4` 上游拼写 bug（`emtitter_type`）与参数错位；颜色通过 `patch_mdl` 注入 |
| 用 `os.clock()` 节流 `CreateSound`/`AddSpecialEffect` | 改用 `engine_bridge.lua` 确定性 `TimerGetElapsed` 时钟 `syncNow()` |
| 凭猜测写 `Sound\Spells\*.wav` | 必须使用 MPQ listfile 验证过的路径（如 `Abilities\Spells\...`）并在 KKWE 试听 |
