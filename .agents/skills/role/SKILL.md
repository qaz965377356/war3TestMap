---
name: "role"
description: "提供玩家主角色（主控单位）的获取与设置指导。当用户需要记录每个玩家当前控制的核心单位、或实现英雄/主角切换时调用。"
---

# role - 角色管理

本 Skill 基于 `scripts/quick/role/module.lua`，提供最轻量的玩家主角色映射表。每个玩家对应一个主控单位，常用于英雄图、RPG 主角等场景。

## 触发时机

- 需要为每个玩家绑定一个主控单位时。
- 需要在选人、转职、重生等流程中切换玩家主角色时。
- 需要通过玩家快速获取其当前英雄/主角单位时。
- 需要从 JASS 扩展中读取玩家主角色时。

## 常用 API

```lua
local Role = require "quick.role.module"

-- 设置玩家主角色
Role.Set(player, unit)

-- 获取玩家主角色
local unit = Role.Get(player)
```

## JASS 扩展

`scripts/quick/role/jass_ext.lua` 提供的扩展函数：

| 函数 | 说明 |
|------|------|
| `XMFWSetRole(player, unit)` | 设置玩家主角色 |
| `XMFWGetRole(player)` | 获取玩家主角色 |

## 注意事项

- 该模块仅维护一个 `player -> unit` 的映射表，不做任何生命周期管理。
- 设置前建议先移除旧单位的关联状态，避免主角切换后旧单位仍被视为角色。
- 主角色单位被销毁时，不会自动清空映射，需要业务层在死亡/移除事件中手动 `Role.Set(player, nil)`。
- 适合与 `select_character` 或 `unit_event` 模块配合，实现完整的角色生命周期。
