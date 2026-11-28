---
name: "tooltip"
description: "提供跟随鼠标的提示框 UI 管理的使用指导。当用户需要让界面元素跟随鼠标移动、实现悬浮提示、或根据鼠标范围自动隐藏提示框时调用。"
---

# tooltip - 提示框系统

本 Skill 基于 `scripts/quick/tooltip/tooltip.lua`，提供提示框跟随鼠标的三种模式：固定偏移跟随、自动边界避让、以及范围检测自动隐藏/销毁。

## 触发时机

- 需要让自定义提示框以固定偏移跟随鼠标移动时。
- 需要提示框自动调整位置，避免超出 0.8×0.6 的 UI 边界时。
- 需要实现鼠标移出一定范围后自动隐藏或销毁提示框时。
- 需要在提示框关闭前取消所有跟随模式时。

## 核心概念

- **固定位置跟随**：提示框以固定 X/Y 偏移跟随鼠标，使用 `Mouse.AddMouseMoveEvent` 每帧更新位置。
- **自动位置跟随**：根据提示框宽高和鼠标位置，自动选择不超出屏幕的锚点方向。
- **范围检测跟随**：记录鼠标初始位置，当鼠标移动超过 `range` 后自动关闭提示框。
- **UI 边界**：War3 界面宽 0.8、高 0.6，自动位置模式会确保提示框完全落在该范围内。

## 常用 API

```lua
local Tooltip = require "quick.tooltip.tooltip"

-- 固定偏移跟随鼠标
Tooltip.OverMouse(frame, lapi.FramePoints.LEFT_BOTTOM, 0.01, 0.01)

-- 自动位置跟随鼠标（根据屏幕边界自动调整）
Tooltip.OverMouseAuto(frame, lapi.FramePoints.RIGHT_BOTTOM)

-- 范围检测：鼠标移出 0.05 范围后销毁提示框
Tooltip.OverMouseRange(frame, 0.05, true)

-- 取消所有跟随模式
Tooltip.OverCancel(frame)
```

## 锚点类型

自动位置模式支持的锚点类型决定提示框相对鼠标的基准方向：

- `lapi.FramePoints.LEFT_TOP`
- `lapi.FramePoints.RIGHT_TOP`
- `lapi.FramePoints.RIGHT_BOTTOM`
- `lapi.FramePoints.LEFT_BOTTOM`（默认）

## 注意事项

- 调用 `OverMouse` / `OverMouseAuto` / `OverMouseRange` 前，提示框应已创建且可见。
- 模块内部会自动清空提示框的所有锚点 (`XMFrameClearAllPoints`)，再按绝对坐标定位。
- 当没有任何提示框使用某种跟随模式时，模块会自动移除对应的鼠标移动事件，减少开销。
- `OverMouseRange` 的 `isDestroy` 参数为 `true` 时直接销毁 frame，为 `false` 时仅隐藏。
- 提示框关闭或不再需要跟随时，务必调用 `OverCancel` 清理内部状态，避免内存泄漏。
