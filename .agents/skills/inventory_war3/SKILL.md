---
name: "inventory_war3"
description: "提供 War3 原生物品栏的读写、扩容和 xmapi 原生 UI 事件绑定指导。适用于单位自带物品栏，不适用于自定义背包。"
---

# inventory_war3 - War3 原生物品栏

本 Skill 面向 War3 单位自带的原生物品栏。使用 `jass.common` 的物品 API 与 `engine.xmapi` 的物品栏、原生 UI 接口；物品栏按钮事件必须通过 `xmapi.XMFrameSetScriptByCode` 绑定。

## 适用范围

- 给单位添加、移除、读取、查找、移动原生物品栏物品。
- 调整原生物品栏容量，或遍历全部原生格位。
- 获取原生背包 UI、正在拖动的物品，并监听格子的鼠标事件。

不适用于多页背包、仓库、装备栏或自定义格子 UI；这些场景使用 `grid`、`inventory_bar` 或 `SpecialBar` Skill。

## 前置约定

- 格子索引从 `0` 开始，展示给玩家时再加 `1`。
- `xmapi.XMGetInventoryCapacity()` 不接收 `unit`，返回原生物品栏 UI 的最大格数。
- `xmapi.XMUnitInventorySize(unit)` 返回指定单位实际可用的格数。遍历单位物品栏时优先使用它。
- 普通原生背包通常为 6 格；单位必须拥有背包技能才能使用物品栏。

```lua
local jass = require "jass.common"
local xmapi = require "engine.xmapi"
```

## 基础读写

### 遍历与空位

```lua
local function findEmptySlot(unit)
    for pos = 0, xmapi.XMUnitInventorySize(unit) - 1 do
        if xmapi.XMUnitItemInSlot(unit, pos) == nil then
            return pos
        end
    end
    return -1
end

local function listItems(unit)
    for pos = 0, xmapi.XMUnitInventorySize(unit) - 1 do
        local item = xmapi.XMUnitItemInSlot(unit, pos)
        if item then
            print(("slot %d: %s"):format(pos + 1, jass.GetItemName(item)))
        end
    end
end
```

### 添加、移除与指定格

```lua
-- 将现有物品放入第一个可用格；成功返回 true。
local added = jass.UnitAddItem(unit, item)

-- 以物品原始 ID 创建物品并放入指定格；pos 从 0 开始。
local placed = jass.UnitAddItemToSlotById(unit, itemId, pos)

-- 以物品原始 ID 创建物品并自动放入可用格；返回 item 或 nil。
local newItem = jass.UnitAddItemById(unit, itemId)

-- 仅从物品栏移除，不销毁物品。
jass.UnitRemoveItem(unit, item)

-- 从指定格移除并返回物品，不销毁物品。
local removed = jass.UnitRemoveItemFromSlot(unit, pos)
```

`UnitAddItem` 失败时应检查返回值。需要彻底删除物品时，先 `UnitRemoveItem`，再 `jass.RemoveItem(item)`。

### 查找与移动

```lua
-- 查找具体物品或首个同类型物品；未找到均返回 -1。
local itemPos = xmapi.XMInventoryFindItem(unit, item)
local typePos = xmapi.XMInventoryFindItemId(unit, itemId)

-- 将背包内物品移动到空格。原生 API 没有单一的交换两个现有格子的调用。
local function moveToEmptySlot(unit, item, pos)
    if xmapi.XMUnitItemInSlot(unit, pos) ~= nil then
        return false
    end
    return jass.UnitDropItemSlot(unit, item, pos)
end
```

需要统计多个同类型物品时，应遍历 `XMUnitInventorySize(unit)`；`XMInventoryFindItemId` 只返回第一个匹配格。

## 状态与扩容

### 禁用物品栏

```lua
-- true 禁用，false 恢复。禁用后不能使用、拾取或丢弃物品。
xmapi.XMUnitDisableInventory(unit, true)
xmapi.XMUnitDisableInventory(unit, false)
```

### 扩展原生格位

1. 在 `物编.xlsx` 修改单位使用的背包技能，通常为 `AInv`。
2. 修改技能的 `DataA1` / `inv1` 为目标格数。该值为整数，最小有效值为 `6`，小于 `6` 不生效。
3. 使用 `updateSlk` 将物编同步到地图。
4. 在游戏内校验 UI 容量与单位容量，并按实际容量遍历格子。

```lua
local uiCapacity = xmapi.XMGetInventoryCapacity()
local unitCapacity = xmapi.XMUnitInventorySize(unit)
print(("UI slots=%d, unit slots=%d"):format(uiCapacity, unitCapacity))
```

扩容只增加原生物品栏格位，不能提供分页、仓库或自定义拖拽规则。

## 原生 UI 与手持物品

```lua
-- 原生物品栏容器。
local inventoryFrame = xmapi.XMFrameGetInventoryBar()

-- 获取指定格子的原生按钮；不存在时可能为 nil。
local button = xmapi.XMFrameGetItemBarButton(pos)

-- 获取或清除玩家当前从原生物品栏拖起的物品。
local holdItem = xmapi.XMFrameGetHoldItem()
xmapi.XMFrameClearHoldItem()
```

上述 UI 和鼠标回调都是本地行为。回调内不要直接修改会影响所有玩家的同步游戏状态；需要触发游戏逻辑时，接入项目已有的同步命令或同步事件。

## 绑定物品栏按钮事件

使用 `xmapi.XMFrameSetScriptByCode(frame, event, fn)` 为每个原生格子注册回调。推荐在游戏 UI 已初始化、且扩容配置已生效后调用一次。

```lua
local function bindInventoryEvents()
    for pos = 0, xmapi.XMGetInventoryCapacity() - 1 do
        local button = xmapi.XMFrameGetItemBarButton(pos)
        if button then
            local slot = pos
            xmapi.XMFrameSetScriptByCode(button, xmapi.FrameEvent.MouseEnter, function()
                -- 隐藏原生提示
                xmapi.XMFrameShow(xmapi.DzFrameGetTooltip(), false)
                -- 显示本地提示框。
                print("enter slot " .. (slot + 1))
            end)

            xmapi.XMFrameSetScriptByCode(button, xmapi.FrameEvent.MouseLeave, function()
                -- 隐藏本地提示框。
                print("leave slot " .. (slot + 1))
            end)

            ---这个得按用户需求注册
            xmapi.XMFrameSetScriptByCode(button, xmapi.FrameEvent.MousePressed, function()
                local selectedUnit = xmapi.XMGetPlayerSelectMainUnit()
                local item = selectedUnit and xmapi.XMUnitItemInSlot(selectedUnit, slot)
                if item then
                    print(("pressed slot %d: %s"):format(slot + 1, jass.GetItemName(item)))
                end
            end)
        end
    end
end
```

可绑定的常用 `xmapi.FrameEvent`：

| 枚举 | 说明 |
| --- | --- |
| `MousePressed` | 鼠标点击 |
| `MouseEnter` / `MouseLeave` | 鼠标进入 / 离开 |
| `MouseDown` / `MouseUp` | 鼠标按下 / 释放 |
| `MouseWheel` | 滚轮 |
| `MouseDoubleclick` | 鼠标双击 |
| `Hide` / `Show` | UI 隐藏 / 显示 |

回调不提供格子索引参数，因此循环内必须为每个 `pos` 创建闭包，如上例所示。不要写成循环结束后再共用同一个索引变量。

## 相关接口源码

- `scripts/engine/xmapi.lua`
- `scripts/engine/lapi.lua`
- `thirdparty/jass/common.lua`
