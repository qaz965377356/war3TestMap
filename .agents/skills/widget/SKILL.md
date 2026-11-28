---
name: "widget"
description: "提供物体属性基类 WidgetAttributes 的使用指导。当用户需要为单位、玩家或其他游戏对象添加动态属性、监听属性事件、或实现属性驱动逻辑时调用。"
---

# widget - 物体属性基类

本 Skill 基于 `scripts/quick/widget/widget_attributes.lua`，提供 `WidgetAttributes` 基类。它本身不直接实例化，而是作为单位、玩家等更具体对象的属性管理基础，与 `quick.attribute` 属性系统配合使用。

## 触发时机

- 需要为游戏对象（单位/玩家等）维护一组可动态变化的属性时。
- 需要在属性设置前后插入事件回调（如 Buff、装备、技能影响）时。
- 需要监听攻击、伤害、伤害、击杀、升级等属性事件时。
- 需要给属性添加计时器，实现临时属性效果时。
- 需要清理对象并释放其所有属性占用时。

## 核心概念

- **Widget**：泛指游戏世界中的对象，如单位、玩家、物品等。
- **属性定义 (AttributeDefine)**：通过 `quick.attribute.attributes` 注册的全局属性模板。
- **属性数据 (AttributeData)**：某个 Widget 上具体属性的运行时实例。
- **属性事件**：在设置、累加、攻击、伤害、伤害计算、击杀、升级等时机触发的回调。
- **事件启用开关**：`_enableAttributeEvent` 控制是否触发 SET 事件链，可用于避免递归或批量初始化。

## 常用 API

```lua
local WidgetAttributes = require "quick.widget.widget_attributes"

-- 构造函数，通常在子类中调用
local widget = WidgetAttributes.new()

-- 启用/禁用属性事件
widget:EnableAttributeEvent(false)
widget:EnableAttributeEvent(true)

-- 设置属性值（会触发 SET 事件链）
widget:SetAttributeValue("attack", 100)
widget:SetAttributeValue(1, 100) -- 也可以用属性ID

-- 增加属性值
widget:AddAttributeValue("attack", 10)

-- 获取属性值
local value = widget:GetAttributeValue("attack")

-- 获取属性数据对象
local attrData = widget:GetAttribute("attack")

-- 为属性设置计时器
widget:SetAttributeTimer("attack", "buff1", 5.0, false, function(widgetAttributes)
    -- 5 秒后触发
end)

-- 清除属性计时器
widget:ClearAttributeTimer("attack", "buff1")
```

## 事件 API

| 方法 | 说明 |
|------|------|
| `SetAttackEvent(name, key, fn)` | 设置攻击事件 |
| `ClearAttackEvent(name, key)` | 清除攻击事件 |
| `SetAttackedEvent(name, key, fn)` | 设置伤害事件 |
| `ClearAttackedEvent(name, key)` | 清除伤害事件 |
| `SetDamagePerEvent(name, key, fn)` | 设置伤害计算事件 |
| `ClearDamagePerEvent(name, key)` | 清除伤害计算事件 |
| `SetDamageEvent(name, key, fn)` | 设置伤害事件 |
| `ClearDamageEvent(name, key)` | 清除伤害事件 |
| `SetKillEvent(name, key, fn)` | 设置击杀事件 |
| `ClearKillEvent(name, key)` | 清除击杀事件 |
| `SetLevelEvent(name, key, fn)` | 设置升级事件 |
| `ClearLevelEvent(name, key)` | 清除升级事件 |

## 需要子类实现的方法

| 方法 | 说明 |
|------|------|
| `GetOwning()` | 获取归属玩家 |
| `GetPlayer()` | 获取玩家 |
| `GetUnit()` | 获取单位句柄 |

## 注意事项

- `WidgetAttributes` 是抽象基类，必须被继承并实现 `GetOwning` / `GetPlayer` / `GetUnit`。
- 设置属性值时，如果该属性注册了 SET 事件且回调返回 `true`，会阻止默认赋值。
- 批量初始化属性时建议先 `EnableAttributeEvent(false)`，完成后再开启，避免事件风暴。
- `Destroy` 会触发所有属性的 CLEAR 事件并释放数据，对象生命周期结束时应调用。
- 属性值支持 `BigNum`，大数运算请使用 `framework.bignum`。
