# AGENTS.md · 烈阳守望协作入口

适用于在这个仓库改图的开发者和代码代理。**先读对应 spec，再选改动层，最后用同一组命令验收。** 本图的产品定位是英雄主守、塔争取回防时间；这不是其他地图模式必须继承的规则。

- **当前玩法/框架契约及实机对照表：** [英雄主导的防守与模式入口](docs/superpowers/specs/2026-12-03-hero-led-defense-design.md)。验收编号 `H1 / E4 / F4 / B5 / T1 / M1–M4` 可用于任务、评审和交接。
- **引擎 API：** [框架手册](docs/新框架说明.md)、[JASS 声明索引](docs/rules/04-jass.md)。调用前以 `scripts/bridge/engine_bridge.lua` 的真实封装/白名单为准；旧文档中的 `scripts/game/`、旧 XM 与旧装备流程不是当前入口。
- **几何工具契约：** [可复用几何工具设计](docs/superpowers/specs/2026-12-03-geometry-utilities-design.md)。验收编号 `U1`。
- **资源门禁契约：** [模型资源引用门禁设计](docs/superpowers/specs/2026-12-03-resource-import-gate-design.md)。验收编号 `R1`。
- **装备路线 A 与操作/手感契约：** [路线 A 原生六格装备与操作便捷度设计](docs/superpowers/specs/2026-12-04-equipment-route-a-and-ux-design.md)。验收编号 `EQ1–EQ7 / UX1–UX8 / TW1 / GL1`（原生 6 格+备用背包+吞噬图鉴、安全热键、防御塔波次/军团成长与寒霜齐射、满格拾取、剑圣重制与悬浮窗防粘滞）。
- **斗神·破军完全重做契约：** [斗神·破军（H001）重做设计](docs/superpowers/specs/2026-12-04-warlord-redesign-design.md)。验收编号 `WL1–WL5`（`Ogrh` 重斧蓄力斩、可提前打断动作匹配、跃击碎甲、燃血加速、近战三段天崩与高动态特效/图标管线）。
- **炽焰龙裔·赤龙骑士契约：** [炽焰龙裔·赤龙骑士（H005 / H006）设计](docs/superpowers/specs/2026-12-04-dragon-knight-design.md)。验收编号 `DK1–DK6`（血精灵副官剑士近战蓄蓝 ↔ 红龙远程范围轰炸、≥50% 蓝线 D 键双形态切换、持续耗蓝归零退回、人/龙双套技能切换与冷却继承）。
- **有新美术时：** [英雄视觉资源流程](docs/自定义英雄视觉资源制作流程.md)。不因改 Lua 逻辑而重建全部资源。

## 代码应放在哪一层

| 位置 | 责任 / 禁区 |
|---|---|
| `scripts/xg/`、`scripts/bridge/` | KKWE 1.27a 原生 Lua 5.3.6 适配与白名单。缺接口先核实，再在桥接层集中封装；不要在业务里直接 `require 'jass.common'`、`jass.japi` 或恢复 XM 依赖。 |
| `scripts/core/` | 可带到第二张地图的事件、属性、Buff、同步、伤害、对局终态。不能反向导入 `modules/`、`ui/`、`modes/`，包括函数内延迟导入。消费规则或装备能力通过小接口/回调传入，不要求每张图有基地。 |
| `scripts/config/` | 技能、波次、半径、经济等配置；无计时器、事件注册、造单位等副作用。只在明确支持热重载的配置路径承诺热重载。 |
| `scripts/modes/`、`scripts/modules/` | 模式组装和已安装玩法。谁创建单位、注册监听/计时器，谁负责其结束条件。选人就绪后启动哪些面板、何时出怪、谁胜负由模式决定。不要给每个地图都加一个 `if survival`。 |
| `scripts/ui/` | 只读状态、渲染、发请求。个人建塔名额等本地信息不能作为全体共享的结算输入。 |
| `tests/` | 一个 `*_spec.lua` 对应一类可重复行为。优先走生产入口和真实业务计算，只替换引擎、时钟等外部边界；不要新增只给测试用的生产 API。 |

## 编码约定

1. 模块用 `local`，对外函数用 `lowerCamelCase`；配置项说明单位（秒、地图距离、比例），新公共入口说明参数、返回值和生命周期。不要复制另一位英雄的整段 QWER 来改一个招式。
2. 游戏状态由同步回调修改。UI 点击只 `UiSync.request`；在 `UiSync.register` 的处理器重验发起者、资源、目标和局终。`GetLocalPlayer` 分支只做本地呈现；不可扣钱、建单位、创建游戏计时器或消耗玩法随机数。
3. Lua 主动伤害走 `Damage.fire`（派生伤害标 `isSecondary`）；不要为原生普攻再扣一次血。长期英雄加成用 `AttrManager.setSource/removeSource` 按来源记账，应用器统一重算。不要因没有装备系统而禁止普通伤害。
4. 会影响命中顺序、随机、资源或奖励的遍历用有序数组/数字 `for`，必要时用稳定键（单位 `Bridge.Unit.handleId`）排序。`SafePairs` 是键快照，不是排序；不得把 `os.clock()`、本地 UI 或特效预算作为玩法时钟/随机种子。
5. 游戏时间用 `Bridge.Timer`。读条到期重新校验**局终、来源、目标有效性、作用距离**，固定落点技能不得重新读施法者坐标冒充锁地。取消、死亡和重复触发都要有负例。原生句柄、常驻模型、循环计时器须有清理路径。
6. 可见 Buff 在 `config/buff_vfx_cfg.lua` 登记。需要暂停单位的 Buff 用 `BuffManager.apply` 的 `pausesUnit = true`，不要自行配对调用 `PauseUnit(true/false)`：只有最后一个控制结束才能恢复行动，且不能解除单位原有的暂停。测试控制重叠、死亡与同句柄复活。
7. 结算范围与地面提示共用参数。模型/音效由 Bridge 播放，表现被节流也不能跳过游戏结算。不要只靠换色或增加粒子数区分英雄。

## 实际工作流

**通用顺序**：说明解决哪个玩家问题 → 写/更新 spec 的正例、反例、非目标 → 写最小失败测试并观察红灯 → 改配置和 Lua → 运行本地门禁 → 按影响范围打包、实机验收 → 交接。小修复可引用既有契约，不为每行改动另写长文。多人并行按模块划界，一个人负责一个共享入口；记录接口名和接线位置，合并前跑全套而非只跑自己的文件。

- **新增/区分英雄技能**：从 `config/heroes_cfg.lua` → `modules/hero_system.lua` → `modules/skills.lua` 或 `modules/skills/` 追到实际施法注册。先定目标形状、结算时点、控制结束方式，再做演出。若复用原生技能槽，按英雄实例/类型分派，并回归其他持同槽的英雄；真正需要新命令卡再分配独立四字符 ID、物编和命令串。至少测线/圈内外、死亡或重复触发、伤害与表现半径。
- **新增波次/Boss/建筑行为**：在 `config/waves_cfg.lua` 明确哪一组才有特殊行为；在正式出兵入口接线。正式怪、地穴增援和召唤物分别说明是否计入清波。检查自然倒计时和提前出怪、预警到结算之间进出范围、死亡/局终。建塔总数、玩家个人上限和城堡生命分别记账；不能拿 AI 英雄/宠物当玩家驻守。
- **另做一张图**：在 [mode_cfg.lua](scripts/config/mode_cfg.lua) 里指定 `active`。对应模式模块提供 `init()`（注册本模式的系统）、`createHero(player, option)` 和 `onReady()`（启动自己的 HUD 与玩法）；结束时调用 `require("core.match_state").finish(result)`，首个结果生效。参照[防守模式](scripts/modes/defense.lua)和[无基地模式的回归夹具](tests/mode_spec.lua)，不要复制防守 `main` 后删一堆依赖。不提供城堡或旧波次也应能启动、结算、结束；防守回归仍须通过。只有两个模式确实都需要的规则才提升到 `core`。
- **美术/物编/出包**：Lua 源改 `scripts/`，不要直接改 `map/scripts/` 镜像。新增物编维护 `物编.xlsx`；运行 `docs/py/update_object_data.py` 前确认它管理该 ID，避免重写已人工维护的行。运行时资源在 `map/resource/` 并登记 `map/table/imp.ini`；源图/建模源留 `docs/art/`。Windows 配齐本地 `tools/` 后，使用 [.vscode/tasks.json](.vscode/tasks.json) 的“打包Obj”完成 `xlsx2slk`、清理 LNI、镜像脚本及 `w2l obj`，再开当次产出的地图包。

## 提交前检查与交接

```sh
# 仓库根目录：需要 Python 3、lua、luac，仅标准库；无工具时失败而非跳过。
python3 docs/py/check_gameplay.py
# Windows 可用：py -3 docs/py/check_gameplay.py
# 定位单项举例：lua tests/encounters_spec.lua
```

[CI 工作流](.github/workflows/gameplay.yml) 在 push 和 pull request 上用 Lua 5.3 调用同一条命令。门禁会报告工具版本、检查共享层的显式字面量依赖、逐文件解析 Lua、在独立进程中跑所有玩法套件，并只读校验 MDX800 及模型/贴图导入路径。指定本机的目标版本可设置 `LUA`、`LUAC` 为可执行文件路径。它**不**验证原生寻路、模型实际显示、贴图解码、资源打包、帧率或双端同步。改英雄美术可用 `python3 docs/py/build_war3_assets.py --hero vela --verify-only`（以实际英雄名、已安装依赖为准）；`--all --verify-only` 的 UI 步骤仍会生成贴图，不是只读门禁。

交接须写明：**对应 spec 编号 / 改动与保留什么 / 实际命令与结果 / 哪些项目待 Windows 单人或双端验证**。涉及平衡时给同波、同预算、同塔位的有英雄/无英雄对照；涉及多人时记录两个客户端的单位、金币、波次和胜负是否一致。不能将 `luac -p` 通过写成“已实机通过”。无明确要求不提交、不推送，不把生成的地图包作为源码改动。
