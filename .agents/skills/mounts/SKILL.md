---
name: "mounts"
description: "提供 War3 坐骑系统的使用指导。当用户需要为单位加载特效坐骑、单位坐骑、飞行坐骑，或处理骑乘/卸载逻辑时调用。"
---

# mounts - 坐骑系统

本 Skill 基于 `scripts/quick/mounts/`，提供单位骑乘功能。支持三种坐骑形式：

1. **特效坐骑**：用 mdx 模型作为坐骑外观，绑定在单位身上。
2. **单位坐骑**：用一个真实单位作为坐骑，骑乘单位与坐骑同步移动、命令、攻击目标。
3. **飞行单位坐骑**：单位坐骑的飞行版本，骑乘单位会获得飞行能力。

## 触发时机

- 用户需要为单位加载坐骑外观或坐骑单位时。
- 用户需要实现上下坐骑逻辑时。
- 用户需要坐骑跟随骑乘单位移动、同步命令和攻击目标时。
- 用户需要坐骑与骑乘单位同步死亡、同步缩放、同步动画时。
- 用户需要为坐骑绑定额外特效时。

## 核心概念

- **骑乘单位 (unit)**：真正受玩家控制的单位。
- **坐骑单位 (mounts)**：作为坐骑的真实单位，加载后被隐藏、无敌、不可选中。
- **坐骑特效 (mountsEffect)**：仅作外观的特效模型。
- **命令同步**：骑乘单位执行 smart/stop/attack/move/holdposition 等命令时，会同步下达给坐骑单位。
- **属性还原**：卸载坐骑时会恢复骑乘单位和坐骑单位的原始属性。

## 常用 API

### 加载特效坐骑

```lua
local Mounts = require "quick.mounts.mounts"

-- 将特效模型绑定到单位作为坐骑
Mounts.Load(unit, "model.mdx", "origin", 0)
```

### 加载单位坐骑

```lua
-- 用已有单位作为坐骑（地面）
Mounts.LoadUnit(unit, mountsUnit, "origin", 0)

-- 用已有单位作为坐骑（飞行）
Mounts.LoadUnit2(unit, mountsUnit, 0)
```

### 卸载坐骑

```lua
-- 正常卸载
Mounts.Unload(unit)

-- 死亡时卸载（可配合 SetSyncDead 决定是否杀死坐骑）
Mounts.Unload(unit, true)
```

### 查询坐骑

```lua
-- 获取坐骑特效
local eff = Mounts.GetEffect(unit)

-- 获取坐骑单位
local mountsUnit = Mounts.GetMounts(unit)
```

### 设置同步死亡

```lua
-- 骑乘单位死亡时是否同时杀死坐骑单位
Mounts.SetSyncDead(unit, true)
```

### 缩放设置

```lua
-- 设置坐骑整体缩放
Mounts.SetScale(unit, 1.2)

-- 设置骑乘单位缩放
Mounts.SetUnitScale(unit, 1.2)
```

### 动画与特效

```lua
-- 设置骑乘单位走路动作名
Mounts.SetWalkAnimname(unit, "walk")

-- 在坐骑上绑定特效
Mounts.BindEffect(unit, "origin", effect)

-- 在骑乘单位上绑定特效
Mounts.UnitBindEffect(unit, "origin", effect)
```

## 事件

```lua
Mounts.EventType = {
    Load = 1,   -- 加载坐骑
    Unload = 2  -- 卸载坐骑
}

-- 注册加载事件
Mounts.RegEvent(Mounts.EventType.Load, "my_load", function(unit)
    print("单位加载坐骑:", unit)
end)

-- 注册卸载事件
Mounts.RegEvent(Mounts.EventType.Unload, "my_unload", function(unit)
    print("单位卸载坐骑:", unit)
end)
```

## JASS 扩展

`require "quick.mounts.jass_ext"` 后可从 JASS 调用：

| JASS 函数 | 说明 |
|-----------|------|
| `XMFWMountsLoadEffect` | 加载特效坐骑 |
| `XMFWMountsLoadUnit` | 加载单位坐骑 |
| `XMFWMountsLoadUnit2` | 加载飞行单位坐骑 |
| `XMFWMountsGetEffect` | 获取坐骑特效 |
| `XMFWMountsGetUnit` | 获取坐骑单位 |
| `XMFWMountsSetSyncDead` | 设置同步死亡 |
| `XMFWMountsSetScale` | 设置坐骑整体缩放 |
| `XMFWMountsSetUnitScale` | 设置骑乘单位缩放 |
| `XMFWMountsSetWalkAnimname` | 设置走路动作名 |
| `XMFWMountsBindEffect` | 在坐骑上绑定特效 |
| `XMFWMountsUnitBindEffect` | 在骑乘单位上绑定特效 |
| `XMFWMountsUnload` | 卸载坐骑 |
| `XMFWMountsRegEvent` | 注册坐骑事件 |

## 注意事项

1. 一个单位同时只能骑乘一个坐骑，再次 `Load`/`LoadUnit` 会自动卸载之前的坐骑。
2. 单位坐骑加载后会自动添加 `'AImx'` 和 `'Aloc'` 技能，并设置为无敌、不可选中、自动攻击禁用。
3. 骑乘单位执行 smart/stop/attack/move/holdposition 命令时，会同步到坐骑单位。
4. 卸载坐骑时会恢复骑乘单位和坐骑单位的移动类型、路径类型、碰撞、转向速度、移动速度等原始属性。
5. 飞行坐骑（`LoadUnit2`）会让骑乘单位获得 `FLY` 标志，卸载时自动移除。
6. 坐骑系统使用 `Timer` 同步定时器刷新位置和朝向，不要在定时回调中执行异步 UI 操作。
7. 单位或坐骑死亡、销毁时会自动调用 `Unload`，但建议手动管理坐骑生命周期以确保状态正确。
8. 坐骑特效使用 `XMObjectBindObject` 绑定，卸载时会自动解绑并销毁。
