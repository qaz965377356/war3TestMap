---[L3] 顶部战局情报区（规格书 组件 A）
---三件套（全部预创建复用 + 0.15s 节流刷新，严禁每帧建帧）：
---  * 波次敌军词缀条：显示 1~2 个药丸徽章 + 天赋「削弱敌人」常驻徽章，悬浮显示效果与反制建议（Tooltip）
---  * 随机事件横幅：事件期间滑出（标题 + 进度条 + 定位按钮，镜头平移纯本地）
---  * 待选天赋角标：有未选天赋且弹窗被收起时显示，点击重开三选一弹窗

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local UiKit = require "ui.ui_kit"
local UiLayoutCfg = require "config.ui_layout_cfg"
local Config = require "config.init"
local Defense = require "modules.defense"

---@class HudTopBar
local TopBar = {}

local _inited = false
local MAX_AFFIX_PILLS = 3 -- 最多 2 个波次词缀 + 1 个天赋「削弱敌人」常驻徽章
-- 词缀徽章（预创建，见 MAX_AFFIX_PILLS）
local _affixPills = {} -- { root, text }
local PILL_GAP = 0.156 -- 徽章间距（宽 0.148 + 间隔 0.008）
-- 事件横幅
local _banner = nil -- { root, title, btn, progress }
-- 待选天赋角标
local _badge = nil -- { root, text, btn }
local _hoveredAffix = nil -- 悬浮中的词缀定义

local EVENT_ICONS = {
    raid  = [[ReplaceableTextures\CommandButtons\BTNDeathCoil.blp]],
    gold  = [[ReplaceableTextures\CommandButtons\BTNChestOfGold.blp]],
    bless = [[ReplaceableTextures\CommandButtons\BTNHolyBolt.blp]],
}
local ICON_ENEMY_DEBUFF = [[ReplaceableTextures\CommandButtons\BTNCurse.blp]]

---构建词缀药丸（预创建 MAX_AFFIX_PILLS 个）
local function buildAffixPills(gameUI)
    for i = 1, MAX_AFFIX_PILLS do
        local w, h = 0.148, 0.030
        local root = Bridge.UI.createBackdrop("hud_affix_" .. i, gameUI, UiLayoutCfg.tex.panelTex, w, h)
        Bridge.UI.setAlpha(root, 240)
        local dark = Bridge.UI.createBackdrop("hud_affix_dark_" .. i, root, UiLayoutCfg.tex.darkBg, w - 0.008, h - 0.008)
        Bridge.UI.setAlpha(dark, 215)
        Bridge.UI.setRelPos(dark, Bridge.UI.Anchor.CENTER, root, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(dark, true)
        local icon = Bridge.UI.createBackdrop("hud_affix_icon_" .. i, root,
            [[ReplaceableTextures\CommandButtons\BTNOrbOfFire.blp]], 0.020, 0.020)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.LEFT, root, Bridge.UI.Anchor.LEFT, 0.006, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)
        local text = Bridge.UI.createText("hud_affix_txt_" .. i, root, "", 0.0102,
            Bridge.UI.Align.LEFT, w - 0.034, 0.020)
        Bridge.UI.setRelPos(text, Bridge.UI.Anchor.LEFT, root, Bridge.UI.Anchor.LEFT, 0.028, 0)
        Bridge.UI.setIgnoreTrackEvents(text, true)
        _affixPills[i] = { root = root, dark = dark, icon = icon, text = text }
        Bridge.UI.setVisible(root, false)
    end
end

---构建事件横幅（事件图标 + 标题 + 进度条 + 定位按钮）
local function buildEventBanner(gameUI)
    local cfg = UiLayoutCfg.hud.eventBanner
    local root = Bridge.UI.createBackdrop("hud_banner", gameUI, UiLayoutCfg.tex.panelTex, cfg.w, cfg.h)
    Bridge.UI.setAlpha(root, 245)
    Bridge.UI.setAbsPos(root, Bridge.UI.Anchor.TOP, cfg.x, cfg.y)
    Bridge.UI.setIgnoreTrackEvents(root, true)
    local dark = Bridge.UI.createBackdrop("hud_banner_dark", root, UiLayoutCfg.tex.darkBg, cfg.w - 0.010, cfg.h - 0.010)
    Bridge.UI.setAlpha(dark, 215)
    Bridge.UI.setRelPos(dark, Bridge.UI.Anchor.CENTER, root, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(dark, true)

    local icon = Bridge.UI.createBackdrop("hud_banner_icon", root, EVENT_ICONS.raid, 0.024, 0.024)
    Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.LEFT, root, Bridge.UI.Anchor.LEFT, 0.008, 0)
    Bridge.UI.setIgnoreTrackEvents(icon, true)

    local title = Bridge.UI.createText("hud_banner_txt", root, "", 0.0108,
        Bridge.UI.Align.LEFT, cfg.w - 0.094, 0.018)
    Bridge.UI.setRelPos(title, Bridge.UI.Anchor.TOP_LEFT, root, Bridge.UI.Anchor.TOP_LEFT, 0.038, -0.005)
    Bridge.UI.setIgnoreTrackEvents(title, true)

    local progress = UiKit.CreateProgressBar({
        name = "hud_banner_bar", parent = root,
        w = cfg.w - 0.096, h = 0.007,
        relFrame = root, anchor = Bridge.UI.Anchor.BOTTOM_LEFT,
        relAnchor = Bridge.UI.Anchor.BOTTOM_LEFT, ox = 0.038, oy = 0.006,
    })

    -- [定位] 按钮（镜头平移纯本地视觉，禁光标遮挡）
    local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "hud_banner_loc", root, "", 0)
    if btn ~= nil and btn ~= 0 then
        Bridge.japi.DzFrameSetSize(btn, 0.044, 0.024)
        Bridge.UI.setRelPos(btn, Bridge.UI.Anchor.RIGHT, root, Bridge.UI.Anchor.RIGHT, -0.007, 0)
        local btnBg = Bridge.UI.createBackdrop("hud_banner_loc_bg", btn, UiLayoutCfg.tex.cardTex, 0.044, 0.024)
        Bridge.UI.setAlpha(btnBg, 235)
        if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
            Bridge.japi.DzFrameSetAllPoints(btnBg, btn)
        end
        Bridge.UI.setIgnoreTrackEvents(btnBg, true)
        local btnTxt = Bridge.UI.createText("hud_banner_loc_txt", btn,
            Bridge.Util.colorText("f5c451", "定位"), 0.0095, Bridge.UI.Align.CENTER, 0.042, 0.018)
        Bridge.UI.setRelPos(btnTxt, Bridge.UI.Anchor.CENTER, btn, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(btnTxt, true)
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

    _banner = { root = root, dark = dark, icon = icon, title = title, progress = progress, btn = btn, ev = nil }
    Bridge.UI.setVisible(root, false)
end

---构建待选天赋角标
local function buildTalentBadge(gameUI)
    local cfg = UiLayoutCfg.hud.talentBadge
    local root = Bridge.UI.createBackdrop("hud_badge", gameUI, UiLayoutCfg.tex.panelTex, cfg.w, cfg.h)
    Bridge.UI.setAlpha(root, 245)
    Bridge.UI.setAbsPos(root, Bridge.UI.Anchor.TOP, cfg.x, cfg.y)
    Bridge.UI.setIgnoreTrackEvents(root, true)
    local dark = Bridge.UI.createBackdrop("hud_badge_dark", root, UiLayoutCfg.tex.darkBg, cfg.w - 0.008, cfg.h - 0.008)
    Bridge.UI.setAlpha(dark, 215)
    Bridge.UI.setRelPos(dark, Bridge.UI.Anchor.CENTER, root, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(dark, true)
    local icon = Bridge.UI.createBackdrop("hud_badge_icon", root,
        [[ReplaceableTextures\CommandButtons\BTNTomeOfRetraining.blp]], 0.018, 0.018)
    Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.LEFT, root, Bridge.UI.Anchor.LEFT, 0.007, 0)
    Bridge.UI.setIgnoreTrackEvents(icon, true)
    local text = Bridge.UI.createText("hud_badge_txt", root, "", 0.0102,
        Bridge.UI.Align.LEFT, cfg.w - 0.034, 0.020)
    Bridge.UI.setRelPos(text, Bridge.UI.Anchor.LEFT, root, Bridge.UI.Anchor.LEFT, 0.028, 0)
    Bridge.UI.setIgnoreTrackEvents(text, true)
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
            Bridge.UI.setAlpha(root, 245)
        end)
    end
    _badge = { root = root, dark = dark, icon = icon, text = text, btn = btn }
    Bridge.UI.setVisible(root, false)
end

---刷新（0.15s 节流；纯本地视觉渲染，读取同步状态）
local function refresh()
    if Bridge.Player.localPlayer() == nil then
        return false
    end
    local lp = Bridge.Player.localPlayer()
    local pid = Bridge.Player.idOf(lp)

    -- 1) 词缀徽章（波次词缀最多 2 个）+ 天赋「削弱敌人」常驻徽章（全局敌方减益的可见表现）
    local Waves = require "modules.wave_director"
    local affixes = Waves.getCurrentAffixes()
    local cfgAffix = UiLayoutCfg.hud.affixBar
    local pillY = cfgAffix.y
    local entries = {}
    local affixCount = #affixes
    if affixCount > 2 then
        affixCount = 2
    end
    for i = 1, affixCount do
        entries[#entries + 1] = { kind = "affix", data = affixes[i] }
    end
    local debuff = Defense.state.enemyDebuff
    if debuff ~= nil and ((debuff.dmgMult or 1) < 1 or (debuff.hpMult or 1) < 1) then
        entries[#entries + 1] = { kind = "debuff", data = debuff }
    end
    local count = #entries
    for i = 1, MAX_AFFIX_PILLS do
        local pill = _affixPills[i]
        local entry = i <= count and entries[i] or nil
        if entry ~= nil then
            local name, hex, icon
            if entry.kind == "debuff" then
                local d = entry.data
                name = string.format("敌方 攻-%d%% 血-%d%%",
                    math.floor((1 - (d.dmgMult or 1)) * 100 + 0.5),
                    math.floor((1 - (d.hpMult or 1)) * 100 + 0.5))
                hex = "ff6a3d"
                icon = ICON_ENEMY_DEBUFF
                -- 复用词缀 Tooltip 通道：名称 / 说明 / 反制
                pill.affix = {
                    name = "削弱敌人",
                    color = hex,
                    desc = string.format("天赋生效中：全体敌方攻击 -%d%%、生命 -%d%%（新生成敌人同样受影响）",
                        math.floor((1 - (d.dmgMult or 1)) * 100 + 0.5),
                        math.floor((1 - (d.hpMult or 1)) * 100 + 0.5)),
                    counter = "选择更多「削弱敌人」天赋可继续叠加（有下限）",
                }
            else
                local affix = entry.data
                name = "[词缀] " .. affix.name
                hex = string.lower(affix.color or "ffaa00")
                icon = affix.icon
                pill.affix = affix
            end
            if icon ~= nil and pill.icon ~= nil then
                Bridge.UI.setTexture(pill.icon, icon)
            end
            Bridge.japi.DzFrameSetText(pill.text, Bridge.Util.colorText(hex, name))
            local pillX = cfgAffix.x + (i - (count + 1) / 2) * PILL_GAP
            Bridge.UI.setAbsPos(pill.root, Bridge.UI.Anchor.TOP, pillX, pillY)
            Bridge.UI.setVisible(pill.root, true)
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
        if _banner.icon ~= nil then
            Bridge.UI.setTexture(_banner.icon, EVENT_ICONS[ev.key] or EVENT_ICONS.raid)
        end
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
    if pending > 0 and not Talent.isPanelVisible() then
        Bridge.japi.DzFrameSetText(_badge.text,
            Bridge.Util.colorText("f5c451", "[天赋] 待选天赋 x" .. pending))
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
    for i = 1, MAX_AFFIX_PILLS do
        local pill = _affixPills[i]
        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "hud_affix_btn_" .. i, pill.root, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, 0.148, 0.030)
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
