---
name: "scorerank"
description: "提供动态积分排行榜 UI 的创建与管理指导。当用户需要显示玩家/队伍分数排行、伤害统计、或动态更新的条形榜单时调用。"
---

# scorerank - 积分排行榜

本 Skill 基于 `scripts/quick/scorerank/`，提供动态积分排行榜 UI 组件。支持自动排序、分数动画、颜色渐变、以及通过 JASS 扩展控制。

## 触发时机

- 需要显示玩家分数、伤害、击杀等排行榜时。
- 需要榜单条目根据分数自动排序并带动画位移时。
- 需要自定义条目颜色、字体、图标、背景条时。
- 需要从 JASS 触发器更新榜单分数时。

## 核心概念

- **排序模式 (`SortMode`)**：支持按名称/标题/分数升序或降序排列。
- **字体模式 (`FontMode`)**：`Title` 标题字体，`Score` 分数字体。
- **进度条**：每个条目可设置背景贴图，长度按当前分数与最大分数比例显示。
- **颜色渐变**：条目颜色可在 `color1` 与 `color2` 之间循环变化。
- **小数位数**：分数显示支持 `BigNum` 和自定义小数位。

## 常用 API

```lua
local ScoreRank = require "quick.scorerank.scorerank"

-- 创建排行榜
local rank = ScoreRank.Create(name, parent, id)

-- 设置排序规则
rank:SetSort(ScoreRank.SortMode.ScoreDesc)

-- 是否显示 0 分项目
rank:SetShowZero(false)

-- 设置条目间距
rank:SetGap(0.002)

-- 设置字体
rank:SetFont(ScoreRank.FontMode.Title, "Fonts\\dfst-m3u.ttf", 0xFFFFFFFF, 0, 0)

-- 添加条目
rank:AddItem("player1", 0.03, "icon.blp", "玩家1", 100)

-- 设置/增加分数
rank:SetScore("player1", 200)
rank:AddScore("player1", 50)

-- 设置条目颜色（RGBA，0-255）
rank:SetColor("player1", 255,0,0,255, 0,255,0,255)

-- 设置进度条贴图
rank:SetBar("player1", "Textures\\White.blp")

-- 设置小数位数
rank:SetDecimal(0)

-- 获取排序后的条目名
local name = rank:GetSortItem(1)
```

## 排序模式

| 模式 | 说明 |
|------|------|
| `NameAsc` / `NameDesc` | 按名称升序/降序 |
| `TitleAsc` / `TitleDesc` | 按标题升序/降序 |
| `ScoreAsc` / `ScoreDesc` | 按分数升序/降序 |

## JASS 扩展

`scripts/quick/scorerank/jass_ext.lua` 将排行榜能力暴露给 JASS，包括创建、添加条目、设置分数、排序、颜色、字体等。具体函数名请查看 `jass_ext.lua`。

## 注意事项

- 排行榜内部使用 `TimerAsyn` 做动画刷新，属于本地 UI，不修改游戏状态。
- 分数支持 `BigNum` 和 `number`，显示时会根据 `_decimal` 格式化。
- 修改排序、字体、颜色、分数后会自动触发刷新。
- 条目通过 `name` 唯一标识，重复 `AddItem` 会覆盖同一项目。
- 销毁时会自动清理内部缓存和 frame 引用。
