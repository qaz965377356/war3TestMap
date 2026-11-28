---
name: "missile"
description: "提供 War3 模拟投射物与滑行运动的使用指导。当用户需要创建弹道特效、让单位/特效沿路径滑行、或实现追踪弹时调用。"
---

# missile - 模拟投射物系统

本 Skill 基于 `scripts/quick/missile/`，提供特效投射物和单位/特效滑行功能。底层使用 War3 路径系统（`lapi.PathCreateBezier2`）创建贝塞尔曲线路径，并绑定特效或单位进行运动。

## 触发时机

- 用户需要创建从 A 点飞到 B 点的弹道特效时。
- 用户需要创建追踪移动目标的弹道特效时。
- 用户需要让单位朝指定方向滑行/冲锋一段距离时。
- 用户需要让特效沿路径飞行并触发回调时。
- 用户需要从 JASS 创建并管理投射物时。

## 核心概念

- **路径 (xmpath)**：由 `lapi.PathCreateBezier2` 创建的贝塞尔曲线路径，是投射物运动的核心。
- **特效投射物**：把特效模型绑定到路径上，通过不断更新路径当前时间实现飞行。
- **追踪投射物**：每帧更新路径终点为目标单位当前位置，实现追踪效果。
- **单位滑行**：把单位绑定到路径上，临时修改单位为飞行路径类型，滑行结束后恢复。
- **Tween**：路径动画缓动类型，控制速度变化曲线。
- **回调函数**：投射物到达终点或滑行结束时触发。

## 常用 API

### 创建点对点投射物

```lua
local SMissile = require "quick.missile.missile"

-- 指定起始点、目标点、中点创建投射物
local path = SMissile.CreatePoint(
    x1, y1, z1,     -- 起始坐标
    x2, y2, z2,     -- 目标坐标
    model,          -- 模型路径
    scale,          -- 模型缩放
    time,           -- 飞行时间（秒）
    x3, y3, z3,     -- 贝塞尔控制点（中点）
    tween,          -- 缓动类型
    function(path)
        -- 到达终点回调
    end
)

-- 随机中点的点对点投射物
local path = SMissile.CreatePoint2(
    x1, y1, z1, x2, y2, z2,
    model, scale,
    distance,       -- 中点随机范围
    time, tween,
    fn
)
```

### 创建追踪投射物

```lua
-- 从发射单位追踪目标单位
local path = SMissile.CreateTarget(
    unit, target,
    model, scale,
    time,
    x3, y3, z3,     -- 控制点
    tween,
    fn
)

-- 随机中点的追踪投射物
local path = SMissile.CreateTarget2(
    unit, target,
    model, scale,
    distance,       -- 中点随机范围
    time, tween,
    fn
)
```

### 单位滑行（冲锋/位移）

```lua
-- 让单位朝指定角度滑行一段距离
local path = SMissile.UnitRushSlide(
    path,           -- 已有的路径对象，或传 0 自动创建
    unit,
    degree,         -- 滑行角度（度）
    height,         -- 抛物线高度
    distance,       -- 滑行距离
    time,           -- 滑行时间
    interval,       -- 回调触发间隔（秒），0 表示不触发过程回调
    ignoreTerrain,  -- 是否忽略地形阻挡
    tween,
    function(path)
        -- 结束回调
    end
)
```

### 特效滑行

```lua
-- 让已有特效沿路径滑行
local path = SMissile.EffectRushSlide(
    path,
    effect,
    degree, height, distance, time,
    interval, ignoreTerrain, tween,
    fn
)
```

## 发射点与受击点

模块会自动读取单位的攻击发射点偏移：

- 发射点 = 单位坐标 + `LAUNCHX` / `LAUNCHY` / `LAUNCHZ`
- 受击点 = 目标坐标 + `LAUNCHZ`

这些值通过 `xmapi.XMGetUnitAttrReal(unit, lapi.UNIT_DATA_REAL.LAUNCHX)` 等接口获取。

## Tween 缓动类型

`tween` 参数使用 `lapi.TWEEN_TYPE` 枚举，常见值：

- `lapi.TWEEN_TYPE.LINEAR`：线性匀速
- `lapi.TWEEN_TYPE.EASE_IN`：缓入
- `lapi.TWEEN_TYPE.EASE_OUT`：缓出
- `lapi.TWEEN_TYPE.EASE_IN_OUT`：缓入缓出

完整类型请参考 `lapi.TWEEN_TYPE` 定义。

## JASS 扩展

`require "quick.missile.jass_ext"` 后可从 JASS 调用：

| JASS 函数 | 说明 |
|-----------|------|
| `XMFWUnitRushSlide` | 单位滑行 |
| `XMFWEffectRushSlide` | 特效滑行 |
| `XMFWBMissileCreatePoint` | 创建点对点投射物（随机中点） |
| `XMFWBMissileCreateTarget` | 创建追踪投射物（随机中点） |
| `XMFWSMissileSetParam` / `GetParamInt` / `GetParamReal` / `GetParamStr` | 设置/获取投射物自定义参数 |
| `XMFWSMissileSetUnit` / `GetUnit` | 设置/获取投射物关联的发射/目标单位 |
| `XMFWSMissileLastCreate` | 获取最后创建的投射物路径 |
| `XMFWSMissileGetCurPath` | 获取当前触发的投射物路径 |
| `XMFWSMissileRegistTrigger` | 注册投射物到达触发器 |
| `XMFWSMissileRegisterEventCode` | 注册投射物事件回调 |

## 注意事项

1. 所有投射物和滑行都使用同步 `Timer`，因此相关逻辑是同步执行的。
2. 单位滑行期间会临时把单位路径类型改为飞行，结束后恢复原始路径类型。
3. 单位滑行会打断当前命令（内部调用 `XMIssueImmediateOrderById(unit, 851972)`，即停止命令）。
4. 若 `ignoreTerrain` 为 `false`，滑行遇到地形阻挡会提前结束。
5. 同一单位同时只能有一个滑行，新的滑行会自动停止旧的滑行。
6. 追踪投射物在目标消失或死亡后会提前结束并触发回调。
7. 投射物模型路径必须正确，否则特效不可见。
8. JASS 扩展中的 `XMFWBMissileCreatePoint` / `CreateTarget` 使用随机中点版本，如需精确中点请在 Lua 中调用 `SMissile.CreatePoint` / `CreateTarget`。
