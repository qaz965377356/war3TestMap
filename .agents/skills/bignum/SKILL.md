---
name: "bignum"
description: "提供大数（BigNum）系统的使用指导。当用户需要处理超过 Lua number 精度范围的数值、大数单位显示或伤害数值运算时调用。"
---

# bignum - 大数系统

本 Skill 基于 `scripts/framework/bignum.lua`，封装底层 `BigNum` 模块，支持超过 64 位精度的大数四则运算、比较运算以及带中文单位的显示格式化。

## 触发时机

- 用户需要处理超过 `21.47 亿` 或 `900 京` 的整数时。
- 用户需要显示 `1.23万`、`5.6亿` 这类带单位的中文数字时。
- 用户需要进行大数伤害、金币、属性值计算时。
- 用户需要同步/异步生成大数随机数时。

## 核心概念

- **大数对象**：由 `BigNum.new(value, flag)` 创建的 `xmbignum` 对象。
- **单位标志**：`BIGNUM_FLAG` 枚举，表示数字的单位级（空、万、亿、兆、京、垓…）。
- **显示模式**：`BIGNUM_MODE` 枚举，控制 `ToString` 的格式化方式（完整、仅数字、仅单位、抹零等）。
- **大数运算**：支持 `+`、`-`、`*`、`/`、`%`、`^`、`<`、`>`、`<=`、`>=`、`==`、`~=`。

## 创建大数

```lua
local BigNum = require "framework.bignum"

-- 从数字创建
local a = BigNum.new(123456789012345)

-- 从字符串创建
local b = BigNum.new("12345678901234567890")

-- 指定单位标志
local c = BigNum.new(1.5, BIGNUM_FLAG["亿"])  -- 1.5亿
```

## 大数运算

```lua
local a = BigNum.new("10000000000")
local b = BigNum.new("2")

print(a + b)
print(a - b)
print(a * b)
print(a / b)
print(a % b)
print(a ^ 2)
print(a > b)
print(a == b)
```

## 格式化显示

```lua
local n = BigNum.new("123456789")

-- 完整显示
local s1 = n:ToString(2, BIGNUM_MODE.FULL)      -- 12345.68万

-- 只显示数字
local s2 = n:ToString(2, BIGNUM_MODE.NUMBER)    -- 12345.68

-- 只显示单位
local s3 = n:ToString(2, BIGNUM_MODE.BIT)       -- 万

-- 完整显示（抹零）
local s4 = n:ToString(2, BIGNUM_MODE.FULLCZ)    -- 1.23亿

-- 不转换单位
local s5 = n:ToString(2, BIGNUM_MODE.STR)       -- 123456789.00
```

## 单位标志

| 标志 | 含义 |
|------|------|
| `BIGNUM_FLAG[""]` | 个位 |
| `BIGNUM_FLAG["万"]` | 万 |
| `BIGNUM_FLAG["亿"]` | 亿 |
| `BIGNUM_FLAG["兆"]` | 兆 |
| `BIGNUM_FLAG["京"]` | 京 |
| `BIGNUM_FLAG["垓"]` | 垓 |
| `BIGNUM_FLAG["秭"]` | 秭 |
| `BIGNUM_FLAG["穰"]` | 穰 |
| `BIGNUM_FLAG["沟"]` | 沟 |
| `BIGNUM_FLAG["涧"]` | 涧 |
| `BIGNUM_FLAG["正"]` | 正 |
| `BIGNUM_FLAG["载"]` | 载 |
| `BIGNUM_FLAG["极"]` | 极 |

## 随机数

```lua
-- 异步随机数
local r = BigNum.Random(1, 10000000000)

-- 同步随机数（所有玩家结果一致）
local r = BigNum.RandomSync(1, 10000000000)
```

## 注意事项

1. `BigNum` 是底层模块，直接 `require "framework.bignum"` 即可获得完整对象。
2. 大数运算结果仍然是 `BigNum` 对象，需用 `ToString` 转为字符串显示。
3. 第二参数 `flag` 表示输入数值的单位，用于指定创建时的数量级。
4. 模运算 `%` 和幂运算 `^` 行为可能与原生 number 不同，建议先验证。
5. 大数运算相比原生 number 有额外开销，普通数值计算不建议使用。
