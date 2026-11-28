---
name: "record"
description: "提供 xmFramework War3 日志记录、Lua 错误追踪、日志回调与过期日志清理指导。游戏开始时需要初始化错误日志，或用户需要使用日志接口、开启源码位置日志、接管日志输出、处理 runtime.error_handle 或清理 War3 日志文件时调用；仅在明确授权下才修改 scripts/framework/record.lua。"
---

# record - 日志记录模块

本 Skill 基于 `scripts/framework/record.lua`，用于在 War3 Lua 运行时输出日志、追踪错误、注册日志回调以及清理过期日志。游戏开始时应优先调用 `Record.OpenErrorLog(true)`，让后续游戏初始化和玩法逻辑进入错误日志记录流程。

## 游戏开始初始化

在 `game.main` 或项目实际的游戏启动入口中，加载基础框架后尽早初始化错误日志。将这一步放在游戏数据、单位、UI 和玩法模块之前，避免初始化阶段发生错误时没有启用记录。

```lua
local Record = require "framework.record"

-- 游戏开始必须调用一次
Record.OpenErrorLog(true)

-- 然后再加载或执行游戏逻辑（本仓库入口为 scripts/game/main.lua）
require "game.main"
```

如果需要在日志中显示 Lua 源文件和行号，可以在开发调试阶段传入第二个参数：

```lua
local Record = require "framework.record"
Record.OpenErrorLog(true, true)
```

`Record.OpenErrorLog(true, ...)` 使用固定 key `_Record`，重复调用会替换同 key 的旧回调，不会叠加多个 `_Record` 回调，因此可以在多个启动分支中调用，但推荐只在统一的游戏入口调用一次。

## 导入与常用操作

```lua
local Record = require "framework.record"

-- 首次调用时设置当前玩家对应的日志文件路径
RecordInfo("地图初始化完成")

-- 记录普通控制台消息
print("debug message")

-- 关闭错误日志回调
Record.OpenErrorLog(false)

-- 清理保留期之外的日志文件
Record.CleanLog(7)
```

## 全局日志函数

### `QRecordInfo(...)`

快速写入 `jass.log` 的 info 日志，带有输出频率限制：前 999 次调用全部写入；之后仅在调用次数为 500 的倍数时写入。适合高频调试路径，避免日志量过大。

```lua
QRecordInfo("unit position", x, y)
```

计数器是模块级共享计数，不按调用方或玩家分别计算。该函数不会负责设置日志路径。

### `RecordInfo(...)`

第一次调用时执行一次日志文件配置：

- 文件目录为 `xmapi.XMGetMapNamePath()`。
- 文件名格式为 `p<本地玩家ID>-<时间>.log`。
- 时间格式为 `YYYY-MM-DD-HH-MM-SS`。
- 日志级别设置为 `info`。

完成首次配置后，函数会将全局 `RecordInfo` 替换为 `QRecordInfo`，后续调用遵循相同的频率限制并继续写入已配置的日志。

```lua
RecordInfo("player joined", playerId)
```

这是全局函数，不是 `Record.RecordInfo(...)`。需要确认 `framework.record` 已经加载，通常通过 `require "framework.record"` 完成初始化。

## `Record` API

### `Record.AddCallback(key, fn)`

按 `key` 注册一个可变参数日志回调。注册前会移除同 key 的旧回调，因此同一个 key 不会保留多个回调。

```lua
local Record = require "framework.record"

Record.AddCallback("my_logger", function(...)
    RecordInfo("custom:", ...)
end)
```

回调的参数与触发它的日志输出参数一致。回调列表为空时，内部输出路径使用 `console.write(...)`；存在回调时，内部会遍历回调并逐个调用 `fn`。

### `Record.RemoveCallback(key)`

移除第一个匹配 `key` 的日志回调。移除不存在的 key 不报错。

```lua
Record.RemoveCallback("my_logger")
```

### `Record.OpenErrorLog(b, showSrc?)`

开启或关闭 `_Record` 错误日志回调。游戏开始时必须调用 `Record.OpenErrorLog(true)`；不要等到捕获错误后才开启，否则启动阶段的错误不会进入该回调流程。

- `b == true`：注册 `_Record` 回调。
- `b == false`：移除 `_Record` 回调。
- `showSrc == true`：通过 `debug.getinfo` 获取调用源文件名和行号，并以 `[file:line]` 前缀输出到控制台和日志。
- `showSrc` 省略或为 `false`：直接输出原始参数到控制台和日志。

```lua
-- 游戏入口
Record.OpenErrorLog(true)

-- 调试阶段可显示源码位置
Record.OpenErrorLog(true, true)
RecordInfo("this message includes source location when the callback path is active")

Record.OpenErrorLog(false)
```

### `Record.CleanLog(day)`

清理修改时间早于当前时间减去 `day` 天的日志文件。模块使用 Windows FFI 获取 War3 目录和文件最后修改时间，并检查以下目录：

- War3 目录下的 `log`。
- War3 目录下的 `logs`。
- War3 目录下以当前地图名命名的目录。

```lua
Record.CleanLog(7)
```

该方法依赖 Windows `kernel32`、LuaJIT FFI、Cocos `cc.FileUtils`、`SafePairs` 和 `framework.file_system`。调用失败或目录不存在时会直接返回；它不会递归清理子目录。

## 错误追踪

加载模块时会设置：

```lua
runtime.error_handle = function(msg)
    -- 输出错误标题、错误消息和 debug.traceback()
end
```

同时定义全局 `__G__TRACKBACK__(msg)`，用于 COCOS 错误追踪。两者都输出固定的 `LUA ERROR` 标题、错误消息和 `debug.traceback()`，没有返回值，也不会抛出新的错误。

不要在业务代码中重复覆盖 `runtime.error_handle` 或 `__G__TRACKBACK__`，否则会覆盖本模块安装的追踪逻辑。若必须扩展，先保留旧回调，再在自定义逻辑中调用它。

## 实现约束与排查

1. 游戏入口必须调用 `Record.OpenErrorLog(true)`，并且应在加载主要游戏逻辑之前调用。
2. `RecordInfo` 的日志路径是懒初始化的；需要落盘日志时先至少调用一次 `RecordInfo`，不要只调用 `QRecordInfo`。
3. `RecordInfo` 的日志文件名包含本地玩家 ID 和秒级时间戳。频繁重新加载模块或在同一秒内重复初始化可能导致路径覆盖或同名文件风险。
4. `Record.OpenErrorLog` 的 `showSrc` 通过 `debug.getinfo(2, "Sl")` 取调用栈。若回调由包装器转发，显示的文件和行号可能对应包装器而非原始业务调用点。
5. 当前 `AddCallback` 只有在内部变量 `old` 为真时才会把全局 `print` 替换为回调分发函数，而 `record.lua` 当前未给 `old` 赋值。不要仅凭注册回调就假定所有 `print` 已自动被接管；遇到回调不触发时先检查这一实现条件，再决定是否修复源码。
6. `OpenErrorLog(true, ...)` 使用固定 key `_Record`，重复开启会替换之前的 `_Record` 回调，但不会清理其他 key 的回调。
7. `CleanLog` 只适用于 Windows 下的 War3 客户端环境，不应在普通 Lua 解释器或没有 Cocos `cc.FileUtils` 的测试环境中直接执行。
8. `CleanLog(day)` 应传入非负整数。源码按 `day * 24 * 60 * 60` 计算截止时间，负数会把截止时间推到未来，可能删除比预期更多的文件。

## 相关源码

- `scripts/framework/record.lua`：模块实现。
- `scripts/framework/init.lua`：框架初始化入口，加载框架基础模块。
- `scripts/quick/debug/jass_ext.lua`：JASS 到 `OpenErrorLog`、`CleanLog` 的扩展入口。
- `scripts/quick/mcp/mcp_record.lua`：MCP 日志模块对基础 `Record` 的使用示例。
