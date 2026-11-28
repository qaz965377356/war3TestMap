---
name: "archive"
description: "War3 通用存档系统的统一入口引导。当用户需要实现玩家存档时，引导其选择验证存档或 XM 服务存档。"
---

# archive - 通用存档系统

`Archive` 模块（`scripts/quick/archive/archive.lua`）是 War3 地图的存档统一入口。

> **重要：一个项目只能选择一种存档模式进行开发**，要么使用 `archive_verify`，要么使用 `xmservice`，不能混用。请在项目初期就确定存档方案。

当前可用后端只有两种：

- **[archive\_verify](file:///g:/xmFramework/framework/.trae/.agents/skills/archive_verify/SKILL.md)**：本地验证存档，支持验证码校验与 HTTP 备份/恢复。
- **[xmservice](file:///g:/xmFramework/framework/.trae/.agents/skills/xmservice/SKILL.md)**：XM 服务存档，基于 WebSocket 与服务器进行数据同步。

旧版存档、新版存档、MSL 存档、XMS 存档均已禁用，请勿使用。

## 如何选择

| 场景                             | 推荐 Skill                                                                                         |
| ------------------------------ | ------------------------------------------------------------------------------------------------ |
| 数据保存在平台，需要验证码防篡改，可额外启用服务器备份/恢复 | [archive\_verify](file:///g:/xmFramework/framework/.trae/.agents/skills/archive_verify/SKILL.md) |
| 数据主要保存在服务器，需要实时同步、房间广播、服务器侧存档  | [xmservice](file:///g:/xmFramework/framework/.trae/.agents/skills/xmservice/SKILL.md)            |

## 快速切换

```lua
local Archive = require "quick.archive.archive"

-- 二选一，不能同时启用两种

-- 方案 A：使用验证存档
Archive.UseVerify("http://127.0.0.1/ws", "your_cdkey")

-- 方案 B：使用 XM 服务存档（需先参考 xmservice Skill 建立 XMClient 连接）
-- Archive.UseXMS() 等已禁用，xmservice 用法见对应 Skill
```

详细字段类型、API 用法与注意事项，请直接查看对应 Skill 文档。
