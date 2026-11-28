---
name: "unit_pool"
description: "提供 xmFramework 单位对象池的使用指导。当用户需要高频创建/销毁同类型单位、刷怪、弹幕或小兵并希望复用单位降低开销时调用；不适用于长期存在的英雄或需要完整重置状态的单位。"
---

# unit_pool - 单位对象池

本 Skill 基于 `scripts/framework/unit_pool/unit_pool.lua`。单位池预先或按需创建一个基础单位，并在单位死亡/释放后将其隐藏、暂停、无敌并放回缓存；下一次获取时改变单位类型、位置、朝向和所有者后复用。

## 触发时机

- 高频刷怪、刷兵、弹幕单位或短生命周期召唤物。
- 需要减少 `CreateUnit`、`RemoveUnit` 和单位句柄反复创建/销毁造成的开销。
- 需要监听单位从池中取出或回收到池中的事件。
- 需要从 JASS 启用、获取或销毁单位池。

不适用于英雄、长期保存属性的单位或必须每次都获得全新句柄/完整原生状态的对象。

## 生命周期模型

- 模块是全局单例池，同一进程只能调用一次 `UnitPool.Enable`；不能同时维护多个不同基础单位类型的池。
- `cacheSize` 是缓存上限，不是预创建数量。池为空时 `Get` 会即时创建，回收时缓存已满则真正 `RemoveUnit`。
- 只有通过 `UnitPool.Get` 借出的单位会被标记并参与自动回收。模块挂钩 `RemoveUnit` 时，普通非池单位仍走原始删除逻辑。
- 单位死亡后按 `recoverTime` 回收：`recoverTime <= 0` 立即回收，正数表示延迟秒数。单位在延迟期间被复活时不会放回缓存。
- 回收时会清空单位整数属性、复活、恢复基础单位 ID、关闭食物消耗、隐藏、无敌、暂停并标记为死亡；取出时再解除死亡、无敌、暂停和隐藏，设置新类型、位置、朝向及所有者。
- `UnitPool.Destroy()` 只释放当前缓存中的闲置单位，不会销毁仍被游戏逻辑使用的活动单位，也不会关闭单位池或撤销 `RemoveUnit` 钩子。

## Lua API

```lua
local UnitPool = require "framework.unit_pool.unit_pool"

-- cacheSize: 回收缓存上限
-- unitid: 基础单位ID，支持四字符字符串或整数ID
-- recoverTime: 死亡后回收延迟（秒），小于等于0表示立即回收
UnitPool.Enable(50, "hfoo", 0.5)

-- id 支持四字符字符串或整数ID
local unit = UnitPool.Get(player, "hfoo", x, y, facing)

-- 释放缓存中的闲置单位；活动单位不会受影响
UnitPool.Destroy()
```

`UnitPool.Enable` 参数校验如下：`cacheSize` 必须是大于 0 的整数；字符串 `unitid` 必须恰好为 4 个字节；`recoverTime` 必须是 number。启用失败会抛出错误，重复启用也会抛出错误。

## 创建与回收回调

每类回调只有一个注册槽位，后注册的函数会覆盖先前注册的函数。回调/触发器接收的单位通过 `lapi.GetTriggerUnit()` 或 Lua 参数取得。

```lua
UnitPool.CreateRegistEvent(function(unit)
    -- 每次从池中取出（包括首次创建）时执行
    ResetMonsterRuntimeState(unit)
end)

UnitPool.RecoverRegistEvent(function(unit)
    -- 单位进入缓存前执行
    ClearMonsterEffects(unit)
end)

UnitPool.CreateRegistTrigger(createTrigger)
UnitPool.RecoverRegistTrigger(recoverTrigger)
```

回收事件在单位属性清理和隐藏/暂停之前触发；创建事件在单位重新可用并完成基础状态恢复后触发。应在创建事件中重置技能、Buff、自定义属性、模型效果和业务数据，因为对象池只清理框架明确处理的部分状态。

## JASS 扩展

先加载 `framework.unit_pool.jass_ext`，然后使用以下函数：

| 函数 | 说明 |
|---|---|
| `XMFWUnitPoolEnable(cacheSize, unitid, recoverTime)` | 启用全局单位池 |
| `XMFWUnitPoolGet(player, id, x, y, face)` | 从池中获取/创建单位并返回 `unit` |
| `XMFWUnitPoolDestroy()` | 释放缓存中的闲置单位 |
| `XMFWUnitPoolCreateRegistTrigger(trigger)` | 注册取出事件触发器 |
| `XMFWUnitPoolRecoverRegistTrigger(trigger)` | 注册回收事件触发器 |

```jass
call XMFWUnitPoolEnable(100, 'hfoo', 1.0)
set u = XMFWUnitPoolGet(Player(0), 'hfoo', 0.0, 0.0, 270.0)
```

## 推荐使用方式

1. 在地图初始化阶段启用一次，并根据同屏峰值设置缓存上限；不需要预先创建全部缓存。
2. 通过 `UnitPool.Get` 创建短生命周期单位，不要再对这些单位直接依赖“死亡即句柄销毁”的业务逻辑。
3. 在 `CreateRegistEvent` 中重置每次业务需要的状态，在 `RecoverRegistEvent` 中清理特效、计时器、事件注册和自定义引用。
4. 让单位正常死亡或调用 `RemoveUnit` 触发回收；不要把池中单位永久隐藏后当作业务单位继续保存。
5. 地图结束或明确要释放缓存时调用 `UnitPool.Destroy`，但不要误以为它会清理活动单位。

## 注意事项

- 回收单位仍保留部分底层状态；`XMSetUnitID` 和框架清理不是完整的“新建单位”替代品。需要重置的技能、Buff、属性、动画、模型技术和业务表必须在创建回调中处理。
- 单位池会接管池中借出单位的死亡事件和 `RemoveUnit` 路径。若业务必须真正删除某个池单位，应先确保回收缓存已满，或在池外创建该单位；不要依赖未公开的内部回收标记。
- 回收发生在死亡事件之后，延迟回收期间单位可能仍存在于游戏逻辑中；需要立即清理表现时在死亡事件/回收事件中处理，而不是等待缓存复用。
- 回收时单位会被设置为无敌、暂停、隐藏和死亡标记；创建回调必须恢复业务需要的选择、目标、攻击、碰撞和其他自定义状态。
- `CreateRegistEvent`、`RecoverRegistEvent` 以及对应 Trigger 注册都是单槽位设置，多个模块共同使用时应由一个总回调分发，避免互相覆盖。
- 单位池逻辑应在同步上下文运行。不要只对单个本地玩家启用池或获取共享单位，否则会造成玩家状态不一致。
- 缓存上限过小会频繁真实创建/销毁，过大会保留大量隐藏单位；应按峰值并结合内存占用压测调整。

## 相关源码

- `scripts/framework/unit_pool/unit_pool.lua`：Lua 单位池实现
- `scripts/framework/unit_pool/jass_ext.lua`：JASS 扩展入口
- `scripts/framework/unit_event_callback.lua`：框架单位创建/释放事件与单位池回调的集成
