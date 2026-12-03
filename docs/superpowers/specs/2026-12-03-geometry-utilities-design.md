# 可复用几何工具设计

日期：2026-12-03。适用：KKWE 1.27a / Lua 5.3.6。参考 `x-lik/xlik-jade` 的向量工具思路，不复制其源码。

## 目标与非目标

山丘 Q 原先在业务模块里手写方向归一化和走廊投影，后续技能容易重复或产生零长度除法。本批在现有 `Bridge.Util` 提供可复用纯函数，并保持 H1 的范围、边界和零长度行为。

不引入 xlik 框架、全局命名空间、伤害/同步/Buff 系统；不改技能长度、宽度、伤害、控制或视觉参数；不增加第二套几何模块。

## 方案比较

1. **采用：按现有分层自行实现。** 几何放入 `xg.util` 并经 `Bridge.Util` 使用，以山丘真实业务回归证明等价。
2. **复制 xlik 的 vector2。** 与现有距离、角度、极坐标函数重复，还会引入全局对象和许可证边界，排除。
3. **只在山丘保留手写计算。** 不改变现状但无法减少后续技能重复，排除。

## U1 契约

- `directionTo(x1, y1, x2, y2, epsilon)` 返回 `(unitX, unitY, distance)`。距离小于 `epsilon` 时返回 `(0, 0, distance)`，不产生 NaN；`epsilon` 默认 `1e-6`，山丘显式传 `0.001` 保持原行为。
- `corridorProjection(originX, originY, dirX, dirY, x, y)` 返回点在归一化方向上的 `(along, across)`。调用者负责传入由 `directionTo` 得到的单位方向；沿轴和横向符号与山丘原公式一致。
- 正例：斜向单位向量长度为 1；走廊起止边界与左右边界保持命中。反例：零方向返回零向量；身后与超宽目标仍由山丘过滤。
- 山丘现有 `mountain_spec.lua` 是集成验收，`util_spec.lua` 只测真实生产纯函数，不增加测试专用生产接口。

## 实施记录

- U1 已在 `scripts/xg/util.lua` 提供两个纯函数，并由 `Bridge.Util` 接入山丘 Q；技能参数未改。
- 红灯记录：`directionTo` 缺失导致 `util_spec.lua` 失败。
- `lua tests/util_spec.lua && lua tests/mountain_spec.lua`：工具测试通过，山丘 11/11 通过。
- `python3 docs/py/check_gameplay.py`：80 个 Lua 文件语法、8 个 Python 测试、5 套 Lua 回归和资源门禁全部通过。本机实际工具为 Lua/LUAC 5.5.1；目标 5.3 仍由 CI 或相应本机工具验证。
- `git diff --check` 通过；未生成地图包或测试缓存。山丘实机视觉/命中与 Windows 出包仍待验收。
