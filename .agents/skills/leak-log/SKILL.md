---
name: "leak-log"
description: "指导 xmFramework War3 地图使用 Lua 自动采集泄露日志：通过 require \"jass.japi\" 调用 XMLeakCheck 建立检查基线，创建异步周期计时器，并每 60 秒调用 XMLeakInfo 记录句柄和内存信息。当用户需要新增、修改或排查这套 Lua XMLeak 启动与定时记录逻辑时调用。"
---

# Lua XMLeak 自动泄露日志

在 Lua 游戏启动代码中加载 `jass.japi` 和 `framework.timer_asyn`，调用 `japi.XMLeakCheck()` 建立本局泄露检查基线，再用 `TimerAsyn.Loop()` 创建异步循环计时器。计时器每 60 秒调用一次 `japi.XMLeakInfo()`，持续记录当前客户端的句柄和内存状态。

## 核心接入

将以下代码放到只执行一次的游戏启动模块中，例如地图的 `xmapi_init.lua` 或项目统一的游戏初始化入口：

```lua
local japi = require "jass.japi"
local TimerAsyn = require "framework.timer_asyn"

local leak_log_started = false
local leak_log_timer

local function start_leak_log()
    if leak_log_started then
        return
    end
    leak_log_started = true

    -- 游戏开始时建立一次泄露检查基线
    japi.XMLeakCheck()

    -- TimerAsyn.Loop 会创建并启动异步循环计时器
    leak_log_timer = TimerAsyn.Loop(60, function()
        japi.XMLeakInfo()
    end)
end

start_leak_log()
```

在当前工程中，`jass.japi` 已经暴露泄露相关 native，因此不需要在 Lua 中声明 native，也不需要编写 JASS 包装函数。异步计时器统一使用 `framework.timer_asyn`，不要直接在业务模块中调用底层计时器 native。

## 启动位置与顺序

遵守以下接入顺序：

1. 在游戏基础框架加载完成后、主要玩法大量创建对象之前调用 `start_leak_log()`。
2. 保证启动模块只被执行一次；如果同一逻辑可能被多个入口加载，使用启动标记或模块缓存防止创建多个计时器。
3. 只在启动阶段调用一次 `japi.XMLeakCheck()`。不要把它放进 60 秒回调，否则每次采样都会重置检查基线。
4. 让周期计时器持续运行到地图结束。不要在 `XMLeakInfo` 回调中销毁它。
5. `XMLeakInfo` 是异步日志采样调用；回调中不要修改单位、玩家资源、属性、科技、掉落或其他同步游戏状态。

## 可选的模块封装

需要由其他模块控制启动和停止时，将状态封装成模块接口；泄露 native 仍然只从 `jass.japi` 调用，计时器使用 `framework.timer_asyn`：

```lua
local japi = require "jass.japi"
local TimerAsyn = require "framework.timer_asyn"

local LeakLog = {
    started = false,
    timer = nil,
}

function LeakLog.Start()
    if LeakLog.started then
        return
    end
    LeakLog.started = true

    japi.XMLeakCheck()
    LeakLog.timer = TimerAsyn.Loop(60, function()
        japi.XMLeakInfo()
    end)
end

function LeakLog.Stop()
    if LeakLog.timer ~= nil then
        TimerAsyn.DestroyTimer(LeakLog.timer)
        LeakLog.timer = nil
    end
    LeakLog.started = false
end

return LeakLog
```

只有确实需要停止或重新开始采集时才调用 `Stop()`。重新开始会再次执行 `XMLeakCheck()` 并建立新的基线；普通地图运行不需要主动停止这个周期计时器。

## 运行时检查

接入完成后按以下顺序验证：

1. 确认 `require "jass.japi"` 和 `require "framework.timer_asyn"` 在目标地图运行环境可用，且 `japi.XMLeakCheck`、`japi.XMLeakInfo`、`TimerAsyn.Loop` 存在。
2. 确认启动阶段执行一次 `japi.XMLeakCheck()`，而不是每次加载场景或每次计时器触发时执行。
3. 让游戏运行至少 120 秒，确认 `japi.XMLeakInfo()` 至少被调用两次。
4. 重复打开场景、生成并销毁单位/物品/特效/UI，再观察泄露日志中对应句柄或内存项是否持续增长。
5. 若需要主动停止，调用 `TimerAsyn.DestroyTimer(timer)`；不要只把 Lua 变量设为 `nil`，否则底层计时器仍可能继续运行。

## 与其他接口的边界

- `japi.XMLeakCheck()`/`japi.XMLeakInfo()` 是本技能的周期泄露日志采样接口。
- `XMLogMemoryOpen`/`XMLogMemoryUses` 是另一套内存快照接口；用户明确要求 XMLeak 时不要用它们替换 `XMLeakCheck`/`XMLeakInfo`。
- `w3api.Leak()`、`XMShowDebugInfo()` 和 `XMShowDebugInfoEx()` 属于手动句柄统计与可视化调试功能，需要分类计数、增量或 `unknown` 句柄时使用 `leak` 技能。
- 泄露日志只负责记录，不会自动释放单位、物品、特效、计时器、事件或 UI。发现某类数据持续增长后，应回到创建方和销毁方检查生命周期清理。

## 常见错误

- 使用一次性异步计时器，导致只采样一次；泄露日志必须使用 `TimerAsyn.Loop(60, callback)`。
- 把 `japi.XMLeakCheck()` 放进周期回调，导致基线不断重置。
- 在多个初始化文件中各自创建一个周期计时器，造成重复日志和重复 native 调用。
- 在异步回调中执行同步玩法逻辑，引发不同步或本地状态不一致。
- 只把计时器引用设为 `nil`，没有调用 `TimerAsyn.DestroyTimer()`。
- 只检查 Lua GC 内存，却把它当成 War3 句柄泄露；应结合 XMLeak 日志和对象生命周期共同判断。
