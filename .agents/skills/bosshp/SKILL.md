---
name: "bosshp"
description: "提供多层 BOSS 血条 UI 的创建与更新指导。当用户需要为 BOSS 制作带分层变色、掉血光效的血条时调用。"
---

# bosshp - BOSS 血条

本 Skill 基于 `scripts/quick/bosshp/`，提供多层 BOSS 血条组件。支持按血量分层变色、掉血延迟光效、以及通过 JASS 扩展直接控制。

## 触发时机

- 需要为 BOSS 或精英怪创建独立血条 UI 时。
- 需要血条随血量下降切换颜色或分层显示时。
- 需要实现掉血后残留光效缓慢消失的效果时。
- 需要从 JASS 触发器读取 BOSS 血量并同步到血条时。

## 核心概念

- **层血量 (`_layer_hp`)**：每一层血代表的血量上限，总血量会换算成当前层数和层内百分比。
- **当前层 (`_layer`)**：根据总血量计算出的当前层索引。
- **当前百分比 (`_cur_hp`)**：当前层内剩余血量百分比，用于控制血条长度。
- **光效 (`_effect`)**：掉血后残留的底层光效，会以 `_effectSpeed` 速度追上当前血量。
- **变色速度 (`_cspeed`)**：控制层颜色随时间变化的速率。

## 常用 API

```lua
local BossHP = require "quick.bosshp.bosshp"

-- 创建 BOSS 血条
local bossHp = BossHP.new(name, parentid)
local frameid = bossHp:GetFrameID()

-- 配置血条：每层血量、变色速度、光效图片、透明度、光效速度
bossHp:Config(10000, 1.0, "", 128, 0.1)

-- 设置层颜色（从 color1 渐变到 color2）
bossHp:SetColor(1, 255, 0, 0, 255, 0, 255, 0, 255)

-- 设置当前血量（支持 BigNum）
bossHp:SetHP(7500)

-- 设置光效速度
bossHp:SetEffectSpeed(0.2)

-- 刷新掉血光效
bossHp:RefreshEffect()

-- 销毁
bossHp:destroy()
```

## JASS 扩展

`scripts/quick/bosshp/jass_ext.lua` 提供的扩展函数：

| 函数 | 说明 |
|------|------|
| `XMFWBossHPCreate(name, parent)` | 创建 BOSS 血条，返回 framehandle |
| `XMFWBossHPConfig(frameid, hp, cspeed, img, galpha, gspeed)` | 配置血条样式 |
| `XMFWBossHPSetColor(frameid, layer, r1, g1, b1, a1, r2, g2, b2, a2)` | 设置层颜色 |
| `XMFWBossHPSetHP(frameid, hp)` | 设置血量 |
| `XMFWBossHPRefreshEffect(frameid)` | 刷新掉血光效 |

## 注意事项

- 血量使用 `BigNum`，可以支持非常大的数值。
- `SetColor` 中颜色值范围为 0–255。
- 血条销毁时会自动从内部缓存移除，frame 被外部销毁时也会通过 `UIAttr.Event.Destroty` 回调清理。
- 光效速度越小，掉血后残留光效消失得越慢；越大则越快。
- 多层血条通过 `layer` 参数分层设置颜色，血量跨越层数时会切换显示。
