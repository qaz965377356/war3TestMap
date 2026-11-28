---
name: "jass_terrain_image_natives"
description: "提供 War3 JASS 地面纹理变化（ubersplat）与图像（image）相关原生函数参考。当用户需要创建、显示/隐藏地面纹理或图像时调用。"
---

# JASS 地面纹理与图像原生 API

本 Skill 基于 `thirdparty/jass/common.lua`，整理 JASS 原生 API 中与本模块相关的类型、常量与函数。

> **注意**：框架 API 优先级为 `xmapi` > `lapi` > `jass`。仅在高级封装不满足需求时，才直接调用 JASS 原生函数。

## 相关类型

- `blendmode` - 混合模式类型
- `texmapflags` - 纹理映射标志类型
- `image` - 图像类型
- `ubersplat` - 贴花类型

## 常用 API

| 名称 | 签名 / 类型 | 说明 |
|------|----------|------|
| `CreateImage` | `fun(file:string,sizeX:number,sizeY:number,sizeZ:number,posX:number,posY:number,posZ:number,originX:number,originY:number,originZ:number,imageType:integer):image` | 新建图像 |
| `CreateUbersplat` | `fun(x:number,y:number,name:string,red:integer,green:integer,blue:integer,alpha:integer,forcePaused:boolean,noBirthTime:boolean):ubersplat` | 新建地面纹理变化 |
| `DestroyImage` | `fun(whichImage:image)` | 删除图像 |
| `DestroyUbersplat` | `fun(whichSplat:ubersplat)` | 删除地面纹理 |
| `SetImageAboveWater` | `fun(whichImage:image,flag:boolean,useWaterAlpha:boolean)` | 改变图像水上状态 |
| `SetImageColor` | `fun(whichImage:image,red:integer,green:integer,blue:integer,alpha:integer)` | 改变图像颜色 |
| `SetImageConstantHeight` | `fun(whichImage:image,flag:boolean,height:number)` | 改变图像高度 |
| `SetImagePosition` | `fun(whichImage:image,x:number,y:number,z:number)` | 改变图像位置(指定坐标) |
| `SetImageRender` | `fun(whichImage:image,flag:boolean)` | 改变图像着色状态 |
| `SetImageRenderAlways` | `fun(whichImage:image,flag:boolean)` | 改变图像永久着色状态 |
| `SetImageType` | `fun(whichImage:image,imageType:integer)` | 改变图像类型 |
| `ShowImage` | `fun(whichImage:image,flag:boolean)` | 显示/隐藏 |
| `ShowUbersplat` | `fun(whichSplat:ubersplat,flag:boolean)` | 显示/隐藏 地面纹理变化 |

## 使用示例

```lua
-- 直接调用 JASS 原生函数（示例）
local ub = JASS.CreateUbersplat(0, 0, 'GTC1', 255, 255, 255, 255, false, false)
JASS.ShowUbersplat(ub, true)
```

