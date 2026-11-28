---
name: "jass_texttag_natives"
description: "提供 War3 JASS 漂浮字（texttag）相关原生函数参考。当用户需要创建、修改、销毁漂浮文字时调用。"
---

# JASS 漂浮字原生 API

本 Skill 基于 `thirdparty/jass/common.lua`，整理 JASS 原生 API 中与本模块相关的类型、常量与函数。

> **注意**：框架 API 优先级为 `xmapi` > `lapi` > `jass`。仅在高级封装不满足需求时，才直接调用 JASS 原生函数。

## 相关类型

- `texttag` - 文本标签类型

## 常用 API

| 名称 | 签名 / 类型 | 说明 |
|------|----------|------|
| `CreateTextTag` | `fun():texttag` | 新建漂浮文字 |
| `DestroyTextTag` | `fun(t:texttag)` | 销毁漂浮文字 |
| `SetTextTagAge` | `fun(t:texttag,age:number)` | 设置漂浮文字年龄 |
| `SetTextTagColor` | `fun(t:texttag,red:integer,green:integer,blue:integer,alpha:integer)` | 改变颜色 |
| `SetTextTagFadepoint` | `fun(t:texttag,fadepoint:number)` | 设置漂浮文字淡出点 |
| `SetTextTagLifespan` | `fun(t:texttag,lifespan:number)` | 设置漂浮文字生命期 |
| `SetTextTagPermanent` | `fun(t:texttag,flag:boolean)` | 设置漂浮文字永久 |
| `SetTextTagPos` | `fun(t:texttag,x:number,y:number,heightOffset:number)` | 改变位置(坐标) |
| `SetTextTagPosUnit` | `fun(t:texttag,whichUnit:unit,heightOffset:number)` | 设置漂浮文字位置(单位) |
| `SetTextTagSuspended` | `fun(t:texttag,flag:boolean)` | 设置漂浮文字暂停 |
| `SetTextTagText` | `fun(t:texttag,s:string,height:number)` | 改变文字内容 |
| `SetTextTagVelocity` | `fun(t:texttag,xvel:number,yvel:number)` | 设置速率 |
| `SetTextTagVisibility` | `fun(t:texttag,flag:boolean)` | 显示/隐藏 (所有玩家) |

## 使用示例

```lua
-- 直接调用 JASS 原生函数（示例）
local tt = JASS.CreateTextTag()
JASS.SetTextTagText(tt, 'Hello', 0.024)
JASS.SetTextTagPos(tt, 0, 0, 50)
```

