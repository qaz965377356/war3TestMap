local xmapi = require "engine.xmapi"
local w3api = require "w3api"
local TimerAsyn = require "framework.timer_asyn"
local Leak = require "xmapi_leak"

---XMLeak 句柄统计调试面板
---仅用于本地开发调试，不要在正式版本默认加载。
---@class LeakUI
local LeakUI = {}

local debug_ui
local debug_timer
local ref_min_count = 0
local sys_min_count = 0
local unk_min_count = -1
local handle_track_enabled = false

local function refresh_debug_info()
    if debug_ui ~= nil then
        xmapi.XMFrameSetText(debug_ui, Leak.display(ref_min_count, sys_min_count, unk_min_count))
    end
end

local function create_debug_ui()
    if debug_ui ~= nil then
        return
    end

    debug_ui = xmapi.XMCreateFrameByTagName("TEXT", "DebugInfo", xmapi.XMGetGameUI(), "", 0)
    xmapi.XMFrameSetSize(debug_ui, 0.40, 0.40)
    xmapi.XMFrameSetEnable(debug_ui, false)
    xmapi.XMFrameSetPoint(
        debug_ui,
        xmapi.FramePoints.LEFT,
        xmapi.XMGetGameUI(),
        xmapi.FramePoints.LEFT,
        0.02,
        -0.08
    )
    xmapi.XMFrameSetFont(debug_ui, "Fonts\\dfst-m3u.ttf", 0.014, 1)
end

---显示句柄信息面板
---@param refMinCount integer? 引用句柄显示阈值
---@param sysMinCount integer? 系统句柄显示阈值
---@param unkMinCount integer? unknown 句柄显示阈值，传入 -1 隐藏
function LeakUI.ShowDebugInfoEx(refMinCount, sysMinCount, unkMinCount)
    ref_min_count = refMinCount or 0
    sys_min_count = sysMinCount or 0
    unk_min_count = unkMinCount
    if unk_min_count == nil then
        unk_min_count = -1
    end

    create_debug_ui()
    xmapi.XMFrameShow(debug_ui, true)

    if unk_min_count >= 0 and not handle_track_enabled then
        w3api.HandleTrack()
        handle_track_enabled = true
    end

    refresh_debug_info()
    if debug_timer == nil then
        debug_timer = TimerAsyn.Loop(2.00, refresh_debug_info)
    end
end

---显示所有正数引用统计，隐藏 unknown 统计
function LeakUI.ShowDebugInfo()
    LeakUI.ShowDebugInfoEx(0, 0, -1)
end

---关闭句柄信息面板
function LeakUI.CloseDebugInfo()
    if debug_timer ~= nil then
        TimerAsyn.DestroyTimer(debug_timer)
        debug_timer = nil
    end
    if debug_ui ~= nil then
        xmapi.XMFrameShow(debug_ui, false)
    end
end

---设置句柄信息面板位置
---@param point integer xmapi.FramePoints 中的锚点
---@param x number 绝对 X 坐标
---@param y number 绝对 Y 坐标
function LeakUI.SetDebugInfoPos(point, x, y)
    if debug_ui ~= nil then
        xmapi.XMFrameSetAbsolutePoint(debug_ui, point, x, y)
    end
end

return LeakUI
