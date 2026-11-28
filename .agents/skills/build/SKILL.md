---
name: "build"
description: "提供 War3 虚拟建造系统的使用指导。当用户需要让玩家在地图上选择位置并同步创建建筑、或实现非真实建造技能的点选建造时调用。"
---

# build - 虚拟建造系统

本 Skill 基于 `scripts/quick/build/`，提供一种虚拟建造机制：给选中单位临时添加一个改造后的建造技能，让玩家通过该技能在地图上选择位置，从而触发统一的建造逻辑。

## 触发时机

- 用户需要让玩家在地图上点选位置来创建单位/建筑时。
- 用户不想使用真实建造单位，而是通过虚拟技能触发建造逻辑时。
- 用户需要同步所有玩家的建造操作结果时。
- 用户需要从 JASS 发起或控制虚拟建造时。

## 核心概念

- **虚拟建造技能**：基于 War3 自带技能 `'AIbt'` 改造的技能，技能 ID 为 `0xBBBB0001`，订单 ID 为 `0x000B0001`。
- **虚拟建造流程**：
  1. 调用 `Build.AddVirtual(unit)` 给单位添加虚拟建造技能。
  2. 调用 `Build.CreateVirtual(unitid, time, rng)` 进入选择模式。
  3. 玩家选择地图位置后，触发订单事件，开发者可在订单回调中执行实际创建逻辑。
- **Command 同步**：`CreateVirtual` 内部通过 `Command.Send("vbuild", data)` 同步虚拟建造的参数（目标单位类型、持续时间、范围）给所有玩家。

## 常用 API

### 添加虚拟建造技能

```lua
local Build = require "quick.build.module"

-- 给单位添加虚拟建造技能
Build.AddVirtual(unit)
```

### 创建虚拟建造

```lua
-- 发起虚拟建造
-- unitid: 要建造的单位类型 ID
-- time: 建造持续时间（写入技能 DUR 字段）
-- rng: 建造范围（写入技能 RNG 字段）
Build.CreateVirtual('htow', 10, 100)
```

调用后，当前选中的主单位会进入虚拟建造选择模式，玩家可在地图上点击位置。

### 获取虚拟技能/订单 ID

```lua
local abilityId = Build.VirtualAbility()  -- 0xBBBB0001
local orderId   = Build.VirtualOrderId()  -- 0x000B0001
```

### 监听玩家选择位置

在玩家使用虚拟建造技能并选择位置后，会触发单位点命令事件。框架没有封装对应的 unit_event 模块，需要通过 JASS 触发器监听该订单 ID：

```lua
local jass = require "jass.common"
local PlayerHelper = require "framework.player_helper"

local orderTrigger = jass.CreateTrigger()
jass.TriggerAddAction(orderTrigger, function()
    if jass.GetIssuedOrderId() ~= Build.VirtualOrderId() then
        return
    end
    local unit = jass.GetTriggerUnit()
    local player = jass.GetOwningPlayer(unit)
    local x = jass.GetOrderPointX()
    local y = jass.GetOrderPointY()
    -- 在此处执行实际创建建筑的逻辑
    jass.CreateUnit(player, 'htow', x, y, 0)
end)

PlayerHelper.AllPlayerDo(function(playerid, player)
    jass.TriggerRegisterPlayerUnitEvent(orderTrigger, player, jass.EVENT_PLAYER_UNIT_ISSUED_POINT_ORDER, nil)
end)
```

## JASS 扩展

`require "quick.build.jass_ext"` 后可从 JASS 调用：

| JASS 函数 | 说明 |
|-----------|------|
| `XMFWBuildAddVirtual` | 为单位添加虚拟建造技能 |
| `XMFWBuildCreateVirtual` | 发起虚拟建造 |
| `XMFWBuildGetVirtualOrderId` | 获取虚拟建造订单 ID |
| `XMFWBuildGetVirtualAbilityId` | 获取虚拟建造技能 ID |

## 注意事项

1. `Build.AddVirtual` 需要先调用，否则 `CreateVirtual` 不会生效。
2. `CreateVirtual` 使用当前玩家选中的主单位，若未选中单位则直接返回。
3. 虚拟建造技能的数据（`DUR`、`RNG`、`DATASA`）会通过 `Command.Send("vbuild", ...)` 同步，因此所有玩家看到的技能提示一致。
4. 实际创建建筑/单位的逻辑需要开发者自己在订单事件回调中实现，本模块只负责提供选择位置和同步参数的能力。
5. 虚拟建造技能在单位的技能栏中可能不会显示图标（按钮位置 `BUTTON_POSY = -11` 为隐藏位置）。
6. 多次调用 `CreateVirtual` 会覆盖上一次的目标单位类型和参数。
