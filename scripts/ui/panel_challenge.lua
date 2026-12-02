---[L3] 主动挑战面板（「曜金黑曜」L2 抽屉）
---三张横向挑战卡：传奇装备 Boss（T1~T5 阶位切换器）/ 元素试炼碑 / 秘境哥布林。
---与装备/商城/补给/军团抽屉共享顶部 5 页签并受 UiPool 严格互斥。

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
local _tierText = nil
local _bossStatus = nil
local _trialStatus = nil
local _goblinStatus = nil
local _tpBtn = nil
local _inited = false
local Defense_state_wave

local function statusText(entryState, busy, unlocked)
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

    if _tierText ~= nil and _tierText ~= 0 then
        local tierCfg = ChallengesCfg.gearTiers[st.gear.tier]
        local locked = ""
        if st.gear.tier >= st.gear.maxTier then
            locked = UiKit.Color("textSub", "（击败 T" .. st.gear.maxTier .. " 解锁下阶）")
        end
        Bridge.UI.setText(_tierText,
            UiKit.RarityColor(6, "传奇 Boss · " .. (tierCfg ~= nil and tierCfg.name or "T1")) .. " " .. locked)
    end
    if _bossStatus ~= nil then
        Bridge.UI.setText(_bossStatus,
            statusText(st.gear, st.busy, Defense_state_wave() >= st.gear.wave)
            .. "  " .. UiKit.Color("gold", st.gear.cost .. "G"))
    end
    if _trialStatus ~= nil then
        Bridge.UI.setText(_trialStatus,
            statusText(st.trial, st.busy, Defense_state_wave() >= st.trial.wave)
            .. "  " .. UiKit.Color("cyan", "免费 · " .. ChallengesCfg.trial.need .. "次反应"))
    end
    if _goblinStatus ~= nil then
        Bridge.UI.setText(_goblinStatus,
            statusText(st.goblin, st.busy, Defense_state_wave() >= st.goblin.wave)
            .. "  " .. UiKit.Color("gold", st.goblin.cost .. "G · " .. ChallengesCfg.goblin.window .. "s内击杀"))
    end
    if _tpBtn ~= nil then
        _tpBtn.setVisible(st.hasActive == true)
    end
end

Defense_state_wave = function()
    local Defense = require "modules.defense"
    return Defense.state.currentWave or 0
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
        title = UiKit.Color("gold", "战场主动挑战") .. "  " .. UiKit.Color("danger", "[!] 开启挑战不会暂停波次倒计时"),
    })
    _panel.onClose(function()
        UiPool.close("challenge")
    end)

    local cardW = 0.162
    local gap = 0.012
    local defs = {
        {
            key = "boss", title = "传奇装备 Boss", rarity = 6,
            icon = [[ReplaceableTextures\CommandButtons\BTNThoriumArmor.blp]],
            desc = "T1~T5 阶位随击败进阶|n必掉多件高阶神装",
            onClick = function() UiSync.request("challengeBuy", "gear") end,
        },
        {
            key = "trial", title = "元素试炼碑", rarity = 3,
            icon = [[ReplaceableTextures\CommandButtons\BTNStarWand.blp]],
            desc = "30秒内完成 15 次元素反应|n-> 全员天赋三选一",
            onClick = function() UiSync.request("challengeTrial", "") end,
        },
        {
            key = "goblin", title = "贪婪秘境", rarity = 5,
            icon = [[ReplaceableTextures\CommandButtons\BTNChestOfGold.blp]],
            desc = "25秒内击杀运宝哥布林|n-> 海量金币 + 洗炼石",
            onClick = function() UiSync.request("challengeGoblin", "") end,
        },
    }
    for i = 1, #defs do
        local def = defs[i]
        local card = UiKit.CreateCard({
            name = "chal_card_" .. def.key,
            parent = _panel.root,
            w = cardW,
            h = 0.192,
            onClick = def.onClick,
        })
        card.setQuality(def.rarity)
        Bridge.UI.setRelPos(card.root, Bridge.UI.Anchor.TOP, _panel.root, Bridge.UI.Anchor.TOP,
            (i - 2) * (cardW + gap), -0.064)
        card.setIcon(def.icon)
        card.setTexts(UiKit.Color("textMain", def.title), UiKit.Color("textSub", def.desc))
        _cards[def.key] = card
    end

    _bossStatus = Bridge.UI.createText("chal_st_boss", _cards.boss.root, "", 0.0102,
        Bridge.UI.Align.CENTER, cardW - 0.010, 0.018)
    Bridge.UI.setRelPos(_bossStatus, Bridge.UI.Anchor.BOTTOM, _cards.boss.root, Bridge.UI.Anchor.BOTTOM, 0, 0.010)
    Bridge.UI.setIgnoreTrackEvents(_bossStatus, true)

    _trialStatus = Bridge.UI.createText("chal_st_trial", _cards.trial.root, "", 0.0102,
        Bridge.UI.Align.CENTER, cardW - 0.010, 0.018)
    Bridge.UI.setRelPos(_trialStatus, Bridge.UI.Anchor.BOTTOM, _cards.trial.root, Bridge.UI.Anchor.BOTTOM, 0, 0.010)
    Bridge.UI.setIgnoreTrackEvents(_trialStatus, true)

    _goblinStatus = Bridge.UI.createText("chal_st_gob", _cards.goblin.root, "", 0.0102,
        Bridge.UI.Align.CENTER, cardW - 0.010, 0.018)
    Bridge.UI.setRelPos(_goblinStatus, Bridge.UI.Anchor.BOTTOM, _cards.goblin.root, Bridge.UI.Anchor.BOTTOM, 0, 0.010)
    Bridge.UI.setIgnoreTrackEvents(_goblinStatus, true)

    -- 阶位切换器
    local tierBar = UiKit.CreateBox({
        name = "chal_tierbar",
        parent = _panel.root,
        w = 0.510,
        h = 0.032,
        borderTex = UiLayoutCfg.tex.borderSlate,
        fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0012,
        ignoreTrack = true,
    })
    Bridge.UI.setRelPos(tierBar.root, Bridge.UI.Anchor.TOP, _panel.root, Bridge.UI.Anchor.TOP, 0, -0.266)

    _tierText = Bridge.UI.createText("chal_tier_txt", tierBar.root, "", 0.0108,
        Bridge.UI.Align.CENTER, 0.420, 0.020)
    Bridge.UI.setRelPos(_tierText, Bridge.UI.Anchor.CENTER, tierBar.root, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(_tierText, true)

    local function tierBtn(name, anchor, ox, label, delta)
        local b = UiKit.CreateButton({
            name = name,
            parent = _panel.root,
            w = 0.034,
            h = 0.024,
            text = UiKit.Color("gold", label),
            fontSize = 0.0120,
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

    _tpBtn = UiKit.CreateButton({
        name = "chal_tp_btn",
        parent = _panel.root,
        w = 0.160,
        h = 0.028,
        text = UiKit.Color("gold", "传送至挑战台"),
        fontSize = 0.0112,
        style = "gold",
        onClick = function()
            UiSync.request("challengeTeleport", "")
        end,
    })
    Bridge.UI.setRelPos(_tpBtn.root, Bridge.UI.Anchor.BOTTOM, _panel.root, Bridge.UI.Anchor.BOTTOM, 0, 0.012)
    _tpBtn.setVisible(false)

    _panel.setVisible(false)
    UiPool.register("challenge", _panel.root, { layer = 2, group = "drawer", visible = false })

    Bridge.Timer.every(0.15, refresh)
    Bridge.Log.info("[ChallengeUI] 主动挑战抽屉就绪（3 卡 + T1~T5 阶位切换器）")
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
