---
name: "item_event_callback"
description: "提供物品销毁事件回调的使用指导。当用户需要在物品被移除/销毁时执行清理逻辑时调用。"
---

# item_event_callback - 物品事件回调

本 Skill 基于 `scripts/framework/item_event_callback.lua`，提供物品释放（销毁）事件的注册与管理。当游戏内物品被移除时，框架会自动触发已注册的回调。

## 触发时机

- 用户需要在物品被销毁时清理相关 UI 或数据。
- 用户需要监听物品移除事件来回收缓存。
- 用户需要统一处理物品死亡/消失逻辑。

## 核心概念

- **物品销毁事件**：当 War3 中的物品被移除时触发。
- **回调组**：使用 `EventGroup` 管理多个回调，支持按 `tag` 添加和移除。
- **枚举物品**：内部通过 `xmapi.XMGetEnumItem()` 获取当前触发事件的物品句柄。

## 注册物品销毁事件

```lua
local ItemEventCallback = require "framework.item_event_callback"

-- 添加回调
ItemEventCallback.AddItemDestroyCallback("my_item_cleanup", function(item)
    print("物品被销毁:", item)
    -- 清理与该物品关联的 UI、特效或数据
end)
```

## 移除物品销毁事件

```lua
-- 按 tag 移除
ItemEventCallback.RemoveItemDestroyCallback("my_item_cleanup")
```

## 使用示例

```lua
local ItemEventCallback = require "framework.item_event_callback"

-- 监听所有物品销毁
ItemEventCallback.AddItemDestroyCallback("global_item_destroy", function(item)
    -- 如果该物品有绑定的预选择 UI，则分离
    local PreselectUI = require "quick.ui.preselect_ui"
    PreselectUI.DetachUI(item)
end)
```

## 注意事项

1. 当前模块只提供 `AddItemDestroyCallback` / `RemoveItemDestroyCallback`，即仅支持物品销毁事件。
2. 回调在物品销毁时同步触发，可用于释放关联资源。
3. 回调参数 `item` 是物品句柄，在回调执行完毕后该句柄将失效。
4. 如果多个系统都需要监听，建议使用不同的 `tag` 分别注册，避免互相覆盖。
5. 该模块与 `framework.unit_event_callback` 类似，但只处理物品相关事件。
