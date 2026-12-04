# 通用五层魔兽框架架构、存档与局外成长设计（FW1–FW6）

日期：2026-12-04。适用：KKWE 1.27a / Lua 5.3.6（离线门禁兼容 Lua 5.3 / 5.5）。本文是仓库跨品类（防守 / 肉鸽爬塔 / 生存 / 对抗）通用框架、联机存档与局外成长的正式架构契约；协作总入口见 [AGENTS.md](../../../AGENTS.md)。

---

## 一、意图与背景

当前仓库「烈阳守望」已跑通纯 KKWE 原生 Lua 架构与 12 套离线回归，但本质仍是围绕防守图展开的练手项目。后续计划在防守图收尾后制作**肉鸽爬塔（Roguelike Tower）**新图，并要求框架同样可按规范复用到**生存图**、**对抗图（PvP）**等品类。

此前架构中存在 7 个限制跨图复用的耦合点：
1. `modules/defense.lua` 的 `Defense.state` 充当事实上的全局状态桶，26 个业务文件与 5 个 UI 文件直接耦合防守模块。
2. `core/attr_manager.lua` / `core/damage_pipeline.lua` / `core/cdr_manager.lua` 按 `pid`（默认 1 玩家 = 1 英雄）建模，且 `core/` 直接硬导入了 `config.items_cfg` / `config.skills_cfg`。
3. `modules/equip_system.lua` 混杂了原生六格业务、引擎属性写入器、普攻落地管线与法术暴击判定，导致其他模式无法零依赖复用现有 7 个英雄。
4. 阵营与开局流程写死（PvE 人类互盟 + `Player(11)` 敌对、单一 `选人 → 10 波`）。
5. `ui/ui_kit.lua` 与 `ui/ui_pool.lua` 硬编码了防守抽屉页签与互斥组。
6. 缺乏通用流程状态机（Procedure）、实体作用域清理（Entity Scope）、阵营服务（Team）、弹道（Projectile）、通用 N 选 1 抽卡（Draft）、遗物构筑（Relic）、房间刷怪（ArenaSpawner）。
7. 缺乏联机安全的持久化存档与局外成长体系，以及跨模式一键开新图的工程脚手架与全层依赖门禁。

---

## 二、方案对比与选型

1. **方案一（同仓最小外科解耦）**：只拆 `Defense.state` 与 `equip_system` 耦合。缺点是未沉淀爬塔/生存/对抗所需通用原语，也无新图脚手架。
2. **方案二（五层微内核框架 + 可插拔通用积木 + 干净开图工作流，已采纳）**：以现有 `xg` / `bridge` / 12 套离线测试为安全基石，演进为五层单向架构（`L0 xg` ← `L0.5 bridge` ← `L1 core` ← `L2 systems / ui_core` ← `L3 modes`），补齐 `Procedure / Entity / Team / Archive / StatApplier / CombatNative / Projectile` 与 `HeroRegistry / MetaProgression / Draft / Relic / ArenaSpawner`，在防守图端到端落地「通关一次 +2 全属性」技术验证，并以离线套件验证肉鸽爬塔、生存、2v2 对抗三类无防守依赖模式，最后提供 `docs/py/scaffold_new_map.py` 一键导出纯净底座。
3. **方案三（新建独立 SDK 仓重写）**：脱离当前 7 个英雄和 12 套回归重造框架，缺乏真实复杂玩法压测，且导致练手图与新框架双倍维护，已否决。

### 目标、非目标与反目标
- **目标**：在不破坏既有「烈阳守望」全部玩法与 12 套回归测试的前提下，完成五层架构升级、联机存档与防守图局外成长技术验证、全层静态依赖门禁、三类新模式离线验证及新图脚手架交付。
- **非目标**：本轮不改写 `map/` 静态地形、`物编.xlsx` 二进制表或模型资源；不将已有 `modules/` 下防守专属系统（基地/箭塔/宠物/军团/挑战/要塞）强行改造成跨图通用；不在当前地图包内发布第二张可玩魔兽图（使用独立无防守依赖离线回归套件验证）。
- **反目标**：不允许在 `core/`、`systems/`、`ui_core/` 中保留对 `modules/defense` 或业务 `config.*` 的隐式/显式强依赖；不允许在多人模式下读取本地磁盘存档引发异步；不允许只靠注释或文档约束分层而不通过 CI 门禁检查。

---

## 三、架构契约（FW1–FW6）

| 编号 | 契约主题 | 必须保持的正例 / 反例边界 |
|---|---|---|
| **FW1 五层单向门禁** | `xg`（L0）← `bridge`（L0.5）← `core`（L1）← `systems / ui_core`（L2）← `modes`（L3）。 | **正例**：[check_gameplay.py](../../../docs/py/check_gameplay.py) 检查全部层：L0 仅原生；L0.5 不引上层；L1 不引 L2/L3 与任何业务 `config.*`；L2（`systems/`、`ui_core/`）不引 `modules/`、`modes/`、`ui/`；`modes/<A>` 不跨模式导入 `modes/<B>`。<br>**反例**：任何层出现逆向字面量 `require`（包括函数内延迟加载）必须被门禁拦截失败。 |
| **FW2 微内核原语** | `core/entity.lua`、`core/team.lua`、`core/procedure.lua`、`core/projectile.lua`、优先级 `core/event_bus.lua`、自注册 `core/hot_reload.lua`。 | **正例**：`Entity` 维护有序实体注册表、`tags / scope / teamId` 与英雄运行时状态，支持 `clearScope` 一键清理房间召唤物与临时单位并保留英雄；`Team` 支持 PvE / FFA / 多队同盟与按阵营出生点；`Procedure` 支持阶段生命周期与重入安全切换；`Projectile` 共享 0.05s 心跳驱动弹道、确定性 `handleId` 碰撞及局终/作用域销毁；`EventBus` 支持高优先级先执行且有序派发。<br>**反例**：不引入 `pairs` 无序遍历影响命中/销毁顺序；`HotReload` 不硬编码特定地图配置表。 |
| **FW3 属性与战斗去耦** | `core/attr_manager.lua`（Unit 级 + 兼容 `pid` + 百分比乘区 + 可配置上限）、`core/stat_applier.lua`、`core/combat_native.lua`、纯净 `core/damage_pipeline.lua`、`core/cdr_manager.lua`、`core/buff_manager.lua`。 | **正例**：7 个英雄技能模块（`skills.lua` 与 `skills/hero_*.lua`）不导入 `modules.defense`、`modules.equip_system`、`modules.ally_ai`，全部使用 `Match.isOver()`、`Entity`、`Damage.rollSpellCrit()`、`AttrManager.recalc()` 与 `EventBus`；脱离 `equip_system` 也能独立跑通英雄技能、属性应用、复活重放、法术暴击与可选元素插件。<br>**反例**：不加载元素系统时伤害管线倍率恒为 1；不依赖 `equip_system` 时系统伤害守卫仍防止原生普攻误触发。 |
| **FW4 联机安全存档与局外成长** | `Bridge.Archive`、`core/archive.lua`、`systems/meta_progression.lua`、防守图 `config/meta_cfg.lua`。 | **正例**：支持紧凑键值编码 + 整数校验和 + 自动 64 字节安全分片（`shardLimit = 56`，单槽严格 `<= 64B`）重组；服务端 `DzAPI_Map_SaveServerValue` / `GetServerValue` 校验 `errorCode == 0` 采纳；本地文件降级 **严格限定** 单人且 `Bridge.DEBUG_MODE == true`；防守图每次 `victory` 幂等累加 `clears`（上限 50）并跨局为在线英雄挂载永久全属性 `+2 × clears`（复活不丢失）；单人支持 `-meta` / `-meta_win` / `-meta_reset`。<br>**反例**：篡改校验和/截断分片安全回退默认值；失败结算或重复调用 `onVictory` 不重复加层；多人模式下 `-meta_win` / `-meta_reset` 与本地文件读写一律拒绝。 |
| **FW5 纯净 UI 与 L2 玩法积木** | `scripts/ui_core/`（`ui_style`、`ui_pool`、`ui_kit`、`panel_draft`、`panel_hero_status`）+ `scripts/systems/`（`hero_registry`、`meta_progression`、`draft_system`、`relic_system`、`arena_spawner`、`element_plugin`）。 | **正例**：`ui_kit` 页签与 `ui_pool` 互斥组均动态注册；`panel_hero_status` 改读 `Entity + AttrManager + BuffManager`；旧 `scripts/ui/*` 保留薄转发兼容；`modules/main.lua` 支持 `mode.start()` 自主流程与旧 `init + HeroSelect` 双契约。<br>**反例**：`ui_core/` 与 `systems/` 零防守耦合；`Mode.onReady()` 不改变原有防守 HUD 启动顺序。 |
| **FW6 多品类验证与工程脚手架** | 独立离线多品类回归套件、`docs/py/scaffold_new_map.py`、`docs/通用框架规范与新图工作流.md`。 | **正例**：零防守依赖（禁止 `modules.defense` / `equip_system` / `wave_director` / `waves_cfg`）跑通 **肉鸽爬塔（切房清场+复用真实英雄+遗物+N选1+局外存档）**、**生存（倒计时+刷怪+无元素）**、**PvP 2v2（双阵营出生+Unit 属性+团灭胜负）**；脚手架导出空白/模板新项目后可直接通过导出仓 `check_gameplay.py`。<br>**反例**：导出脚手架中不得残留防守业务代码。 |

---

## 四、存档分片与防异步协议

1. **紧凑序列化**：字段按键名排序编码为 `v<ver>;<k>=<v>;...;h=<4hex>`（字符串对 `%`、`;`、`=`、`|`、`\\` 做确定性转义），校验和采用纯整数乘法/模运算（兼容 Lua 5.3 与 5.5，不依赖 `bit32`）。
2. **64 字节分片格式**：若原始编码串长度 `<= shardLimit`（默认 `56`），直接写单槽 `<mapKey>`；若超长，按 `payloadChunk` 切分，每片写入 `<mapKey>_<idx>`，格式为 `s<idx>/<total>:<chunk>`（加上头部不超过 `64` 字节）。读取时若主槽未命中或以分片头起始，按 `1..total` 顺序读取重组后再整串验签。
3. **联机防异步**：
   - 主路径：平台服务端值由游戏服务器向全端提供一致快照，按有序 `Bridge.Player.activeUsers()` 读取并校验 `errorCode == 0`。
   - 异步本地源（如未来手动同步本地缓存）：客户端仅在 `Bridge.Player.isLocal(p)` 读取并调用 `UiSync.request("archiveSync", raw)`，由全端在同步回调 `UiSync.register` 中验证并裁剪字段后提交内存状态。
   - 调试本地磁盘持久化：仅当 `Bridge.DEBUG_MODE == true` 且 `#Bridge.Player.activeUsers() <= 1` 时允许读写 `logs/meta_<mapKey>.dat`；联机人数 `> 1` 时强制禁止。

---

## 五、待 Windows KKWE 实机验收清单（交接模板）

1. **防守图全量兼容 + 局外成长端到端**：
   - 单人进图输入 `-meta` 查看初始 `clears = 0`；输入 `-meta_win` 模拟通关（或正常通关一次），检查英雄是否获得提示并在下一局重开后通过 `-meta` 与英雄属性面板确认永久全属性 `+2`（并测英雄死亡复活后加成保留）。
   - 多人（双开或联机）测试 `-meta_win` / `-meta_reset` 必须被拒绝且不触发异步掉线；双端同局通关各自服务端存档独立累加且界面不产生分歧。
2. **既有英雄与 UI 回归**：
   - 选山丘 / 疾风 / 破军 / 赤龙骑士 / 维拉 / 霍克，验证技能释放、暴击飘字、状态栏 Buff 图标与血蓝/攻防/评分显示正常。
   - 开关宠物/商店/挑战/军团抽屉页签与 ESC 关窗无报错、无叠底。
