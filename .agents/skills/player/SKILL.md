---
name: "player"
description: "提供 War3 玩家封装 QPlayer 的使用指导。当用户需要获取玩家对象、操作玩家属性、获取用户ID、或遍历玩家单位时调用。"
---

# player - 玩家系统

本 Skill 基于 `scripts/quick/player/`，提供对 War3 玩家的封装管理。`QPlayer` 继承自 `WidgetAttributes`，因此也支持属性系统的读写操作。

## 触发时机

- 用户需要获取当前玩家或其他玩家对象时。
- 用户需要读取/设置玩家属性值时。
- 用户需要获取玩家用户ID（用于存档、服务器交互）时。
- 用户需要遍历某个玩家的所有单位时。
- 用户需要从 JASS 调用 Lua 玩家属性相关函数时。

## 核心概念

- **QPlayer**：玩家封装类，每个 `player` 句柄在初始化时都会创建对应的 `QPlayer` 实例并缓存。
- **玩家 ID**：`0-15` 的整数，通过 `QPlayer:GetPlayerId()` 获取。
- **用户 ID (userid)**：平台用户唯一标识，需要在游戏初始化同步完成后才能安全获取。
- **属性操作**：`QPlayer:SetAttributeValue`、`QPlayer:GetAttributeValue`、`QPlayer:AddAttributeValue` 继承自 `WidgetAttributes`，具体用法参考 `AttributeSystem` Skill。

## 常用 API

### 获取玩家对象

```lua
local QPlayer = require "quick.player.player"

-- 通过玩家句柄获取 QPlayer
local qplayer = QPlayer.new(player)

-- 获取本地玩家
local localPlayer = QPlayer.new(xmapi.XMGetLocalPlayer())
```

### 基础信息

```lua
-- 获取玩家ID (0-15)
local id = qplayer:GetPlayerId()

-- 获取原生玩家句柄
local player = qplayer:GetPlayer()

-- 获取用户ID（需在初始化完成后调用）
local userid = qplayer:GetUserId()
```

### 遍历玩家单位

```lua
-- 获取玩家所有单位
qplayer:GetUnits()

-- 带过滤条件
qplayer:GetUnits(function(unit)
    return jass.IsUnitType(unit, jass.UNIT_TYPE_HERO)
end)
```

### 玩家属性

```lua
-- 设置/读取/增加玩家属性（同 AttributeSystem）
qplayer:SetAttributeValue("金币", 100)
local gold = qplayer:GetAttributeValue("金币")
qplayer:AddAttributeValue("金币", 50)
```

## JASS 扩展

`scripts/quick/player/jass_ext.lua` 暴露了以下 JASS 可调用函数：

| JASS 函数 | 说明 |
|-----------|------|
| `XMGetUserID` | 获取玩家用户ID |
| `XMFWPlayerGetName` | 获取玩家名称（参数：player, 是否原始名称） |
| `XMFWPlayerSetAttribute` | 设置玩家属性 |
| `XMFWPlayerGetAttribute` | 获取玩家属性（返回 number） |
| `XMFWPlayerGetAttributeBN` | 获取玩家属性（返回大数） |
| `XMFWPlayerAddAttribute` | 增加玩家属性 |
| `XMFWPlayerModifyAttribute` | 修改玩家属性（1=增加，2=减少，其他=设置） |

## 注意事项

1. `QPlayer.new(player)` 返回缓存实例，不会重复创建。
2. `GetUserId()` 在游戏初始化同步完成前调用会报错，提示"调用获取id过早"。
3. 在 11 平台等特殊环境下，userid 通过同步数据 `XM_SET_ID` 同步给其他玩家，因此非本地玩家也可能延迟获得 userid。
4. `GetUnits` 内部使用 `JassHelper.GroupEnumUnitsOfPlayer`，传入 `nil` 表示不过滤。
5. 玩家属性操作与单位属性操作共用 `WidgetAttributes` 接口，具体属性需在属性表中配置。
