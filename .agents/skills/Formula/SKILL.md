---
name: "Formula"
description: "提供物品合成配方的添加、查询、匹配与合成组管理指导。当用户需要实现装备合成、材料兑换、配方打造、或根据背包物品自动匹配配方时调用。"
---

# Formula - 配方合成系统

本 Skill 基于 `scripts/quick/Formula/`，提供物品合成配方的管理。支持单配方、配方组、模糊匹配、唯一匹配，以及通过 JASS 扩展调用。

## 触发时机

- 需要实现装备/道具合成公式时。
- 需要根据玩家背包中的材料自动匹配可合成配方时。
- 需要管理多组配方（如不同职业、不同工作台）时。
- 需要从 JASS 触发器中动态添加/查询配方时。

## 核心概念

- **配方 (Formula)**：包含目标物品 `key`、所需材料 `items`、附加参数 `params`。
- **配方组 (FormulaGroup)**：一组相关配方的集合，支持组内匹配。
- **配方管理器 (FormulaManage)**：按 `tag` 管理多个配方组。
- **材料项**：`{ key = 物品id, num = 数量 }`，`key` 也可以是多个物品 id 的 table（表示任一即可）。
- **模糊匹配**：根据输入材料列出所有可合成的配方及可合成次数。
- **唯一匹配**：输入材料必须完全匹配某配方的全部材料。

## 常用 API

### 配方

```lua
local Formula = require "quick.Formula.formula"

local formula = Formula.new()

-- 合并物品（将成对的物品 id 和数量合并为材料表）
local items = Formula.MergeItem(101, 2, 102, 1)

-- 添加配方
formula:Add(resultItemId, items, { name = "配方1" })

-- 移除/清空配方
formula:Remove(resultItemId)
formula:Clear()

-- 查询配方
local list = formula:Get(resultItemId)
local list = formula:Find(materialItemId)

-- 匹配
local result = formula:Match(items, false) -- 模糊匹配
local result = formula:Match(items, true)  -- 完全匹配
```

### 配方组与管理器

```lua
local FormulaGroup = require "quick.Formula.FormulaGroup"
local FormulaManage = require "quick.Formula.FormulaManage"

-- 配方组
local group = FormulaGroup.new()
group:AddFormula(resultItemId, items, params)
local result = group:Match(items)
local result = group:SingleMatch(items)

-- 按 tag 管理多组配方
FormulaManage.AddFormula("forge", resultItemId, items, params)
local result = FormulaManage.Match("forge", items)
local result = FormulaManage.SingleMatch("forge", items)
FormulaManage.ClearFormula("forge")
```

## JASS 扩展

`scripts/quick/Formula/jass_ext.lua` 将合成系统暴露给 JASS，支持按组添加配方、匹配、查询可合成数量等。具体函数名请查看 `jass_ext.lua`。

## 注意事项

- `MergeItem` 参数为成对的 `itemId, num`，数量必须大于 0。
- 配方材料 `key` 支持单 id 或 id 数组，数组表示"其中任意一种"均可。
- `Match` 返回的是匹配结果表，包含可合成的配方及可合成次数。
- `SingleMatch` 适合一键合成场景，要求材料完全对应一个配方。
- 合成消耗和实际给予物品需要业务层在匹配成功后自行处理，Formula 只负责匹配逻辑。
