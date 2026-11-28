---
name: "leak"
description: "指导 xmFramework War3 地图接入句柄泄露查看和内存统计调试。当用户需要使用 xmapi_leak.lua、xmapi_leak_ui.lua、XMLeakState、w3api.Leak，或排查单位、物品、特效、计时器、事件、界面等句柄泄露时调用。"
---

# XMAPI 泄露查看

本 Skill 用于在 xmFramework War3 地图中显示句柄统计、泄露增量、帧率和内存占用。统计模块的完整源码见 [references/xmapi_leak.lua](references/xmapi_leak.lua)，Lua 调试面板见 [references/xmapi_leak_ui.lua](references/xmapi_leak_ui.lua)。补回或迁移模块时优先按这两个文件原样接入。

## 模块职责

- `w3api.Leak()` 提供 `refs`、`free`、`unknown` 和 `total` 四类底层统计数据。
- `xmapi_leak.lua` 把底层类型 key 映射为可读名称，按阈值过滤结果，并生成带 War3 颜色码和换行标记 `|n` 的文本。
- 输出中还包含 `japi.XMGetFPS()`、`japi.XMGetMemoryUsedSize() / 1024` 和 `collectgarbage('count') / 1024` 的结果。
- 模块使用 `saved` 和 `delta` 保存上一次统计，在后续刷新中显示数量增加或减少。首次刷新只建立基线。

## 前置条件

确保运行时已经提供以下依赖：

- `jass.japi`：`XMGetFPS` 和 `XMGetMemoryUsedSize`。
- `w3api`：`Leak()`、`LuaParam_string()` 和 `HandleTrack()`。
- `engine.xmapi` 与 `framework.timer_asyn`：创建和刷新本地调试面板。
- 全局 `SafePairs`：遍历泄露统计表。
- JASS/Lua 参数桥接：`XMGetLuaParams()` 和 `XMGetLuaConvRet()`。

当前地图的 [map/map/xmapi_init.lua](../../../map/map/xmapi_init.lua) 已经通过 `require "xmapi_leak"` 加载统计模块。若目标地图缺少相关文件，将 [references/xmapi_leak.lua](references/xmapi_leak.lua) 和 [references/xmapi_leak_ui.lua](references/xmapi_leak_ui.lua) 原样复制到 Lua 模块搜索路径；只有需要调试面板时才 `require "xmapi_leak_ui"`。

## 直接调用

模块返回一个表，并把统计函数暴露为 `display`：

```lua
local Leak = require "xmapi_leak"

-- 三个阈值都传入；计数只有严格大于阈值时才显示
local text = Leak.display(0, 0, 0)
print(text)
```

直接调用 `display` 时必须传入 `unkMinCount`。源码会执行 `unkMinCount >= 0`，省略第三个参数会造成运行时错误；需要隐藏 unknown 项时传入 `-1`。

## Lua 调试面板

需要显示句柄统计面板时，加载 Lua UI 模块。它直接调用 `Leak.display`，不需要 JASS 包装函数、Lua 参数桥或 `call` 语法：

```lua
local LeakUI = require "xmapi_leak_ui"

-- 显示所有正数引用统计，隐藏 unknown 统计
LeakUI.ShowDebugInfo()

-- 只显示大于阈值的引用、系统和 unknown 项
LeakUI.ShowDebugInfoEx(10, 0, 0)

-- 关闭面板
LeakUI.CloseDebugInfo()
```

`LeakUI.ShowDebugInfoEx(refMinCount, sysMinCount, unkMinCount)` 会启动 2 秒一次的异步调试面板刷新，并保存三个阈值：

| 参数 | 过滤对象 | 规则 |
|------|----------|------|
| `refMinCount` | `leak_info.refs` | 只显示数量 `>` 阈值的引用项 |
| `sysMinCount` | `leak_info.free` | 只显示数量 `>` 阈值的系统项 |
| `unkMinCount` | `leak_info.unknown` | `-1` 不显示；`>= 0` 时显示数量 `>` 阈值的 unknown 项 |

当 `unkMinCount >= 0` 时，Lua 模块会执行 `w3api.HandleTrack()`，用于本地测试追踪句柄。`HandleTrack` 会增加运行时开销，只在开发调试时启用；默认的 `LeakUI.ShowDebugInfo()` 传入 `-1`，不会开启它。

## 统计结果解读

- `refs` 里的 key 会通过 `type_list` 映射为点、特效、计时器、物品、单位、事件、触发器、界面等名称；未映射的 key 保留原始字符串。
- `统计数量` 是 `refs` 中未被 `filter_sum` 排除的项目总和，不等于所有显示行数量之和。
- `底层获取数量` 直接使用 `leak_info.total`，用于和分类统计对照。
- 每个引用项的增量以红色 `+N` 或绿色 `-N` 显示，代表相对上一次刷新变化。
- `free` 和 `unknown` 项分别使用青色和黄色输出。
- `内存` 与 `lua内存` 都由源码先除以 1024 后显示，不能把这两个值与 `统计数量` 混为句柄数。

## 排查流程

1. 先调用 `LeakUI.ShowDebugInfo()` 建立基线，观察某类数量是否持续增加。
2. 创建和销毁单位、物品、特效、计时器、触发器或 UI 后，等待至少两次刷新，查看对应类型的红色增量。
3. 若需要定位 unknown 句柄，使用 `LeakUI.ShowDebugInfoEx(0, 0, 0)` 开启 `HandleTrack`，只在本地开发客户端测试。
4. 关闭无关面板和高频日志，确认数量是否仍然增长；稳定增长通常说明对象没有按生命周期清理。
5. 排查完成后调用 `LeakUI.CloseDebugInfo()`，并在正式版本移除调试面板和 `HandleTrack` 启动逻辑。

## 接入约束

- 这是开发期诊断模块，不是自动修复器，也不应在正式版本默认加载或开启句柄追踪。
- `xmapi_leak.lua` 依赖 War3/XM 运行时，不能在普通 Lua 解释器中直接执行。
- 统计模块需要保留完整的类型映射、增量状态和 `XMLeakState` 参数桥接；不要只复制 `display_jass_object` 函数。Lua 调试面板通过 `Leak.display` 直接刷新，不使用 `XMLeakState` 参数桥接。
- `display` 的三个阈值比较使用严格大于 `>`，修改为 `>=` 会改变现有调试面板行为。
- 修改源码时以 [references/xmapi_leak.lua](references/xmapi_leak.lua) 为完整基线；工程现有地图副本与该参考文件应保持一致。
