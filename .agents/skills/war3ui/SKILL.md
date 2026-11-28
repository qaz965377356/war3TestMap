---
name: "war3ui"
description: "提供 War3 原生 UI 的创建、修改、删除与事件绑定指导。当用户需要操作原生 xmui 界面组件时调用。"
---

# war3ui - 操作 War3 原生 UI

## 触发时机

当用户需要以下操作时，调用本技能：

- 创建、修改、删除 War3 原生 UI（xmui）
- 为 War3 原生 UI 绑定鼠标

## 核心概念

### 坐标系

- War3 UI 宽度为 `0.8`，高度为 `0.6`，所有 xmui 元素坐标必须在此范围内。

### UI 层级

- **xmui**：War3 原生 UI，通过 `scripts\framework\ui` 操作。
- 根界面：`UI.GameUI._frameid`（需要先 `require "framework.ui.ui"`）。

## xmui 常用操作

### 创建与销毁

```lua
local xmapi = require "engine.xmapi"
local lapi = require "engine.lapi"
local UI = require "framework.ui.ui"

local ICON = "ReplaceableTextures\\CommandButtons\\BTNHeroPaladin.blp"

-- 创建命令按钮（带 War3 图标）
local btn = xmapi.XMCreateCommandButton(UI.GameUI._frameid, ICON, "", "")

-- 创建背景框
local frame = xmapi.DzCreateFrameByTagName("BACKDROP", "MyFrame", UI.GameUI._frameid, "", 0)

-- 销毁界面
xmapi.XMDestroyFrame(btn)
xmapi.XMDestroyFrame(frame)
```

### 设置位置与大小

```lua
-- 相对定位：左上角对齐父界面左上角，偏移 (0.1, 0.1)
xmapi.XMFrameSetPoint(frame, lapi.FramePoints.LEFT_TOP, UI.GameUI._frameid, lapi.FramePoints.LEFT_TOP, 0.1, 0.1)

-- 绝对定位：左上角放在 War3 UI 坐标 (0.1, 0.5)
xmapi.XMFrameSetAbsolutePoint(frame, lapi.FramePoints.LEFT_TOP, 0.1, 0.5)

-- 设置大小（War3 坐标单位，总宽度 0.8，总高度 0.6）
xmapi.XMFrameSetSize(frame, 0.05, 0.05)
```

### 设置纹理

```lua
-- flag 取值：0=普通状态, 1=禁用状态, 2=悬停状态（视控件类型而定）
xmapi.XMFrameSetTexture(frame, ICON, 0)
xmapi.XMFrameSetTexture(frame, ICON, 1)
xmapi.XMFrameSetTexture(frame, ICON, 2)
```

### 绑定事件

```lua
xmapi.DzFrameSetScriptByCode(frame, UI.MouseEvent.MOUSE_ENTER, function()
    print("鼠标进入")
end, false)

xmapi.DzFrameSetScriptByCode(frame, UI.MouseEvent.MOUSE_LEAVE, function()
    print("鼠标离开")
end, false)

xmapi.DzFrameSetScriptByCode(frame, UI.MouseEvent.MOUSE_CLICK, function()
    print("点击")
end, false)
```

事件常量见 `UI.MouseEvent`：

- `MOUSE_DOWN = 0`
- `MOUSE_CLICK = 1`
- `MOUSE_ENTER = 2`
- `MOUSE_LEAVE = 3`
- `MOUSE_UP = 4`
- `MOUSE_LEFT_DOWN = 101`
- `MOUSE_LEFT_UP = 102`
- `MOUSE_RIGHT_DOWN = 103`
- `MOUSE_RIGHT_UP = 104`

## Cocos UI 配合

在 xmui 上层通常还有 Cocos UI。若需要把 War3 坐标同步到 Cocos 节点，可使用 `CCWar3.War3ToCocosCoord`：

```lua
local CCWar3 = require "cocos.ccwar3"

-- War3 UI 坐标 (0.1, 0.5) 转 Cocos 像素坐标
local cx, cy = CCWar3.War3ToCocosCoord(0.1, 0.5)
```

Cocos UI 的详细用法见 `cocosui` 技能。

## 常用 War3 图标路径

```lua
"ReplaceableTextures\\CommandButtons\\BTNHeroPaladin.blp"
"ReplaceableTextures\\CommandButtons\\BTNHeroBlademaster.blp"
"ReplaceableTextures\\CommandButtons\\BTNAttack.blp"
"ReplaceableTextures\\PassiveButtons\\PASBTNRegenerate.blp"
```

## 完整示例：xmui 图标悬停提示

```lua
require "cocos.init"
local xmapi = require "engine.xmapi"
local lapi = require "engine.lapi"
local UI = require "framework.ui.ui"
local Tooltip = require "cocos.ui.tooltip"

local ICON = "ReplaceableTextures\\CommandButtons\\BTNHeroPaladin.blp"

local scene = cc.Director:getInstance():getRunningScene()
if not scene then
    print("未找到当前场景")
    return
end

-- 创建 Cocos 提示框
local tip = ccui.Layout:create()
tip:setName("__xmui_icon_tooltip__")
tip:setContentSize(cc.size(200, 100))
tip:setBackGroundColorType(ccui.LayoutBackGroundColorType.solid)
tip:setBackGroundColor(cc.c3b(0, 0, 0))
tip:setBackGroundColorOpacity(200)
tip:setVisible(false)
scene:addChild(tip, 99999)

-- 创建 xmui 图标按钮
local xmBtn = xmapi.XMCreateCommandButton(UI.GameUI._frameid, ICON, "", "")
xmapi.XMFrameSetAbsolutePoint(xmBtn, lapi.FramePoints.LEFT_TOP, 0.1, 0.5)
xmapi.XMFrameSetSize(xmBtn, 0.05, 0.05)

-- 鼠标进入：显示提示并跟随鼠标
xmapi.DzFrameSetScriptByCode(xmBtn, UI.MouseEvent.MOUSE_ENTER, function()
    tip:setVisible(true)
    Tooltip.OverMouseAuto(tip)
end, false)

-- 鼠标离开：隐藏提示并取消跟随
xmapi.DzFrameSetScriptByCode(xmBtn, UI.MouseEvent.MOUSE_LEAVE, function()
    tip:setVisible(false)
    Tooltip.OverCancel(tip)
end, false)
```

## 注意事项

- 优先使用 `scripts\framework\ui` 进行 War3 原生 UI 操作，其次 `xmapi`，最后 `lapi`。
- xmui 坐标必须在 `0 ~ 0.8`（宽）和 `0 ~ 0.6`（高）范围内。
- 事件回调中禁止修改游戏状态（如单位位置、属性），UI 事件属于异步上下文。
