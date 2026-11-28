---
name: "unit_event"
description: "指导 War3 单位事件系统的注册与使用。当用户需要监听单位创建/销毁/死亡/击杀/升级/复活/攻击/受击/伤害/拾取/丢弃/技能/Buff 等事件时调用。"
---

# unit_event - 单位事件系统

本 Skill 基于 `scripts/quick/unit_event/`，提供 War3 单位相关事件的统一注册方式。所有事件模块均采用 `EventGroup` 管理回调，支持通过 key 注册和注销。

## 触发时机

- 用户需要监听单位创建、销毁、死亡、击杀、升级、复活事件时。
- 用户需要监听单位攻击、伤害、受到伤害、预伤害事件时。
- 用户需要监听单位拾取/丢弃物品事件时。
- 用户需要监听单位获得/移除技能或 Buff 事件时。
- 用户需要修改伤害值或根据事件类型做条件判断时。

## 核心概念

- **懒加载初始化**：每个事件模块首次 `RegisterTrigger` 时才创建 JASS 触发器。
- **key 管理**：注册时使用唯一 key，后续可通过同一 key 注销。
- **回调参数**：不同事件回调参数不同，见下表。
- **CreateUnitEvent 特殊行为**：注册时会立即对全图已有单位执行一次回调，方便做初始化。

## 事件模块列表

| 模块 | require 路径 | 回调签名 | 说明 |
|------|-------------|----------|------|
| CreateUnitEvent | `quick.unit_event.create_unit_event` | `fn(unit)` | 单位创建（注册时会补发全图单位） |
| DestroyUnitEvent | `quick.unit_event.destroy_unit_event` | `fn(unit)` | 单位销毁 |
| DeathEvent | `quick.unit_event.death_event` | `fn(dyingUnit, killingUnit)` | 单位死亡 |
| KilledEvent | `quick.unit_event.killed_event` | `fn(killer, target)` | 单位击杀 |
| LevelEvent | `quick.unit_event.level_event` | `fn(unit, newLv, oldLv)` | 单位等级变化 |
| ReviveEvent | `quick.unit_event.revive_event` | `fn(unit, target)` | 单位复活 |
| AttackEvent | `quick.unit_event.attack_event` | `fn(attacker, target)` | 单位发起攻击 |
| AttackPreEvent | `quick.unit_event.attack_pre_event` | `fn(attacker, target)` | 单位攻击前事件 |
| AttackedEvent | `quick.unit_event.attacked_event` | `fn(attacker, target)` | 单位伤害（基于前置伤害事件） |
| PickupEvent | `quick.unit_event.pickup_event` | `fn(unit, item)` | 单位拾取物品 |
| DropEvent | `quick.unit_event.drop_event` | `fn(unit, item)` | 单位丢弃物品 |
| AbilityAddEvent | `quick.unit_event.ability_add_event` | `fn(unit, abilityId)` | 单位获得技能 |
| AbilityRemoveEvent | `quick.unit_event.ability_remove_event` | `fn(unit, abilityId)` | 单位失去技能 |
| BuffAddEvent | `quick.unit_event.buff_add_event` | `fn(unit, buffAbilityId)` | 单位获得 Buff |
| BuffRemoveEvent | `quick.unit_event.buff_remove_event` | `fn(unit, buffAbilityId)` | 单位失去 Buff |
| BuffChangeEvent | `quick.unit_event.buff_change_event` | `fn(unit, buffAbilityId)` | Buff 层数/状态变化 |
| DamageEvent | `quick.unit_event.damage_event` | `fn(target, attacker)` | 伤害事件（详见下方） |
| DamagePerEvent | `quick.unit_event.damageper_event` | `fn(target, attacker)` | 百分比伤害事件 |

## 针对特定单位的事件

除了上述全局事件外，框架还提供以 `unit_` 开头的事件模块，用于只监听**某个具体单位**的事件。这些模块内部复用全局事件，但通过 `_events_callbacks[unit]` 实现按单位过滤，单位销毁时自动清理。

| 模块 | require 路径 | 注册方式 | 说明 |
|------|-------------|----------|------|
| UnitCreateEvent | `quick.unit_event.unit_create_unit_event` | `RegisterTrigger(unit, key, fn)` | 特定单位创建 |
| UnitDestroyEvent | `quick.unit_event.unit_destroy_unit_event` | `RegisterTrigger(unit, key, fn)` | 特定单位销毁 |
| UnitDeathEvent | `quick.unit_event.unit_death_event` | `RegisterTrigger(unit, key, fn)` | 特定单位死亡 |
| UnitKilledEvent | `quick.unit_event.unit_killed_event` | `RegisterTrigger(unit, key, fn)` | 特定单位击杀 |
| UnitLevelEvent | `quick.unit_event.unit_level_event` | `RegisterTrigger(unit, key, fn)` | 特定单位升级 |
| UnitReviveEvent | `quick.unit_event.unit_revive_event` | `RegisterTrigger(unit, key, fn)` | 特定单位复活 |
| UnitAttackEvent | `quick.unit_event.unit_attack_event` | `RegisterTrigger(unit, key, fn)` | 特定单位发起攻击 |
| UnitAttackPreEvent | `quick.unit_event.unit_attack_pre_event` | `RegisterTrigger(unit, key, fn)` | 特定单位攻击前事件 |
| UnitAttackedEvent | `quick.unit_event.unit_attacked_event` | `RegisterTrigger(unit, key, fn)` | 特定单位伤害 |
| UnitPickupEvent | `quick.unit_event.unit_pickup_event` | `RegisterTrigger(unit, key, fn)` | 特定单位拾取物品 |
| UnitDropEvent | `quick.unit_event.unit_drop_event` | `RegisterTrigger(unit, key, fn)` | 特定单位丢弃物品 |
| UnitAbilityAddEvent | `quick.unit_event.unit_ability_add_event` | `RegisterTrigger(unit, key, fn)` | 特定单位获得技能 |
| UnitAbilityRemoveEvent | `quick.unit_event.unit_ability_remove_event` | `RegisterTrigger(unit, key, fn)` | 特定单位失去技能 |
| UnitBuffAddEvent | `quick.unit_event.unit_buff_add_event` | `RegisterTrigger(unit, key, fn)` | 特定单位获得 Buff |
| UnitBuffRemoveEvent | `quick.unit_event.unit_buff_remove_event` | `RegisterTrigger(unit, key, fn)` | 特定单位失去 Buff |
| UnitBuffChangeEvent | `quick.unit_event.unit_buff_change_event` | `RegisterTrigger(unit, key, fn)` | 特定单位 Buff 变化 |
| UnitDamageEvent | `quick.unit_event.unit_damage_event` | `RegisterTrigger(unit, key, fn)` | 特定单位受伤 |
| UnitDamageperEvent | `quick.unit_event.unit_damageper_event` | `RegisterTrigger(unit, key, fn)` | 特定单位百分比伤害 |
| UnitHatredEvent | `quick.unit_event.unit_haterd_event` | `RegisterTrigger(unit, key, fn)` | 特定单位仇恨变化（注意文件名拼写为 haterd） |

```lua
local UnitDamageEvent = require "quick.unit_event.unit_damage_event"

-- 只监听指定单位的受伤事件
UnitDamageEvent.RegisterTrigger(unit, "my_unit_damage", function(target, attacker)
    print(target, "受伤了")
end)

-- 注销
UnitDamageEvent.UnregisterTrigger(unit, "my_unit_damage")
```

## 基础用法

```lua
local CreateUnitEvent = require "quick.unit_event.create_unit_event"
local DeathEvent = require "quick.unit_event.death_event"
local PickupEvent = require "quick.unit_event.pickup_event"

-- 单位创建时打印
CreateUnitEvent.RegisterTrigger("my_create", function(unit)
    print("单位创建:", unit)
end)

-- 单位死亡时打印
DeathEvent.RegisterTrigger("my_death", function(dyingUnit, killer)
    print("单位死亡:", dyingUnit, "凶手:", killer)
end)

-- 拾取物品
PickupEvent.RegisterTrigger("my_pickup", function(unit, item)
    print("单位", unit, "拾取物品", item)
end)
```

## 伤害事件 (DamageEvent)

`DamageEvent` 提供更细粒度的控制能力，支持普通/前置/后置/预伤害四种注册方式。

```lua
local DamageEvent = require "quick.unit_event.damage_event"

-- 普通伤害事件
DamageEvent.RegisterTrigger("my_damage", function(target, attacker)
    print(target, "受到了", DamageEvent.GetEventDamage(), "点伤害")
end)

-- 前置伤害事件（最先触发）
DamageEvent.RegisterFrontTrigger("my_front", function(target, attacker)
    -- 在普通伤害回调之前执行
end)

-- 后置伤害事件（最后触发）
DamageEvent.RegisterBackTrigger("my_back", function(target, attacker)
    -- 在普通伤害回调之后执行
end)

-- 预伤害事件（伤害结算前，可修改伤害值）
DamageEvent.RegisterPreTrigger("my_pre", function(target, attacker)
    DamageEvent.SetEventDamage(999)
end)
```

### 伤害数据查询

```lua
-- 获取当前伤害值
local dmg = DamageEvent.GetEventDamage()

-- 修改当前伤害值
DamageEvent.SetEventDamage(dmg * 2)

-- 判断伤害类型
local isPhysical = DamageEvent.IsEventPhysicalDamage()
local isAttack   = DamageEvent.IsEventAttackDamage()
local isRanged   = DamageEvent.IsEventRangedDamage()

-- 判断具体类型
if DamageEvent.IsEventDamageType(DamageEvent.DamageType.FIRE) then
    -- 火焰伤害
end

if DamageEvent.IsEventAttackType(DamageEvent.AttackType.HERO) then
    -- 英雄攻击
end
```

### 枚举

- `DamageEvent.WeaponType`：武器声音类型（METAL_LIGHT_CHOP、WOOD_HEAVY_BASH 等）
- `DamageEvent.DamageType`：伤害类型（NORMAL、FIRE、MAGIC、UNIVERSAL 等）
- `DamageEvent.AttackType`：攻击类型（NORMAL、MELEE、MAGIC、HERO 等）
- `DamageEvent.EventData`：事件数据索引（IS_PHYSICAL、IS_ATTACK、DAMAGE_TYPE 等）

### 手动造成伤害

```lua
DamageEvent.DamageTarget(
    sourceUnit,   -- 伤害来源单位
    targetWidget, -- 目标（单位/可破坏物等 widget）
    amount,       -- 伤害值
    true,         -- 是否攻击伤害
    false,        -- 是否远程伤害
    DamageEvent.AttackType.NORMAL,
    DamageEvent.DamageType.UNKNOWN,
    DamageEvent.WeaponType.WHOKNOWS
)
```

## JASS 扩展

加载 `require "quick.unit_event.module"` 可一次性引入所有单位事件模块及其 JASS 扩展函数。

`quick.unit_event.jass_ext.lua` 暴露了以下 JASS 可调用函数：

| JASS 函数 | 说明 |
|-----------|------|
| `XMFWCreateUnitEventTriggerRegister` | 注册单位创建事件触发器 |
| `XMFWDestroyUnitEventTriggerRegister` | 注册单位销毁事件触发器 |
| `XMSystemAnyUnitDamagedRegistTrigger` | 注册任意单位受伤事件触发器 |
| `XMFWUnitDamagedEnable` | 启用指定单位的受伤事件 |
| `XMFWUnitDamagedDisable` | 禁用指定单位的受伤事件（加入黑名单） |

## 任意单位受伤黑名单

通过 JASS 扩展可以全局注册任意单位受伤事件，并对特定单位启用/禁用：

```jass
// 注册任意单位受伤触发器
call XMSystemAnyUnitDamagedRegistTrigger(trig)

// 禁用某个单位的受伤事件
call XMFWUnitDamagedDisable(u)

// 重新启用
call XMFWUnitDamagedEnable(u)
```

被禁用的单位不会触发已注册的任意单位受伤触发器，常用于避免伤害循环或过滤无效单位。

## 注意事项

1. 注册/注销函数的 key 必须一致，同一 key 重复注册会覆盖之前的回调。
2. `CreateUnitEvent.RegisterTrigger` 注册时会立即遍历全图已有单位并调用回调，适合做单位初始化。
3. `AttackedEvent` 基于 `DamageEvent.RegisterFrontTrigger` 实现，因此注册 `AttackedEvent` 前会隐式初始化伤害系统。
4. `KilledEvent` 基于 `DeathEvent` 实现，注册 `KilledEvent` 前会隐式初始化死亡事件。
5. 预伤害事件 `RegisterPreTrigger` 在伤害结算前触发，可调用 `SetEventDamage` 修改最终伤害。
6. 所有事件回调均在同步上下文中执行，避免在回调中执行异步 UI 操作或修改游戏状态导致不同步。
