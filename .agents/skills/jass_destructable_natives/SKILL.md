---
name: "jass_destructable_natives"
description: "提供 War3 JASS 可破坏物（destructable）相关原生函数与常量参考。当用户需要直接创建、查询、销毁、显示/隐藏可破坏物时调用。"
---

# JASS 可破坏物原生 API

本 Skill 基于 `thirdparty/jass/common.lua`，整理 JASS 原生 API 中与本模块相关的类型、常量与函数。

> **注意**：框架 API 优先级为 `xmapi` > `lapi` > `jass`。仅在高级封装不满足需求时，才直接调用 JASS 原生函数。

## 相关类型

- `destructable` : widget - 可破坏物类型

## 常用 API

| 名称 | 签名 / 类型 | 说明 |
|------|----------|------|
| `CreateDestructable` | `fun(objectid:integer,x:number,y:number,face:number,scale:number,variation:integer):destructable` | 新建可破坏物 |
| `CreateDestructableZ` | `fun(objectid:integer,x:number,y:number,z:number,face:number,scale:number,variation:integer):destructable` | 新建可破坏物 |
| `DestructableRestoreLife` | `fun(d:destructable,life:number,birth:boolean)` | 复活 可毁坏物 |
| `EnumDestructablesInRect` | `fun(r:rect,filter:boolexpr?,actionFunc:code?)` | 选取可破坏物(矩形区域) |
| `GetDestructableLife` | `fun(d:destructable):number` | 生命值 (可毁坏物) |
| `GetDestructableMaxLife` | `fun(d:destructable):number` | 最大生命值 (可毁坏物) |
| `GetDestructableName` | `fun(d:destructable):string` | 可毁坏物的名字 |
| `GetDestructableOccluderHeight` | `fun(d:destructable):number` | 闭塞高度 (可毁坏物) |
| `GetDestructableTypeId` | `fun(d:destructable):integer` | 建筑的类型 |
| `GetDestructableX` | `fun(d:destructable):number` | 可破坏物所在X轴坐标 |
| `GetDestructableY` | `fun(d:destructable):number` | 可破坏物所在Y轴坐标 |
| `KillDestructable` | `fun(d:destructable)` | 杀死 可毁坏物 |
| `RemoveDestructable` | `fun(d:destructable)` | 删除 可毁坏物 |
| `SetDestructableAnimation` | `fun(d:destructable,whichAnimation:string)` | 设置可破坏物动画 |
| `SetDestructableAnimationSpeed` | `fun(d:destructable,speedFactor:number)` | 改变可破坏物动画播放速度 |
| `SetDestructableInvulnerable` | `fun(d:destructable,flag:boolean)` | 设置可破坏物无敌 |
| `SetDestructableLife` | `fun(d:destructable,life:number)` | 设置 可毁坏物 生命 (值) |
| `SetDestructableMaxLife` | `fun(d:destructable,max:number)` | 设置可破坏物最大生命值 |
| `SetDestructableOccluderHeight` | `fun(d:destructable,height:number)` | 设置闭塞高度 |
| `ShowDestructable` | `fun(d:destructable,flag:boolean)` | 显示/隐藏 |

## 使用示例

```lua
-- 直接调用 JASS 原生函数（示例）
local d = JASS.CreateDestructable(JASS.FourCC('LTcr'), 0, 0, 0, 1, 0)
JASS.SetDestructableLife(d, 500)
```

