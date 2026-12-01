---[L1] 开发期配置热重载（仅本地单人调试开启，联机/发布环境严格关闭）
---约定 config/*.lua 为纯无状态数据表：聊天输入 -reload 自动清除对应 package.loaded
---并重载，随后通知 UI 层重读坐标/配色表，实现不重启魔兽调平衡与调界面。
---
---开关来源：Bridge.DEBUG_MODE（开发环境手动置 true；多人模式强制忽略）。

local Bridge = require "bridge.engine_bridge"

---@class HotReload
local HotReload = {}

---@type string[] 可热重载的模块名（与 config/ 目录一一对应）
local RELOADABLE = {
    "config.heroes_cfg",
    "config.skills_cfg",
    "config.upgrades_cfg",
    "config.waves_cfg",
    "config.talents_cfg",
    "config.challenges_cfg",
    "config.items_cfg",
    "config.ui_layout_cfg",
    "config.balance_cfg",
    "config.buff_vfx_cfg",
    "config.init",
}

---重载全部 config 表
---@return integer 成功重载数量
function HotReload.reloadConfig()
    local count = 0
    for i = 1, #RELOADABLE do
        local name = RELOADABLE[i]
        package.loaded[name] = nil
        local ok, result = pcall(require, name)
        if ok then
            count = count + 1
        else
            Bridge.Log.error("[HotReload] 重载 " .. name .. " 失败: " .. tostring(result))
        end
    end
    -- 通知 UI 层重读坐标/配色（订阅方按需刷新，无订阅方时静默）
    Bridge.Event.emit("config_reloaded")
    return count
end

---初始化（仅 DEBUG_MODE 且单人时生效）
function HotReload.init()
    if not Bridge.DEBUG_MODE then
        Bridge.Log.info("[HotReload] DEBUG_MODE 未开启，配置热重载不可用")
        return
    end
    local BridgePlayers = Bridge.Player
    Bridge.Event.onChat("-reload", true, function(p)
        -- 多人环境强制拒绝，防止各端重载时序不一致引发异步
        local users = BridgePlayers.activeUsers()
        if #users > 1 then
            BridgePlayers.msg(p, Bridge.Util.colorText("ff6666", "多人模式下 -reload 已禁用。"), 4)
            return
        end
        local count = HotReload.reloadConfig()
        BridgePlayers.msg(p, Bridge.Util.colorText("66ff66",
            string.format("已热重载 %d 张配置表（config/*）。", count)), 5)
    end)
    Bridge.Log.info("[HotReload] 配置热重载已开启（聊天输入 -reload；仅限单人调试）")
end

return HotReload
