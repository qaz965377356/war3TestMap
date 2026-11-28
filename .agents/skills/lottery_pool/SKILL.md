---
name: "lottery_pool"
description: "提供带权随机奖池的创建、配置、抽取与缓存管理指导。当用户需要实现掉落、抽奖、随机奖励、或按权重配置物品池时调用。"
---

# lottery_pool - 奖池系统

本 Skill 基于 `scripts/quick/lottery_pool/`，提供同步与异步两种带权随机奖池。支持按比例配置物品、缓存预生成、批量抽取、以及 JASS 扩展调用。

## 触发时机

- 需要实现怪物掉落、宝箱奖励、转盘抽奖等随机奖励时。
- 需要按权重配置不同物品的产出概率时。
- 需要保证多玩家环境下随机结果一致（同步）或仅本地随机（异步）时。
- 需要从 JASS 触发器中操作奖池时。

## 核心概念

- **配置 (`_config`)**：每个物品及其权重的列表，权重越大被抽中概率越高。
- **缓存 (`_cache`)**：将配置按权重展开成平铺列表并打乱，抽奖时从缓存中随机或顺序取出。
- **自动重置缓存**：配置变更后或缓存为空时，自动重新生成缓存。
- **同步奖池**：使用 `math.random`，所有玩家结果一致。
- **异步奖池**：使用 `math.randoma`（异步随机），仅影响本地玩家，常用于表现层随机。

## 常用 API

### 同步奖池

```lua
local LotteryPool = require "quick.lottery_pool.lottery_pool"

local pool = LotteryPool.new()

-- 添加/覆盖物品权重
pool:Add(itemId, 10)

-- 累加物品权重
pool:Add2(itemId, 5)

-- 移除物品
pool:Remove(itemId)

-- 清空奖池
pool:Clear()

-- 设置是否自动重置缓存（默认 true）
pool:SetAutoResetCache(true)

-- 抽取一个物品，remove=true 时从缓存移除
local item = pool:Next(false)

-- 批量从缓存抽取 n 个，isrepeat=false 时不重复
local items = pool:CacheExtract(3, false)
```

### 异步奖池

```lua
local LotteryPoolAsyn = require "quick.lottery_pool.lottery_pool_asyn"

local pool = LotteryPoolAsyn.new()
-- API 与同步奖池相同，但内部使用 math.randoma
```

### 奖池管理器

```lua
local Manage = require "quick.lottery_pool.lottery_pool_manage"

local mgr = LotteryPoolManage.new()

-- 创建/获取指定组名奖池
mgr:Add("drop1", itemId, 10)
local item = mgr:Next("drop1", false)
```

## JASS 扩展

`scripts/quick/lottery_pool/jass_ext.lua` 将奖池能力暴露给 JASS，常用函数包括：

| 函数 | 说明 |
|------|------|
| `XMLotteryPoolCreate(name)` | 创建同步奖池 |
| `XMLotteryPoolCreateAsyn(name)` | 创建异步奖池 |
| `XMLotteryPoolAdd(name, item, proportion)` | 添加物品权重 |
| `XMLotteryPoolRemove(name, item)` | 移除物品 |
| `XMLotteryPoolClear(name)` | 清空奖池 |
| `XMLotteryPoolNext(name, remove)` | 抽取一个物品 |
| `XMLotteryPoolCacheExtract(name, n, isrepeat)` | 批量抽取 |

> 完整函数列表请查看 `jass_ext.lua`。

## 注意事项

- 同步奖池的随机结果对所有玩家一致，适合核心掉落逻辑；异步奖池只影响本地，适合表现层。
- `Next(remove=true)` 会改变缓存内容，如果需要多次抽取不重复，请使用 `CacheExtract`。
- 权重为 0 或空奖池时，`Next` 会返回 0。
- `CacheAdd` / `CacheRemove` 直接操作缓存，不会影响配置 `_config`。
- 异步奖池在多玩家环境下不会同步，不要用于影响游戏胜负的核心随机。
