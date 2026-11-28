---
name: "cocosui"
description: "提供 War3 中 Cocos2d-x UI 的创建、修改、删除与事件绑定指导。当用户需要操作 Cocos UI 组件时调用。"
---

# cocosui - 操作 Cocos UI

## 触发时机

当用户需要以下操作时，调用本技能：

- 创建、修改、删除 Cocos UI 元素
- 为 Cocos UI 绑定触摸/鼠标事件
- 加载图片/纹理到 Cocos UI 上
- 在 Cocos 中实现提示框、列表、按钮等界面
- 进行 War3 UI 坐标与 Cocos 坐标转换

## 核心概念

### 坐标系

- Cocos 使用像素坐标，原点 `(0, 0)` 通常位于左下角或左上角，取决于项目配置。
- War3 UI 宽度为 `0.8`，高度为 `0.6`，可通过 `CCWar3.War3ToCocosCoord(x, y)` 转换为 Cocos 像素坐标。
- 常见设计分辨率可通过 `cc.Director:getInstance():getOpenGLView():getDesignResolutionSize()` 获取。


### 层级关系

- 所有 UI 节点都需要添加到当前运行的场景或某个父节点上。
- 获取当前场景：`cc.Director:getInstance():getRunningScene()`
- 添加子节点：`parent:addChild(child, zOrder)`

## 常用控件

### 容器布局（Layout）

```lua
require "cocos.init"

local layout = ccui.Layout:create()
layout:setContentSize(cc.size(300, 200))
layout:setPosition(100, 100)
layout:setBackGroundColorType(ccui.LayoutBackGroundColorType.solid)
layout:setBackGroundColor(cc.c3b(34, 18, 10))
layout:setBackGroundColorOpacity(230)
layout:setTouchEnabled(true)
scene:addChild(layout)
```

### 文本（Text）

```lua
local label = ccui.Text:create()
label:setFontName("map\\map\\fonts1.ttf")
label:setFontSize(18)
label:setString("示例文本")
label:setTextColor(cc.c4b(255, 255, 255, 255))
label:enableOutline(cc.c4b(0, 0, 0, 220), 1)
label:setPosition(150, 100)
layout:addChild(label)
```

### 按钮（Button）

```lua
local button = ccui.Button:create()
button:loadTextures(normalImage, pressedImage, disabledImage, ccui.TextureResType.localType)
button:setTitleText("点击我")
button:setTitleFontSize(16)
button:setPosition(150, 50)
layout:addChild(button)

button:addTouchEventListener(function(sender, eventType)
    if eventType == ccui.TouchEventType.ended then
        print("按钮点击")
    end
end)
```

### 图片（ImageView）

```lua
local image = ccui.ImageView:create()
image:loadTexture("ReplaceableTextures\\CommandButtons\\BTNHeroPaladin.blp", ccui.TextureResType.localType)
image:setContentSize(cc.size(64, 64))
image:setPosition(50, 50)
layout:addChild(image)
```

### 列表（ListView）

```lua
local listView = ccui.ListView:create()
listView:setContentSize(cc.size(300, 400))
listView:setPosition(100, 100)
listView:setDirection(ccui.ScrollViewDir.vertical)
listView:setBounceEnabled(true)
scene:addChild(listView)

local item = ccui.Layout:create()
item:setContentSize(cc.size(300, 40))
listView:pushBackCustomItem(item)
```

## 事件绑定

### 触摸事件

```lua
widget:setTouchEnabled(true)
widget:addTouchEventListener(function(sender, eventType, btn)
    if eventType == ccui.TouchEventType.began then
        print("按下")
    elseif eventType == ccui.TouchEventType.moved then
        print("移动")
    elseif eventType == ccui.TouchEventType.ended then
        print("松开/点击")
    elseif eventType == ccui.TouchEventType.canceled then
        print("取消")
    elseif eventType == ccui.TouchEventType.enter then
        print("鼠标进入")
    elseif eventType == ccui.TouchEventType.leave then
        print("鼠标离开")
    end
end)
```

### 使用 CCNodeEvent 工具

```lua
local CCNodeEvent = require "cocos.jass.ui.ccNodeEvent"

CCNodeEvent.RegisterScript(widget, CCNodeEvent.EventType.Enter, function()
    print("进入")
end)
CCNodeEvent.RegisterScript(widget, CCNodeEvent.EventType.Leave, function()
    print("离开")
end)
CCNodeEvent.RegisterScript(widget, CCNodeEvent.EventType.Click, function()
    print("点击")
end)
```

事件类型：

- `CCNodeEvent.EventType.Click = 1`
- `CCNodeEvent.EventType.Enter = 2`
- `CCNodeEvent.EventType.Leave = 3`
- `CCNodeEvent.EventType.ButtonDown = 4`
- `CCNodeEvent.EventType.ButtonUp = 5`
- `CCNodeEvent.EventType.Wheel = 6`
- `CCNodeEvent.EventType.Value = 7`
- `CCNodeEvent.EventType.Show = 8`
- `CCNodeEvent.EventType.HIde = 9`

显示/隐藏事件没有引擎原生通知，由 `ccNodeEvent` 挂钩节点 `setVisible` 在 Lua 侧合成：只有直接对该节点调用 `setVisible` 时触发；父节点隐藏导致的级联不可见不触发。

## 常用常量

### 触摸事件类型 `ccui.TouchEventType`

- `began = 0`
- `moved = 1`
- `ended = 2`
- `canceled = 3`
- `down = 4`
- `up = 5`
- `enter = 6`
- `leave = 7`
- `scroll = 8`

### 纹理资源类型 `ccui.TextureResType`

- `localType = 0`（本地文件/War3 路径）
- `plistType = 1`（精灵表）

### 布局背景颜色类型 `ccui.LayoutBackGroundColorType`

- `none = 0`
- `solid = 1`
- `gradient = 2`

### 滚动方向 `ccui.ScrollViewDir`

- `none = 0`
- `vertical = 1`
- `horizontal = 2`
- `both = 3`

## 坐标转换

```lua
local CCWar3 = require "cocos.ccwar3"

-- War3 UI 坐标转 Cocos 像素坐标
local cx, cy = CCWar3.War3ToCocosCoord(0.1, 0.5)
```

## 加载 War3 图标

Cocos UI 可以直接使用 War3 图标路径：

```lua
local iconPath = "ReplaceableTextures\\CommandButtons\\BTNHeroPaladin.blp"
local image = ccui.ImageView:create(iconPath, ccui.TextureResType.localType)
image:setContentSize(cc.size(64, 64))
image:setPosition(100, 100)
scene:addChild(image)
```

常用图标路径：

```lua
"ReplaceableTextures\\CommandButtons\\BTNHeroPaladin.blp"
"ReplaceableTextures\\CommandButtons\\BTNHeroBlademaster.blp"
"ReplaceableTextures\\CommandButtons\\BTNAttack.blp"
"ReplaceableTextures\\PassiveButtons\\PASBTNRegenerate.blp"
```

## 完整示例：图标悬停提示

```lua
require "cocos.init"
local Tooltip = require "cocos.ui.tooltip"
local CCNodeEvent = require "cocos.jass.ui.ccNodeEvent"

local scene = cc.Director:getInstance():getRunningScene()
if not scene then
    print("未找到场景")
    return
end

-- 提示框
local tip = ccui.Layout:create()
tip:setContentSize(cc.size(200, 100))
tip:setBackGroundColorType(ccui.LayoutBackGroundColorType.solid)
tip:setBackGroundColor(cc.c3b(0, 0, 0))
tip:setBackGroundColorOpacity(200)
tip:setVisible(false)
scene:addChild(tip, 99999)

-- 图标
local icon = ccui.ImageView:create("ReplaceableTextures\\CommandButtons\\BTNHeroPaladin.blp", ccui.TextureResType.localType)
icon:setContentSize(cc.size(64, 64))
icon:setPosition(200, 200)
icon:setTouchEnabled(true)
scene:addChild(icon)

-- 悬停事件
CCNodeEvent.RegisterScript(icon, CCNodeEvent.EventType.Enter, function()
    tip:setVisible(true)
    Tooltip.OverMouseAuto(tip)
end)
CCNodeEvent.RegisterScript(icon, CCNodeEvent.EventType.Leave, function()
    tip:setVisible(false)
    Tooltip.OverCancel(tip)
end)
```

## 注意事项

- 需要先调用`cocos.init`初始化 Cocos 环境。
- 优先使用 `thirdparty\cocos` 进行 Cocos UI 操作，其次 `scripts\cocos\jass\ui`。
- Cocos UI 事件属于异步上下文，禁止在回调中修改游戏状态（如单位位置、属性）。
- 需要接收事件的控件必须调用 `setTouchEnabled(true)`。
- 鼠标进入/离开事件需要启用鼠标移动检测，推荐使用 `CCNodeEvent.RegisterScript`。
- 优先使用 `ccui.TextureResType.localType` 加载 War3 图标路径。
