---
name: "window"
description: "提供窗口大小变化事件的使用指导。当用户需要监听 War3 客户端窗口尺寸变化、或获取窗口缩放比例时调用。"
---

# window - 窗口事件

本 Skill 基于 `scripts/framework/window.lua`，监听 War3 客户端窗口尺寸变化，并对外提供窗口缩放比例和尺寸回调。

## 触发时机

- 用户需要在窗口大小变化时重新布局 UI。
- 用户需要获取当前窗口相对于 `800x600` 基准的缩放比例。
- 用户需要监听分辨率变化事件。

## 核心概念

- **窗口缩放比例**：以 `800x600` 为基准，计算当前窗口宽高缩放比例。
  - `width_scale = 当前宽度 / 800`
  - `height_scale = 当前高度 / 600`
- **延迟回调**：窗口尺寸变化后延迟 `0.1` 秒触发回调，避免频繁调整时产生抖动。

## 获取窗口缩放比例

```lua
local Window = require "framework.window"

local wScale = Window.GetWidthScale()   -- 宽度缩放
local hScale = Window.GetHeightScale()  -- 高度缩放
```

## 监听窗口尺寸变化

```lua
local Window = require "framework.window"

Window.AddResizeCallback("my_ui_layout", function(width, height)
    print("窗口尺寸变化:", width, height)
    -- 重新调整 UI 位置/大小
end)
```

## 移除窗口尺寸变化监听

```lua
Window.RemoveResizeCallback("my_ui_layout")
```

## 查找回调

```lua
local cb = Window.FindResizeCallback("my_ui_layout")
```

## 注意事项

1. 缩放比例以 `800x600` 为基准，不是实际物理分辨率，常用于将固定 UI 坐标适配到不同分辨率。
2. 窗口变化回调会延迟 `0.1` 秒触发，避免连续变化时频繁刷新。
3. 回调参数 `width`、`height` 是当前窗口的像素尺寸。
4. 不需要手动初始化，模块加载时会自动注册窗口尺寸变化事件。
5. 如果需要与 `UI.PixelW` / `UI.PixelH` 配合做像素级 UI 布局，可结合此模块的缩放比例使用。
