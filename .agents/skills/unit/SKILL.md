---
name: "unit"
description: "提供 War3 单位封装 QUnit 与 UnitManage 的使用指导。当用户需要获取/创建单位、操作单位位置/动画/技能/属性、或处理单位生命周期时调用。"
---

# unit - 单位系统

本 Skill 基于 `scripts/quick/unit/`，提供对 War3 单位的封装管理。框架会自动追踪所有单位的创建与销毁，通过 `UnitManage.Get(unit)` 可获取对应的 `QUnit` 对象。

## 触发时机

- 用户需要获取游戏中的单位对象并操作其属性/位置/动画时。
- 用户需要为单位添加/移除技能（包括物品技能）时。
- 用户需要处理单位生命周期（创建、销毁）时。
- 用户需要创建单位残影/影子效果时。
- 用户需要从 JASS 调用 Lua 单位属性/技能相关函数时。

## 核心概念

- **QUnit**：单位封装类，继承自 `WidgetAttributes`，提供单位相关的操作方法。
- **UnitManage**：单位管理模块，维护 `unit -> QUnit` 的映射表。
- **自动追踪**：`UnitEventCallback` 的创建/销毁回调会自动维护 `_units` 表，搜索全图单位时也会为已有单位创建 `QUnit`。
- **属性操作**：`QUnit:SetAttributeValue`、`QUnit:GetAttributeValue`、`QUnit:AddAttributeValue` 继承自 `WidgetAttributes`，具体用法参考 `AttributeSystem` Skill。

## 常用 API

### 获取单位对象

```lua
local UnitManage = require "quick.unit.unit_manage"

-- 通过单位句柄获取 QUnit 对象
local qunit = UnitManage.Get(unit)
if qunit then
    -- 操作单位
end
```

### 位置与朝向

```lua
-- 设置单位位置
qunit:SetUnitPosition(x, y)

-- 获取位置
local pos = qunit:GetPosition()  -- {x, y, z}
local x = qunit:GetX()
local y = qunit:GetY()
local z = qunit:GetZ()

-- 获取朝向角度
local facing = qunit:GetFacing()

-- 获取缩放
local scale = qunit:GetScale()

-- 获取飞行高度
local height = qunit:GetFlyHeight()
```

### 动画

```lua
-- 获取当前动画ID
local aniId = qunit:GetAnimateIndex()

-- 获取当前动画名称
local aniName = qunit:GetAnimate()

-- 获取动画进度(0-1)
local progress = qunit:GetAnimateProgress()
```

### 英雄属性

```lua
-- 设置/获取主属性
qunit:SetHeroPrimaryAttribute(xmapi.HERO_PRIMARY_ATTRIBUTE.STRENGTH)
local primary = qunit:GetHeroPrimaryAttribute()
```

### 技能操作

```lua
-- 添加/移除技能
qunit:UnitAddAbility("AHhb")
qunit:UnitRemoveAbility("AHhb")

-- 添加/移除物品技能
qunit:UnitAddItemAbility("AInv")
qunit:UnitRemoveItemAbility("AInv")

-- 根据物品ID添加/移除其关联的所有技能
qunit:AddItemAbility(itemid)
qunit:RemoveItemAbility(itemid)

-- 设置技能在命令栏中的位置(col, row)
qunit:SetAbilityPos(abilityid, x, y)
```

### 归属玩家

```lua
-- 获取归属玩家句柄
local player = qunit:GetOwningPlayer()

-- 获取归属 QPlayer 对象
local qplayer = qunit:GetOwning()
```

### 残影效果

```lua
-- 创建单位残影
qunit:CreateShadow(
    model,      -- 模型路径，nil或空字符串则使用单位自身模型
    scale,      -- 缩放比例
    fixheight,  -- 高度修正
    r1, g1, b1, a1,  -- 开始颜色 RGBA(0-255)
    out,        -- 残影残留时间(秒)
    interval,   -- 生成间隔(秒)
    duration    -- 总持续时间(秒)
)
```

## JASS 扩展

`scripts/quick/unit/jass_ext.lua` 暴露了以下 JASS 可调用函数：

| JASS 函数 | 说明 |
|-----------|------|
| `XMFWUnitSetAttribute` | 设置单位属性 |
| `XMFWUnitGetAttribute` | 获取单位属性（返回 number） |
| `XMFWUnitGetAttributeBN` | 获取单位属性（返回大数） |
| `XMFWUnitAddAttribute` | 增加单位属性 |
| `XMFWUnitModifyAttribute` | 修改单位属性（1=增加，2=减少，其他=设置） |
| `XMFWUnitSetAbilityPos` | 设置技能位置 |
| `XMFWUnitAddItemAbility` | 添加物品技能 |
| `XMFWUnitRemoveItemAbility` | 移除物品技能 |
| `XMUnitDamagePointEx` | 范围伤害（支持延迟） |
| `XMFWKillUnit` | 杀死单位 |
| `XMFWUnitCreateShadow` | 创建单位残影 |

## 注意事项

1. `UnitManage.Get(unit)` 返回 `nil` 表示该单位未被框架追踪，通常发生在单位未创建完成或已销毁。
2. `QUnit` 是轻量封装对象，单位销毁时会自动从管理表中移除并调用 `Destroy()`。
3. 残影效果使用异步定时器创建本地特效，仅本地可见。
