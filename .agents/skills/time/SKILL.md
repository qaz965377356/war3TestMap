---
name: "time"
description: "提供游戏时间、现实时间、时间戳与时间格式化的使用指导。当用户需要获取开局时间、计算时间差、格式化倒计时、或从 JASS 获取时间信息时调用。"
---

# time - 时间系统

本 Skill 基于 `scripts/quick/time/` 与 `framework.time`，提供游戏内时间与现实时间的查询和格式化能力。JASS 侧通过扩展函数访问，Lua 侧可直接使用 `framework.time` 模块。

## 触发时机

- 需要获取游戏开始时间戳或当前本地时间戳时。
- 需要获取游戏内经过时间（受暂停/减速影响）时。
- 需要格式化倒计时或转换秒数为可读字符串时。
- 需要按日期、星期、年份等维度做每日重置或活动时。
- 需要从 JASS 触发器中获取时间相关数据时。

## 核心概念

- **现实时间**：操作系统真实时间，不受游戏暂停影响，使用 `os.time()` 获取。
- **游戏时间**：由框架维护的时间，游戏暂停时停止，减速时变慢，使用 `Time.getTime()` 获取。
- **开局时间**：地图加载完成时记录的时间戳，所有日期/年份/月份/星期都基于该时间。
- **简化格式**：`Time.convMinTime` 可输出 `00小时00分钟00秒` 或其简化形式。

## 常用 API（Lua 侧）

```lua
local Time = require "framework.time"

-- 获取开局时间戳
local start = Time.getStartTime()

-- 获取当前本地时间戳
local now = os.time()

-- 获取游戏内时间（受暂停/减速影响）
local gameTime = Time.getTime()

-- 将秒数转换为时间字符串
local str = Time.convMinTime(3661, true)  -- 简化格式
local str2 = Time.convMinTime(3661, false) -- 完整格式
```

## JASS 扩展 API

`scripts/quick/time/jass_ext.lua` 提供的扩展函数：

| 函数 | 说明 |
|------|------|
| `XMFWTimeGetStartTime()` | 获取开局时间戳 |
| `XMFWTimeGetLocalTime()` | 获取当前本地时间戳 |
| `XMFWTimeGetGameTime()` | 获取游戏时间（秒） |
| `XMFWTimeConvStr(time, simple)` | 秒数转时间字符串 |
| `XMFWTimeConvFormat(format, time)` | 按格式字符串格式化时间戳 |
| `XMFWTimeGetDate()` | 获取开局日期字符串 |
| `XMFWTimeGetDateI()` | 获取开局当天零点时间戳 |
| `XMFWTimeGetWeek()` | 获取开局时是星期几（1-7） |
| `XMFWTimeGetYear()` | 获取开局年份 |
| `XMFWTimeGetMonth()` | 获取开局月份（1-12） |
| `XMFWTimeGetDay()` | 获取开局日期（1-31） |
| `XMFWDiffTime(time1, time2)` | 计算两个时间戳的差值（秒） |

## 注意事项

- `XMFWTimeGetGameTime` 返回的是游戏逻辑时间，不是现实时间；现实时间请用 `XMFWTimeGetLocalTime`。
- 所有以"开局时"为说明的函数都基于地图加载瞬间的时间，不会随游戏进行变化。
- 格式化字符串使用 Lua `os.date` 语法，如 `"%Y-%m-%d %H:%M:%S"`。
- 跨天活动判断建议用 `XMFWTimeGetDateI` 作为基准，避免时区或夏令时问题。
