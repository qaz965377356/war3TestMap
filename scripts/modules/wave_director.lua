---进攻波次、刷怪、精英词缀、BOSS 技能与赏金结算模块
---精英部队随机获得 狂暴/迅捷/坚韧 词缀，击杀必掉装备；BOSS 技能由波次配置驱动

local Bridge = require "bridge.engine_bridge"
local Config = require "config.init"
local Defense = require "modules.defense"
local Equipment = require "modules.equip_system"
local EnemyScaling = require "modules.enemy_scaling"
local Damage = require "core.damage_pipeline"
local Talent = require "modules.talent_system"

---@class GameWaves
local Waves = {}

local BOSS_VFX_DOOM = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]]
local BOSS_VFX_STOMP = [[Abilities\Spells\Orc\WarStomp\WarStompCaster.mdx]]
local ELITE_VFX_WAVE = [[Abilities\Spells\Orc\Shockwave\ShockwaveMissile.mdx]]

-- 精英词缀定义（每波随机抽取一种作用于全部精英）
local ELITE_AFFIXES = {
    {
        key = "furious",
        name = "狂暴",
        dmgMul = 1.25,
        aoe = true,
        color = "ff4444",
    },
    {
        key = "swift",
        name = "迅捷",
        spdMul = 1.35,
        color = "66ddff",
    },
    {
        key = "tough",
        name = "坚韧",
        hpMul = 1.3,
        armorBonus = 3,
        color = "ffcc44",
    },
}

---@type table<unit, { bounty:integer, isBoss:boolean|nil, elite:boolean|nil, wave:integer }>
local _activeMonsters = {}
---@type table<unit, { damage:number, aoe:boolean, tick:integer }> 精英单位 -> AoE 行为状态
local _eliteUnits = {}
---@type CoreCountdownHandle|nil
local _countdownHandle = nil
---@type CoreTimerHandle|nil
local _spawnTimer = nil
---@type unit|nil
local _bossUnit = nil
local _spawningFinished = false
---@type table|nil 当前波精英词缀
local _waveAffix = nil

local startCountdown

---构建单波展平后的出怪队列（按三路轮流分配出生点）
---@param waveCfg table
---@param waveIdx integer
---@return table[]
local function buildSpawnQueue(waveCfg, waveIdx)
    local queue = {}
    local laneCount = #Config.spawnPoints
    local idx = 0
    for g = 1, #waveCfg.groups do
        local grp = waveCfg.groups[g]
        for _ = 1, grp.count do
            idx = idx + 1
            local lane = Config.spawnPoints[((idx - 1) % laneCount) + 1]
            queue[idx] = {
                typeId = grp.typeId,
                hp = grp.hp,
                damage = grp.damage,
                armor = grp.armor,
                bounty = grp.bounty,
                scale = grp.scale,
                isBoss = grp.isBoss,
                elite = grp.elite,
                bossCfg = grp.bossCfg,
                wave = waveIdx,
                x = lane.x,
                y = lane.y,
            }
        end
    end
    return queue
end

---BOSS 召唤援军并计入本波清场统计
---@param boss unit
---@param summon table { typeId, count, hp, damage }
local function summonBossMinions(boss, summon)
    local owner = Bridge.Player.owner(boss)
    local bx, by = Bridge.Unit.getXY(boss)
    local waveIdx = Defense.state.currentWave
    local sm = EnemyScaling.getSpawnMult()
    for i = 1, summon.count do
        local deg = ((i - 1) / summon.count) * 360
        local px, py = Bridge.Util.polarOffset(bx, by, 200, deg)
        local u = Bridge.Unit.create(owner, summon.typeId, px, py, 270)
        if u ~= nil then
            Bridge.Unit.setStats(u, { maxHp = summon.hp * sm.hp, damage = summon.damage * sm.dmg, armor = 4 + sm.armor })
            _activeMonsters[u] = { bounty = 15, wave = waveIdx }
            Defense.state.aliveMonsters = Defense.state.aliveMonsters + 1
            Equipment.watchUnit(u)
            Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
        end
    end
    Bridge.Effect.timed(BOSS_VFX_DOOM, bx, by, 1.2, 1.5)
end

---BOSS 周期技能循环：范围震荡 + 70%/40% 召唤援军 + 半血狂暴（参数由波次配置驱动）
---@param boss unit
---@param cfg table bossCfg 或 Config.bossSkill
local function startBossSkillLoop(boss, cfg)
    local fountainType = Bridge.Util.s2id(Config.fountain.typeId)
    local interval = cfg.interval or 7.0
    local radius = cfg.radius or 280
    local baseDamage = cfg.damage or 90
    local summon1 = cfg.summon1
    local summon2 = cfg.summon2
    local enrageRatio = cfg.enrageRatio or 0.5
    local enrageMul = cfg.enrageMul or 1.6
    local summoned70 = false
    local summoned40 = false
    local enraged = false

    Bridge.Timer.every(interval, function()
        if Defense.state.isGameOver or _bossUnit ~= boss or not Bridge.Unit.isAlive(boss) then
            return false
        end

        local bossOwner = Bridge.Player.owner(boss)
        local bx, by = Bridge.Unit.getXY(boss)
        local hp = Bridge.Unit.getHp(boss)
        local maxHp = Bridge.Unit.getMaxHp(boss)
        local ratio = maxHp > 0 and (hp / maxHp) or 1

        -- 70% / 40% 血量召唤援军
        if not summoned70 and summon1 ~= nil and ratio <= 0.7 then
            summoned70 = true
            summonBossMinions(boss, summon1)
            Bridge.Player.broadcast(Bridge.Util.colorText("ff9933",
                string.format("【BOSS召唤】%s 召唤了 %d 只 %s援军！", Bridge.Unit.name(boss), summon1.count, "亡灵")), 6)
        end
        if not summoned40 and summon2 ~= nil and ratio <= 0.4 then
            summoned40 = true
            summonBossMinions(boss, summon2)
            Bridge.Player.broadcast(Bridge.Util.colorText("ff9933",
                string.format("【BOSS召唤】%s 召唤了 %d 只 %s援军！", Bridge.Unit.name(boss), summon2.count, "恶魔")), 6)
        end

        -- 半血狂暴，震荡伤害提升
        if not enraged and ratio <= enrageRatio then
            enraged = true
            Bridge.Effect.timed(BOSS_VFX_STOMP, bx, by, 1.2, 2.0)
            Bridge.Player.broadcast(Bridge.Util.colorText("ff33cc",
                string.format("【BOSS狂暴】%s 陷入狂暴，暗影震荡伤害大幅提升！", Bridge.Unit.name(boss))), 8)
        end

        local targets = Bridge.Unit.enumInRange(bx, by, radius, function(u)
            return Bridge.Unit.isAlive(u)
                and Bridge.Unit.isEnemy(u, bossOwner)
                and Bridge.Unit.typeId(u) ~= fountainType
        end)

        if #targets > 0 then
            Bridge.Effect.timed(BOSS_VFX_DOOM, bx, by, 1.2, 1.4)
            Bridge.Effect.timed(BOSS_VFX_STOMP, bx, by, 1.0, 1.2)
            Bridge.Effect.floatText("暗影震荡!", bx, by, { r = 220, g = 80, b = 255, size = 0.025 })
            local dmg = baseDamage * (enraged and enrageMul or 1.0)
            for i = 1, #targets do
                Damage.fire { source = boss, target = targets[i], amount = dmg, type = Damage.TYPE_MAGIC }
            end
        end
    end)
end

---应用精英词缀到单位（体型、染色、词缀加成）
---@param u unit
---@param item table 出怪队列项
---@param affix table
local function applyElite(u, item, affix)
    local maxHp = Bridge.Unit.getMaxHp(u)
    if affix.hpMul ~= nil then
        Bridge.Unit.setMaxHp(u, maxHp * affix.hpMul, true)
    end
    local damage = item.damage
    if affix.dmgMul ~= nil then
        damage = damage * affix.dmgMul
        Bridge.Unit.setBaseDamage(u, damage)
    end
    if affix.armorBonus ~= nil then
        Bridge.Unit.addArmor(u, affix.armorBonus)
    end
    if affix.spdMul ~= nil then
        local spd = Bridge.Unit.getMoveSpeed(u) or 270
        Bridge.Unit.setMoveSpeed(u, math.min(522, spd * affix.spdMul))
    end
    Bridge.Unit.setScale(u, item.scale * 1.18, item.scale * 1.18, item.scale * 1.18)
    pcall(Bridge.Unit.setColor, u, Bridge.CONST.PLAYER_COLOR_RED)

    _eliteUnits[u] = {
        damage = damage,
        aoe = affix.aoe == true,
        tick = math.random(0, 5),
    }
end

---精英共享行为循环：狂暴精英每 6 秒释放一次震荡波
local function eliteTick()
    if Defense.state.isGameOver then
        return false
    end
    for u, st in Bridge.Util.safePairs(_eliteUnits) do
        if not Bridge.Unit.isAlive(u) then
            _eliteUnits[u] = nil
        else
            st.tick = st.tick + 1
            if st.aoe and st.tick % 6 == 0 then
                local owner = Bridge.Player.owner(u)
                local ux, uy = Bridge.Unit.getXY(u)
                local targets = Bridge.Unit.enumInRange(ux, uy, 320, function(t)
                    return Bridge.Unit.isAlive(t)
                        and Bridge.Unit.isEnemy(t, owner)
                        and not Bridge.Unit.isStructure(t)
                end)
                if #targets > 0 then
                    Bridge.Effect.timed(BOSS_VFX_STOMP, ux, uy, 1.0, 1.3)
                    Bridge.Effect.timed(ELITE_VFX_WAVE, ux, uy, 0.9, 1.2)
                    Bridge.Effect.floatText("精英震荡!", ux, uy, { r = 255, g = 90, b = 60, size = 0.022 })
                    for i = 1, #targets do
                        Damage.fire { source = u, target = targets[i], amount = st.damage * 1.6, type = Damage.TYPE_MAGIC }
                    end
                end
            end
        end
    end
end

---检查当前波次是否全部清空
local function checkWaveClear()
    local st = Defense.state
    if st.isGameOver or not _spawningFinished or st.aliveMonsters > 0 then
        return
    end

    local waveIdx = st.currentWave
    local waveCfg = Config.waves[waveIdx]
    local bonus = waveCfg and waveCfg.clearBonus or 0

    if bonus > 0 then
        Bridge.Player.forEachUser(function(p)
            Bridge.Player.addGold(p, bonus)
        end)
    end

    Bridge.Player.broadcast(
        Bridge.Util.colorText("33ccff", string.format("【清波奖励】已击退第 %d 波，全员获得 %d 金币！", waveIdx, bonus)),
        6
    )

    -- 清波三选一：全员额外获得一次天赋选择（15% 紫卡）
    Talent.grantWavePicks()

    if waveIdx >= st.totalWaves then
        st.wavePhase = "波次结束"
        Defense.refreshBoard()
        Bridge.Player.broadcast(
            Bridge.Util.colorText("ffcc00",
                string.format("【波次结束】%d 波进攻已全部击退！摧毁地图上方亡灵主城即可获胜！", st.totalWaves)),
            12
        )
    else
        startCountdown(waveIdx + 1, Config.prepareNextWave)
    end
end

---开始指定波次的刷怪流程
---@param waveIdx integer
local function spawnWave(waveIdx)
    if Defense.state.isGameOver then
        return
    end

    local waveCfg = Config.waves[waveIdx]
    if waveCfg == nil then
        return
    end

    Defense.state.currentWave = waveIdx
    Defense.state.wavePhase = "进攻中"
    _spawningFinished = false
    _waveAffix = nil
    Defense.refreshBoard()

    Bridge.Player.broadcast(
        Bridge.Util.colorText("ffaa00", string.format("【进攻开始】%s 来袭！", waveCfg.name)),
        6
    )
    for i = 1, #Config.spawnPoints do
        local pt = Config.spawnPoints[i]
        Bridge.Player.pingMinimap(pt.x, pt.y, 4, 255, 160, 40)
    end

    -- 有精英时随机抽取本波词缀并播报
    local hasElite = false
    for g = 1, #waveCfg.groups do
        if waveCfg.groups[g].elite then
            hasElite = true
            break
        end
    end
    if hasElite then
        _waveAffix = ELITE_AFFIXES[math.random(#ELITE_AFFIXES)]
        Bridge.Player.broadcast(Bridge.Util.colorText(_waveAffix.color,
            string.format("【精英来袭】本波出现「%s」精英部队！击杀精英大概率掉落装备！", _waveAffix.name)), 7)
    end

    local queue = buildSpawnQueue(waveCfg, waveIdx)
    local total = #queue
    local cursor = 0
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local sm = EnemyScaling.getSpawnMult()

    Bridge.Log.info("[Waves] 开始刷出第", waveIdx, "波, 数量=", total, "词缀=", _waveAffix ~= nil and _waveAffix.key or "无")

    if total == 0 then
        _spawningFinished = true
        checkWaveClear()
        return
    end

    _spawnTimer = Bridge.Timer.every(Config.spawnInterval, function()
        if Defense.state.isGameOver then
            _spawnTimer = nil
            return false
        end

        cursor = cursor + 1
        local item = queue[cursor]
        if item ~= nil then
            local u = Bridge.Unit.create(enemy, item.typeId, item.x, item.y, 270)
            if u ~= nil then
                Bridge.Unit.setStats(u, {
                    maxHp = item.hp * sm.hp,
                    damage = item.damage * sm.dmg,
                    armor = item.armor + sm.armor,
                    scale = item.scale,
                })
                _activeMonsters[u] = {
                    bounty = item.bounty,
                    isBoss = item.isBoss,
                    elite = item.elite,
                    wave = item.wave,
                }
                Defense.state.aliveMonsters = Defense.state.aliveMonsters + 1
                Equipment.watchUnit(u)
                if item.elite and _waveAffix ~= nil then
                    applyElite(u, item, _waveAffix)
                end
                Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
                if item.isBoss then
                    _bossUnit = u
                    startBossSkillLoop(u, item.bossCfg or Config.bossSkill)
                    Bridge.Log.info(
                        "[Waves] BOSS属性生效校验 HP=",
                        Bridge.Unit.getHp(u),
                        "/",
                        Bridge.Unit.getMaxHp(u),
                        "Armor=",
                        Bridge.Unit.getArmor(u)
                    )
                    Bridge.Player.broadcast(
                        Bridge.Util.colorText("ff33cc",
                            string.format("【BOSS登场】%s 现身！注意走位躲避暗影震荡！", Bridge.Unit.name(u))),
                        7
                    )
                end
            end
        end

        if cursor >= total then
            _spawningFinished = true
            _spawnTimer = nil
            checkWaveClear()
            return false
        end
    end)
end

---开启波次倒计时
---@param waveIdx integer 下一波编号
---@param seconds number 倒计时秒数
startCountdown = function(waveIdx, seconds)
    if Defense.state.isGameOver then
        return
    end
    Defense.state.wavePhase = "准备中"
    Defense.refreshBoard()

    local title = string.format("第 %d 波倒计时", waveIdx)
    Bridge.Log.info("[Waves] 开始第", waveIdx, "波倒计时, 秒数=", seconds)

    _countdownHandle = Bridge.Timer.countdown(seconds, title, function()
        _countdownHandle = nil
        spawnWave(waveIdx)
    end)

    -- 通知随机事件模块：准备阶段开启
    Bridge.Event.emit("wave.countdown", waveIdx, seconds)
end

---处理波次怪物死亡：发放赏金、装备掉落并检测清波
---@param dyingUnit unit
---@param killingUnit unit
local function onUnitDeath(dyingUnit, killingUnit)
    local info = _activeMonsters[dyingUnit]
    if info == nil then
        return
    end

    _activeMonsters[dyingUnit] = nil
    _eliteUnits[dyingUnit] = nil
    if _bossUnit == dyingUnit then
        _bossUnit = nil
    end

    Defense.state.aliveMonsters = math.max(0, Defense.state.aliveMonsters - 1)
    Defense.state.totalKills = Defense.state.totalKills + 1

    if killingUnit ~= nil and not Defense.state.isGameOver then
        local killerOwner = Bridge.Player.owner(killingUnit)
        if killerOwner ~= nil and Bridge.Player.isUser(killerOwner) then
            Bridge.Player.addGold(killerOwner, info.bounty)
            local dx, dy = Bridge.Unit.getXY(dyingUnit)
            Bridge.Effect.floatText("+" .. info.bounty .. "G", dx, dy, { r = 255, g = 215, b = 40 })
        end
    end

    -- 装备掉落：BOSS/精英/普通分层概率
    local dropKind = "normal"
    if info.isBoss then
        dropKind = (info.wave ~= nil and info.wave >= Defense.state.totalWaves) and "finalboss" or "boss"
    elseif info.elite then
        dropKind = "elite"
    end
    Equipment.dropFromKill(killingUnit, dyingUnit, dropKind)

    -- 击杀 BOSS：全员获得金卡三选一
    if info.isBoss then
        Talent.grantGoldToAll()
    end

    -- 悬赏击杀事件
    Bridge.Event.emit("enemy.killed", dropKind)

    checkWaveClear()
end

---定期向未推进的存活怪物重发进攻基地指令
local function reissueMonsterOrders()
    if Defense.state.isGameOver then
        return false
    end
    for u in Bridge.Util.safePairs(_activeMonsters) do
        if Bridge.Unit.isAlive(u) then
            Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
        else
            if _bossUnit == u then
                _bossUnit = nil
            end
            _activeMonsters[u] = nil
        end
    end
end

---查询当前是否处于波次准备倒计时阶段
---@return boolean
function Waves.isCountingDown()
    return not Defense.state.isGameOver and _countdownHandle ~= nil
end

---跳过当前倒计时立即出怪
---@return boolean 是否成功跳过
function Waves.skipCountdown()
    if Defense.state.isGameOver or _countdownHandle == nil then
        return false
    end
    local handle = _countdownHandle
    _countdownHandle = nil
    handle.finishNow()
    return true
end

---启动波次系统
function Waves.start()
    Bridge.Event.onUnitDeath(onUnitDeath)
    Bridge.Timer.every(Config.reissueInterval, reissueMonsterOrders)
    Bridge.Timer.every(1.0, eliteTick)
    startCountdown(1, Config.prepareFirstWave)
end

return Waves
