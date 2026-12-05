---AI 队友模块
---1~4 号玩家位为空时自动补充电脑队友：
---  * 初始守卫留在主基地附近巡逻防守
---  * 后勤基地生产的部队在开战后主动进攻上方亡灵主城
---  * AI 英雄血量过低时撤回生命之泉，恢复后继续推进

local Bridge = require "bridge.engine_bridge"
local Config = require "config.init"
local Defense = require "modules.defense"
local UiSync = require "core.ui_sync"
local Damage = require "core.damage_pipeline"
local Entity = require "core.entity"
local EventBus = require "core.event_bus"
local BuffManager = require "core.buff_manager"

---@class GameAITeam
local AITeam = {}

------------------------------------------------------------------
-- 友军战术指令（铁壁固守 / 全线反推 / 元素齐射）
-- 冷却用 aiTick tick 计数（1s 精度，联机确定性），执行经 UiSync 同步回调校验金币
------------------------------------------------------------------
local TACTIC_DEFS = {
    hold     = { name = "铁壁固守", cost = 0,   cdTicks = 120, durationTicks = 25,
                 desc = "全员回防主基地固守 25 秒" },
    push_all = { name = "全线反推", cost = 150, cdTicks = 90,  durationTicks = 20,
                 desc = "守卫也加入进攻，全线压制推进 20 秒" },
    volley   = { name = "元素齐射", cost = 200, cdTicks = 60,  durationTicks = 0,
                 desc = "三路友军对防区内敌人打出五系元素齐射" },
}
local TACTIC_ORDER = { "hold", "push_all", "volley" }
local VOLLEY_ELEMENTS = { "fire", "frost", "water", "thunder", "light" }
local VOLLEY_VFX = {
    fire = [[Abilities\Spells\Human\FlameStrike\FlameStrikeTarget.mdx]],
    frost = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget.mdx]],
    water = [[Abilities\Spells\Other\BreathOfFrost\BreathOfFrostMissile.mdx]],
    thunder = [[Abilities\Spells\Other\Monsoon\MonsoonBoltTarget.mdx]],
    light = [[Abilities\Spells\NightElf\Starfall\StarfallTarget.mdx]],
}

---@type string auto | hold | push_all 当前全局战术模式
local _tacticMode = "auto"
---@type integer 模式恢复 auto 的 tick
local _tacticExpireTick = 0
---@type table<string, integer> 各战术就绪 tick
local _tacticReadyTick = { hold = 0, push_all = 0, volley = 0 }
---@type integer 分路集火目标（0=均衡三路, 1=左路, 2=中路, 3=右路）
local _focusLane = 0

local SLOT_COUNT = 4
local DEFEND_RANGE = 1300
local ENGAGE_RANGE = 800
local SIEGE_TARGET_RANGE = 1400 -- 投石车搜索敌方建筑的半径
local TICK_INTERVAL = 1.0
local PATROL_MOVE_INTERVAL = 4
local PUSH_INTERVAL = 5
local RESPAWN_DELAY = 14.0
local HERO_RETREAT_RATIO = 0.30
local HERO_RESUME_RATIO = 0.70

-- AI 队友守卫兵种配置：基础属性 + 随波数成长，避免后期完全打不动亡灵部队
local AI_UNIT_TYPES = {
    { typeId = "hfoo", stats = { maxHp = 900, damage = 26, armor = 5, moveSpeed = 270 },
      growth = { maxHp = 110, damage = 7, armorPer2Wave = 1 } },
    { typeId = "hrif", stats = { maxHp = 700, damage = 32, armor = 4, moveSpeed = 270 },
      growth = { maxHp = 95, damage = 8, armorPer2Wave = 1 } },
    { typeId = "hkni", stats = { maxHp = 1100, damage = 38, armor = 6, moveSpeed = 285 },
      growth = { maxHp = 135, damage = 10, armorPer2Wave = 1 } },
}

local AI_TROOP_GROWTH = { maxHp = 110, damage = 7, armorPer2Wave = 1 }
local AI_SIEGE_GROWTH = { maxHp = 100, damage = 12, armorPer2Wave = 1 }

-- AI 英雄同样随波数成长（等级 + 属性），否则后期只能当靶子
local AI_HERO_GROWTH = { maxHp = 260, damage = 14, armorPer2Wave = 1 }

-- 基地附近的巡逻点（相对基地坐标的偏移）
local PATROL_POINTS = {
    { x = -420, y = -500 },
    { x = 420, y = -500 },
    { x = -620, y = -920 },
    { x = 620, y = -920 },
    { x = 0, y = -1060 },
    { x = 0, y = -560 },
}

-- 军团强化护甲技能组合表（{数值, 技能ID}，降序贪心可表示 0..30 全部整数）
local ARMY_ARMOR_ABILITIES = {
    { 8, "AId8" },
    { 7, "AId7" },
    { 5, "AId5" },
    { 4, "AId4" },
    { 3, "AId3" },
    { 2, "AId2" },
    { 1, "AId1" },
}

---把军团护甲加值以技能形式绝对重写到单位（先移除全部再组装，幂等；
---AI 单位不会持有其他 AId 系技能，移除无副作用）
---@param u unit
---@param armorValue integer 护甲加值
local function setArmyArmor(u, armorValue)
    for i = 1, #ARMY_ARMOR_ABILITIES do
        Bridge.Unit.removeAbility(u, Bridge.Util.s2id(ARMY_ARMOR_ABILITIES[i][2]))
    end
    local remaining = math.min(armorValue, 30)
    for i = 1, #ARMY_ARMOR_ABILITIES do
        local value = ARMY_ARMOR_ABILITIES[i][1]
        if remaining >= value then
            remaining = remaining - value
            Bridge.Unit.addAbility(u, Bridge.Util.s2id(ARMY_ARMOR_ABILITIES[i][2]))
        end
    end
end

---@type table[] AI 单位记录
local _records = {}
---@type player[] 已接管为空位的 AI 玩家
local _aiPlayers = {}
local _inited = false
local _tickCount = 0
local _lastWave = 0
local _lastEnemyTier = 0

local function getEnemyScalingTier()
    local ok, EnemyScaling = pcall(require, "modules.enemy_scaling")
    if ok and type(EnemyScaling) == "table" and type(EnemyScaling.getTier) == "function" then
        return math.max(0, EnemyScaling.getTier() or 0)
    end
    return 0
end

---判断某个玩家位是否为在线人类
---@param p player
---@return boolean
local function isUserSlot(p)
    return Bridge.Player.slotState(p) == Bridge.CONST.PLAYER_SLOT_STATE_PLAYING
        and Bridge.Player.isUser(p)
end

---判断生命之泉是否可用
---@return boolean
local function isFountainAlive()
    local fountain = Defense.state.fountainUnit
    return fountain ~= nil and Bridge.Unit.isAlive(fountain)
end

---按军团强化等级刷新单个部队的属性（基于 rec.stats 确定性重放，可重复调用）
---@param rec table
---@param fillLife boolean|nil 是否把当前生命补到新上限（出生/每波整补时用）
function AITeam.refreshFighterStats(rec, fillLife)
    local unit = rec.unit
    if unit == nil or unit == 0 or not Bridge.Unit.isAlive(unit) then
        return
    end
    local stats = rec.stats or {}
    local levels = Defense.state.armyLevels or { atk = 0, hp = 0, armor = 0 }
    -- 军团强化等级 + 升级天赋/商店团队加成 + 英雄自身商店装备，多条加成线叠加后确定性重放
    local talentArmy = Defense.state.talentArmy or { atk = 0, hp = 0, armor = 0 }
    local shop = rec.shopBonus or { atk = 0, hp = 0, armor = 0 }
    local atkCfg = Config.armyUpgrades.atk
    local hpCfg = Config.armyUpgrades.hp
    local armorCfg = Config.armyUpgrades.armor
    -- 守卫/AI 英雄与后勤部队按当前波数及敌方进化档位成长（1~4 波保基线，第 5 波起强力加速）
    local wave = math.max(0, Defense.state.currentWave or 0)
    local eTier = getEnemyScalingTier()
    local growth = rec.growth
    local waveDelta = (rec.isHero or rec.role == "guard") and wave or math.max(0, wave - (rec.spawnWave or 0))
    local growHp = growth ~= nil and waveDelta * (growth.maxHp or 0) or 0
    local growDmg = growth ~= nil and waveDelta * (growth.damage or 0) or 0
    local growArmor = growth ~= nil and math.floor(waveDelta / 2) * (growth.armorPer2Wave or 0) or 0

    local lateWave = math.max(0, wave - 4)
    local lateTier = math.max(0, eTier - 3)
    local lateHp, lateDmg, lateArmor = 0, 0, 0
    if lateWave > 0 or lateTier > 0 then
        if rec.isHero then
            lateHp = lateWave * 900 + lateWave * lateWave * 140 + lateTier * 450
            lateDmg = lateWave * 45 + lateWave * lateWave * 8 + lateTier * 25
            lateArmor = math.floor(lateWave * 0.8) + math.floor(lateTier / 2)
        elseif rec.siege then
            lateHp = lateWave * 300 + lateWave * lateWave * 35 + lateTier * 180
            lateDmg = lateWave * 28 + lateWave * lateWave * 5 + lateTier * 18
            lateArmor = math.floor(lateWave / 2) + math.floor(lateTier / 3)
        else
            lateHp = lateWave * 380 + lateWave * lateWave * 45 + lateTier * 220
            lateDmg = lateWave * 18 + lateWave * lateWave * 3 + lateTier * 12
            lateArmor = math.floor(lateWave / 2) + math.floor(lateTier / 3)
        end
    end

    -- 霍克钢铁阵线 / 全军总攻对军团的乘数（平衡数值集中在 config/balance_cfg）
    local HawkeBal = require("config.balance_cfg").hawke
    local presence = (Entity.getGlobal("hawkePresence") == true) or (Defense.state.hawkePresence == true)
    local rallying = ((Entity.getGlobal("hawkeRallyTicks") or Defense.state.hawkeRallyTicks or 0) > 0)

    if stats.damage ~= nil then
        local dmg = stats.damage + growDmg + lateDmg + levels.atk * atkCfg.per + (talentArmy.atk or 0) + (shop.atk or 0)
        if presence then
            dmg = math.floor(dmg * HawkeBal.passive.armyAtkMult + 0.5)
        end
        if rallying then
            dmg = math.floor(dmg * HawkeBal.r.aiDmgMult + 0.5)
        end
        Bridge.Unit.setBaseDamage(unit, dmg)
    end
    if stats.maxHp ~= nil and stats.maxHp > 0 then
        local hp = stats.maxHp + growHp + lateHp + levels.hp * hpCfg.per + (talentArmy.hp or 0) + (shop.hp or 0)
        if presence then
            hp = math.floor(hp * HawkeBal.passive.armyHpMult + 0.5)
        end
        Bridge.Unit.setMaxHp(unit, hp, fillLife == true)
    end
    local extraArmor = presence and HawkeBal.passive.armyArmor or 0
    setArmyArmor(unit, levels.armor * armorCfg.per + (talentArmy.armor or 0) + (shop.armor or 0) + extraArmor + growArmor + lateArmor)
    if stats.moveSpeed ~= nil and stats.moveSpeed > 0 then
        local spd = rallying and math.min(522, stats.moveSpeed * HawkeBal.r.aiSpeedMult) or stats.moveSpeed
        Bridge.Unit.setMoveSpeed(unit, spd)
    end
end

---刷新全部在场部队（购买军团强化、波次推进整补时调用）
---@param fillLife boolean|nil 是否同时把当前生命补满
function AITeam.refreshAllFighters(fillLife)
    for i = 1, #_records do
        AITeam.refreshFighterStats(_records[i], fillLife)
    end
end

---遍历全部部队记录（测试/统计用）
---@param fn fun(rec:table)
function AITeam.forEachFighter(fn)
    for i = 1, #_records do
        fn(_records[i])
    end
end

-- AI 英雄技能加点顺序（按英雄等级逐级学习，第 6 级优先点出大招/关键技能）
local AI_HERO_SKILL_BUILD = {
    Hmkg = { "AHtb", "AHtc", "AHtb", "AHtc", "AHtb", "AHav", "AHtc", "AHbh", "AHbh", "AHbh" },
    Hpal = { "AHhb", "AHds", "AHhb", "AHds", "AHhb", "AHad", "AHds", "AHad", "AHad", "AHre" },
    Hamg = { "AHwe", "AHbz", "AHwe", "AHbz", "AHwe", "AHab", "AHbz", "AHab", "AHab", "AHmt" },
    Hblm = { "AHfs", "AHbn", "AHfs", "AHbn", "AHfs", "AHpx", "AHbn", "AHdr", "AHdr", "AHdr" },
}
-- 每个 AI 英雄的全部可学技能（用于统计已投技能点，失败时下轮重试）
local AI_HERO_SKILL_IDS = {
    Hmkg = { "AHtb", "AHtc", "AHbh", "AHav" },
    Hpal = { "AHhb", "AHds", "AHad", "AHre" },
    Hamg = { "AHwe", "AHbz", "AHab", "AHmt" },
    Hblm = { "AHfs", "AHbn", "AHdr", "AHpx" },
}
local HERO_CAST_INTERVAL = 4 -- 英雄施法尝试间隔（秒；引擎自行处理技能冷却）
local HERO_MANA_REGEN = 6   -- AI 英雄每秒额外回蓝，保证技能能持续释放
local _learnedLevels = {}   -- 英雄单位 -> 已学习到的等级（按级加点，避免重复消耗技能点）

---让 AI 英雄按等级逐级学习技能（重复调用不会重复投点）
---@param hero unit
---@param typeIdStr string 四字符单位ID
function AITeam.learnHeroSkills(hero, typeIdStr)
    local build = AI_HERO_SKILL_BUILD[typeIdStr]
    if build == nil or hero == nil or hero == 0 then
        return
    end
    local level = math.min(Bridge.Hero.getLevel(hero), #build)
    local learned = _learnedLevels[hero] or 0
    for lv = learned + 1, level do
        pcall(Bridge.Hero.learnSkill, hero, Bridge.Util.s2id(build[lv]))
    end
    -- 用实际已投技能点校验，技能点不足导致学习失败时下次继续重试
    local spent = 0
    local ids = AI_HERO_SKILL_IDS[typeIdStr]
    if ids ~= nil then
        for i = 1, #ids do
            spent = spent + Bridge.Unit.getAbilityLevel(hero, Bridge.Util.s2id(ids[i]))
        end
    end
    local reached = math.min(level, spent)
    if reached > learned then
        _learnedLevels[hero] = reached
    end
end

---创建或复活一个守卫单位
---@param rec table
local function spawnRecord(rec)
    if Defense.state.isGameOver then
        return
    end
    local unit = Bridge.Unit.create(rec.player, rec.typeId, rec.x, rec.y, 270)
    if unit == nil then
        Bridge.Log.warn("[AITeam] AI 单位创建失败:", rec.typeId)
        return
    end
    Bridge.Unit.setStats(unit, rec.stats)
    rec.unit = unit
    -- 出生时直接按当前波数成长后的属性补满生命
    AITeam.refreshFighterStats(rec, true)

    local pt = PATROL_POINTS[rec.patrolIdx]
    Bridge.Unit.issueMove(unit, Config.base.x + pt.x + rec.offsetX, Config.base.y + pt.y + rec.offsetY)
end

---统计并按真人人数接管空玩家位（多人减少 AI 队友数量）
---@return player[] AI 玩家列表, player[] 在线人类
local function setupAIPlayers()
    local humans = Bridge.Player.activeUsers()
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local aiByUsers = Config.aiCountByUsers or {}
    local humanCount = math.max(1, math.min(SLOT_COUNT, #humans))
    local wantAI = aiByUsers[humanCount]
    if wantAI == nil then
        wantAI = math.max(0, 3 - humanCount)
    end
    local aiList = {}

    for i = 0, SLOT_COUNT - 1 do
        if #aiList >= wantAI then
            break
        end
        local p = Bridge.Player.get(i)
        if not isUserSlot(p) then
            pcall(Bridge.Player.setController, p, Bridge.CONST.MAP_CONTROL_COMPUTER)
            pcall(Bridge.Player.setName, p, string.format("AI 队友 %d", i + 1))
            aiList[#aiList + 1] = p
        end
    end

    for i = 1, #aiList do
        local ai = aiList[i]
        for j = 1, #humans do
            Bridge.Player.setAlliance(ai, humans[j], true)
        end
        for j = 1, #aiList do
            if ai ~= aiList[j] then
                Bridge.Player.setAlliance(ai, aiList[j], true)
            end
        end
        Bridge.Player.setAlliance(ai, enemy, false)
        Bridge.Player.setState(ai, Bridge.CONST.PLAYER_STATE_RESOURCE_GOLD, 0)
    end

    return aiList, humans
end

---获取已接管的 AI 玩家列表
---@return player[]
function AITeam.getAIPlayers()
    return _aiPlayers
end

---统计指定 AI 玩家当前存活的战斗单位数量
---@param p player
---@return integer
function AITeam.getAliveFighterCount(p)
    local count = 0
    for i = 1, #_records do
        local rec = _records[i]
        if rec.player == p and rec.unit ~= nil and Bridge.Unit.isAlive(rec.unit) then
            count = count + 1
        end
    end
    return count
end

---三路元素齐射：三路防区内敌人吃五系元素伤害 + 各玩家英雄周围 550 码可见特效圈
local function fireVolley()
    local wave = math.max(1, Defense.state.currentWave)
    local lateWave = math.max(0, wave - 4)
    local volleyDmg = 40 + wave * 8 + lateWave * 45
    local laneElem = { "fire", "frost", "thunder" }

    -- 齐射来源：任一存活友军（击杀归属）
    local sourceUnit = nil
    for i = 1, #_records do
        local rec = _records[i]
        if rec.unit ~= nil and Bridge.Unit.isAlive(rec.unit) then
            sourceUnit = rec.unit
            break
        end
    end

    for laneIdx = 1, #Config.spawnPoints do
        local lane = Config.spawnPoints[laneIdx]
        local lx, ly = lane.x, lane.y
        -- 以本路最前线的推进友军为锚（无友军时用路点）
        for i = 1, #_records do
            local rec = _records[i]
            if rec.role == "push" and (rec.lane or 0) + 1 == laneIdx
                and rec.unit ~= nil and Bridge.Unit.isAlive(rec.unit) then
                lx, ly = Bridge.Unit.getXY(rec.unit)
                break
            end
        end
        local element = laneElem[laneIdx]
        Bridge.Effect.timed(VOLLEY_VFX[element], lx, ly, 1.2, 1.8, { core = true })
        if sourceUnit ~= nil then
            local srcOwner = Bridge.Player.owner(sourceUnit)
            local targets = Bridge.Unit.enumInRange(lx, ly, 550, function(u)
                return Bridge.Unit.isAlive(u)
                    and not Bridge.Unit.isStructure(u)
                    and Bridge.Unit.isEnemy(u, srcOwner)
            end)
            for i = 1, #targets do
                Damage.fire {
                    source = sourceUnit, target = targets[i],
                    amount = volleyDmg, type = Damage.TYPE_MAGIC,
                    element = VOLLEY_ELEMENTS[(laneIdx + i - 1) % #VOLLEY_ELEMENTS + 1],
                }
            end
        end
    end

    -- 各玩家英雄周围 550 码可见特效圈（延迟 require 防循环依赖）
    local Hero = require "modules.hero_system"
    Bridge.Player.forEachUser(function(p)
        local hero = Hero.get(p)
        if hero ~= nil and Bridge.Unit.isAlive(hero) then
            local hx, hy = Bridge.Unit.getXY(hero)
            for i = 1, 12 do
                local deg = i * 30
                local px, py = Bridge.Util.polarOffset(hx, hy, 550, deg)
                Bridge.Effect.timed(VOLLEY_VFX[VOLLEY_ELEMENTS[(i % #VOLLEY_ELEMENTS) + 1]], px, py, 0.8, 0.7)
            end
        end
    end)

    Bridge.Player.broadcast(Bridge.Util.colorText("f5c451", "三路元素齐射已锁定！"), 5)
end

---执行战术指令（同步回调；校验冷却与金币）
---@param tacticId string hold | push_all | volley
---@param p player|nil 付费玩家（免费战术可为 nil）
---@return boolean ok
---@return string|nil reason 失败原因
function AITeam.ExecuteTactic(tacticId, p)
    local def = TACTIC_DEFS[tacticId]
    if def == nil or Defense.state.isGameOver then
        return false, "无效战术"
    end
    if _tickCount < _tacticReadyTick[tacticId] then
        return false, string.format("%s 冷却中（剩余 %d 秒）", def.name, _tacticReadyTick[tacticId] - _tickCount)
    end
    if def.cost > 0 and p ~= nil then
        if not Bridge.Player.spendGold(p, def.cost) then
            return false, string.format("金币不足（需要 %d 金币）", def.cost)
        end
    end
    _tacticReadyTick[tacticId] = _tickCount + def.cdTicks

    if tacticId == "hold" then
        _tacticMode = "hold"
        _tacticExpireTick = _tickCount + def.durationTicks
        Bridge.Player.broadcast(Bridge.Util.colorText("66ddff",
            string.format("【战术指令】%s！全部友军回防主基地（%d 秒）", def.name, def.durationTicks)), 5)
        Bridge.Player.pingMinimap(Config.base.x, Config.base.y, 4, 80, 200, 255)
    elseif tacticId == "push_all" then
        _tacticMode = "push_all"
        _tacticExpireTick = _tickCount + def.durationTicks
        Bridge.Player.broadcast(Bridge.Util.colorText("66ff66",
            string.format("【战术指令】%s！守卫部队也全线压上（%d 秒）", def.name, def.durationTicks)), 5)
    else
        fireVolley()
    end
    return true
end

---读取战术面板状态（HUD 渲染用）
---@return table { mode, remain, focusLane, ready = {[id]=剩余冷却秒}, defs, order }
function AITeam.getTacticState()
    local ready = {}
    for i = 1, #TACTIC_ORDER do
        local id = TACTIC_ORDER[i]
        local remain = _tacticReadyTick[id] - _tickCount
        ready[id] = remain > 0 and remain or 0
    end
    return {
        mode = _tacticMode,
        remain = math.max(0, _tacticExpireTick - _tickCount),
        focusLane = _focusLane,
        ready = ready,
        defs = TACTIC_DEFS,
        order = TACTIC_ORDER,
    }
end

---设定 AI 进攻部队的集火分路（0=均衡三路, 1=左路, 2=中路, 3=右路；GP4）
---@param laneIdx integer
---@param p player|nil
---@return integer
function AITeam.setFocusLane(laneIdx, p)
    if Defense.state.isGameOver then
        return _focusLane
    end
    local idx = math.floor(tonumber(laneIdx) or 0)
    if idx < 0 or idx > 3 then
        idx = 0
    end
    _focusLane = idx
    local names = { [0] = "均衡三路", [1] = "集火左路", [2] = "集火中路", [3] = "集火右路" }
    if p ~= nil then
        Bridge.Player.broadcast(Bridge.Util.colorText("38bdf8",
            string.format("【军团指挥】%s 切换友军进攻路线为：%s",
                tostring(Bridge.Player.name(p) or "玩家"), names[idx])), 4)
    end
    return _focusLane
end

---读取当前 AI 集火分路（0=均衡, 1=左, 2=中, 3=右）
---@return integer
function AITeam.getFocusLane()
    return _focusLane
end

---读取三路推进兵团存活数（HUD 三路协防显示用；有序数组 0左 1中 2右）
---@return integer[]
function AITeam.getLaneFighterCounts()
    local counts = { 0, 0, 0 }
    for i = 1, #_records do
        local rec = _records[i]
        if rec.role == "push" and rec.unit ~= nil and Bridge.Unit.isAlive(rec.unit) then
            local lane = (rec.lane or 0) % 3 + 1
            counts[lane] = counts[lane] + 1
        end
    end
    return counts
end

---将后勤基地生产的单位或英雄注册到战斗 AI
---@param p player
---@param unit unit
---@param isHero boolean|nil 是否为英雄
---@param stats table|nil 复活时重新应用的属性
---@param isSiege boolean|nil 是否为攻城单位（投石车：优先攻击敌方建筑）
function AITeam.registerFighter(p, unit, isHero, stats, isSiege)
    if p == nil or unit == nil then
        return
    end
    local x, y = Bridge.Unit.getXY(unit)
    local rec = {
        player = p,
        typeId = Bridge.Unit.typeId(unit),
        x = x,
        y = y,
        stats = stats,
        unit = unit,
        patrolIdx = (#_records % #PATROL_POINTS) + 1,
        offsetX = 0,
        offsetY = 0,
        respawn = isHero == true,
        isHero = isHero == true,
        spawnWave = math.max(0, Defense.state.currentWave or 0),
        growth = isHero == true and AI_HERO_GROWTH or (isSiege == true and AI_SIEGE_GROWTH or AI_TROOP_GROWTH),
        siege = isSiege == true,
        retreat = false,
        role = "push",
        lane = (#_records % 3), -- 分路：0左 1中 2右（推进时先沿路行军再合围主城）
        castAccum = 0,
        castIndex = 0,
        pushOffsetX = ((#_records % 5) - 2) * 70,
        pushOffsetY = ((#_records % 3) - 1) * 50,
    }
    _records[#_records + 1] = rec
    AITeam.refreshFighterStats(rec)

    if Defense.state.currentWave > 0 then
        Bridge.Unit.issueAttackMove(unit, Config.enemyBase.x + rec.pushOffsetX, Config.enemyBase.y - 120 + rec.pushOffsetY)
    else
        -- 战斗尚未开始时先回到主基地附近待命
        local pt = PATROL_POINTS[rec.patrolIdx]
        Bridge.Unit.issueMove(unit, Config.base.x + pt.x, Config.base.y + pt.y)
    end
end

---在指定中心附近寻找最近的敌方单位
---@param p player
---@param fromX number 距离参考点X
---@param fromY number 距离参考点Y
---@param cx number 搜索中心X
---@param cy number 搜索中心Y
---@param radius number 搜索半径
---@return unit|nil
local function findNearestEnemy(p, fromX, fromY, cx, cy, radius)
    local list = Bridge.Unit.enumInRange(cx, cy, radius, function(u)
        return Bridge.Unit.isAlive(u)
            and Bridge.Unit.isEnemy(u, p)
            and not Bridge.Unit.isStructure(u)
    end)

    local best = nil
    local bestDist = math.huge
    for i = 1, #list do
        local ux, uy = Bridge.Unit.getXY(list[i])
        local dx = ux - fromX
        local dy = uy - fromY
        local dist = dx * dx + dy * dy
        if dist < bestDist then
            bestDist = dist
            best = list[i]
        end
    end
    return best
end

---寻找最近的敌方建筑（投石车攻城目标）
---@param p player
---@param ux number 单位X
---@param uy number 单位Y
---@param radius number 搜索半径
---@return unit|nil
local function findNearestEnemyStructure(p, ux, uy, radius)
    local list = Bridge.Unit.enumInRange(ux, uy, radius, function(u)
        return Bridge.Unit.isAlive(u)
            and Bridge.Unit.isEnemy(u, p)
            and Bridge.Unit.isStructure(u)
    end)

    local best = nil
    local bestDist = math.huge
    for i = 1, #list do
        local sx, sy = Bridge.Unit.getXY(list[i])
        local dx = sx - ux
        local dy = sy - uy
        local dist = dx * dx + dy * dy
        if dist < bestDist then
            bestDist = dist
            best = list[i]
        end
    end
    return best
end

---寻找附近受伤最重的友军（圣光治疗目标，包含玩家英雄）
---@param p player 施法者所属玩家
---@param cx number 搜索中心X
---@param cy number 搜索中心Y
---@param radius number 搜索半径
---@return unit|nil
local function findWoundedAlly(p, cx, cy, radius)
    local list = Bridge.Unit.enumInRange(cx, cy, radius, function(u)
        return Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isStructure(u)
            and not Bridge.Unit.isEnemy(u, p)
            and Bridge.Unit.getMaxHp(u) > 0
    end)
    local best, bestRatio = nil, 0.70
    for i = 1, #list do
        local u = list[i]
        local m = Bridge.Unit.getMaxHp(u)
        local ratio = Bridge.Unit.getHp(u) / m
        if ratio < bestRatio then
            bestRatio = ratio
            best = u
        end
    end
    return best
end

---判断英雄是否已学会指定技能
---@param hero unit
---@param rawcode string
---@return boolean
local function hasAbility(hero, rawcode)
    return Bridge.Unit.getAbilityLevel(hero, Bridge.Util.s2id(rawcode)) > 0
end

---统计指定点附近的敌对非建筑单位数量
---@param p player
---@param cx number
---@param cy number
---@param radius number
---@return integer
local function countEnemiesInRange(p, cx, cy, radius)
    local list = Bridge.Unit.enumInRange(cx, cy, radius, function(u)
        return Bridge.Unit.isAlive(u)
            and Bridge.Unit.isEnemy(u, p)
            and not Bridge.Unit.isStructure(u)
    end)
    return #list
end

---判断附近是否已有该 AI 召唤的水元素
---@param p player
---@param cx number
---@param cy number
---@return boolean
local function hasWaterElemental(p, cx, cy)
    local ids = {
        [Bridge.Util.s2id("hwat")] = true,
        [Bridge.Util.s2id("hwt2")] = true,
        [Bridge.Util.s2id("hwt3")] = true,
    }
    local list = Bridge.Unit.enumInRange(cx, cy, 700, function(u)
        return Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isEnemy(u, p)
            and ids[Bridge.Unit.typeId(u)] == true
    end)
    return #list > 0
end

---后期 AI 英雄施法追加随波次/进化成长的技能余波，弥补原版 3 级技能后期刮痧
---@param hero unit
---@param cx number
---@param cy number
---@param radius number
---@param element string|nil
local function castLateSkillSurge(hero, cx, cy, radius, element)
    local wave = math.max(0, Defense.state.currentWave or 0)
    if wave < 5 or hero == nil or not Bridge.Unit.isAlive(hero) then
        return
    end
    local eTier = getEnemyScalingTier()
    local bonusDmg = 120 + wave * 65 + eTier * 45
    local owner = Bridge.Player.owner(hero)
    local list = Bridge.Unit.enumInRange(cx, cy, radius or 260, function(u)
        return Bridge.Unit.isAlive(u) and Bridge.Unit.isEnemy(u, owner) and not Bridge.Unit.isStructure(u)
    end)
    table.sort(list, function(a, b)
        return Bridge.Unit.handleId(a) < Bridge.Unit.handleId(b)
    end)
    for i = 1, #list do
        Damage.fire {
            source = hero,
            target = list[i],
            amount = bonusDmg,
            type = Damage.TYPE_MAGIC,
            element = element,
            isSecondary = true,
            silent = true,
        }
    end
end

---AI 英雄尝试施法（每 HERO_CAST_INTERVAL 秒尝试一次，冷却/蓝量由引擎裁决）
---@param rec table
---@return integer|nil hold 施法后需要停手的秒数；未施法返回 nil
local function tryHeroCast(rec)
    local hero = rec.unit
    local hx, hy = Bridge.Unit.getXY(hero)
    -- 蓝量门槛：低于 50 点不浪费指令
    if (Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MANA) or 0) < 50 then
        return nil
    end

    local target = findNearestEnemy(rec.player, hx, hy, hx, hy, 650)
    local tx, ty = 0, 0
    if target ~= nil then
        tx, ty = Bridge.Unit.getXY(target)
    end
    local maxHp = Bridge.Unit.getMaxHp(hero)
    local hpRatio = maxHp > 0 and (Bridge.Unit.getHp(hero) / maxHp) or 1

    if rec.typeId == "Hpal" then
        -- 圣骑士：残血先开盾，其次圣光治疗附近友军（含玩家），无伤员时用圣光输出
        if hpRatio <= 0.60 and hasAbility(hero, "AHds")
            and (_tickCount - (rec.shieldTryTick or -999) >= 35) then
            rec.shieldTryTick = _tickCount
            pcall(Bridge.Unit.orderInstant, hero, "divineshield")
            return 1
        end
        local ally = findWoundedAlly(rec.player, hx, hy, 800)
        if ally ~= nil and hasAbility(hero, "AHhb")
            and (_tickCount - (rec.holyTryTick or -999) >= 5) then
            rec.holyTryTick = _tickCount
            pcall(Bridge.Unit.orderTarget, hero, "holybolt", ally)
            return 1
        end
        if target ~= nil and hasAbility(hero, "AHhb")
            and (_tickCount - (rec.holyTryTick or -999) >= 5) then
            rec.holyTryTick = _tickCount
            pcall(Bridge.Unit.orderTarget, hero, "holybolt", target)
            castLateSkillSurge(hero, tx, ty, 240, "light")
            return 1
        end
        return nil
    end

    if target == nil then
        return nil
    end

    if rec.typeId == "Hmkg" then
        -- 山丘之王：身边人多先雷霆一击，危险时开化身，其余风暴之锤点杀
        local nearCount = countEnemiesInRange(rec.player, hx, hy, 300)
        if hasAbility(hero, "AHav") and (hpRatio <= 0.55 or nearCount >= 3)
            and (_tickCount - (rec.avatarTryTick or -999) >= 60) then
            rec.avatarTryTick = _tickCount
            pcall(Bridge.Unit.orderInstant, hero, "avatar")
            return 1
        end
        if hasAbility(hero, "AHtc") and nearCount >= 2
            and (_tickCount - (rec.thunderTryTick or -999) >= 7) then
            rec.thunderTryTick = _tickCount
            pcall(Bridge.Unit.orderInstant, hero, "thunderclap")
            castLateSkillSurge(hero, hx, hy, 280, "thunder")
            return 1
        end
        if hasAbility(hero, "AHtb")
            and (_tickCount - (rec.boltTryTick or -999) >= 9) then
            rec.boltTryTick = _tickCount
            pcall(Bridge.Unit.orderTarget, hero, "thunderbolt", target)
            castLateSkillSurge(hero, tx, ty, 220, "thunder")
            return 1
        end
        return nil
    end

    if rec.typeId == "Hamg" then
        -- 大魔法师：场上没有水元素就召唤，否则暴雪覆盖敌群
        if hasAbility(hero, "AHwe") and not hasWaterElemental(rec.player, hx, hy)
            and (_tickCount - (rec.summonTryTick or -999) >= 22) then
            rec.summonTryTick = _tickCount
            pcall(Bridge.Unit.orderInstant, hero, "waterelemental")
            return 1
        end
        if hasAbility(hero, "AHbz") then
            pcall(Bridge.Unit.orderPoint, hero, "blizzard", tx, ty)
            castLateSkillSurge(hero, tx, ty, 280, "frost")
            return 6
        end
        return nil
    end

    if rec.typeId == "Hblm" then
        -- 血法师：凤凰（有敌群时）→ 烈焰风暴 → 放逐 → 吸魔，按轮转依次尝试
        local nearCount = countEnemiesInRange(rec.player, hx, hy, 450)
        if hasAbility(hero, "AHpx") and nearCount >= 2
            and (_tickCount - (rec.phoenixTryTick or -999) >= 125) then
            rec.phoenixTryTick = _tickCount
            pcall(Bridge.Unit.orderPoint, hero, "summonphoenix", hx + 80, hy + 80)
            return 2
        end

        rec.castIndex = (rec.castIndex or 0) + 1
        local step = rec.castIndex % 3
        if step == 0 and hasAbility(hero, "AHfs") then
            pcall(Bridge.Unit.orderPoint, hero, "flamestrike", tx, ty)
            castLateSkillSurge(hero, tx, ty, 280, "fire")
            return 2
        elseif step == 1 and hasAbility(hero, "AHbn") then
            pcall(Bridge.Unit.orderTarget, hero, "banish", target)
            return 1
        elseif hasAbility(hero, "AHdr") then
            local mana = Bridge.Unit.getState(target, Bridge.CONST.UNIT_STATE_MANA) or 0
            if mana >= 30 then
                pcall(Bridge.Unit.orderTarget, hero, "drain", target)
                return 1
            end
        end
        if hasAbility(hero, "AHfs") then
            pcall(Bridge.Unit.orderPoint, hero, "flamestrike", tx, ty)
            castLateSkillSurge(hero, tx, ty, 280, "fire")
            return 2
        end
        return nil
    end

    return nil
end

---单个 AI 单位的每秒决策
---@param rec table
local function updateRecord(rec)
    local unit = rec.unit
    if unit == nil or not Bridge.Unit.isAlive(unit) then
        return
    end

    local ux, uy = Bridge.Unit.getXY(unit)

    -- AI 英雄低血撤退到生命之泉
    if rec.isHero then
        -- 额外回蓝：让 AI 英雄能持续释放技能
        local maxMana = Bridge.Unit.getState(unit, Bridge.CONST.UNIT_STATE_MAX_MANA) or 0
        if maxMana > 0 then
            local mana = Bridge.Unit.getState(unit, Bridge.CONST.UNIT_STATE_MANA) or 0
            if mana < maxMana then
                Bridge.Unit.setState(unit, Bridge.CONST.UNIT_STATE_MANA,
                    math.min(maxMana, mana + HERO_MANA_REGEN))
            end
        end

        local hp = Bridge.Unit.getHp(unit)
        local maxHp = Bridge.Unit.getMaxHp(unit)
        local ratio = maxHp > 0 and (hp / maxHp) or 1
        if (Defense.state.currentWave or 0) >= 5 and not rec.retreat and maxHp > 0 and hp < maxHp then
            Bridge.Unit.heal(unit, maxHp * 0.015)
        end

        if rec.retreat then
            if ratio >= HERO_RESUME_RATIO or not isFountainAlive() then
                rec.retreat = false
            else
                Bridge.Unit.issueMove(unit, Config.fountain.x, Config.fountain.y)
                -- 靠近生命之泉时快速恢复生命，确保能重新投入战斗
                if Bridge.Util.distance(ux, uy, Config.fountain.x, Config.fountain.y) < 260 then
                    Bridge.Unit.heal(unit, maxHp * 0.06)
                end
                return
            end
        elseif ratio <= HERO_RETREAT_RATIO and isFountainAlive() then
            rec.retreat = true
            Bridge.Unit.issueMove(unit, Config.fountain.x, Config.fountain.y)
            return
        end

        -- 施法尝试（battleStarted 后才动手）；成功施法后短暂停手，避免攻击指令打断读条
        if _tickCount >= (rec.castHoldUntil or 0) then
            rec.castAccum = (rec.castAccum or 0) + 1
            if rec.castAccum >= HERO_CAST_INTERVAL and Defense.state.currentWave > 0 then
                rec.castAccum = 0
                local hold = tryHeroCast(rec)
                if hold ~= nil then
                    rec.castHoldUntil = _tickCount + hold
                    return
                end
            end
        end
    end

    -- 施法读条期间不再下发移动/攻击指令
    if _tickCount < (rec.castHoldUntil or 0) then
        return
    end

    local battleStarted = Defense.state.currentWave > 0

    -- 守卫与战前阶段：留在主基地附近防守/巡逻
    -- 战术模式覆盖：hold=全员回防；push_all=守卫也压上（英雄仍独立决策）
    local behaveAsGuard = rec.role == "guard" or not battleStarted
    if not rec.isHero then
        if _tacticMode == "hold" then
            behaveAsGuard = true
        elseif _tacticMode == "push_all" and rec.role == "guard" then
            behaveAsGuard = false
        end
    end
    if behaveAsGuard then
        local target = findNearestEnemy(rec.player, ux, uy, Config.base.x, Config.base.y, DEFEND_RANGE)
        if target ~= nil then
            Bridge.Unit.issueAttackTarget(unit, target)
        elseif _tickCount % PATROL_MOVE_INTERVAL == 0 then
            rec.patrolIdx = rec.patrolIdx % #PATROL_POINTS + 1
            local pt = PATROL_POINTS[rec.patrolIdx]
            Bridge.Unit.issueMove(unit, Config.base.x + pt.x + rec.offsetX, Config.base.y + pt.y + rec.offsetY)
        end
        return
    end

    -- 进攻单位：投石车专拆建筑（忽略小兵），其余优先攻击身边敌人，否则向敌方亡灵主城推进
    if rec.siege then
        local structure = findNearestEnemyStructure(rec.player, ux, uy, SIEGE_TARGET_RANGE)
        if structure ~= nil then
            Bridge.Unit.issueAttackTarget(unit, structure)
        elseif _tickCount % PUSH_INTERVAL == 0 then
            Bridge.Unit.issueAttackMove(
                unit,
                Config.enemyBase.x + rec.pushOffsetX,
                Config.enemyBase.y - 120 + rec.pushOffsetY
            )
        end
        return
    end

    local target = findNearestEnemy(rec.player, ux, uy, ux, uy, ENGAGE_RANGE)
    if target ~= nil then
        Bridge.Unit.issueAttackTarget(unit, target)
        return
    end

    -- 分路推进：若已指定集火分路（1..3）则优先全军压向该路，否则按自身分路行军
    local targetLaneIdx = (_focusLane >= 1 and _focusLane <= 3) and _focusLane or ((rec.lane or 0) + 1)
    local laneWp = Config.spawnPoints[targetLaneIdx]
    if laneWp ~= nil and Bridge.Util.distance(ux, uy, laneWp.x, laneWp.y) > 550 then
        if _tickCount % PUSH_INTERVAL == 0 then
            Bridge.Unit.issueAttackMove(unit, laneWp.x, laneWp.y)
        end
        return
    end

    if _tickCount % PUSH_INTERVAL == 0 then
        Bridge.Unit.issueAttackMove(
            unit,
            Config.enemyBase.x + rec.pushOffsetX,
            Config.enemyBase.y - 120 + rec.pushOffsetY
        )
    end
end

---AI 每秒决策
local function aiTick()
    if Defense.state.isGameOver then
        return
    end
    _tickCount = _tickCount + 1

    -- 战术模式到期还原
    if _tacticMode ~= "auto" and _tickCount >= _tacticExpireTick then
        _tacticMode = "auto"
    end

    -- 波次推进或敌方进化档位推进：AI 英雄升级、全体部队重算并整补
    local wave = Defense.state.currentWave or 0
    local eTier = getEnemyScalingTier()
    if wave ~= _lastWave then
        _lastWave = wave
        _lastEnemyTier = eTier
        local heroLevel = math.min(25, 3 + math.floor(math.max(0, wave) * 1.4))
        for i = 1, #_records do
            local rec = _records[i]
            if rec.isHero and rec.unit ~= nil and Bridge.Unit.isAlive(rec.unit) then
                pcall(Bridge.Hero.setLevel, rec.unit, heroLevel, true)
                AITeam.learnHeroSkills(rec.unit, Bridge.Util.id2s(rec.typeId))
            end
        end
        AITeam.refreshAllFighters(true)
    elseif eTier ~= _lastEnemyTier then
        _lastEnemyTier = eTier
        AITeam.refreshAllFighters(false)
    end

    for i = 1, #_records do
        updateRecord(_records[i])
    end
end

---AI 单位阵亡后定时补充/复活
---@param dyingUnit unit
local function onAIDeath(dyingUnit)
    for i = 1, #_records do
        local rec = _records[i]
        if rec.unit == dyingUnit then
            rec.unit = nil
            if rec.respawn then
                if not Defense.state.isGameOver then
                    if rec.isHero then
                        -- AI 英雄原地复活，保留等级并重新应用属性
                        Bridge.Timer.after(RESPAWN_DELAY, function()
                            if Defense.state.isGameOver then
                                return
                            end
                            Bridge.Unit.reviveHero(dyingUnit, rec.x, rec.y, true)
                            if Bridge.Unit.isAlive(dyingUnit) then
                                if rec.stats ~= nil then
                                    Bridge.Unit.setStats(dyingUnit, rec.stats)
                                end
                                rec.unit = dyingUnit
                                rec.retreat = false
                                AITeam.refreshFighterStats(rec, true)
                            end
                        end)
                    else
                        Bridge.Timer.after(RESPAWN_DELAY, function()
                            if not Defense.state.isGameOver then
                                spawnRecord(rec)
                            end
                        end)
                    end
                end
            else
                -- 后勤基地生产的单位阵亡后直接移除记录，避免长期累积
                table.remove(_records, i)
            end
            return
        end
    end
end

---初始化 AI 队友
function AITeam.init()
    if _inited then
        return
    end
    _inited = true

    -- AI 英雄升级时自动学习下一个原版技能（积累技能点会自动消耗）
    Bridge.Event.onHeroLevelUp(function(hero)
        if hero == nil then
            return
        end
        local owner = Bridge.Player.owner(hero)
        if owner == nil or not Bridge.Player.isComputer(owner) then
            return
        end
        for i = 1, #_records do
            local rec = _records[i]
            if rec.isHero and rec.unit == hero then
                AITeam.learnHeroSkills(hero, Bridge.Util.id2s(rec.typeId))
                break
            end
        end
    end)

    local aiList, humans = setupAIPlayers()
    if #aiList == 0 then
        Bridge.Log.info("[AITeam] 1~4 号玩家位均为在线人类，无需补充 AI 队友")
        return
    end

    _aiPlayers = aiList

    for i = 1, #aiList do
        local p = aiList[i]
        local pid = Bridge.Player.idOf(p)
        local slotOffsetX = (pid - 1.5) * 170

        for k = 1, #AI_UNIT_TYPES do
            local cfg = AI_UNIT_TYPES[k]
            local rec = {
                player = p,
                typeId = cfg.typeId,
                x = Config.base.x + slotOffsetX + (k - 2) * 60,
                y = Config.base.y - 170 - (k % 2) * 40,
                stats = cfg.stats,
                growth = cfg.growth,
                unit = nil,
                patrolIdx = k,
                offsetX = (k - 2) * 60,
                offsetY = (pid % 2) * 60 - 30,
                respawn = true,
                isHero = false,
                retreat = false,
                role = "guard",
                pushOffsetX = 0,
                pushOffsetY = 0,
            }
            _records[#_records + 1] = rec
            spawnRecord(rec)
        end
    end

    Bridge.Event.onUnitDeath(onAIDeath)
    Bridge.Timer.every(TICK_INTERVAL, aiTick)

    -- 战术指令同步通道（UI 点击经 UiSync 广播 → 同步回调校验金币后执行）
    UiSync.register("tacticHold", function(p) AITeam.ExecuteTactic("hold", p) end)
    UiSync.register("tacticPush", function(p) AITeam.ExecuteTactic("push_all", p) end)
    UiSync.register("tacticVolley", function(p) AITeam.ExecuteTactic("volley", p) end)
    UiSync.register("tacticLane", function(p, payload) AITeam.setFocusLane(tonumber(payload) or 0, p) end)

    EventBus.on("ON_ALLY_BUFF_CHANGED", function()
        AITeam.refreshAllFighters()
    end)
    EventBus.on("ON_HAWKE_RALLY_SYNC", function(ctx)
        if type(ctx) ~= "table" then
            return
        end
        AITeam.forEachFighter(function(rec)
            local u = rec.unit
            if u ~= nil and u ~= 0 and Bridge.Unit.isAlive(u) then
                if ctx.action == "apply" then
                    if BuffManager.get(u, "hawke_rally") == nil then
                        BuffManager.apply(u, { key = "hawke_rally", duration = ctx.remain or 10 })
                    end
                elseif ctx.action == "remove" then
                    BuffManager.remove(u, "hawke_rally")
                end
            end
        end)
    end)

    Bridge.Log.info("[AITeam] 已为", #aiList, "个空玩家位补充 AI 队友，共", #_records, "个守卫（在线人类", #humans, "人）")
end

return AITeam
