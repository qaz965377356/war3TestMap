---
name: "jass2lua"
description: "指导如何将 War3 地图脚本 war3map.j（含 common.j / blizzard.j 引用）转换为 xmFramework 的 Lua 模块。当用户需要把 JASS 代码迁移到 Lua 时调用。"
---

# JASS 转 Lua 指南

本 Skill 用于把 War3 地图自动生成的 `war3map.j`（以及其中引用的 `common.j`、`blizzard.j` 函数）迁移为 xmFramework 项目下的 Lua 模块。

## 触发时机

- 用户拿到一份 `war3map.j` 需要迁移到 xmFramework Lua 项目。
- 用户想把地图编辑器生成的 JASS 触发器改写成 Lua 模块。
- 用户不确定某个 JASS 函数在 Lua 中对应哪个 API（common.j / blizzard.j / xmapi / lapi / jass）。
- 用户需要保留原有地图初始化、单位创建、玩家设置、触发器注册等逻辑。

## 核心流程

1. **备份原始文件**：保留 `war3map.j`、`common.j`、`blizzard.j`，便于逐行对照。
2. **分析功能**：通读 `war3map.j`，识别 `globals`、`main`、`config`、各类 `CreateXXX`、`InitCustomXXX`、触发器函数。
3. **规划模块**：按功能把 JASS 代码拆分为多个 Lua 文件（见下表）。
4. **逐块转换**：先转全局变量，再转函数体，最后处理触发器注册与事件。
5. **对照 API**：用 xmapi / lapi / jass 替代 common.j / blizzard.j 函数。
6. **测试验证**：在 `scripts/F4测试代码.lua` 或 `scripts/game/main.lua` 中验证转换结果。

## 功能划分建议

`war3map.j` 通常包含以下几类逻辑，建议按功能拆分为 Lua 模块：

| JASS 段 | 建议 Lua 模块 | 说明 |
|---------|--------------|------|
| `globals` | `game/globals.lua` 或各模块局部变量 | 全局变量集中声明 |
| `main` | `game/main.lua` | 地图入口，调用各类初始化 |
| `config` | `game/config.lua` | 地图名称、玩家数、起始位置等配置 |
| `CreateUnits` | `game/units.lua` | 预置单位创建 |
| `CreateItems` | `game/items.lua` | 预置物品创建 |
| `CreateDestructables` | `game/destructables.lua` | 可破坏物创建 |
| `CreateRegions` | `game/regions.lua` | 区域、天气效果创建 |
| `CreateCameras` | `game/cameras.lua` | 镜头边界与镜头设置 |
| `InitCustomPlayerSlots` | `game/players.lua` | 玩家槽位、颜色、种族、控制器 |
| `InitCustomTeams` | `game/teams.lua` | 队伍、联盟关系 |
| `InitAllyPriorities` | `game/teams.lua` | 起始位置优先级 |
| `Trig_xxxActions` | `game/triggers/xxx.lua` | 触发器动作函数 |
| `InitTrig_xxx` | 对应触发器模块的 init 函数 | 触发器创建与动作注册 |
| `InitCustomTriggers` | `game/triggers/init.lua` | 批量初始化触发器 |
| `RunInitializationTriggers` | `game/main.lua` | 运行初始化类触发器 |
| YDWE 库代码 | `game/ydwe/*.lua` | 如 `YDTriggerSaveLoadSystem` |

## 语法转换对照表

### 函数声明

```jass
function Foo takes integer a, real b returns boolean
    // ...
endfunction
```

转换为：

```lua
---函数说明
---@param a integer 参数a
---@param b number 参数b
---@return boolean
local function foo(a, b)
    -- ...
end
```

### 变量与赋值

```jass
globals
    integer g_count
    unit g_hero
endglobals

function Foo takes nothing returns nothing
    local integer i = 0
    local unit u
    set g_count = g_count + 1
    set u = CreateUnit(...)
endfunction
```

转换为：

```lua
-- 全局变量集中管理
local gCount = 0
local gHero = nil

---函数说明
local function foo()
    local i = 0
    local u = nil
    gCount = gCount + 1
    u = jass.CreateUnit(...)
end
```

### 调用与返回

```jass
call BJDebugMsg("hello")
return true
```

转换为：

```lua
jass.BJDebugMsg("hello")
return true
```

### 条件分支

```jass
if a > 0 then
    call DoSomething()
elseif b == 0 then
    call DoOther()
else
    call DoNothing()
endif
```

转换为：

```lua
if a > 0 then
    doSomething()
elseif b == 0 then
    doOther()
else
    doNothing()
end
```

### 循环

```jass
set i = 0
loop
    exitwhen i > 10
    call DoSomething()
    set i = i + 1
endloop
```

转换为：

```lua
local i = 0
while true do
    if i > 10 then break end
    doSomething()
    i = i + 1
end
```

若循环范围明确，可改写为更地道的 Lua：

```lua
for i = 0, 10 do
    doSomething()
end
```

### 类型与常量对照

| JASS | Lua |
|------|-----|
| `integer` | `number`（可用 `integer` 做 Emmy 注释） |
| `real` | `number` |
| `boolean` | `boolean` |
| `string` | `string` |
| `unit` / `item` / `trigger` / ... | handle（通常以 `number` 形式存在） |
| `null` | `nil` |
| `'Hamg'` | `s2id('Hamg')` 或预计算整数 |
| `true` / `false` | `true` / `false` |

## API 替换策略

### common.j 原生函数

`common.j` 中的函数通常对应 `jass.common` 模块或全局 `jass` 表。

```lua
local jass = require "jass.common"

-- 例如
local u = jass.CreateUnit(jass.Player(0), s2id('Hamg'), x, y, facing)
jass.SetUnitPosition(u, x, y)
```

### blizzard.j 封装函数

`blizzard.j` 中的函数通常不是原生暴露的，需要：

1. 先查找 xmFramework 是否已有等价封装（如 `quick.player`、`quick.unit` 等）。
2. 若没有，按 `blizzard.j` 的源码逻辑用 Lua 重写。

示例：把 `SetPlayerAllianceStateAllyBJ` 转为 Lua。

```lua
---设置两名玩家是否为联盟状态（参考 blizzard.j）
---@param sourcePlayer player 源玩家
---@param otherPlayer player 目标玩家
---@param flag boolean 是否联盟
local function setPlayerAllianceStateAllyBJ(sourcePlayer, otherPlayer, flag)
    jass.SetPlayerAlliance(sourcePlayer, otherPlayer, jass.ALLIANCE_PASSIVE, flag)
    jass.SetPlayerAlliance(sourcePlayer, otherPlayer, jass.ALLIANCE_HELP_REQUEST, flag)
    jass.SetPlayerAlliance(sourcePlayer, otherPlayer, jass.ALLIANCE_HELP_RESPONSE, flag)
    jass.SetPlayerAlliance(sourcePlayer, otherPlayer, jass.ALLIANCE_SHARED_XP, flag)
    jass.SetPlayerAlliance(sourcePlayer, otherPlayer, jass.ALLIANCE_SHARED_SPELLS, flag)
    jass.SetPlayerAlliance(sourcePlayer, otherPlayer, jass.ALLIANCE_SHARED_VISION, flag)
end
```

### xmapi / lapi 高级封装

遵循 xmFramework API 优先级：先 `xmapi`，再 `lapi`，最后 `jass`。

| 场景 | 推荐 API |
|------|---------|
| 单位管理 | `quick.unit.unit_manage` |
| 玩家数据 | `quick.player.player` |
| 事件注册 | `quick.unit_event.*` |
| 定时器（同步） | `framework.timer.Timer` |
| 定时器（异步/UI） | `framework.timer.TimerAsyn` |
| UI 系统 | `cocos.jass.ui.*` |

## 实战示例

### 示例 1：预置单位创建

原始 JASS：

```jass
function CreateUnits takes nothing returns nothing
    local unit u
    local integer unitID
    local trigger t
    local real life
    set u = CreateUnit(Player(0), 'Hamg', -12.2, 99.2, 355.4)
    set u = CreateUnit(Player(1), 'Obla', 448.5, 116.1, 9.2)
    set u = CreateUnit(Player(11), 'Ulic', 370.5, -2164.2, 250.1)
endfunction
```

转换后 Lua：

```lua
local jass = require "jass.common"

---创建地图初始单位
local function createUnits()
    -- 未使用的局部变量可删除：unitID、t、life
    jass.CreateUnit(jass.Player(0), s2id('Hamg'), -12.2, 99.2, 355.4)
    jass.CreateUnit(jass.Player(1), s2id('Obla'), 448.5, 116.1, 9.2)
    jass.CreateUnit(jass.Player(11), s2id('Ulic'), 370.5, -2164.2, 250.1)
end

return createUnits
```

### 示例 2：触发器注册

原始 JASS：

```jass
function Trig__________uActions takes nothing returns nothing
    call Cheat("exec-lua:main")
endfunction

function InitTrig__________u takes nothing returns nothing
    set gg_trg__________u = CreateTrigger()
    call TriggerAddAction(gg_trg__________u, function Trig__________uActions)
endfunction
```

转换后 Lua：

```lua
local jass = require "jass.common"

local ggTrigInit = nil

---初始化触发器动作
local function trigInitActions()
    jass.Cheat("exec-lua:main")
end

---初始化触发器
local function initTrigInit()
    ggTrigInit = jass.CreateTrigger()
    jass.TriggerAddAction(ggTrigInit, trigInitActions)
end

return initTrigInit
```

### 示例 3：玩家槽位设置

原始 JASS：

```jass
function InitCustomPlayerSlots takes nothing returns nothing
    call SetPlayerStartLocation(Player(0), 0)
    call ForcePlayerStartLocation(Player(0), 0)
    call SetPlayerColor(Player(0), ConvertPlayerColor(0))
    call SetPlayerRacePreference(Player(0), RACE_PREF_HUMAN)
    call SetPlayerRaceSelectable(Player(0), false)
    call SetPlayerController(Player(0), MAP_CONTROL_USER)
endfunction
```

转换后 Lua：

```lua
local jass = require "jass.common"

---初始化自定义玩家槽位
local function initCustomPlayerSlots()
    jass.SetPlayerStartLocation(jass.Player(0), 0)
    jass.ForcePlayerStartLocation(jass.Player(0), 0)
    jass.SetPlayerColor(jass.Player(0), jass.ConvertPlayerColor(0))
    jass.SetPlayerRacePreference(jass.Player(0), jass.RACE_PREF_HUMAN)
    jass.SetPlayerRaceSelectable(jass.Player(0), false)
    jass.SetPlayerController(jass.Player(0), jass.MAP_CONTROL_USER)
end

return initCustomPlayerSlots
```

## 注意事项

1. **四字符代码**：JASS 中 `'Hamg'` 在 Lua 里要转成 `s2id('Hamg')`，或直接用预计算的整数 id。
2. **全局变量收敛**：JASS 的 `globals` 块建议收敛到一个模块的局部变量表，避免污染 Lua 全局环境。
3. **局部变量**：Lua 中变量默认全局，转换时务必加 `local`，尤其循环变量和临时 handle。
4. **事件触发器**：GUI 触发器的事件条件需要改用原生 `jass.TriggerRegisterXXXEvent` 或 xmFramework 事件系统。
5. **YDWE 库代码**：YDWE 生成的库（如 `YDTriggerSaveLoadSystem`）通常已有 Lua 替代实现，无需逐行转换，直接调用框架等效 API。
6. **blizzard.j 函数**：并非所有 `bj_` 函数都有原生映射，必要时需要手工实现或查找 `quick` 模块的封装。
7. **异步限制**：UI 与本地操作使用 `TimerAsyn`，禁止在异步上下文中修改单位位置、属性等游戏状态。
8. **代码风格**：转换后的代码应遵循 xmFramework 规范：lowerCamelCase、中文注释、禁止 `pairs`、优先 `xmapi`。

## 常用搜索路径

- 原生 API：`scripts/engine/jass.lua`、`jass.common`
- 高级封装：`scripts/quick/` 下对应模块
- 事件系统：`scripts/quick/unit_event/`
- UI 系统：`scripts/cocos/jass/ui/`
- 参考 JASS：`map/map/war3map.j`、`.trae/.agents/skills/jass2lua/common.j`、`.trae/.agents/skills/jass2lua/blizzard.j`
