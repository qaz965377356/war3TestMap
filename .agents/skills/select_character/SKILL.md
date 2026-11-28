---
name: "select_character"
description: "提供角色选择界面的场景、人物、模型预览与选择回调的管理指导。当用户需要实现选人/选英雄界面、多场景切换、存档限制选人时调用。"
---

# select_character - 选择人物系统

本 Skill 基于 `scripts/quick/select_character/module.lua`，提供角色选择界面管理。支持多场景配置、UI 人物与地图人物、模型预览、存档限制、超时处理以及 JASS 扩展。

## 触发时机

- 需要实现开局选人、英雄选择、角色创建界面时。
- 需要按场景分组管理多个角色，并支持场景切换时。
- 需要显示选中角色的模型预览和介绍文本时。
- 需要根据存档解锁条件限制可选角色时。
- 需要监听玩家选择、预选、超时等事件时。

## 核心概念

- **场景 (Scene)**：一个独立的选人界面，包含 UI、计时器 UI、模型 UI、信息 UI、选择按钮 UI 和摄像机。
- **UI 人物**：通过 FUI 路径配置的角色选项，点击后触发查询。
- **地图人物**：在地图区域中放置的可选单位，双击即可选择。
- **切换场景**：选择场景后进入下一个场景的过渡 UI。
- **存档要求**：角色或切换场景可配置需要满足的存档 key，未满足时不可选。
- **超时**：可设置选人倒计时，超时后自动触发 `_outtime_fn`。

## 常用 API

```lua
local SelectCharacter = require "quick.select_character.module"

-- 添加场景
SelectCharacter.AddScene(name, ui, timerui, modelui, infoui, selectui, camera)

-- 添加切换场景
SelectCharacter.AddLoadScene(scenename, nextscene, fui, archive)

-- 添加 UI 人物
SelectCharacter.AddUICharacter(scenename, id, fui, camera, archive)

-- 添加地图人物（在指定区域创建预览单位）
SelectCharacter.AddMapCharacter(scenename, rect, id, face, archive)

-- 加载模块并显示指定场景
SelectCharacter.LoadModule(scenename, timeout)

-- 获取当前场景/选中人物
local scene = SelectCharacter.GetCurScene()
local character = SelectCharacter.GetCurCharacter()

-- 确认选择（同步）
SelectCharacter.SelectCharacter()

-- 设置回调
SelectCharacter.SetSelectScene_Callback(function(scene)
    -- 场景加载后（异步）
end)
SelectCharacter.SetQueryCharacter_Callback(function(character)
    -- 查询/高亮人物时（异步）
end)
SelectCharacter.SetPreSelectCharacter_Callback(function(player)
    -- 点击选择按钮/双击人物时（同步）
end)
```

## JASS 扩展

`scripts/quick/select_character/jass_ext.lua` 将选人系统暴露给 JASS，常用函数包括：

| 函数 | 说明 |
|------|------|
| `XMFWSelectCharacterAddScene(...)` | 添加场景 |
| `XMFWSelectCharacterAddLoadScene(...)` | 添加切换场景 |
| `XMFWSelectCharacterAddUICharacter(...)` | 添加 UI 人物 |
| `XMFWSelectCharacterAddMapCharacter(...)` | 添加地图人物 |
| `XMFWSelectCharacterLoadModule(name, time)` | 加载模块 |
| `XMFWSelectCharacterSelectCharacter()` | 确认选择 |

> 完整函数列表请查看 `jass_ext.lua`。

## 注意事项

- 选人界面基于 `UI.GameUI`，使用 `UI.LoadScene` 加载 UI 资源。
- 地图人物双击逻辑依赖 `Time.getTime()`，两次点击间隔小于 0.3 秒视为双击。
- 选择按钮点击时会检查 `_cur_character.archive` 中的存档 key，未满足则无法选择。
- `SelectCharacter.SelectCharacter()` 会发送同步命令 `_选择人物`，业务层可监听该命令执行实际创建英雄等操作。
- 确认选择后会销毁选人 UI、清理地图预览单位并解锁摄像机。
- 超时事件会清理所有场景资源，建议在 `_outtime_fn` 中处理默认选择或强退逻辑。
