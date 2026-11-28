---
name: "jass_lightning_natives"
description: "提供 War3 JASS 闪电效果（lightning）相关原生函数参考。当用户需要创建、移动、销毁闪电效果时调用。"
---

# JASS 闪电效果原生 API

本 Skill 基于 `thirdparty/jass/common.lua`，整理 JASS 原生 API 中与本模块相关的类型、常量与函数。

> **注意**：框架 API 优先级为 `xmapi` > `lapi` > `jass`。仅在高级封装不满足需求时，才直接调用 JASS 原生函数。

## 相关类型

- `lightning` - 闪电效果类型

## 常用 API

| 名称 | 签名 / 类型 | 说明 |
|------|----------|------|
| `AddLightning` | `fun(codeName:string,checkVisibility:boolean,x1:number,y1:number,x2:number,y2:number):lightning` | 新建闪电效果 |
| `AddLightningEx` | `fun(codeName:string,checkVisibility:boolean,x1:number,y1:number,z1:number,x2:number,y2:number,z2:number):lightning` | 新建闪电效果(指定Z轴) |
| `DestroyLightning` | `fun(whichBolt:lightning):boolean` | 销毁闪电 |
| `GetLightningColorA` | `fun(whichBolt:lightning):number` | 获取闪电颜色A |
| `GetLightningColorB` | `fun(whichBolt:lightning):number` | 获取闪电颜色B |
| `GetLightningColorG` | `fun(whichBolt:lightning):number` | 获取闪电颜色G |
| `GetLightningColorR` | `fun(whichBolt:lightning):number` | 获取闪电颜色R |
| `MoveLightning` | `fun(whichBolt:lightning,checkVisibility:boolean,x1:number,y1:number,x2:number,y2:number):boolean` | 移动闪电 |
| `MoveLightningEx` | `fun(whichBolt:lightning,checkVisibility:boolean,x1:number,y1:number,z1:number,x2:number,y2:number,z2:number):boolean` | 移动闪电效果(指定坐标) |

## 使用示例

```lua
-- 直接调用 JASS 原生函数（示例）
local lt = JASS.AddLightning('CLPB', false, 0, 0, 500, 500)
JASS.DestroyLightning(lt)
```

