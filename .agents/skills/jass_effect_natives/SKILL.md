---
name: "jass_effect_natives"
description: "提供 War3 JASS 特效（effect）、特效类型相关原生函数与常量参考。当用户需要直接创建、销毁、绑定特效，或查询 effect 句柄操作时调用。"
---

# JASS 特效原生 API

本 Skill 基于 `thirdparty/jass/common.lua`，整理 JASS 原生 API 中与本模块相关的类型、常量与函数。

> **注意**：框架 API 优先级为 `xmapi` > `lapi` > `jass`。仅在高级封装不满足需求时，才直接调用 JASS 原生函数。

## 相关类型

- `effect` : widget - 特效类型
- `effecttype` - 特效类型枚举

## 常用 API

| 名称 | 签名 / 类型 | 说明 |
|------|----------|------|
| `AddSpecialEffect` | `fun(modelName:string,x:number,y:number):effect` | 新建特效(创建到坐标) |
| `AddSpecialEffectLoc` | `fun(modelName:string,where:location):effect` | 新建特效(创建到点) |
| `AddSpecialEffectTarget` | `fun(modelName:string,targetWidget:widget,attachPointName:string):effect` | 新建特效(创建到单位) |
| `DestroyEffect` | `fun(whichEffect:effect)` | 销毁特效 |
| `EFFECT_TYPE_AREA_EFFECT` | `effecttype` | _ConvertEffectType(4) |
| `EFFECT_TYPE_CASTER` | `effecttype` | _ConvertEffectType(2) |
| `EFFECT_TYPE_EFFECT` | `effecttype` | _ConvertEffectType(0) |
| `EFFECT_TYPE_LIGHTNING` | `effecttype` | _ConvertEffectType(6) |
| `EFFECT_TYPE_MISSILE` | `effecttype` | _ConvertEffectType(5) |
| `EFFECT_TYPE_SPECIAL` | `effecttype` | _ConvertEffectType(3) |
| `EFFECT_TYPE_TARGET` | `effecttype` | _ConvertEffectType(1) |

## 使用示例

```lua
-- 直接调用 JASS 原生函数（示例）
local fx = JASS.AddSpecialEffect('Abilities/Spells/Human/HolyBolt/HolyBoltSpecialArt.mdl', 0, 0)
JASS.DestroyEffect(fx)
```

