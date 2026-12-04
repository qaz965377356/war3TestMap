---敌方亡灵基地模块
---在地图上方建立亡灵要塞，除固定波次外持续自行造兵，并随波数提升生产速度与规模：
---  地穴出杂兵线 / 屠场出憎恶线(第4波起) / 埋骨地出冰龙线(第7波起，空中)
---波数达到 3/6/9 时从祭坛召唤敌方英雄参与进攻
---要塞另驻守两名偏弱的常驻英雄（被击杀后延迟复活），仿照我方 AI 后勤体系构成持续压力

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local Config = require "config.init"
local Defense = require "modules.defense"
local Equipment = require "modules.equip_system"
local EnemyScaling = require "modules.enemy_scaling"
local Damage = require "core.damage_pipeline"
local Talent = require "modules.talent_system"
local UnitMarker = require "core.unit_marker"

---@class GameEnemyBase
local EnemyBase = {}

local BASE_BUILD_X = (Config.enemyBase and Config.enemyBase.x) or 0
local BASE_BUILD_Y = (Config.enemyBase and Config.enemyBase.y) or 2500
local VFX_SPAWN = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]]

-- 波数对应的敌方英雄配置（波次扩展为 10 波后移至 3/6/9 波）
local HERO_CONFIG = {
    [3] = { id = "Udea", name = "死亡骑士", level = 7 },
    [6] = { id = "Ulic", name = "巫妖", level = 11 },
    [9] = { id = "Udre", name = "恐惧魔王", level = 15 },
}

-- 常驻防守英雄（偏弱，驻守要塞；被击杀后 RESPAWN_DELAY 秒复活；会周期性主动出击）
local RESPAWN_DELAY = 32.0
local GUARD_RADIUS = 1300    -- 常驻英雄警戒半径（以驻点为圆心）
local GUARD_LEASH = 450      -- 离驻点超过该距离且无敌情时返回驻点
local PUSH_INTERVAL = 70.0   -- 常驻英雄每隔多少秒主动出击一次
local PUSH_DURATION = 40.0   -- 单次出击持续秒数
local PUSH_RETREAT_RATIO = 0.35 -- 血量低于该比例时提前撤回
local PUSH_REISSUE = 5       -- 推进途中重发攻击指令的秒数间隔
local HERO_RESPAWN_DELAY = 75.0 -- 祭坛波次英雄阵亡后重新召唤的间隔
local RESIDENT_HEROES = {
    { id = "Ucrl", name = "守墓·石卫", level = 5, offsetX = -250, offsetY = -350,
      maxHp = 3000, damage = 78, armor = 9, moveSpeed = 300, bounty = 260 },
    { id = "Udea", name = "巡魂·暗骑", level = 5, offsetX = 250, offsetY = -350,
      maxHp = 2800, damage = 85, armor = 8, moveSpeed = 315, bounty = 260 },
}

-- 三条进攻路的地穴（定时产出当前波次部队，仿照我方 AI 兵营）
local LANE_CRYPTS = {
    { x = -2450, y = 1850 },
    { x = 0,     y = 2050 },
    { x = 2450,  y = 1850 },
}
local LANE_UNIT_CAP = 48      -- 路上存活敌兵上限（防止堆积卡死）

-- 恶魔传送门（主城后方，第 3 波起传送少量强力恶魔）
local PORTAL_X = 0
local PORTAL_Y = 2880
local PORTAL_WAVE = 3
local PORTAL_INTERVAL = 20.0
local PORTAL_DEMON_CAP = 4    -- 同时存活的恶魔上限（强而少）

---@type unit|nil 亡灵主城（被摧毁即我方胜利）
local _necropolis = nil
---@type unit|nil 地穴（造兵建筑）
local _crypt = nil
---@type unit|nil 祭坛（英雄建筑）
local _altar = nil
---@type unit|nil 屠场（憎恶产线）
local _abattoir = nil
---@type unit|nil 埋骨地（冰龙产线）
local _boneyard = nil
---@type unit|nil 恶魔传送门
local _portal = nil
---@type table[] 三路地穴状态 { unit, accum }
local _laneCrypts = {}
---@type integer 三路产线的轮转计数（确定性选兵种）
local _laneTick = 0
---@type boolean 恶魔入侵是否已首次播报
local _portalAnnounced = false
---@type number 传送门累计计时
local _portalAccum = 0
---@type table<unit, boolean> 传送门恶魔 -> true
local _portalDemons = {} -- 深渊恶魔有序数组（防异步：禁止 pairs 遍历逻辑表）
---@type table<unit, integer> 额外产出单位 -> 击杀赏金
local _units = {}
---@type table<unit, table> 敌方英雄 -> 机制状态
local _heroStates = {}
---@type table<unit, integer> 常驻英雄单位 -> 配置索引（区分于波次英雄）
local _residentByUnit = {}
---@type table[] 常驻英雄运行时状态
local _residents = {}
local _spawnAccum = 0
local _abomAccum = 0
local _wyrmAccum = 0
local _reissueAccum = 0
local _lastHeroWave = 0
---@type table|nil 祭坛英雄阵亡后的重新召唤计划 { cfg, wave, accum }
local _heroRespawn = nil
---@type unit[] 敌方要塞防御塔有序数组
local _fortressTowers = {}
---@type table[] 产线复仇/主城恶魔守卫 BOSS 有序数组
local _activeBosses = {}
---@type table<unit, table> BOSS 单位 -> 状态表
local _bossByUnit = {}
---@type table<string, boolean> 已触发过复仇 BOSS 的生产建筑键
local _triggeredBuildings = {}
---@type string 主城半血魔神阶段状态: "ready" | "locked" | "unlocked"
local _necropolisPhaseState = "ready"
---@type unit|nil 触发主城无敌护盾的恶魔 BOSS
local _necropolisDemonBoss = nil
---@type effect|nil 主城无敌护盾常驻特效
local _necropolisShieldFx = nil
local _inited = false

---创建敌方基地建筑
---@param typeId string
---@param x number
---@param y number
---@param maxHp number
---@param armor number
---@param damage number|nil
---@return unit|nil
local function createBuilding(typeId, x, y, maxHp, armor, damage)
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local u = Bridge.Unit.create(enemy, typeId, x, y, 270)
    if u == nil then
        Bridge.Log.warn("[EnemyBase] 敌方建筑创建失败:", typeId, x, y)
        return nil
    end
    Bridge.Unit.setStats(u, { maxHp = maxHp, armor = armor, damage = damage })
    return u
end

local updateEnemyHeroKit
local castEnemyKitSkill
local nearestEnemy
local spawnSpecialBoss
local activateNecropolisDemonPhase

---安全销毁主城无敌护盾特效
local function destroyNecropolisShieldFx()
    if _necropolisShieldFx ~= nil and type(Bridge.Effect.destroy) == "function" then
        Bridge.Effect.destroy(_necropolisShieldFx)
    end
    _necropolisShieldFx = nil
end

---解除主城无敌并销毁护盾特效
---@param fromKill boolean|nil 是否由正常击杀恶魔 BOSS 触发
local function unlockNecropolisShield(fromKill)
    if _necropolisPhaseState ~= "locked" then
        return
    end
    _necropolisPhaseState = "unlocked"
    _necropolisDemonBoss = nil
    destroyNecropolisShieldFx()

    if _necropolis ~= nil and Bridge.Unit.isAlive(_necropolis) then
        if type(Bridge.Unit.setInvulnerable) == "function" then
            Bridge.Unit.setInvulnerable(_necropolis, false)
        end
        local nx, ny = Bridge.Unit.getXY(_necropolis)
        local phaseCfg = Config.enemyFortress and Config.enemyFortress.necropolisPhase
        local breakVfx = (phaseCfg and phaseCfg.breakVfx) or VFX_SPAWN
        Bridge.Effect.timed(breakVfx, nx, ny, 1.4, 1.5)
        if not Defense.state.isGameOver then
            Bridge.Player.broadcast(Bridge.Util.colorText("66ff66",
                fromKill and "【亡灵主城】深渊魔王已被击败，亡灵主城的无敌护盾彻底破碎，可以发起总攻！"
                or "【亡灵主城】恶魔护盾已解除，亡灵主城恢复可被攻击状态！"), 10)
            if type(Bridge.Player.pingMinimap) == "function" then
                Bridge.Player.pingMinimap(nx, ny, 4, 255, 220, 80)
            end
        end
    end
end

---触发主城 50% 血量无敌与恶魔 BOSS 召唤（幂等）
---@param attacker unit|nil
activateNecropolisDemonPhase = function(attacker)
    if _necropolisPhaseState ~= "ready" or Defense.state.isGameOver then
        return
    end
    if _necropolis == nil or not Bridge.Unit.isAlive(_necropolis) then
        return
    end
    local phaseCfg = Config.enemyFortress and Config.enemyFortress.necropolisPhase
    if phaseCfg == nil or phaseCfg.boss == nil then
        return
    end

    _necropolisPhaseState = "locked"
    if type(Bridge.Unit.setInvulnerable) == "function" then
        Bridge.Unit.setInvulnerable(_necropolis, true)
    end

    local maxHp = Bridge.Unit.getMaxHp(_necropolis)
    local lockHp = math.max(1, maxHp * (phaseCfg.hpRatio or 0.5))
    if Bridge.Unit.getHp(_necropolis) < lockHp and type(Bridge.Unit.setHp) == "function" then
        Bridge.Unit.setHp(_necropolis, lockHp)
    end

    if phaseCfg.shieldVfx ~= nil and type(Bridge.Effect.attach) == "function" then
        destroyNecropolisShieldFx()
        _necropolisShieldFx = Bridge.Effect.attach(phaseCfg.shieldVfx, _necropolis, "origin")
    end

    local nx, ny = Bridge.Unit.getXY(_necropolis)
    local sx = nx + (phaseCfg.spawnOffsetX or 0)
    local sy = ny + (phaseCfg.spawnOffsetY or -120)

    local tx, ty = Config.base.x, Config.base.y
    if attacker ~= nil and Bridge.Unit.isAlive(attacker) then
        tx, ty = Bridge.Unit.getXY(attacker)
    else
        local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
        local near = nearestEnemy(_necropolis, enemy, sx, sy, 1400)
        if near ~= nil then
            tx, ty = Bridge.Unit.getXY(near)
        end
    end

    _necropolisDemonBoss = spawnSpecialBoss(phaseCfg.boss, sx, sy, {
        isDemonGuardian = true,
        targetX = tx,
        targetY = ty,
        markerLabel = "【深渊护城魔神·" .. phaseCfg.boss.name .. "】",
        markerColor = { 255, 70, 60 },
        tint = { 255, 110, 90, 255 },
        broadcast = string.format(
            "【亡灵主城】主城生命跌至 50%% 触发恶魔封印！%s 降临战场，击败它才能继续摧毁主城！",
            phaseCfg.boss.name
        ),
        broadcastColor = "ff4444",
    })
end

---拦截 Lua Damage.fire 对主城的伤害：锁血期间取消伤害，首次跌破 50% 截断至半血并触发魔神阶段
---@param ctx table
local function onDamagePre(ctx)
    if Defense.state.isGameOver or _necropolis == nil or ctx.target ~= _necropolis then
        return
    end
    if _necropolisPhaseState == "locked" then
        ctx.cancel = true
        return
    end
    if _necropolisPhaseState ~= "ready" then
        return
    end

    local phaseCfg = Config.enemyFortress and Config.enemyFortress.necropolisPhase
    local ratio = (phaseCfg and phaseCfg.hpRatio) or 0.5
    local hp = Bridge.Unit.getHp(_necropolis)
    local maxHp = Bridge.Unit.getMaxHp(_necropolis)
    local lockHp = maxHp * ratio
    if maxHp > 0 and (hp - ctx.amount) <= lockHp then
        local cap = math.max(0, hp - lockHp)
        if cap <= 0 then
            ctx.cancel = true
            activateNecropolisDemonPhase(ctx.source)
        else
            ctx.amount = cap
        end
    end
end

---伤害落地后检测主城是否已跌入 50% 阈值，立即开启无敌并召唤恶魔守卫
---@param ctx table
local function onDamagePost(ctx)
    if Defense.state.isGameOver or _necropolis == nil or ctx.target ~= _necropolis then
        return
    end
    if _necropolisPhaseState ~= "ready" or not Bridge.Unit.isAlive(_necropolis) then
        return
    end
    local phaseCfg = Config.enemyFortress and Config.enemyFortress.necropolisPhase
    local ratio = (phaseCfg and phaseCfg.hpRatio) or 0.5
    local maxHp = Bridge.Unit.getMaxHp(_necropolis)
    if maxHp > 0 and Bridge.Unit.getHp(_necropolis) <= maxHp * ratio then
        activateNecropolisDemonPhase(ctx.source)
    end
end

---拦截原生普攻/攻城单位对主城的伤害：防止单发高伤越过 50% 直接击碎主城
---@param dmg number
---@param source unit|nil
local function onNecropolisDamaged(dmg, source)
    if Defense.state.isGameOver or _necropolis == nil or not Bridge.Unit.isAlive(_necropolis) then
        return
    end
    -- Lua Damage.fire 路径已由 onDamagePre 截断并交由 onDamagePost 同步锁血，此处不抢跑
    if type(Damage.currentDepth) == "function" and Damage.currentDepth() > 0 then
        return
    end
    if _necropolisPhaseState == "locked" then
        if type(Bridge.Unit.setInvulnerable) == "function" then
            Bridge.Unit.setInvulnerable(_necropolis, true)
        end
        return
    end
    if _necropolisPhaseState ~= "ready" then
        return
    end

    local phaseCfg = Config.enemyFortress and Config.enemyFortress.necropolisPhase
    local ratio = (phaseCfg and phaseCfg.hpRatio) or 0.5
    local hp = Bridge.Unit.getHp(_necropolis)
    local maxHp = Bridge.Unit.getMaxHp(_necropolis)
    local lockHp = maxHp * ratio
    if maxHp <= 0 or (hp - (dmg or 0)) > lockHp then
        return
    end

    -- 引擎在 EVENT_UNIT_DAMAGED 之后扣减 dmg：先暂抬生命避开致命溢伤，待本帧结算后精确压回 50%
    if (dmg or 0) >= hp then
        local bufferHp = math.min(maxHp, lockHp + dmg)
        if type(Bridge.Unit.setHp) == "function" then
            Bridge.Unit.setHp(_necropolis, bufferHp)
        elseif type(Bridge.Unit.heal) == "function" then
            Bridge.Unit.heal(_necropolis, dmg)
        end
    end
    activateNecropolisDemonPhase(source)
    if type(Bridge.Timer.after) == "function" then
        Bridge.Timer.after(0, function()
            if _necropolis ~= nil and Bridge.Unit.isAlive(_necropolis)
                and not Defense.state.isGameOver
                and _necropolisPhaseState == "locked" then
                local curHp = Bridge.Unit.getHp(_necropolis)
                local targetHp = Bridge.Unit.getMaxHp(_necropolis) * ratio
                if curHp ~= targetHp and type(Bridge.Unit.setHp) == "function" then
                    Bridge.Unit.setHp(_necropolis, targetHp)
                end
            end
        end)
    end
end

---只读获取北境亡灵要塞状态（供右上角战局卡展示主城血量/残余产线/魔神锁血）
---@return table
function EnemyBase.getFortressStatus()
    local aliveProd = 0
    if _crypt ~= nil and Bridge.Unit.isAlive(_crypt) then aliveProd = aliveProd + 1 end
    if _altar ~= nil and Bridge.Unit.isAlive(_altar) then aliveProd = aliveProd + 1 end
    if _abattoir ~= nil and Bridge.Unit.isAlive(_abattoir) then aliveProd = aliveProd + 1 end
    if _boneyard ~= nil and Bridge.Unit.isAlive(_boneyard) then aliveProd = aliveProd + 1 end
    if _portal ~= nil and Bridge.Unit.isAlive(_portal) then aliveProd = aliveProd + 1 end
    for i = 1, #_laneCrypts do
        local u = _laneCrypts[i].unit
        if u ~= nil and Bridge.Unit.isAlive(u) then
            aliveProd = aliveProd + 1
        end
    end
    local aliveTowers = 0
    for i = 1, #_fortressTowers do
        if _fortressTowers[i] ~= nil and Bridge.Unit.isAlive(_fortressTowers[i]) then
            aliveTowers = aliveTowers + 1
        end
    end
    local necAlive = _necropolis ~= nil and Bridge.Unit.isAlive(_necropolis)
    local necHp = necAlive and math.floor((Bridge.Unit.getHp(_necropolis) or 0) + 0.5) or 0
    local necMax = necAlive and math.max(1, math.floor((Bridge.Unit.getMaxHp(_necropolis) or 1) + 0.5)) or 1
    return {
        necropolisAlive = necAlive,
        necropolisHp = necHp,
        necropolisMaxHp = necMax,
        shieldState = _necropolisPhaseState,
        demonAlive = _necropolisDemonBoss ~= nil and Bridge.Unit.isAlive(_necropolisDemonBoss),
        aliveProduction = aliveProd,
        totalProduction = 8,
        aliveTowers = aliveTowers,
        totalTowers = #_fortressTowers,
        x = BASE_BUILD_X,
        y = BASE_BUILD_Y + 220,
    }
end

---建立上方亡灵要塞（随真人玩家人数与开局难度增强建筑血甲）
local function buildFortress()
    local pm = type(EnemyScaling.getPlayerCountMult) == "function"
        and EnemyScaling.getPlayerCountMult()
        or { hp = 1.0, dmg = 1.0, armor = 0 }
    local dc = type(EnemyScaling.getDifficultyConfig) == "function"
        and EnemyScaling.getDifficultyConfig()
        or { hpMult = 1.0, dmgMult = 1.0, armorAdd = 0 }
    local hpScale = pm.hp * (dc.hpMult or 1.0)
    local dmgScale = pm.dmg * (dc.dmgMult or 1.0)
    local extraArmor = (pm.armor or 0) + (dc.armorAdd or 0)
    _necropolis = createBuilding("unpl", BASE_BUILD_X, BASE_BUILD_Y + 220, 14000 * hpScale, 11 + extraArmor)
    if _necropolis ~= nil and type(Bridge.onUnitDamaged) == "function" then
        Bridge.onUnitDamaged(_necropolis, onNecropolisDamaged)
    end
    _crypt = createBuilding("usep", BASE_BUILD_X - 450, BASE_BUILD_Y, 5200 * hpScale, 7 + extraArmor)
    _altar = createBuilding("uaod", BASE_BUILD_X + 450, BASE_BUILD_Y, 4400 * hpScale, 6 + extraArmor)
    _abattoir = createBuilding("uslh", BASE_BUILD_X - 950, BASE_BUILD_Y, 3800 * hpScale, 6 + extraArmor) -- 屠场（憎恶线）
    _boneyard = createBuilding("ubon", BASE_BUILD_X + 950, BASE_BUILD_Y, 3800 * hpScale, 6 + extraArmor) -- 埋骨地（冰龙线）
    _portal = createBuilding("ndke", PORTAL_X, PORTAL_Y, 7000 * hpScale, 9 + extraArmor) -- 恶魔传送门（主城后方）

    local towerCfgs = Config.enemyFortress and Config.enemyFortress.towers
    if towerCfgs ~= nil then
        for i = 1, #towerCfgs do
            local tc = towerCfgs[i]
            local tower = createBuilding(
                tc.typeId, tc.x, tc.y,
                tc.maxHp * hpScale, tc.armor + extraArmor, tc.damage * dmgScale
            )
            if tower ~= nil then
                _fortressTowers[#_fortressTowers + 1] = tower
            end
        end
    else
        _fortressTowers[#_fortressTowers + 1] = createBuilding("uzg1", BASE_BUILD_X - 950, BASE_BUILD_Y + 280, 2200 * hpScale, 7 + extraArmor, 65 * dmgScale)
        _fortressTowers[#_fortressTowers + 1] = createBuilding("uzg1", BASE_BUILD_X + 950, BASE_BUILD_Y + 280, 2200 * hpScale, 7 + extraArmor, 65 * dmgScale)
    end

    for i = 1, #LANE_CRYPTS do
        local cfg = LANE_CRYPTS[i]
        _laneCrypts[#_laneCrypts + 1] = {
            laneIdx = i,
            unit = createBuilding("usep", cfg.x, cfg.y, 4800 * hpScale, 7 + extraArmor),
            accum = 0,
        }
    end

    Bridge.Log.info("[EnemyBase] 亡灵要塞已建立（主城/祭坛/屠场/埋骨地/传送门/三路地穴/前哨塔阵）")
end

---从指定产线建筑放出小队（进攻玩家基地，独立于波次判定）
---@param building unit|nil 产线建筑
---@param typeId string 兵种
---@param count integer 数量
---@param maxHp number
---@param damage number
---@param armor number
---@param bounty integer 单个赏金
local function releaseSquad(building, typeId, count, maxHp, damage, armor, bounty)
    if building == nil or not Bridge.Unit.isAlive(building) then
        return
    end
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local bx, by = Bridge.Unit.getXY(building)
    for i = 1, count do
        local x = bx + (i - (count + 1) / 2) * 80
        local y = by - 120 - (i % 2) * 40
        local u = Bridge.Unit.create(enemy, typeId, x, y, 270)
        if u ~= nil then
            Bridge.Unit.setStats(u, { maxHp = maxHp, damage = damage, armor = armor })
            _units[u] = bounty
            Equipment.watchUnit(u)
            Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
        end
    end
    Bridge.Effect.timed(VFX_SPAWN, bx, by - 80, 1.2, 1.1)
end

---按当前波数创建一队额外进攻单位
---@param wave integer
local function spawnSquad(wave)
    if _crypt == nil or not Bridge.Unit.isAlive(_crypt) then
        return
    end

    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local cx, cy = Bridge.Unit.getXY(_crypt)
    local count = 4 + math.floor(wave / 2)
    local typeId = "ugho"
    if wave >= 4 then
        typeId = "uabo"
    elseif wave >= 3 then
        typeId = "ucry"
    end

    local maxHp = (520 + wave * 420) * EnemyScaling.getSpawnMult().hp
    local damage = (22 + wave * 8) * EnemyScaling.getSpawnMult().dmg
    local armor = 2 + math.floor(wave * 0.8) + EnemyScaling.getSpawnMult().armor

    for i = 1, count do
        local x = cx + (i - (count + 1) / 2) * 80
        local y = cy - 120 - (i % 2) * 40
        local u = Bridge.Unit.create(enemy, typeId, x, y, 270)
        if u ~= nil then
            Bridge.Unit.setStats(u, { maxHp = maxHp, damage = damage, armor = armor })
            _units[u] = 15 + wave * 5
            Equipment.watchUnit(u)
            Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
        end
    end

    Bridge.Effect.timed(VFX_SPAWN, cx, cy - 80, 1.2, 1.1)
end

---从祭坛召唤一名敌方英雄（波次英雄与阵亡重召唤共用）
---@param cfg table { id, name, level }
---@param wave integer 当前波数（用于成长）
---@param isRespawn boolean|nil 是否为阵亡后的重新召唤
local function spawnHeroUnit(cfg, wave, isRespawn)
    if cfg == nil or _altar == nil or not Bridge.Unit.isAlive(_altar) then
        return
    end

    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local ax, ay = Bridge.Unit.getXY(_altar)
    local hero = Bridge.Unit.create(enemy, cfg.id, ax, ay - 170, 270)
    if hero == nil then
        return
    end

    local level = cfg.level or 5
    if isRespawn then
        level = math.min(30, level + math.floor(wave / 2))
    end
    pcall(Bridge.Hero.setLevel, hero, level, true)
    local sm = EnemyScaling.getSpawnMult()
    local heroDamage = (55 + wave * 18) * sm.dmg
    Bridge.Unit.setStats(hero, {
        maxHp = (2600 + wave * 1400) * sm.hp,
        maxMana = 450 + wave * 110,
        damage = heroDamage,
        armor = 6 + math.floor(wave * 0.8) + sm.armor,
        moveSpeed = 305,
    })
    _units[hero] = 280
    Equipment.watchUnit(hero)
    _heroStates[hero] = {
        wave = wave,
        kit = cfg.id,
        name = cfg.name,
        level = level,
        skillAccum = 0,
        skillCds = {},
        summoned = false,
        enraged = false,
        baseDamage = heroDamage,
    }
    UnitMarker.attach(hero, {
        overheadFx = [[Abilities\Spells\Other\TalkToMe\TalkToMe.mdl]],
        originFx = [[Abilities\Spells\Human\MarkOfChaos\MarkOfChaosTarget.mdl]],
        label = "【敌方英雄·" .. cfg.name .. "】",
        color = { 215, 110, 255 },
        size = 0.024,
        z = 78,
    })
    Bridge.Unit.issueAttackMove(hero, Config.base.x, Config.base.y)

    Bridge.Effect.timed(VFX_SPAWN, ax, ay, 1.5, 1.4)
    if isRespawn then
        Bridge.Player.broadcast(Bridge.Util.colorText("cc66ff",
            string.format("【敌方英雄】%s 在亡灵祭坛重新集结，再次向基地推进！", cfg.name)), 7)
    else
        Bridge.Player.broadcast(
            Bridge.Util.colorText("cc66ff", string.format("【敌方英雄】%s 从亡灵祭坛杀出，正向基地推进！", cfg.name)),
            8
        )
    end
end

---按波次表从祭坛召唤敌方英雄
---@param wave integer
local function spawnHero(wave)
    local cfg = HERO_CONFIG[wave]
    if cfg == nil then
        return
    end
    spawnHeroUnit(cfg, wave, false)
end

---敌方英雄召唤小兵（额外单位，不阻塞清波）
---@param hero unit
---@param count integer
local function summonHeroMinions(hero, count)    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local hx, hy = Bridge.Unit.getXY(hero)
    local sm = EnemyScaling.getSpawnMult()
    for i = 1, count do
        local deg = ((i - 1) / count) * 360
        local px, py = Bridge.Util.polarOffset(hx, hy, 150, deg)
        local u = Bridge.Unit.create(enemy, "ugho", px, py, 270)
        if u ~= nil then
            Bridge.Unit.setStats(u, { maxHp = 900 * sm.hp, damage = 40 * sm.dmg, armor = 4 + sm.armor })
            _units[u] = 12
            Equipment.watchUnit(u)
            Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
        end
    end
    Bridge.Effect.timed(VFX_SPAWN, hx, hy, 1.2, 1.3)
end

---范围内最近的敌对单位（手写比较，避免依赖引擎排序与句柄）
---@param hero unit
---@param enemy player
---@param x number
---@param y number
---@param radius number
---@return unit|nil
nearestEnemy = function(hero, enemy, x, y, radius)
    if type(Bridge.Unit.enumInRange) ~= "function" then
        return nil
    end
    local list = Bridge.Unit.enumInRange(x, y, radius, function(u)
        return Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isStructure(u)
            and Bridge.Unit.isEnemy(u, enemy)
    end)
    local best, bestDist = nil, nil
    for i = 1, #list do
        local ux, uy = Bridge.Unit.getXY(list[i])
        local d = (ux - x) * (ux - x) + (uy - y) * (uy - y)
        if bestDist == nil or d < bestDist then
            best, bestDist = list[i], d
        end
    end
    return best
end

---施加减速（复用玩家技能模块的减速实现；模块缺失时静默跳过）
---@param target unit
---@param ratio number
---@param duration number
local function applyEnemySlow(target, ratio, duration)
    local ok, Skills = pcall(require, "modules.skills")
    if ok and Skills ~= nil and type(Skills.applySlow) == "function" then
        Skills.applySlow(target, ratio, duration)
    end
end

---释放敌方英雄单体/范围伤害技能
---@param hero unit
---@param enemy player
---@param skill table
---@param wave integer
---@param target unit
---@param tx number
---@param ty number
castEnemyKitSkill = function(hero, enemy, skill, wave, target, tx, ty)
    local color = skill.color or { 200, 120, 255 }
    Bridge.Effect.floatText(skill.name .. "!", tx, ty, {
        r = color[1], g = color[2], b = color[3], size = 0.023, z = 70,
    })
    if skill.vfx ~= nil then
        Bridge.Effect.timed(skill.vfx, tx, ty, 0.9, 1.2)
    end

    local dmg = (skill.dmgBase or 0) + (skill.dmgPerWave or 0) * wave
    if dmg > 0 then
        if skill.radius ~= nil and skill.radius > 0 and type(Bridge.Unit.enumInRange) == "function" then
            local targets = Bridge.Unit.enumInRange(tx, ty, skill.radius, function(u)
                return Bridge.Unit.isAlive(u)
                    and not Bridge.Unit.isStructure(u)
                    and Bridge.Unit.isEnemy(u, enemy)
            end)
            for i = 1, #targets do
                Damage.fire {
                    source = hero, target = targets[i], amount = dmg,
                    type = Damage.TYPE_MAGIC, silent = true,
                }
                if skill.slowRatio ~= nil then
                    applyEnemySlow(targets[i], skill.slowRatio, skill.slowDur or 2.0)
                end
            end
        else
            Damage.fire {
                source = hero, target = target, amount = dmg,
                type = Damage.TYPE_MAGIC, silent = true,
            }
            if skill.slowRatio ~= nil then
                applyEnemySlow(target, skill.slowRatio, skill.slowDur or 2.0)
            end
        end
    end

    if skill.healRatio ~= nil and dmg > 0 then
        Bridge.Unit.heal(hero, dmg * skill.healRatio)
    end
end

---释放自我恢复类技能（甲壳壁垒等）
---@param hero unit
---@param skill table
local function castEnemySelfSkill(hero, skill)
    local maxHp = Bridge.Unit.getMaxHp(hero)
    local heal = maxHp * (skill.selfHealPct or 0)
    if heal > 0 then
        Bridge.Unit.heal(hero, heal)
    end
    local hx, hy = Bridge.Unit.getXY(hero)
    local color = skill.color or { 120, 255, 160 }
    Bridge.Effect.floatText(skill.name .. "!", hx, hy, {
        r = color[1], g = color[2], b = color[3], size = 0.022, z = 70,
    })
    if skill.vfx ~= nil then
        Bridge.Effect.timed(skill.vfx, hx, hy, 0.9, 1.1)
    end
end

---敌方英雄专属技能循环（每秒调用；冷却按 tick 计数，多端一致）
---@param hero unit
---@param kitId string 单位 rawcode
---@param wave integer
---@param cds integer[]
updateEnemyHeroKit = function(hero, kitId, wave, cds)
    local kit = Config.enemyHeroSkills ~= nil and Config.enemyHeroSkills[kitId] or nil
    if kit == nil or cds == nil then
        return
    end
    for i = 1, #kit do
        cds[i] = math.max(0, (cds[i] or 0) - 1)
    end
    local enemy = Bridge.Player.owner(hero)
    local hx, hy = Bridge.Unit.getXY(hero)
    for i = 1, #kit do
        local skill = kit[i]
        if (cds[i] or 0) <= 0 then
            if skill.selfOnly == true then
                local hp = Bridge.Unit.getHp(hero)
                local maxHp = Bridge.Unit.getMaxHp(hero)
                if maxHp > 0 and hp < maxHp * 0.75 then
                    castEnemySelfSkill(hero, skill)
                    cds[i] = skill.cd or 12
                    break
                end
            else
                local target = nearestEnemy(hero, enemy, hx, hy, skill.range or 400)
                if target ~= nil then
                    local tx, ty = Bridge.Unit.getXY(target)
                    castEnemyKitSkill(hero, enemy, skill, wave, target, tx, ty)
                    cds[i] = skill.cd or 10
                    break
                end
            end
        end
    end
end

---三路地穴：定时产出当前波次部队（兵种按波次配置轮换，确定性选取）
local function updateLaneCrypts()
    local wave = Defense.state.currentWave
    if wave <= 0 then
        return
    end
    local waveCfg = Config.waves[wave]
    if waveCfg == nil or waveCfg.groups == nil then return end
    -- BOSS 仅由波次导演生成；地穴在普通/精英组内轮转，纯 BOSS 波不派援军。
    local groups = {}
    for i = 1, #waveCfg.groups do
        local group = waveCfg.groups[i]
        if not group.isBoss then groups[#groups + 1] = group end
    end
    if #groups == 0 then return end
    local sm = EnemyScaling.getSpawnMult()
    _laneTick = _laneTick + 1
    local interval = math.max(6.0, 14.0 - wave * 1.2)

    -- 路上额外敌兵总量上限（含恶魔/憎恶等，防止无限堆积）
    local alive = 0
    for u in Bridge.Util.safePairs(_units) do
        if Bridge.Unit.isAlive(u) then
            alive = alive + 1
        end
    end
    if alive >= LANE_UNIT_CAP then
        return
    end

    for i = 1, #_laneCrypts do
        local st = _laneCrypts[i]
        if st.unit ~= nil and Bridge.Unit.isAlive(st.unit) then
            st.accum = st.accum + 1
            if st.accum >= interval then
                st.accum = 0
                -- 确定性兵种轮转：与crypt序号、全局tick绑定，多人同步一致
                local group = groups[((_laneTick + i) % #groups) + 1]
                local count = 3 + (group.count ~= nil and group.count >= 12 and 1 or 0)
                local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
                local cx, cy = Bridge.Unit.getXY(st.unit)
                for k = 1, count do
                    local u = Bridge.Unit.create(enemy, group.typeId,
                        cx + (k - (count + 1) / 2) * 70, cy - 100 - (k % 2) * 30, 270)
                    if u ~= nil then
                        Bridge.Unit.setStats(u, {
                            maxHp = group.hp * sm.hp,
                            damage = group.damage * sm.dmg,
                            armor = group.armor + sm.armor,
                            scale = group.scale,
                        })
                        _units[u] = math.max(8, math.floor(group.bounty / 2))
                        Equipment.watchUnit(u)
                        Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
                    end
                end
                Bridge.Effect.timed(VFX_SPAWN, cx, cy - 60, 0.9, 0.9)
            end
        end
    end
end

---恶魔传送门：第 3 波起定时传送少量强力深渊恶魔（数量受限，威胁大）
local function updatePortal()
    if _portal == nil or not Bridge.Unit.isAlive(_portal) then
        return
    end
    local wave = Defense.state.currentWave
    if wave < PORTAL_WAVE then
        return
    end
    _portalAccum = _portalAccum + 1
    if _portalAccum < PORTAL_INTERVAL then
        return
    end
    _portalAccum = 0

    -- 有序数组遍历：统计存活恶魔并顺带剔除死亡句柄（防异步铁律）
    local aliveDemons = 0
    local keep = {}
    for i = 1, #_portalDemons do
        local u = _portalDemons[i]
        if Bridge.Unit.isAlive(u) then
            aliveDemons = aliveDemons + 1
            keep[#keep + 1] = u
        end
    end
    _portalDemons = keep
    if aliveDemons >= PORTAL_DEMON_CAP then
        return
    end

    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local sm = EnemyScaling.getSpawnMult()
    local px, py = Bridge.Unit.getXY(_portal)
    local demon = Bridge.Unit.create(enemy, "ninf", px, py - 150, 270)
    if demon ~= nil then
        Bridge.Unit.setStats(demon, {
            maxHp = (2600 + wave * 900) * sm.hp,
            damage = (55 + wave * 11) * sm.dmg,
            armor = 6 + math.floor(wave / 2) + sm.armor,
            scale = 1.35,
        })
        _units[demon] = 80 + wave * 8
        _portalDemons[#_portalDemons + 1] = demon
        UnitMarker.attach(demon, {
            originFx = [[Abilities\Spells\Other\Doom\DoomTarget.mdl]],
            tint = { 255, 95, 75, 255 },
            label = "【传送门恶魔】",
            color = { 255, 110, 75 },
            size = 0.022,
            z = 72,
        })
        Equipment.watchUnit(demon)
        Bridge.Unit.issueAttackMove(demon, Config.base.x, Config.base.y)
        Bridge.Effect.timed([[Units\Demon\Infernal\InfernalBirth.mdx]], px, py - 150, 1.6, 1.5)
        if not _portalAnnounced then
            _portalAnnounced = true
            Bridge.Player.broadcast(Bridge.Util.colorText("ff6644",
                "【恶魔传送门】深渊之门开启，恶魔开始入侵！摧毁传送门可终止入侵！"), 8)
        end
    end
end

---创建常驻防守英雄（偏弱，驻守要塞）
---@param cfg table RESIDENT_HEROES 配置项
---@return unit|nil 英雄句柄
local function spawnResident(cfg)
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local px = BASE_BUILD_X + cfg.offsetX
    local py = BASE_BUILD_Y + cfg.offsetY
    local hero = Bridge.Unit.create(enemy, cfg.id, px, py, 270)
    if hero == nil then
        return nil
    end
    pcall(Bridge.Hero.setLevel, hero, cfg.level, true)
    local sm = EnemyScaling.getSpawnMult()
    Bridge.Unit.setStats(hero, {
        maxHp = cfg.maxHp * sm.hp,
        damage = cfg.damage * sm.dmg,
        armor = cfg.armor + sm.armor,
        moveSpeed = cfg.moveSpeed,
    })
    _units[hero] = cfg.bounty
    _residentByUnit[hero] = cfg
    Equipment.watchUnit(hero)
    Bridge.Effect.burst([[Abilities\Spells\Undead\RaiseSkeletonWorker\RaiseSkeleton.mdl]], px, py)
    return hero
end

---常驻英雄每秒逻辑：死亡复活 / 周期主动出击 / 警戒交战 / 越界归位 / 定制技能
local function updateResidentHeroes()
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local wave = Defense.state.currentWave or 0
    for index = 1, #_residents do
        local st = _residents[index]
        local cfg = st.cfg
        if st.unit == nil or not Bridge.Unit.isAlive(st.unit) then
            -- 死亡复活计时（重置出击状态）
            st.pushing = false
            st.pushAccum = 0
            st.pushRemain = 0
            st.skillCds = nil
            st.respawnAccum = st.respawnAccum + 1
            if st.respawnAccum >= RESPAWN_DELAY then
                st.respawnAccum = 0
                st.unit = spawnResident(cfg) or st.unit
                Bridge.Player.broadcast(Bridge.Util.colorText("cc66ff",
                    string.format("【亡灵要塞】常驻英雄 %s 已在要塞复活！", cfg.name)), 6)
            end
        else
            local px = BASE_BUILD_X + cfg.offsetX
            local py = BASE_BUILD_Y + cfg.offsetY
            local hp = Bridge.Unit.getHp(st.unit)
            local maxHp = Bridge.Unit.getMaxHp(st.unit)
            local ratio = maxHp > 0 and (hp / maxHp) or 1
            st.skillCds = st.skillCds or {}
            st.pushAccum = st.pushAccum or 0
            st.pushRemain = st.pushRemain or 0

            -- 主动出击：开战后周期性离开要塞向基地推进，低血自动回防
            if not st.pushing then
                if wave >= 2 then
                    st.pushAccum = st.pushAccum + 1
                    if st.pushAccum >= PUSH_INTERVAL then
                        st.pushAccum = 0
                        st.pushing = true
                        st.pushRemain = PUSH_DURATION
                        if type(Bridge.Unit.issueAttackMove) == "function" then
                            Bridge.Unit.issueAttackMove(st.unit, Config.base.x, Config.base.y)
                        end
                        Bridge.Player.broadcast(Bridge.Util.colorText("cc66ff",
                            string.format("【亡灵要塞】常驻英雄 %s 主动出击，正扑向基地！", cfg.name)), 6)
                    end
                end
            else
                st.pushRemain = st.pushRemain - 1
                if st.pushRemain <= 0 or ratio <= PUSH_RETREAT_RATIO then
                    st.pushing = false
                    st.pushAccum = 0
                    if type(Bridge.Unit.issueMove) == "function" then
                        Bridge.Unit.issueMove(st.unit, px, py)
                    end
                    Bridge.Player.broadcast(Bridge.Util.colorText("ffaa44",
                        string.format("【亡灵要塞】%s 撤离战场，返回要塞休整。", cfg.name)), 5)
                elseif type(Bridge.Unit.issueAttackMove) == "function"
                    and st.pushRemain % PUSH_REISSUE == 0 then
                    Bridge.Unit.issueAttackMove(st.unit, Config.base.x, Config.base.y)
                end
            end

            -- 英雄专属技能（仅在技能射程内自动释放）
            updateEnemyHeroKit(st.unit, cfg.id, wave, st.skillCds)

            -- 未出击时维持要塞警戒
            if not st.pushing then
                local intruders = {}
                if type(Bridge.Unit.enumInRange) == "function" then
                    intruders = Bridge.Unit.enumInRange(px, py, GUARD_RADIUS, function(u)
                        return Bridge.Unit.isAlive(u)
                            and not Bridge.Unit.isStructure(u)
                            and Bridge.Unit.isEnemy(u, enemy)
                    end)
                end
                if #intruders > 0 then
                    if type(Bridge.Unit.issueAttackTarget) == "function" then
                        Bridge.Unit.issueAttackTarget(st.unit, intruders[1])
                    end
                else
                    -- 无敌情且离驻点过远时归位
                    local hx, hy = Bridge.Unit.getXY(st.unit)
                    if Bridge.Util.distance ~= nil
                        and Bridge.Util.distance(hx, hy, px, py) > GUARD_LEASH then
                        if type(Bridge.Unit.issueMove) == "function" then
                            Bridge.Unit.issueMove(st.unit, px, py)
                        end
                    end
                end
            end
        end
    end
end

---敌方英雄机制：周期暗影冲击 / 半血召唤 / 残血狂暴
local function updateHeroMechanics()
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)

    for hero, st in Bridge.Util.safePairs(_heroStates) do
        if not Bridge.Unit.isAlive(hero) then
            _heroStates[hero] = nil
        else
            local hx, hy = Bridge.Unit.getXY(hero)
            st.skillAccum = st.skillAccum + 1

            -- 每 5 秒释放一次范围暗影冲击
            if st.skillAccum >= 5 then
                st.skillAccum = 0
                local targets = {}
                if type(Bridge.Unit.enumInRange) == "function" then
                    targets = Bridge.Unit.enumInRange(hx, hy, 380, function(u)
                        return Bridge.Unit.isAlive(u)
                            and Bridge.Unit.isEnemy(u, enemy)
                            and not Bridge.Unit.isStructure(u)
                    end)
                end
                if #targets > 0 then
                    Bridge.Effect.timed(VFX_SPAWN, hx, hy, 1.0, 1.5)
                    Bridge.Effect.floatText("暗影冲击!", hx, hy, { r = 200, g = 80, b = 255, size = 0.024 })
                    local dmg = 85 + st.wave * 24
                    for i = 1, #targets do
                        Damage.fire { source = hero, target = targets[i], amount = dmg, type = Damage.TYPE_MAGIC }
                    end
                end
            end

            local hp = Bridge.Unit.getHp(hero)
            local maxHp = Bridge.Unit.getMaxHp(hero)
            local ratio = maxHp > 0 and (hp / maxHp) or 1

            -- 60% 血量召唤食尸鬼
            if not st.summoned and ratio <= 0.6 then
                st.summoned = true
                summonHeroMinions(hero, 8)
                Bridge.Player.broadcast(Bridge.Util.colorText("cc66ff", "【敌方英雄】召唤了 8 只食尸鬼助战！"), 6)
            end

            -- 25% 血量狂暴
            if not st.enraged and ratio <= 0.25 then
                st.enraged = true
                Bridge.Unit.setBaseDamage(hero, st.baseDamage * 1.5)
                Bridge.Player.broadcast(Bridge.Util.colorText("ff3366", "【敌方英雄】陷入狂暴，攻击力大幅提升！"), 6)
            end

            -- 敌方英雄定制技能（死亡缠绕 / 霜冻新星 / 腐尸蜂群等，均为弱化版）
            st.skillCds = st.skillCds or {}
            updateEnemyHeroKit(hero, st.kit or "", st.wave or Defense.state.currentWave or 0, st.skillCds)
        end
    end
end

---创建产线复仇或主城护盾恶魔 BOSS（入 _activeBosses 有序数组与 _bossByUnit）
---@param bossCfg table
---@param x number
---@param y number
---@param opts table|nil
---@return unit|nil
spawnSpecialBoss = function(bossCfg, x, y, opts)
    if Defense.state.isGameOver or bossCfg == nil then
        return nil
    end
    opts = opts or {}
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local rawWave = Defense.state.currentWave or 0
    local effWave = math.max(rawWave, bossCfg.minWave or 4)
    local sm = EnemyScaling.getSpawnMult()

    local boss = Bridge.Unit.create(enemy, bossCfg.id, x, y, 270)
    if boss == nil then
        return nil
    end

    if bossCfg.level ~= nil and Bridge.Unit.isHero(boss) then
        pcall(Bridge.Hero.setLevel, boss, bossCfg.level, true)
    end

    local maxHp = ((bossCfg.hpBase or 10000) + effWave * (bossCfg.hpPerWave or 2000)) * sm.hp
    local dmg = ((bossCfg.dmgBase or 120) + effWave * (bossCfg.dmgPerWave or 20)) * sm.dmg
    local armor = math.floor((bossCfg.armorBase or 8) + effWave * (bossCfg.armorPerWave or 0.6)) + sm.armor
    local bounty = (bossCfg.bountyBase or 400) + effWave * (bossCfg.bountyPerWave or 35)

    Bridge.Unit.setStats(boss, {
        maxHp = maxHp,
        maxMana = 600 + effWave * 100,
        damage = dmg,
        armor = armor,
        moveSpeed = bossCfg.moveSpeed or 305,
        scale = bossCfg.scale or 1.65,
    })

    _units[boss] = bounty
    local st = {
        unit = boss,
        cfg = bossCfg,
        wave = effWave,
        baseDamage = dmg,
        skillCds = {},
        customCd = 2,
        enraged = false,
        isDemonGuardian = opts.isDemonGuardian == true,
    }
    _activeBosses[#_activeBosses + 1] = st
    _bossByUnit[boss] = st
    Equipment.watchUnit(boss)

    UnitMarker.attach(boss, {
        overheadFx = [[Abilities\Spells\Other\TalkToMe\TalkToMe.mdl]],
        originFx = [[Abilities\Spells\Other\Doom\DoomTarget.mdl]],
        tint = opts.tint or { 255, 130, 80, 255 },
        label = opts.markerLabel or ("【复仇首领·" .. bossCfg.name .. "】"),
        color = opts.markerColor or { 255, 135, 65 },
        size = 0.025,
        z = 82,
    })

    if type(Bridge.Unit.issueAttackMove) == "function" then
        Bridge.Unit.issueAttackMove(boss, opts.targetX or Config.base.x, opts.targetY or Config.base.y)
    end
    Bridge.Effect.timed([[Units\Demon\Infernal\InfernalBirth.mdx]], x, y, 1.6, 1.5)
    if type(Bridge.Player.pingMinimap) == "function" then
        Bridge.Player.pingMinimap(x, y, 5, 255, 80, 60)
    end
    if opts.broadcast ~= nil then
        Bridge.Player.broadcast(Bridge.Util.colorText(opts.broadcastColor or "ff6644", opts.broadcast), 9)
    end
    return boss
end

---生产建筑被摧毁时触发对应专属 BOSS 进攻（每座建筑仅触发一次）
---@param buildingKey string
---@param x number
---@param y number
local function spawnProductionRetaliationBoss(buildingKey, x, y)
    if Defense.state.isGameOver or _triggeredBuildings[buildingKey] then
        return
    end
    local bossMap = Config.enemyFortress and Config.enemyFortress.buildingBosses
    local cfg = bossMap and bossMap[buildingKey]
    if cfg == nil then
        return
    end
    _triggeredBuildings[buildingKey] = true
    spawnSpecialBoss(cfg, x, y, {
        isDemonGuardian = false,
        targetX = Config.base.x,
        targetY = Config.base.y,
        broadcast = string.format("【亡灵反扑】亡灵产线被毁激怒了深层守卫，%s 从废墟中苏醒并扑向我方基地！", cfg.name),
        broadcastColor = "ff7733",
    })
end

---每秒更新复仇 BOSS 与主城深渊魔王：狂暴/技能/魔神召唤/防卡关兜底
local function updateSpecialBosses()
    -- 兜底检查主城是否跌破 50% 但尚未触发锁血
    if _necropolisPhaseState == "ready" and _necropolis ~= nil and Bridge.Unit.isAlive(_necropolis) then
        local phaseCfg = Config.enemyFortress and Config.enemyFortress.necropolisPhase
        local ratio = (phaseCfg and phaseCfg.hpRatio) or 0.5
        local maxHp = Bridge.Unit.getMaxHp(_necropolis)
        if maxHp > 0 and Bridge.Unit.getHp(_necropolis) <= maxHp * ratio then
            activateNecropolisDemonPhase(nil)
        end
    end

    -- 防卡关兜底：若锁血期间魔神已非存活却未解锁，自动破盾
    if _necropolisPhaseState == "locked" and (_necropolisDemonBoss == nil or not Bridge.Unit.isAlive(_necropolisDemonBoss)) then
        unlockNecropolisShield(false)
    end

    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local keep = {}
    for i = 1, #_activeBosses do
        local st = _activeBosses[i]
        local u = st.unit
        if u ~= nil and Bridge.Unit.isAlive(u) then
            keep[#keep + 1] = st
            local cfg = st.cfg
            local hp = Bridge.Unit.getHp(u)
            local maxHp = Bridge.Unit.getMaxHp(u)
            local ratio = maxHp > 0 and (hp / maxHp) or 1

            -- 50% 血量狂暴；主城护盾恶魔额外召唤地狱火助战
            if not st.enraged and ratio <= 0.50 then
                st.enraged = true
                if type(Bridge.Unit.setBaseDamage) == "function" then
                    Bridge.Unit.setBaseDamage(u, st.baseDamage * 1.35)
                end
                local bx, by = Bridge.Unit.getXY(u)
                Bridge.Effect.floatText("狂暴怒火!", bx, by, { r = 255, g = 75, b = 60, size = 0.025, z = 80 })
                if st.isDemonGuardian then
                    local sumCount = cfg.summonCount or 2
                    local sm = EnemyScaling.getSpawnMult()
                    for k = 1, sumCount do
                        local px, py = Bridge.Util.polarOffset(bx, by, 180, (k - 1) * 180)
                        local inf = Bridge.Unit.create(enemy, "ninf", px, py, 270)
                        if inf ~= nil then
                            Bridge.Unit.setStats(inf, {
                                maxHp = (3400 + st.wave * 700) * sm.hp,
                                damage = (75 + st.wave * 12) * sm.dmg,
                                armor = 6 + math.floor(st.wave / 2) + sm.armor,
                                scale = 1.35,
                            })
                            _units[inf] = 90 + st.wave * 8
                            Equipment.watchUnit(inf)
                            if type(Bridge.Unit.issueAttackMove) == "function" then
                                Bridge.Unit.issueAttackMove(inf, Config.base.x, Config.base.y)
                            end
                        end
                    end
                    Bridge.Player.broadcast(Bridge.Util.colorText("ff4444",
                        string.format("【深渊魔神】%s 陷入狂暴并召唤了地狱火卫士！", cfg.name)), 7)
                end
            end

            -- 技能驱动：英雄走 enemyHeroSkills，非英雄走 customSkill
            if Config.enemyHeroSkills ~= nil and Config.enemyHeroSkills[cfg.id] ~= nil then
                updateEnemyHeroKit(u, cfg.id, st.wave, st.skillCds)
            elseif cfg.customSkill ~= nil then
                st.customCd = math.max(0, (st.customCd or 0) - 1)
                if st.customCd <= 0 then
                    local ux, uy = Bridge.Unit.getXY(u)
                    local target = nearestEnemy(u, enemy, ux, uy, cfg.customSkill.range or 420)
                    if target ~= nil then
                        local tx, ty = Bridge.Unit.getXY(target)
                        castEnemyKitSkill(u, enemy, cfg.customSkill, st.wave, target, tx, ty)
                        st.customCd = cfg.customSkill.cd or 8
                    end
                end
            end
        elseif u ~= nil then
            _bossByUnit[u] = nil
        end
    end
    _activeBosses = keep
end

---每秒推进敌方基地生产进度
local function productionTick()
    if Defense.state.isGameOver then
        destroyNecropolisShieldFx()
        return false
    end

    local wave = Defense.state.currentWave
    if wave <= 0 then
        return
    end

    local prodSpeed = 1.0
    if type(EnemyScaling.getDifficultyConfig) == "function" then
        local dc = EnemyScaling.getDifficultyConfig()
        prodSpeed = (dc ~= nil and dc.prodSpeedMult) or 1.0
    end

    _spawnAccum = _spawnAccum + prodSpeed
    local interval = math.max(4.0, 16.0 - wave * 2.2)
    if _spawnAccum >= interval then
        _spawnAccum = 0
        spawnSquad(wave)
    end

    -- 屠场憎恶线（第 4 波起）：重装地面压制
    _abomAccum = _abomAccum + prodSpeed
    if wave >= 4 then
        local abomInterval = math.max(10.0, 23.0 - wave * 1.8)
        if _abomAccum >= abomInterval then
            _abomAccum = 0
            local sm = EnemyScaling.getSpawnMult()
            releaseSquad(_abattoir, "uabo", wave >= 8 and 2 or 1,
                (1100 + wave * 420) * sm.hp, (30 + wave * 6) * sm.dmg,
                4 + math.floor(wave / 2) + sm.armor, 40 + wave * 4)
        end
    end

    -- 埋骨地冰龙线（第 7 波起）：空中威胁
    _wyrmAccum = _wyrmAccum + prodSpeed
    if wave >= 7 and _wyrmAccum >= 13 then
        _wyrmAccum = 0
        local sm = EnemyScaling.getSpawnMult()
        releaseSquad(_boneyard, "ufro", 1,
            (1100 + wave * 320) * sm.hp, (42 + wave * 5) * sm.dmg,
            3 + math.floor(wave / 3) + sm.armor, 60 + wave * 5)
    end

    if wave ~= _lastHeroWave and HERO_CONFIG[wave] ~= nil then
        _lastHeroWave = wave
        spawnHero(wave)
    end

    -- 祭坛英雄阵亡后重新召唤（保持持续进攻压力）
    if _heroRespawn ~= nil then
        _heroRespawn.accum = _heroRespawn.accum + 1
        if _heroRespawn.accum >= HERO_RESPAWN_DELAY then
            local pending = _heroRespawn
            _heroRespawn = nil
            spawnHeroUnit(pending.cfg, wave, true)
        end
    end

    -- 定期向被卡住的额外进攻单位重发指令（常驻英雄除外，避免破坏守卫行为）
    _reissueAccum = _reissueAccum + 1
    if _reissueAccum >= 8 then
        _reissueAccum = 0
        if type(Bridge.Unit.issueAttackMove) == "function" then
            for u in Bridge.Util.safePairs(_units) do
                if Bridge.Unit.isAlive(u) and _residentByUnit[u] == nil then
                    Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
                end
            end
        end
    end

    updateHeroMechanics()
    updateResidentHeroes()
    updateSpecialBosses()
    updateLaneCrypts()
    updatePortal()
end

---敌方基地单位死亡：建筑被摧毁提示与额外单位赏金
---@param dyingUnit unit
---@param killingUnit unit
local function onEnemyDeath(dyingUnit, killingUnit)
    if Defense.state.isGameOver then
        destroyNecropolisShieldFx()
        return
    end
    if dyingUnit == _necropolis then
        destroyNecropolisShieldFx()
        _necropolis = nil
        Defense.onVictory()
        return
    end

    local bx, by = BASE_BUILD_X, BASE_BUILD_Y
    if dyingUnit ~= nil then
        bx, by = Bridge.Unit.getXY(dyingUnit)
    end

    if dyingUnit == _crypt then
        _crypt = nil
        Bridge.Player.broadcast(Bridge.Util.colorText("66ff66", "【敌方基地】亡灵地穴被摧毁，敌方增援停止！"), 10)
        spawnProductionRetaliationBoss("crypt", bx, by)
        EventBus.emit("ON_ENEMY_BUILDING_DESTROYED", { killer = killingUnit, victim = dyingUnit, key = "crypt", isProduction = true })
    elseif dyingUnit == _altar then
        _altar = nil
        _heroRespawn = nil
        Bridge.Player.broadcast(Bridge.Util.colorText("66ff66", "【敌方基地】亡灵祭坛被摧毁，敌方英雄不再出现！"), 10)
        spawnProductionRetaliationBoss("altar", bx, by)
        EventBus.emit("ON_ENEMY_BUILDING_DESTROYED", { killer = killingUnit, victim = dyingUnit, key = "altar", isProduction = true })
    elseif dyingUnit == _abattoir then
        _abattoir = nil
        Bridge.Player.broadcast(Bridge.Util.colorText("66ff66", "【敌方基地】亡灵屠场被摧毁，憎恶增援停止！"), 10)
        spawnProductionRetaliationBoss("abattoir", bx, by)
        EventBus.emit("ON_ENEMY_BUILDING_DESTROYED", { killer = killingUnit, victim = dyingUnit, key = "abattoir", isProduction = true })
    elseif dyingUnit == _boneyard then
        _boneyard = nil
        Bridge.Player.broadcast(Bridge.Util.colorText("66ff66", "【敌方基地】埋骨地被摧毁，冰龙增援停止！"), 10)
        spawnProductionRetaliationBoss("boneyard", bx, by)
        EventBus.emit("ON_ENEMY_BUILDING_DESTROYED", { killer = killingUnit, victim = dyingUnit, key = "boneyard", isProduction = true })
    elseif dyingUnit == _portal then
        _portal = nil
        Bridge.Player.broadcast(Bridge.Util.colorText("66ff66", "【敌方基地】恶魔传送门被摧毁，深渊入侵终止！"), 10)
        spawnProductionRetaliationBoss("portal", bx, by)
        EventBus.emit("ON_ENEMY_BUILDING_DESTROYED", { killer = killingUnit, victim = dyingUnit, key = "portal", isProduction = true })
    end

    for i = #_laneCrypts, 1, -1 do
        if _laneCrypts[i].unit == dyingUnit then
            local laneIdx = _laneCrypts[i].laneIdx or i
            table.remove(_laneCrypts, i)
            Bridge.Player.broadcast(Bridge.Util.colorText("66ff66",
                "【敌方基地】一路地穴被摧毁，该路增援停止！"), 8)
            spawnProductionRetaliationBoss("lane_" .. laneIdx, bx, by)
            EventBus.emit("ON_ENEMY_BUILDING_DESTROYED", { killer = killingUnit, victim = dyingUnit, key = "lane_" .. laneIdx, isProduction = true })
        end
    end

    for i = 1, #_fortressTowers do
        if _fortressTowers[i] == dyingUnit then
            EventBus.emit("ON_ENEMY_BUILDING_DESTROYED", { killer = killingUnit, victim = dyingUnit, key = "tower_" .. i, isProduction = false })
            break
        end
    end

    -- 特殊 BOSS（产线复仇 BOSS / 主城深渊魔王）独立结算：不进入祭坛复活队列
    local bossState = _bossByUnit[dyingUnit]
    if bossState ~= nil then
        _bossByUnit[dyingUnit] = nil
        local bounty = _units[dyingUnit]
        _units[dyingUnit] = nil
        if bounty ~= nil and killingUnit ~= nil and not Defense.state.isGameOver then
            local owner = Bridge.Player.owner(killingUnit)
            if owner ~= nil and Bridge.Player.isUser(owner) then
                Bridge.Player.addGold(owner, bounty)
                local dx, dy = Bridge.Unit.getXY(dyingUnit)
                Bridge.Effect.floatText("+" .. bounty .. "G", dx, dy, { r = 255, g = 215, b = 40 })
            end
        end
        if dyingUnit == _necropolisDemonBoss or bossState.isDemonGuardian then
            unlockNecropolisShield(true)
        end
        Equipment.dropFromKill(killingUnit, dyingUnit, bossState.cfg.dropKind or "boss")
        if bossState.cfg.grantGoldTalent then
            Talent.grantGoldToAll()
        end
        EventBus.emitUnitKill({
            killer = killingUnit,
            victim = dyingUnit,
            kind = "boss",
            wave = Defense.state.currentWave,
        })
        return
    end

    local heroState = _heroStates[dyingUnit]
    _heroStates[dyingUnit] = nil

    -- 常驻英雄被击杀：掉落+播报，安排复活（不给 BOSS 级金卡结算）
    local wasResident = _residentByUnit[dyingUnit] ~= nil
    if wasResident then
        local cfg = _residentByUnit[dyingUnit]
        _residentByUnit[dyingUnit] = nil
        Equipment.dropFromKill(killingUnit, dyingUnit, "enemyhero")
        Bridge.Player.broadcast(Bridge.Util.colorText("ffaa44",
            string.format("【亡灵要塞】常驻英雄 %s 被击杀，%d 秒后将复活！", cfg.name, math.floor(RESPAWN_DELAY))), 6)
    end

    local bounty = _units[dyingUnit]
    if bounty == nil then
        return
    end
    _units[dyingUnit] = nil

    if killingUnit ~= nil and not Defense.state.isGameOver then
        local owner = Bridge.Player.owner(killingUnit)
        if owner ~= nil and Bridge.Player.isUser(owner) then
            Bridge.Player.addGold(owner, bounty)
            local dx, dy = Bridge.Unit.getXY(dyingUnit)
            Bridge.Effect.floatText("+" .. bounty .. "G", dx, dy, { r = 255, g = 215, b = 40 })
        end
    end

    -- 敌方英雄被击杀可掉落装备；普通增援小概率掉落（常驻英雄已在上方单独结算）
    if Bridge.Unit.isHero(dyingUnit) and not wasResident then
        Equipment.dropFromKill(killingUnit, dyingUnit, "enemyhero")
        -- 击杀敌方英雄按 BOSS 规格奖励金卡三选一
        Talent.grantGoldToAll()
        EventBus.emitUnitKill({ killer = killingUnit, victim = dyingUnit, kind = "boss", wave = Defense.state.currentWave })
        -- 祭坛尚在则一定时间后重新召唤该英雄，保持攻势
        if heroState ~= nil and heroState.kit ~= nil
            and _altar ~= nil and Bridge.Unit.isAlive(_altar) then
            _heroRespawn = {
                cfg = {
                    id = heroState.kit,
                    name = heroState.name or "亡灵英雄",
                    level = heroState.level or 5,
                },
                accum = 0,
            }
            Bridge.Player.broadcast(Bridge.Util.colorText("cc66ff",
                string.format("【敌方英雄】%s 被击退，%d 秒后将在祭坛重新集结！",
                    heroState.name or "亡灵英雄", math.floor(HERO_RESPAWN_DELAY))), 6)
        end
    else
        Equipment.dropFromKill(killingUnit, dyingUnit, "normal")
        EventBus.emitUnitKill({ killer = killingUnit, victim = dyingUnit, kind = "normal", wave = Defense.state.currentWave })
    end
end

---初始化敌方亡灵基地与持续生产
function EnemyBase.init()
    if _inited then
        return
    end
    _inited = true

    buildFortress()

    -- 常驻防守英雄：开局驻守要塞
    for i = 1, #RESIDENT_HEROES do
        local cfg = RESIDENT_HEROES[i]
        _residents[#_residents + 1] = { cfg = cfg, respawnAccum = 0, unit = spawnResident(cfg) }
    end

    EventBus.on("ON_DAMAGE_PRE", onDamagePre)
    EventBus.on("ON_DAMAGE_POST", onDamagePost)
    Bridge.Event.onUnitDeath(onEnemyDeath)
    Bridge.Timer.every(1.0, productionTick)

    Bridge.Log.info("[EnemyBase] 亡灵基地纵深防线已启用（8座要塞塔 + 产线复仇BOSS + 主城50%魔神护盾）")
end

return EnemyBase
