---
name: "effect"
description: "提供 War3 特效创建、销毁、绑定与异步特效管理的使用指导。当用户需要创建坐标/单位/特效绑定特效、延迟销毁特效、或实现本地玩家专属异步特效时调用。"
---

# effect - 特效辅助系统

本 Skill 基于 `scripts/quick/effect/`，提供同步特效与异步特效两类管理能力。同步特效会影响所有玩家，异步特效仅本地玩家可见，常用于表现优化或客户端专属效果。

## 触发时机

- 需要在指定坐标创建一次性或延迟销毁特效时。
- 需要给单位/特效挂载持续特效时。
- 需要只让本地玩家看到某些特效（异步特效）时。
- 需要按类型批量启用/禁用特效显示时。
- 需要从 JASS 侧创建并管理特效时。

## 核心概念

- **同步特效**：所有玩家都会看到，使用 `jass.AddSpecialEffect` / `jass.AddSpecialEffectTarget` 创建。
- **异步特效**：仅本地玩家可见，使用 `xmapi.XMAddLocalEffect` 创建，常用于伤害数字、称号、装备光效等。
- **追加点 (attachPoint)**：特效绑定到单位/特效上的位置，如 `overhand`、`head`、`chest`、`foot`、`hand`、`origin`。
- **特效类型 (EffectType)**：异步特效的分类，用于按类型开关显示，包括 `GENERAL`、`ATTACK`、`SKILL`、`RANK`、`EQUIP`、`MOVE`、`DAMAGE`、`SHOW`。
- **延迟销毁**：通过 `SafeHandle` + `Timer` 实现，避免立即销毁导致闪烁或逻辑问题。

## 常用 API

### 同步特效

```lua
local EffectHelper = require "quick.effect.EffectHelper"

-- 在坐标创建特效，time 可选，表示延迟销毁时间（秒）
local eff = EffectHelper.CreateSpecial(path, x, y, time)

-- 给单位挂载特效
local eff = EffectHelper.CreateSpecialTarget(path, target, "overhand", time)

-- 立即或延迟销毁特效
EffectHelper.Destroy(eff)
EffectHelper.Destroy(eff, 2.0)

-- 获取特效坐标
local pos = EffectHelper.GetPosition(eff)
```

### 异步特效

```lua
local AsynEffect = require "quick.effect.asyn_effect"

-- 仅本地玩家可见的坐标特效
local eff = AsynEffect.AddEffectAsyn(player, AsynEffect.EffectType.DAMAGE, path, x, y)

-- 仅本地玩家可见的单位绑定特效
local eff = AsynEffect.AddEffectTargetAsyn(player, AsynEffect.EffectType.EQUIP, path, unit, "hand")

-- 模拟版：非本地玩家会创建空特效，保证同步安全
local eff = AsynEffect.AddEffectEx(player, type, path, x, y)

-- 按类型启用/禁用异步特效显示
AsynEffect.Enable(player, AsynEffect.EffectType.DAMAGE, false)
```

## JASS 扩展

`scripts/quick/effect/jass_ext.lua` 将异步特效能力暴露给 JASS：

| 函数 | 说明 |
|------|------|
| `XMAsynAddEffect(player, type, path, x, y)` | 创建本地坐标特效 |
| `XMAsynAddEffectEx(player, type, path, x, y)` | 创建模拟坐标特效 |
| `XMAsynAddEffectTarget(player, type, path, unit, attachPoint)` | 创建本地单位特效 |
| `XMAsynAddEffectTargetEx(...)` | 创建模拟单位特效 |
| `XMAsynAddEffectTargetEffect(...)` | 创建本地特效绑定特效 |
| `XMAsynAddEffectTargetEffectEx(...)` | 创建模拟特效绑定特效 |
| `XMAsynEffectEnable(player, type, b)` | 开启/关闭某类型异步特效 |

## 注意事项

- 异步特效必须校验 `player == xmapi.XMGetLocalPlayer()`，否则会造成不同步。
- `AddEffectEx` 系列通过给非本地玩家创建空特效来保证逻辑同步，但不会产生实际显示。
- 延迟销毁特效内部使用 `Timer`，不要在异步上下文中调用同步特效的销毁。
- 绑定到单位或特效上的特效，在目标销毁前应主动清理，避免句柄悬空。
- 频繁创建/销毁特效时注意性能，必要时使用对象池或异步特效减少同步开销。
