# AGENTS.md · 烈阳守望协作入口（唯一规则源）

适用于在这个仓库改图的开发者和代码代理。**先读对应 spec，再选改动层，最后用同一组命令验收。** 本图的产品定位是英雄主守、塔争取回防时间；这不是其他地图模式必须继承的规则。

## 新对话 / 其他模型冷启动（3 步接手）

1. **定域读文档**：改“烈阳守望”玩法读下方对应 spec；涉及通用五层架构、存档/局外成长、或开肉鸽爬塔/生存/对抗新图，必读 [通用框架规范与新图工作流](docs/通用框架规范与新图工作流.md) 与 [通用五层魔兽框架架构、存档与局外成长设计](docs/superpowers/specs/2026-12-04-generic-framework-architecture-design.md)。
2. **分层再核对**：按“代码应放在哪一层”选定改动层（禁止反向跨层 `require`）；动手前先看下方“高频易错与真实 API 核对”，并以 `scripts/bridge/engine_bridge.lua`、`scripts/core/`、`scripts/systems/` 的真实导出为准。
3. **测试与收口**：按正例/反例写或更新 `tests/*_spec.lua`，改动后在仓库根目录跑通 `python3 docs/py/check_gameplay.py`，再用末尾“交接模板”汇报实测结果与待实机项。

## Spec 与工作文档索引

- **当前玩法/框架契约及实机对照表：** [英雄主导的防守与模式入口](docs/superpowers/specs/2026-12-03-hero-led-defense-design.md)。验收编号 `H1 / E4 / F4 / B5 / T1 / M1–M4` 可用于任务、评审和交接。
- **引擎 API：** [通用框架规范与新图工作流](docs/通用框架规范与新图工作流.md)、[框架手册](docs/新框架说明.md)、[JASS 声明索引](docs/rules/04-jass.md)。调用前以 `scripts/bridge/engine_bridge.lua` 的真实封装/白名单为准。
- **几何工具契约：** [可复用几何工具设计](docs/superpowers/specs/2026-12-03-geometry-utilities-design.md)。验收编号 `U1`。
- **资源门禁契约：** [模型资源引用门禁设计](docs/superpowers/specs/2026-12-03-resource-import-gate-design.md)。验收编号 `R1`。
- **装备路线 A 与操作/手感契约：** [路线 A 原生六格装备与操作便捷度设计](docs/superpowers/specs/2026-12-04-equipment-route-a-and-ux-design.md)。验收编号 `EQ1–EQ7 / UX1–UX8 / TW1 / GL1`（原生 6 格+备用背包+吞噬图鉴、安全热键、防御塔波次/军团成长与寒霜齐射、满格拾取、剑圣重制与悬浮窗防粘滞）。
- **斗神·破军完全重做契约：** [斗神·破军（H001）重做设计](docs/superpowers/specs/2026-12-04-warlord-redesign-design.md)。验收编号 `WL1–WL5`（`Ogrh` 重斧蓄力斩、可提前打断动作匹配、跃击碎甲、燃血加速、近战三段天崩与高动态特效/图标管线）。
- **炽焰龙裔·赤龙骑士契约：** [炽焰龙裔·赤龙骑士（H005 / H006）设计](docs/superpowers/specs/2026-12-04-dragon-knight-design.md)。验收编号 `DK1–DK6`（血精灵副官剑士近战蓄蓝 ↔ 红龙远程范围轰炸、≥50% 蓝线 D 键双形态切换、持续耗蓝归零退回、人/龙双套技能切换与冷却继承）。
- **数值平衡与刷宝曲线契约：** [方案 A 数值重构、多人缩放与近战对空设计](docs/superpowers/specs/2026-12-04-numerical-balance-and-loot-curve-design.md)。验收编号 `NB1–NB7`（1~10 波与挑战曲线、多人 AI 缩减与敌方缩放、基地/防御塔加强、`-up`/肉鸽收口、装备重塑与渐进吞噬丹、套装吞噬保留及近战对空）。
- **元素附着与附魔视觉契约：** [五系元素附着、武器附魔与反应聚爆定制特效设计](docs/superpowers/specs/2026-12-04-elemental-vfx-design.md)。验收编号 `EL1–EL5`（5 系独立 3D 头顶徽记、轻量化缠绕与武器附魔光效、反应聚爆星环及零泄露生命周期）。
- **对称地形设计器与方向 A 要塞风契约：** [对称地形设计器与方向 A 精致要塞风设计](docs/superpowers/specs/2026-12-04-symmetrical-terrain-designer-design.md)。验收编号 `TR1–TR6`（仓库内蓝图与 Python/HTML 地形设计器、12 槽石砌要塞、严苛左右镜像、WPM 连通与地标净空、`war3mapMap.blp` 同步及门禁校验）。
- **敌方要塞纵深防御与魔神护盾契约：** [敌方要塞前哨防线、产线复仇 BOSS 与主城半血魔神锁血设计](docs/superpowers/specs/2026-12-04-enemy-fortress-defense-and-bosses-design.md)。验收编号 `EF1–EF3`（6 座高攻前哨塔+2 座后翼塔与多人缩放、8 座生产建筑被毁触发专属复仇 BOSS、主城 50% 无敌护盾召唤深渊魔王 `Nplh` 防秒杀锁血与破盾决战）。
- **通用五层框架与存档/局外成长契约：** [通用五层魔兽框架架构、存档与局外成长设计](docs/superpowers/specs/2026-12-04-generic-framework-architecture-design.md)。验收编号 `FW1–FW6`（五层单向门禁、`Entity / Team / Procedure / Projectile / StatApplier / CombatNative`、Hero/Skill 零防守依赖、64B 分片联机存档与局外成长、纯净 `ui_core` 与 L2 `systems`、肉鸽爬塔/生存/PvP 验证及脚手架，开新图指南见 [通用框架规范与新图工作流](docs/通用框架规范与新图工作流.md)）。
- **便捷性二期与玩法深度二期契约：** [便捷性二期（UX9–UX14）与玩法深度二期（GP1–GP6）设计](docs/superpowers/specs/2026-12-04-gameplay-ux-phase2-design.md)。验收编号 `UX9–UX14 / GP1–GP6`（洗炼对比保留、一键满星/连续合成、`G` 键与自动吸装、背包提升/套装角标与智能换装、要塞进度与视距切换、选人预览/随机与多人互赠/战报；N1–N4 难度阶梯、局外里程碑/英雄图鉴、英雄专属金卡、塔模组/AI 分路、动态悬赏与连波/无尽波次）。
- **通用跨图美术素材库契约：** [通用 War3 1.27a 美术素材库设计](docs/superpowers/specs/2026-12-04-common-asset-library-design.md)。验收编号 `AL1–AL5`（`assets/common/` 独立库、16 套 `equip_icons`、6 套 `equip_models`、3 座 `shop_models`、10 套 `vfx_pack`、可视化图鉴 [catalog.html](assets/common/catalog.html) 及按包导入 CLI `docs/py/import_common_assets.py`）。
- **有新美术时：** [英雄视觉资源流程](docs/自定义英雄视觉资源制作流程.md)；**改静态地形时：** [地形设计器与重烘焙流程](docs/地形设计器与重烘焙流程.md)。不因改 Lua 逻辑而重建全部资源。

## 代码应放在哪一层（五层单向门禁）

| 层级与位置 | 责任 / 严格禁区 |
|---|---|
| `L0` `scripts/xg/` | KKWE 1.27a 原生 Lua 5.3.6 底层适配。禁止导入 `bridge`、`core`、`systems`、`ui_core`、`modules`、`modes`、`ui`、`config`。 |
| `L0.5` `scripts/bridge/` | KKWE 适配与白名单（`engine_bridge.lua`）。缺接口先核实再集中封装；只准引 `xg`，严禁在业务里直接 `require 'jass.common'` 或 `'jass.japi'`。 |
| `L1` `scripts/core/` | 玩法无关微内核（`event_bus`、`entity`、`team`、`procedure`、`projectile`、`attr_manager`、`stat_applier`、`combat_native`、`buff_manager`、`cdr_manager`、`ui_sync`、`archive`、`damage_pipeline`、`element_system`、`hot_reload`、`match_state`、`unit_marker`）。禁止导入 `systems/`、`ui_core/`、`modules/`、`modes/`、`ui/` 或任何 `config.*`（含函数内延迟 `require`）。 |
| `L2` `scripts/systems/`、`scripts/ui_core/` | 可插拔通用积木（`hero_registry`、`meta_progression`、`draft_system`、`relic_system`、`arena_spawner`、`element_plugin`）与纯净 UI 基座（`ui_style`、`ui_pool`、`ui_kit`、`panel_draft`、`panel_hero_status`、`panel_meta`）。禁止导入 `modules/`、`modes/`、`ui/`（`ui_core` 允许读取 `config.ui_layout_cfg`）。 |
| `scripts/config/` | 技能、波次、半径、经济、局外规则（`meta_cfg.lua`）等纯数据表；无计时器、事件注册、造单位等副作用。只在明确注册进 `HotReload.registerList` 的路径承诺热重载。 |
| `L3` `scripts/modes/`、`scripts/modules/` | 模式组装与具体地图玩法。谁创建单位、注册监听/计时器，谁负责其结束条件。支持 `mode.start()` 自主流程或 `init + createHero + onReady`；`modes/<x>` 禁止导入其他 `modes.<y>`；不要给每个地图都加一个 `if survival`。 |
| `L3` `scripts/ui/` | 具体地图的 UI 面板（只读状态、渲染、发同步请求；通用基座已迁至 `ui_core/` 并保留薄转发）。个人建塔名额等本地信息不能作为全体共享的结算输入。 |
| `tests/` | 一个 `*_spec.lua` 对应一类可重复行为。优先走生产入口和真实业务计算，只替换引擎/时钟等外部边界；不要新增只给测试用的生产 API。 |

## 编码约定

1. 模块用 `local`，对外函数用 `lowerCamelCase`；配置项说明单位（秒、地图距离、比例），新公共入口说明参数、返回值和生命周期。不要复制另一位英雄的整段 QWER 来改一个招式。
2. 游戏状态由同步回调修改。UI 点击只 `UiSync.request`；在 `UiSync.register` 的处理器重验发起者、资源、目标和局终。`GetLocalPlayer` 分支只做本地呈现；不可扣钱、建单位、创建游戏计时器或消耗玩法随机数。
3. Lua 主动伤害走 `Damage.fire`（派生伤害标 `isSecondary`）；不要为原生普攻再扣一次血。长期英雄加成用 `AttrManager.setSource/removeSource` 按来源记账，`StatApplier` / 应用器统一重算。不要因没有装备系统而禁止普通伤害。
4. 会影响命中顺序、随机、资源或奖励的遍历用有序数组/数字 `for`，必要时用稳定键（单位 `Bridge.Unit.handleId`）排序。`SafePairs` 是键快照，不是排序；不得把 `os.clock()`、本地 UI 或特效预算作为玩法时钟/随机种子。
5. 游戏时间用 `Bridge.Timer`。读条到期重新校验**局终、来源、目标有效性、作用距离**，固定落点技能不得重新读施法者坐标冒充锁地。取消、死亡和重复触发都要有负例。原生句柄、常驻模型、循环计时器须有清理路径。
6. 可见 Buff 在 `config/buff_vfx_cfg.lua` 登记（或通过 `BuffManager.setVfxProvider` 注入）。需要暂停单位的 Buff 用 `BuffManager.apply` 的 `pausesUnit = true`，不要自行配对调用 `PauseUnit(true/false)`：只有最后一个控制结束才能恢复行动，且不能解除单位原有的暂停。测试控制重叠、死亡与同句柄复活。
7. 结算范围与地面提示共用参数。模型/音效由 Bridge 播放，表现被节流也不能跳过游戏结算。不要只靠换色或增加粒子数区分英雄。

### 高频易错与真实 API 核对（防幻觉必读）

- **玩家 1 的 `pid` 是 `0`**：绝不可写 `if pid == 0` 判定无效或 `pid or ...` 把 `0` 当假。
- **双 Lua 运行时兼容**：本地可能用 Lua 5.5 跑测试，但 **KKWE 实机是 Lua 5.3.6**——禁用 `bit32`、裸 `unpack`（改用 `table.unpack`）、`setfenv` 以及 Lua 5.4+ 的 `<const>` / `<close>`。
- **`Bridge` 真实方法名**：
  - 本机玩家：`Bridge.Player.localPlayer()`（无 `getLocal`）；发消息用 `Bridge.Player.msg(p, text, dur)` / `Bridge.Player.broadcast(text, dur)`（无 `Bridge.UI.msg`）；中立敌对玩家用 `Bridge.Player.get(12)`（无 `hostile`）。
  - 单位坐标与复活：`local x, y = Bridge.Unit.getXY(u)`（无 `Unit.x`/`Unit.y`）；复活英雄用 `Bridge.Unit.reviveHero(u, x, y, showEffect)`（无 `Hero.revive`）。
- **`core` 真实契约**：
  - `EventBus.on(eventStr, fn, numericPriority)`：事件名为字面量字符串（无 `EventBus.Names`），优先级是数字而非 `{ priority = ... }`；局终监听用 `Match.onFinish(fn)`（无 `"ON_MATCH_OVER"`）。
  - `Team.getSpawnPoint(pid)` 返回双返回值 `x, y`（不是 `{ x, y }` 表）。
  - `Entity.clearScope(scope, { keepTags = { hero = true }, removeUnits = true })`：清理房间单位时保留英雄（字段是 `keepTags` / `removeUnits`，不是 `excludeTag` / `destroy`）。
  - `Projectile.launch` 的命中回调签名是 `onHit(proj, target)`（首参是弹道句柄，第二参才是命中单位）。
  - 五系元素反应需模式按需启用：`require("systems.element_plugin").enable()`；不启用则完全不挂载元素反应。
- **存档与局外安全边界**：`core.archive` 超过分片阈值会自动切成 `<= 64` 字节分片（带防篡改校验与上下限裁剪）；本地文件降级与 `-meta_win` / `-meta_reset` **严格仅限单人 `DEBUG_MODE`**（`#activeUsers <= 1`），多人房强制拒绝；`-meta` 为全环境只读查询。

## 实际工作流

**通用顺序**：说明解决哪个玩家问题 → 写/更新 spec 的正例、反例、非目标 → 写最小失败测试并观察红灯 → 改配置和 Lua → 运行本地门禁 → 按影响范围打包、实机验收 → 交接。小修复可引用既有契约，不为每行改动另写长文。多人并行按模块划界，一个人负责一个共享入口；记录接口名和接线位置，合并前跑全套而非只跑自己的文件。

- **新增/区分英雄技能**：从 `config/heroes_cfg.lua` → `modules/hero_system.lua` → `modules/skills.lua` 或 `modules/skills/` 追到实际施法注册（跨模式英雄见 `systems.hero_registry` 与 `core.entity`）。先定目标形状、结算时点、控制结束方式，再做演出。若复用原生技能槽，按英雄实例/类型分派，并回归其他持同槽的英雄；真正需要新命令卡再分配独立四字符 ID、物编和命令串。至少测线/圈内外、死亡或重复触发、伤害与表现半径。
- **新增波次/Boss/建筑行为**：在 `config/waves_cfg.lua` 明确哪一组才有特殊行为；在正式出兵入口接线。正式怪、地穴增援和召唤物分别说明是否计入清波。检查自然倒计时和提前出怪、预警到结算之间进出范围、死亡/局终。建塔总数、玩家个人上限和城堡生命分别记账；不能拿 AI 英雄/宠物当玩家驻守。
- **新增/修改存档与局外成长**：纯规则配置放 [meta_cfg.lua](scripts/config/meta_cfg.lua)，编解码/分片走 `core.archive`，属性挂载与通关记次走 `systems.meta_progression`。必须补充 `tests/archive_meta_spec.lua` 中的分片、校验篡改、单人/多人限制及复活保留回归。
- **另做一张图 / 导出肉鸽爬塔新图**：
  - 在当前仓新增独立模式：在 [mode_cfg.lua](scripts/config/mode_cfg.lua) 指定 `active`，编写 `scripts/modes/<mode>.lua`（推荐实现自主 `Mode.start()` 入口，也可兼容经典 `init + createHero + onReady`），使用 `Team` / `Procedure` / `HeroRegistry` / `ArenaSpawner` / `DraftSystem` / `RelicSystem` / `ElementPlugin` 组装，通过 `UiKit.setDrawerTabs` 与 `UiPool.registerGroup` 注入 UI，并在结束时调用 `require("core.match_state").finish(result)`；不要复制防守目录后硬删依赖，防守回归仍须通过。
  - 独立导出纯净新工程（如肉鸽爬塔）：执行 `python3 docs/py/scaffold_new_map.py --name <mode_id> --genre <roguelike|survival|pvp|custom> --out <dir>`，详细步骤与状态机范例见 [通用框架规范与新图工作流](docs/通用框架规范与新图工作流.md)。
- **美术/地形/物编/出包**：Lua 源改 `scripts/`，不要直接改 `map/scripts/` 镜像。跨地图复用的通用图标/装备/商店/特效库位于 `assets/common/`（图鉴 [catalog.html](assets/common/catalog.html)），按包导入任意工程可用 `python3 docs/py/import_common_assets.py --pack <包名> --target <工程目录>`（修改或校验通用库跑 `docs/py/build_common_assets.py`）。静态地形在 [blueprint_sunwatch_symmetric.json](docs/terrain/blueprint_sunwatch_symmetric.json) 或交互设计器 [designer.html](docs/terrain/designer.html) 调整后，跑 `python3 docs/py/terrain_designer.py --bake --preview --designer-html --verify-only` 烘焙到 `map/map/` 与 `map/resource/war3mapMap.blp`（流程见 [地形设计器与重烘焙流程](docs/地形设计器与重烘焙流程.md)）。新增物编维护 `物编.xlsx`；运行 `docs/py/update_object_data.py` 前确认它管理该 ID，避免重写已人工维护的行。运行时资源在 `map/resource/` 并登记 `map/table/imp.ini`；源图/建模源留 `docs/art/`。Windows 配齐本地 `tools/` 后，使用 [.vscode/tasks.json](.vscode/tasks.json) 的“打包Obj”完成 `xlsx2slk`、清理 LNI、镜像脚本及 `w2l obj`，再开当次产出的地图包。

## 提交前检查与交接

```sh
# 仓库根目录：需要 Python 3、lua、luac，仅标准库；无工具时失败而非跳过。
python3 docs/py/check_gameplay.py
# Windows 可用：py -3 docs/py/check_gameplay.py
# 定位单项举例：lua tests/framework_core_spec.lua
```

[CI 工作流](.github/workflows/gameplay.yml) 在 push 和 pull request 上用 Lua 5.3 调用同一条命令。门禁会报告工具版本、检查五层单向与跨模式隔离（`xg / bridge / core / systems / ui_core / modes`）、逐文件 `luac -p` 解析 Lua、运行 `tests/test_gameplay_check.py`（含五层违规和脚手架端到端验证）与 `tests/test_terrain_designer.py`、在独立进程中跑全部 `15` 套玩法回归套件（含 `framework_core_spec.lua`、`archive_meta_spec.lua`、`multi_genre_spec.lua`），并只读校验 MDX800 及模型/贴图导入路径与地形对称性/寻路连通/地标净空/小地图头信息。指定本机目标版本可设置 `LUA`、`LUAC` 为可执行文件路径。它**不**验证原生寻路、模型实际显示、贴图解码、资源打包、帧率或双端同步。改英雄美术可用 `python3 docs/py/build_war3_assets.py --hero vela --verify-only`（以实际英雄名、已安装依赖为准）；`--all --verify-only` 的 UI 步骤仍会生成贴图，不是只读门禁。

交接须按下面四项写明（不能将 `luac -p` 通过写成“已实机通过”；无明确要求不提交、不推送，不把生成的地图包作为源码改动）：
1. **对应 spec 编号**（如 `FW1–FW6` / `WL1–WL5` / `EF1–EF3`）
2. **改动与保留什么**（涉及平衡给同波/同预算/同塔位对照）
3. **实际命令与结果**（工具版本、检查通过数与实际测试文件输出）
4. **待 Windows 单人或双端实机验证项**（多人须对比双端单位、金币、波次、存档与胜负一致性）
