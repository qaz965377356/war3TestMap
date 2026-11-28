---
name: "SpecialBar"
description: "提供多功能特殊栏 UI 的管理指导，支持从背包拖拽物品、使用物品、事件回调。当用户需要实现快捷栏、技能栏、道具栏等可拖拽的特殊功能栏时调用。"
---

# SpecialBar - 多功能特殊栏

本 Skill 基于 `scripts/quick/SpecialBar/`，提供多功能特殊栏 UI 组件。支持从背包拖拽物品到特殊栏、点击使用、JASS 事件触发，常与 `grid` 和 `InventoryBar` 配合使用。

## 触发时机

- 需要实现快捷道具栏、技能栏、BUFF 道具栏等可拖拽栏位时。
- 需要从背包拖拽物品到特殊栏并保存映射关系时。
- 需要点击特殊栏物品触发同步命令（如使用物品）时。
- 需要从 JASS 监听特殊栏的添加、移除、使用、按钮、提示等事件时。

## 核心概念

- **SpecialBarUI**：多功能栏 UI 管理类，负责显示、隐藏、拖拽接受、使用物品。
- **QuoteGridUI**：特殊栏底层引用格子 UI，继承自 GridUI 的事件与渲染能力。
- **接受组 (`_acceptGroup`)**：配置允许从哪些来源拖拽，如 `"背包"`。
- **同步事件**：点击使用特殊栏物品时，通过 `Command.Send("specialBar", ...)` 同步。
- **JASS 触发器**：`jass_ext.lua` 中注册了多种事件触发器，方便在 GUI 中响应。

## 常用 API

```lua
local SpecialBarUI = require "quick.SpecialBar.SpecialBarUI"

-- 创建特殊栏（通常由 jass_ext 自动创建）
local bar = SpecialBarUI.new("多功能")

-- 添加/移除可拖拽来源
bar:AddAccept("背包")
bar:RemoveAccept("背包")

-- 显示/隐藏
bar:Show(anchorType, relativeUI, relativeAnchorType, x, y)
bar:Close()

-- 获取/设置指定位置物品
local item = bar:GetItem(pos)
bar:Destruction(pos)

-- 使用物品（发送同步命令）
bar:Use(tag)

-- 设置 UI 事件回调
bar._uiEventCallback = function(pos, quoteUI, event, data)
    -- 处理 ADD/REMOVE/BUTTON/ENTER/LEAVE/DRAG/ACCEPT/ERROR 等事件
    return true -- 返回 false 可阻止默认行为
end
```

## 事件

| 事件 | 说明 |
|------|------|
| `QuoteGridUI.Event.ADD` | 物品被拖入栏位 |
| `QuoteGridUI.Event.REMOVE` | 物品被移除 |
| `QuoteGridUI.Event.BUTTON` | 点击栏位按钮 |
| `QuoteGridUI.Event.ITEM_MOUSE` | 物品鼠标事件 |
| `QuoteGridUI.Event.ENTER` / `LEAVE` | 鼠标进入/离开 |
| `QuoteGridUI.Event.DRAG` / `ACCEPT` | 拖拽/接受拖拽 |
| `QuoteGridUI.Event.ERROR` | 错误（如无物品却点击使用） |
| `SpecialBarUI.Event.USED` | 点击使用物品时同步触发 |

## JASS 扩展

`scripts/quick/SpecialBar/jass_ext.lua` 默认创建了一个名为 `"多功能"` 的特殊栏，并注册了多种触发器：

| 触发器注册函数 | 事件 |
|---------------|------|
| `XMFWRegisterSpecialBarUIErrorEventTrig(trig)` | UI 错误事件 |
| `XMFWRegisterSpecialBarUIItemEventTrig(trig)` | 物品添加/移除事件 |
| `XMFWRegisterSpecialBarUIButtonEventTrig(trig)` | 按钮点击事件 |
| `XMFWRegisterSpecialBarUIItemMouseEventTrig(trig)` | 物品鼠标事件 |
| `XMFWRegisterSpecialBarUIDragEventTrig(trig)` | 拖拽事件 |
| `XMFWRegisterSpecialBarUITipEventTrig(trig)` | 提示事件 |
| `XMFWRegisterSpecialBarUsedEventTrig(trig)` | 使用物品事件 |

## 注意事项

- 特殊栏默认只接受来自 `"背包"` 的拖拽，如需其他来源请调用 `AddAccept`。
- `Use` 方法会发送 `specialBar` 同步命令，非本地玩家也会执行，适合实际使用物品的逻辑。
- 错误事件中 `err` 可能为 `SpecialBarError.ERROR_ITEM` 等，可在回调中提示玩家。
- 特殊栏本身不保存物品数据，物品仍保存在背包的 `GridData` 中，特殊栏只保存引用位置。
