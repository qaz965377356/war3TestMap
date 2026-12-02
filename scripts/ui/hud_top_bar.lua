---[L3] 顶部战局情报区（「曜金黑曜」高对比版本）
---三件套（预创建复用 + 0.15s 节流刷新；弹窗打开期间自动隐退防止遮挡）：
---  * 波次敌军词缀药丸 + 天赋「削弱敌人」常驻徽章（悬浮显示反制建议）
---  * 随机事件横幅（事件期间滑出，带进度条与本地定位按钮）
---  * 待选天赋角标（有未选天赋且三选一收起时显示，点击重开）

local Bridge = require "bridge.engine_bridge"
local UiKit = require "ui.ui_kit"
local UiPool = require "ui.ui_pool"
local UiLayoutCfg = require "config.ui_layout_cfg"
local Defense = require "modules.defense"

---@class HudTopBar
local TopBar = {}

local _inited = false
local _modalSuppressed = false
local MAX_AFFIX_PILLS = 3
local _affixPills = {}
local PILL_GAP = 0.164
local _banner = nil
local _badge = nil
local _hoveredAffix = nil

local EVENT_ICONS = {
    raid  = [[ReplaceableTextures\CommandButtons\BTNDeathCoil.blp]],
    gold  = [[ReplaceableTextures\CommandButtons\BTNChestOfGold.blp]],
    bless = [[ReplaceableTextures\CommandButtons\BTNHolyBolt.blp]],
}
local ICON_ENEMY_DEBUFF = [[ReplaceableTextures\CommandButtons\BTNCurse.blp]]

local function buildAffixPills(gameUI)
    for i = 1, MAX_AFFIX_PILLS do
        local w, h = 0.156, 0.032
        local box = UiKit.CreateBox({
            name = "hud_affix_" .. i,
            parent = gameUI,
            w = w,
            h = h,
            borderTex = UiLayoutCfg.tex.borderGold,
            fillTex = UiLayoutCfg.tex.fillObsidianHud,
            inset = 0.0014,
        })
        local icon = Bridge.UI.createBackdrop("hud_affix_icon_" .. i, box.root,
            [[ReplaceableTextures\CommandButtons\BTNOrbOfFire.blp]], 0.021, 0.021)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.LEFT, box.root, Bridge.UI.Anchor.LEFT, 0.006, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local text = Bridge.UI.createText("hud_affix_txt_" .. i, box.root, "", 0.0112,
            Bridge.UI.Align.LEFT, w - 0.036, 0.022)
        Bridge.UI.setRelPos(text, Bridge.UI.Anchor.LEFT, box.root, Bridge.UI.Anchor.LEFT, 0.030, 0)
        Bridge.UI.setIgnoreTrackEvents(text, true)

        _affixPills[i] = { root = box.root, box = box, icon = icon, text = text }
        box.setVisible(false)
    end
end

local function buildEventBanner(gameUI)
    local cfg = UiLayoutCfg.hud.eventBanner
    local box = UiKit.CreateBox({
        name = "hud_banner",
        parent = gameUI,
        w = cfg.w,
        h = cfg.h,
        borderTex = UiLayoutCfg.tex.borderGold,
        fillTex = UiLayoutCfg.tex.fillObsidianHud,
        inset = 0.0015,
        ignoreTrack = true,
    })
    local root = box.root
    Bridge.UI.setAbsPos(root, Bridge.UI.Anchor.TOP, cfg.x, cfg.y)

    local icon = Bridge.UI.createBackdrop("hud_banner_icon", root, EVENT_ICONS.raid, 0.026, 0.026)
    Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.LEFT, root, Bridge.UI.Anchor.LEFT, 0.008, 0)
    Bridge.UI.setIgnoreTrackEvents(icon, true)

    local title = Bridge.UI.createText("hud_banner_txt", root, "", 0.0114,
        Bridge.UI.Align.LEFT, cfg.w - 0.104, 0.018)
    Bridge.UI.setRelPos(title, Bridge.UI.Anchor.TOP_LEFT, root, Bridge.UI.Anchor.TOP_LEFT, 0.040, -0.005)
    Bridge.UI.setIgnoreTrackEvents(title, true)

    local progress = UiKit.CreateProgressBar({
        name = "hud_banner_bar", parent = root,
        w = cfg.w - 0.106, h = 0.007,
        fillTex = UiLayoutCfg.tex.barGold,
        relFrame = root, anchor = Bridge.UI.Anchor.BOTTOM_LEFT,
        relAnchor = Bridge.UI.Anchor.BOTTOM_LEFT, ox = 0.040, oy = 0.006,
    })

    local locBtn = UiKit.CreateButton({
        name = "hud_banner_loc",
        parent = root,
        w = 0.048,
        h = 0.026,
        text = UiKit.Color("gold", "定位"),
        fontSize = 0.0108,
        style = "gold",
        onClick = function()
            local ev = _banner ~= nil and _banner.ev or nil
            if ev ~= nil then
                local lp = Bridge.Player.localPlayer()
                if lp ~= nil then
                    Bridge.Player.panCamera(lp, ev.x, ev.y, 0.4)
                end
                Bridge.Player.pingMinimap(ev.x, ev.y, 3, 255, 210, 80)
            end
        end,
    })
    Bridge.UI.setRelPos(locBtn.root, Bridge.UI.Anchor.RIGHT, root, Bridge.UI.Anchor.RIGHT, -0.007, 0)

    _banner = { root = root, box = box, icon = icon, title = title, progress = progress, btn = locBtn, ev = nil }
    box.setVisible(false)
end

local function buildTalentBadge(gameUI)
    local cfg = UiLayoutCfg.hud.talentBadge
    local btnObj = UiKit.CreateButton({
        name = "hud_badge",
        parent = gameUI,
        w = cfg.w,
        h = cfg.h,
        text = UiKit.Color("gold", "待选天赋 x1"),
        fontSize = 0.0112,
        style = "tab",
        active = true,
        icon = [[ReplaceableTextures\CommandButtons\BTNTomeOfRetraining.blp]],
        iconSize = 0.019,
        onClick = function()
            local Talent = require "modules.talent_system"
            Talent.showPanel()
        end,
    })
    Bridge.UI.setAbsPos(btnObj.root, Bridge.UI.Anchor.TOP, cfg.x, cfg.y)
    btnObj.setVisible(false)
    _badge = btnObj
end

local function hideAll()
    for i = 1, MAX_AFFIX_PILLS do
        if _affixPills[i] ~= nil then
            _affixPills[i].box.setVisible(false)
        end
    end
    if _banner ~= nil then
        _banner.box.setVisible(false)
    end
    if _badge ~= nil then
        _badge.setVisible(false)
    end
    UiKit.HideTooltip()
end

local function refresh()
    local lp = Bridge.Player.localPlayer()
    if lp == nil then
        return false
    end
    if _modalSuppressed or UiPool.topModal() ~= nil then
        hideAll()
        return
    end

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
                hex = "f87171"
                icon = ICON_ENEMY_DEBUFF
                pill.box.setBorderTex(UiLayoutCfg.tex.accentRed)
                pill.affix = {
                    name = "削弱敌人",
                    color = hex,
                    desc = string.format("天赋生效中：全体敌方攻击 -%d%%、生命 -%d%%（新生成敌人同步受影响）",
                        math.floor((1 - (d.dmgMult or 1)) * 100 + 0.5),
                        math.floor((1 - (d.hpMult or 1)) * 100 + 0.5)),
                    counter = "选择更多「削弱敌人」天赋可继续叠加（有下限）",
                }
            else
                local affix = entry.data
                name = "词缀 · " .. affix.name
                hex = string.lower(affix.color or "ffd166")
                icon = affix.icon
                pill.box.setBorderTex(UiLayoutCfg.tex.accentOrange)
                pill.affix = affix
            end
            if icon ~= nil and pill.icon ~= nil then
                Bridge.UI.setTexture(pill.icon, icon)
            end
            Bridge.UI.setText(pill.text, Bridge.Util.colorText(hex, name))
            local pillX = cfgAffix.x + (i - (count + 1) / 2) * PILL_GAP
            Bridge.UI.setAbsPos(pill.root, Bridge.UI.Anchor.TOP, pillX, pillY)
            pill.box.setVisible(true)
        else
            pill.box.setVisible(false)
            pill.affix = nil
        end
    end

    local hovered = _hoveredAffix
    if hovered ~= nil then
        UiKit.ShowTooltip(
            Bridge.Util.colorText(string.lower(hovered.color or "ffd166"), "词缀 · " .. hovered.name),
            (hovered.desc or "") .. "|n"
                .. UiKit.Color("gold", hovered.counter or ""),
            0.28, pillY - 0.042, 0.24, 0.088)
    end

    local ev = Waves.getActiveEvent()
    if ev ~= nil then
        _banner.ev = ev
        if _banner.icon ~= nil then
            Bridge.UI.setTexture(_banner.icon, EVENT_ICONS[ev.key] or EVENT_ICONS.raid)
        end
        local remainText = ev.total ~= nil and ev.total > 0
            and string.format("（%d/%d）", ev.total - ev.remain, ev.total) or ""
        Bridge.UI.setText(_banner.title,
            UiKit.Color("gold", "【" .. ev.name .. "】")
            .. UiKit.Color("textMain", ev.desc .. remainText))
        local ratio = 0
        if ev.total ~= nil and ev.total > 0 then
            ratio = 1 - (ev.remain / ev.total)
        else
            local totalSpan = 6.0
            ratio = 1 - math.max(0, ev.expireAt - os.clock()) / totalSpan
        end
        _banner.progress.setRatio(ratio)
        _banner.box.setVisible(true)
    else
        _banner.box.setVisible(false)
    end

    local Talent = require "modules.talent_system"
    local pending = Talent.getPendingCount(lp)
    if pending > 0 and not Talent.isPanelVisible() then
        _badge.setText(UiKit.Color("gold", "待选天赋 x" .. pending))
        _badge.setVisible(true)
    else
        _badge.setVisible(false)
    end
end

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

    for i = 1, MAX_AFFIX_PILLS do
        local pill = _affixPills[i]
        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "hud_affix_btn_" .. i, pill.root, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, 0.156, 0.032)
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

    UiPool.onModalStateChanged(function(isOpen)
        _modalSuppressed = isOpen == true
        if _modalSuppressed then
            _hoveredAffix = nil
            hideAll()
        else
            refresh()
        end
    end)

    Bridge.Timer.every(0.15, refresh)
    Bridge.Log.info("[TopBar] 顶部战局情报区（曜金黑曜）就绪")
end

return TopBar
