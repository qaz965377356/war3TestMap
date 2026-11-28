---
name: "static-async-check"
description: "静态审查 War3 地图代码的异步合规性。当用户要检查界面回调事件、硬件事件回调（鼠标/键盘/滚轮/窗口焦点）、异步计时器、异步触发器、jass.ExecuteFunc 等 JASS 运行函数、GetLocalPlayer 分支中设置的本地值是否被外部同步逻辑使用，或需要把本地数据通过同步函数发送并在同步事件里统一设置值时调用。"
---

# static-async-check - 静态异步检查

本技能用于在不运行游戏的情况下，静态审查代码中所有界面回调、硬件事件回调（鼠标/键盘/滚轮/窗口焦点）、异步计时器/异步触发器、`jass.ExecuteFunc` 等 JASS 运行函数与 `GetLocalPlayer` 分支，确认异步上下文中设置的值不会流入同步游戏逻辑。运行时检测（`XMAsynCheck`、多玩家 hash 对比）见 `checksync` 技能。

## 核心规则

异步上下文中写入的值只属于当前客户端：

1. 在界面回调、硬件事件回调、`GetLocalPlayer` 分支、异步计时器、异步触发器、JASS 运行函数等异步上下文中设置的值，禁止在异步上下文之外被读取或依赖。
2. 禁止在异步上下文内直接修改游戏状态（单位、物品、金币、属性、技能、特效、事件、全局随机数等）；异步入口内只允许调用获取/查询类 API 和本机 UI 操作，禁止创建同步计时器、注册事件/触发器、消耗同步随机数、创建单位/物品/特效等写操作。
3. 本地值需要影响所有玩家时，必须调用同步函数把数据发送给其他玩家，然后在同步事件回调里由所有客户端统一设置值。
4. 发送后不能立即读取结果；权威值以同步事件中设置的结果为准。
5. 不允许用“每台客户端各自在本地算一遍”的方式代替同步。
6. `if ... GetLocalPlayer() ... then ... end` 的整个分支（含 `else` / `elseif`）都按异步上下文处理；`GetLocalPlayer()` 不得作为创建/写操作 API 的参数（如 `jass.CreateUnit(GetLocalPlayer(), ...)`）。

## 审查范围

- 审查 `scripts/game` 与用户业务代码；`scripts/quick`、`scripts/framework` 只读审查，发现问题报告给框架维护者，不直接修改。
- `map/scripts` 是构建副本，不重复审查。
- 只用于本地 UI 展示、不写入共享状态的值不算违规。

## 第一步：枚举异步入口

先用 `references/scan_async_calls.py` 生成候选位置，再逐项复核：

```bash
python .agents/skills/static-async-check/references/scan_async_calls.py scripts/game --context 2
python .agents/skills/static-async-check/references/scan_async_calls.py scripts --category async_entry local_player
python .agents/skills/static-async-check/references/scan_async_calls.py scripts --json > async_scan.json
```

输出按 `async_entry` / `local_player` / `forbidden` 分组，包含 `文件:行`、所在函数和代码行；脚本还会识别 `if ... GetLocalPlayer() ... then` 分支范围，并把分支内命中标记为对应作用域。不传路径时默认扫描 `scripts/game`，全量审查需显式传 `scripts`；相对路径优先按当前目录解析，其次按项目根目录解析。默认排除 `map/`、`.agents/`、`thirdparty/`、`scripts/engine/`、`scripts/cocos/`。脚本只做文本定位，不解析调用上下文，命中结果仍按第二至第四步人工确认。

### 界面回调

| 注册方式 | 判定 |
|---|---|
| `xmapi.DzFrameSetScriptByCode(界面, 事件, 回调, false)` | 异步；只有第 4 参显式 `true` 才是平台同步事件 |
| `xmapi.XMFrameSetScriptByCode(界面, 事件, 回调)` | 原生 UI 回调，异步 |
| `UI.UIBase:SetCallback_MouseClick/MouseEnter/...` | 内部固定 `sync=false`，异步 |
| `require "framework.ui.uiModule"` 的 `SetMouseEvent(界面, 事件, 回调)` | 同上 |
| `xmapi.XMSetFrameAnimnameStartCallback/EndCallback` | 界面动画回调，按异步处理 |
| `xmapi.XMSetWidgetAnimnameStartCallback/EndCallback` | 模型动画回调，按异步处理 |
| `xmapi.XMMouseDataEventByCode`、`xmapi.XMPortraitDetailRegisterEvent`、`xmapi.XMWidgetDetailRegisterEvent`、`xmapi.XMGroupDetailRegisterEvent`、`xmapi.XMCommandBarRegisterEvent` | 本地界面交互/展示回调 |
| Cocos `addTouchEventListener`、`addClickEventListener`、`CCNodeEvent.RegisterScript` | 本地触摸/悬停事件 |
| `UpdateCallback.AddUpdateCallback` / `xmapi.XMAddUpdateCallback` | 每帧本地回调，帧率各端不同，按异步处理 |

### 硬件事件（鼠标 / 键盘 / 滚轮 / 窗口）

硬件事件回调同样属于异步上下文，与界面回调同等审查。

| 注册方式 | 判定 |
|---|---|
| `xmapi.XMTriggerRegisterMouseEventByCode(触发器, 按钮, 状态, sync, 回调)` | `sync=false` 时内部改走 `XMRegisterMouseEventByCode`，异步；只有显式 `true` 才走 `DzTriggerRegisterMouseEventByCode` 平台同步事件 |
| `xmapi.XMTriggerRegisterMouseMoveEventByCode(id, sync, 回调)` | `sync=false` 异步，鼠标移动只在本机触发 |
| `xmapi.XMTriggerRegisterMouseWheelEventByCode(id, sync, 回调)` | `sync=false` 异步，回调内用 `XMGetWheelDelta` 读取滚动量 |
| `xmapi.XMTriggerRegisterKeyEventByCode(触发器, 按键, 状态, sync, 回调)` | `sync=false` 异步，回调内用 `XMGetTriggerKey` / `XMIsKeyDown` 读取按键 |
| `xmapi.XMTriggerRegisterWindowResizeEventByCode(id, sync, 回调)` | `sync=false` 异步，各端窗口尺寸不同 |
| `xmapi.XMRegisterWindowSetFocusEventByCode(回调)` / `xmapi.XMRegisterWindowKillFocusEventByCode(回调)` | 窗口获得/失去焦点，仅本机触发，按异步处理 |
| `xmapi.XMTriggerRegisterMouseUnderEventTrg(触发器, 模式)` / `xmapi.XMTriggerRegisterMouseLeaveEventTrg(触发器, 模式)` | 鼠标指向/离开物体，本地触发 |
| `xmapi.XMRegisterMouseEventByCode`、`xmapi.XMRegisterKeyEventByCode`、`xmapi.XMRegisterMouseMoveEventByCode`、`xmapi.XMRegisterMouseWheelEventByCode`、`xmapi.XMRegisterWindowResizeEventByCode` | 底层异步注册，等价于 `sync=false` 分支 |
| `xmapi.XMGetMouseFocus()`、`XMGetMouseXY()`、`XMGetMouseXYRelative()`、`XMGetMouseTerrainXYZ()`、`XMGetTriggerKey()`、`XMGetWheelDelta()`、`XMIsKeyDown()`、`XMGetKeyState()`、`XMGetWindowSize()`、`XMGetClientSize()` / `XMGetClientWidth()` / `XMGetClientHeight()` | 读取本机硬件状态，各端结果不同，不能作为同步逻辑输入 |
| `kkapi.DzIsWindowActive()`、`kkapi.DzIsWindowMode()` | 本机窗口状态，按本地值处理 |

硬件事件检查要点：

- 回调内写入的模块变量、缓存、选中项、按键计数等，不能被同步事件、主循环或其他模块的同步逻辑读取。
- 需要让其他玩家知道“某玩家按了键/点了鼠标”时，在回调里用 `Command.Send` / `Command.SendImm` 发送，再由 `Command.Add` 的同步回调统一处理；不要在回调里直接改单位、属性、金币等游戏状态。
- 即使硬件事件注册时传 `sync=true`，回调也应只做校验和统一设值，不要依赖本机的光标位置、窗口焦点、鼠标指向物体等本地状态。
- `XMTriggerRegisterMouseEventByCode` 在 `sync=false` 时不使用传入的触发器，而是直接注册异步回调；扫描时统一按硬件事件入口处理。

### 异步计时器、异步触发器与 JASS 运行函数

| 入口 | 判定 |
|---|---|
| `TimerAsyn.Once/Loop/Count`（底层 `lapi.AsynTimerStart`） | 异步计时器，只在本地帧驱动 |
| `xmapi.XMAsynTimerStart`（等价 `lapi.AsynTimerStart`） | 异步计时器启动函数 |
| `xmapi.XMTriggerExecuteA(触发器)`、`xmapi.XMExecuteTrigger(触发器)`、`lapi.ExecuteTriggerA(触发器)` | 异步执行触发器：动作立即在本地执行，不检查条件，不能修改同步数据 |
| `xmapi.ConditionalTriggerExecuteA(触发器, 检查启用)`、`JassHelper.ConditionalTriggerExecuteA(触发器, 检查启用)` | 异步版条件执行触发器，内部同样走 `XMExecuteTrigger` |
| `jass.ExecuteFunc(函数名)` | 运行 JASS 函数：不切换上下文，在当前上下文执行；从异步上下文调用时，整个函数体都按异步审查 |
| `jass.TriggerExecute(触发器)` / `jass.TriggerExecuteWait(触发器)` | 在当前上下文运行触发器（忽略条件）；若调用方在异步上下文，被运行的触发器动作也按异步审查 |

要点：

- 异步计时器回调里不能再启动同步计时器 `Timer.Once/Loop/Count`，也不能直接改游戏状态；嵌套函数、闭包、`jass.ExecuteFunc` 目标函数都在同一异步上下文内。
- 异步触发器不是同步广播手段：需要让所有玩家统一设值时用 `Command.Send` / `Command.SendImm` + `Command.Add`，不要用 `XMTriggerExecuteA` 代替。
- `jass.ExecuteFunc` / `jass.TriggerExecute` / `jass.TriggerExecuteWait` 本身不判断同步性，静态审查必须回溯调用链，确认调用点是否位于界面回调、硬件事件、`GetLocalPlayer` 分支、异步计时器或异步触发器内。
- 同步上下文里的 `jass.ExecuteFunc`（例如 `Command.Add("xmfw", ...)` 内部）属于同步执行，不在违规范围，但要确认被调用函数没有读取异步值。


扫描时至少覆盖以下模式：

```
SetCallback_Mouse
SetMouseEvent
DzFrameSetScriptByCode
XMFrameSetScriptByCode
SetFrameAnimnameStartCallback
SetWidgetAnimnameStartCallback
addTouchEventListener
CCNodeEvent.RegisterScript
XMTriggerRegisterMouseEventByCode
XMTriggerRegisterMouseMoveEventByCode
XMTriggerRegisterMouseWheelEventByCode
XMTriggerRegisterKeyEventByCode
XMTriggerRegisterWindowResizeEventByCode
XMRegisterMouseEventByCode
XMRegisterKeyEventByCode
XMRegisterMouseMoveEventByCode
XMRegisterMouseWheelEventByCode
XMRegisterWindowResizeEventByCode
XMRegisterWindowSetFocusEventByCode
XMRegisterWindowKillFocusEventByCode
XMTriggerRegisterMouseUnderEventTrg
XMTriggerRegisterMouseLeaveEventTrg
DzIsWindowActive
DzIsWindowMode
MouseDataEventByCode
AddUpdateCallback
TimerAsyn
AsynTimerStart
XMTriggerExecuteA
XMExecuteTrigger
ExecuteTriggerA
ConditionalTriggerExecuteA
ExecuteFunc
TriggerExecuteWait
TriggerExecute
```

### 本地玩家与本地输入

- `jass.GetLocalPlayer()`、`lapi.GetLocalPlayer()`、`xmapi.XMGetLocalPlayer()`
- `JassHelper.IsLocalPlayer(player)`、`JassHelper.IsLocalPlayerId(playerId)`
- `xmapi.XMGetPlayerSelectMainUnit()`（本地选中的主单位，异步）
- `xmapi.XMGetUnitUnderMouse()`、`xmapi.XMGetItemUnderMouse()`、`xmapi.XMGetMouseXY()`、`xmapi.XMGetMouseTerrainXYZ()`、`xmapi.XMGetMouseXYRelative()`、`xmapi.XMGetTriggerKey()`、`xmapi.XMGetWheelDelta()`、`xmapi.XMIsKeyDown()`、`xmapi.XMGetMouseFocus()`、`xmapi.XMGetWindowSize()`、`xmapi.XMGetClientSize()`
- 平台、存档、HTTP、宿主回调、本地缓存、热更新分支
- `math.random` / `math.randomseed`：任何异步分支中的调用都会推进本机全局随机序列，等同于异步违规

扫描时至少覆盖以下模式：

```
GetLocalPlayer
IsLocalPlayer
GetPlayerSelectMainUnit
GetUnitUnderMouse
GetItemUnderMouse
GetMouseXY
GetMouseTerrainXYZ
GetMouseFocus
GetTriggerKey
GetWheelDelta
IsKeyDown
GetKeyState
GetWindowSize
GetClientSize
math\.random
```

`GetLocalPlayer` 本身不会导致不同步，问题出在分支内修改游戏状态，或把本地结果带到分支外继续参与同步逻辑。

## 第二步：检查异步入口内设置的值

逐个回调记录（界面回调、硬件事件、异步计时器/触发器、JASS 运行函数同等对待）：

1. 位置：`文件:行号`、注册 API、回调函数名。
2. 边界：回调函数体，以及其中定义并调用的嵌套函数/闭包。
3. 写入目标：
   - 模块级 local / 全局变量 / upvalue
   - 表字段、对象字段（`self._xxx`、`Module.xxx`、`_cache[key]`）
   - 共享业务数据（背包、格子、属性、状态机、脏标记、计数器）
   - 游戏状态 API
4. 外部读取点：在回调之外搜索同名变量/字段的所有读取位置，重点看：
   - 同步事件（单位事件、计时器、主循环、`Command.Add` 回调）
   - 其他模块的同步逻辑
   - 奖励、伤害、胜负、掉落、随机数、排序、序列化/哈希
5. 判定：
   - P1：同步逻辑读取了异步写入的值，或异步回调直接修改游戏状态 → 必然不同步
   - P2：值只在 UI/异步内使用，但跨模块共享、存在竞态或已过期风险
   - P3：仅命名/注释缺少“本地值”说明等可维护性问题

典型违规写法：

```lua
-- 错误：UI 回调（异步）直接修改游戏状态
button:SetCallback_MouseClick(function()
    xmapi.XMSetUnitAttrInteger(unit, attrId, 10)  -- 只有点击的客户端执行 → desync
end)

-- 错误：异步写入的本地值被同步逻辑读取
local _selected = 0
button:SetCallback_MouseClick(function()
    _selected = 2                -- 只有本地玩家写入
end)
local function onRoundStart()    -- 同步事件
    if _selected == 2 then       -- 读取本地值 → 各端结果不同
        spawnBoss()
    end
end

-- 错误：异步分支消耗全局随机数
if jass.GetLocalPlayer() == player.handle then
    local offset = math.random(-20, 20)  -- 推进本机随机序列
    frame:setPosition(offset, 0)
end

-- 错误：硬件事件（异步）写入的按键状态被同步逻辑读取
xmapi.XMTriggerRegisterKeyEventByCode(trig, key, status, false, function()
    _keyPressed = true        -- 只有按下的客户端写入
end)
local function onCast()       -- 同步事件
    if _keyPressed then       -- 读取本地值 → 各端结果不同
        castSkill()
    end
end

-- 错误：异步触发器动作修改同步数据
local asyncTrig = jass.CreateTrigger()
jass.TriggerAddAction(asyncTrig, function()
    xmapi.XMSetUnitAttrInteger(unit, attrId, 10)  -- 异步触发器里改属性 → desync
end)
xmapi.XMTriggerExecuteA(asyncTrig)
```

允许的写法（只改本地 UI）：

```lua
button:SetCallback_MouseClick(function()
    frame:setVisible(true)
    frame:setPosition(0, 0)
    -- 不写共享状态、不调游戏状态 API、不用 math.random
end)
```

## 第三步：检查 GetLocalPlayer 分支

对每一处本地玩家判断，分别检查分支内和分支之后的代码：

- 允许：显示/隐藏界面、改文本/图标/透明度/位置、本地音效、镜头、本地日志。
- 禁止：创建/删除/移动单位、物品、特效；改金币、木材、人口、属性、技能、生命、命令；在本地分支直接调用同步事件的业务处理函数（本地数据必须先通过 `Command.Send` / `Command.SendImm` 广播，再由同步回调统一执行）；启动同步计时器 `Timer.Once/Loop/Count`；注册事件/触发器；调用 `math.random` / `math.randomseed`；把本地判断结果用于同步分支。完整禁用清单见第四步。
- 整个 `if` / `elseif` / `else` 分支都属于异步上下文，只能调用获取类 API 与本机 UI 操作；`GetLocalPlayer()` 本身也不能作为创建/写操作 API 的参数。
- 检查该分支内写入的外部变量是否会在此分支之外被同步逻辑读取。
- 检查“先取本地值、再在分支外使用”的写法：

```lua
-- 错误：本地值逃逸到分支外
local isMine = jass.GetLocalPlayer() == player.handle
if isMine then
    frame:setVisible(true)
end
if isMine then
    xmapi.XMUnitAddAbility(unit, abilId)  -- 分支外仍是本地判断 → desync
end

-- 错误：GetLocalPlayer 作为创建参数
jass.CreateUnit(jass.GetLocalPlayer(), unitId, x, y, 0)  -- 各端创建归属不同的单位 → desync
```

## 第四步：检查异步入口内的禁用操作

异步入口（界面回调、硬件事件、异步计时器、异步触发器、`jass.ExecuteFunc` 等 JASS 运行函数）以及 `GetLocalPlayer` 分支内，**只允许调用获取/查询类 API 和本机 UI 展示操作**。以下操作一律禁止：

| 类别 | 禁止调用示例 |
|---|---|
| 启动同步计时器 | `Timer.Once` / `Timer.Loop` / `Timer.Count`、`Timer.CreateTimer` + `Timer.TimerStart`、`lapi.TimerStart`、`xmapi.XMTimerStart` |
| 消耗同步随机数 | `math.random`、`math.randomseed`、`jass.GetRandomInt`、`jass.GetRandomReal` |
| 注册事件 / 触发器 | `jass.CreateTrigger`、`jass.TriggerAddAction` / `TriggerAddCondition`、`TriggerRegister*`、`xmapi.XMTriggerRegister*`（同步模式）、`xmapi.DzTriggerRegisterSyncData`、`unit_event` / `item_event` 等模块的事件注册 |
| 创建 / 删除单位 | `jass.CreateUnit` / `CreateUnitByName` / `CreateUnitAtLoc`、`xmapi.XMCreateUnit` / `XMCreateUnitQuick`、单位池创建与回收、`jass.RemoveUnit` / `KillUnit` |
| 本地玩家作创建参数 | `jass.CreateUnit(GetLocalPlayer(), ...)`、`CreateItem(GetLocalPlayer(), ...)` 等把 `GetLocalPlayer()` 传进 Create/Add 类接口的写法 |
| 创建 / 删除物品、可破坏物 | `jass.CreateItem`、`jass.CreateDestructable`、`jass.RemoveItem`、`jass.RemoveDestructable` |
| 创建 / 销毁特效、闪电 | `jass.AddSpecialEffect` / `AddSpecialEffectLoc` / `AddSpecialEffectTarget`、`xmapi.XMAddSpecialEffect*`、`jass.DestroyEffect`、`jass.AddLightning*`、`effect` 模块的创建与绑定 |
| 其他共享状态写入 | 属性、金币、木材、人口、技能、生命、位置、背包/格子数据、科技、任务、胜负状态 |

允许的调用：

- 获取类：`Get*`、`Is*`、`Has*`、`Find*`、`Enum*`、`XMGet*`、`GetUnitName`、`XMGetWidgetLife` 等只读查询，前提是不修改共享状态。
- 本机 UI：`setVisible` / `setText` / `setPosition` / 本地音效 / 本地镜头 / 本地日志，只影响本机画面。

示例：

```lua
-- 错误：异步回调里启动同步计时器、注册触发器、创建单位与特效
button:SetCallback_MouseClick(function()
    Timer.Once(1.0, function()                        -- 只有本机启动 → desync
        xmapi.XMSetUnitAttrInteger(unit, attrId, 10)
    end)
    local trig = jass.CreateTrigger()
    jass.TriggerAddAction(trig, onEvent)              -- 触发器只在本机注册 → desync
    jass.CreateUnit(player, unitId, x, y, 0)          -- 单位只在本机创建 → desync
    jass.AddSpecialEffect("Abilities\\Spells\\...", x, y)  -- 特效只在本机创建
end)

-- 允许：只读查询 + 更新本机 UI
button:SetCallback_MouseClick(function()
    local name = jass.GetUnitName(unit)
    local life = xmapi.XMGetWidgetLife(unit)
    frame:setText(name .. " " .. tostring(life))
end)
```

扫描时至少覆盖以下模式：

```
Timer\.Once
Timer\.Loop
Timer\.Count
TimerStart
math\.random
randomseed
CreateTrigger
TriggerAddAction
TriggerAddCondition
TriggerRegister
DzTriggerRegisterSyncData
CreateUnit
CreateUnit.*GetLocalPlayer
CreateItem
CreateDestructable
AddSpecialEffect
DestroyEffect
AddLightning
```

判定：命中禁用 API 即 P1；即使注册的事件回调本身只读，注册行为只在一端发生也按 P1 报告。

## 第五步：把本地值改为同步

### 推荐：framework.command

```lua
local Command = require "framework.command"
local xmapi = require "engine.xmapi"

-- 1. 初始化阶段注册同步事件（所有客户端都会执行）
Command.Add("ui_action", function(player, data)
    -- 这里是同步上下文：所有客户端统一设置值
    local unit = xmapi.XMConvertWidget(data.id1, data.id2)
    if unit == nil then
        return
    end
    if data.action == "select" then
        applySelection(unit, data.value)  -- 替换为你的同步逻辑
    end
end)

-- 2. UI 回调（异步上下文）只负责发送，不直接改游戏状态
local function onConfirm()
    local unit = xmapi.XMGetPlayerSelectMainUnit()
    if unit == nil then
        return
    end
    local owner = xmapi.XMGetOwningPlayer(unit)
    if xmapi.XMGetPlayerId(owner) ~= xmapi.XMGetPlayerId(xmapi.XMGetLocalPlayer()) then
        return
    end
    local id1, id2 = xmapi.XMGetWidgetHashId(unit)
    Command.Send("ui_action", {
        action = "select",
        value = selectedIndex,
        id1 = id1,
        id2 = id2,
    })
    -- 不要在这里读结果或修改单位状态
end
```

要点：

- `Command.Send` 走 `xmapi.DzSyncData("xmfm", ...)`，`Command.SendImm` 走 `DzSyncDataImmediately`；数据由 `framework.encode.serialize` 序列化，只能放 number/string/boolean/普通 table，句柄要先转 `XMGetWidgetHashId`。
- `Command.Add` 的回调由 `DzTriggerRegisterSyncData` 触发器触发，所有客户端都会执行，属于同步上下文。
- 只在真正操作的那个本地玩家分支里发送一次；不要让每个客户端各自发送自己的本地状态。
- 同步回调要校验 `player` 和 `data`，不能无条件信任发送内容。
- 发送有延迟（通常 0~300ms），发送后立即读取本地状态得到的不是最终一致结果。

### 直接使用 Dz 同步接口

```lua
local jass = require "jass.common"
local xmapi = require "engine.xmapi"

-- 初始化阶段注册一次
local trig = jass.CreateTrigger()
xmapi.DzTriggerRegisterSyncData(trig, "my_mark", false)
jass.TriggerAddAction(trig, function()
    local data = xmapi.XMDzGetTriggerSyncData()
    local sender = xmapi.DzGetTriggerSyncPlayer()
    -- 同步上下文：所有客户端在这里统一设置值
end)

-- 异步侧发送
xmapi.DzSyncData("my_mark", data)
```

### 文档差异

`docs/异步说明.md` 中提到的全局 `Sync` / `SyncImm`、`wait` / `loop` / `await` / `aloop` 在当前 `scripts` 源码中没有对应实现；实际可用的同步出口是 `framework.command` 的 `Command.Send` / `Command.SendImm`（底层 `xmapi.DzSyncData` / `DzSyncDataImmediately`），同步/异步计时器分别是 `framework.timer` 的 `Timer` 与 `framework.timer_asyn` 的 `TimerAsyn`。该文档中的 `player:IsLocal()` 在 `QPlayer` 里也没有实现，判断本地玩家应使用 `quick.jass_helper` 的 `JassHelper.IsLocalPlayer(player)` / `IsLocalPlayerId(playerId)`，或直接比较 `xmapi.XMGetLocalPlayer()`。不要直接照抄上述全局函数，除非确认地图工程另外注入了它们。

## 输出格式

审查完成后按以下格式输出，避免只给结论不给位置。可直接用 `scan_async_calls.py` 输出的 `文件:行` 作为表格起点：

| 等级 | 位置 | 异步入口 | 写入的值 | 外部使用点 | 结论与修复 |
|---|---|---|---|---|---|
| P1 | `scripts/game/xxx.lua:123` | `SetCallback_MouseClick` | `self._selected` | `xxx.lua:456` 同步事件读取 | 改为 `Command.Send` + `Command.Add` 设置 |
| P1 | `scripts/game/xxx.lua:210` | `XMTriggerRegisterKeyEventByCode` | `_keyPressed` | `xxx.lua:520` 同步事件读取 | 改为 `Command.Send` + `Command.Add` 设置 |
| P2 | ... | ... | ... | ... | ... |

最后给出：总入口数、已检查回调数、`GetLocalPlayer` 处数、禁用操作命中数、P1/P2/P3 数量。

## 收尾检查

- 每个界面回调、硬件事件回调、异步计时器/触发器入口都有明确结论，不能只检查“看起来可疑”的。
- 所有 `if ... GetLocalPlayer() ... then` 分支（含 `elseif` / `else`）都已按异步上下文检查，`GetLocalPlayer()` 未被用作 Create/Add 类接口的参数。
- 每个异步入口内只出现获取类 API 与本机 UI 操作，未命中第四步的禁用清单；命中即 P1。
- 每个异步写入的值都追踪到了读取点；只写不读的本地值可以放行。
- 所有 P1 都给出同步改造方案，且方案中同步事件负责最终设值。
- 不把纯本地 UI 状态误报为违规。
- 不修改 `scripts/quick`、`scripts/framework`、`scripts/engine` 等禁止目录。
