---
name: "camera"
description: "提供 War3 摄像机控制与电影滤镜的使用指导。当用户需要锁定镜头、切换顶视角、移动摄像机、或播放过场滤镜效果时调用。"
---

# camera - 摄像机/镜头系统

本 Skill 基于 `scripts/quick/camera/`，提供 War3 摄像机控制与电影滤镜效果。包含 `Camera`（摄像机控制）和 `Cinematic`（电影滤镜）两个模块。

## 触发时机

- 用户需要锁定/解锁玩家摄像机到指定角度和位置时。
- 用户需要切换为顶视角并支持滚轮缩放时。
- 用户需要将摄像机平滑移动到某坐标或单位时。
- 用户需要播放电影滤镜淡入淡出效果时。
- 用户需要从 JASS 控制摄像机或电影滤镜时。

## 核心概念

- **Camera**：封装了 War3 摄像机字段（位置、旋转、俯仰、目标距离、Z 偏移）。
- **锁定摄像机**：每帧强制设置摄像机参数，优先级最高，会覆盖其他摄像机模式。
- **顶视角**：固定俯仰角，通过滚轮调整目标距离，实现俯视缩放效果。
- **Cinematic**：电影滤镜，用于过场动画、转场、屏幕闪烁等效果。
- **本地玩家**：所有摄像机操作只对本地玩家生效，非本地玩家直接返回。

## Camera 常用 API

### 默认视角

```lua
local Camera = require "quick.camera.module"

-- 恢复默认摄像机控制
Camera.Default(player)
```

### 锁定摄像机

```lua
-- 将摄像机锁定到指定坐标和角度
Camera.Lock(
    player,
    x, y,           -- 目标坐标
    height,         -- Z 轴偏移
    distance,       -- 目标距离
    x_angle,        -- 旋转角度（度）
    y_angle,        -- 俯仰角度（度）
    t               -- 过渡时间（秒）
)

-- 解锁
Camera.UnLock(player)
```

### 顶视角

```lua
-- 开启顶视角
-- near: 最小距离级别
-- far: 最大距离级别
-- step: 每级距离
-- xangle: 俯仰角度（度）
Camera.TopView(player, 3, 12, 200, 90)

-- 调整顶视角级别
Camera.AdjustTopView(player, 6)

-- 获取当前级别
local level = Camera.GetTopViewLevel()
```

### 移动摄像机

```lua
-- 平滑移动到坐标
Camera.Move(player, x, y, duration)

-- 平滑移动到单位位置
Camera.MoveToUnit(player, unit, duration)
```

## Cinematic 电影滤镜

```lua
local Cinematic = require "quick.camera.cinematic"

-- 播放通用电影滤镜
Cinematic.CinematicFilterGeneric(
    duration,                       -- 持续时间（秒）
    Cinematic.BlendMode.BlendModeBlend,
    "ReplaceableTextures\\CameraMasks\\Black_mask.blp",
    0, 0, 0, 100,                   -- 开始颜色 RGB + 透明度（0-100）
    0, 0, 0, 0                      -- 结束颜色 RGB + 透明度（0-100）
)
```

### 混合模式

```lua
Cinematic.BlendMode = {
    BlendModeNone = 0,
    BlendModeBlend = 1,
    BlendModeAdditive = 2,
    BlendModeModulate = 3,
    BlendModeModulate2x = 4,
    BlendModeKeyAlpha = 5,
}
```

## JASS 扩展

`require "quick.camera.jass_ext"` 后可从 JASS 调用：

| JASS 函数 | 说明 |
|-----------|------|
| `XMFWCameraSetTopMode` | 设置顶视角 |
| `XMFWCameraAdjustTopView` | 调整顶视角级别 |
| `XMFWCameraGetTopView` | 获取顶视角级别 |
| `XMFWCameraLock` | 使用 CameraSetup 锁定摄像机 |
| `XMFWCameraUnLock` | 解锁摄像机 |
| `XMFWCameraMoveToUnit` | 摄像机移动到单位 |
| `XMFWCinematicFilterGeneric` | 播放电影滤镜 |

## 注意事项

1. 所有摄像机操作只对 `XMGetLocalPlayer()` 生效，传入其他玩家会直接返回。
2. `Lock` 的优先级高于 `TopView`，锁定期间顶视角控制无效。
3. 顶视角使用鼠标滚轮调整距离，滚轮事件只在鼠标不悬停在 UI 上时生效。
4. 电影滤镜会中断上一次未完成的滤镜效果，新的滤镜会自动取消旧的计时器。
5. 滤镜颜色参数为 0-100 的百分比，内部会转换为 0-255。
6. 摄像机移动使用同步定时器，电影滤镜使用异步定时器。
