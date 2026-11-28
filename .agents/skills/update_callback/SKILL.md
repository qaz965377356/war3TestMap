---
name: "update_callback"
description: "提供每帧更新回调的使用指导。当用户需要注册每帧执行的逻辑（如 UI 动画、状态刷新）时调用。"
---

# update_callback - 每帧回调事件

本 Skill 基于 `scripts/framework/update_callback.lua`，提供游戏每帧更新时触发的回调注册机制。

## 触发时机

- 用户需要每帧执行 UI 刷新、动画更新或逻辑检测时。
- 用户需要一个稳定的帧更新回调替代手动创建 Timer 时。
- 用户需要获取帧间隔时间来处理平滑动画时。

## 核心概念

- **每帧回调**：与游戏帧率同步触发，回调函数接收 `delayTime`（上一帧到当前帧的时间差）。
- **底层实现**：优先使用 `XMAddUpdateCallback`（有 XM 库时），否则回退到 `XMFrameSetUpdateCallbackByCode`。
- **EventGroup**：使用 `EventGroup` 管理多个回调，支持按 `tag` 添加和移除。

## 注册更新回调

```lua
local UpdateCallback = require "framework.update_callback"

UpdateCallback.AddUpdateCallback("my_update", function(delayTime)
    -- 每帧执行
    print("帧间隔:", delayTime)
end)
```

## 移除更新回调

```lua
UpdateCallback.RemoveUpdateCallback("my_update")
```

## 查找更新回调

```lua
local cb = UpdateCallback.FindUpdateCallback("my_update")
if cb then
    cb.isStop = true
end
```

## 注意事项

1. 回调函数参数 `delayTime` 是上一帧到当前帧的时间差（秒），可用于平滑动画或物理模拟。
2. 该回调与游戏帧率相关，不同机器帧率不同，`delayTime` 也会变化。
3. 不建议在每帧回调中执行耗时操作，否则会导致游戏卡顿。
4. 适合用途：UI 动画、持续状态检测、简单逻辑刷新。
5. 不需要手动初始化，模块加载时会自动注册到底层帧更新系统。
