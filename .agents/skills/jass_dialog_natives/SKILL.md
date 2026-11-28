---
name: "jass_dialog_natives"
description: "提供 War3 JASS 对话框（dialog）与按钮相关原生函数参考。当用户需要创建对话框、添加按钮、处理对话框事件时调用。"
---

# JASS 对话框原生 API

本 Skill 基于 `thirdparty/jass/common.lua`，整理 JASS 原生 API 中与本模块相关的类型、常量与函数。

> **注意**：框架 API 优先级为 `xmapi` > `lapi` > `jass`。仅在高级封装不满足需求时，才直接调用 JASS 原生函数。

## 相关类型

- `dialogevent` - 对话框事件类型
- `dialog` - 对话框类型
- `button` - 按钮类型

## 常用 API

| 名称 | 签名 / 类型 | 说明 |
|------|----------|------|
| `DialogAddButton` | `fun(whichDialog:dialog,buttonText:string,hotkey:integer):button` | 添加对话框按钮 |
| `DialogAddQuitButton` | `fun(whichDialog:dialog,doScoreScreen:boolean,buttonText:string,hotkey:integer):button` | 添加退出游戏按钮 |
| `DialogClear` | `fun(whichDialog:dialog)` | 清除对话框 |
| `DialogCreate` | `fun():dialog` | 新建对话框 |
| `DialogDestroy` | `fun(whichDialog:dialog)` | 删除 |
| `DialogDisplay` | `fun(whichPlayer:player,whichDialog:dialog,flag:boolean)` | 显示/隐藏 |
| `DialogSetMessage` | `fun(whichDialog:dialog,messageText:string)` | 设置对话框消息 |
| `GetClickedButton` | `fun():button` | 获取点击的按钮 |
| `GetClickedDialog` | `fun():dialog` | 获取点击的对话框 |

## 使用示例

```lua
-- 直接调用 JASS 原生函数（示例）
local dlg = JASS.DialogCreate()
JASS.DialogSetMessage(dlg, 'Choose one')
JASS.DialogAddButton(dlg, 'OK', 0)
JASS.DialogDisplay(JASS.Player(0), dlg, true)
```

