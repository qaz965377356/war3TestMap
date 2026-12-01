# 雪月框架（XG）文档体系落地改造计划

## Context

工程是 KKWE 原生 Lua 防守图「烈阳守望」（41 文件 / 1.6 万行），已有完整玩法（6 英雄、12 技能、五系元素、装备纸娃娃、天赋、挑战、AI 队友、亡灵要塞）。用户提供三份文档：《AI_Coding_Rules_XG》（铁律）、《XG_Migration_And_Expansion_Plan_V1》（迁移+拓展总案）、《DefenseMap_UI_Spec_V1》（UI 规格书），要求基于文档完成项目改造。

**已确认决策**：① 三轮全量改造（架构→玩法→UI），分阶段提交，每阶段跑冒烟测试；② 物理重组目录为文档四层架构；③ 现有英雄名称与五系元素（火/冰/水/雷/光）保留，其余按文档执行。

**现状关键结论**（探索已完成）：伤害单一管线/元素 ICD/16 天赋三选一/GetLocalPlayer 合规/0.15s 节流刷新等基础良好；缺源追踪属性池、统一 Buff 引擎、7 大事件钩子、递归深度上限、刷新/最小化、8 词缀、战术指令、阶位挑战、洗炼/熔炼/暗金、ESC 与抽屉互斥、顶部条与英雄微件；game 层约 200 处裸调 `Core.jass/japi`（RULES §1 违规）、5 处 `pairs` 逻辑遍历（其中 `enemy_base.lua:334` 遍历逻辑表为真实异步风险）、装备附魔文案 bug（water/thunder/light 显示为"冰"）。

---

## 目标目录映射（物理重组）

| 现路径 | 新路径 | 说明 |
|---|---|---|
| `scripts/core/*`（框架 10 文件）| `scripts/xg/*` | L0 KKWE 框架，只读不动逻辑 |
| `scripts/engine/{kkapi,dzapi}.lua` | `scripts/xg/engine/` | 同上 |
| — | `scripts/bridge/engine_bridge.lua` | L0.5 新建（见下） |
| — | `scripts/core/{event_bus,attr_manager,buff_manager,damage_pipeline,element_system,cdr_manager,ui_sync,hot_reload}.lua` | L1 新建微内核 |
| `game/{config,equip_config}.lua` | `scripts/config/` 拆 8 表 | L2 纯数据：ui_layout_cfg / heroes_cfg / skills_cfg / items_cfg / upgrades_cfg / waves_cfg / talents_cfg / challenges_cfg |
| `game/{waves,events}.lua` | `scripts/modules/wave_director.lua` | 合并 |
| `game/{ai_team,ally_base,army}.lua` | `scripts/modules/ally_ai.lua` | 合并，新增战术指令接口 |
| `game/{hero,skills}.lua` | `scripts/modules/hero_system.lua` + `modules/skills/hero_{sun,po,qianren,vela,hawke}.lua` | skills.lua 按 3 英雄拆分 |
| `game/{equipment,equip_config 逻辑}.lua` | `scripts/modules/equip_system.lua` | |
| `game/{shop,ai_shop}.lua` | `scripts/modules/shop_upgrade.lua` | |
| `game/{talent,challenge,quest,defense,enemy_base,enemy_scaling,terrain}.lua` | `scripts/modules/` 原名迁移 | |
| `game/{ui_panel,ui_style,equip_ui,shop UI,hero_select UI,talent UI}` | `scripts/ui/` 按文档命名拆分 | `ui_pool / ui_kit / hud_top_bar / hud_tactics_bar / panel_hero_select / panel_shop_upgrade / panel_equip / panel_talent_draft / panel_challenge / widget_hero_spec` |
| `game/main.lua` | `scripts/modules/main.lua` | 初始化顺序保留 |
| `scripts/main.lua` | 入口改 require `xg.init` → Bridge → 模块 | |
| `tools/smoke_game.lua` | 同步更新 require 与断言 | |

所有 `require "game.x"`、`require "core.x"` 引用同步改写。

---

## Phase A：架构地基（RULES 合规）

1. **目录搬迁**：按上表物理移动 + require 改写，逻辑零变更；冒烟测试跑绿后再动下一层。
2. **bridge/engine_bridge.lua**：统一门面（封装 xg.Timer/Event/Unit/Player/Effect/Board/Sync/UI）+ 新增能力：`PlaySoundSafe(path, cd)` 音效节流、特效并发熔断（受击/反应特效上限，超限跳过非核心粒子）、`DEBUG_RESOURCE_AUDIT` 资源审计（空路径/句柄差值警告）、单位受伤落地事件桥接（从 equipment.lua 收编 `TriggerRegisterUnitEvent` 四件套）、技能 CD/图标/描述动态写入封装（`DzSetUnitAbilityCool/Art/Tip/UberTip`）、移速/三维/禁疗等裸调收编。业务文件的 ~200 处 `Core.jass/japi` 裸调全部迁到 Bridge 或 xg.Unit 封装（新增 `Unit.setMoveSpeed/getMoveSpeed/setHeroAttr/removeAbility` 等缺口封装）。
3. **core/event_bus.lua**：7 大钩子落地——`ON_DAMAGE_PRE/POST`（伤害管线内 emit）、`ON_ELEMENT_REACT`（element_system 反应结算处）、`ON_UNIT_KILL`（收编现有 `enemy.killed` 语义扩展到全部敌方单位）、`ON_SPELL_CAST`（施法事件统一 emit）、`ON_EQUIP_CHANGED`（equip_system 穿脱/升星/洗炼处）、`ON_WAVE_STATE(wave, phase, affixes)`（prepare/spawn/clear/reward 四态）。监听器一律有序数组 + 数字 for。
4. **core/attr_manager.lua**：源追踪池 `SetAttrSource(unit, sourceKey, attrTable)` / `RemoveAttrSource` / 脏标记汇总 / 上限截断（CDR 40%、护甲 30、移速 522 沿用现值）/ 单向应用。接入方：equip_system（装备=每件一个 sourceKey）、天赋（talent_xxx）、属性强化（hero_upgrade）、军团增益、Buff。复用 equipment 现有差量写入/HP 增量法作为最终应用层。
5. **core/buff_manager.lua**：中心 0.1s tick 的纯 Lua Buff 引擎（onAttach/onTick/onDetach、层数、时长、死亡自动清理）。迁入：skills.lua 减速/护盾硬编码状态表、elements.lua 附着与冻结、词缀状态、暗金特效状态。
6. **core/damage_pipeline.lua**：Damage.fire 升级为 ctx 结构 + `ON_DAMAGE_PRE`（护盾吸收/增伤）→ 元素 → 暴击 → 结算 → `ON_DAMAGE_POST`；递归锁改 `isCustomDamage` 标记 + `depth <= 2` 上限（替换 equipment._guardDepth）。
7. **core/cdr_manager.lua**：监听 ON_SPELL_CAST，按 attr_manager 的 cdr 源汇总执行现有"移除+重挂"清 CD 方案（KKWE 上 japi 写实例 CD 不可靠，保留该兜底并封装在 Bridge）。
8. **core/ui_sync.lua**：收编 commands.lua 的 15 个同步 action 为声明式网关（注册 action → 校验金币/条件 → 改状态），UI 只发请求。
9. **core/hot_reload.lua**：`-reload` 仅重载 `config/*`（package.loaded 清除 + 重应用 UI 坐标），绑定 `DEBUG_MODE`，默认关闭。
10. **防异步整改**：`enemy_base.lua:334` 逻辑表 pairs 改有序数组；其余静态配置 pairs 改 ipairs 数组；跑项目自带 `static-async-check` / `checksync` skill 复核。
11. **冒烟测试扩展**：smoke_game.lua 增加属性源挂/摘、Buff 生命周期、伤害钩子触发、递归锁断言；全量跑 `tools/w3x2lni/bin/w3x2lni-lua.exe tools/smoke_game.lua` 绿灯。**提交 commit 1**。

## Phase B：玩法扩展（文档 Phase 2+3）

1. **波次词缀**：ELITE_AFFIXES 3→8 种（狂暴/迅捷/坚韧 + 元素护盾/亡语分裂/回复光环/加速光环/荆棘反伤），第 5 波起每波抽 1~2 个；数据进 waves_cfg；挂载走 buff_manager；词缀效果与反制文案供 UI 悬浮提示。
2. **随机事件**：35% 概率制改为「每 4 波保底触发」（空闲波仍可概率触发），事件数据结构加横幅字段（标题/目标进度/坐标）。
3. **天赋**：三选一弹窗加「刷新词条 200G」（金币不足置灰红字）、最小化 → 顶部角标（`pendingDraftCount`）；POOL 迁 talents_cfg；同步通道 `talentReroll`。
4. **战术指令**：ally_ai 增加 `ExecuteTactic(id, pid)`：固守（全员 guard，免费，CD 120s）、全线反推（150G，全员压制推进 20s）、元素齐射（200G，三路友军对防区内敌人打出五系元素齐射，英雄周围 550 码特效圈）；AI updateRecord 支持全局模式覆盖；同步走 ui_sync。
5. **挑战系统**：现有装备挑战改造为「传奇装备 Boss T1~T5 阶位」（阶位系数随击败数解锁，掉落随阶位升档，加 `< T >` 切换数据）；新增「元素试炼碑」（限时 15 次元素反应→奖励天赋三选一）与「秘境哥布林」（25s 输出考核→海量金币+洗炼石）；黄金/经验/天赋挑战保留 NPC 购买不变。挑战数据迁 challenges_cfg。
6. **装备深度养成**：itemInstance 增 `star(0~5)/affixes/mythicEffectId/salvageValue` 字段；升星改为物品本体 0~5 星（每星 +12%，消耗强化石），现有按部位 0~10 强化迁移折算为强化石返还；词条池洗炼（洗炼石 ×1/次，词条 key 复用现有 stats 键）；一键熔炼 + 自动熔炼蓝装及以下开关（熔炼产强化石，删除 40% 卖店逻辑保留单件出售）；6 种暗金特效（雷怒之触等，品质 6 = 暗金猩红金，走 ON_DAMAGE_POST 触发）；修复附魔文案 bug。货币 `强化石/洗炼石` 存 Defense.state。
7. **新英雄 维拉（元素织咒师）/ 霍克（铁幕统帅）**：按白板通魔 + Lua 蓝图各 4 技能（维拉：W 切元素/共鸣叠层/棱镜充能；霍克：护盾反伤/嘲讽/友军阵线），加入选人池（6→8 候选）；专属微件数据层（元素胶囊+共鸣条 / 护盾吸收+阵线计数）。
8. **物编更新**：走项目工作流（物编.xlsx + addSlk/modifySlk/updateSlk skill）：新增 2 英雄单位、8 个通魔白板技能、试炼碑与哥布林单位（RawCode 清单见交付说明）。
9. 冒烟测试扩展（词缀分布/天赋刷新退款/挑战阶位/升星洗炼熔炼数值/新英雄技能注册）+ 全量绿灯。**提交 commit 2**。

## Phase C：UI 规格书落地

1. **config/ui_layout_cfg.lua**：按规格书 §2.2 安全区坐标表（顶部词缀条 0.26×0.032、事件横幅、待选角标、左侧战术栏、微件、弹窗区）+ Design Tokens（#14161D 底/#9C7A3C 边/#F5C451 金/品质五色/五系元素色），暗色底用 `ReplaceableTextures\CameraMasks\Black_Mask` 叠加方案，金描边与悬停高亮按 KKWE 可用贴图实测调整。
2. **ui/ui_kit.lua**：5 大积木 `CreatePanel/CreateCard/CreateCooldownBtn/CreateProgressBar/Tooltip`；Tooltip 全局唯一、鼠标穿透、自动换行、大数字格式化（1.45万）。
3. **ui/ui_pool.lua**：弹窗栈 + L2 抽屉互斥（挑战↔装备面板）+ 键盘热键关闭（KKWE 键盘事件 API 实测可用则绑 ESC，不可用则降级为关闭按钮并在交付说明注明）。
4. **ui/hud_top_bar.lua**：波次词缀药丸徽章（悬浮 Tooltip 显示效果+反制建议）、事件横幅（图标+标题+进度条+定位按钮）、待选天赋角标（金色脉冲）。
5. **ui/panel_talent_draft.lua**：三卡弹窗按 Tokens 重绘（品质光带/金色数值/最小化按钮）。
6. **ui/hud_tactics_bar.lua**：改造现左栏——顶部三路友军元素等级、固守/反推/齐射按钮（CD 遮罩+秒数）、战场挑战入口（就绪绿点）。
7. **ui/panel_challenge.lua**：3 挑战卡片 + T1~T5 阶位切换器（未解锁置灰+解锁条件）+ 传送按钮；挑战期间快捷进场。
8. **ui/panel_equip.lua**：底部扩展条（强化石/洗炼石计数、选中装备升星/洗炼、一键熔炼+自动熔炼开关）+ 左外已选天赋图标带 + 标准化装备 Tooltip 模板（星级/基础/词条/暗金特效/熔炼价值）。
9. **ui/panel_hero_select.lua**：6→8 候选 3+3+2 行布局（保留现有卡宽），新英雄卡加机制标签胶囊，选中显示被动+技能预览。
10. **ui/widget_hero_spec.lua**：维拉（当前元素胶囊+共鸣条+棱镜）/霍克（护盾吸收+阵线计数）专属微件，仅对应英雄显示。
11. 刷新纪律沿用：全部事件驱动 Dirty Flag + 0.15s 节流，禁止每帧全量重绘。**提交 commit 3** + 文档更新（新框架说明.md / 目录说明.md 重写为新架构）。

---

## 验证

- 每阶段：`tools/w3x2lni/bin/w3x2lni-lua.exe tools/smoke_game.lua` 全量断言（路径已更新至新目录）。
- Phase A/B 后各跑一次 `static-async-check`、`checksync` 项目 skill 做防异步静态复核。
- 物编变更后用 updateSlk 更新 map；游戏内实测按记忆约定由用户执行，交付时附建议测试点清单（选人 8 英雄、词缀悬浮、天赋刷新/最小化、战术三指令、T1~T5 挑战、升星/洗炼/熔炼/暗金、微件显示、多人同步按键）。

## 交付物

三个 commit + 更新的 docs/新框架说明.md + RawCode 清单（新英雄 H0xx×2、通魔 A013~A020、试炼碑/哥布林 n0xx）+ 测试点清单。
