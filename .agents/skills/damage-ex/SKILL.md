---
name: "damage-ex"
description: "指导 xmFramework War3 伤害扩展模块的使用与修改。当用户需要读取或设置伤害事件字段、区分物理/攻击/远程伤害、处理伤害类型和来源单位、读取伤害来源技能，或在明确授权下维护 scripts/framework/damageEx.lua 时调用。"
---

# damage-ex - 伤害事件扩展

本 Skill 面向 `scripts/framework/damageEx.lua`。该模块是对 `engine.xmapi` 伤害扩展数据接口的轻量封装，用于在伤害事件上下文中读取或设置伤害标志、伤害类型、攻击类型、武器类型、来源单位句柄 ID 和扩展标识。

## 相关模块

- `scripts/framework/damageEx.lua`：目标封装模块，返回 `DamageEx` 表。
- `scripts/engine/xmapi.lua`：底层 `EXSetEventDamageData`、`EXGetEventDamageData`、`XMEnableDamageEx` 和 `XMGetDamageAbility` 接口。
- `scripts/quick/unit_event/damage_event.lua`：推荐的伤害事件注册、伤害值修改和类型判断模块。
- `scripts/quick/unit_event/damageper_event.lua`：百分比伤害事件模块，底层伤害字段使用方式与 `DamageEvent` 一致。

## 触发与使用前提

- 伤害扩展字段只在伤害事件上下文中有意义。通过 `DamageEvent.RegisterTrigger`、`RegisterFrontTrigger`、`RegisterBackTrigger` 或 `RegisterPreTrigger` 回调读取和设置。
- 需要读取伤害来源技能时，先调用一次 `xmapi.XMEnableDamageEx()`。随后在伤害回调中调用 `xmapi.XMGetDamageAbility()`；普通攻击或无法关联技能的伤害通常返回 `0`。
- `DamageEx` 当前没有包装 `XMEnableDamageEx` 或 `XMGetDamageAbility`，需要直接使用 `engine.xmapi`。不要把 `IS_ATTACK == 0` 当作一定存在有效技能 ID，它只能表示该伤害不是攻击伤害。
- 伤害数据是当前事件的临时上下文。不要在计时器、异步回调或事件返回后缓存并继续读写这些字段。
- 修改伤害类型、攻击类型或来源单位会影响后续伤害处理；只有用户明确要求改变伤害结算语义时才设置这些字段。

## 导入方式

```lua
local DamageEx = require "framework.damageEx"
local DamageEvent = require "quick.unit_event.damage_event"
local xmapi = require "engine.xmapi"

xmapi.XMEnableDamageEx()

DamageEvent.RegisterTrigger("inspect_damage", function(target, attacker)
    local physical = DamageEx.XMDamageEventGetDataFlag()
    local abilityId = xmapi.XMGetDamageAbility()
    print("伤害标识:", physical, "来源技能:", abilityId)
end)
```

## 数据类型映射

`damageEx.lua` 使用 `xmapi.EVENT_DAMAGE_DATA_TYPE`，不要自行创建另一套索引。底层枚举的实际值如下：

| 枚举 | 值 | 含义 |
|---|---:|---|
| `VAILD` | `0` | 未知/无效，名称按源码保留 |
| `PHYSICAL` | `1` | 物理伤害标志 |
| `IS_ATTACK` | `2` | 是否攻击伤害 |
| `IS_RANGED` | `3` | 是否远程伤害 |
| `DAMAGE_TYPE` | `4` | 伤害类型 |
| `WEAPON_TYPE` | `5` | 武器类型 |
| `ATTACK_TYPE` | `6` | 攻击类型 |
| `SOURCE_UNIT` | `7` | 伤害来源单位，存储句柄 ID |
| `FLAG` | `8` | 伤害扩展标识 |

伤害类型、攻击类型和武器类型的 getter 返回底层原始整数，不会自动转换为 `damagetype`、`attacktype` 或 `weapontype` 句柄。需要比较句柄时，使用 `jass.ConvertDamageType`、`jass.ConvertAttackType` 或 `jass.ConvertWeaponType` 转换，或者直接使用 `quick.unit_event.damage_event` 提供的判断函数。

## DamageEx API

### 标识与来源单位

```lua
DamageEx.XMDamageEventSetDataFlag(value)
local flag = DamageEx.XMDamageEventGetDataFlag()

DamageEx.XMDamageEventSetDataCFlag(value)
local customFlag = DamageEx.XMDamageEventGetDataCFlag()

DamageEx.XMDamageEventSetSourceUnit(sourceUnit)
```

- `SetDataFlag` / `GetDataFlag` 读写 `FLAG` 字段。
- `SetSourceUnit` 需要传入 `unit`，模块内部转换为 `jass.GetHandleId(unit)` 后写入 `SOURCE_UNIT`。
- `SetDataCFlag` / `GetDataCFlag` 读写 `FLAG` 的高位自定义标识：`SetDataCFlag(value)` 保留低 20 位并写入 `value << 20`，`GetDataCFlag()` 右移 20 位还原该值，两者配套。

### 伤害和攻击字段

```lua
DamageEx.XMDamageEventSetDamageFlag(1)
DamageEx.XMDamageEventSetAttackFlag(0)
DamageEx.XMDamageEventSetRangedFlag(1)

DamageEx.XMDamageEventSetDamageType(damageType)
local damageTypeValue = DamageEx.XMEventDamageType()

-- 注意：源码中该函数缺少 DamageEx. 前缀，只能按全局函数调用
XMDamageEventSetAttackType(attackType)
local attackTypeValue = DamageEx.XMEventAttackType()

DamageEx.XMDamageEventSetWeaponType(weaponType)
local weaponTypeValue = DamageEx.XMEventWeaponType()
```

- `SetDamageFlag` 写入 `PHYSICAL`。
- `SetAttackFlag` 写入 `IS_ATTACK`；值为 `0` 通常表示技能/非攻击伤害，值为 `1` 表示攻击伤害。
- `SetRangedFlag` 写入 `IS_RANGED`。
- `SetDamageType`、`SetAttackType`、`SetWeaponType` 接收对应的原始整数或 War3 类型句柄，底层统一写入整数。
- `XMEventDamageType`、`XMEventAttackType` 和 `XMEventWeaponType` 返回当前事件中的原始整数值。

## 技能来源处理

技能来源不是 `EVENT_DAMAGE_DATA_TYPE` 中的字段。按底层接口约定单独处理：

```lua
local xmapi = require "engine.xmapi"
local DamageEvent = require "quick.unit_event.damage_event"

xmapi.XMEnableDamageEx()

DamageEvent.RegisterTrigger("damage_source", function(target, attacker)
    local abilityId = xmapi.XMGetDamageAbility()
    if abilityId ~= nil and abilityId ~= 0 then
        print("技能伤害，技能ID:", abilityId)
    elseif DamageEvent.IsEventAttackDamage() then
        print("普通攻击伤害")
    else
        print("无关联技能的非攻击伤害")
    end
end)
```

不要通过 `DamageEvent.DamageTarget(..., false, ...)` 推断一定能得到技能 ID。手动造成的伤害只能设置伤害字段；只有引擎能将当前伤害关联到施法上下文时，`XMGetDamageAbility()` 才能返回有效技能 ID。

## 修改 damageEx.lua 的规范

- 保持 `local jass = require "jass.common"`、`local xmapi = require "engine.xmapi"` 和 `DamageEx` 返回表的结构。
- 新增封装函数时使用 `DamageEx.<FunctionName>`，不要继续创建全局函数。
- 优先复用 `DATA_TYPE` 和 `xmapi.EXSetEventDamageData` / `xmapi.EXGetEventDamageData`，不要复制枚举数字。
- 为每个公开函数补充简洁的中文注释、`---@param` 和 `---@return` 类型标注，并与 `xmapi` 的实际返回类型保持一致。
- 不要在 `damageEx.lua` 加入事件注册、计时器或自动初始化逻辑；事件监听属于 `quick.unit_event.damage_event`，扩展开关应由调用方显式控制。
- 源码中 `XMDamageEventSetAttackType` 当前缺少 `DamageEx.` 前缀，这是现有兼容性问题。新增代码不要仿照该问题；只有用户明确要求修复兼容性时，才同时评估旧全局调用方。
- 如果修改位运算、字段索引或来源单位编码，必须同时核对 `scripts/engine/xmapi.lua` 和对应的 `map/scripts/engine/xmapi.lua` 是否需要同步。

## 验证清单

- 确认 Skill 任务修改的是 `.agents/skills/damage-ex/`，而不是误改 `scripts/framework/damageEx.lua`。
- 读取源码确认新增 API 调用了正确的 `EVENT_DAMAGE_DATA_TYPE` 成员。
- 检查模块函数都挂在 `DamageEx` 表上，并保留 `return DamageEx`。
- 搜索调用方确认没有因修复前缀、枚举或返回类型而破坏现有接口。
- 使用项目可用的 Lua 静态检查或地图构建流程验证；若环境没有 Lua 解释器，至少进行结构核对并明确说明未完成运行时验证。
