---敌方进化模块
---敌方部队每隔一段时间自动强化一档（时间压力机制，迫使玩家进攻推进）：
---  1. 已在场的全部敌方单位（含敌方英雄/BOSS）：生命/攻击/护甲直接提升并播报
---  2. 新生成的敌方单位按当前档位应用乘区（waves/enemy_base/events 出怪时取 getSpawnMult）
---护甲加成通过原生物品护甲技能（AId 系列）实现并按档位重放，不依赖 japi 护甲写入

local Bridge = require "bridge.engine_bridge"
local Config = require "config.init"
local Defense = require "modules.defense"

---@class GameEnemyScaling
local EnemyScaling = {}

local VFX_EVOLVE = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]]

-- 护甲技能组合表（{数值, 技能ID}，降序贪心可表示 0..30 全部整数）
local ARMOR_ABILITY_SET = {
    { 8, "AId8" },
    { 7, "AId7" },
    { 5, "AId5" },
    { 4, "AId4" },
    { 3, "AId3" },
    { 2, "AId2" },
    { 1, "AId1" },
}

---@type integer 当前进化档位
local _tier = 0
local _accum = 0
---@type table<unit, integer> 单位 -> 已应用的护甲档位
local _armorTiers = {}
local _inited = false

---获取当前进化档位
---@return integer
function EnemyScaling.getTier()
    return _tier
end

---获取新生成敌方单位的属性乘区（含玩家天赋的敌方减益）
---@return table { hp, dmg, armor }
function EnemyScaling.getSpawnMult()
    local cfg = Config.enemyScaling
    local debuff = Defense.state.enemyDebuff or { hpMult = 1, dmgMult = 1 }
    local baseHp = cfg.baseHpMult or 1
    local baseDmg = cfg.baseDmgMult or 1
    return {
        hp = (baseHp + (cfg.spawnHpPerTier or 0.12) * _tier) * (debuff.hpMult or 1),
        dmg = (baseDmg + (cfg.spawnDmgPerTier or 0.10) * _tier) * (debuff.dmgMult or 1),
        armor = math.floor(_tier / 2) * (cfg.spawnArmorPer2Tier or 1),
    }
end

---按档位重写单位护甲技能（先全部移除再贪心组装，幂等）
---@param u unit
---@param armorValue integer 护甲加值
local function setArmorBonusAbs(u, armorValue)
    for i = 1, #ARMOR_ABILITY_SET do
        Bridge.Unit.removeAbility(u, Bridge.Util.s2id(ARMOR_ABILITY_SET[i][2]))
    end
    local remaining = math.min(armorValue, 30)
    for i = 1, #ARMOR_ABILITY_SET do
        local value = ARMOR_ABILITY_SET[i][1]
        if remaining >= value then
            remaining = remaining - value
            Bridge.Unit.addAbility(u, Bridge.Util.s2id(ARMOR_ABILITY_SET[i][2]))
        end
    end
end

---遍历全部存活的敌方战斗单位（不含建筑）
---@param fn fun(u:unit)
local function forEachAliveEnemy(fn)
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local list = Bridge.Unit.enumInRange(0, 0, 20000, function(u)
        return Bridge.Unit.isAlive(u)
            and Bridge.Player.owner(u) == enemy
            and not Bridge.Unit.isStructure(u)
    end)
    for i = 1, #list do
        fn(list[i])
    end
end

---强化一档：全场敌方单位直接提升 + 播报
---@param tier integer 新档位
local function applyTierBuff(tier)
    local cfg = Config.enemyScaling
    local hpAdd = (cfg.buffHpBase or 120) + (cfg.buffHpGrowth or 40) * tier
    local dmgAdd = (cfg.buffDmgBase or 6) + (cfg.buffDmgGrowth or 3) * tier

    forEachAliveEnemy(function(u)
        Bridge.Unit.setMaxHp(u, Bridge.Unit.getMaxHp(u) + hpAdd, false)
        Bridge.Unit.setBaseDamage(u, Bridge.Unit.getState(u, Bridge.Unit.baseDamageState()) + dmgAdd)
        _armorTiers[u] = tier
        setArmorBonusAbs(u, math.floor(tier / 2) * (cfg.spawnArmorPer2Tier or 1))
    end)

    local bx, by = Config.enemyBase.x, Config.enemyBase.y
    Bridge.Effect.timed(VFX_EVOLVE, bx, by, 1.5, 2.0)
    Bridge.Player.pingMinimap(bx, by, 5, 255, 60, 60)
    Bridge.Player.broadcast(
        Bridge.Util.colorText("ff4444",
            string.format("【亡灵进化】亡灵大军强化至 Lv.%d！在场部队生命 +%d / 攻击 +%d / 护甲提升，新部队更强！",
                tier, hpAdd, dmgAdd)),
        8
    )
    Bridge.Log.info("[EnemyScaling] 敌方强化至 Lv.", tier, "hpAdd=", hpAdd, "dmgAdd=", dmgAdd)
end

---每秒推进（计时器回调；供测试直接调用）
function EnemyScaling.tick()
    if Defense.state.isGameOver then
        return false
    end
    if Defense.state.currentWave <= 0 then
        return
    end
    _accum = _accum + 1
    local cfg = Config.enemyScaling
    if _accum >= (cfg.interval or 90) then
        _accum = 0
        if _tier < (cfg.maxTier or 12) then
            _tier = _tier + 1
            applyTierBuff(_tier)
        end
    end
end

---初始化
function EnemyScaling.init()
    if _inited then
        return
    end
    _inited = true
    Bridge.Timer.every(1.0, EnemyScaling.tick)
    Bridge.Log.info("[EnemyScaling] 敌方进化已启用：每", Config.enemyScaling.interval or 90,
        "秒强化一档（上限", Config.enemyScaling.maxTier or 12, "档）")
end

return EnemyScaling
