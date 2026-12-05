---盟友后勤基地模块
---在玩家主基地后方为空位 AI 队友建立金矿、城镇大厅、兵营与采矿农民
---AI 会持续获得金币并在兵营中快速训练单位，训练出的单位交给 AITeam 统一指挥

local Bridge = require "bridge.engine_bridge"
local Config = require "config.init"
local Defense = require "modules.defense"
local AITeam = require "modules.ally_ai"

---@class GameAllyBase
local AllyBase = {}

local BASE_Y = -2350
local BASE_SPACING = 1050
local INCOME_INTERVAL = 2.0
local INCOME_GOLD = 40
local UNIT_CAP = 12
local NEUTRAL_PASSIVE = 15

-- 每个 AI 队友搭配一名人类英雄
local ALLY_HERO_TYPES = { "Hmkg", "Hpal", "Hamg", "Hblm" }

---@type table[] 每座后勤基地的运行时数据
local _bases = {}
local _inited = false

---创建一座后勤基地建筑
---@param p player 归属 AI
---@param typeId string 建筑ID
---@param x number
---@param y number
---@param maxHp number
---@param armor number
---@return unit|nil
local function createBuilding(p, typeId, x, y, maxHp, armor)
    local u = Bridge.Unit.create(p, typeId, x, y, 270)
    if u == nil then
        Bridge.Log.warn("[AllyBase] 建筑创建失败:", typeId, x, y)
        return nil
    end
    Bridge.Unit.setStats(u, { maxHp = maxHp, armor = armor })
    return u
end

---建立单个 AI 队友的后勤基地
---@param p player
---@param x number
---@param index integer
---@return table
local function buildBase(p, x, index)
    local townHall = createBuilding(p, "htow", x, BASE_Y, 3200, 5)
    local barracks = createBuilding(p, "hbar", x + 260, BASE_Y + 140, 2400, 4)

    -- 金矿归属中立被动，农民可正常采矿
    local mine = Bridge.Unit.create(Bridge.Player.get(NEUTRAL_PASSIVE), "ngol", x - 280, BASE_Y + 120, 270)
    if mine ~= nil then
        Bridge.Unit.setInvulnerable(mine, true)
        pcall(Bridge.Building.setResourceAmount, mine, 99999)
    end

    -- 采矿农民
    for k = 1, 2 do
        local peasant = Bridge.Unit.create(p, "hpea", x - 280 + (k - 2) * 70, BASE_Y + 20, 270)
        if peasant ~= nil and mine ~= nil then
            Bridge.Unit.orderTarget(peasant, "harvest", mine)
        end
    end

    -- 每名 AI 开局拥有一名英雄
    local heroId = ALLY_HERO_TYPES[(index - 1) % #ALLY_HERO_TYPES + 1]
    local hero = Bridge.Unit.create(p, heroId, x, BASE_Y + 260, 270)
    if hero ~= nil then
        pcall(Bridge.Hero.setLevel, hero, 3, true)
        AITeam.learnHeroSkills(hero, heroId)
        local heroStats = {
            maxHp = 1500 + index * 120,
            maxMana = 480 + index * 40,
            damage = 34 + index * 5,
            armor = 4,
            moveSpeed = 290,
        }
        Bridge.Unit.setStats(hero, heroStats)
        AITeam.registerFighter(p, hero, true, heroStats)
        Bridge.Effect.burst([[Abilities\Spells\Human\Resurrect\ResurrectCaster.mdx]], x, BASE_Y + 260)
        Bridge.Log.info("[AllyBase] AI 英雄", heroId, "已加入后勤基地", index)
    end

    Bridge.Player.addGold(p, 1200)

    Bridge.Log.info("[AllyBase] AI 后勤基地", index, "已建立于", x, BASE_Y)

    return {
        player = p,
        townHall = townHall,
        barracks = barracks,
        mine = mine,
        x = x,
        y = BASE_Y,
        trainAccum = 0,
    }
end

---按当前波数选择训练兵种与费用（属性随波数成长，中后期仍能形成有效战力）
---@param wave integer
---@param trainCount integer|nil
---@return string typeId, integer cost, table stats
local function getTrainConfig(wave, trainCount)
    local maxHp = 560 + wave * 150
    local damage = 17 + wave * 7
    local armor = 3 + math.floor((wave + 1) / 2)

    if wave <= 2 then
        return "hfoo", 120, { maxHp = maxHp, damage = damage, armor = armor, moveSpeed = 270 }
    elseif wave <= 4 then
        return "hrif", 180, { maxHp = maxHp - 50, damage = damage + 6, armor = armor, moveSpeed = 270 }
    elseif wave >= 7 and trainCount ~= nil and trainCount % 3 == 1 then
        return "hgry", 260, { maxHp = maxHp + 180, damage = damage + 22, armor = armor + 1, moveSpeed = 300 }
    else
        return "hkni", 240, { maxHp = maxHp + 250, damage = damage + 10, armor = armor + 2, moveSpeed = 285 }
    end
end

---获取投石车（攻城单位，优先攻击敌方建筑）的训练配置
---@param wave integer
---@return integer cost, table stats
local function getMortarConfig(wave)
    return 240, {
        maxHp = 520 + wave * 140,
        damage = 30 + wave * 10,
        armor = 2 + math.floor(wave / 4),
        moveSpeed = 270,
    }
end

---尝试为单个后勤基地训练一名单位
---@param base table
local function tryTrain(base)
    if Defense.state.isGameOver then
        return
    end
    if base.barracks == nil or not Bridge.Unit.isAlive(base.barracks) then
        return
    end
    local wave = math.max(1, Defense.state.currentWave)
    local unitCap = wave >= 9 and 18 or (wave >= 6 and 15 or UNIT_CAP)
    if AITeam.getAliveFighterCount(base.player) >= unitCap then
        return
    end

    base.trainCount = (base.trainCount or 0) + 1

    -- 每 4 名部队中固定出 1 名投石车（第 2 波起），专攻敌方建筑
    local isSiege = wave >= 2 and base.trainCount % 4 == 0
    local typeId, cost, stats
    if isSiege then
        typeId = "hmtm"
        cost, stats = getMortarConfig(wave)
    else
        typeId, cost, stats = getTrainConfig(wave, base.trainCount)
    end

    if not Bridge.Player.spendGold(base.player, cost) then
        base.trainCount = base.trainCount - 1
        return
    end

    local bx, by = Bridge.Unit.getXY(base.barracks)
    local unit = Bridge.Unit.create(base.player, typeId, bx + 90, by + 60, 270)
    if unit == nil then
        Bridge.Player.addGold(base.player, cost)
        return
    end
    Bridge.Unit.setStats(unit, stats)
    AITeam.registerFighter(base.player, unit, false, stats, isSiege)

    Bridge.Effect.burst([[Abilities\Spells\Human\Resurrect\ResurrectCaster.mdx]], bx, by)
    if isSiege then
        Bridge.Effect.floatText("投石车 +1", bx, by, { r = 255, g = 200, b = 90 })
    else
        Bridge.Effect.floatText("援军 +1", bx, by, { r = 120, g = 255, b = 140 })
    end
end

---每秒推进各基地的训练进度（波数越高训练越快）
local function trainTick()
    if Defense.state.isGameOver then
        return false
    end
    if Defense.state.currentWave <= 0 then
        return
    end

    local interval = math.max(4.0, 9.0 - Defense.state.currentWave * 0.8)
    for i = 1, #_bases do
        local base = _bases[i]
        base.trainAccum = base.trainAccum + 1
        if base.trainAccum >= interval then
            base.trainAccum = 0
            tryTrain(base)
        end
    end
end

---金矿收益结算：城镇大厅存活时持续给 AI 补金币（第 4 波起随波次增长）
local function incomeTick()
    if Defense.state.isGameOver then
        return false
    end
    local wave = math.max(0, Defense.state.currentWave or 0)
    local gold = INCOME_GOLD + math.max(0, wave - 3) * 14
    for i = 1, #_bases do
        local base = _bases[i]
        if base.townHall ~= nil and Bridge.Unit.isAlive(base.townHall) then
            Bridge.Player.addGold(base.player, gold)
        end
    end
end

---初始化全部盟友后勤基地
function AllyBase.init()
    if _inited then
        return
    end
    _inited = true

    local aiList = AITeam.getAIPlayers()
    if #aiList == 0 then
        Bridge.Log.info("[AllyBase] 无 AI 队友，跳过后勤基地建设")
        return
    end

    local count = #aiList
    for i = 1, count do
        local x = (i - (count + 1) / 2) * BASE_SPACING
        _bases[#_bases + 1] = buildBase(aiList[i], x, i)
    end

    Bridge.Timer.every(INCOME_INTERVAL, incomeTick)
    Bridge.Timer.every(1.0, trainTick)

    Bridge.Log.info("[AllyBase] 已建立", count, "座 AI 后勤基地，开始采矿与造兵")
end

return AllyBase
