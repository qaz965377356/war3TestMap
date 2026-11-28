---
name: "inventory_bar"
description: "提供 模拟背包系统 InventoryBar 的使用指导，包含数据初始化、物品增删、背包 UI 绑定与拖拽。当用户需要实现玩家背包/仓库/物品栏时调用。"
---

# inventory_bar - 背包系统

本 Skill 基于 `scripts/quick/InventoryBar/`，提供玩家背包数据管理、UI 显示和拖拽交互。核心由 `InventoryBarGroup`（管理所有背包实例）、`InventoryBar`（单个背包数据）、`InventoryBarUI` / `InventoryBarUIWar3`（界面）以及 `DragUI`（拖拽）组成。

## 触发时机

- 用户需要为玩家创建背包、仓库、物品栏等格子系统时。
- 用户需要向背包添加/移除真实物品或虚拟物品时。
- 用户需要显示/隐藏背包界面、翻页、选择物品时。
- 用户需要实现物品拖拽、交换、拆分、排序时。
- 用户需要处理背包错误事件或自定义背包事件时。

## 核心概念

- **InventoryBarGroup**：每个玩家可拥有多个命名背包，通过 `(player, name)` 唯一标识。
- **InventoryBar**：单个背包数据对象，底层基于 `GridData` 管理格子。
- **InventoryBarUI**：通用背包 UI，底层基于 `GridUI`。
- **InventoryBarUIWar3**：War3 原生物品栏 UI，底层基于 `GridUIWar3`。
- **DragUI**：全局拖拽组件，用于实现物品在格子间拖拽。
- **事件回调**：背包操作会通过 `eventCallback` 抛出事件，用于做额外处理（如音效、提示）。

## 初始化背包

```lua
local InventoryBarGroup = require "quick.InventoryBar.InventoryBarGroup"

-- 为玩家初始化一个 64 格的背包
InventoryBarGroup.Init(player, "main_bag", 64, "bag_", GridDataSave.Mode.Normal)

-- 初始化时不存档
InventoryBarGroup.Init(player, "temp_bag", 36, nil, GridDataSave.Mode.None)
```

## 常用数据操作

```lua
-- 添加真实物品到背包（会尝试堆叠，剩余数量返回并销毁或修改原物品）
InventoryBarGroup.AddItem(player, "main_bag", item)

-- 添加虚拟物品
InventoryBarGroup.AddVItem(player, "main_bag", itemid, num)

-- 添加到指定位置
InventoryBarGroup.AddItemToPos(player, "main_bag", qitem, num, pos)

-- 按类型移除指定数量
local remain = InventoryBarGroup.RemoveItem(player, "main_bag", itemid, num)

-- 按位置移除
InventoryBarGroup.RemovePos(player, "main_bag", pos, num, ret)

-- 检查是否能放下
local canPut = InventoryBarGroup.CheckPut(player, "main_bag", {
    { itemid = itemid1, num = 10 },
    { itemid = itemid2, num = 5 },
})

-- 查找空位
local pos = InventoryBarGroup.FindNull(player, "main_bag")

-- 查找物品
local pos = InventoryBarGroup.FindItem(player, "main_bag", itemid, 0)

-- 设置/获取最大格子数
InventoryBarGroup.SetMax(player, "main_bag", 80)
local max = InventoryBarGroup.GetMax(player, "main_bag")
```

## 获取背包对象

```lua
-- 获取背包对象
local inventoryBar = InventoryBarGroup.Get(player, "main_bag")

-- 直接操作数据
inventoryBar:AddItem(qitem)
inventoryBar:RemoveItem(itemid, num)
inventoryBar:RemovePos(pos, num)
inventoryBar:CheckPut(items)
local gridData = inventoryBar:GetData()
```

## 背包 UI

```lua
local InventoryBarUI = require "quick.InventoryBar.InventoryBarUI"
local InventoryBarUIWar3 = require "quick.InventoryBar.InventoryBarUIWar3"

-- 创建通用背包 UI
local ui = InventoryBarUI.new("main_bag_ui")

-- 绑定背包数据
ui:BindData(player, "main_bag")

-- 显示/隐藏
ui:Show(UI.AnchorType.CENTER, UI.GameUI._frameid, UI.AnchorType.CENTER, 0, 0)
ui:Close()

-- 翻页
ui:NextPage()
ui:PrevPage()
ui:SetPage(2)
local page = ui:GetPage()

-- 选择物品
ui:SelectItem(pos)

-- 拖拽物品
ui:DragItem(pos)

-- 当前选中索引
local idx = ui:GetCurSelectIndex()
```

### War3 原生物品栏 UI

```lua
-- 创建 War3 原生物品栏 UI
local war3UI = InventoryBarUIWar3.new("war3_bag", function(pos, gridUI, event, data)
    -- 处理 UI 事件
    return true
end)

-- 绑定数据
war3UI:BindData(gridData)
```

## 事件枚举 (InventoryBarEvent)

| 事件 | 值 | 说明 |
|------|-----|------|
| ADD | 1 | 添加物品 |
| UPDATE | 2 | 更新物品 |
| REMOVE | 3 | 移除物品 |
| ERROR | 100 | 错误事件 |
| ACCEPT | 101 | 接受拖拽 |
| SORT | 102 | 排序 |
| SYNCEVENT | 103 | 同步事件 |
| SPLIT | 104 | 拆分 |
| LOCK | 105 | 锁定 |
| PUTCHECK | 106 | 放置检查 |

## 错误枚举 (InventoryBarError)

| 错误 | 值 | 说明 |
|------|-----|------|
| ERROR_PLAYER | 0 | 玩家错误 |
| ERROR_ITEM | 1 | 物品错误 |
| ERROR_NUM | 2 | 数量错误 |
| ERROR_FULL | 3 | 背包已满 |
| ERROR_LOCK | 4 | 物品锁定 |

## 拖拽 UI (DragUI)

```lua
local DragUI = require "quick.InventoryBar.DragUI"

-- 开始拖拽
DragUI.Start({
    pos = pos,
    item = item,
    fn = function(targetUI, obj)
        -- 放置回调
    end
}, artPath, width, height)

-- 设置图标大小
DragUI.SetIconSize(0.04, 0.04)

-- 主动放置
DragUI.Put(targetUI)

-- 中断拖拽
DragUI.interrupt()

-- 获取拖拽数据
local obj = DragUI.GetObj()
```

## 事件回调示例

```lua
InventoryBarGroup.Init(player, "main_bag", 64, "bag_", GridDataSave.Mode.Normal,
    function(gridData, event, pos, data)
        if event == InventoryBarEvent.ERROR then
            print("背包错误:", data.err, "位置:", pos)
        elseif event == InventoryBarEvent.ADD then
            print("添加物品:", pos, data.item)
        end
    end)
```

## UI 事件回调示例

```lua
local ui = InventoryBarUI.new("main_bag_ui", function(pos, gridUI, event, data)
    if event == GridUI.Event.SELECT then
        print("选中物品:", pos)
    elseif event == GridUI.Event.ITEM_MOUSE then
        print("物品鼠标事件:", pos)
    elseif event == GridUI.Event.ERROR then
        print("UI 错误:", data.err)
    end
    return true
end)
```

## 注意事项

1. 背包必须先 `Init` 才能使用，重复初始化会报错。
2. `InventoryBarGroup.AddItem` 会尝试堆叠并自动销毁剩余数量为 0 的物品；返回剩余数量大于 0 表示背包已满。
3. `InventoryBarUI` 底层依赖 `GridUI`，`InventoryBarUIWar3` 底层依赖 `GridUIWar3`；通用 UI 与 War3 原生 UI 不要混用。
4. 背包拖拽、排序等操作会通过 `Command` 模块同步，因此涉及网络同步的背包需要正确配置存档和同步模式。
5. 物品锁定时无法被移除或移动，可用于绑定/任务物品保护。
6. `GridDataSave.Mode` 相关存档配置请参考 `grid` Skill 或 `scripts/quick/grid/GridDataSave.lua`。
