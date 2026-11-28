---
name: "tipex"
description: "指导 xmFramework War3 UI.TipUIEx 鼠标提示界面的创建、自动排版、子项管理和销毁。当用户需要创建从上到下从左到右的自动尺寸提示框、添加带换行的子 UI、处理提示面板刷新与窗口缩放，或在明确授权下维护 scripts/framework/ui/tipex.lua 时调用。"
---

# tipex - TipUIEx 鼠标提示界面

本 Skill 对应 `scripts/framework/ui/tipex.lua` 中的 `UI.TipUIEx`。它主要用于制作鼠标悬停时显示的 War3 原生 UI 提示界面，基于
`UI.Frame` 根据可见子控件的尺寸、对齐方式、边距和换行标记自动计算自身大小。常规提示内容按从上到下分行、同一行从左到右排列，并在子控件变化或窗口缩放后重新布局。

`TipUIEx` 负责提示界面的内容排版、尺寸和背景，不负责鼠标坐标跟随。需要让面板跟随鼠标时，应继续配合项目现有的鼠标/提示跟随模块。

## 触发时机

- 需要创建或维护由多个 War3 UI 控件组成的鼠标悬停提示界面。
- 需要让提示内容按从上到下分行、同一行从左到右排列。
- 需要把文本、图标、按钮或其他已注册 UI 控件按左/中/右分组排列。
- 需要为提示框设置九宫格背景、面板内边距、子项边距或换行。
- 需要处理提示框子控件显示、隐藏、尺寸变化、文本变化后的自动刷新。
- 需要通过 `UIModule` 或 JASS 的 `XMUI*Tip*` 接口操作扩展提示框。
- 需要修改或排查 `scripts/framework/ui/tipex.lua` 的布局和生命周期逻辑。

不要把本 Skill 与 `tooltip` 混用：

- `tipex` 对应 `framework.ui.tipex`，负责一个 War3 原生 UI 面板内部的自动排版和自动尺寸。
- `tooltip` 对应 `quick.tooltip.tooltip`，负责让已有提示框跟随鼠标、自动避让边界或检测鼠标移出范围。
- `UI.TipUI` 是另一种基于 XMUI 模板的提示框，不应把它的 `addItem(name, template, ...)` 参数形式套用到 `TipUIEx`。

## 模块与前置条件

Lua 代码直接使用：

```lua
local UI = require "framework.ui.ui"
local TipUIEx = require "framework.ui.tipex"
```

创建 `TipUIEx` 前应确保 xmFramework 的 UI 环境已经初始化。父界面参数是
War3 `framehandle`，常用顶层父界面为 `UI.GameUI._frameid`；如果使用其他 UI
对象，应传入该对象的 `_frameid`。

`TipUIEx` 内部依赖 `framework.ui.layer`、`engine.xmapi`、`framework.window` 和
`framework.ui.uiattr`。一般 Lua 业务代码应直接引入 `framework.ui.tipex`，不要通过
`UIModule` 绕一层，也不要重复实现它的注册、窗口回调或布局逻辑。

## 创建面板

Lua 直接创建时调用 `TipUIEx.Create`：

```lua
local UI = require "framework.ui.ui"
local TipUIEx = require "framework.ui.tipex"

local tip = TipUIEx.Create(
    "123",
    UI.GameUI._frameid,
    0,
    "UI\\Widgets\\ToolTips\\Human\\human-tooltip-background.blp",
    0.012,
    0.032,
    "UI\\Widgets\\ToolTips\\Human\\human-tooltip-border.blp",
    0.004,
    0.004,
    0.004,
    0.004
)
```

参数顺序必须是：

```text
name, parent, id, texture, CornerSize, BackgroundSize, edgepath,
InsetsLeft, InsetsRight, InsetsTop, InsetsBottom
```

`id` 可以传 `nil` 或 `0`。纹理参数最终交给 `UI.Backdrop:setTexture2`，其具体资源
格式和项目资源路径应遵循地图现有约定，不要在业务代码中擅自改写路径。

### 默认鼠标提示参数

项目中常用的默认创建参数如下。`XMUICreateTipEx` 的这些参数必须完整传入，
它们是项目约定的默认值，不是可以省略的 Lua/JASS 可选参数：

```jass
XMUICreateTipEx(
    "123",
    DzGetGameUI(),
    "UI\\Widgets\\ToolTips\\Human\\human-tooltip-background.blp",
    0.012,
    0.032,
    "UI\\Widgets\\ToolTips\\Human\\human-tooltip-border.blp",
    0.004,
    0.004,
    0.004,
    0.004
)
```

参数含义依次为：提示框名称、父界面、背景纹理、圆角尺寸、背景尺寸、边框纹理、
左内边距、右内边距、上内边距、下内边距。直接 Lua 调用时需要额外传入 `id`，
通常使用 `0`；通过 `UIModule.CreateTipEx` 或 `XMUICreateTipEx` 时不传 `id`，
框架包装会使用固定的 `id = 3`。

创建后的 `tip` 是 `UI.TipUIEx` 对象，同时拥有底层 `_frameid`，可将这个句柄传给
需要 framehandle 的 XMUI 或 JASS 接口。

## 添加子控件

`addItem` 接收子控件的 frame ID，不接收 UI 对象本身：

```lua
local title = UI.Text.Create("TipTitle", tip._frameid)
title:setText("提示标题")

local detail = UI.Text.Create("TipDetail", tip._frameid)
detail:setText("提示内容")

tip:addItem(
    title._frameid,
    UI.AnchorType.LEFT_TOP,
    true,
    0.004,
    0.002,
    0.004,
    0.002
)

tip:addItem(
    detail._frameid,
    UI.AnchorType.LEFT_TOP,
    false,
    0.004,
    0.002,
    0.004,
    0.002
)
```

鼠标提示最常见的排版方式是每个内容项独占一行：按从上到下的顺序调用 `addItem`，
并让每项 `br = true`。需要把图标、标签和数值放在同一行时，前面的项目使用
`br = false`，最后一个项目使用 `br = true`：

```lua
-- 第一行：图标 -> 标签 -> 数值
tip:addItem(icon._frameid, UI.AnchorType.LEFT_TOP, false, 0.002, 0.002, 0.002, 0.002)
tip:addItem(label._frameid, UI.AnchorType.LEFT_TOP, false, 0.002, 0.002, 0.002, 0.002)
tip:addItem(value._frameid, UI.AnchorType.LEFT_TOP, true, 0.002, 0.002, 0.002, 0.002)

-- 第二行：在上一行之后继续向下排列
tip:addItem(description._frameid, UI.AnchorType.LEFT_TOP, true, 0.002, 0.002, 0.002, 0.002)
```

签名和参数顺序：

```lua
tip:addItem(frameid, align, br, left, top, right, bottom)
```

- `frameid`：已经由框架注册的子 UI frame ID。内部通过 `UI.Class(frameid)` 查找对象；找不到时不会添加。
- `align`：一个 `UI.AnchorType` 值。非法或 `nil` 值会回退为 `UI.AnchorType.LEFT`。
- `br`：是否在该子项之后换行。`nil` 等同于 `false`。
- `left`、`top`、`right`、`bottom`：子项四侧边距，`nil` 按 `0` 处理。

如果同一个 UI 已经添加到面板，重复调用不会插入副本，而是更新它的对齐、换行和
边距。子控件不在当前面板下时，`addItem` 会自动把它的 parent 改为当前面板。

## 对齐与换行

排版顺序由两件事决定：

1. `_items` 中的添加顺序决定行顺序，完成一行后继续向下排下一行。
2. 同一行内，左组、中组和右组分别排列；同一组中的项目按添加顺序从左到右放置。

因此，默认的鼠标提示内容通常使用 `UI.AnchorType.LEFT_TOP`，并用 `br` 控制换行：

- 每个项目 `br = true`：形成从上到下的单列提示。
- 同一行的前几个项目 `br = false`，最后一个项目 `br = true`：形成从左到右的横向内容行。
- 最后一个项目即使 `br = false`，模块也会在遍历结束后自动提交最后一行。

`align` 的九种值按三列分组：

| 对齐值 | 水平分组 | 垂直位置 |
| --- | --- | --- |
| `UI.AnchorType.LEFT_TOP` | 左 | 顶部 |
| `UI.AnchorType.TOP` | 中 | 顶部 |
| `UI.AnchorType.RIGHT_TOP` | 右 | 顶部 |
| `UI.AnchorType.LEFT` | 左 | 垂直居中 |
| `UI.AnchorType.CENTER` | 中 | 垂直居中 |
| `UI.AnchorType.RIGHT` | 右 | 垂直居中 |
| `UI.AnchorType.LEFT_BOTTOM` | 左 | 底部 |
| `UI.AnchorType.BOTTOM` | 中 | 底部 |
| `UI.AnchorType.RIGHT_BOTTOM` | 右 | 底部 |

布局按 `addItem` 的插入顺序逐项处理：`br = true` 会在当前子项后结束当前行，
后续可见子项从下一行开始。左组从左侧开始，中组以该行中心为基准，右组从右侧
开始；如果只需要普通的从上到下、从左到右提示，统一使用 `LEFT_TOP` 即可。

可见性会影响布局：只有 `ui:isVisible()` 为真的子项参与宽高计算。隐藏子项不会
占用空间，重新显示后会触发刷新。

## 自动尺寸与刷新

面板大小不能由业务代码直接指定。每次布局刷新时，模块会：

1. 对 `Text` 子控件调用 `refreshAutoSize()`。
2. 计算每行三组子项的总宽度和行高。
3. 取所有行中的最大宽度，并把行高相加。
4. 加上面板 `setPadding` 设置的四侧内边距。
5. 调用基类 `UI.Frame.setSize` 设置最终面板尺寸，并重新定位子项。

以下变化会安排一次延迟到更新帧的刷新，以合并同一帧内的连续变化：

- `addItem` 添加子项或更新已有子项配置。
- 子项 `Show`、`Hide` 或 `SetSize` 事件。
- `Text:setText` 引起的文本尺寸变化。
- `setPadding` 修改面板内边距。
- 窗口尺寸变化。

`TipUIEx:setSize(width, height)` 在当前实现中是空方法。它保留在 API 中是为了兼容
基类接口，但不能用来改变提示面板的最终大小；应通过子控件尺寸、边距、换行和
`setPadding` 影响自动布局结果。

## 背景与内边距

修改九宫格背景使用源码中已有的拼写 `setBackgroup`：

```lua
tip:setBackgroup(
    "path\\to\\new_background.blp",
    0.01,
    0.04,
    "path\\to\\new_edge.blp",
    0.004,
    0.004,
    0.004,
    0.004
)
```

不要将它改写成 `setBackground`；后者不是该模块的公共方法。设置面板内边距：

```lua
tip:setPadding(0.008, 0.006, 0.008, 0.006)
```

`setPadding` 参数顺序为 `left, top, right, bottom`，调用后会触发自动布局。

## 批量更新

需要连续添加或调整多个子项时，可以暂时停止自动刷新，完成后恢复：

```lua
tip:StopUpdate(true)

tip:setPadding(0.008, 0.006, 0.008, 0.006)
tip:addItem(title._frameid, UI.AnchorType.LEFT_TOP, true, 0.004, 0.002, 0.004, 0.002)
tip:addItem(detail._frameid, UI.AnchorType.LEFT_TOP, false, 0.004, 0.002, 0.004, 0.002)

tip:StopUpdate(false)
```

`StopUpdate(true)` 会阻止布局刷新，应该放在批量添加或修改子界面之前；
`StopUpdate(false)` 应该放在所有 `TipExAdd`/`addItem` 操作完成之后，恢复刷新并安排
一次统一更新。批量操作期间文本变化也不会主动触发 TipUIEx 的刷新，恢复更新后再
统一计算。对 `UIModule`/JASS 调用来说，`TipStopUpdate` 应成对包住 `TipExAdd`：

```lua
UIModule.TipStopUpdate(tipFrame, true)
UIModule.TipExAdd(tipFrame, childFrame, UI.AnchorType.LEFT_TOP, true,
    0.004, 0.002, 0.004, 0.002)
UIModule.TipStopUpdate(tipFrame, false)
```

## UIModule 与 JASS 适配层

`UIModule` 不是 `TipUIEx` 的另一套实现，也不是直接使用 `tipex.lua` 的必要条件。
它内部仍然调用 `UI.TipUIEx.Create`、`ui:addItem` 和 `ui:StopUpdate`，只是通过
frame ID 查找已经创建的 UI 对象，提供统一的框架/JASS 包装入口。

直接 Lua 使用 `tipex.lua` 时，应优先使用对象方法：

```lua
local TipUIEx = require "framework.ui.tipex"
local tip = TipUIEx.Create("123", UI.GameUI._frameid, 0,
    "UI\\Widgets\\ToolTips\\Human\\human-tooltip-background.blp",
    0.012, 0.032,
    "UI\\Widgets\\ToolTips\\Human\\human-tooltip-border.blp",
    0.004, 0.004, 0.004, 0.004)

tip:StopUpdate(true)
tip:addItem(childFrame, UI.AnchorType.LEFT_TOP, true,
    0.004, 0.002, 0.004, 0.002)
tip:StopUpdate(false)
```

只有在需要从 JASS 触发器调用，或项目代码已经统一使用 `framework.ui.uiModule`
包装接口时，才使用以下 `UIModule` 方法：

```lua
local UIModule = require "framework.ui.uiModule"

local tip = UIModule.CreateTipEx(
    "123",
    UI.GameUI._frameid,
    "UI\\Widgets\\ToolTips\\Human\\human-tooltip-background.blp",
    0.012,
    0.032,
    "UI\\Widgets\\ToolTips\\Human\\human-tooltip-border.blp",
    0.004,
    0.004,
    0.004,
    0.004
)

-- 添加子界面前先禁止自动刷新
UIModule.TipStopUpdate(tip._frameid, true)
UIModule.TipSetPadding(tip._frameid, 0.008, 0.006, 0.008, 0.006)
UIModule.TipExAdd(tip._frameid, title._frameid, UI.AnchorType.LEFT_TOP, true,
    0.004, 0.002, 0.004, 0.002)

-- 所有子界面添加完成后恢复，并统一刷新一次
UIModule.TipStopUpdate(tip._frameid, false)
```

上例中的 `CreateTipEx` 不带直接 Lua API 的 `id` 参数，包装内部固定使用 `id = 3`。
`TipExAdd` 的第二个参数同样是子控件 frame ID。对于 `UIModule` 调用，必须先用
`TipStopUpdate(frameid, true)` 禁止刷新，完成所有 `TipExAdd` 后再用
`TipStopUpdate(frameid, false)` 恢复刷新；直接 Lua 调用则对应使用
`tip:StopUpdate(true/false)`。

加载项目的 `framework.jass_ext`（其内部加载 `framework.ui.jass_ui_ext`），或直接
加载 `framework.ui.jass_ui_ext` 后，JASS 可使用对应扩展函数：

- `XMUICreateTipEx`
- `XMUIGetLastTip`
- `XMUITipStopUpdate`
- `XMUITipSetPadding`
- `XMUITipExAdd`

其中 `XMUICreateTipEx` 创建并返回提示框句柄，`XMUITipExAdd` 接收提示框句柄、
子控件句柄、对齐、换行和四侧边距。需要模板 UI 的 `XMUITipAdd` 属于 `UI.TipUI`
路径，不要用于 `TipUIEx`。

## 生命周期与排查

- `TipUIEx.OnRemoveChild` 会在普通子项从面板移除后同步删除布局记录并刷新。生命周期方法的参数在源码中拼写为 `childern`，维护源码时保持兼容即可。
- `TipUIEx.OnDestroy` 会注销窗口尺寸回调、清理 `_items`，再调用 `UI.Frame.OnDestroy`。通常由框架销毁流程调用，不建议业务代码手动调用。
- 如果子控件没有参与布局，先检查传入的是它的 frame ID、该 frame ID 是否已被 `UI.Class` 注册，以及子控件是否可见。
- 如果文本尺寸不更新，确认它是框架的 `UI.Text`，并让 TipUIEx 管理其 `setText` 变化；不要用未注册的原生 frame 代替 `UI.Text` 对象。
- 如果大小不是预期，检查子项四侧边距、`br` 是否提前换行、隐藏状态和面板四侧 padding。
- 需要维护模块实现时，保留 `_refresh`、延迟 `UI.AddUpdate` 和窗口 resize 回调的防重复更新逻辑，避免在子控件事件中递归刷新。
