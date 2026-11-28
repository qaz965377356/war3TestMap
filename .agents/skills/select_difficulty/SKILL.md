---
name: "select_difficulty"
description: "提供难度选择界面的场景、难度、存档限制与回调管理指导。当用户需要实现开局选难度、多难度切换、根据存档解锁难度时调用。"
---

# select_difficulty - 选择难度系统

本 Skill 基于 `scripts/quick/select_difficulty/module.lua`，提供难度选择界面管理。支持多场景配置、难度解锁条件、超时处理以及同步命令回调。

## 触发时机

- 需要实现开局选择游戏难度时。
- 需要按场景分组管理多个难度，并支持场景切换时。
- 需要根据存档解锁条件限制可选难度时。
- 需要监听玩家选择难度、场景加载、超时等事件时。

## 核心概念

- **场景 (Scene)**：一个独立的选难度界面，包含 UI 文件、计时器 UI 路径和难度列表。
- **难度 (Difficulty)**：每个难度有 ID、UI 元素路径和存档要求。
- **切换场景**：选择场景后进入下一个场景的过渡 UI，同样可配置存档要求。
- **存档要求**：难度或切换场景可配置需要满足的存档 key，未满足时按钮不可用。
- **超时**：可设置选难度倒计时，超时后自动触发 `_outtime_fn`。
- **同步命令**：玩家确认难度后通过 `_选择难度` 命令同步给所有玩家。

## 常用 API

```lua
local SelectDifficulty = require "quick.select_difficulty.module"

-- 添加场景
SelectDifficulty.AddScene(name, uifile, timerui)

-- 添加难度
SelectDifficulty.AddDifficulty(scenename, id, fui, archive)

-- 添加切换场景
SelectDifficulty.AddLoadScene(scenename, nextscene, fui, archive)

-- 加载模块并显示指定场景
SelectDifficulty.LoadModule(scenename, waitui, waittimer, timeout)

-- 获取当前场景/难度
local scene = SelectDifficulty.GetCurScene()
local difficulty = SelectDifficulty.GetCurDifficulty()

-- 设置回调
SelectDifficulty.SetSelectScene_Callback(function(scene)
    -- 场景加载后（异步）
end)
SelectDifficulty.SetSelectDifficulty_Callback(function(player)
    -- 玩家选择难度后（同步）
end)
SelectDifficulty.SetOuttime_Callback(function()
    -- 超时后
end)
```

## 注意事项

- 非主机玩家会显示 `waitui` 等待界面，主机玩家才进入实际选难度界面。
- 难度按钮点击时会检查 `archive` 中的存档 key，未满足则按钮不可用。
- 选择难度后会发送同步命令 `_选择难度`，业务层可通过 `Command.Add("_选择难度", fn)` 监听。
- 确认选择后会销毁选人 UI 并清理资源。
- 超时事件会清理所有场景资源，建议在 `_outtime_fn` 中处理默认难度或强退逻辑。
