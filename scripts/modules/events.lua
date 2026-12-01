---波次间隙随机事件模块
---监听 waves 在准备倒计时开始时派发的 wave.countdown 事件，有概率触发随机事件：
---  黄金雨（全员金币）/ 敌方突袭（额外进攻怪）/ 英雄祝福（回满状态）
---突袭怪独立于波次计数，不影响清波判定；击杀仍可获得赏金

local Bridge = require "bridge.engine_bridge"
local Config = require "config.init"
local Defense = require "modules.defense"
local Hero = require "modules.hero_system"
local Equipment = require "modules.equip_system"
local EnemyScaling = require "modules.enemy_scaling"

---@class GameEvents
local Events = {}

local VFX_BLESS = [[Abilities\Spells\Human\HolyBolt\HolyBoltSpecialArt.mdx]]
local VFX_SPAWN = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]]
local VFX_GOLD = [[Abilities\Spells\Human\Resurrect\ResurrectCaster.mdx]]

-- 突袭事件触发概率
local EVENT_CHANCE = 0.35

---@type table<unit, integer> 突袭单位 -> 赏金
local _raidUnits = {}
local _inited = false

---按波数生成一波突袭怪（从随机一路杀向基地）
---@param wave integer
local function spawnRaid(wave)
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local lane = Config.spawnPoints[math.random(#Config.spawnPoints)]
    local count = 4 + math.floor(wave / 2)

    local typeId = "ugho"
    local sm = EnemyScaling.getSpawnMult()
    local hp, dmg, armor = (550 + wave * 80) * sm.hp, (20 + wave * 5) * sm.dmg, 2 + math.floor(wave / 2) + sm.armor
    if wave >= 6 then
        typeId = "uabo"
        hp = (1150 + wave * 100) * sm.hp
    elseif wave >= 3 then
        typeId = "ucry"
        hp = (850 + wave * 90) * sm.hp
    end

    for i = 1, count do
        local px, py = Bridge.Util.polarOffset(lane.x, lane.y, 140, (i - 1) * (360 / count))
        local u = Bridge.Unit.create(enemy, typeId, px, py, 270)
        if u ~= nil then
            Bridge.Unit.setStats(u, { maxHp = hp, damage = dmg, armor = armor })
            _raidUnits[u] = 15 + wave * 3
            Equipment.watchUnit(u)
            Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
        end
    end

    Bridge.Effect.timed(VFX_SPAWN, lane.x, lane.y, 1.2, 1.4)
end

---黄金雨：全员获得金币
---@param wave integer
local function triggerGoldenRain(wave)
    local gold = 60 + wave * 12
    Bridge.Player.forEachUser(function(p)
        Bridge.Player.addGold(p, gold)
    end)
    Bridge.Effect.burst(VFX_GOLD, Config.base.x, Config.base.y)
    Bridge.Player.broadcast(Bridge.Util.colorText("ffdd44",
        string.format("【随机事件 · 黄金雨】天降财宝！全员获得 %d 金币！", gold)), 6)
    Bridge.Log.info("[Events] 黄金雨触发, wave=", wave, "gold=", gold)
end

---英雄祝福：所有玩家英雄回满生命与魔法
local function triggerHeroesBlessing()
    local healed = 0
    Bridge.Player.forEachUser(function(p)
        local hero = Hero.get(p)
        if hero ~= nil and Bridge.Unit.isAlive(hero) then
            local hx, hy = Bridge.Unit.getXY(hero)
            Bridge.Unit.setHp(hero, Bridge.Unit.getMaxHp(hero))
            local maxMana = Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MAX_MANA) or 0
            Bridge.Unit.setState(hero, Bridge.CONST.UNIT_STATE_MANA, maxMana)
            Bridge.Effect.onUnit(VFX_BLESS, hero, "origin", 1.4)
            Bridge.Effect.floatText("英雄祝福!", hx, hy, { r = 130, g = 230, b = 255, size = 0.024 })
            healed = healed + 1
        end
    end)
    if healed > 0 then
        Bridge.Player.broadcast(Bridge.Util.colorText("66ddff",
            "【随机事件 · 英雄祝福】星辰之力灌注，所有英雄生命与魔法全部恢复！"), 6)
    end
    Bridge.Log.info("[Events] 英雄祝福触发, healed=", healed)
end

---敌方突袭：额外一波怪从随机一路杀出（不影响清波判定）
---@param wave integer
local function triggerEnemyRaid(wave)
    spawnRaid(wave)
    Bridge.Player.broadcast(Bridge.Util.colorText("ff6644",
        "【随机事件 · 敌方突袭】亡灵偏师从侧翼杀出！击杀可获额外赏金！"), 6)
    for i = 1, #Config.spawnPoints do
        local pt = Config.spawnPoints[i]
        Bridge.Player.pingMinimap(pt.x, pt.y, 4, 255, 60, 60)
    end
    Bridge.Log.info("[Events] 敌方突袭触发, wave=", wave)
end

---倒计时开始时的随机事件判定
---@param wave integer 即将到来的波次
local function onWaveCountdown(wave)
    if Defense.state.isGameOver or wave <= 1 then
        return
    end
    if math.random(1, 100) > EVENT_CHANCE * 100 then
        return
    end

    local roll = math.random(3)
    if roll == 1 then
        triggerGoldenRain(wave)
    elseif roll == 2 then
        triggerHeroesBlessing()
    else
        triggerEnemyRaid(wave)
    end
end

---突袭单位死亡结算赏金
---@param dyingUnit unit
---@param killingUnit unit
local function onUnitDeath(dyingUnit, killingUnit)
    local bounty = _raidUnits[dyingUnit]
    if bounty == nil then
        return
    end
    _raidUnits[dyingUnit] = nil

    if killingUnit ~= nil and not Defense.state.isGameOver then
        local owner = Bridge.Player.owner(killingUnit)
        if owner ~= nil and Bridge.Player.isUser(owner) then
            Bridge.Player.addGold(owner, bounty)
            local dx, dy = Bridge.Unit.getXY(dyingUnit)
            Bridge.Effect.floatText("+" .. bounty .. "G", dx, dy, { r = 255, g = 215, b = 40 })
        end
    end
    Bridge.Event.emit("enemy.killed", "normal")
end

---初始化随机事件模块
function Events.init()
    if _inited then
        return
    end
    _inited = true

    Bridge.Event.on("wave.countdown", onWaveCountdown)
    Bridge.Event.onUnitDeath(onUnitDeath)

    Bridge.Log.info("[Events] 波次间隙随机事件已启用（触发概率 35%）")
end

return Events
