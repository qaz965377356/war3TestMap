---玩家自定义英雄创建、属性强化与自动复活模块

local Bridge = require "bridge.engine_bridge"
local Config = require "config.init"
local Defense = require "modules.defense"
local Equipment = require "modules.equip_system"
local AttrManager = require "core.attr_manager"
local Entity = require "core.entity"
local EventBus = require "core.event_bus"
local Match = require "core.match_state"

---@class GameHero
local Hero = {}

---@type table<integer, unit>
local _heroesByPlayerId = {}

---确保英雄携带其对应的 4 个自定义技能及 1 个可见被动技能（不同英雄技能组不同）
---@param hero unit
---@param option table|nil 选人配置（含 skills / passive）
local function ensureCustomSkills(hero, option)
    local orderKeys = { "q", "w", "e", "r" }
    local skills = (option ~= nil and option.skills ~= nil) and option.skills or Config.skills
    for i = 1, #orderKeys do
        local abilId = skills[orderKeys[i]] or (type(skills) == "table" and skills[i]) or nil
        if abilId ~= nil then
            local numId = Bridge.Util.s2id(abilId)
            if Bridge.Unit.getAbilityLevel(hero, numId) <= 0 then
                Bridge.Unit.addAbility(hero, abilId, 1)
            end
        end
    end
    local passiveId = option ~= nil and option.passive or nil
    if passiveId ~= nil and passiveId ~= "" then
        local numPassive = Bridge.Util.s2id(passiveId)
        if Bridge.Unit.getAbilityLevel(hero, numPassive) <= 0 then
            Bridge.Unit.addAbility(hero, passiveId, 1)
        end
        if type(Bridge.Unit.makeAbilityPermanent) == "function" then
            Bridge.Unit.makeAbilityPermanent(hero, numPassive)
        end
    end
    local traitId = option ~= nil and option.trait or nil
    if traitId ~= nil and traitId ~= "" then
        local numTrait = Bridge.Util.s2id(traitId)
        if Bridge.Unit.getAbilityLevel(hero, numTrait) <= 0 then
            Bridge.Unit.addAbility(hero, traitId, 1)
        end
        if type(Bridge.Unit.makeAbilityPermanent) == "function" then
            Bridge.Unit.makeAbilityPermanent(hero, numTrait)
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
    return _heroesByPlayerId[Bridge.Player.idOf(p)]
end

---获取指定玩家当前的属性强化层数
---@param p player|nil
---@return integer
function Hero.getUpgradeCount(p)
    if p == nil then
        return 0
    end
    local pid = Bridge.Player.idOf(p)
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
    if not Bridge.Unit.isAlive(hero) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "英雄正在复活中，无法回城！"), 4)
        return
    end
    local x, y = Config.hero.spawnX, Config.hero.spawnY
    Bridge.Unit.setXY(hero, x, y)
    Bridge.Effect.burst(Config.hero.reviveModel, x, y)
    Bridge.Player.panCamera(p, x, y, 0.2)
    Bridge.Player.selectUnit(p, hero)
    Bridge.Player.msg(p, Bridge.Util.colorText("66ccff", "已传送回基地前方。"), 4)
end

---批量强化英雄全属性（最多 maxTimes 次，直到金币不足或达上限；默认 1 次）
---@param p player|nil
---@param maxTimes integer|string|nil 数字或 "max"（单次最多 20 层防误点刷屏）
---@return integer 实际强化层数
function Hero.upgradeStatsBatch(p, maxTimes)
    if p == nil or Defense.state.isGameOver then
        return 0
    end
    local hero = Hero.get(p)
    if not Bridge.Unit.isAlive(hero) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "英雄阵亡时无法强化属性！"), 4)
        return 0
    end
    local limit = 1
    if maxTimes == "max" then
        limit = 20
    else
        limit = math.max(1, math.min(20, math.floor(tonumber(maxTimes) or 1)))
    end

    local pid = Bridge.Player.idOf(p)
    local done = 0
    local totalCost = 0
    local delta = Config.costs.upgradeAmount
    Defense.state.heroUpgrades = Defense.state.heroUpgrades or {}
    local src = Defense.state.heroUpgrades[pid]
    if src == nil then
        src = { str = 0, agi = 0, int = 0 }
        Defense.state.heroUpgrades[pid] = src
    end

    for _ = 1, limit do
        local cost = Hero.getUpgradeCost(p)
        if not Bridge.Player.spendGold(p, cost) then
            if done == 0 then
                Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", string.format("金币不足（需要 %d 金币）。", cost)), 4)
            end
            break
        end
        totalCost = totalCost + cost
        done = done + 1
        Defense.state.playerUpgradeCount[pid] = (Defense.state.playerUpgradeCount[pid] or 0) + 1
        src.str = src.str + delta
        src.agi = src.agi + delta
        src.int = src.int + delta
    end

    if done <= 0 then
        return 0
    end

    AttrManager.setSource(pid, "upgrade", src)
    Equipment.applyHeroStats(pid)

    local healHp = Config.costs.upgradeHealHp * done
    local healMp = Config.costs.upgradeHealMp * done
    Bridge.Unit.heal(hero, healHp)
    local curMana = Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MANA) or 0
    local maxMana = Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MAX_MANA) or 0
    Bridge.Unit.setState(hero, Bridge.CONST.UNIT_STATE_MANA, math.min(maxMana, curMana + healMp))

    local hx, hy = Bridge.Unit.getXY(hero)
    Bridge.Effect.burst(Config.hero.levelupModel, hx, hy)
    Bridge.Effect.floatText(string.format("+%d 全属性!", delta * done), hx, hy, { r = 120, g = 255, b = 120 })
    Bridge.Player.msg(
        p,
        Bridge.Util.colorText("66ff66", string.format("消耗 %d 金币强化 %d 次（当前第 %d 层）：全属性 +%d，回血 +%d，回蓝 +%d！",
            totalCost, done, Defense.state.playerUpgradeCount[pid] or 0, delta * done, healHp, healMp)),
        5
    )
    return done
end

---消耗递增值金币强化英雄全属性并恢复生命与魔法（单次入口，兼容既有调用）
---@param p player|nil
---@return boolean 是否强化成功
function Hero.upgradeStats(p)
    return Hero.upgradeStatsBatch(p, 1) > 0
end

---为指定玩家创建其选中的英雄
---@param p player|nil 玩家
---@param option table|nil 英雄配置（Config.heroSelect.options 中的一项）
---@return unit|nil 创建成功的英雄
function Hero.createForPlayer(p, option)
    if p == nil or option == nil then
        return nil
    end

    local pid = Bridge.Player.idOf(p)
    local x = Config.hero.spawnX + pid * 90
    local y = Config.hero.spawnY
    local hero = Bridge.Unit.create(p, option.id, x, y, 90)
    if hero == nil then
        Bridge.Log.warn("[Hero] 创建英雄失败:", option.id)
        return nil
    end

    local attrs = option.attrs
    if attrs ~= nil then
        if attrs.str ~= nil then
            Bridge.Hero.setStr(hero, attrs.str, true)
        end
        if attrs.agi ~= nil then
            Bridge.Hero.setAgi(hero, attrs.agi, true)
        end
        if attrs.int ~= nil then
            Bridge.Hero.setInt(hero, attrs.int, true)
        end
    end
    if option.stats ~= nil then
        Bridge.Unit.setStats(hero, option.stats)
    end

    ensureCustomSkills(hero, option)
    local maxMana = Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MAX_MANA)
    Bridge.Unit.setState(hero, Bridge.CONST.UNIT_STATE_MANA, maxMana)

    -- 注册到装备系统与通用实体表（记录属性基线并应用初始装备）
    Entity.bindHero(pid, hero, option)
    Equipment.registerHero(p, hero)

    -- 英雄专属状态记录（Entity 与 Defense.state 兼容投影同步更新）
    Entity.setHeroSpecWidget(pid, option.specWidget)
    Entity.setHeroPassiveKey(pid, option.passiveKey or option.specWidget)
    Defense.state.heroSpecWidget = Defense.state.heroSpecWidget or {}
    Defense.state.heroSpecWidget[pid] = option.specWidget
    Defense.state.heroPassiveKey = Defense.state.heroPassiveKey or {}
    Defense.state.heroPassiveKey[pid] = option.passiveKey or option.specWidget
    Defense.state.heroOptionByPid = Defense.state.heroOptionByPid or {}
    Defense.state.heroOptionByPid[pid] = option
    if option.specWidget == "vela" then
        local Vela = require("modules.skills.hero_vela")
        Vela.getState(pid)
        Vela.syncOrb(hero)
    elseif option.specWidget == "hawke" then
        Entity.setGlobal("hawkePresence", true)
        Defense.state.hawkePresence = true
        require("modules.skills.hero_hawke").getState(pid)
        require("modules.ally_ai").refreshAllFighters()
    elseif option.specWidget == "warlord" then
        require("modules.skills.hero_warlord").setupForPlayer(pid, hero)
    elseif option.specWidget == "dragonknight" then
        require("modules.skills.hero_dragonknight").setupForPlayer(pid, hero)
    elseif option.specWidget == "ranger" then
        require("modules.skills.hero_ranger").setupForPlayer(pid, hero)
    else
        require("modules.skills.hero_passives").setupForPlayer(pid, option)
    end

    _heroesByPlayerId[pid] = hero
    EventBus.emit("ON_HERO_CREATED", { pid = pid, player = p, hero = hero, option = option })
    Bridge.Player.selectUnit(p, hero)
    Bridge.Player.panCamera(p, x, y, 0.2)
    Bridge.Effect.burst(Config.hero.levelupModel, x, y)
    Bridge.Log.info("[Hero] 玩家", pid, "创建英雄:", option.name or option.id)
    return hero
end

---初始化英雄阵亡自动复活事件（英雄由选人流程创建）
function Hero.init()
    -- 英雄阵亡自动复活
    Bridge.Event.onUnitDeath(function(dyingUnit)
        if not Bridge.Unit.isHero(dyingUnit) then
            return
        end
        local owner = Bridge.Player.owner(dyingUnit)
        if owner == nil then
            return
        end
        local pid = Bridge.Player.idOf(owner)
        if _heroesByPlayerId[pid] ~= dyingUnit then
            return
        end

        Bridge.Player.msg(
            owner,
            Bridge.Util.colorText("ff9933", string.format("你的英雄已阵亡，将在 %d 秒后自动复活。", Config.heroReviveDelay)),
            6
        )

        Bridge.Timer.after(Config.heroReviveDelay, function()
            if Match.isOver() or Defense.state.isGameOver then
                return
            end
            local rx, ry = Config.hero.spawnX + pid * 90, Config.hero.spawnY
            Bridge.Unit.reviveHero(dyingUnit, rx, ry, true)
            local maxMana = Bridge.Unit.getState(dyingUnit, Bridge.CONST.UNIT_STATE_MAX_MANA)
            Bridge.Unit.setState(dyingUnit, Bridge.CONST.UNIT_STATE_MANA, maxMana)
            Equipment.onHeroRevived(owner)
            EventBus.emit("ON_HERO_REVIVED", { pid = pid, player = owner, hero = dyingUnit })
            local widget = Entity.getHeroSpecWidget(pid) or (Defense.state.heroSpecWidget ~= nil and Defense.state.heroSpecWidget[pid])
            if widget == "vela" then
                require("modules.skills.hero_vela").syncOrb(dyingUnit)
            elseif widget == "warlord" then
                require("modules.skills.hero_warlord").setupForPlayer(pid, dyingUnit)
            elseif widget == "dragonknight" then
                require("modules.skills.hero_dragonknight").setupForPlayer(pid, dyingUnit)
            elseif widget == "ranger" then
                require("modules.skills.hero_ranger").setupForPlayer(pid, dyingUnit)
            end
            Bridge.Player.panCamera(owner, rx, ry, 0.3)
            Bridge.Player.selectUnit(owner, dyingUnit)
            Bridge.Player.msg(owner, Bridge.Util.colorText("66ff66", "英雄已复活！"), 5)
        end)
    end)

    Bridge.Log.info("[Hero] 英雄阵亡自动复活事件初始化完成")
end

return Hero
