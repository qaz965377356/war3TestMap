---
name: "encode"
description: "提供框架编码与序列化工具的使用指导。当用户需要 Base64 编解码、Lua 对象序列化、URL 解析/构造或 UTF8 字符串处理时调用。"
---

# encode - 编码与序列化工具

本 Skill 基于 `scripts/framework/encode/`，提供 War3 地图开发中常用的字符串与数据转换工具。

## 触发时机

- 用户需要把字符串或二进制数据转成 Base64 时。
- 用户需要把 Lua 表/对象序列化为字符串存档或网络传输时。
- 用户需要解析、构造 URL，或处理 query 参数时。
- 用户需要按字符（而非字节）长度处理中文文本时。
- 用户需要截断带颜色码的字符串时。

## 模块列表

| 模块 | require 路径 | 功能 |
|------|-------------|------|
| Base64 | `framework.encode.base64` | Base64 编码与解码 |
| Serialize | `framework.encode.serialize` | Lua 对象序列化与反序列化 |
| Uri | `framework.encode.uri` | URL 解析与构造 |
| UTF8 | `framework.encode.utf8` | UTF8 长度、截取、查找、转数组 |

## Base64 编解码

```lua
local base64 = require "framework.encode.base64"

-- 编码
local encoded = base64.encode("hello 世界")

-- 解码
local decoded = base64.decode(encoded)

-- 使用自定义字符集（默认 '+', '/', '='）
local encoder = base64.makeencoder('-', '_', '')
local decoder = base64.makedecoder('-', '_', '')
local encoded = base64.encode("hello", encoder)
```

## 序列化

```lua
local Serialize = require "framework.encode.serialize"

local data = { name = "hero", level = 10, items = { "sword", "shield" } }

-- 序列化为字符串
local str = Serialize.encode(data)

-- 反序列化
local obj = Serialize.decode(str)
```

- 支持类型：`number`、`boolean`、`string`、`table`、`nil`
- 不支持：function、userdata、thread 等类型
- 会把 `__index` 元表中的字段一起序列化

## URI 解析与构造

```lua
local Uri = require "framework.encode.uri"

-- 解析 URL
local uri = Uri.new("https://user:pass@example.com:8080/path?a=1&b=2#frag")

print(uri.scheme)   -- https
print(uri.host)     -- example.com
print(uri.port)     -- 8080
print(uri.user)     -- user
print(uri.path)     -- /path
print(uri.query.a)  -- 1
print(uri.fragment) -- frag

-- 构造 URL
local uri = Uri.new()
uri.scheme = "https"
uri.host = "api.example.com"
uri.path = "/login"
uri.query = { name = "玩家", level = 10 }
print(tostring(uri)) -- https://api.example.com/login?name=%E7%8E%A9%E5%AE%B6&level=10

-- 获取查询参数
print(uri:queryParam("name"))
```

## UTF8 字符串处理

```lua
local UTF8 = require "framework.encode.utf8"

local str = "|cFFFF0000红色|rabc中文"

-- 字符长度（中文算 1 个字符）
print(UTF8.len(str))

-- 截取字符串（按字符位置）
local sub = UTF8.sub(str, 1, 5)

-- 查找字符串（返回字符位置）
local startPos, endPos = UTF8.find(str, "中文")

-- 转字符数组（自动去掉颜色码 |c...|r 和换行 |n）
local arr = UTF8.utf8toarray(str)

-- 简单转数组（保留颜色码）
local arr2 = UTF8.utf8toarray2(str)
```

## 注意事项

1. `Serialize.encode` 会把 `__index` 元表中的字段一起序列化，可能导致额外数据被保存。
2. `Serialize.decode` 使用 `load(..., "t", env)` 执行序列化字符串，不要对不可信来源的字符串使用。
3. `Uri` 解析 authority 时当前实现有缺陷：含 `@` 时会错误地把用户名赋给 `host`，请优先使用简单 URL（无认证信息）。
4. `UTF8.utf8toarray` 会跳过 `|c...|r`（10 字节）和 `|n`、`|r` 颜色/换行控制符。
5. `UTF8.find` 和 `UTF8.sub` 使用字符位置，支持负数索引（从末尾计数）。
6. 编码模块不处理加密，加密请使用 `quick.archive.archive_encrypt` 相关模块。
