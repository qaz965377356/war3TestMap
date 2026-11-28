---玩家自定义英雄创建、属性强化与自动复活模块

local Core = require "core.init"
local Config = require "game.config"
local Defense = require "game.defense"

---@class GameHero
local Hero = {}

---@type table<integer, unit>
local _heroesByPlayerId = {}

---确保英雄携带全部 4 个自定义技能
---@param hero unit
local function ensureCustomSkills(hero)
    local orderKeys = { "q", "w", "e", "r" }
    for i = 1, #orderKeys do
        local abilId = Config.skills[orderKeys[i]]
        local numId = Core.Util.s2id(abilId)
        if Core.jass.GetUnitAbilityLevel(hero, numId) <= 0 then
            Core.Unit.addAbility(hero, abilId, 1)
        end
    end
end

---获取指定玩家的主英雄
---@param p player|nil
---@return unit|nil
function Hero.get(p)
    if p == nil then
        return nil
    end
    return _heroesByPlayerId[Core.jass.GetPlayerId(p)]
end

---获取指定玩家当前的属性强化层数
---@param p player|nil
---@return integer
function Hero.getUpgradeCount(p)
    if p == nil then
        return 0
    end
    local pid = Core.jass.GetPlayerId(p)
    return Defense.state.playerUpgradeCount[pid] or 0
end

---获取指定玩家下一次强化全属性所需金币
---@param p player|nil
---@return integer
function Hero.getUpgradeCost(p)
    local count = Hero.getUpgradeCount(p)
    return Config.costs.upgradeBase + count * Config.costs.upgradeStep
end

---将玩家英雄传送回基地前方
---@param p player|nil
function Hero.recall(p)
    if p == nil then
        return
    end
    local hero = Hero.get(p)
    if not Core.Unit.isAlive(hero) then
        Core.Player.msg(p, Core.Util.colorText("ff6666", "英雄正在复活中，无法回城！"), 4)
        return
    end
    local x, y = Config.hero.spawnX, Config.hero.spawnY
    Core.Unit.setXY(hero, x, y)
    Core.Effect.burst(Config.hero.reviveModel, x, y)
    Core.Player.panCamera(p, x, y, 0.2)
    Core.Player.selectUnit(p, hero)
    Core.Player.msg(p, Core.Util.colorText("66ccff", "已传送回基地前方。"), 4)
end

---消耗递增值金币强化英雄全属性并恢复生命与魔法
---@param p player|nil
---@return boolean 是否强化成功
function Hero.upgradeStats(p)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local hero = Hero.get(p)
    if not Core.Unit.isAlive(hero) then
        Core.Player.msg(p, Core.Util.colorText("ff6666", "英雄阵亡时无法强化属性！"), 4)
        return false
    end

    local cost = Hero.getUpgradeCost(p)
    if not Core.Player.spendGold(p, cost) then
        Core.Player.msg(p, Core.Util.colorText("ff6666", string.format("金币不足（需要 %d 金币）。", cost)), 4)
        return false
    end

    local pid = Core.jass.GetPlayerId(p)
    local nextCount = (Defense.state.playerUpgradeCount[pid] or 0) + 1
    Defense.state.playerUpgradeCount[pid] = nextCount

    local delta = Config.costs.upgradeAmount
    Core.jass.SetHeroStr(hero, (Core.jass.GetHeroStr(hero, false) or 0) + delta, true)
    Core.jass.SetHeroAgi(hero, (Core.jass.GetHeroAgi(hero, false) or 0) + delta, true)
    Core.jass.SetHeroInt(hero, (Core.jass.GetHeroInt(hero, false) or 0) + delta, true)

    Core.Unit.heal(hero, Config.costs.upgradeHealHp)
    local curMana = Core.jass.GetUnitState(hero, Core.jass.UNIT_STATE_MANA) or 0
    local maxMana = Core.jass.GetUnitState(hero, Core.jass.UNIT_STATE_MAX_MANA) or 0
    Core.jass.SetUnitState(hero, Core.jass.UNIT_STATE_MANA, math.min(maxMana, curMana + Config.costs.upgradeHealMp))

    local hx, hy = Core.Unit.getXY(hero)
    Core.Effect.burst(Config.hero.levelupModel, hx, hy)
    Core.Effect.floatText(string.format("+%d 全属性!", delta), hx, hy, { r = 120, g = 255, b = 120 })
    Core.Player.msg(
        p,
        Core.Util.colorText("66ff66", string.format("消耗 %d 金币强化第 %d 层：全属性 +%d，回血 +%d，回蓝 +%d！",
            cost, nextCount, delta, Config.costs.upgradeHealHp, Config.costs.upgradeHealMp)),
        5
    )
    return true
end

---初始化所有在线玩家英雄及自动复活事件
function Hero.init()
    Core.Player.forEachUser(function(p, pid)
        local x = Config.hero.spawnX + pid * 90
        local y = Config.hero.spawnY
        local hero = Core.Unit.create(p, Config.hero.typeId, x, y, 90)
        if hero ~= nil then
            ensureCustomSkills(hero)
            local maxMana = Core.jass.GetUnitState(hero, Core.jass.UNIT_STATE_MAX_MANA)
            Core.jass.SetUnitState(hero, Core.jass.UNIT_STATE_MANA, maxMana)
            _heroesByPlayerId[pid] = hero
            Core.Player.selectUnit(p, hero)
            Core.Player.panCamera(p, x, y, 0.2)
        end
    end)

    -- 英雄阵亡自动复活
    Core.Event.onUnitDeath(function(dyingUnit)
        if not Core.Unit.isHero(dyingUnit) then
            return
        end
        local owner = Core.jass.GetOwningPlayer(dyingUnit)
        if owner == nil then
            return
        end
        local pid = Core.jass.GetPlayerId(owner)
        if _heroesByPlayerId[pid] ~= dyingUnit then
            return
        end

        Core.Player.msg(
            owner,
            Core.Util.colorText("ff9933", string.format("你的英雄已阵亡，将在 %d 秒后自动复活。", Config.heroReviveDelay)),
            6
        )

        Core.Timer.after(Config.heroReviveDelay, function()
            if Defense.state.isGameOver then
                return
            end
            local rx, ry = Config.hero.spawnX + pid * 90, Config.hero.spawnY
            Core.Unit.reviveHero(dyingUnit, rx, ry, true)
            local maxMana = Core.jass.GetUnitState(dyingUnit, Core.jass.UNIT_STATE_MAX_MANA)
            Core.jass.SetUnitState(dyingUnit, Core.jass.UNIT_STATE_MANA, maxMana)
            Core.Player.panCamera(owner, rx, ry, 0.3)
            Core.Player.selectUnit(owner, dyingUnit)
            Core.Player.msg(owner, Core.Util.colorText("66ff66", "英雄已复活！"), 5)
        end)
    end)

    Core.Log.info("[Hero] 自定义玩家英雄初始化完成:", Config.hero.typeId)
end

return Hero
