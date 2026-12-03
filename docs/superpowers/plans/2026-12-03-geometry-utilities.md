# Geometry Utilities Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 将山丘 Q 的方向归一化与走廊投影收敛为可复用、经测试的 `Bridge.Util` 纯函数。

**Architecture:** 在现有 `xg.util` 增加无引擎依赖的几何函数，业务继续通过 `Bridge.Util` 调用。只改山丘 Q 的等价计算，不改技能范围、伤害、控制或视觉参数。

**Tech Stack:** Lua 5.3.6、现有 `Bridge.Util`、`mountain_spec.lua` 回归夹具。

## Global Constraints

- 不复制 xlik 源码；只按 `docs/superpowers/specs/2026-12-03-xlik-reusable-utilities-design.md` 的 U1 契约自行实现。
- 对外函数使用 `lowerCamelCase`；公共入口注明参数与返回值。
- 不新增伤害、计时器、同步或全局状态；不提交、不推送。

---

### Task 1: 方向与走廊投影工具

**Files:**
- Create: `tests/util_spec.lua`
- Modify: `scripts/xg/util.lua`
- Modify: `scripts/modules/skills/hero_mountain.lua:27-30,52-55`

**Interfaces:**
- Consumes: 现有 `Bridge.Util = XG.Util`。
- Produces: `directionTo(x1, y1, x2, y2, epsilon) -> unitX, unitY, distance`；`corridorProjection(originX, originY, dirX, dirY, x, y) -> along, across`。

- [ ] **Step 1: 写失败的纯函数测试**

创建 `tests/util_spec.lua`：

```lua
package.path = './scripts/?.lua;./scripts/?/init.lua;' .. package.path
local Util = require 'xg.util'
local function close(actual, expected)
    assert(math.abs(actual - expected) < 1e-8, tostring(actual) .. ' ~= ' .. tostring(expected))
end
local dx, dy, distance = Util.directionTo(-40, 70, -340, 470)
close(dx, -0.6); close(dy, 0.8); close(distance, 500)
dx, dy, distance = Util.directionTo(2, 3, 2, 3)
assert(dx == 0 and dy == 0 and distance == 0)
dx, dy, distance = Util.directionTo(0, 0, 0.0005, 0, 0.001)
assert(dx == 0 and dy == 0); close(distance, 0.0005)
local along, across = Util.corridorProjection(-40, 70, -0.6, 0.8, -340, 470)
close(along, 500); close(across, 0)
along, across = Util.corridorProjection(0, 0, 1, 0, 25, 90)
assert(along == 25 and across == -90)
print('PASS util direction and corridor projection')
```

- [ ] **Step 2: 运行测试确认红灯**

Run: `lua tests/util_spec.lua`
Expected: FAIL，`directionTo` 为 nil。

- [ ] **Step 3: 实现最小几何函数**

在 `scripts/xg/util.lua` 的距离函数后加入：

```lua
---计算起点到终点的单位方向与距离
---@param x1 number 起点X
---@param y1 number 起点Y
---@param x2 number 终点X
---@param y2 number 终点Y
---@param epsilon number|nil 零方向判定长度，默认1e-6
---@return number, number, number 单位方向X、Y及原始距离；零方向返回0,0,distance
function Util.directionTo(x1, y1, x2, y2, epsilon)
    local dx, dy = x2 - x1, y2 - y1
    local distance = math.sqrt(dx * dx + dy * dy)
    if distance < (epsilon or 1e-6) then
        return 0, 0, distance
    end
    return dx / distance, dy / distance, distance
end

---计算点在以原点及单位方向定义的走廊坐标系中的投影
---@return number, number 轴向距离、横向距离
function Util.corridorProjection(originX, originY, dirX, dirY, x, y)
    local rx, ry = x - originX, y - originY
    return rx * dirX + ry * dirY, rx * dirY - ry * dirX
end
```

山丘 Q 改用 `Bridge.Util.directionTo(ox, oy, tx, ty, 0.001)`；目标过滤中的 `along, across` 改用 `Bridge.Util.corridorProjection(ox, oy, dx, dy, x, y)`。保留 `distance < 0.001` 的提前返回和所有后续计算。

- [ ] **Step 4: 运行工具与真实山丘业务回归**

Run: `lua tests/util_spec.lua && lua tests/mountain_spec.lua`
Expected: 工具测试 PASS；山丘全部用例 PASS，尤其零方向、斜向、边界与重复施法。

- [ ] **Step 5: 全量检查**

Run: `python3 docs/py/check_gameplay.py`
Expected: 新 `util_spec.lua` 被自动发现并执行，全部套件通过。不创建提交。
