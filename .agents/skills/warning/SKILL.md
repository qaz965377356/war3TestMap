---
name: "warning"
description: "提供 War3 警戒圈特效（预警圈）的使用指导。当用户需要创建圆形、矩形、扇形等地面预警范围，或需要预警范围跟随单位移动时调用。"
---

# warning - 警戒圈系统

本 Skill 基于 `scripts/quick/warning/`，用于在地图上创建可视化的警戒范围特效，常见于 BOSS 技能前摇、范围伤害预警、扇形攻击提示等场景。支持圆形、矩形、扇形三种形状，每种形状都有固定坐标和跟随单位两种版本。

## 触发时机

- 用户需要显示圆形范围预警时（如 AOE 伤害范围）。
- 用户需要显示矩形长条预警时（如直线技能）。
- 用户需要显示扇形范围预警时（如锥形攻击）。
- 用户需要预警范围跟随单位移动并实时刷新位置时。
- 用户需要技能前摇延迟后再显示预警动画时。

## 核心概念

- **预警特效**：本质是特殊模型特效（`warning_circle.mdx`、`warning_rectangle.mdx`、`warning_sector1.mdx`），通过缩放、旋转、着色形成警戒圈。
- **跟随模式**：每 0.03 秒刷新一次特效位置/朝向，单位死亡或特效销毁时自动清理。
- **延迟显示**：`delay` 参数可先让特效静止（动画速度为 0），延迟结束后再开始播放完整动画。
- **扇形模型复用**：扇形通过修改模型顶点并配合 20 个缓存别名避免同一帧多次创建相同模型导致重叠。

## 常用 API

### 圆形警戒圈

```lua
local Warning = require "quick.warning.module"

-- 固定位置圆形预警
local eff = Warning.CreateRange(
    x, y,        -- 中心坐标
    radius,      -- 半径
    height,      -- 离地高度
    r, g, b,     -- 颜色 RGB(0-255)
    time,        -- 动画/存在时间(秒)
    delay        -- 延迟显示时间(秒)，0 表示立即播放
)

-- 跟随单位的圆形预警
local eff = Warning.CreateRangeToUnit(
    unit,        -- 跟随的单位
    radius, height,
    r, g, b,
    time, delay
)
```

### 矩形警戒圈

```lua
-- 固定位置矩形预警
local eff = Warning.CreateRect(
    x, y,        -- 起点坐标（矩形中心）
    angle,       -- 朝向角度（度）
    distance,    -- 矩形长度
    width,       -- 矩形宽度
    height,      -- 离地高度
    r, g, b,
    time, delay
)

-- 跟随单位的矩形预警（朝向始终与单位朝向一致）
local eff = Warning.CreateRectToUnit(
    unit,
    distance, width, height,
    r, g, b,
    time, delay
)
```

### 扇形警戒圈

```lua
-- 固定位置扇形预警
local eff = Warning.CreateSector(
    x, y,        -- 中心坐标
    radius,      -- 半径
    angle,       -- 朝向角度（度）
    width,       -- 扇形夹角（度）
    height,
    r, g, b,
    time, delay
)

-- 跟随单位的扇形预警（朝向始终与单位朝向一致）
local eff = Warning.CreateSectorToUnit(
    unit,
    radius, width, height,
    r, g, b,
    time, delay
)
```

## 参数说明

| 参数 | 类型 | 说明 |
|------|------|------|
| x, y | number | 地面坐标 |
| unit | unit | 跟随的单位句柄 |
| radius | number | 圆形/扇形半径 |
| distance | number | 矩形长度 |
| width | number | 矩形宽度 / 扇形夹角 |
| angle | number | 固定位置的朝向角度（度） |
| height | number | 特效离地高度 |
| r, g, b | integer | 颜色 RGB，0-255 |
| time | number | 动画持续/存在时间（秒） |
| delay | number | 延迟显示时间（秒），0 表示立即播放 |

## JASS 扩展

`require "quick.warning.jass_ext"` 后可从 JASS 调用：

| JASS 函数 | 说明 |
|-----------|------|
| `XMFWWarningCreateRange` | 创建固定位置圆形预警 |
| `XMFWWarningCreateRangeToUnit` | 创建跟随单位圆形预警 |
| `XMFWWarningCreateRect` | 创建固定位置矩形预警 |
| `XMFWWarningCreateRectToUnit` | 创建跟随单位矩形预警 |
| `XMFWWarningCreateSector` | 创建固定位置扇形预警 |
| `XMFWWarningCreateSectorToUnit` | 创建跟随单位扇形预警 |

## 注意事项

1. 预警特效在 `time` 结束或单位死亡后会自动销毁，不需要手动 `DestroyEffect`。
2. `delay > 0` 时，特效会先静止在首帧，延迟结束后才开始播放 `time` 长度的动画。
3. 跟随单位版本使用 0.03 秒定时器持续刷新位置，单位销毁或离开地图时会自动清理。
4. 扇形预警通过修改模型顶点实现，`width` 为扇形夹角，过大可能失真。
5. 创建大量预警时建议控制数量，避免过多 `Timer` 和特效造成性能问题。
6. 若需要自定义形状，可仿照 `CreateSector` 使用 `lapi.SetWidgetModelVertexPoss` 修改模型顶点。
