---
name: "ui"
description: "提供 War3 自定义 UI 组件库的使用指导，包括艺术数字、Buff 图标、数字盘、渐变文字等。当用户需要创建非原生 UI 组件、自定义血条/伤害数字/Buff 栏时调用。"
---

# ui - 自定义 UI 组件库

本 Skill 基于 `scripts/quick/ui/`，提供若干高层 UI 组件。这些组件建立在 `framework.ui` 基础框架之上，用于实现艺术数字、Buff 工具栏、数字盘、渐变文字等常见游戏 UI 效果。

## 触发时机

- 需要显示自定义艺术数字（伤害、治疗、金币等）时。
- 需要为单位挂载 Buff 图标栏并自动刷新时。
- 需要创建旋转数字盘或渐变文字效果时。
- 需要从 JASS 触发器控制这些 UI 组件时。
- 需要扩展或自定义预选择血条、物品提示 UI 时（参见 `preselect_ui` skill）。

## 核心概念

- **艺术数字 (ArtNumber)**：用图片拼出的数字，支持暴击、浮动、缩放等动画，常用于伤害数字。
- **Buff 工具栏 (BufftoolUI)**：自动收集单位身上的 Buff 并以图标形式排列显示。
- **数字盘 (DigitDisc)**：环形或弧形排列的数字/图标组件。
- **渐变文字 (GradientCharacter)**：逐字符渐变色的文字显示效果。
- **JASS UI 扩展**：`jass_ui_ext.lua` 将上述组件能力暴露给 JASS 触发器。

## 子模块说明

| 文件 | 用途 |
|------|------|
| `artnumber.lua` | 艺术数字创建与管理 |
| `bufftool_ui.lua` | 单位 Buff 图标工具栏 |
| `digitdisc.lua` | 数字盘组件 |
| `gradientCharacter.lua` | 渐变文字组件 |
| `preselect_ui.lua` | 预选择单位/物品的血条 UI（已独立为 `preselect_ui` skill） |
| `jass_ui_ext.lua` | JASS 扩展入口 |

## 常用 API

### Buff 工具栏

```lua
local BufftoolUI = require "quick.ui.bufftool_ui"
local UIModule = require "framework.ui.uiModule"

-- 创建 Buff 工具栏
local ui = BufftoolUI.Create(name, parent, id, iconWidth, iconHeight, maxCount, spacing, iconBackground)

-- 设置关联单位
ui:BindUnit(unit)

-- 显示/隐藏（BufftoolUI 没有 SetVisible 方法，需通过 UIModule 操作 frame）
UIModule.SetVisible(ui:GetFrameID(), true)
```

### 艺术数字

```lua
local ArtNumber = require "quick.ui.artnumber"

-- 创建艺术数字显示：name 名称，parent 父 UI，id frame id，decimal 小数位，char_width/char_height 单字宽高
local num = ArtNumber.Create(name, parent, id, 0, 24, 32)
num:Set(12345)
```

## JASS 扩展

`scripts/quick/ui/jass_ui_ext.lua` 主要将 `preselect_ui`、`bufftool_ui`、`artnumber`、`digitdisc`、`gradientCharacter` 的能力暴露给 JASS。常用函数包括：

| 函数 | 说明 |
|------|------|
| `XMFWAttachPreselectUI(unit, trig)` | 为单位附加预选择 UI |
| `XMFWDetachPreselectUI(unit)` | 分离单位预选择 UI |
| `XMFWSetItemPreselectUI(trig)` | 设置物品预选择 UI |
| `XMFWGetHPUI()` | 获取当前血条 UI 句柄 |

> 更完整的 JASS 扩展函数请直接查看 `jass_ui_ext.lua` 源码。

## 注意事项

- UI 坐标必须在 War3 界面范围 0–0.8（宽）和 0–0.6（高）内。
- 创建 UI 组件通常需要父 frame，建议使用 `framework.ui` 提供的基础容器。
- 艺术数字和 Buff 栏内部可能使用异步定时器刷新，避免在异步回调中修改游戏状态。
- 预选择 UI 相关逻辑已有独立 skill，复杂血条需求请优先参考 `preselect_ui`。
- 自定义 UI 组件应注意内存释放，不再使用时主动销毁 frame 并清理事件绑定。
