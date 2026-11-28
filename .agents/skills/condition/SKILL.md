---
name: "condition"
description: "提供单位属性与玩家控制者条件判断的使用指导。当用户需要判断单位是否英雄、飞行、或玩家控制者类型，以及从序列化字符串解析条件时调用。"
---

# condition - 条件判断

本 Skill 基于 `scripts/quick/condition/module.lua`，提供对单位属性和玩家控制者的条件判断。常用于刷怪区域进入检测、触发器过滤、技能目标筛选等场景。

## 触发时机

- 需要判断单位是否为英雄、是否飞行时。
- 需要判断单位/玩家的控制者类型（用户、电脑、中立、敌对）时。
- 需要将条件配置序列化为字符串，并在运行时反序列化判断时。
- 需要在怪物刷新、区域触发、技能目标选择中过滤单位时。

## 核心概念

- **单位类型**：`unittype` 为 0 表示不限制，非 0 表示必须是英雄。
- **移动类型**：`movetype` 为 0 表示不限制；1 表示非飞行；2 表示飞行。
- **控制者类型**：通过 JASS `GetPlayerController` 判断，包括用户、电脑、可营救、中立被动、中立敌对。
- **序列化字符串**：使用 `framework.encode.serialize` 将条件表编码为字符串，便于配置在 Excel 或 JASS 中。

## 常用 API

```lua
local Condition = require "quick.condition.module"

-- 判断单位属性
local ok = Condition.CheckUnitAttribute(
    unit,
    1,  -- unittype: 0 不限制, 非 0 必须是英雄
    0,  -- movetype: 0 不限制, 1 非飞行, 2 飞行
    true,   -- 用户
    false,  -- 电脑
    false,  -- 可营救
    false,  -- 中立被动
    false   -- 中立敌对
)

-- 使用表判断
local data = {
    unittype = 1,
    movetype = 0,
    user = true,
    computer = false,
    rescuable = false,
    neutral = false,
    creep = false,
}
local ok = Condition.CheckUnitAttributeT(unit, data)

-- 从字符串解析并判断
local str = Serialize.encode(data)
local ok = Condition.CheckUnitAttributeString(unit, str)

-- 判断玩家控制者
local ok = Condition.CheckMapControl(player, true, false, false, false, false)
```

## 注意事项

- `CheckUnitAttribute` 中控制者类型为"或"关系，只要满足其一即返回 true。
- 如果只需要判断单位类型或移动类型，可将所有控制者参数传 `false`。
- 序列化字符串版本常用于 Excel 配置或 JASS 传参，减少 Lua 侧硬编码。
- 该模块只读不改游戏状态，可在同步或异步上下文中安全使用。
