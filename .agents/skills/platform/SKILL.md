---
name: "platform"
description: "提供平台相关能力（VIP、地图等级、商城道具、游戏时长、房间状态）的 JASS 扩展指导。当用户需要从 JASS 查询玩家平台信息、操作商城道具、或提交游戏结果时调用。"
---

# platform - 平台接口

本 Skill 基于 `scripts/framework/platform/`，主要面向 JASS 侧提供平台能力封装。Lua 侧可直接使用 `framework.platform` 模块，JASS 侧通过 `Platform.Code` 注册的扩展函数调用。

## 触发时机

- 需要判断玩家是否为平台 VIP 时。
- 需要获取玩家地图等级或累计游戏时长时。
- 需要查询/消耗玩家拥有的商城道具时。
- 需要打开商城页面或快速购买道具时。
- 需要设置房间显示状态（如排行榜数据）时。
- 需要提交游戏结果给平台时。

## 核心概念

- **Platform 模块**：`framework.platform` 是 Lua 侧直接访问平台能力的入口。
- **`Platform.Code`**：JASS 扩展函数注册表，所有平台相关的 JASS 扩展都挂载于此。
- **商城道具 key**：平台配置的道具标识符，用于查询、消耗、购买。
- **地图配置 key**：地图在平台后台配置的自定义参数 key。

## JASS 扩展 API

`scripts/framework/platform/jass_ext.lua` 提供的扩展函数：

| 函数 | 说明 |
|------|------|
| `XMIsPlatformVIP(p)` | 判断玩家是否为平台 VIP |
| `XMGetPlaySecs(p)` | 获取玩家游戏时长（秒） |
| `XMGetMapLevel(p)` | 获取玩家地图等级 |
| `XMHasMallItem(p, key)` | 判断玩家是否拥有指定商城道具 |
| `XMMallItemCount(p, key)` | 获取玩家指定商城道具数量 |
| `XMConsumeMallItem(p, key, n)` | 消耗玩家指定商城道具 n 个 |
| `XMGetMapConfig(key)` | 获取地图配置值 |
| `XMSetStat(p, key, value)` | 设置玩家房间显示状态 |
| `XMOpenMall(p, key)` | 打开商城道具页面 |
| `XMQuickBuy(p, key, n, t)` | 快速购买道具 |
| `XMCancelQuickBuy(p)` | 取消快速购买 |
| `XMCommitGameResult(p, v)` | 提交游戏结果 |

## Lua 侧 API

```lua
local Platform = require "framework.platform"

-- 判断 VIP
local isVip = Platform.IsPlatformVIP(player)

-- 获取地图等级
local level = Platform.GetMapLevel(player)

-- 查询商城道具数量
local count = Platform.MallItemCount(player, "item_key")

-- 消耗道具
local ok = Platform.ConsumeMallItem(player, "item_key", 1)

-- 打开商城
Platform.OpenMall(player, "item_key")
```

## 注意事项

- 平台相关接口依赖运行时的平台环境，本地测试或无平台接入时可能返回默认值。
- `XMGetMapConfig` 返回字符串，需要时自行转换为 number/boolean。
- 商城道具操作通常是异步或需要平台确认，结果以返回值或后续事件为准。
- `XMSetStat` 用于设置房间面板显示的数据，如玩家积分、排名等。
- 提交游戏结果 `XMCommitGameResult` 的 `v` 含义由平台定义，常见为胜负标识。
