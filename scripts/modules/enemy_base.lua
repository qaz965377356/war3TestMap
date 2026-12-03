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

-- 常驻防守英雄（偏弱，驻守要塞；被击杀后 RESPAWN_DELAY 秒复活）
local RESPAWN_DELAY = 40.0
local GUARD_RADIUS = 1300    -- 常驻英雄警戒半径（以驻点为圆心）
local GUARD_LEASH = 450      -- 离驻点超过该距离且无敌情时返回驻点
local RESIDENT_HEROES = {
    { id = "Ucrl", name = "守墓·石卫", level = 5, offsetX = -250, offsetY = -350,
      maxHp = 2400, damage = 62, armor = 7, moveSpeed = 280, bounty = 200 },
    { id = "Udea", name = "巡魂·暗骑", level = 5, offsetX = 250, offsetY = -350,
      maxHp = 2200, damage = 68, armor = 6, moveSpeed = 300, bounty = 200 },
}

-- 三条进攻路的地穴（定时产出当前波次部队，仿照我方 AI 兵营）
local LANE_CRYPTS = {
    { x = -2450, y = 1850 },
    { x = 0,     y = 2050 },
    { x = 2450,  y = 1850 },
}
local LANE_UNIT_CAP = 40      -- 路上存活敌兵上限（防止堆积卡死）

-- 恶魔传送门（主城后方，第 3 波起传送少量强力恶魔）
local PORTAL_X = 0
local PORTAL_Y = 2880
local PORTAL_WAVE = 3
local PORTAL_INTERVAL = 24.0
local PORTAL_DEMON_CAP = 3    -- 同时存活的恶魔上限（强而少）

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

---建立上方亡灵要塞
local function buildFortress()
    _necropolis = createBuilding("unpl", BASE_BUILD_X, BASE_BUILD_Y + 220, 6500, 9)
    _crypt = createBuilding("usep", BASE_BUILD_X - 450, BASE_BUILD_Y, 3800, 6)
    _altar = createBuilding("uaod", BASE_BUILD_X + 450, BASE_BUILD_Y, 3200, 5)
    _abattoir = createBuilding("uslh", BASE_BUILD_X - 950, BASE_BUILD_Y, 2600, 5) -- 屠场（憎恶线）
    _boneyard = createBuilding("ubon", BASE_BUILD_X + 950, BASE_BUILD_Y, 2600, 5) -- 埋骨地（冰龙线）
    _portal = createBuilding("ndke", PORTAL_X, PORTAL_Y, 4200, 8) -- 恶魔传送门（主城后方）
    createBuilding("uzg1", BASE_BUILD_X - 950, BASE_BUILD_Y + 280, 1600, 6, 55)
    createBuilding("uzg1", BASE_BUILD_X + 950, BASE_BUILD_Y + 280, 1600, 6, 55)

    for i = 1, #LANE_CRYPTS do
        local cfg = LANE_CRYPTS[i]
        _laneCrypts[#_laneCrypts + 1] = {
            unit = createBuilding("usep", cfg.x, cfg.y, 3600, 6),
            accum = 0,
        }
    end

    Bridge.Log.info("[EnemyBase] 亡灵要塞已建立（主城/祭坛/屠场/埋骨地/传送门/三路地穴）")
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
    local count = 3 + math.floor((wave - 1) / 2)
    local typeId = "ugho"
    if wave >= 4 then
        typeId = "uabo"
    elseif wave >= 3 then
        typeId = "ucry"
    end

    local maxHp = (520 + wave * 260) * EnemyScaling.getSpawnMult().hp
    local damage = (24 + wave * 11) * EnemyScaling.getSpawnMult().dmg
    local armor = 3 + wave + EnemyScaling.getSpawnMult().armor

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

---从祭坛召唤敌方英雄
---@param wave integer
local function spawnHero(wave)
    local cfg = HERO_CONFIG[wave]
    if cfg == nil or _altar == nil or not Bridge.Unit.isAlive(_altar) then
        return
    end

    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local ax, ay = Bridge.Unit.getXY(_altar)
    local hero = Bridge.Unit.create(enemy, cfg.id, ax, ay - 170, 270)
    if hero == nil then
        return
    end

    pcall(Bridge.Hero.setLevel, hero, cfg.level, true)
    local sm = EnemyScaling.getSpawnMult()
    local heroDamage = (130 + wave * 42) * sm.dmg
    Bridge.Unit.setStats(hero, {
        maxHp = (2600 + wave * 1000) * sm.hp,
        maxMana = 400 + wave * 100,
        damage = heroDamage,
        armor = 7 + wave + sm.armor,
        moveSpeed = 300,
    })
    _units[hero] = 250
    Equipment.watchUnit(hero)
    _heroStates[hero] = {
        wave = wave,
        skillAccum = 0,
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
    Bridge.Player.broadcast(
        Bridge.Util.colorText("cc66ff", string.format("【敌方英雄】%s 从亡灵祭坛杀出，正向基地推进！", cfg.name)),
        8
    )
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
            Bridge.Unit.setStats(u, { maxHp = 750 * sm.hp, damage = 30 * sm.dmg, armor = 4 + sm.armor })
            _units[u] = 12
            Equipment.watchUnit(u)
            Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
        end
    end
    Bridge.Effect.timed(VFX_SPAWN, hx, hy, 1.2, 1.3)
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
    local interval = math.max(7.0, 16.0 - wave * 1.2)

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
                local count = 2 + (group.count ~= nil and group.count >= 12 and 1 or 0)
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
            maxHp = (2400 + wave * 500) * sm.hp,
            damage = (65 + wave * 12) * sm.dmg,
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

---常驻英雄每秒逻辑：死亡复活 / 警戒交战 / 越界归位
local function updateResidentHeroes()
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    for index = 1, #_residents do
        local st = _residents[index]
        local cfg = st.cfg
        if st.unit == nil or not Bridge.Unit.isAlive(st.unit) then
            -- 死亡复活计时
            st.respawnAccum = st.respawnAccum + 1
            if st.respawnAccum >= RESPAWN_DELAY then
                st.respawnAccum = 0
                st.unit = spawnResident(cfg) or st.unit
                Bridge.Player.broadcast(Bridge.Util.colorText("cc66ff",
                    string.format("【亡灵要塞】常驻英雄 %s 已在要塞复活！", cfg.name)), 6)
            end
        else
            -- 警戒：驻点附近出现玩家单位则优先交战
            local px = BASE_BUILD_X + cfg.offsetX
            local py = BASE_BUILD_Y + cfg.offsetY
            local intruders = Bridge.Unit.enumInRange(px, py, GUARD_RADIUS, function(u)
                return Bridge.Unit.isAlive(u)
                    and not Bridge.Unit.isStructure(u)
                    and Bridge.Unit.isEnemy(u, enemy)
            end)
            if #intruders > 0 then
                Bridge.Unit.issueAttackTarget(st.unit, intruders[1])
            else
                -- 无敌情且离驻点过远时归位
                local hx, hy = Bridge.Unit.getXY(st.unit)
                if Bridge.Util.distance(hx, hy, px, py) > GUARD_LEASH then
                    Bridge.Unit.issueMove(st.unit, px, py)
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
                local targets = Bridge.Unit.enumInRange(hx, hy, 380, function(u)
                    return Bridge.Unit.isAlive(u)
                        and Bridge.Unit.isEnemy(u, enemy)
                        and not Bridge.Unit.isStructure(u)
                end)
                if #targets > 0 then
                    Bridge.Effect.timed(VFX_SPAWN, hx, hy, 1.0, 1.5)
                    Bridge.Effect.floatText("暗影冲击!", hx, hy, { r = 200, g = 80, b = 255, size = 0.024 })
                    local dmg = 90 + st.wave * 28
                    for i = 1, #targets do
                        Damage.fire { source = hero, target = targets[i], amount = dmg, type = Damage.TYPE_MAGIC }
                    end
                end
            end

            local hp = Bridge.Unit.getHp(hero)
            local maxHp = Bridge.Unit.getMaxHp(hero)
            local ratio = maxHp > 0 and (hp / maxHp) or 1

            -- 50% 血量召唤食尸鬼
            if not st.summoned and ratio <= 0.5 then
                st.summoned = true
                summonHeroMinions(hero, 6)
                Bridge.Player.broadcast(Bridge.Util.colorText("cc66ff", "【敌方英雄】召唤了 6 只食尸鬼助战！"), 6)
            end

            -- 25% 血量狂暴
            if not st.enraged and ratio <= 0.25 then
                st.enraged = true
                Bridge.Unit.setBaseDamage(hero, st.baseDamage * 1.4)
                Bridge.Player.broadcast(Bridge.Util.colorText("ff3366", "【敌方英雄】陷入狂暴，攻击力大幅提升！"), 6)
            end
        end
    end
end

---每秒推进敌方基地生产进度
local function productionTick()
    if Defense.state.isGameOver then
        return false
    end

    local wave = Defense.state.currentWave
    if wave <= 0 then
        return
    end

    _spawnAccum = _spawnAccum + 1
    local interval = math.max(6.0, 18.0 - wave * 2.2)
    if _spawnAccum >= interval then
        _spawnAccum = 0
        spawnSquad(wave)
    end

    -- 屠场憎恶线（第 4 波起）：重装地面压制
    _abomAccum = _abomAccum + 1
    if wave >= 4 then
        local abomInterval = math.max(12.0, 26.0 - wave * 1.8)
        if _abomAccum >= abomInterval then
            _abomAccum = 0
            local sm = EnemyScaling.getSpawnMult()
            releaseSquad(_abattoir, "uabo", wave >= 8 and 2 or 1,
                (1000 + wave * 180) * sm.hp, (32 + wave * 7) * sm.dmg,
                4 + math.floor(wave / 2) + sm.armor, 40 + wave * 4)
        end
    end

    -- 埋骨地冰龙线（第 7 波起）：空中威胁
    _wyrmAccum = _wyrmAccum + 1
    if wave >= 7 and _wyrmAccum >= 16 then
        _wyrmAccum = 0
        local sm = EnemyScaling.getSpawnMult()
        releaseSquad(_boneyard, "ufro", 1,
            (900 + wave * 120) * sm.hp, (40 + wave * 6) * sm.dmg,
            3 + math.floor(wave / 3) + sm.armor, 60 + wave * 5)
    end

    if wave ~= _lastHeroWave and HERO_CONFIG[wave] ~= nil then
        _lastHeroWave = wave
        spawnHero(wave)
    end

    -- 定期向被卡住的额外进攻单位重发指令（常驻英雄除外，避免破坏守卫行为）
    _reissueAccum = _reissueAccum + 1
    if _reissueAccum >= 8 then
        _reissueAccum = 0
        for u in Bridge.Util.safePairs(_units) do
            if Bridge.Unit.isAlive(u) and _residentByUnit[u] == nil then
                Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
            end
        end
    end

    updateHeroMechanics()
    updateResidentHeroes()
    updateLaneCrypts()
    updatePortal()
end

---敌方基地单位死亡：建筑被摧毁提示与额外单位赏金
---@param dyingUnit unit
---@param killingUnit unit
local function onEnemyDeath(dyingUnit, killingUnit)
    if Defense.state.isGameOver then return end
    if dyingUnit == _necropolis then
        _necropolis = nil
        Defense.onVictory()
        return
    end

    if dyingUnit == _crypt then
        _crypt = nil
        Bridge.Player.broadcast(Bridge.Util.colorText("66ff66", "【敌方基地】亡灵地穴被摧毁，敌方增援停止！"), 10)
    elseif dyingUnit == _altar then
        _altar = nil
        Bridge.Player.broadcast(Bridge.Util.colorText("66ff66", "【敌方基地】亡灵祭坛被摧毁，敌方英雄不再出现！"), 10)
    elseif dyingUnit == _abattoir then
        _abattoir = nil
        Bridge.Player.broadcast(Bridge.Util.colorText("66ff66", "【敌方基地】亡灵屠场被摧毁，憎恶增援停止！"), 10)
    elseif dyingUnit == _boneyard then
        _boneyard = nil
        Bridge.Player.broadcast(Bridge.Util.colorText("66ff66", "【敌方基地】埋骨地被摧毁，冰龙增援停止！"), 10)
    elseif dyingUnit == _portal then
        _portal = nil
        Bridge.Player.broadcast(Bridge.Util.colorText("66ff66", "【敌方基地】恶魔传送门被摧毁，深渊入侵终止！"), 10)
    end

    for i = #_laneCrypts, 1, -1 do
        if _laneCrypts[i].unit == dyingUnit then
            table.remove(_laneCrypts, i)
            Bridge.Player.broadcast(Bridge.Util.colorText("66ff66",
                "【敌方基地】一路地穴被摧毁，该路增援停止！"), 8)
        end
    end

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

    Bridge.Event.onUnitDeath(onEnemyDeath)
    Bridge.Timer.every(1.0, productionTick)

    Bridge.Log.info("[EnemyBase] 亡灵基地持续造兵已启用（地穴/屠场/埋骨地三线 + 双常驻英雄）")
end

return EnemyBase
