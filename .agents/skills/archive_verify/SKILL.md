---
name: "archive_verify"
description: "指导 War3 地图验证存档格式定义、读写、本地校验及 HTTP 备份恢复。当用户需要实现或修改基于 scripts/quick/archive/archive_verify.lua 的存档验证逻辑时调用。"
---

# 存档验证模块 (archive_verify)

本 Skill 基于 `scripts/quick/archive/archive_verify.lua`（扩展封装见 `archive_verify_ext.lua`，缓存辅助见 `archive_verify_cache.lua`），用于帮助实现 War3 地图的玩家存档系统，支持本地存档格式定义、加密读写、完整性校验以及服务器备份/恢复。

## 触发时机

- 用户需要设计或修改玩家存档字段与数据类型。
- 用户需要实现存档的本地保存、读取、清空。
- 用户需要防止玩家本地篡改存档（验证码校验）。
- 用户需要将本地存档备份到服务器，或从服务器恢复存档。
- 用户遇到存档校验失败、备份/恢复失败、CDKEY 不匹配等问题。

## 核心概念

- **存档 Key**：每个玩家可拥有多个存档槽，用英文大写+下划线+数字的字符串表示，例如 `KEY01`、`BAG1_0`，长度不超过 10。
- **字段 Name**：在代码中实际读写的字段名，一个 Key 下可包含多个字段。
- **格式字符串**：定义 Key 内字段的类型与长度，例如 `"i4 gold,s8 name,b isVip"`。
- **验证码**：每个存档字符串的第 61-62 字节存储校验码，基于 `原始数据 + userid + CDKEY + key` 经 `serviceHash` 生成，防止本地篡改。
- **延迟写入**：调用 `Set` 系列接口时只更新内存缓存，调用 `Save(player)` 时才真正写入本地存档。
- **物品栏 Key**：通过 `SetInventoryBarKey` 声明的一组 Key，支持 `BAG1_(0-79)` 这种范围展开语法。
- **服务器与证书**：服务器用于备份/恢复存档；即使不备份到服务器，证书和 `CDKEY` 也需要从服务端生成并配置到地图，否则验证码无法正确生成。

## 支持的字段类型

| 类型 | 说明 | 字节数 | 取值范围 |
|------|------|--------|----------|
| `b` | 布尔值 | 1 | true/false |
| `o` / `o1` / `i0` | 有符号整数（1 字节） | 1 | -47 ~ 47 |
| `i1` | 有符号整数 | 2 | -4512 ~ 4512 |
| `i2` | 有符号整数 | 3 | -428687 ~ 428687 |
| `i3` | 有符号整数 | 4 | -40725312 ~ 40725312 |
| `i4` | 有符号整数 | 5 | -2147483647 ~ 2147483648 |
| `I0` | 无符号整数 | 1 | 0 ~ 94 |
| `I1` | 无符号整数 | 2 | 0 ~ 9024 |
| `I2` | 无符号整数 | 3 | 0 ~ 857374 |
| `I3` | 无符号整数 | 4 | 0 ~ 81450624 |
| `I4` | 无符号整数 | 5 | 0 ~ 4294967295 |
| `r` | 实数 | 5 | 浮点数 |
| `sN` | 字符串，N 为最大长度 | N | 字符串 |
| `x` | 二进制位数组 | 63 | 390 个二进制位 |
| `t` | 大数数组 | 61 | 2 个 BigNum |

## 主要 API

### 定义存档格式

```lua
local ArchiveVerify = require "quick.archive.archive_verify"

-- 定义普通字段 Key
ArchiveVerify.SetKeyFormat("KEY01", "i4 gold,s8 name,b isVip")

-- 定义二进制位 Key（390 位）
ArchiveVerify.SetKeyBitFormat("BITS", "flags")

-- 定义大数 Key（2 个 BigNum）
ArchiveVerify.SetKeyBignumFormat("BIGNUM", "values")

-- 声明物品栏相关 Key（支持范围展开）
ArchiveVerify.SetInventoryBarKey("BAG1_(0-79),BAG2_(0-5)")
```

### 读写存档

```lua
-- 写入（仅更新内存，需手动 Save）
ArchiveVerify.Set(player, "gold", 1000)
ArchiveVerify.Set(player, "name", "Hero")
ArchiveVerify.SetBit(player, "flags", 10, true)
ArchiveVerify.SetBignum(player, "values", 1, BigNum.new(123456789))

-- 读取
local gold = ArchiveVerify.Get(player, "gold")
local flag = ArchiveVerify.GetBit(player, "flags", 10)
local big = ArchiveVerify.GetBignum(player, "values", 1)

-- 持久化到本地
ArchiveVerify.Save(player)
```

### 清空与范围

```lua
-- 清空单个 Key
ArchiveVerify.Clear(player, "KEY01")

-- 清空所有已定义的 Key
ArchiveVerify.ClearAll(player)

-- 获取字段取值范围
local min = ArchiveVerify.GetMin("gold")
local max = ArchiveVerify.GetMax("gold")

-- 检查字段是否已定义
local valid = ArchiveVerify.IsVaild("gold")

-- 判断字段值是否为真（布尔/字符串/数字）
local has = ArchiveVerify.Check(player, "isVip")
```

### 本地校验

`GetVerify` 仅对本地存档进行验证码校验，**不会备份也不会恢复**，返回被篡改的 Key 列表（逗号分隔）。

```lua
-- 校验一组 Key 是否被篡改，返回校验失败的 Key 列表字符串
local badKeys = ArchiveVerify.GetVerify(player, "KEY01,KEY02,BAG1_(0-5)")
if badKeys == "" then
    print("所有存档校验通过")
else
    print("校验失败的 Key:", badKeys)
    -- 存档异常，需要自行决定如何处理：结束游戏、清空存档或强制恢复
end
```

### 服务器备份与恢复

服务器用于**存档备份与恢复**。即使只使用本地验证码校验，也需要先从服务器生成并下载证书到地图，`CDKEY` 必须与证书匹配。

```lua
-- 必须先设置服务器地址和 CDKEY
-- 本地测试服务器地址通常为 http://127.0.0.1/ws
ArchiveVerify.SERVER_URL = "http://127.0.0.1/ws"
ArchiveVerify.CDKEY = "your_cdkey"

-- 校验并自动备份/恢复：校验通过则备份到服务器，失败则从服务器恢复
ArchiveVerify.ArchiveVERIFMultple("KEY01,KEY02", true, 3, function(status, info)
    print("状态:", status, "信息:", info)
end)

-- 仅强制恢复
ArchiveVerify.ArchiveRestore("KEY01,KEY02", 3, function(status, info)
    print("状态:", status, "信息:", info)
end)
```

### 不使用服务器（仅本地校验）

如果不希望把存档备份到服务器，可以不调用 `ArchiveVERIFMultple`，只使用 `GetVerify` 判断本地存档是否被篡改。注意：**证书和 CDKEY 仍需从服务器生成并配置到地图**，否则验证码无法正确生成。

```lua
-- 仅本地校验，不触发备份/恢复
local badKeys = ArchiveVerify.GetVerify(player, "KEY01,KEY02")
if badKeys == "" then
    print("存档校验通过，未使用服务器备份")
else
    print("存档异常，校验失败的 Key:", badKeys)
    -- 自行处理：例如清空异常 Key、提示玩家或结束游戏
end
```

### 游戏启动时自动备份

使用服务器时，通常在游戏时间 1 秒时直接调用备份存档：

```lua
require "quick.archive.archive_verify"

Timer(1, function()
    ArchiveVerify.ArchiveVERIFMultple("KEY01,KEY02", true, 3, function(status, info)
        print("备份状态:", status, info)
    end)
end)
```

### 完整 Lua 使用示例

仿照 JASS 使用流程的 Lua 写法：

```lua
local ArchiveVerify = require "quick.archive.archive_verify"

-- 1. 初始化验证存档
ArchiveVerify.SERVER_URL = "http://127.0.0.1/ws"
ArchiveVerify.CDKEY = "your_cdkey"
local Archive = require "quick.archive.archive"
Archive.UseVerify(ArchiveVerify.SERVER_URL, ArchiveVerify.CDKEY)

-- 2. 定义存档 Key 与字段格式
ArchiveVerify.SetKeyFormat("FDSEWR", "I4 测试")
ArchiveVerify.SetKeyFormat("KEY02", "I4 测试2,I4 测试3")
ArchiveVerify.SetKeyBignumFormat("BB11", "大1")

-- 3. 设置初始值并保存（首次进入游戏时）
local player = GetLocalPlayer()
if ArchiveVerify.Get(player, "测试") == 0 then
    ArchiveVerify.Set(player, "测试", 12345)
    ArchiveVerify.SetBignum(player, "大1", 1, BigNum.new("3.1415京"))
    ArchiveVerify.Save(player)
end

-- 4. 校验并自动备份/恢复
local function onVerifyStatus(status, info)
    if status == 0 then
        print("存档验证成功。")
    elseif status == 1 then
        print("开始备份存档。")
    elseif status == 2 then
        -- 备份时连接服务器失败，会不断重试直到成功
        print("备份存档重试中。")
    elseif status == 4 then
        -- 非法数据，需要结束游戏或强制恢复存档
        print("备份存档非法，备份失败。")
    elseif status == 5 then
        print("备份存档成功。")
    elseif status == 6 then
        -- 存档异常，建议将玩家异步或强制恢复
        print("验证存档失败。")
    elseif status == 7 then
        print("开始存档恢复。")
    elseif status == 8 then
        -- 网络不稳定，会再次重试
        print("存档恢复重试中。")
    elseif status == 10 then
        -- 恢复彻底失败，超出重试次数
        print("存档恢复失败，超出重试次数。")
    elseif status == 11 then
        -- 服务器内部错误
        print("服务器内部错误。")
    elseif status == 12 then
        -- CDKEY 配置错误
        print("地图 CDKEY 错误。")
    elseif status == 14 then
        -- 服务器数据损坏，校验失败
        print("恢复存档时，服务器数据损坏，存档校验失败。")
    elseif status == 15 then
        -- 恢复成功，可以让玩家继续游戏
        print("存档恢复成功。")
    elseif status == 16 then
        -- 获取玩家 userid 失败，需要重新开始游戏
        print("获取玩家 userID 失败。")
    end
end

-- 5. 在需要校验/备份时调用（例如按下 ESC 或游戏开始 1 秒时）
-- 第二个参数 true 表示允许从服务器恢复，3 表示重试次数
ArchiveVerify.ArchiveVERIFMultple("FDSEWR,KEY02", true, 3, onVerifyStatus)
```

## 状态码 (ArchiveVerifyStatus)

| 状态 | 值 | 含义 |
|------|-----|------|
| VerifySuccess | 0 | 本地验证通过 |
| BackupStart | 1 | 开始备份 |
| BackupRetry | 2 | 备份时连接服务器失败，会自动重试直到成功 |
| BackupFailed | 3 | 备份链接失败或服务器内部错误 |
| BackupIllegal | 4 | 备份存档非法，需要结束游戏或强制恢复 |
| BackupSuccess | 5 | 备份成功 |
| VerifyFailed | 6 | 本地验证失败，建议将玩家异步或强制恢复 |
| RestoreSatr | 7 | 开始恢复 |
| RestoreRetry | 8 | 恢复重试中（网络不稳定） |
| RestoreFailed | 9 | 恢复失败 |
| RestoreFailedEnd | 10 | 恢复失败，超出重试次数 |
| ServiceFailed | 11 | 服务器内部错误 |
| CDKEYFailed | 12 | 地图 CDKEY 错误，请检查配置 |
| RestoreFailedData | 13 | 服务器缺少数据 |
| RestoreSrvDataIllegal | 14 | 服务器数据损坏，存档校验失败 |
| RestoreSuccess | 15 | 恢复成功，可让玩家继续游戏 |
| ErrorUserId | 16 | 获取 userid 失败，需要重新开始游戏 |

当前状态可通过 `ArchiveVerify.CUR_STATUS` 和 `ArchiveVerify.CUR_STATUS_STR` 读取。

## 关键注意事项

1. **上线后格式只能追加，不能修改已有字段的类型或顺序**，否则已存档数据会错乱。
2. **所有字段总长度不能超过 60 字节**（验证码占用 2 字节，整体字符串长度为 63）。
3. `Set` 系列接口不会立即写盘，必须调用 `ArchiveVerify.Save(player)` 才能持久化。
4. 服务器用于**存档备份与恢复**。如果不需要云端备份/恢复，可以只调用 `GetVerify` 做本地校验。
5. 无论是否使用服务器备份，都需要从服务端生成证书并配置到地图，`ArchiveVerify.CDKEY` 必须与证书匹配；本地测试地址通常为 `http://127.0.0.1/ws`。
6. 使用服务器时，建议在游戏时间 1 秒时直接调用 `ArchiveVerify.ArchiveVERIFMultple` 进行备份。
7. `ArchiveVerify.ENABLE_SAVE` 可控制是否允许写入存档；设为 `false` 时所有 `Set` 操作将被忽略。
8. 二进制位字段 `x` 和大数字段 `t` 有独立的定义和读写接口，不要与普通字段混用。
9. 本地校验使用 `set_verifycode` 生成/比对验证码，涉及 `lapi.serviceHash`；恢复服务器数据时会再次校验验证码。
10. Key 范围展开语法 `BAG1_(0-79)` 会在校验、备份、恢复时自动展开为 `BAG1_0` ~ `BAG1_79`。
