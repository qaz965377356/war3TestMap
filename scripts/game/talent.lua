---升级三选一（肉鸽天赋）模块
---玩家英雄每次升级随机抽 3 项天赋供本机选择（强化自己 / 强化军团 / 削弱敌人），点选后全队同步生效
---天赋加成走统一属性管线：
---  英雄天赋 → Defense.state.heroTalents（equipment.buildStats 聚合，经既有属性通道生效）
---  军团天赋 → Defense.state.talentArmy（ai_team.refreshFighterStats 重放叠加）
---  敌方减益 → Defense.state.enemyDebuff（enemy_scaling.getSpawnMult 出怪乘区 + 当场削弱在场敌军）

local Core = require "core.init"
local Config = require "game.config"
local Defense = require "game.defense"
local Equipment = require "game.equipment"
local AITeam = require "game.ai_team"

---@class GameTalent
local Talent = {}

local VFX_PICK = [[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]]
local CARD_TEX = [[UI\Widgets\Console\Human\human-inventory-slotfiller.blp]]
local PANEL_TEX = [[UI\Widgets\EscMenu\Human\human-options-menu-background.blp]]
local ICON_DIR = "ReplaceableTextures\\CommandButtons\\"

-- 天赋池：kind = hero（英雄属性）| army（军团加成）| enemy（敌方减益）
-- hero.stats 的键与 equipment 聚合字段一致
-- enemy.factor 为乘法系数，mult 下限 0.5 防止无限叠薄
local POOL = {
    -- ===== 强化英雄 =====
    { id = "t_str",      kind = "hero",  name = "力量祝福",   desc = "英雄力量 +6",           icon = ICON_DIR .. "BTNTome.blp",                    stats = { str = 6 } },
    { id = "t_agi",      kind = "hero",  name = "敏捷祝福",   desc = "英雄敏捷 +6",           icon = ICON_DIR .. "BTNSlippersOfAgility.blp",        stats = { agi = 6 } },
    { id = "t_int",      kind = "hero",  name = "智慧祝福",   desc = "英雄智力 +6",           icon = ICON_DIR .. "BTNMantleOfIntelligence.blp",     stats = { int = 6 } },
    { id = "t_hp",       kind = "hero",  name = "血脉觉醒",   desc = "英雄最大生命 +300",     icon = ICON_DIR .. "BTNPeriapt.blp",                  stats = { hp = 300 } },
    { id = "t_dmg",      kind = "hero",  name = "利刃精通",   desc = "英雄基础攻击 +12",      icon = ICON_DIR .. "BTNClawsOfAttack.blp",            stats = { dmg = 12 } },
    { id = "t_crit",     kind = "hero",  name = "猎手本能",   desc = "英雄物理暴击 +8%",      icon = ICON_DIR .. "BTNGrimWard.blp",                 stats = { crit = 8 } },
    { id = "t_spell",    kind = "hero",  name = "秘法共鸣",   desc = "英雄法术暴击 +8%",      icon = ICON_DIR .. "BTNStarWand.blp",                 stats = { spellCrit = 8 } },
    { id = "t_leech",    kind = "hero",  name = "嗜血渴望",   desc = "英雄吸血 +6%",          icon = ICON_DIR .. "BTNPotionOfVampirism.blp",        stats = { leech = 6 } },
    { id = "t_regen",    kind = "hero",  name = "生命涌泉",   desc = "英雄回复 +6/秒",        icon = ICON_DIR .. "BTNHealingWard.blp",              stats = { regen = 6 } },
    { id = "t_cdr",      kind = "hero",  name = "时之沙漏",   desc = "英雄冷却缩减 +4%",      icon = ICON_DIR .. "BTNPendantOfEnergy.blp",          stats = { cdr = 4 } },
    { id = "t_thorn",    kind = "hero",  name = "荆棘护体",   desc = "英雄反伤 +12",          icon = ICON_DIR .. "BTNSpellShieldAmulet.blp",        stats = { thorn = 12 } },
    -- ===== 强化军团 =====
    { id = "a_atk",      kind = "army",  name = "军团磨刀",   desc = "AI 部队攻击 +5",        icon = ICON_DIR .. "BTNGlove.blp",                    army = { key = "atk", value = 5 } },
    { id = "a_hp",       kind = "army",  name = "军团血祭",   desc = "AI 部队生命 +120",      icon = ICON_DIR .. "BTNHealthStone.blp",              army = { key = "hp", value = 120 } },
    { id = "a_armor",    kind = "army",  name = "军团铁壁",   desc = "AI 部队护甲 +1",        icon = ICON_DIR .. "BTNMedalionOfCourage.blp",        army = { key = "armor", value = 1 } },
    -- ===== 削弱敌人 =====
    { id = "e_dmg",      kind = "enemy", name = "恐惧侵蚀",   desc = "全体敌方攻击 -8%",      icon = ICON_DIR .. "BTNOrbOfDarkness.blp",            enemy = { key = "dmgMult", factor = 0.92 } },
    { id = "e_hp",       kind = "enemy", name = "枯萎诅咒",   desc = "全体敌方生命 -8%",      icon = ICON_DIR .. "BTNOrbOfFrost.blp",               enemy = { key = "hpMult", factor = 0.92 } },
}

---@type table<string, table> id -> 天赋
local poolById = {}
for i = 1, #POOL do
    poolById[POOL[i].id] = POOL[i]
end

-- 敌方减益乘区下限
local MIN_ENEMY_MULT = 0.5

-- 卡牌品质：数值倍率与展示颜色（普卡默认；紫卡 15% 概率；金卡由击杀 BOSS 授予）
local QUALITY = {
    normal = { name = "普卡", color = "cccccc", mult = 1.0 },
    purple = { name = "紫卡", color = "bb66ff", mult = 1.8 },
    gold = { name = "金卡", color = "ffaa00", mult = 2.6 },
}

---@type table<integer, { ids:string[], quality:string }> pid -> 待选择天赋（ID + 品质）
local _pending = {}
---@type table[] 本地界面句柄
local _frames = {}
local _modal = nil
---@type table<integer, { root:any, name:any, desc:any }>
local _cards = {}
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
    for i = 1, #POOL do
        bag[i] = POOL[i].id
    end
    for i = #bag, 2, -1 do
        local j = math.random(i)
        bag[i], bag[j] = bag[j], bag[i]
    end
    ids[1], ids[2], ids[3] = bag[1], bag[2], bag[3]
    return ids
end

---为一英雄抽三选一（同步上下文；quality 为 nil 时 15% 紫卡，其余普卡）
---@param pid integer
---@param quality string|nil normal/purple/gold
-- 待选队列上限（同帧多触发全部入队，防止吞卡；正常对局不会触顶）
local MAX_QUEUE = 8

---为一英雄追加一次三选一（队列制：同帧多次触发依次排队选择，不再互相吞卡）
---@param pid integer
---@param quality string|nil normal/purple/gold
function Talent.roll(pid, quality)
    quality = quality or (math.random(100) <= 15 and "purple" or "normal")
    if QUALITY[quality] == nil then
        quality = "normal"
    end
    local queue = _pending[pid]
    if queue == nil then
        queue = {}
        _pending[pid] = queue
    end
    if #queue < MAX_QUEUE then
        queue[#queue + 1] = { ids = rollThree(), quality = quality }
    end
    -- 本机是这名玩家时弹出选择面板
    local lp = Core.jass.GetLocalPlayer()
    if lp ~= nil and Core.jass.GetPlayerId(lp) == pid then
        Talent.showPanel()
    end
end

---BOSS 击杀奖励：全员获得金卡三选一
function Talent.grantGoldToAll()
    if Defense.state.isGameOver then
        return
    end
    Core.Player.forEachUser(function(p)
        Talent.roll(Core.jass.GetPlayerId(p), "gold")
    end)
    Core.Player.broadcast(
        Core.Util.colorText("ffaa00", "【BOSS天赋】宿主被击杀，全员获得金卡三选一（数值 2.6 倍）！"), 7)
end

---清波奖励：全员获得一次常规三选一（15% 紫卡）
function Talent.grantWavePicks()
    if Defense.state.isGameOver then
        return
    end
    Core.Player.forEachUser(function(p)
        Talent.roll(Core.jass.GetPlayerId(p))
    end)
end

---本机渲染三张天赋卡（仅展示自己的待选项，卡面按品质着色并标注倍率）
local function renderCards()
    local lp = Core.jass.GetLocalPlayer()
    local first = lp ~= nil and _pending[Core.jass.GetPlayerId(lp)] and _pending[Core.jass.GetPlayerId(lp)][1] or nil
    local ids = first ~= nil and first.ids or nil
    local quality = first ~= nil and first.quality or "normal"
    local qCfg = QUALITY[quality] or QUALITY.normal
    for slot = 1, 3 do
        local card = _cards[slot]
        if card ~= nil then
            local opt = ids ~= nil and poolById[ids[slot]] or nil
            if opt ~= nil then
                Core.UI.setTexture(card.icon, opt.icon)
                Core.japi.DzFrameSetText(card.name,
                    Core.Util.colorText(qCfg.color, "[" .. qCfg.name .. "] ") .. Core.Util.colorText("ffcc88", opt.name))
                local multNote = qCfg.mult ~= 1.0
                    and Core.Util.colorText(qCfg.color, string.format("｜天赋数值 ×%.1f", qCfg.mult))
                    or ""
                Core.japi.DzFrameSetText(card.desc, Core.Util.colorText("cccccc", opt.desc) .. multNote)
            end
        end
    end
end

---本机显示选择面板
function Talent.showPanel()
    if _modal == nil or _modal == 0 then
        return
    end
    renderCards()
    Core.UI.setVisible(_modal, true)
end

---应用天赋（同步回调；以点选 ID 为锚，各端结果一致）
---@param p player
---@param id string
---@return boolean
function Talent.pick(p, id)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local opt = poolById[id]
    if opt == nil then
        return false
    end
    local pid = Core.jass.GetPlayerId(p)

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
    local mult = (QUALITY[pending.quality] and QUALITY[pending.quality].mult) or 1.0
    local function scaled(v)
        return math.floor(v * mult + 0.5)
    end

    if opt.kind == "hero" then
        local talents = getHeroTalents(pid)
        for k, v in pairs(opt.stats or {}) do
            talents[k] = (talents[k] or 0) + scaled(v)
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
        local nextMult = math.max(MIN_ENEMY_MULT, oldMult * factor)
        Defense.state.enemyDebuff[key] = nextMult
        local ratio = nextMult / oldMult

        -- 即时削弱在场敌方战斗单位（含敌方英雄/BOSS，不含建筑），按实际生效比率
        local ep = Core.Player.get(Config.enemyPlayerIndex)
        local list = Core.Unit.enumInRange(0, 0, 20000, function(u)
            return Core.Unit.isAlive(u)
                and Core.jass.GetOwningPlayer(u) == ep
                and not Core.Unit.isStructure(u)
        end)
        for i = 1, #list do
            local u = list[i]
            if key == "hpMult" then
                Core.Unit.setMaxHp(u, Core.Unit.getMaxHp(u) * ratio, false)
            else
                Core.Unit.setBaseDamage(u, Core.Unit.getState(u, Core.jass.ConvertUnitState(0x12)) * ratio)
            end
        end
    end

    table.remove(queue, pickIdx)
    if #queue == 0 then
        _pending[pid] = nil
    end
    Core.Effect.burst(VFX_PICK, Config.base.x, Config.base.y)
    local qualityName = pending ~= nil and QUALITY[pending.quality] ~= nil and QUALITY[pending.quality].name or "普卡"
    Core.Player.broadcast(Core.Util.colorText("66ff66",
        string.format("【天赋觉醒】%s 以%s领悟了「%s」：%s",
            Core.jass.GetPlayerName(p) or "?", qualityName, opt.name, opt.desc)), 5)

    -- 本机是这名玩家：队列还有待选项则刷新卡面，否则收起面板
    local lp = Core.jass.GetLocalPlayer()
    if lp ~= nil and Core.jass.GetPlayerId(lp) == pid then
        if _pending[pid] ~= nil then
            renderCards()
        elseif _modal ~= nil and _modal ~= 0 then
            Core.UI.setVisible(_modal, false)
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
    return _pending[Core.jass.GetPlayerId(p)]
end

---定向投放一张天赋卡到队首（供 BOSS 定向奖励/测试使用）
---@param pid integer
---@param id string 天赋ID
---@param quality string|nil 品质（默认普卡）
---@return boolean 是否投放成功
function Talent.offer(pid, id, quality)
    local opt = poolById[id]
    if opt == nil then
        return false
    end
    quality = quality or "normal"
    if QUALITY[quality] == nil then
        quality = "normal"
    end
    local queue = _pending[pid]
    if queue == nil then
        queue = {}
        _pending[pid] = queue
    end
    table.insert(queue, 1, { ids = { id, id, id }, quality = quality })
    local lp = Core.jass.GetLocalPlayer()
    if lp ~= nil and Core.jass.GetPlayerId(lp) == pid then
        Talent.showPanel()
    end
    return true
end

---清空玩家待选队列（测试用）
---@param p player
function Talent.clearQueue(p)
    if p ~= nil then
        _pending[Core.jass.GetPlayerId(p)] = nil
    end
end

---读取待选项（装备面板/测试用）
---@param p player
---@return string[]|nil
function Talent.getPending(p)
    if p == nil then
        return nil
    end
    local queue = _pending[Core.jass.GetPlayerId(p)]
    return queue ~= nil and queue[1] or nil
end

---构建本机三选一面板（默认隐藏）
local function buildModal()
    if not Core.UI.isAvailable() then
        Core.Log.warn("[Talent] 当前环境不支持 DzFrame，升级三选一不可用")
        return
    end
    local gameUI = Core.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        Core.Log.warn("[Talent] DzGetGameUI 返回空，跳过三选一面板")
        return
    end

    _modal = track(Core.UI.createBackdrop("talent_modal", gameUI, PANEL_TEX, 0.380, 0.330))
    Core.UI.setAbsPos(_modal, Core.UI.Anchor.CENTER, 0.40, 0.330)
    Core.UI.setAlpha(_modal, 236)

    local title = track(Core.UI.createText("talent_title", _modal,
        Core.Util.colorText("ffcc00", "升 级 三 选 一 — 领悟你的天赋"),
        0.0145, Core.UI.Align.CENTER, 0.360, 0.022))
    Core.UI.setRelPos(title, Core.UI.Anchor.TOP, _modal, Core.UI.Anchor.TOP, 0, -0.010)

    local hint = track(Core.UI.createText("talent_hint", _modal,
        Core.Util.colorText("aaaaaa", "强化自己 · 强化军团 · 削弱敌人"),
        0.0095, Core.UI.Align.CENTER, 0.360, 0.014))
    Core.UI.setRelPos(hint, Core.UI.Anchor.TOP, _modal, Core.UI.Anchor.TOP, 0, -0.032)

    for slot = 1, 3 do
        local card = track(Core.UI.createBackdrop("talent_card_" .. slot, _modal, CARD_TEX, 0.344, 0.062))
        Core.UI.setRelPos(card, Core.UI.Anchor.TOP_LEFT, _modal, Core.UI.Anchor.TOP_LEFT, 0.018, -0.056 - (slot - 1) * 0.070)
        Core.UI.setAlpha(card, 195)

        local icon = track(Core.UI.createBackdrop("talent_icon_" .. slot, card, CARD_TEX, 0.038, 0.038))
        Core.UI.setRelPos(icon, Core.UI.Anchor.LEFT, card, Core.UI.Anchor.LEFT, 0.007, 0)

        local name = track(Core.UI.createText("talent_name_" .. slot, card, "", 0.0105,
            Core.UI.Align.LEFT, 0.290, 0.016))
        Core.UI.setRelPos(name, Core.UI.Anchor.TOP_LEFT, card, Core.UI.Anchor.TOP_LEFT, 0.052, -0.005)

        local desc = track(Core.UI.createText("talent_desc_" .. slot, card, "", 0.0088,
            Core.UI.Align.LEFT, 0.290, 0.014))
        Core.UI.setRelPos(desc, Core.UI.Anchor.BOTTOM_LEFT, card, Core.UI.Anchor.BOTTOM_LEFT, 0.052, 0.004)

        local btn = Core.japi.DzCreateFrameByTagName("BUTTON", "talent_btn_" .. slot, card, "", 0)
        if btn ~= nil and btn ~= 0 then
            track(btn)
            Core.japi.DzFrameSetSize(btn, 0.344, 0.062)
            if type(Core.japi.DzFrameSetAllPoints) == "function" then
                Core.japi.DzFrameSetAllPoints(btn, card)
            end
            Core.UI.onEvent(btn, Core.UI.Event.CLICK, function()
                local lp = Core.jass.GetLocalPlayer()
                local queue = lp ~= nil and _pending[Core.jass.GetPlayerId(lp)] or nil
                local first = queue ~= nil and queue[1] or nil
                local pickId = first ~= nil and first.ids ~= nil and first.ids[slot] or nil
                if pickId ~= nil then
                    Core.Sync.send("talentPick", pickId)
                end
            end)
            Core.UI.onEvent(btn, Core.UI.Event.ENTER, function()
                Core.UI.setAlpha(card, 248)
            end)
            Core.UI.onEvent(btn, Core.UI.Event.LEAVE, function()
                Core.UI.setAlpha(card, 195)
            end)
        end

        _cards[slot] = { root = card, icon = icon, name = name, desc = desc }
    end

    Core.UI.setVisible(_modal, false)
end

---初始化
function Talent.init()
    if _inited then
        return
    end
    _inited = true

    buildModal()

    Core.Event.onHeroLevelUp(function(hero)
        if Defense.state.isGameOver then
            return
        end
        local pid = Equipment.getHeroPid(hero)
        if pid ~= nil then
            Talent.roll(pid)
        end
    end)

    Core.Sync.on("talentPick", function(p, payload)
        Talent.pick(p, tostring(payload or ""))
    end)
    Core.Event.onChat("-talent", true, function(p)
        local pid = Core.jass.GetPlayerId(p)
        if _pending[pid] ~= nil and #_pending[pid] > 0 then
            Talent.showPanel()
            if #_pending[pid] > 1 then
                Core.Player.msg(p, Core.Util.colorText("ffaa44", string.format("还有 %d 张待选天赋卡在排队。", #_pending[pid] - 1)), 5)
            end
        else
            Core.Player.msg(p, Core.Util.colorText("cccccc", "当前没有待选择的天赋（升级/清波/击杀BOSS时自动弹出）。"), 4)
        end
    end)

    Core.Log.info("[Talent] 升级三选一天赋初始化完成，天赋池:", #POOL, "项")
end

return Talent
