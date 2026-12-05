---升级三选一（肉鸽天赋）模块（「曜金黑曜」三竖卡 L3 弹窗）
---玩家英雄每次升级/清波/击杀首领抽 3 项天赋，点选后全队同步生效。
---弹出时自动经 UiPool 压制底层抽屉（L3 > L2），配合全屏暗幕杜绝双层叠底。

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local UiPool = require "ui.ui_pool"
local UiKit = require "ui.ui_kit"
local UiLayoutCfg = require "config.ui_layout_cfg"
local Config = require "config.init"
local TalentsCfg = require "config.talents_cfg"
local Defense = require "modules.defense"
local Equipment = require "modules.equip_system"
local AITeam = require "modules.ally_ai"

---@class GameTalent
local Talent = {}

local VFX_PICK = [[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]]

---@type table<integer, { ids:string[], quality:string }>
local _pending = {}
local _panel = nil
local _modal = nil
local _cards = {}
local _rerollBtn = nil
local _inited = false

local function getHeroTalents(pid)
    Defense.state.heroTalents = Defense.state.heroTalents or {}
    Defense.state.heroTalents[pid] = Defense.state.heroTalents[pid] or {}
    return Defense.state.heroTalents[pid]
end

---收集对当前玩家不可再抽取的英雄专属旗标（含已领悟 + 队列中除 excludeEntry 外的已预抽条目）
---@param pid integer|nil
---@param excludeEntry table|nil
---@return table<string, boolean>
local function collectUnavailableExclusiveFlags(pid, excludeEntry)
    local used = {}
    if pid == nil then
        return used
    end
    local flags = Defense.state.heroExclusiveFlags and Defense.state.heroExclusiveFlags[pid] or nil
    if flags ~= nil then
        for k, v in pairs(flags) do
            if v == true then
                used[k] = true
            end
        end
    end
    local okEnt, Entity = pcall(require, "core.entity")
    if okEnt and type(Entity) == "table" and type(Entity.ensureHeroSpec) == "function" then
        local eFlags = Entity.ensureHeroSpec(pid, "exclusive_flags", {})
        if eFlags ~= nil then
            for k, v in pairs(eFlags) do
                if v == true then
                    used[k] = true
                end
            end
        end
    end
    local queue = _pending[pid]
    if queue ~= nil then
        for i = 1, #queue do
            local entry = queue[i]
            if entry ~= excludeEntry and entry.ids ~= nil then
                for j = 1, #entry.ids do
                    local opt = TalentsCfg.poolById[entry.ids[j]]
                    if opt ~= nil and opt.kind == "hero_exclusive" and opt.flag ~= nil then
                        used[opt.flag] = true
                    end
                end
            end
        end
    end
    return used
end

local function rollThree(pid, quality, excludeEntry)
    local ids = {}
    local usedExclusive = nil
    if quality == "gold" and pid ~= nil then
        local opt = Defense.state.heroOptionByPid and Defense.state.heroOptionByPid[pid] or nil
        local heroId = opt ~= nil and opt.id or nil
        local exPool = heroId ~= nil and TalentsCfg.heroExclusive and TalentsCfg.heroExclusive[heroId] or nil
        if exPool ~= nil and #exPool > 0 then
            local unavailable = collectUnavailableExclusiveFlags(pid, excludeEntry)
            local avail = {}
            for i = 1, #exPool do
                local ex = exPool[i]
                if not unavailable[ex.flag] then
                    avail[#avail + 1] = ex.id
                end
            end
            if #avail > 0 then
                usedExclusive = avail[math.random(#avail)]
            end
        end
    end

    local bag = {}
    for i = 1, #TalentsCfg.pool do
        bag[i] = TalentsCfg.pool[i].id
    end
    for i = #bag, 2, -1 do
        local j = math.random(i)
        bag[i], bag[j] = bag[j], bag[i]
    end
    if usedExclusive ~= nil then
        ids[1], ids[2], ids[3] = usedExclusive, bag[1], bag[2]
    else
        ids[1], ids[2], ids[3] = bag[1], bag[2], bag[3]
    end
    return ids
end

---清洗待选队列中的重复或已领悟专属卡，防止连续出金卡时重复选同一专属天赋
---@param pid integer
local function sanitizePendingQueue(pid)
    local queue = _pending[pid]
    if queue == nil or #queue == 0 then
        return
    end
    local seenFlags = {}
    local flags = Defense.state.heroExclusiveFlags and Defense.state.heroExclusiveFlags[pid] or nil
    if flags ~= nil then
        for k, v in pairs(flags) do
            if v == true then
                seenFlags[k] = true
            end
        end
    end
    local okEnt, Entity = pcall(require, "core.entity")
    if okEnt and type(Entity) == "table" and type(Entity.ensureHeroSpec) == "function" then
        local eFlags = Entity.ensureHeroSpec(pid, "exclusive_flags", {})
        if eFlags ~= nil then
            for k, v in pairs(eFlags) do
                if v == true then
                    seenFlags[k] = true
                end
            end
        end
    end
    local optHero = Defense.state.heroOptionByPid and Defense.state.heroOptionByPid[pid] or nil
    local heroId = optHero ~= nil and optHero.id or nil
    local exPool = heroId ~= nil and TalentsCfg.heroExclusive and TalentsCfg.heroExclusive[heroId] or nil

    for i = 1, #queue do
        local entry = queue[i]
        local ids = entry.ids
        if ids ~= nil then
            local usedInCard = {}
            for s = 1, #ids do
                usedInCard[ids[s]] = true
            end
            for s = 1, #ids do
                local opt = TalentsCfg.poolById[ids[s]]
                if opt ~= nil and opt.kind == "hero_exclusive" and opt.flag ~= nil then
                    if seenFlags[opt.flag] then
                        local replacement = nil
                        if entry.quality == "gold" and exPool ~= nil then
                            for ei = 1, #exPool do
                                local ex = exPool[ei]
                                if not seenFlags[ex.flag] and not usedInCard[ex.id] then
                                    replacement = ex.id
                                    seenFlags[ex.flag] = true
                                    break
                                end
                            end
                        end
                        if replacement == nil then
                            for pi = 1, #TalentsCfg.pool do
                                local pidOpt = TalentsCfg.pool[pi].id
                                if not usedInCard[pidOpt] then
                                    replacement = pidOpt
                                    break
                                end
                            end
                        end
                        if replacement ~= nil then
                            usedInCard[ids[s]] = nil
                            ids[s] = replacement
                            usedInCard[replacement] = true
                        end
                    else
                        seenFlags[opt.flag] = true
                    end
                end
            end
        end
    end
end

---是否适合自动弹出三选一面板（波次激战中或已有其他弹窗打开时不强制打断操作）
---@return boolean
local function isSafeToAutoPopup()
    local phase = tostring(Defense.state.wavePhase or "")
    if string.find(phase, "进攻", 1, true) ~= nil
        or string.find(phase, "激战", 1, true) ~= nil
        or string.find(phase, "BOSS", 1, true) ~= nil then
        return false
    end
    if UiPool.topModal() ~= nil then
        return false
    end
    return true
end

---为一英雄追加一次三选一（队列制；波次激战期不糊脸，收入顶部角标由玩家按 T / 点击开启）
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
        queue[#queue + 1] = { ids = rollThree(pid, quality), quality = quality, rerolls = 0 }
    end
    local lp = Bridge.Player.localPlayer()
    if lp ~= nil and Bridge.Player.idOf(lp) == pid then
        if isSafeToAutoPopup() then
            Talent.showPanel()
        else
            Bridge.Player.msg(lp, Bridge.Util.colorText("ffd166",
                string.format("【待选天赋 ×%d】激战中暂不弹窗，按 T 或点击顶部角标选择天赋。", #queue)), 5)
        end
    end
end

---获取当前队首待选天赋的刷新费用（同一张卡内递增，选卡后自动重置；若持局外免费刷新则先消耗免费次数）
---@param p player|nil
---@return integer
function Talent.getRerollCost(p)
    local base = TalentsCfg.rerollCost or 300
    local step = TalentsCfg.rerollStep or 150
    if p == nil then
        return base
    end
    local pid = Bridge.Player.idOf(p)
    local freeCnt = Defense.state.freeTalentRerolls and Defense.state.freeTalentRerolls[pid] or 0
    if freeCnt > 0 then
        return 0
    end
    local queue = _pending[pid]
    local first = queue ~= nil and queue[1] or nil
    local rerolls = first ~= nil and (first.rerolls or 0) or 0
    return base + rerolls * step
end

---查询玩家是否已领悟指定英雄专属天赋旗标（GP3）
---@param pid integer|nil
---@param flag string
---@return boolean
function Talent.hasExclusiveFlag(pid, flag)
    if pid == nil or flag == nil then
        return false
    end
    local flags = Defense.state.heroExclusiveFlags and Defense.state.heroExclusiveFlags[pid] or nil
    if flags ~= nil and flags[flag] == true then
        return true
    end
    local okEnt, Entity = pcall(require, "core.entity")
    if okEnt and type(Entity) == "table" and type(Entity.ensureHeroSpec) == "function" then
        local eFlags = Entity.ensureHeroSpec(pid, "exclusive_flags", {})
        if eFlags ~= nil and eFlags[flag] == true then
            return true
        end
    end
    return false
end

function Talent.grantGoldToAll()
    if Defense.state.isGameOver then
        return
    end
    Bridge.Player.forEachUser(function(p)
        Talent.roll(Bridge.Player.idOf(p), "gold")
    end)
    local goldMult = TalentsCfg.quality and TalentsCfg.quality.gold and TalentsCfg.quality.gold.mult or 2.0
    Bridge.Player.broadcast(
        Bridge.Util.colorText("ffaa00",
            string.format("【BOSS天赋】宿主被击杀，全员获得金卡三选一（数值 %.1f 倍）！", goldMult)), 7)
end

function Talent.grantWavePicks()
    if Defense.state.isGameOver then
        return
    end
    Bridge.Player.forEachUser(function(p)
        Talent.roll(Bridge.Player.idOf(p))
    end)
end

local QUALITY_STYLE = {
    normal = {
        band = UiLayoutCfg.tex.accentWhite,
        border = UiLayoutCfg.tex.borderSlate,
        fill = UiLayoutCfg.tex.fillSlate,
        hex = "e2e8f0",
    },
    purple = {
        band = UiLayoutCfg.tex.accentPurple,
        border = UiLayoutCfg.tex.accentPurple,
        fill = UiLayoutCfg.tex.fillSlate,
        hex = "c084fc",
    },
    gold = {
        band = UiLayoutCfg.tex.accentOrange,
        border = UiLayoutCfg.tex.borderGoldBright,
        fill = UiLayoutCfg.tex.fillTabActive,
        hex = "ffd166",
    },
}

local KIND_LABEL = {
    hero  = { name = "强化自己", hex = "4ade80" },
    army  = { name = "强化军团", hex = "38bdf8" },
    enemy = { name = "削弱敌人", hex = "f87171" },
    hero_exclusive = { name = "英雄专属", hex = "ffd166" },
}

---格式化卡面直观效果（体现品质倍率放大后的数值）
local function formatScaledEffect(opt, mult)
    if opt == nil then
        return ""
    end
    if opt.kind == "hero_exclusive" then
        return opt.desc or ""
    end
    if mult == 1.0 then
        return opt.desc or ""
    end
    if opt.kind == "hero" and opt.stats ~= nil then
        local keys = {}
        for k, v in Bridge.Util.safePairs(opt.stats) do
            if type(v) == "number" then
                keys[#keys + 1] = k
            end
        end
        table.sort(keys)
        local LABELS = {
            str = "英雄力量 +", agi = "英雄敏捷 +", int = "英雄智力 +",
            hp = "英雄最大生命 +", dmg = "英雄基础攻击 +",
            crit = "英雄物理暴击 +", spellCrit = "英雄法术暴击 +",
            spellAmp = "英雄技能增伤 +",
            leech = "英雄吸血 +", regen = "英雄回复 +",
            cdr = "英雄冷却缩减 +", thorn = "英雄反伤 +",
        }
        local PCT = { crit = "%", spellCrit = "%", spellAmp = "%", leech = "%", cdr = "%" }
        local parts = {}
        for i = 1, #keys do
            local k = keys[i]
            local val = math.floor(opt.stats[k] * mult + 0.5)
            local suffix = PCT[k] or (k == "regen" and "/秒" or "")
            parts[#parts + 1] = (LABELS[k] or (k .. " +")) .. tostring(val) .. suffix
        end
        if #parts > 0 then
            return table.concat(parts, "|n")
        end
    elseif opt.kind == "army" and opt.army ~= nil then
        local val = math.floor((opt.army.value or 0) * mult + 0.5)
        local names = { atk = "AI 部队攻击 +", hp = "AI 部队生命 +", armor = "AI 部队护甲 +" }
        return (names[opt.army.key] or "军团强化 +") .. tostring(val)
    elseif opt.kind == "enemy" and opt.enemy ~= nil then
        local factor = math.max(TalentsCfg.minEnemyMult or 0.75, 1 - (1 - (opt.enemy.factor or 0.95)) * mult)
        local pct = math.floor((1 - factor) * 100 + 0.5)
        local label = opt.enemy.key == "hpMult" and "全体敌方生命 -" or "全体敌方攻击 -"
        return label .. tostring(pct) .. "%"
    end
    return (opt.desc or "") .. string.format(" (×%.1f)", mult)
end

---本机渲染三张竖版天赋卡
local function renderCards()
    local lp = Bridge.Player.localPlayer()
    local first = lp ~= nil and _pending[Bridge.Player.idOf(lp)] and _pending[Bridge.Player.idOf(lp)][1] or nil
    local ids = first ~= nil and first.ids or nil
    local quality = first ~= nil and first.quality or "normal"
    local qCfg = TalentsCfg.quality[quality] or TalentsCfg.quality.normal
    local qStyle = QUALITY_STYLE[quality] or QUALITY_STYLE.normal
    local ct = Bridge.Util.colorText

    for slot = 1, 3 do
        local card = _cards[slot]
        if card ~= nil then
            local opt = ids ~= nil and TalentsCfg.poolById[ids[slot]] or nil
            if opt ~= nil then
                card.normalBorder = qStyle.border
                card.normalFill = qStyle.fill
                card.box.setBorderTex(qStyle.border)
                card.box.setFillTex(qStyle.fill)
                Bridge.UI.setTexture(card.band, qStyle.band)
                Bridge.UI.setTexture(card.icon, opt.icon)

                Bridge.UI.setText(card.qLabel,
                    ct(qStyle.hex, string.format("%s ×%.1f", qCfg.name, qCfg.mult)))
                local kDef = KIND_LABEL[opt.kind] or KIND_LABEL.hero
                Bridge.UI.setText(card.catLabel, ct(kDef.hex, kDef.name))
                Bridge.UI.setText(card.name, ct("f5f2eb", opt.name))
                Bridge.UI.setText(card.statText,
                    ct(qStyle.hex, formatScaledEffect(opt, qCfg.mult)))
            end
        end
    end

    if _rerollBtn ~= nil then
        local gold = lp ~= nil and Bridge.Player.getGold(lp) or 0
        local cost = Talent.getRerollCost(lp)
        if gold < cost then
            _rerollBtn.setText(UiKit.Color("danger", "金币不足 (需 " .. cost .. "G)"))
            _rerollBtn.setEnabledStyle(false)
        elseif cost == 0 then
            _rerollBtn.setText(UiKit.Color("ok", "免费刷新词条"))
            _rerollBtn.setEnabledStyle(true)
        else
            _rerollBtn.setText(UiKit.Color("gold", "刷新词条 · " .. cost .. " G"))
            _rerollBtn.setEnabledStyle(true)
        end
    end
end

function Talent.showPanel()
    if _modal == nil or _modal == 0 then
        return
    end
    renderCards()
    if not UiPool.open("talent") then
        Bridge.UI.setVisible(_modal, true)
    end
end

function Talent.isPanelVisible()
    return UiPool.isVisible("talent")
end

---应用天赋（同步回调）
function Talent.pick(p, id)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local opt = TalentsCfg.poolById[id]
    if opt == nil then
        return false
    end
    local pid = Bridge.Player.idOf(p)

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
    if opt.kind == "hero_exclusive" and opt.flag ~= nil and Talent.hasExclusiveFlag(pid, opt.flag) then
        sanitizePendingQueue(pid)
        local lp = Bridge.Player.localPlayer()
        if lp ~= nil and Bridge.Player.idOf(lp) == pid then
            renderCards()
        end
        Bridge.Player.msg(p, Bridge.Util.colorText("ffaa00", "该英雄专属天赋已领悟，已为你刷新其他选项。"), 4)
        return false
    end
    local mult = (TalentsCfg.quality[pending.quality] and TalentsCfg.quality[pending.quality].mult) or 1.0
    local function scaled(v)
        return math.floor(v * mult + 0.5)
    end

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

    if opt.kind == "hero_exclusive" then
        Defense.state.heroExclusiveFlags = Defense.state.heroExclusiveFlags or {}
        Defense.state.heroExclusiveFlags[pid] = Defense.state.heroExclusiveFlags[pid] or {}
        if opt.flag ~= nil then
            Defense.state.heroExclusiveFlags[pid][opt.flag] = true
            local okEnt, Entity = pcall(require, "core.entity")
            if okEnt and type(Entity) == "table" and type(Entity.ensureHeroSpec) == "function" then
                Entity.ensureHeroSpec(pid, "exclusive_flags", {})[opt.flag] = true
            end
        end
        if opt.stats ~= nil then
            local talents = getHeroTalents(pid)
            local statKeys = {}
            for k, v in Bridge.Util.safePairs(opt.stats) do
                if type(v) == "number" then
                    statKeys[#statKeys + 1] = k
                end
            end
            table.sort(statKeys)
            for i = 1, #statKeys do
                local k = statKeys[i]
                talents[k] = (talents[k] or 0) + opt.stats[k]
            end
            Equipment.applyHeroStats(pid)
        end
        if opt.army ~= nil then
            Defense.state.talentArmy = Defense.state.talentArmy or { atk = 0, hp = 0, armor = 0 }
            Defense.state.talentArmy[opt.army.key] = (Defense.state.talentArmy[opt.army.key] or 0) + (opt.army.value or 0)
            AITeam.refreshAllFighters()
            local okCmd, Commands = pcall(require, "modules.commands")
            if okCmd and type(Commands) == "table" and type(Commands.refreshAllTowers) == "function" then
                Commands.refreshAllTowers(false)
            end
        end
    elseif opt.kind == "hero" then
        local talents = getHeroTalents(pid)
        local statKeys = {}
        for k, v in Bridge.Util.safePairs(opt.stats or {}) do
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
        local factor = math.max(TalentsCfg.minEnemyMult or 0.75, 1 - (1 - (enemy.factor or 0.95)) * mult)
        local oldMult = Defense.state.enemyDebuff[key]
        local nextMult = math.max(TalentsCfg.minEnemyMult, oldMult * factor)
        Defense.state.enemyDebuff[key] = nextMult
        local ratio = nextMult / oldMult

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
    else
        sanitizePendingQueue(pid)
    end
    Bridge.Effect.burst(VFX_PICK, Config.base.x, Config.base.y)
    local qualityName = pending ~= nil and TalentsCfg.quality[pending.quality] ~= nil and TalentsCfg.quality[pending.quality].name or "普卡"
    Bridge.Player.broadcast(Bridge.Util.colorText("66ff66",
        string.format("【天赋觉醒】%s 以%s领悟了「%s」：%s",
            Bridge.Player.name(p) or "?", qualityName, opt.name, opt.desc)), 5)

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

function Talent.getQueue(p)
    if p == nil then
        return nil
    end
    return _pending[Bridge.Player.idOf(p)]
end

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

function Talent.clearQueue(p)
    if p ~= nil then
        _pending[Bridge.Player.idOf(p)] = nil
    end
end

function Talent.getPending(p)
    if p == nil then
        return nil
    end
    local queue = _pending[Bridge.Player.idOf(p)]
    return queue ~= nil and queue[1] or nil
end

function Talent.getPendingCount(p)
    if p == nil then
        return 0
    end
    local queue = _pending[Bridge.Player.idOf(p)]
    return queue ~= nil and #queue or 0
end

function Talent.hidePanel()
    if not UiPool.close("talent") and _modal ~= nil and _modal ~= 0 then
        Bridge.UI.setVisible(_modal, false)
    end
end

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
    local cost = Talent.getRerollCost(p)
    local usedFree = false
    if cost == 0 and Defense.state.freeTalentRerolls and (Defense.state.freeTalentRerolls[pid] or 0) > 0 then
        Defense.state.freeTalentRerolls[pid] = Defense.state.freeTalentRerolls[pid] - 1
        usedFree = true
    elseif not Bridge.Player.spendGold(p, cost) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666",
            string.format("金币不足，刷新词条需要 %d 金币。", cost)), 4)
        return false
    end
    queue[1].ids = rollThree(pid, queue[1].quality, queue[1])
    if not usedFree then
        queue[1].rerolls = (queue[1].rerolls or 0) + 1
    end
    local lp = Bridge.Player.localPlayer()
    if lp ~= nil and Bridge.Player.idOf(lp) == pid then
        renderCards()
    end
    Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
        usedFree and "已使用免费刷新次数，词条已重随！"
            or string.format("已刷新词条（消耗 %d 金币），请重新选择！", cost)), 4)
    return true
end

---构建三竖卡肉鸽面板（默认隐藏）
local function buildModal()
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[Talent] 当前环境不支持 DzFrame，升级三选一不可用")
        return
    end

    _panel = UiKit.CreatePanel({
        name = "talent_modal",
        w = 0.540,
        h = 0.340,
        pos = { anchor = Bridge.UI.Anchor.CENTER, x = 0.40, y = 0.358 },
        title = "升 级 三 选 一",
        closable = false,
    })
    _modal = _panel.root

    local hint = Bridge.UI.createText("talent_hint", _modal,
        UiKit.Color("textSub", "强化自己 · 强化军团 · 削弱敌人（弹出时自动收起底层面板）"),
        0.0108, Bridge.UI.Align.CENTER, 0.500, 0.016)
    Bridge.UI.setRelPos(hint, Bridge.UI.Anchor.TOP, _modal, Bridge.UI.Anchor.TOP, 0, -0.039)
    Bridge.UI.setIgnoreTrackEvents(hint, true)

    local cardW, cardH, gap = 0.162, 0.215, 0.012
    local startX = (0.540 - (3 * cardW + 2 * gap)) / 2

    for slot = 1, 3 do
        local box = UiKit.CreateBox({
            name = "talent_card_" .. slot,
            parent = _modal,
            w = cardW,
            h = cardH,
            borderTex = UiLayoutCfg.tex.borderSlate,
            fillTex = UiLayoutCfg.tex.fillSlate,
            inset = 0.0016,
        })
        Bridge.UI.setRelPos(box.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT,
            startX + (slot - 1) * (cardW + gap), -0.059)

        local band = Bridge.UI.createBackdrop("talent_band_" .. slot, box.root,
            UiLayoutCfg.tex.accentWhite, cardW - 0.004, 0.004)
        Bridge.UI.setRelPos(band, Bridge.UI.Anchor.TOP, box.root, Bridge.UI.Anchor.TOP, 0, -0.002)
        Bridge.UI.setIgnoreTrackEvents(band, true)

        local qLabel = Bridge.UI.createText("talent_q_" .. slot, box.root, "", 0.0100,
            Bridge.UI.Align.LEFT, 0.076, 0.014)
        Bridge.UI.setRelPos(qLabel, Bridge.UI.Anchor.TOP_LEFT, box.root, Bridge.UI.Anchor.TOP_LEFT, 0.008, -0.011)
        Bridge.UI.setIgnoreTrackEvents(qLabel, true)

        local catLabel = Bridge.UI.createText("talent_cat_" .. slot, box.root, "", 0.0100,
            Bridge.UI.Align.RIGHT, 0.076, 0.014)
        Bridge.UI.setRelPos(catLabel, Bridge.UI.Anchor.TOP_RIGHT, box.root, Bridge.UI.Anchor.TOP_RIGHT, -0.008, -0.011)
        Bridge.UI.setIgnoreTrackEvents(catLabel, true)

        local iconBox = UiKit.CreateBox({
            name = "talent_iconbox_" .. slot,
            parent = box.root,
            w = 0.052,
            h = 0.052,
            borderTex = UiLayoutCfg.tex.borderGold,
            fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0016,
            ignoreTrack = true,
        })
        Bridge.UI.setRelPos(iconBox.root, Bridge.UI.Anchor.TOP, box.root, Bridge.UI.Anchor.TOP, 0, -0.033)

        local icon = Bridge.UI.createBackdrop("talent_icon_" .. slot, iconBox.root, UiLayoutCfg.tex.fillSlate, 0.046, 0.046)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.CENTER, iconBox.root, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local name = Bridge.UI.createText("talent_name_" .. slot, box.root, "", 0.0130,
            Bridge.UI.Align.CENTER, cardW - 0.012, 0.020)
        Bridge.UI.setRelPos(name, Bridge.UI.Anchor.TOP, box.root, Bridge.UI.Anchor.TOP, 0, -0.092)
        Bridge.UI.setIgnoreTrackEvents(name, true)

        local statBox = UiKit.CreateBox({
            name = "talent_statbox_" .. slot,
            parent = box.root,
            w = cardW - 0.016,
            h = 0.054,
            borderTex = UiLayoutCfg.tex.borderDim,
            fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0012,
            ignoreTrack = true,
        })
        Bridge.UI.setRelPos(statBox.root, Bridge.UI.Anchor.TOP, box.root, Bridge.UI.Anchor.TOP, 0, -0.118)

        local statText = Bridge.UI.createText("talent_desc_" .. slot, statBox.root, "", 0.0114,
            Bridge.UI.Align.CENTER, cardW - 0.024, 0.046)
        Bridge.UI.setRelPos(statText, Bridge.UI.Anchor.CENTER, statBox.root, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(statText, true)

        local ctaText = Bridge.UI.createText("talent_cta_" .. slot, box.root,
            UiKit.Color("textSub", "点击领悟"), 0.0102, Bridge.UI.Align.CENTER, cardW - 0.016, 0.016)
        Bridge.UI.setRelPos(ctaText, Bridge.UI.Anchor.BOTTOM, box.root, Bridge.UI.Anchor.BOTTOM, 0, 0.010)
        Bridge.UI.setIgnoreTrackEvents(ctaText, true)

        local cardObj = {
            box = box, band = band, icon = icon, qLabel = qLabel, catLabel = catLabel,
            name = name, statText = statText, ctaText = ctaText,
            normalBorder = UiLayoutCfg.tex.borderSlate, normalFill = UiLayoutCfg.tex.fillSlate,
        }

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "talent_btn_" .. slot, box.root, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, cardW, cardH)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, box.root)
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
                box.setBorderTex(UiLayoutCfg.tex.borderGoldBright)
                box.setFillTex(UiLayoutCfg.tex.fillSlateHover)
                Bridge.UI.setText(ctaText, UiKit.Color("gold", "点击领悟"))
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                box.setBorderTex(cardObj.normalBorder)
                box.setFillTex(cardObj.normalFill)
                Bridge.UI.setText(ctaText, UiKit.Color("textSub", "点击领悟"))
            end)
        end

        _cards[slot] = cardObj
    end

    _rerollBtn = UiKit.CreateButton({
        name = "talent_reroll",
        parent = _modal,
        w = 0.174,
        h = 0.032,
        text = UiKit.Color("gold", "刷新词条 · " .. TalentsCfg.rerollCost .. " G"),
        fontSize = 0.0114,
        style = "gold",
        onClick = function()
            local lp = Bridge.Player.localPlayer()
            if lp ~= nil then
                UiSync.request("talentReroll", "")
            end
        end,
    })
    Bridge.UI.setRelPos(_rerollBtn.root, Bridge.UI.Anchor.BOTTOM, _modal, Bridge.UI.Anchor.BOTTOM, -0.092, 0.014)

    local minBtn = UiKit.CreateButton({
        name = "talent_min",
        parent = _modal,
        w = 0.130,
        h = 0.032,
        text = UiKit.Color("textSub", "稍后选择"),
        fontSize = 0.0114,
        style = "slate",
        onClick = function()
            Talent.hidePanel()
        end,
    })
    Bridge.UI.setRelPos(minBtn.root, Bridge.UI.Anchor.BOTTOM, _modal, Bridge.UI.Anchor.BOTTOM, 0.092, 0.014)

    _panel.setVisible(false)
    UiPool.register("talent", _modal, { layer = 3, visible = false })
end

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
        local lv = Bridge.Hero.getLevel(hero) or 1
        local step = TalentsCfg.levelUpInterval or 2
        if step > 1 and lv % step ~= 0 then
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

    Bridge.Log.info("[Talent] 升级三选一（曜金黑曜三竖卡）初始化完成，天赋池:", #TalentsCfg.pool, "项")
end

return Talent
