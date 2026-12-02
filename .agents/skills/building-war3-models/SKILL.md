---
name: building-war3-models
description: Use when creating, exporting, converting, or importing custom Warcraft III 1.27a/KKWE models with Blender on macOS or Windows, especially for MDL/MDX 800, BLP textures, effect animations, imp.ini paths, invisible effects, duplicate sequences, impact/range/audio review, or repeatable cross-platform builds.
---

# 使用 Blender 制作 War3 模型

## 核心原则

使用**已验证的固定工具链**，不要在交付前临时换最新版 Blender 或未经验证的转换器：

```text
Blender 3.4.1 + tw1lac/mdl-exporter 3.4
  → MDL FormatVersion 800
  → war3mdlx
  → MDX 800 + BLP1
  → 项目资源目录与 imp.ini
  → KKWE 游戏内验收
```

开始制作前，阅读 [references/cross-platform.md](references/cross-platform.md) 获取 macOS/Windows 安装与命令。项目内完整实例和美术流程见 `docs/自定义英雄视觉资源制作流程.md`、`docs/blender/build_vela_effects.py`。

## 何时使用

- 用 Blender 新建技能特效、法阵、投射物、Buff 或装饰模型。
- 把 BLEND/MDL/OBJ 等来源转成 War3 1.27a 可用的 MDX 800。
- 需要在 macOS 与 Windows 之间复用同一套源文件和生成脚本。
- 遇到绿色方块、模型不可见、贴图丢失、动画重复、序列速度异常或路径错误。

不适用于只修改现成物编字段；那应使用 `modifySlk`。纯图标制作可复用本流程的 BLP 部分，但不必创建 Blender 场景。

## 必须遵守

1. **先探针后正式模型**：先导出单个面片并完成 MDL→MDX→往返转换，再批量建模。
2. **固定经典格式**：War3 1.27a 使用 MDX 800 和 BLP1，不导入 Reforged MDX 1000/1100 或 BLP2。
3. **源文件与游戏资源分离**：PNG/BLEND/MDL 放 `docs/art/<hero>/`；最终 BLP/MDX 放 `map/resource/<hero>/`。
4. **路径唯一来源**：文件名集中在 `docs/py/<hero>_asset_manifest.py`；Lua/物编使用单反斜杠，`imp.ini` 写双反斜杠。
5. **物编只改 `物编.xlsx`**：禁止直接改生成的 SLK 或地图物编文件。
6. **不以预览代替游戏验收**：Blender 预览、文件头和 Lua 桩通过，不等于 KKWE 中可用。
7. **先定义风格与力量感**：保留魔兽式符文、元素材质和清晰剪影；用展开、过冲、命中与收束形成节奏，不能只换色、加亮度或堆透明层。
8. **明确原创与原版的分工**：原创模型负责轮廓、识别和范围，原版效果负责元素材质与重击，音效负责节奏；记录路径、职责和爆发时点，避免双方重复表达同一层。

## 快速执行

| 阶段 | 必做动作 | 通过证据 |
| --- | --- | --- |
| 环境 | 安装 Blender 3.4.1、3.4 分支导出器、war3mdlx | 单面片成功转换 |
| 表现设计 | 记录元素剪影、原创/原版分工、爆发帧、范围常量和音效 | 有组合分工表，不靠换色或堆亮度 |
| 图标/纹理 | 复用项目 BLP 编码器，RGBA 用 FASTOCTREE | 反解像素和 mipmap 通过 |
| 几何 | 独立 Scene、Bone_Root、相对贴图路径、轻量网格 | 单模型 ≤500 三角面、≤2 geoset |
| UV | 按纹理圆环真实像素半径计算 UV 半径 | 外圈和符文都可见 |
| 动画 | 成对时间线标记；`name` 与 `seq_name` 同设；构建时暂停自动同步 | 每个预期序列恰好一份 |
| 转换 | MDL→MDX，并做一次 MDX→MDL 往返 | MDX 800、序列和路径不变 |
| 导入 | 同步 `imp.ini`，按需改物编与 Lua | 文件存在、路径唯一、无重复项 |
| 范围/音效 | 伤害半径与模型缩放共用常量；3D 音效按施法/波次触发 | 外圈半径一致，无逐目标叠音 |
| 验收 | Lua 语法/逻辑检查，随后 KKWE 实测 | 无绿色方块、动画和性能正确 |

## 项目实例

维拉已经提供可复制的实现：

- `docs/py/vela_asset_manifest.py`：38 项资源清单，含 9 模型与 9 纹理。
- `docs/py/generate_vela_icons.py`：20 张 BTN/DISBTN 与状态栏 BLP。
- `docs/py/generate_vela_textures.py`：模型纹理及二进制校验。
- `docs/blender/build_vela_effects.py`：独立场景、UV、材质、动画、预览和 MDL。
- `docs/py/validate_vela_models.py`：MDX 800、序列唯一性与相对路径检查。
- `docs/py/sync_vela_imports.py`：幂等同步及 INI 转义。
- `docs/py/compose_vela_previews.py`：九模型总览和元素绽放合成预览。

复制时保留目录边界、校验和动画同步保护，只替换英雄键名、图案、几何、颜色与文件名。

## 常见错误

| 错误 | 正确处理 |
| --- | --- |
| 使用最新 Blender 再寻找兼容插件 | 使用已验证的 3.4.1 与 3.4 分支；升级必须先重跑探针 |
| 用 `raw[4:8]` 当 MDX 版本 | `raw[4:8]` 是 `VERS`；版本在 `raw[12:16]`，小端值必须为 800 |
| 只检查 MDL 文本，不检查最终 MDX | 对最终 MDX 验头、路径，并做往返转换 |
| 只做 Stand，忽略创建/销毁表现 | 按 KKWE 实际播放验证 Birth/Stand/Death；不要套用未经实测的通用假设 |
| 手工加序列却不设 `name` | 同时设置 `name` 和 `seq_name`，并在构建期间暂停自动同步 |
| 模型只剩中心或符文点 | 检查 UV 是否采样到透明区，不要先增大亮度 |
| `imp.ini` 与 Lua 使用相同文本转义 | Lua/物编单反斜杠，INI 双反斜杠 |
| 同构换色或只增加亮度/透明度 | 为元素设计不同剪影，用展开→过冲→命中→收束建立力量感，并控制遮挡 |
| 原创与原版同时重复表达命中 | 记录各自职责和爆发帧；原创管轮廓/范围，原版管材质/重击，音效管节奏 |
| 凭预览感觉设置技能范围 | 从 MDL 顶点计算最大 XY 半径，按作用半径÷模型半径缩放，并与伤害筛选共用常量 |
| 每个命中目标都播放音效 | 只按施法/阶段/波次播放 3D 音效，使用节流与结束回收 |
| 模型预览里看不到原版元素爆裂 | 预览只含原创 MDX；原版效果由 Lua 叠加，完整表现必须进 KKWE 检查 |
| 在 macOS 上声称完成游戏验收 | Windows/KKWE 实测缺失时明确标记未验证 |
