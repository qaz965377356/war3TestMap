---
name: "jass_weather_fog_natives"
description: "提供 War3 JASS 天气效果、迷雾状态、可见度修正器相关原生函数与常量参考。当用户需要设置天气、迷雾、可见度修正器时调用。"
---

# JASS 天气、迷雾与可见度修正器原生 API

本 Skill 基于 `thirdparty/jass/common.lua`，整理 JASS 原生 API 中与本模块相关的类型、常量与函数。

> **注意**：框架 API 优先级为 `xmapi` > `lapi` > `jass`。仅在高级封装不满足需求时，才直接调用 JASS 原生函数。

## 相关类型

- `weathereffect` - 天气效果类型
- `fogstate` - 迷雾状态类型
- `fogmodifier` - 迷雾修改器类型

## 常用 API

| 名称 | 签名 / 类型 | 说明 |
|------|----------|------|
| `AddWeatherEffect` | `fun(where:rect,effectID:integer):weathereffect` | 新建天气效果 |
| `ConvertFogState` | `fun(i:integer):fogstate` | 转换迷雾状态 |
| `CreateFogModifierRadius` | `fun(forWhichPlayer:player,whichState:fogstate,centerx:number,centerY:number,radius:number,useSharedVision:boolean,afterUnits:boolean):fogmodifier` | 新建可见度修正器(圆范围) |
| `CreateFogModifierRadiusLoc` | `fun(forWhichPlayer:player,whichState:fogstate,center:location,radius:number,useSharedVision:boolean,afterUnits:boolean):fogmodifier` | 创建迷雾修正器半径(点) |
| `CreateFogModifierRect` | `fun(forWhichPlayer:player,whichState:fogstate,where:rect,useSharedVision:boolean,afterUnits:boolean):fogmodifier` | 新建可见度修正器(矩形区域) |
| `DestroyFogModifier` | `fun(whichFogModifier:fogmodifier)` | 删除可见度修正器 |
| `EnableWeatherEffect` | `fun(whichEffect:weathereffect,enable:boolean)` | 打开/关闭天气效果 |
| `FOG_OF_WAR_FOGGED` | `fogstate` | _ConvertFogState(2) |
| `FOG_OF_WAR_MASKED` | `fogstate` | _ConvertFogState(1) |
| `FOG_OF_WAR_VISIBLE` | `fogstate` | _ConvertFogState(4) |
| `FogEnable` | `fun(enable:boolean)` | 启用/禁用 战争迷雾 |
| `FogMaskEnable` | `fun(enable:boolean)` | 启用/禁用黑色阴影 |
| `FogModifierStart` | `fun(whichFogModifier:fogmodifier)` | 允许可见度修正器 |
| `FogModifierStop` | `fun(whichFogModifier:fogmodifier)` | 禁止可见度修正器 |
| `RemoveWeatherEffect` | `fun(whichEffect:weathereffect)` | 移除天气效果 |
| `ResetTerrainFog` | `fun()` | 重置地形迷雾 |
| `SetTerrainFog` | `fun(a:number,b:number,c:number,d:number,e:number)` | 设置地形迷雾 |
| `SetTerrainFogEx` | `fun(style:integer,zstart:number,zend:number,density:number,red:number,green:number,blue:number)` | 设置迷雾 |
| `SetUnitFog` | `fun(a:number,b:number,c:number,d:number,e:number)` | 设置单位迷雾 |

## 使用示例

```lua
-- 直接调用 JASS 原生函数（示例）
local w = JASS.AddWeatherEffect(JASS.GetWorldBounds(), JASS.FourCC('RAhr'))
JASS.EnableWeatherEffect(w, true)
```

