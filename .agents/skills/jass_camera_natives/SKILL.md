---
name: "jass_camera_natives"
description: "提供 War3 JASS 镜头字段、镜头设置相关原生函数与常量参考。当用户需要直接操作原生镜头、镜头边界、镜头字段时调用。"
---

# JASS 镜头原生 API

本 Skill 基于 `thirdparty/jass/common.lua`，整理 JASS 原生 API 中与本模块相关的类型、常量与函数。

> **注意**：框架 API 优先级为 `xmapi` > `lapi` > `jass`。仅在高级封装不满足需求时，才直接调用 JASS 原生函数。

## 相关类型

- `camerafield` - 镜头字段类型
- `camerasetup` - 镜头设置类型

## 常用 API

| 名称 | 签名 / 类型 | 说明 |
|------|----------|------|
| `CAMERA_FIELD_ANGLE_OF_ATTACK` | `camerafield` | _ConvertCameraField(2) |
| `CAMERA_FIELD_FARZ` | `camerafield` | _ConvertCameraField(1) |
| `CAMERA_FIELD_FIELD_OF_VIEW` | `camerafield` | _ConvertCameraField(3) |
| `CAMERA_FIELD_LOCAL_PITCH` | `camerafield` | _ConvertCameraField(8) |
| `CAMERA_FIELD_LOCAL_ROLL` | `camerafield` | _ConvertCameraField(10) |
| `CAMERA_FIELD_LOCAL_YAW` | `camerafield` | _ConvertCameraField(9) |
| `CAMERA_FIELD_NEARZ` | `camerafield` | _ConvertCameraField(7) |
| `CAMERA_FIELD_ROLL` | `camerafield` | _ConvertCameraField(4) |
| `CAMERA_FIELD_ROTATION` | `camerafield` | _ConvertCameraField(5) |
| `CAMERA_FIELD_TARGET_DISTANCE` | `camerafield` | _ConvertCameraField(0) |
| `CAMERA_FIELD_ZOFFSET` | `camerafield` | _ConvertCameraField(6) |
| `CAMERA_MARGIN_BOTTOM` | `integer` | _3 |
| `CAMERA_MARGIN_LEFT` | `integer` | _0 |
| `CAMERA_MARGIN_RIGHT` | `integer` | _1 |
| `CAMERA_MARGIN_TOP` | `integer` | _2 |
| `CameraSetSmoothingFactor` | `fun(factor:number)` | 设置相机平滑因子 |
| `CameraSetSourceNoise` | `fun(mag:number,velocity:number)` | 设置相机源噪音 |
| `CameraSetSourceNoiseEx` | `fun(mag:number,velocity:number,vertOnly:boolean)` | 摇晃镜头源(所有玩家) |
| `CameraSetTargetNoise` | `fun(mag:number,velocity:number)` | 设置相机目标噪音 |
| `CameraSetTargetNoiseEx` | `fun(mag:number,velocity:number,vertOnly:boolean)` | 摇晃镜头目标(所有玩家) |
| `CameraSetupApply` | `fun(whichSetup:camerasetup,doPan:boolean,panTimed:boolean)` | 应用相机设置 |
| `CameraSetupApplyForceDuration` | `fun(whichSetup:camerasetup,doPan:boolean,forceDuration:number)` | 应用镜头(所有玩家)(限时) |
| `CameraSetupApplyForceDurationWithZ` | `fun(whichSetup:camerasetup,zDestOffset:number,forceDuration:number)` | 应用相机设置强制持续时间(带Z) |
| `CameraSetupApplyWithZ` | `fun(whichSetup:camerasetup,zDestOffset:number)` | 应用相机设置(带Z) |
| `CameraSetupGetDestPositionLoc` | `fun(whichSetup:camerasetup):location` | 摄象机的目标 |
| `CameraSetupGetDestPositionX` | `fun(whichSetup:camerasetup):number` | 获取相机目标X坐标 |
| `CameraSetupGetDestPositionY` | `fun(whichSetup:camerasetup):number` | 获取相机目标Y坐标 |
| `CameraSetupGetField` | `fun(whichSetup:camerasetup,whichField:camerafield):number` | 镜头属性(指定镜头) |
| `CameraSetupSetDestPosition` | `fun(whichSetup:camerasetup,x:number,y:number,duration:number)` | 相机设置目标位置 |
| `CameraSetupSetField` | `fun(whichSetup:camerasetup,whichField:camerafield,value:number,duration:number)` | 相机设置字段 |
| `ConvertCameraField` | `fun(i:integer):camerafield` | 转换镜头字段 |
| `CreateCameraSetup` | `fun():camerasetup` | 创建相机设置 |
| `GetCameraBoundMaxX` | `fun():number` | 获取镜头X最大边界 |
| `GetCameraBoundMaxY` | `fun():number` | 获取镜头Y最大边界 |
| `GetCameraBoundMinX` | `fun():number` | 获取镜头X最小边界 |
| `GetCameraBoundMinY` | `fun():number` | 获取镜头Y最小边界 |
| `GetCameraEyePositionLoc` | `fun():location` | 当前照相机的位置 |
| `GetCameraEyePositionX` | `fun():number` | 当前摄象机的位置的 X 坐标 |
| `GetCameraEyePositionY` | `fun():number` | 当前摄象机的位置的 Y 坐标 |
| `GetCameraEyePositionZ` | `fun():number` | 当前摄象机的位置的 Z 坐标 |
| `GetCameraField` | `fun(whichField:camerafield):number` | 当前摄象机的数值 |
| `GetCameraMargin` | `fun(whichMargin:integer):number` | 获取镜头边距 |
| `GetCameraTargetPositionLoc` | `fun():location` | 当前摄象机的目标 |
| `GetCameraTargetPositionX` | `fun():number` | 当前摄象机的目标的 X 坐标 |
| `GetCameraTargetPositionY` | `fun():number` | 当前摄象机的目标的 Y 坐标 |
| `GetCameraTargetPositionZ` | `fun():number` | 当前摄象机的目标的 Z 坐标 |
| `PanCameraTo` | `fun(x:number,y:number)` | 平移相机到 |
| `PanCameraToTimed` | `fun(x:number,y:number,duration:number)` | 平移镜头(所有玩家)(限时) |
| `PanCameraToTimedWithZ` | `fun(x:number,y:number,zOffsetDest:number,duration:number)` | 指定高度平移镜头(所有玩家)(限时) |
| `PanCameraToWithZ` | `fun(x:number,y:number,zOffsetDest:number)` | 平移相机到指定Z |
| `ResetToGameCamera` | `fun(duration:number)` | 重置游戏镜头(所有玩家) |
| `SetCameraBounds` | `fun(x1:number,y1:number,x2:number,y2:number,x3:number,y3:number,x4:number,y4:number)` | 设置可用镜头区域(所有玩家) |
| `SetCameraField` | `fun(whichField:camerafield,value:number,duration:number)` | 设置镜头属性(所有玩家)(限时) |
| `SetCameraOrientController` | `fun(whichUnit:unit,xoffset:number,yoffset:number)` | 锁定镜头到单位(固定镜头源)(所有玩家) |
| `SetCameraPosition` | `fun(x:number,y:number)` | 设置相机位置 |
| `SetCameraQuickPosition` | `fun(x:number,y:number)` | 设置空格键转向点(所有玩家) |
| `SetCameraRotateMode` | `fun(x:number,y:number,radiansToSweep:number,duration:number)` | 指定点旋转镜头(所有玩家)(弧度)(限时) |
| `SetCameraTargetController` | `fun(whichUnit:unit,xoffset:number,yoffset:number,inheritOrientation:boolean)` | 锁定镜头到单位(所有玩家) |
| `StopCamera` | `fun()` | 停止播放镜头(所有玩家) |

## 使用示例

```lua
-- 直接调用 JASS 原生函数（示例）
JASS.SetCameraField(JASS.CAMERA_FIELD_TARGET_DISTANCE, 2000, 1.0)
JASS.PanCameraTo(0, 0)
```

