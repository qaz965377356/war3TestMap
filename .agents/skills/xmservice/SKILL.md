---
name: "xmservice"
description: "指导 War3 地图通过 XM 服务进行 WebSocket 通信与数据同步。当用户需要基于 scripts/quick/net/xmclient.lua 实现服务器存档、数据同步、房间通信时调用。"
---

# XM 服务存档 (xmservice)

本 Skill 基于 `scripts/quick/net/xmclient.lua` 与 `scripts/quick/net/xm_service_data.lua`，提供 War3 地图与 XM 服务器之间的 WebSocket 通信能力。通过该服务，可以将玩家数据以同步或异步方式发送到服务端，实现服务器侧存档、数据校验与房间广播。

## 触发时机

- 用户需要通过 WebSocket 连接 XM 服务器时。
- 用户需要把本地存档数据同步到服务器，或从服务器接收数据时。
- 用户需要实现房间级数据同步、排行榜、聊天、登录验证等功能时。
- 用户遇到连接断开、数据同步失败、登录超时等问题时。

## 核心概念

- **XMClient**：WebSocket 客户端封装，负责连接、发送、接收、断线重连。
- **XMServiceData**：服务数据模块，保存连接状态、用户 GUID、发送缓存及各种事件回调。
- **同步数据**：房间内所有玩家都会收到的数据，需要与服务端下发的数据做双向 MD5 校验。
- **异步数据**：仅本地玩家收到的数据，由服务端直接下发。
- **命令机制**：服务端与客户端通过 `cmd` 字段区分消息类型，使用 `XMClient.RegisterCmd` 注册处理函数。

## 服务状态 (XMServiceData.STATE)

| 状态 | 值 | 含义 |
|------|-----|------|
| `CLOSE` | 0 | 连接关闭 |
| `JOIN` | 1 | 已发送登录请求，等待服务端确认 |
| `READY` | 2 | 登录成功，可以正常收发数据 |
| `START` | 3 | 游戏开始 |

当前状态可通过 `XMServiceData.State` 读取。

## 连接管理

### 打开与关闭连接

```lua
local XMClient = require "quick.net.xmclient"
local XMServiceData = require "quick.net.xm_service_data"

-- 打开连接（通常在 main.lua 初始化时调用）
XMClient.Open("your_game_guid", "ws://127.0.0.1/ws")

-- 关闭连接（退出游戏或重载脚本时调用）
XMClient.Quit()

-- 仅关闭当前 WebSocket，保留重连逻辑
XMClient.Close()

-- 获取连接状态
local status = XMClient.GetStatus()
```

### 连接事件

```lua
-- 连接打开时（已发送 login，等待服务端返回）
XMServiceData.RegisterConnectEvent(function()
    print("XM 服务连接成功")
end)

-- 游戏开始时
XMServiceData.RegisterStartEvent(function()
    print("游戏开始")
end)

-- 连接关闭时
XMServiceData.RegisterCloseEvent(function()
    print("XM 服务连接关闭")
end)

-- 连接错误时
XMServiceData.RegisterErrorEvent(function()
    print("XM 服务连接错误")
end)

-- 收到未注册命令的消息时
XMServiceData.RegisterMessageEvent(function()
    print("收到 XM 消息")
end)
```

## 发送数据

### 普通命令

```lua
-- 加入发送缓存，等待连接就绪后自动批量发送
XMClient.Send("myCmd", { key = "value" })

-- 立即发送（仅在 WebSocket 已连接时有效）
XMClient.SendImm("myCmd", { key = "value" })
```

### 注册命令处理

```lua
-- 服务端下发 myCmd 时执行
XMClient.RegisterCmd("myCmd", function(datas)
    print("收到服务端命令:", datas)
end)
```

## 同步数据

同步数据用于需要在房间内所有玩家之间保持一致的数据。客户端调用 `Command.SendImm("_SyncData", datas)` 广播给房间内玩家，同时服务端也会下发同一份数据；只有两者 MD5 一致时才会触发事件。

```lua
local Command = require "framework.command"
local XMServiceData = require "quick.net.xm_service_data"

-- 注册同步数据事件
XMServiceData.RegisterSyncDataEvent(function(tag, message)
    print("同步数据 tag:", tag, "message:", message)
end)

-- 发送同步数据（所有玩家都会收到）
Command.SendImm("_SyncData", {
    tag = "playerData",
    id = 1,
    message = "some_data"
})
```

## 异步数据

异步数据仅由服务端下发给本地玩家，不需要房间广播。

```lua
local XMServiceData = require "quick.net.xm_service_data"

-- 注册异步数据事件
XMServiceData.RegisterAsyncDataEvent(function(tag, message)
    print("异步数据 tag:", tag, "message:", message)
end)
```

## 房间事件

```lua
XMServiceData.RegisterRoomEvent(function(name, event, data)
    print("房间事件:", name, event, data)
end)
```

## 完整示例

```lua
local XMClient = require "quick.net.xmclient"
local XMServiceData = require "quick.net.xm_service_data"
local Command = require "framework.command"

-- 1. 打开 XM 服务连接
XMClient.Open("game_guid_example", "ws://127.0.0.1/ws")

-- 2. 注册连接成功回调
XMServiceData.RegisterConnectEvent(function()
    print("已连接到 XM 服务器，用户:", XMServiceData.UserGuid)
end)

-- 3. 注册自定义命令
XMClient.RegisterCmd("saveArchive", function(datas)
    print("服务器返回存档结果:", datas.result)
end)

-- 4. 注册同步数据事件
XMServiceData.RegisterSyncDataEvent(function(tag, message)
    if tag == "archive" then
        print("收到房间同步存档:", message)
    end
end)

-- 5. 发送存档到服务器
XMClient.Send("saveArchive", {
    playerId = 0,
    data = "encoded_archive_string"
})

-- 6. 同步存档给房间内所有玩家
Command.SendImm("_SyncData", {
    tag = "archive",
    id = 1,
    message = "encoded_archive_string"
})
```

## 服务器存档 (Storage)

`scripts/quick/net/storage.lua` 是基于 XM 服务的服务器存档模块。数据保存在服务端，客户端通过 `Storage.SetXXX` 提交变更，通过 `Storage.GetXXX` 读取已加载的存档。

### 核心概念

- **服务器存档**：数据存储在服务端，本地只保存一份缓存。
- **`Set` 不必须**：服务器可以根据自定义命令或事件自行决定存档内容，客户端不一定要调用 `Set`。
- **`Get` 前提**：必须在 XM 服务连接成功、服务端下发存档数据后才能读取到有效值。

### API

| 函数 | 说明 |
|------|------|
| `Storage.SetString(player, key, value)` | 设置字符串存档值（value 长度不超过 64） |
| `Storage.SetInt(player, key, value)` | 设置整数存档值 |
| `Storage.SetReal(player, key, value)` | 设置实数存档值 |
| `Storage.GetString(player, key)` | 获取字符串存档值 |
| `Storage.GetInt(player, key)` | 获取整数存档值 |
| `Storage.GetReal(player, key)` | 获取实数存档值 |
| `Storage.Save(player)` | 将本地变动发送到服务端保存 |
| `Storage.Load(playerid, data)` | 由服务端下发存档时内部调用 |
| `Storage.Statistics(key, value)` | 发送整数统计埋点 |
| `Storage.StatisticsString(key, value)` | 发送字符串统计埋点 |

### 使用示例

```lua
local XMClient = require "quick.net.xmclient"
local XMServiceData = require "quick.net.xm_service_data"
local Storage = require "quick.net.storage"

-- 1. 打开 XM 服务
XMClient.Open("game_guid_example", "ws://127.0.0.1/ws")

-- 2. 等连接成功后，服务端会下发存档，此时才能正确 Get
XMServiceData.RegisterConnectEvent(function()
    print("已连接，用户:", XMServiceData.UserGuid)

    -- 读取服务端下发的存档
    local score = Storage.GetInt(GetLocalPlayer(), "score")
    print("当前积分:", score)
end)

-- 3. 客户端主动修改存档（可选，服务器也可以按事件自行存档）
Storage.SetInt(GetLocalPlayer(), "score", 100)
Storage.Save(GetLocalPlayer())

-- 4. 发送统计埋点
Storage.Statistics("login", 1)
Storage.StatisticsString("device", "pc")
```

## 注意事项

1. `XMClient.Open` 只需调用一次，内部会自动处理断线重连。
2. `XMClient.Send` 会缓存数据，连接就绪后自动批量发送；`SendImm` 仅在已连接时立即发送。
3. 同步数据通过底层 `Command.SendImm("_SyncData", ...)` 广播，会与服务端数据进行 MD5 双向校验，不一致时会调用 `XMClient.Quit()` 断开连接。
4. `XMServiceData.UserGuid` 在服务端返回 `login` 命令后才会赋值。
5. `XMServiceData.ReadyTime` 控制游戏开始触发时机，默认为一个极大值，由服务端或本地逻辑设置。
6. 所有通信数据默认经过 `lapi.serviceEncrypt` / `lapi.serviceDecrypt` 加密，需确保地图已正确配置证书。
7. `Storage.GetXXX` 必须在 XM 服务连接成功、服务端下发存档后才能读到有效数据。
