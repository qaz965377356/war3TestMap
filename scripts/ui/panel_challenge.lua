---[L3] 全整合主动挑战面板（「曜金黑曜」L2 抽屉，2 行 × 3 列共 6 大挑战）
---整合原魔法宝库 NPC 的黄金/经验/天赋挑战与传奇装备 Boss(T1~T5)/元素试炼碑/秘境哥布林；
---提供「开启后自动传送」（默认开）：点击挑战后自动关闭面板并传送发起者英雄至训练场门口。
---与装备中心 / 装备商城 / 军团强化共享顶部 4 页签并受 UiPool 严格互斥。

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local UiKit = require "ui.ui_kit"
local UiPool = require "ui.ui_pool"
local UiLayoutCfg = require "config.ui_layout_cfg"
local ChallengesCfg = require "config.challenges_cfg"

---@class PanelChallenge
local ChallengeUI = {}

local _panel = nil
local _cards = {}
local _statusTexts = {}
local _tierText = nil
local _autoTpBtn = nil
local _tpBtn = nil
local _autoTp = true
local _inited = false
local Defense_state_wave

local function statusText(entryState, busy, unlocked)
    if entryState == nil then
        return UiKit.Color("textSub", "-")
    end
    if not unlocked then
        return UiKit.Color("danger", "第 " .. entryState.wave .. " 波解锁")
    end
    if busy then
        return UiKit.Color("danger", "训练场占用中")
    end
    if not entryState.ready then
        return UiKit.Color("danger", "冷却 " .. entryState.remain .. "s")
    end
    return UiKit.Color("ok", "已就绪")
end

local function refresh()
    if _panel == nil or not UiPool.isVisible("challenge") then
        return
    end
    local Challenge = require "modules.challenge_system"
    local st = Challenge.getEntryStates()
    local wave = Defense_state_wave()

    if _tierText ~= nil and _tierText ~= 0 then
        local tierCfg = ChallengesCfg.gearTiers[st.gear.tier]
        local locked = ""
        if st.gear.tier >= st.gear.maxTier and st.gear.maxTier < 5 then
            locked = UiKit.Color("textSub", "（击败 T" .. st.gear.maxTier .. " 解锁下阶）")
        end
        Bridge.UI.setText(_tierText,
            UiKit.RarityColor(6, "传奇 Boss · " .. (tierCfg ~= nil and tierCfg.name or "T1")) .. " " .. locked)
    end

    local function setStatus(key, text)
        if _statusTexts[key] ~= nil then
            Bridge.UI.setText(_statusTexts[key], text)
        end
    end

    setStatus("gold",
        statusText(st.gold, st.busy, wave >= st.gold.wave) .. "  " .. UiKit.Color("gold", st.gold.cost .. "G"))
    setStatus("xp",
        statusText(st.xp, st.busy, wave >= st.xp.wave) .. "  " .. UiKit.Color("gold", st.xp.cost .. "G"))
    setStatus("gear",
        statusText(st.gear, st.busy, wave >= st.gear.wave) .. "  " .. UiKit.Color("gold", st.gear.cost .. "G"))
    setStatus("talent",
        statusText(st.talent, st.busy, wave >= st.talent.wave) .. "  " .. UiKit.Color("gold", st.talent.cost .. "G"))
    setStatus("trial",
        statusText(st.trial, st.busy, wave >= st.trial.wave) .. "  " .. UiKit.Color("cyan", "免费 · " .. ChallengesCfg.trial.need .. "次反应"))
    setStatus("goblin",
        statusText(st.goblin, st.busy, wave >= st.goblin.wave) .. "  " .. UiKit.Color("gold", st.goblin.cost .. "G"))

    if _autoTpBtn ~= nil then
        _autoTpBtn.setActive(_autoTp)
        _autoTpBtn.setText(_autoTp
            and UiKit.Color("ok", "开启后自动传送: 开")
            or UiKit.Color("textSub", "开启后自动传送: 关"))
    end
    if _tpBtn ~= nil then
        _tpBtn.setVisible(st.hasActive == true)
    end
end

Defense_state_wave = function()
    local Defense = require "modules.defense"
    return Defense.state.currentWave or 0
end

local function fireChallenge(action, payload)
    local tpPayload = payload or ""
    if _autoTp then
        if tpPayload == "" then
            tpPayload = "tp"
        else
            tpPayload = tpPayload .. ":tp"
        end
    end
    UiSync.request(action, tpPayload)
    if _autoTp then
        UiPool.close("challenge")
    end
end

local function build()
    if _inited or not Bridge.UI.isAvailable() then
        return
    end
    local gameUI = Bridge.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        return
    end
    _inited = true

    local cfgPos = UiLayoutCfg.hud.challengePanel
    _panel = UiKit.CreatePanel({
        name = "challenge_panel",
        w = cfgPos.w,
        h = cfgPos.h,
        pos = { anchor = Bridge.UI.Anchor.CENTER, x = cfgPos.x, y = cfgPos.y },
        drawerTab = "challenge",
        title = UiKit.Color("gold", "战场主动挑战 [F7]") .. "  " .. UiKit.Color("danger", "[!] 挑战期间波次不会暂停 · 结束按 F2 一秒回城"),
    })
    _panel.onClose(function()
        UiPool.close("challenge")
    end)

    local cardW, cardH = 0.172, 0.132
    local gapX, gapY = 0.010, 0.010
    local startX = (cfgPos.w - (3 * cardW + 2 * gapX)) / 2
    local startY = -0.060

    local defs = {
        {
            key = "gold", title = "黄金挑战", rarity = 2,
            icon = ChallengesCfg.challenges.gold.icon,
            desc = "召唤黄金首领|n击杀获大额金币",
            onClick = function() fireChallenge("challengeBuy", "gold") end,
        },
        {
            key = "xp", title = "经验挑战", rarity = 3,
            icon = ChallengesCfg.challenges.xp.icon,
            desc = "召唤高等级首领|n击杀获海量经验",
            onClick = function() fireChallenge("challengeBuy", "xp") end,
        },
        {
            key = "gear", title = "传奇装备 Boss", rarity = 6,
            icon = ChallengesCfg.challenges.gear.icon,
            desc = "T1~T5 阶位进阶|n必掉多件高阶/暗金装",
            onClick = function() fireChallenge("challengeBuy", "gear") end,
        },
        {
            key = "talent", title = "天赋挑战", rarity = 4,
            icon = ChallengesCfg.challenges.talent.icon,
            desc = "召唤天赋首领|n全员金卡三选一",
            onClick = function() fireChallenge("challengeBuy", "talent") end,
        },
        {
            key = "trial", title = "元素试炼碑", rarity = 3,
            icon = [[ReplaceableTextures\CommandButtons\BTNStarWand.blp]],
            desc = "30秒内 15 次元素反应|n全员天赋三选一",
            onClick = function() fireChallenge("challengeTrial", "") end,
        },
        {
            key = "goblin", title = "贪婪秘境", rarity = 5,
            icon = [[ReplaceableTextures\CommandButtons\BTNChestOfGold.blp]],
            desc = "25秒内击杀哥布林|n海量金币 + 全员洗炼石",
            onClick = function() fireChallenge("challengeGoblin", "") end,
        },
    }

    for i = 1, #defs do
        local def = defs[i]
        local col = (i - 1) % 3
        local row = math.floor((i - 1) / 3)
        local ox = startX + col * (cardW + gapX)
        local oy = startY - row * (cardH + gapY)

        local box = UiKit.CreateBox({
            name = "chal_card_" .. def.key,
            parent = _panel.root,
            w = cardW,
            h = cardH,
            borderTex = UiLayoutCfg.tex.borderSlate,
            fillTex = UiLayoutCfg.tex.fillSlate,
            inset = 0.0014,
        })
        Bridge.UI.setRelPos(box.root, Bridge.UI.Anchor.TOP_LEFT, _panel.root, Bridge.UI.Anchor.TOP_LEFT, ox, oy)

        local rTex = UiLayoutCfg.rarityTex[def.rarity] or UiLayoutCfg.tex.accentWhite
        local band = Bridge.UI.createBackdrop("chal_band_" .. def.key, box.root, rTex, cardW - 0.004, 0.0035)
        Bridge.UI.setRelPos(band, Bridge.UI.Anchor.TOP, box.root, Bridge.UI.Anchor.TOP, 0, -0.002)
        Bridge.UI.setIgnoreTrackEvents(band, true)

        local iconBox = UiKit.CreateBox({
            name = "chal_ibox_" .. def.key,
            parent = box.root,
            w = 0.036,
            h = 0.036,
            borderTex = rTex,
            fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0012,
            ignoreTrack = true,
        })
        Bridge.UI.setRelPos(iconBox.root, Bridge.UI.Anchor.TOP_LEFT, box.root, Bridge.UI.Anchor.TOP_LEFT, 0.008, -0.012)

        local icon = Bridge.UI.createBackdrop("chal_ico_" .. def.key, iconBox.root, def.icon, 0.031, 0.031)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.CENTER, iconBox.root, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local title = Bridge.UI.createText("chal_title_" .. def.key, box.root,
            UiKit.RarityColor(def.rarity, def.title), 0.0114, Bridge.UI.Align.LEFT, cardW - 0.056, 0.018)
        Bridge.UI.setRelPos(title, Bridge.UI.Anchor.TOP_LEFT, box.root, Bridge.UI.Anchor.TOP_LEFT, 0.050, -0.015)
        Bridge.UI.setIgnoreTrackEvents(title, true)

        local desc = Bridge.UI.createText("chal_desc_" .. def.key, box.root,
            UiKit.Color("textSub", def.desc), 0.0098, Bridge.UI.Align.LEFT_TOP, cardW - 0.016, 0.044)
        Bridge.UI.setRelPos(desc, Bridge.UI.Anchor.TOP_LEFT, box.root, Bridge.UI.Anchor.TOP_LEFT, 0.008, -0.054)
        Bridge.UI.setIgnoreTrackEvents(desc, true)

        local status = Bridge.UI.createText("chal_st_" .. def.key, box.root, "", 0.0098,
            Bridge.UI.Align.CENTER, cardW - 0.010, 0.018)
        Bridge.UI.setRelPos(status, Bridge.UI.Anchor.BOTTOM, box.root, Bridge.UI.Anchor.BOTTOM, 0, 0.006)
        Bridge.UI.setIgnoreTrackEvents(status, true)
        _statusTexts[def.key] = status

        local normalBorder = def.rarity >= 4 and rTex or UiLayoutCfg.tex.borderSlate
        box.setBorderTex(normalBorder)

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "chal_btn_" .. def.key, box.root, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, cardW, cardH)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, box.root)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, def.onClick)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                box.setBorderTex(UiLayoutCfg.tex.borderGoldBright)
                box.setFillTex(UiLayoutCfg.tex.fillSlateHover)
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                box.setBorderTex(normalBorder)
                box.setFillTex(UiLayoutCfg.tex.fillSlate)
            end)
        end
        _cards[def.key] = box
    end

    -- 阶位切换器
    local tierBar = UiKit.CreateBox({
        name = "chal_tierbar",
        parent = _panel.root,
        w = 0.534,
        h = 0.030,
        borderTex = UiLayoutCfg.tex.borderSlate,
        fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0012,
        ignoreTrack = true,
    })
    Bridge.UI.setRelPos(tierBar.root, Bridge.UI.Anchor.TOP, _panel.root, Bridge.UI.Anchor.TOP, 0, -0.342)

    _tierText = Bridge.UI.createText("chal_tier_txt", tierBar.root, "", 0.0106,
        Bridge.UI.Align.CENTER, 0.440, 0.020)
    Bridge.UI.setRelPos(_tierText, Bridge.UI.Anchor.CENTER, tierBar.root, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(_tierText, true)

    local function tierBtn(name, anchor, ox, label, delta)
        local b = UiKit.CreateButton({
            name = name,
            parent = _panel.root,
            w = 0.034,
            h = 0.022,
            text = UiKit.Color("gold", label),
            fontSize = 0.0116,
            style = "slate",
            onClick = function()
                local Challenge = require "modules.challenge_system"
                local nextTier = Challenge.getGearTier() + delta
                UiSync.request("challengeGearTier", tostring(nextTier))
            end,
        })
        Bridge.UI.setRelPos(b.root, anchor, tierBar.root, anchor, ox, 0)
    end
    tierBtn("chal_tier_prev", Bridge.UI.Anchor.LEFT, 0.005, "<", -1)
    tierBtn("chal_tier_next", Bridge.UI.Anchor.RIGHT, -0.005, ">", 1)

    -- 底部：自动传送开关 + 进行中传送按钮
    _autoTpBtn = UiKit.CreateButton({
        name = "chal_autotp_btn",
        parent = _panel.root,
        w = 0.172,
        h = 0.026,
        text = UiKit.Color("ok", "开启后自动传送: 开"),
        fontSize = 0.0104,
        style = "slate",
        active = true,
        onClick = function()
            _autoTp = not _autoTp
            refresh()
        end,
    })
    Bridge.UI.setRelPos(_autoTpBtn.root, Bridge.UI.Anchor.BOTTOM_LEFT, _panel.root, Bridge.UI.Anchor.BOTTOM_LEFT, 0.014, 0.010)

    _tpBtn = UiKit.CreateButton({
        name = "chal_tp_btn",
        parent = _panel.root,
        w = 0.160,
        h = 0.026,
        text = UiKit.Color("gold", "立即传送至挑战台"),
        fontSize = 0.0106,
        style = "gold",
        onClick = function()
            UiSync.request("challengeTeleport", "")
            UiPool.close("challenge")
        end,
    })
    Bridge.UI.setRelPos(_tpBtn.root, Bridge.UI.Anchor.BOTTOM_RIGHT, _panel.root, Bridge.UI.Anchor.BOTTOM_RIGHT, -0.014, 0.010)
    _tpBtn.setVisible(false)

    _panel.setVisible(false)
    UiPool.register("challenge", _panel.root, { layer = 2, group = "drawer", visible = false })

    Bridge.Timer.every(0.15, refresh)
    Bridge.Log.info("[ChallengeUI] 全整合主动挑战抽屉就绪（6 卡 + T1~T5 阶位 + 自动传送）")
end

function ChallengeUI.open()
    build()
    UiPool.open("challenge")
    refresh()
end

function ChallengeUI.close()
    UiPool.close("challenge")
end

function ChallengeUI.toggleModal()
    build()
    if UiPool.toggle("challenge") then
        refresh()
    end
end

return ChallengeUI
