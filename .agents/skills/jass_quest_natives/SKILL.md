---
name: "jass_quest_natives"
description: "提供 War3 JASS 任务（quest）与任务项相关原生函数参考。当用户需要创建任务、设置任务状态、管理任务项时调用。"
---

# JASS 任务原生 API

本 Skill 基于 `thirdparty/jass/common.lua`，整理 JASS 原生 API 中与本模块相关的类型、常量与函数。

> **注意**：框架 API 优先级为 `xmapi` > `lapi` > `jass`。仅在高级封装不满足需求时，才直接调用 JASS 原生函数。

## 相关类型

- `quest` - 任务类型
- `questitem` - 任务项目类型
- `defeatcondition` - 失败条件类型

## 常用 API

| 名称 | 签名 / 类型 | 说明 |
|------|----------|------|
| `CreateDefeatCondition` | `fun():defeatcondition` | 创建失败条件 |
| `CreateQuest` | `fun():quest` | 新建任务 |
| `DefeatConditionSetDescription` | `fun(whichCondition:defeatcondition,description:string)` | 设置失败条件描述 |
| `DestroyQuest` | `fun(whichQuest:quest)` | 销毁任务 |
| `QuestCreateItem` | `fun(whichQuest:quest):questitem` | 创建任务条件 |
| `QuestItemSetCompleted` | `fun(whichQuestItem:questitem,completed:boolean)` | 设置任务条件完成 |
| `QuestItemSetDescription` | `fun(whichQuestItem:questitem,description:string)` | 设置任务条件描述 |
| `QuestSetCompleted` | `fun(whichQuest:quest,completed:boolean)` | 设置任务完成 |
| `QuestSetDescription` | `fun(whichQuest:quest,description:string)` | 设置任务描述 |
| `QuestSetDiscovered` | `fun(whichQuest:quest,discovered:boolean)` | 设置任务发现 |
| `QuestSetEnabled` | `fun(whichQuest:quest,enabled:boolean)` | 启用/禁用 任务 |
| `QuestSetFailed` | `fun(whichQuest:quest,failed:boolean)` | 设置任务失败 |
| `QuestSetIconPath` | `fun(whichQuest:quest,iconPath:string)` | 设置任务图标路径 |
| `QuestSetRequired` | `fun(whichQuest:quest,required:boolean)` | 设置任务必须 |
| `QuestSetTitle` | `fun(whichQuest:quest,title:string)` | 设置任务标题 |

## 使用示例

```lua
-- 直接调用 JASS 原生函数（示例）
local q = JASS.CreateQuest()
JASS.QuestSetTitle(q, 'Main Quest')
JASS.QuestSetDescription(q, 'Defeat the boss')
JASS.QuestSetEnabled(q, true)
```

