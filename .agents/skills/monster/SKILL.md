---
name: "monster"
description: "提供怪物刷新、区域刷怪、死亡补怪与自动释放的使用指导。当用户需要按时间/条件刷怪、管理怪物生命周期、或实现副本波次时调用。"
---

# monster - 怪物刷新系统

本 Skill 基于 `scripts/quick/monster/`，提供怪物刷新管理。支持多种刷新策略（单只死亡补怪、全死刷新、定时补齐等）、区域进入触发、自动释放与生命周期回调。

## 触发时机

- 需要在指定区域按一定规则刷新怪物时。
- 需要实现怪物死亡后自动补怪或全部死亡后波次刷新时。
- 需要根据玩家进入区域触发刷怪时。
- 需要监听怪物创建、死亡、移除事件时。
- 需要副本结束时一次性清理所有怪物时。

## 核心概念

- **刷新区域 (`_rect`)**：怪物活动/检测区域，通常与刷怪区域 `_rect2` 分开。
- **区域类型 (`RectType`)**：决定刷怪坐标计算方式，如中心、随机等。
- **刷新类型 (`MonstType`)**：
  - `DIE_SINGLE`：单只死亡后计时刷新
  - `DIE_ALL`：全部死亡后计时刷新
  - `TIME_COMPLETION`：定时补齐到初始数量
  - `TIME_DIE_ALL`：定时且全部死亡后刷新
  - `TIME`：定时刷新
- **进入条件**：玩家进入区域时满足条件才触发刷怪，使用 `quick.condition` 表达式。
- **自动释放 (`_autoRemove`)**：区域内无玩家且满足条件时自动移除怪物。

## 常用 API

```lua
local Monster = require "quick.monster.monster"
local MonsterDefine = require "quick.monster.monster_define"

-- 创建怪物刷新器
local monster = Monster.new()

-- 设置拥有者（默认中立敌对）
monster:setOwner(player)

-- 设置刷新的单位类型
monster:setUnitCode(unitCode)

-- 设置刷新区域和区域类型
monster:setRect(rect, RectType.CENTER, spawnRect)

-- 设置初始数量、每次刷新数量、总数量
monster:setStartNum(5)
monster:setStepNum(2)
monster:setTotal(20)

-- 设置刷新时间（秒）
monster:setTime(3.0)

-- 设置刷新类型和进入条件
monster:setType(MonsterDefine.MonstType.DIE_SINGLE, "")

-- 设置朝向，-1 表示随机
monster:setFace(-1)

-- 设置是否区域无玩家自动释放
monster:setAutoRemove(true)

-- 设置回调
monster:setCreateCallback(function(monster, unit)
    -- 怪物创建时
end)
monster:setDeadCallback(function(monster, deadUnit)
    -- 怪物死亡时
end)
monster:setRemoveCallback(function(monster, unit)
    -- 怪物被移除时
end)

-- 清理所有单位
monster:clear()

-- 销毁刷新器
monster:destroy(true)
```

## JASS 扩展

`scripts/quick/monster/jass_ext.lua` 将怪物系统暴露给 JASS，常用函数包括创建/配置刷新器、设置回调、清理/销毁等。具体函数名请查看 `jass_ext.lua`。

## 注意事项

- 修改拥有者、单位类型、数量、区域、时间、类型等参数后，系统会自动重新 `_run` 刷新逻辑。
- 设置 `_enter_condition` 后，刷怪由玩家进入区域触发；否则会在构造后延迟初始化。
- `_total` 为 0 时表示无限刷怪。
- `destroy(true)` 会同时清理单位；`DestroyMonst` 在非进入条件下会完整销毁，进入条件下只清理单位和计时器。
- 死亡/移除回调中避免再次创建同类型怪物导致递归。
