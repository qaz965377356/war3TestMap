---
name: "checksync"
description: "指导 xmFramework War3 地图接入异步检测与多玩家数据不同步检测。当用户需要开启 XMAsynCheck、接入或补回 xmapi_checksync.lua、排查异步上下文违规或玩家 hash 不一致时调用。"
---

# CheckSync 异步检测

本 Skill 用于在 xmFramework War3 地图中开启两类开发期检测：`XMAsynCheck` 的异步上下文违规追踪，以及 `xmapi_checksync.lua` 的多玩家 widget hash 不一致检测。完整模块源码见 [references/xmapi_checksync.lua](references/xmapi_checksync.lua)，需要补回文件时优先按该文件原样接入。

## 检测范围

- `CheckSync.Start(mode)` 启动本 Skill 附带的多玩家 hash 检测。每 3 秒为本地玩家创建临时物品，读取两个 widget hash，通过 `_CheckSync` 同步给房间内其他玩家，再比较各客户端结果。
- `japi.XMAsynCheck(host)` 开启底层异步检测器，用于发现异步上下文修改同步数据等问题。`debug`、`hash`、`string` 和 `debug_full` 是源码使用的 host 标识。
- 需要开启 `CheckSync.Start(mode)` 和 `lapi_asyncheck.StartCheckSync()`。前者检查多玩家 hash，后者监听异步 API 调用；不要把两种检测当成同一个实现。

## 前置条件

确保运行时能加载以下依赖：

- `jass.common`：玩家、物品、计时器、触发器和同步常量。
- `jass.japi`：`XMAsynCheck`、`XMAsynCheckLog`、`XMAsynCheckResetLog`、widget hash API、`DzSyncData` 和 `DzTriggerRegisterSyncData`。
- `xmapi_checksync.lua`：模块必须位于 Lua 的模块搜索路径中，使 `require "xmapi_checksync"` 可以成功加载。

如果地图中缺少该模块，将 [references/xmapi_checksync.lua](references/xmapi_checksync.lua) 原样复制到地图 Lua 模块目录。不要只复制 `Start` 函数；同步回调、计时器检查和模块级状态都是完整逻辑的一部分。

## 启动方式

直接从 Lua 使用模块时：

```lua
local CheckSync = require "xmapi_checksync"

-- 0: debug；2: hash；3: string；其他值（包括 nil）: debug_full
CheckSync.Start(0)
```

## 模式选择

| mode | 底层 host | 用途 |
|------|-----------|------|
| `0` | `debug` | 常规异步检测 |
| `2` | `hash` | hash 方向检测 |
| `3` | `string` | string 方向检测 |
| 其他 | `debug_full` | 完整调试检测 |

`Start` 只初始化一次：内部 `_timer` 非空后重复调用会直接返回，模块没有停止接口。开发地图通常在初始化阶段只调用一次，并且不要在正式版本默认开启。

## 检查结果

模块只在房间内至少有 2 个非空用户槽位且至少有 2 个正在游戏的用户时比较结果。发现不一致时，它会调用 `japi.XMAsynCheckLog()` 并向本地玩家显示提示；所有不一致消失后调用 `japi.XMAsynCheckResetLog()`。

提示内容按本地视角区分：

- 本地 hash 与大多数玩家不同：提示“游戏数据不同步”，表示本地客户端可能进入异步状态。
- 其他玩家 hash 与本地记录不同：提示对应玩家名称和不同步信息。

排查时先确认提示是否持续出现，再结合 `XMAsynCheck` 的日志和异步调用堆栈定位实际违规代码。该模块是诊断工具，不会修复不同步，也不应被当作业务同步系统使用。

## 接入排查

1. 确认 `xmapi_checksync.lua` 的模块路径和 `require` 名称一致。
2. 确认所有玩家都执行了同一个 `Start`，且同步标记 `_CheckSync` 没有被其他逻辑复用。
3. 确认客户端支持 `XMGetWidgetHashId1/2`、`DzSyncData` 和 `DzTriggerRegisterSyncData`；缺失时不能用普通 Lua API 替代。
4. 确认检测在至少两个用户玩家实际进入游戏后运行；单人测试不会进入比较分支。
5. 持续提示时，查看 `XMAsynCheckLog` 对应的异步日志，并检查异步回调是否直接修改了同步游戏状态。

## 完整源码

实现细节和可复制源码位于 [references/xmapi_checksync.lua](references/xmapi_checksync.lua)。修改检测行为时先以该完整实现为基线，保持 `_CheckSync` 标记、3 秒发送周期、2.90 秒检查延迟和玩家槽位遍历规则不变，再进行最小范围调整。
