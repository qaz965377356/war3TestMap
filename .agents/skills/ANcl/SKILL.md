---
name: "ANcl"
description: "提供 War3 通魔(ANcl/Channel)技能数据读写的使用指导。当用户需要设置/获取单位通魔技能的目标类型(DataB)、选项(DataC)、命令(DataF)，或对通魔选项做位运算增减时调用。"
---

# 通魔(ANcl)技能数据 API

通魔即 War3 的 `ANcl`(Channel) 技能，是自定义技能的常用载体。它的数据通过**设置单位技能属性 / 获得单位技能属性**（`XMUnitAbilitySetReal` / `XMUnitAbilityGetReal` 等通用接口）读写，框架在其上封装了本组语义化方法。

## 数据字段说明

| 字段 | 单位技能属性字段号 | 含义 | 说明 |
|------|------|------|------|
| DataB | 53 (`UNIT_ABILITY_DATA_REAL.DATAB`) | 目标类型 | 0=无目标，1=单位目标，2=点目标，3=单位或点目标 |
| DataC | 54 (`UNIT_ABILITY_DATA_REAL.DATAC`) | 选项 | 位标志，见下方"选项位" |
| DataF | 57 (`UNIT_ABILITY_DATA_REAL.DATAF`) | 命令 | 见下方"重要规则" |

## 重要规则

- **通魔的命令必须是修改 DataF**：`JassHelper.AbilityOrder`（`scripts/framework/jass_helper.lua`）对 `ANcl` 技能是从物编字段 `DataF1` 取命令ID的（其他技能走 `Order` 字段）。因此要改通魔技能的命令，必须修改 DataF，不能用通用的 `ORDER_ID`(104) 字段。
- **其他数据还是使用设置单位技能属性、获得单位技能属性**：DataB、DataC 等均通过 `XMUnitAbilitySetReal` / `XMUnitAbilityGetReal` 读写，无需特殊接口。

## API 列表

### Lua 接口（`scripts/engine/xmapi.lua`，通过 `xmapi.` 前缀调用）

| 名称 | 签名 | 说明 |
|------|------|------|
| `XMUnitAbilitySetANclDataB` | `fun(unit:unit, aid:integer, v:integer)` | 设置单位通魔技能的目标类型(DataB)，非通魔技能不生效 |
| `XMUnitAbilityGetANclDataB` | `fun(unit:unit, aid:integer):integer` | 获得单位通魔技能的目标类型(DataB)，非通魔技能返回 0 |
| `XMUnitAbilitySetANclDataC` | `fun(unit:unit, aid:integer, v:integer)` | 设置单位通魔技能的选项(DataC)，非通魔技能不生效 |
| `XMUnitAbilityGetANclDataC` | `fun(unit:unit, aid:integer):integer` | 获得单位通魔技能的选项(DataC)，非通魔技能返回 0 |

### JASS 函数（`map/map/war3map.j`）

除上述 4 个同名同参函数外，JASS 侧还有 4 个配套方法：

| 名称 | 签名 | 说明 |
|------|------|------|
| `XMUnitAbilityGetANclDataCToSelect` | `takes unit u,integer aid returns integer` | 获得通魔技能的选项(选中)，等价于 `XMUnitAbilityGetANclDataC` |
| `XMGetANclDataC` | `takes boolean a1,boolean a2,boolean a3,boolean a4,boolean a5 returns integer` | 由 5 个选项开关合成选项值，依次对应选项位 1/2/4/8/16 |
| `XMANclDataCAdd` | `takes integer a,integer b returns integer` | 通魔选项增加：添加选项位 b（`XMBitOperator(a,1,b)`，即 `a|b`） |
| `XMANclDataCSub` | `takes integer a,integer b returns integer` | 通魔选项减少：移除选项位 b（`XMBitOperator(a,6,b)`，即 `a&~b`） |

## 选项位(DataC)

DataC 为位标志累加值，各选项开关依次对应 `1、2、4、8、16`：

- 用 `XMGetANclDataC(true, false, false, false, false)` 得到"仅选项1"= 1
- 增加选项位：`XMANclDataCAdd(当前值, 选项位)`；移除选项位：`XMANclDataCSub(当前值, 选项位)`
- Lua 中没有封装这两个方法时，可直接用位运算符等价实现：`a | b` 与 `a & ~b`

## 使用示例

```lua
local xmapi = require "engine.xmapi"
local aid = JassHelper.SToId('A000') -- 通魔技能ID

-- 动态改为点目标
xmapi.XMUnitAbilitySetANclDataB(u, aid, 2)

-- 读取选项并增加"选项1"，再写回
local c = xmapi.XMUnitAbilityGetANclDataC(u, aid)
xmapi.XMUnitAbilitySetANclDataC(u, aid, c | 1)

-- 改通魔的命令必须写 DataF（字段号 57）
xmapi.XMUnitAbilitySetReal(u, aid, 57, 新命令ID)
```

## 相关文件

- `scripts/engine/xmapi.lua` - Lua 接口（`XMUnitAbilitySetANclDataB` 等 4 个）
- `map/map/war3map.j` - JASS 函数（全部 8 个）
- `scripts/engine/lapi.lua` - `UNIT_ABILITY_DATA_REAL` 字段号枚举（DATAB=53、DATAC=54、DATAF=57）
- `scripts/framework/jass_helper.lua` - `JassHelper.AbilityOrder`（通魔命令取自 DataF1）
