---[L3] 主动挑战面板（规格书 组件 D）
---三张横向挑战卡：传奇装备 Boss（T1~T5 阶位切换器）/ 元素试炼碑 / 秘境哥布林。
---顶部风险警告：开启挑战不会暂停波次倒计时。Frame 预创建复用 + 0.15s 节流刷新。
---与装备面板互斥（UiPool L2 抽屉组 drawer）。

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local UiKit = require "ui.ui_kit"
local UiPool = require "ui.ui_pool"
local UiLayoutCfg = require "config.ui_layout_cfg"
local ChallengesCfg = require "config.challenges_cfg"

---@class PanelChallenge
local ChallengeUI = {}

local _panel = nil
local _cards = {} -- { boss, trial, goblin }
local _tierText = nil
local _bossStatus = nil
local _trialStatus = nil
local _goblinStatus = nil
local _tpBtn = nil
local _inited = false
local Defense_state_wave -- 前向声明（refresh 在其后引用）

---渲染一张挑战卡的通用状态文案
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
    return UiKit.Color("gold", "就绪")
end

---本机刷新（0.15s 节流）
local function refresh()
    if _panel == nil or not UiPool.isVisible("challenge") then
        return
    end
    local Challenge = require "modules.challenge_system"
    local st = Challenge.getEntryStates()

    -- 阶位切换器
    if _tierText ~= nil and _tierText ~= 0 then
        local tierCfg = ChallengesCfg.gearTiers[st.gear.tier]
        local locked = ""
        if st.gear.tier >= st.gear.maxTier then
            locked = UiKit.Color("textSub", "（击败 T" .. st.gear.maxTier .. " 解锁下一阶）")
        end
        Bridge.japi.DzFrameSetText(_tierText,
            UiKit.RarityColor(6, "< 传奇装备 Boss · " .. (tierCfg ~= nil and tierCfg.name or "T1") .. " >") .. " " .. locked)
    end
    if _bossStatus ~= nil and _bossStatus ~= 0 then
        Bridge.japi.DzFrameSetText(_bossStatus,
            statusText(st.gear, st.busy, Defense_state_wave() >= st.gear.wave)
            .. "  " .. UiKit.Color("gold", st.gear.cost .. "G"))
    end
    if _trialStatus ~= nil and _trialStatus ~= 0 then
        Bridge.japi.DzFrameSetText(_trialStatus,
            statusText(st.trial, st.busy, Defense_state_wave() >= st.trial.wave)
            .. "  " .. UiKit.Color("textSub", "免费 · 30s 内 " .. ChallengesCfg.trial.need .. " 次反应"))
    end
    if _goblinStatus ~= nil and _goblinStatus ~= 0 then
        Bridge.japi.DzFrameSetText(_goblinStatus,
            statusText(st.goblin, st.busy, Defense_state_wave() >= st.goblin.wave)
            .. "  " .. UiKit.Color("gold", st.goblin.cost .. "G · " .. ChallengesCfg.goblin.window .. "s 内击杀"))
    end
    if _tpBtn ~= nil and _tpBtn ~= 0 then
        Bridge.UI.setVisible(_tpBtn, st.hasActive == true)
    end
end

---读取当前波数（防御式：defense 未初始化时返回 0）
Defense_state_wave = function()
    local Defense = require "modules.defense"
    return Defense.state.currentWave or 0
end

---构建（幂等；选人结束后随 UI 初始化）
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
        title = "[挑战] 战场主动挑战",
        alpha = 246,
    })
    _panel.setTitle(UiKit.Color("gold", "[挑战] 战场主动挑战")
        .. "  " .. UiKit.Color("danger", "[!] 开启挑战不会暂停波次倒计时"))
    _panel.onClose(function()
        UiPool.close("challenge")
    end)

    -- 三张挑战卡（横排）
    local cardW = 0.138
    local gap = 0.010
    local defs = {
        {
            key = "boss", title = "传奇装备 Boss",
            icon = [[ReplaceableTextures\CommandButtons\BTNThoriumArmor.blp]],
            desc = "T1~T5 阶位随击败进阶，|n掉落品阶逐档升权|n（必掉多件装备）",
            onClick = function() UiSync.request("challengeBuy", "gear") end,
        },
        {
            key = "trial", title = "元素试炼碑",
            icon = [[ReplaceableTextures\CommandButtons\BTNStarWand.blp]],
            desc = "30 秒内对石碑区域敌人|n完成 15 次元素反应|n-> 全员天赋三选一",
            onClick = function() UiSync.request("challengeTrial", "") end,
        },
        {
            key = "goblin", title = "贪婪秘境",
            icon = [[ReplaceableTextures\CommandButtons\BTNChestOfGold.blp]],
            desc = "25 秒内击杀运宝哥布林|n-> 海量金币 + 洗炼石|n超时则卷款逃逸",
            onClick = function() UiSync.request("challengeGoblin", "") end,
        },
    }
    for i = 1, #defs do
        local def = defs[i]
        local card
        card = UiKit.CreateCard({
            name = "chal_card_" .. def.key,
            parent = _panel.root,
            w = cardW,
            h = 0.190,
            onClick = def.onClick,
            onEnter = function()
                Bridge.UI.setAlpha(card.root, 255)
            end,
            onLeave = function()
                Bridge.UI.setAlpha(card.root, 220)
            end,
        })
        Bridge.UI.setRelPos(card.root, Bridge.UI.Anchor.CENTER, _panel.root, Bridge.UI.Anchor.CENTER,
            (i - 2) * (cardW + gap), 0.014)
        card.setIcon(def.icon)
        card.setTexts(UiKit.Color("textMain", def.title),
            UiKit.Color("textSub", def.desc))
        _cards[def.key] = card
    end

    -- 阶位切换器（Boss 卡下方：< 切换 >）
    local tierBar = Bridge.UI.createBackdrop("chal_tierbar", _panel.root, UiLayoutCfg.tex.darkBg, 0.436, 0.028)
    Bridge.UI.setAlpha(tierBar, 200)
    Bridge.UI.setRelPos(tierBar, Bridge.UI.Anchor.BOTTOM, _panel.root, Bridge.UI.Anchor.BOTTOM, 0, 0.036)
    Bridge.UI.setIgnoreTrackEvents(tierBar, true)
    _tierText = Bridge.UI.createText("chal_tier_txt", tierBar, "", 0.0095,
        Bridge.UI.Align.CENTER, 0.360, 0.018)
    Bridge.UI.setRelPos(_tierText, Bridge.UI.Anchor.CENTER, tierBar, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(_tierText, true)

    local function tierBtn(name, ox, label, delta)
        local bg = Bridge.UI.createBackdrop(name .. "_bg", _panel.root, UiLayoutCfg.tex.cardTex, 0.032, 0.024)
        Bridge.UI.setAlpha(bg, 220)
        Bridge.UI.setRelPos(bg, Bridge.UI.Anchor.CENTER, tierBar, Bridge.UI.Anchor.CENTER, ox, 0)
        Bridge.UI.setIgnoreTrackEvents(bg, true)
        local txt = Bridge.UI.createText(name .. "_txt", bg,
            Bridge.Util.colorText("f5c451", label), 0.011, Bridge.UI.Align.CENTER, 0.032, 0.018)
        Bridge.UI.setRelPos(txt, Bridge.UI.Anchor.CENTER, bg, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(txt, true)
        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", name, bg, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, 0.032, 0.024)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, bg)
            else
                Bridge.UI.setRelPos(btn, Bridge.UI.Anchor.CENTER, bg, Bridge.UI.Anchor.CENTER, 0, 0)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                local Challenge = require "modules.challenge_system"
                local nextTier = Challenge.getGearTier() + delta
                UiSync.request("challengeGearTier", tostring(nextTier))
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                Bridge.UI.setAlpha(bg, 255)
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                Bridge.UI.setAlpha(bg, 220)
            end)
        end
    end
    tierBtn("chal_tier_prev", -0.195, "<", -1)
    tierBtn("chal_tier_next", 0.195, ">", 1)

    -- 各卡状态行
    _bossStatus = Bridge.UI.createText("chal_st_boss", _panel.root, "", 0.0086, Bridge.UI.Align.CENTER, 0.136, 0.014)
    Bridge.UI.setRelPos(_bossStatus, Bridge.UI.Anchor.CENTER, _cards.boss.root, Bridge.UI.Anchor.BOTTOM, 0, 0.014)
    Bridge.UI.setIgnoreTrackEvents(_bossStatus, true)
    _trialStatus = Bridge.UI.createText("chal_st_trial", _panel.root, "", 0.0086, Bridge.UI.Align.CENTER, 0.136, 0.014)
    Bridge.UI.setRelPos(_trialStatus, Bridge.UI.Anchor.CENTER, _cards.trial.root, Bridge.UI.Anchor.BOTTOM, 0, 0.014)
    Bridge.UI.setIgnoreTrackEvents(_trialStatus, true)
    _goblinStatus = Bridge.UI.createText("chal_st_gob", _panel.root, "", 0.0086, Bridge.UI.Align.CENTER, 0.136, 0.014)
    Bridge.UI.setRelPos(_goblinStatus, Bridge.UI.Anchor.CENTER, _cards.goblin.root, Bridge.UI.Anchor.BOTTOM, 0, 0.014)
    Bridge.UI.setIgnoreTrackEvents(_goblinStatus, true)

    -- 传送至挑战台（挑战进行中显示）
    local tpBg = Bridge.UI.createBackdrop("chal_tp_bg", _panel.root, UiLayoutCfg.tex.cardTex, 0.130, 0.024)
    Bridge.UI.setAlpha(tpBg, 225)
    Bridge.UI.setRelPos(tpBg, Bridge.UI.Anchor.BOTTOM, _panel.root, Bridge.UI.Anchor.BOTTOM, 0, 0.008)
    local tpTxt = Bridge.UI.createText("chal_tp_txt", tpBg,
        UiKit.Color("gold", "[传送至挑战台]"), 0.0092, Bridge.UI.Align.CENTER, 0.126, 0.018)
    Bridge.UI.setRelPos(tpTxt, Bridge.UI.Anchor.CENTER, tpBg, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(tpTxt, true)
    local tpBtn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "chal_tp_btn", tpBg, "", 0)
    if tpBtn ~= nil and tpBtn ~= 0 then
        Bridge.japi.DzFrameSetSize(tpBtn, 0.130, 0.024)
        if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
            Bridge.japi.DzFrameSetAllPoints(tpBtn, tpBg)
        else
            Bridge.UI.setRelPos(tpBtn, Bridge.UI.Anchor.CENTER, tpBg, Bridge.UI.Anchor.CENTER, 0, 0)
        end
        Bridge.UI.onEvent(tpBtn, Bridge.UI.Event.CLICK, function()
            UiSync.request("challengeTeleport", "")
        end)
        Bridge.UI.onEvent(tpBtn, Bridge.UI.Event.ENTER, function()
            Bridge.UI.setAlpha(tpBg, 255)
        end)
        Bridge.UI.onEvent(tpBtn, Bridge.UI.Event.LEAVE, function()
            Bridge.UI.setAlpha(tpBg, 225)
        end)
    end
    _tpBtn = tpBg
    Bridge.UI.setVisible(_tpBtn, false)

    Bridge.UI.setVisible(_panel.root, false)
    UiPool.register("challenge", _panel.root, { layer = 2, group = "drawer", visible = false })

    Bridge.Timer.every(0.15, refresh)
    Bridge.Log.info("[ChallengeUI] 主动挑战面板就绪（3 卡 + T1~T5 阶位切换器）")
end

---打开挑战面板
function ChallengeUI.open()
    build()
    UiPool.open("challenge")
    refresh()
end

---关闭挑战面板
function ChallengeUI.close()
    UiPool.close("challenge")
end

---切换
function ChallengeUI.toggleModal()
    build()
    if UiPool.toggle("challenge") then
        refresh()
    end
end

return ChallengeUI
