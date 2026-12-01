---[L3] 顶部战局情报区（规格书 组件 A）
---三件套（全部预创建复用 + 0.15s 节流刷新，严禁每帧建帧）：
---  * 波次敌军词缀条：第 5 波起显示 1~2 个药丸徽章，悬浮显示效果与反制建议（Tooltip）
---  * 随机事件横幅：事件期间滑出（标题 + 进度条 + 定位按钮，镜头平移纯本地）
---  * 待选天赋角标：有未选天赋且弹窗被收起时显示，点击重开三选一弹窗

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local UiKit = require "ui.ui_kit"
local UiLayoutCfg = require "config.ui_layout_cfg"
local Config = require "config.init"

---@class HudTopBar
local TopBar = {}

local _inited = false
-- 词缀徽章（最多 2 个，预创建）
local _affixPills = {} -- { root, text }
-- 事件横幅
local _banner = nil -- { root, title, btn, progress }
-- 待选天赋角标
local _badge = nil -- { root, text, btn }
local _hoveredAffix = nil -- 悬浮中的词缀定义

---构建词缀药丸（预创建 2 个）
local function buildAffixPills(gameUI)
    local cfg = UiLayoutCfg.hud.affixBar
    for i = 1, 2 do
        local root = Bridge.UI.createBackdrop("hud_affix_" .. i, gameUI, UiLayoutCfg.tex.cardTex, 0.115, 0.026)
        Bridge.UI.setAlpha(root, 210)
        local text = Bridge.UI.createText("hud_affix_txt_" .. i, root, "", 0.0092,
            Bridge.UI.Align.CENTER, 0.112, 0.020)
        Bridge.UI.setRelPos(text, Bridge.UI.Anchor.CENTER, root, Bridge.UI.Anchor.CENTER, 0, 0)
        _affixPills[i] = { root = root, text = text }
        Bridge.UI.setVisible(root, false)
    end
end

---构建事件横幅（标题 + 进度条 + 定位按钮）
local function buildEventBanner(gameUI)
    local cfg = UiLayoutCfg.hud.eventBanner
    local root = Bridge.UI.createBackdrop("hud_banner", gameUI, UiLayoutCfg.tex.panelTex, cfg.w, cfg.h)
    Bridge.UI.setAlpha(root, 235)
    local dark = Bridge.UI.createBackdrop("hud_banner_dark", root, UiLayoutCfg.tex.darkBg, cfg.w, cfg.h)
    Bridge.UI.setAlpha(dark, 140)
    if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
        Bridge.japi.DzFrameSetAllPoints(dark, root)
    end

    local title = Bridge.UI.createText("hud_banner_txt", root, "", 0.0105,
        Bridge.UI.Align.CENTER, cfg.w - 0.06, 0.018)
    Bridge.UI.setRelPos(title, Bridge.UI.Anchor.TOP, root, Bridge.UI.Anchor.TOP, 0, -0.003)

    local progress = UiKit.CreateProgressBar({
        name = "hud_banner_bar", parent = root,
        w = cfg.w - 0.08, h = 0.005,
        relFrame = root, anchor = Bridge.UI.Anchor.BOTTOM, oy = 0.004,
    })

    -- [定位] 按钮（镜头平移纯本地视觉，禁光标遮挡）
    local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "hud_banner_loc", root, "", 0)
    if btn ~= nil and btn ~= 0 then
        Bridge.japi.DzFrameSetSize(btn, 0.034, 0.020)
        Bridge.UI.setRelPos(btn, Bridge.UI.Anchor.RIGHT, root, Bridge.UI.Anchor.RIGHT, -0.004, 0)
        local btnTxt = Bridge.UI.createText("hud_banner_loc_txt", btn,
            Bridge.Util.colorText("f5c451", "定位"), 0.0088, Bridge.UI.Align.CENTER, 0.034, 0.016)
        Bridge.UI.setRelPos(btnTxt, Bridge.UI.Anchor.CENTER, btn, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
            local ev = _banner ~= nil and _banner.ev or nil
            if ev ~= nil then
                local lp = Bridge.Player.localPlayer()
                if lp ~= nil then
                    Bridge.Player.panCamera(lp, ev.x, ev.y, 0.4)
                end
                Bridge.Player.pingMinimap(ev.x, ev.y, 3, 255, 210, 80)
            end
        end)
    end

    _banner = { root = root, title = title, progress = progress, btn = btn, ev = nil }
    Bridge.UI.setVisible(root, false)
end

---构建待选天赋角标
local function buildTalentBadge(gameUI)
    local cfg = UiLayoutCfg.hud.talentBadge
    local root = Bridge.UI.createBackdrop("hud_badge", gameUI, UiLayoutCfg.tex.cardTex, cfg.w, cfg.h)
    Bridge.UI.setAlpha(root, 235)
    local text = Bridge.UI.createText("hud_badge_txt", root, "", 0.0095,
        Bridge.UI.Align.CENTER, cfg.w, 0.020)
    Bridge.UI.setRelPos(text, Bridge.UI.Anchor.CENTER, root, Bridge.UI.Anchor.CENTER, 0, 0)
    local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "hud_badge_btn", root, "", 0)
    if btn ~= nil and btn ~= 0 then
        Bridge.japi.DzFrameSetSize(btn, cfg.w, cfg.h)
        if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
            Bridge.japi.DzFrameSetAllPoints(btn, root)
        end
        Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
            local Talent = require "modules.talent_system"
            Talent.showPanel()
        end)
        Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
            Bridge.UI.setAlpha(root, 255)
        end)
        Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
            Bridge.UI.setAlpha(root, 235)
        end)
    end
    _badge = { root = root, text = text, btn = btn }
    Bridge.UI.setVisible(root, false)
end

---刷新（0.15s 节流；纯本地视觉渲染，读取同步状态）
local function refresh()
    if Bridge.Player.localPlayer() == nil then
        return false
    end
    local lp = Bridge.Player.localPlayer()
    local pid = Bridge.Player.idOf(lp)

    -- 1) 词缀徽章
    local Waves = require "modules.wave_director"
    local affixes = Waves.getCurrentAffixes()
    local pillY = UiLayoutCfg.hud.affixBar.y
    for i = 1, 2 do
        local pill = _affixPills[i]
        local affix = affixes[i]
        if affix ~= nil then
            local hex = string.lower(affix.color or "ffaa00")
            Bridge.japi.DzFrameSetText(pill.text,
                Bridge.Util.colorText(hex, "☠ " .. affix.name))
            Bridge.UI.setAbsPos(pill.root, Bridge.UI.Anchor.TOP,
                UiLayoutCfg.hud.affixBar.x + (i - 1) * 0.122 - (i - 1) * 0.006, pillY)
            Bridge.UI.setVisible(pill.root, true)
            pill.affix = affix
        else
            Bridge.UI.setVisible(pill.root, false)
            pill.affix = nil
        end
    end
    -- 词缀悬浮 → UiKit Tooltip（效果 + 反制建议）
    local hovered = _hoveredAffix
    if hovered ~= nil then
        UiKit.ShowTooltip(
            Bridge.Util.colorText(string.lower(hovered.color or "ffaa00"), "词缀 · " .. hovered.name),
            (hovered.desc or "") .. "|n"
                .. Bridge.Util.colorText(string.lower(UiLayoutCfg.colors.gold), hovered.counter or ""),
            0.30, pillY - 0.045, 0.22)
    end

    -- 2) 事件横幅
    local ev = Waves.getActiveEvent()
    if ev ~= nil then
        _banner.ev = ev
        local remainText = ev.total ~= nil and ev.total > 0
            and string.format("（%d/%d）", ev.total - ev.remain, ev.total) or ""
        Bridge.japi.DzFrameSetText(_banner.title,
            Bridge.Util.colorText("f5c451", "【" .. ev.name .. "】")
            .. Bridge.Util.colorText("f2ede4", ev.desc .. remainText))
        local ratio = 0
        if ev.total ~= nil and ev.total > 0 then
            ratio = 1 - (ev.remain / ev.total)
        else
            local totalSpan = 6.0
            ratio = 1 - math.max(0, ev.expireAt - os.clock()) / totalSpan
        end
        _banner.progress.setRatio(ratio)
        Bridge.UI.setVisible(_banner.root, true)
    else
        Bridge.UI.setVisible(_banner.root, false)
    end

    -- 3) 待选天赋角标（队列非空且天赋弹窗隐藏时显示）
    local Talent = require "modules.talent_system"
    local pending = Talent.getPendingCount(lp)
    if pending > 0 then
        Bridge.japi.DzFrameSetText(_badge.text,
            Bridge.Util.colorText("f5c451", "✦ 待选天赋 ×" .. pending))
        Bridge.UI.setVisible(_badge.root, true)
    else
        Bridge.UI.setVisible(_badge.root, false)
    end
end

---初始化（hero_select 选人结束后调用；幂等）
function TopBar.init()
    if _inited then
        return
    end
    if not Bridge.UI.isAvailable() then
        return
    end
    local gameUI = Bridge.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        return
    end
    _inited = true

    UiKit.InitTooltip(gameUI)
    buildAffixPills(gameUI)
    buildEventBanner(gameUI)
    buildTalentBadge(gameUI)

    -- 词缀徽章悬浮绑定（读取 pill.affix 供 Tooltip）
    for i = 1, 2 do
        local pill = _affixPills[i]
        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "hud_affix_btn_" .. i, pill.root, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, 0.115, 0.026)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, pill.root)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                _hoveredAffix = pill.affix
                refresh()
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                _hoveredAffix = nil
                UiKit.HideTooltip()
            end)
        end
    end

    Bridge.Timer.every(0.15, refresh)
    Bridge.Log.info("[TopBar] 顶部战局情报区就绪（词缀徽章 / 事件横幅 / 待选天赋角标）")
end

return TopBar
