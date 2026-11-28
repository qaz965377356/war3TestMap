---
name: "upgrade_tree"
description: "提供 War3 科技树需求查询与判定的使用指导。当用户需要查询单位/科技的建造/研究前置条件、检查玩家是否满足条件、或实现科技树UI时调用。"
---

# upgrade_tree - 科技树系统

本 Skill 基于 `scripts/quick/upgrade_tree/`，用于读取 SLK 中单位与科技的 `Requires`、`Requiresamount` 字段，查询前置需求，并判断玩家当前是否满足这些需求。

## 触发时机

- 用户需要查询某个单位或科技的前置需求时。
- 用户需要判断玩家是否满足建造/研究条件时。
- 用户需要在前端展示科技树/前置需求UI时。
- 用户需要获取玩家当前已拥有的科技等级或单位数量时。

## 核心概念

- **Requires**：SLK 字段，逗号分隔的前置 ID 字符串（如 `"hcas,hlum"`）。
- **Requiresamount**：SLK 字段，逗号分隔的前置等级/数量字符串（如 `"1,1"`）。
- **科技按等级**：升级科技（upgrade）的前置需求可能按等级分 `Requires1`、`Requires2`...，以及 `Requiresamount1`、`Requiresamount2`...
- **需求类型**：需求目标可以是 `upgrade`（科技）或 `unit`（单位），模块会自动在两类 SLK 中查找。
- **当前等级计算**：
  - 科技：通过 `jass.GetPlayerTechCount(p, id, true)` 获取。
  - 单位：通过统计玩家存活单位中对应类型的数量获取。

## 常用 API

### 查询需求数量

```lua
local UpgradeTree = require "quick.upgrade_tree.upgrade_tree"

-- 获取 upgrade/unit 类型的需求数量
local count = UpgradeTree.GetRequiresCount("unit", 'hcas')

-- 获取升级科技在特定等级下的需求数量
local count = UpgradeTree.GetRequiresCount_Level('Rhan', 2)
```

### 查询需求ID与名称

```lua
-- 获取第 index 个需求的 ID
local id = UpgradeTree.GetRequiresId("unit", 'hcas', 1)
local id = UpgradeTree.GetRequiresId_Level('Rhan', 2, 1)

-- 获取第 index 个需求的名称
local name = UpgradeTree.GetRequiresName("unit", 'hcas', 1)
local name = UpgradeTree.GetRequiresName_Level('Rhan', 2, 1)
```

### 查询需求等级与当前等级

```lua
-- 需要的前置等级
local needLv = UpgradeTree.GetRequiresNeed("unit", 'hcas', 1)
local needLv = UpgradeTree.GetRequiresNeed_Level('Rhan', 2, 1)

-- 玩家当前拥有的前置等级/数量
local curLv = UpgradeTree.GetRequiresCur(player, "unit", 'hcas', 1)
local curLv = UpgradeTree.GetRequiresCur_Level(player, 'Rhan', 2, 1)
```

### 判断是否满足需求

```lua
-- 检查玩家是否满足某单位/科技的所有前置需求
local ok = UpgradeTree.RequiresComplete(player, "unit", 'hcas')

-- 只检查第 index 个需求
local ok = UpgradeTree.RequiresComplete(player, "unit", 'hcas', 1)

-- 检查升级科技在特定等级下的所有前置需求
local ok = UpgradeTree.RequiresComplete_Level(player, 'Rhan', 2)
```

### 一次性获取所有需求信息（推荐）

```lua
local list = UpgradeTree.RequiresAll("unit", 'hcas', nil, player)

-- list 中每项包含：
-- id        需求ID（整数）
-- sid       需求ID（原始字符串）
-- needLevel 需求等级
-- name      需求名称
-- curLevel  当前等级（传入 player 时才有）

for _, v in ipairs(list) do
    print(v.name, v.needLevel, v.curLevel)
end
```

## JASS 扩展

`require "quick.upgrade_tree.jass_ext"` 后可从 JASS 调用：

| JASS 函数 | 说明 |
|-----------|------|
| `XMFWUpgradeTreeGetRequiresCount` | 获取需求数量 |
| `XMFWTechGetRequiresCount` | 获取升级科技按等级需求数量 |
| `XMFWUpgradeTreeGetRequiresId` | 获取需求ID |
| `XMFWTechGetRequiresId` | 获取升级科技按等级需求ID |
| `XMFWUpgradeTreeGetRequiresName` | 获取需求名称 |
| `XMFWTechGetRequiresName` | 获取升级科技按等级需求名称 |
| `XMFWUpgradeTreeGetRequiresNeed` | 获取需求等级 |
| `XMFWTechGetRequiresNeed` | 获取升级科技按等级需求等级 |
| `XMFWUpgradeTreeGetRequiresCur` | 获取玩家当前需求等级 |
| `XMFWTechGetRequiresCur` | 获取升级科技按等级当前需求等级 |
| `XMFWUpgradeTreeGetRequiresComplete` | 判断是否满足需求 |
| `XMFWTechGetRequiresComplete` | 判断升级科技按等级是否满足需求 |

## 注意事项

1. `t` 参数只接受 `"upgrade"` 或 `"unit"`，分别对应 `slk.upgrade` 和 `slk.unit`。
2. 升级科技（upgrade）的前置需求可能按等级变化，请使用 `_Level` 后缀的接口。
3. 单位的当前等级计算会过滤掉生命值低于 `0.45` 的单位。
4. 当需求目标是单位时，`Requiresamount` 表示需要拥有的单位数量；目标是科技时表示需要研究的科技等级。
5. `RequiresAll` 一次性查询所有需求，适合用于构建科技树 UI，避免多次 SLK 查询。
6. ID 可以使用字符串（如 `"hcas"`）或整数（如 `0x68636173`），模块内部通过 `JassHelper.SToId` 转换。
