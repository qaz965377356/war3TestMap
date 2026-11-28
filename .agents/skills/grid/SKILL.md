---
name: "grid"
description: "提供背包/格子数据与 UI 的管理指导，包括物品增删、拖拽、存档、分页。当用户需要实现背包、仓库、装备栏、商店格子等网格系统时调用。"
---

# grid - 格子/背包系统

本 Skill 基于 `scripts/quick/grid/`，提供完整的格子数据管理（`GridData`）与格子 UI 渲染（`GridUI`）。支持物品增删、拖拽、存档、分页、事件回调，常与 `InventoryBar`、`SpecialBar` 配合使用。

## 触发时机

- 需要实现玩家背包、仓库、装备栏等网格系统时。
- 需要管理物品的添加、移除、使用、拖拽交换时。
- 需要将格子数据存档到本地或云端时。
- 需要监听格子选中、进入、离开、拖拽、按钮点击等事件时。

## 核心概念

- **GridData**：数据层，管理玩家某类格子的物品数组、最大数量、存档、事件。
- **GridUI**：表现层，负责根据 `GridData` 渲染格子、处理交互、刷新显示。
- **QItem**：格子中存放的物品对象，通常来自 `quick.item`。
- **存档模式**：通过 `GridDataSave` 配置，支持多种存档策略。
- **事件**：`GridData.Event`（ADD/UPDATE/REMOVE/REFRESH）与 `GridUI.Event`（SELECT/DRAG/ENTER/LEAVE 等）。

## 常用 API

### GridData

```lua
local GridData = require "quick.grid.GridData"

-- 创建格子数据
local data = GridData.new(playerid, tag, max, archivePrefix, archiveMode, eventCallback)

-- 加载存档
data:Load()

-- 绑定单位（用于物品冷却等）
data:BindUnit(unit)

-- 设置最大数量
data:SetMax(36)

-- 添加物品到指定位置
local old = data:AddToPos(item, pos)

-- 添加物品到空位置
local remain = data:AddToNull(item)

-- 添加物品（自动合并/寻找空位）
local remainCount = data:Add(item)

-- 获取/设置位置物品
local item = data:GetItem(pos)
data:SetItem(pos, item)

-- 移除物品
data:Remove(pos)

-- 查找空位/物品
local pos = data:FindNullPos(startPos)
local pos = data:Find(item)
```

### GridUI

```lua
local GridUI = require "quick.grid.GridUI"

-- 创建格子 UI
local ui = GridUI.new(name, xmui, view, itemTemplate, col, row, page, eventCallback)

-- 切换显示模式
ui:SetMode(name, xmui, view, itemTemplate, col, row, page, eventCallback)

-- 绑定数据
ui:BindData(gridData)

-- 获取绑定的数据
local data = ui:GetGridData()

-- 翻页
ui:SetPage(page)
ui:PageUp()
ui:PageDown()
```

## 事件

### GridData.Event

| 事件 | 说明 |
|------|------|
| `ADD` | 添加物品 |
| `UPDATE` | 更新物品 |
| `REMOVE` | 移除物品 |
| `REFRESH` | 刷新显示 |

### GridUI.Event

| 事件 | 说明 |
|------|------|
| `SELECT` | 选中格子 |
| `SELECT_CLEAR` | 取消选中 |
| `ENTER` / `LEAVE` | 鼠标进入/离开 |
| `DRAG` / `ACCEPT` | 拖拽/接受拖拽 |
| `BUTTON` | 按钮点击 |
| `ITEM_MOUSE` | 物品鼠标事件 |

## 注意事项

- `GridData` 操作会触发事件通知 `GridUI` 刷新，业务逻辑通常监听 `GridData` 事件而非直接操作 UI。
- 存档需要指定 `archivePrefix` 和 `archiveMode`，并在合适的时机调用 `Load()`。
- 物品使用次数、堆叠上限、是否无限等由 `QItem` 和 SLK 数据共同决定。
- 拖拽交换逻辑通常由 `InventoryBar.DragUI` 或 `SpecialBar.QuoteGridUI` 处理，不要重复实现。
- 绑定单位后，`GridUI` 会自动显示物品冷却和锁定状态。
