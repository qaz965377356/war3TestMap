---升级三选一（肉鸽天赋）模块
---玩家英雄每次升级随机抽 3 项天赋供本机选择（强化自己 / 强化军团 / 削弱敌人），点选后全队同步生效
---天赋加成走统一属性管线：
---  英雄天赋 → Defense.state.heroTalents（equipment.buildStats 聚合，经既有属性通道生效）
---  军团天赋 → Defense.state.talentArmy（ai_team.refreshFighterStats 重放叠加）
---  敌方减益 → Defense.state.enemyDebuff（enemy_scaling.getSpawnMult 出怪乘区 + 当场削弱在场敌军）

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local UiPool = require "ui.ui_pool"
local Config = require "config.init"
local TalentsCfg = require "config.talents_cfg"
local Defense = require "modules.defense"
local Equipment = require "modules.equip_system"
local AITeam = require "modules.ally_ai"

---@class GameTalent
local Talent = {}

local VFX_PICK = [[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]]
local CARD_TEX = [[UI\Widgets\Console\Human\human-inventory-slotfiller.blp]]
local PANEL_TEX = [[UI\Widgets\EscMenu\Human\human-options-menu-background.blp]]


---@type table<integer, { ids:string[], quality:string }> pid -> 待选择天赋（ID + 品质）
local _pending = {}
---@type table[] 本地界面句柄
local _frames = {}
local _modal = nil
---@type table<integer, { root:any, name:any, desc:any }>
local _cards = {}
---@type any|nil 刷新词条按钮文本句柄（金币不足时置灰）
local _rerollLabel = nil
local _inited = false

---登记本地面板句柄
---@param frame any
---@return any
local function track(frame)
    if frame ~= nil and frame ~= 0 then
        _frames[#_frames + 1] = frame
    end
    return frame
end

---获取玩家英雄天赋累计表
---@param pid integer
---@return table
local function getHeroTalents(pid)
    Defense.state.heroTalents = Defense.state.heroTalents or {}
    Defense.state.heroTalents[pid] = Defense.state.heroTalents[pid] or {}
    return Defense.state.heroTalents[pid]
end

---随机抽取 3 项不重复天赋
---@return string[]
local function rollThree()
    local ids = {}
    local bag = {}
    for i = 1, #TalentsCfg.pool do
        bag[i] = TalentsCfg.pool[i].id
    end
    for i = #bag, 2, -1 do
        local j = math.random(i)
        bag[i], bag[j] = bag[j], bag[i]
    end
    ids[1], ids[2], ids[3] = bag[1], bag[2], bag[3]
    return ids
end

---为一英雄追加一次三选一（队列制：同帧多次触发依次排队选择，不再互相吞卡）
---quality 为 nil 时按概率抽紫卡，其余普卡
---@param pid integer
---@param quality string|nil normal/purple/gold
function Talent.roll(pid, quality)
    quality = quality or (math.random(100) <= TalentsCfg.purpleChance and "purple" or "normal")
    if TalentsCfg.quality[quality] == nil then
        quality = "normal"
    end
    local queue = _pending[pid]
    if queue == nil then
        queue = {}
        _pending[pid] = queue
    end
    if #queue < TalentsCfg.maxQueue then
        queue[#queue + 1] = { ids = rollThree(), quality = quality }
    end
    -- 本机是这名玩家时弹出选择面板
    local lp = Bridge.Player.localPlayer()
    if lp ~= nil and Bridge.Player.idOf(lp) == pid then
        Talent.showPanel()
    end
end

---BOSS 击杀奖励：全员获得金卡三选一
function Talent.grantGoldToAll()
    if Defense.state.isGameOver then
        return
    end
    Bridge.Player.forEachUser(function(p)
        Talent.roll(Bridge.Player.idOf(p), "gold")
    end)
    Bridge.Player.broadcast(
        Bridge.Util.colorText("ffaa00", "【BOSS天赋】宿主被击杀，全员获得金卡三选一（数值 2.6 倍）！"), 7)
end

---清波奖励：全员获得一次常规三选一（15% 紫卡）
function Talent.grantWavePicks()
    if Defense.state.isGameOver then
        return
    end
    Bridge.Player.forEachUser(function(p)
        Talent.roll(Bridge.Player.idOf(p))
    end)
end

---本机渲染三张天赋卡（仅展示自己的待选项，卡面按品质着色并标注倍率）
local function renderCards()
    local lp = Bridge.Player.localPlayer()
    local first = lp ~= nil and _pending[Bridge.Player.idOf(lp)] and _pending[Bridge.Player.idOf(lp)][1] or nil
    local ids = first ~= nil and first.ids or nil
    local quality = first ~= nil and first.quality or "normal"
    local qCfg = TalentsCfg.quality[quality] or TalentsCfg.quality.normal
    for slot = 1, 3 do
        local card = _cards[slot]
        if card ~= nil then
            local opt = ids ~= nil and TalentsCfg.poolById[ids[slot]] or nil
            if opt ~= nil then
                Bridge.UI.setTexture(card.icon, opt.icon)
                Bridge.japi.DzFrameSetText(card.name,
                    Bridge.Util.colorText(qCfg.color, "[" .. qCfg.name .. "] ") .. Bridge.Util.colorText("ffcc88", opt.name))
                local multNote = qCfg.mult ~= 1.0
                    and Bridge.Util.colorText(qCfg.color, string.format("｜天赋数值 ×%.1f", qCfg.mult))
                    or ""
                Bridge.japi.DzFrameSetText(card.desc, Bridge.Util.colorText("cccccc", opt.desc) .. multNote)
            end
        end
    end
    -- 刷新按钮状态：本机金币不足时置灰红字提示
    if _rerollLabel ~= nil and _rerollLabel ~= 0 then
        local lp = Bridge.Player.localPlayer()
        local gold = lp ~= nil and Bridge.Player.getGold(lp) or 0
        if gold < TalentsCfg.rerollCost then
            Bridge.japi.DzFrameSetText(_rerollLabel,
                Bridge.Util.colorText("e5484d", "金币不足 (需 " .. TalentsCfg.rerollCost .. "G)"))
        else
            Bridge.japi.DzFrameSetText(_rerollLabel,
                Bridge.Util.colorText("f5c451", "[刷新] 刷新词条 (" .. TalentsCfg.rerollCost .. "G)"))
        end
    end
end

---本机显示选择面板
function Talent.showPanel()
    if _modal == nil or _modal == 0 then
        return
    end
    renderCards()
    if not UiPool.open("talent") then
        Bridge.UI.setVisible(_modal, true)
    end
end

---查询天赋面板是否正在显示（供顶部角标判断）
---@return boolean
function Talent.isPanelVisible()
    return UiPool.isVisible("talent")
end

---应用天赋（同步回调；以点选 ID 为锚，各端结果一致）
---@param p player
---@param id string
---@return boolean
function Talent.pick(p, id)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local opt = TalentsCfg.poolById[id]
    if opt == nil then
        return false
    end
    local pid = Bridge.Player.idOf(p)

    -- 在待选队列中定位点选的卡（升级/清波/BOSS 可能同帧排队）
    local queue = _pending[pid]
    local pickIdx, pending = nil, nil
    if queue ~= nil then
        for i = 1, #queue do
            for _, qid in ipairs(queue[i].ids) do
                if qid == id then
                    pickIdx = i
                    pending = queue[i]
                    break
                end
            end
            if pickIdx ~= nil then
                break
            end
        end
    end
    if pending == nil then
        return false
    end
    -- 品质倍率（普卡 1.0 / 紫卡 1.8 / 金卡 2.6），数值四舍五入取整
    local mult = (TalentsCfg.quality[pending.quality] and TalentsCfg.quality[pending.quality].mult) or 1.0
    local function scaled(v)
        return math.floor(v * mult + 0.5)
    end

    -- 记录已选天赋列表（装备面板已选天赋图标带数据源）
    Defense.state.heroTalentList = Defense.state.heroTalentList or {}
    Defense.state.heroTalentList[pid] = Defense.state.heroTalentList[pid] or {}
    local talentList = Defense.state.heroTalentList[pid]
    local found = false
    for ti = 1, #talentList do
        if talentList[ti].id == id then
            talentList[ti].count = (talentList[ti].count or 1) + 1
            found = true
            break
        end
    end
    if not found then
        talentList[#talentList + 1] = { id = id, count = 1 }
    end

    if opt.kind == "hero" then
        local talents = getHeroTalents(pid)
        -- 词条键排序后累加（收集-排序-遍历，防异步铁律）
        local statKeys = {}
        for k, v in pairs(opt.stats or {}) do
            if type(v) == "number" then
                statKeys[#statKeys + 1] = k
            end
        end
        table.sort(statKeys)
        for i = 1, #statKeys do
            local k = statKeys[i]
            talents[k] = (talents[k] or 0) + scaled(opt.stats[k])
        end
        Equipment.applyHeroStats(pid)
    elseif opt.kind == "army" then
        Defense.state.talentArmy = Defense.state.talentArmy or { atk = 0, hp = 0, armor = 0 }
        local army = opt.army or {}
        Defense.state.talentArmy[army.key] = (Defense.state.talentArmy[army.key] or 0) + scaled(army.value or 0)
        AITeam.refreshAllFighters()
    elseif opt.kind == "enemy" then
        Defense.state.enemyDebuff = Defense.state.enemyDebuff or { hpMult = 1, dmgMult = 1 }
        local enemy = opt.enemy or {}
        local key = enemy.key or "dmgMult"
        -- 品质越高的削弱卡系数越强：1-(1-f)×mult，且全局乘区不低于下限
        local factor = math.max(0.6, 1 - (1 - (enemy.factor or 0.92)) * mult)
        local oldMult = Defense.state.enemyDebuff[key]
        local nextMult = math.max(TalentsCfg.minEnemyMult, oldMult * factor)
        Defense.state.enemyDebuff[key] = nextMult
        local ratio = nextMult / oldMult

        -- 即时削弱在场敌方战斗单位（含敌方英雄/BOSS，不含建筑），按实际生效比率
        local ep = Bridge.Player.get(Config.enemyPlayerIndex)
        local list = Bridge.Unit.enumInRange(0, 0, 20000, function(u)
            return Bridge.Unit.isAlive(u)
                and Bridge.Player.owner(u) == ep
                and not Bridge.Unit.isStructure(u)
        end)
        for i = 1, #list do
            local u = list[i]
            if key == "hpMult" then
                Bridge.Unit.setMaxHp(u, Bridge.Unit.getMaxHp(u) * ratio, false)
            else
                Bridge.Unit.setBaseDamage(u, Bridge.Unit.getState(u, Bridge.Unit.baseDamageState()) * ratio)
            end
        end
    end

    table.remove(queue, pickIdx)
    if #queue == 0 then
        _pending[pid] = nil
    end
    Bridge.Effect.burst(VFX_PICK, Config.base.x, Config.base.y)
    local qualityName = pending ~= nil and TalentsCfg.quality[pending.quality] ~= nil and TalentsCfg.quality[pending.quality].name or "普卡"
    Bridge.Player.broadcast(Bridge.Util.colorText("66ff66",
        string.format("【天赋觉醒】%s 以%s领悟了「%s」：%s",
            Bridge.Player.name(p) or "?", qualityName, opt.name, opt.desc)), 5)

    -- 本机是这名玩家：队列还有待选项则刷新卡面，否则收起面板
    local lp = Bridge.Player.localPlayer()
    if lp ~= nil and Bridge.Player.idOf(lp) == pid then
        if _pending[pid] ~= nil then
            renderCards()
        else
            Talent.hidePanel()
        end
    end
    return true
end

---读取完整待选队列（测试用；getPending 为队首便捷访问）
---@param p player
---@return table|nil
function Talent.getQueue(p)
    if p == nil then
        return nil
    end
    return _pending[Bridge.Player.idOf(p)]
end

---定向投放一张天赋卡到队首（供 BOSS 定向奖励/测试使用）
---@param pid integer
---@param id string 天赋ID
---@param quality string|nil 品质（默认普卡）
---@return boolean 是否投放成功
function Talent.offer(pid, id, quality)
    local opt = TalentsCfg.poolById[id]
    if opt == nil then
        return false
    end
    quality = quality or "normal"
    if TalentsCfg.quality[quality] == nil then
        quality = "normal"
    end
    local queue = _pending[pid]
    if queue == nil then
        queue = {}
        _pending[pid] = queue
    end
    table.insert(queue, 1, { ids = { id, id, id }, quality = quality })
    local lp = Bridge.Player.localPlayer()
    if lp ~= nil and Bridge.Player.idOf(lp) == pid then
        Talent.showPanel()
    end
    return true
end

---清空玩家待选队列（测试用）
---@param p player
function Talent.clearQueue(p)
    if p ~= nil then
        _pending[Bridge.Player.idOf(p)] = nil
    end
end

---读取待选项（装备面板/测试用）
---@param p player
---@return string[]|nil
function Talent.getPending(p)
    if p == nil then
        return nil
    end
    local queue = _pending[Bridge.Player.idOf(p)]
    return queue ~= nil and queue[1] or nil
end

---读取玩家待选队列张数（顶部待选角标数据源）
---@param p player
---@return integer
function Talent.getPendingCount(p)
    if p == nil then
        return 0
    end
    local queue = _pending[Bridge.Player.idOf(p)]
    return queue ~= nil and #queue or 0
end

---本机收起三选一弹窗（最小化；待选队列保留，可经 -talent 或顶部角标重新打开）
function Talent.hidePanel()
    if not UiPool.close("talent") and _modal ~= nil and _modal ~= 0 then
        Bridge.UI.setVisible(_modal, false)
    end
end

---刷新当前队首三选一（同步回调；消耗 200G，金币不足安全提示）
---@param p player
---@return boolean 是否刷新成功
function Talent.reroll(p)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local pid = Bridge.Player.idOf(p)
    local queue = _pending[pid]
    if queue == nil or #queue == 0 then
        Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "没有可刷新的待选天赋。"), 4)
        return false
    end
    if not Bridge.Player.spendGold(p, TalentsCfg.rerollCost) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666",
            string.format("金币不足，刷新词条需要 %d 金币。", TalentsCfg.rerollCost)), 4)
        return false
    end
    queue[1].ids = rollThree()
    -- 本机是这名玩家：重绘卡面
    local lp = Bridge.Player.localPlayer()
    if lp ~= nil and Bridge.Player.idOf(lp) == pid then
        renderCards()
    end
    Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
        string.format("已刷新词条（消耗 %d 金币），请重新选择！", TalentsCfg.rerollCost)), 4)
    return true
end

---构建本机三选一面板（默认隐藏）
local function buildModal()
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[Talent] 当前环境不支持 DzFrame，升级三选一不可用")
        return
    end
    local gameUI = Bridge.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        Bridge.Log.warn("[Talent] DzGetGameUI 返回空，跳过三选一面板")
        return
    end

    _modal = track(Bridge.UI.createBackdrop("talent_modal", gameUI, PANEL_TEX, 0.336, 0.336))
    Bridge.UI.setAbsPos(_modal, Bridge.UI.Anchor.CENTER, 0.40, 0.330)
    Bridge.UI.setAlpha(_modal, 236)
    -- 暗色底叠加（规格书 Tokens：黑曜石底观感）
    do
        local dark = track(Bridge.UI.createBackdrop("talent_modal_dark", _modal,
            [[ReplaceableTextures\CameraMasks\Black_Mask.blp]], 0.336, 0.336))
        Bridge.UI.setAlpha(dark, 120)
        if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
            Bridge.japi.DzFrameSetAllPoints(dark, _modal)
        end
        Bridge.UI.setIgnoreTrackEvents(dark, true)
    end

    local title = track(Bridge.UI.createText("talent_title", _modal,
        Bridge.Util.colorText("ffcc00", "升级三选一"),
        0.0135, Bridge.UI.Align.CENTER, 0.320, 0.020))
    Bridge.UI.setRelPos(title, Bridge.UI.Anchor.TOP, _modal, Bridge.UI.Anchor.TOP, 0, -0.008)
    Bridge.UI.setIgnoreTrackEvents(title, true)

    local hint = track(Bridge.UI.createText("talent_hint", _modal,
        Bridge.Util.colorText("aaaaaa", "强化自己 · 强化军团 · 削弱敌人"),
        0.0088, Bridge.UI.Align.CENTER, 0.320, 0.013))
    Bridge.UI.setRelPos(hint, Bridge.UI.Anchor.TOP, _modal, Bridge.UI.Anchor.TOP, 0, -0.028)
    Bridge.UI.setIgnoreTrackEvents(hint, true)

    for slot = 1, 3 do
        local card = track(Bridge.UI.createBackdrop("talent_card_" .. slot, _modal, CARD_TEX, 0.300, 0.056))
        Bridge.UI.setRelPos(card, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.018, -0.050 - (slot - 1) * 0.064)
        Bridge.UI.setAlpha(card, 195)

        local icon = track(Bridge.UI.createBackdrop("talent_icon_" .. slot, card, CARD_TEX, 0.034, 0.034))
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.LEFT, card, Bridge.UI.Anchor.LEFT, 0.006, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local name = track(Bridge.UI.createText("talent_name_" .. slot, card, "", 0.0100,
            Bridge.UI.Align.LEFT, 0.256, 0.015))
        Bridge.UI.setRelPos(name, Bridge.UI.Anchor.TOP_LEFT, card, Bridge.UI.Anchor.TOP_LEFT, 0.046, -0.004)
        Bridge.UI.setIgnoreTrackEvents(name, true)

        local desc = track(Bridge.UI.createText("talent_desc_" .. slot, card, "", 0.0082,
            Bridge.UI.Align.LEFT, 0.256, 0.013))
        Bridge.UI.setRelPos(desc, Bridge.UI.Anchor.BOTTOM_LEFT, card, Bridge.UI.Anchor.BOTTOM_LEFT, 0.046, 0.003)
        Bridge.UI.setIgnoreTrackEvents(desc, true)

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "talent_btn_" .. slot, card, "", 0)
        if btn ~= nil and btn ~= 0 then
            track(btn)
            Bridge.japi.DzFrameSetSize(btn, 0.300, 0.056)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, card)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                local lp = Bridge.Player.localPlayer()
                local queue = lp ~= nil and _pending[Bridge.Player.idOf(lp)] or nil
                local first = queue ~= nil and queue[1] or nil
                local pickId = first ~= nil and first.ids ~= nil and first.ids[slot] or nil
                if pickId ~= nil then
                    UiSync.request("talentPick", pickId)
                end
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                Bridge.UI.setAlpha(card, 248)
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                Bridge.UI.setAlpha(card, 195)
            end)
        end

        _cards[slot] = { root = card, icon = icon, name = name, desc = desc }
    end

    -- 底部操作条：刷新词条（200G，金币不足时同步侧提示并退款）+ 最小化
    local function createBottomBtn(name, w, ox, labelText, onClick)
        local bg = track(Bridge.UI.createBackdrop(name .. "_bg", _modal, CARD_TEX, w, 0.026))
        Bridge.UI.setAlpha(bg, 215)
        Bridge.UI.setRelPos(bg, Bridge.UI.Anchor.BOTTOM, _modal, Bridge.UI.Anchor.BOTTOM, ox, 0.012)
        Bridge.UI.setIgnoreTrackEvents(bg, true)
        local label = track(Bridge.UI.createText(name .. "_txt", bg, labelText, 0.0090,
            Bridge.UI.Align.CENTER, w, 0.018))
        Bridge.UI.setRelPos(label, Bridge.UI.Anchor.CENTER, bg, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(label, true)
        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", name, bg, "", 0)
        if btn ~= nil and btn ~= 0 then
            track(btn)
            Bridge.japi.DzFrameSetSize(btn, w, 0.026)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, bg)
            else
                Bridge.UI.setRelPos(btn, Bridge.UI.Anchor.CENTER, bg, Bridge.UI.Anchor.CENTER, 0, 0)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, onClick)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                Bridge.UI.setAlpha(bg, 255)
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                Bridge.UI.setAlpha(bg, 215)
            end)
            return label
        end
        return nil
    end

    _rerollLabel = createBottomBtn("talent_reroll", 0.150, -0.072,
        Bridge.Util.colorText("f5c451", "[刷新] 刷新词条 (" .. TalentsCfg.rerollCost .. "G)"), function()
        local lp = Bridge.Player.localPlayer()
        if lp ~= nil then
            UiSync.request("talentReroll", "")
        end
    end)
    createBottomBtn("talent_min", 0.090, 0.096,
        Bridge.Util.colorText("aaaaaa", "[-] 最小化"), function()
        Talent.hidePanel()
    end)

    Bridge.UI.setVisible(_modal, false)
    UiPool.register("talent", _modal, { layer = 3, visible = false })
end

---初始化
function Talent.init()
    if _inited then
        return
    end
    _inited = true

    buildModal()

    Bridge.Event.onHeroLevelUp(function(hero)
        if Defense.state.isGameOver then
            return
        end
        local pid = Equipment.getHeroPid(hero)
        if pid ~= nil then
            Talent.roll(pid)
        end
    end)

    UiSync.register("talentPick", function(p, payload)
        Talent.pick(p, tostring(payload or ""))
    end)
    UiSync.register("talentReroll", function(p)
        Talent.reroll(p)
    end)
    Bridge.Event.onChat("-talent", true, function(p)
        local pid = Bridge.Player.idOf(p)
        if _pending[pid] ~= nil and #_pending[pid] > 0 then
            if Bridge.Player.isLocal(p) then
                Talent.showPanel()
            end
            if #_pending[pid] > 1 then
                Bridge.Player.msg(p, Bridge.Util.colorText("ffaa44", string.format("还有 %d 张待选天赋卡在排队。", #_pending[pid] - 1)), 5)
            end
        else
            Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "当前没有待选择的天赋（升级/清波/击杀BOSS时自动弹出）。"), 4)
        end
    end)

    Bridge.Log.info("[Talent] 升级三选一天赋初始化完成，天赋池:", #TalentsCfg.pool, "项")
end

return Talent
