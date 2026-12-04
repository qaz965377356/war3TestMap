# 对称地形设计器与方向 A 精致要塞风地形设计规范

日期：2026-12-04。适用：KKWE 1.27a / War3 `52×52`（`-3328..3328`）洛丹伦夏季（`L`）地图。本文是仓库内地形生成器、对称布局与只读门禁的契约；协作工作流见 [AGENTS.md](../../../AGENTS.md) 与 [地形设计器与重烘焙流程](../../地形设计器与重烘焙流程.md)。

## 意图与目标

1. **版本化、可重复的地形设计器**：以仓库内声明式蓝图 [blueprint_sunwatch_symmetric.json](../../terrain/blueprint_sunwatch_symmetric.json)、Python 烘焙/校验脚本 [terrain_designer.py](../../py/terrain_designer.py) 及浏览器交互预览器 `docs/terrain/designer.html` 取代已失落的 `tools/terrain_gen/generate.js`，使地形改动可审查、可预览、可一键重烘焙。
2. **方向 A（烈阳守望 · 精致宏伟石砌要塞风）**：在保留全部既有 Lua 玩法坐标与第 4 波破阵防区契约的前提下，将原本随机朴素、全平无层的泥草地貌重塑为以 `X = 0` 为绝对镜像轴对称的秩序要塞战场。
3. **绝对安全与零玩法回归**：仅使用经过核验的 War3 1.27a 原生 12 槽地砖与 8 种安全原生装饰物（不引用失效自定义 `w3d` 条目）；保证三路宽度、石桥通行、玩家可建塔区与所有 NPC/出生点/刷怪点净空。

## 非目标与反目标

- **非目标**：不修改任何 `scripts/config/` 或 `scripts/modules/` 中的玩法坐标；不修改 `物编.xlsx`、`war3map.w3d` 或 `war3map.mmp`；不在运行期通过 Lua 触发器动态铺砖。
- **反目标**：禁止在可通行战区内制造斜向悬崖或无坡道高低断层；禁止设置 `0x04` 禁飞标记；禁止将 Pillow/numpy 设为 `check_gameplay.py` 或 CI `--verify-only` 的必选依赖。

## 方案对比与选型

| 方案 | 优点 | 缺点 / 权衡 | 结论 |
|---|---|---|---|
| **方向 A：宏伟石砌要塞风（采用）** | 12 槽地砖层次分明（大理石中轴、方砖广场、砖石镶边、修剪草坪、北境荒芜黑石）；正交高台围墙与四角堡垒围合边界；笔直护城运河配三座拱形石桥；灯柱/花圃/树阵秩序感强 | 装饰物与分区几何更精细，需自动化校验对称性、地标净空与寻路宽度 | **采用**，配合自动化门禁消除手工错位风险 |
| **方向 B：克制清爽竞技场风** | 仅平铺道路与简洁林带，实现成本更低 | 缺乏要塞仪式感、层次感与高台围合，难以扭转“朴素”观感 | 未采用 |

## 验收契约（`TR1–TR6`）

| 编号 | 要求描述 | 门禁 / 验收方式 |
|---|---|---|
| `TR1` | 仓库内置声明式对称蓝图、纯标准库核心烘焙器与交互式 HTML 设计器 | `docs/terrain/blueprint_sunwatch_symmetric.json`、`docs/py/terrain_designer.py`、`docs/terrain/designer.html` 齐备且可一键生成 |
| `TR2` | 方向 A 精致建筑化分区：12 槽地砖、正交外圈悬崖堡垒、北部高台荒芜亡灵要塞、横贯运河与三座石桥、中央烈阳主城双塔基座、东西对称演武庭院、南部盟友后勤兵营及烘焙阴影 | 检查 `war3map.w3e` / `doo` / `shd` 及 `docs/art/terrain_preview.png` 视觉呈现 |
| `TR3` | 围绕 `X = 0` 的严格左右数学镜像对称：`war3map.w3e`（地砖、悬崖层、水体、荒芜、高度误差 ≤ 1）、`war3map.wpm`（逐格字节精确镜像）、`war3map.doo`（所有 `|x| > 1` 装饰物均存在精确镜像点） | `terrain_designer.py --verify-only` 自动逐项断言 |
| `TR4` | 零玩法坐标偏移与无障碍寻路：`208×208` `war3map.wpm` 上满足膨胀半径（≥96 码半宽）BFS 连通（三路刷怪点/地穴 ↔ 主城 ↔ 敌方主城 ↔ 盟友基地 ↔ 泉水/商店/宠物/试炼场），中路桥宽 ≥ 896、边路桥宽 ≥ 640，无 `0x04` 禁飞格，无装饰物侵占任何地标净空，主城防御环带 ≥ 25% 可建塔 | `terrain_designer.py --verify-only` + `tests/test_terrain_designer.py` |
| `TR5` | 同步生成 `256×256` BLP1 JPEG 高清小地图 `map/resource/war3mapMap.blp` 与视觉/诊断预览图 `docs/art/terrain_preview.png`、`docs/art/terrain_diagnostic.png` | `war3_art_lib.verify_blp1` + `--verify-only` BLP1 头与 JPEG 标记校验 + 人工看图 |
| `TR6` | 纯标准库 `--verify-only` 接入 `docs/py/check_gameplay.py`，补充 `tests/test_terrain_designer.py` 正反例测试，同步更新 `scripts/modules/terrain.lua`、`AGENTS.md` 与 `docs/地形设计器与重烘焙流程.md` | `python3 docs/py/check_gameplay.py` 全绿通过 |
