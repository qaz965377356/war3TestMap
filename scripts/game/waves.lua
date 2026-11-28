---进攻波次、刷怪、BOSS 技能与赏金结算模块

local Core = require "core.init"
local Config = require "game.config"
local Defense = require "game.defense"

---@class GameWaves
local Waves = {}

local BOSS_VFX_DOOM = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]]
local BOSS_VFX_STOMP = [[Abilities\Spells\Orc\WarStomp\WarStompCaster.mdx]]

---@type table<unit, { bounty:integer, isBoss:boolean|nil }>
local _activeMonsters = {}
---@type CoreCountdownHandle|nil
local _countdownHandle = nil
---@type CoreTimerHandle|nil
local _spawnTimer = nil
---@type unit|nil
local _bossUnit = nil
local _spawningFinished = false

local startCountdown

---构建单波展平后的出怪队列（按三路轮流分配出生点）
---@param waveCfg table
---@return table[]
local function buildSpawnQueue(waveCfg)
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
                x = lane.x,
                y = lane.y,
            }
        end
    end
    return queue
end

---第5波恐惧魔王 BOSS 周期范围震荡波技能
---@param boss unit
local function startBossSkillLoop(boss)
    local fountainType = Core.Util.s2id(Config.fountain.typeId)
    local interval = Config.bossSkill.interval or 7.0
    local radius = Config.bossSkill.radius or 280
    local damage = Config.bossSkill.damage or 90

    Core.Timer.every(interval, function()
        if Defense.state.isGameOver or _bossUnit ~= boss or not Core.Unit.isAlive(boss) then
            return false
        end

        local bossOwner = Core.jass.GetOwningPlayer(boss)
        local bx, by = Core.Unit.getXY(boss)
        local targets = Core.Unit.enumInRange(bx, by, radius, function(u)
            return Core.Unit.isAlive(u)
                and Core.Unit.isEnemy(u, bossOwner)
                and Core.jass.GetUnitTypeId(u) ~= fountainType
        end)

        if #targets > 0 then
            Core.Effect.timed(BOSS_VFX_DOOM, bx, by, 1.2, 1.4)
            Core.Effect.timed(BOSS_VFX_STOMP, bx, by, 1.0, 1.2)
            Core.Effect.floatText("暗影震荡!", bx, by, { r = 220, g = 80, b = 255, size = 0.025 })
            for i = 1, #targets do
                Core.Unit.damage(boss, targets[i], damage, true)
            end
        end
    end)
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
        Core.Player.forEachUser(function(p)
            Core.Player.addGold(p, bonus)
        end)
    end

    Core.Player.broadcast(
        Core.Util.colorText("33ccff", string.format("【清波奖励】已击退第 %d 波，全员获得 %d 金币！", waveIdx, bonus)),
        6
    )

    if waveIdx >= st.totalWaves then
        Defense.onVictory()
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
    Defense.refreshBoard()

    Core.Player.broadcast(
        Core.Util.colorText("ffaa00", string.format("【进攻开始】%s 来袭！", waveCfg.name)),
        6
    )
    for i = 1, #Config.spawnPoints do
        local pt = Config.spawnPoints[i]
        Core.Player.pingMinimap(pt.x, pt.y, 4, 255, 160, 40)
    end

    local queue = buildSpawnQueue(waveCfg)
    local total = #queue
    local cursor = 0
    local enemy = Core.Player.get(Config.enemyPlayerIndex)

    Core.Log.info("[Waves] 开始刷出第", waveIdx, "波, 数量=", total)

    if total == 0 then
        _spawningFinished = true
        checkWaveClear()
        return
    end

    _spawnTimer = Core.Timer.every(Config.spawnInterval, function()
        if Defense.state.isGameOver then
            _spawnTimer = nil
            return false
        end

        cursor = cursor + 1
        local item = queue[cursor]
        if item ~= nil then
            local u = Core.Unit.create(enemy, item.typeId, item.x, item.y, 270)
            if u ~= nil then
                Core.Unit.setStats(u, {
                    maxHp = item.hp,
                    damage = item.damage,
                    armor = item.armor,
                    scale = item.scale,
                })
                _activeMonsters[u] = {
                    bounty = item.bounty,
                    isBoss = item.isBoss,
                }
                Defense.state.aliveMonsters = Defense.state.aliveMonsters + 1
                Core.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
                if item.isBoss then
                    _bossUnit = u
                    startBossSkillLoop(u)
                    Core.Log.info(
                        "[Waves] BOSS属性生效校验 HP=",
                        Core.Unit.getHp(u),
                        "/",
                        Core.Unit.getMaxHp(u),
                        "Armor=",
                        Core.Unit.getArmor(u)
                    )
                    Core.Player.broadcast(
                        Core.Util.colorText("ff33cc", "【BOSS登场】恐惧魔王已经现身！注意走位躲避暗影震荡！"),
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
    Core.Log.info("[Waves] 开始第", waveIdx, "波倒计时, 秒数=", seconds)

    _countdownHandle = Core.Timer.countdown(seconds, title, function()
        _countdownHandle = nil
        spawnWave(waveIdx)
    end)
end

---处理波次怪物死亡：发放赏金并检测清波
---@param dyingUnit unit
---@param killingUnit unit
local function onUnitDeath(dyingUnit, killingUnit)
    local info = _activeMonsters[dyingUnit]
    if info == nil then
        return
    end

    _activeMonsters[dyingUnit] = nil
    if _bossUnit == dyingUnit then
        _bossUnit = nil
    end

    Defense.state.aliveMonsters = math.max(0, Defense.state.aliveMonsters - 1)
    Defense.state.totalKills = Defense.state.totalKills + 1

    if killingUnit ~= nil and not Defense.state.isGameOver then
        local killerOwner = Core.jass.GetOwningPlayer(killingUnit)
        if killerOwner ~= nil and Core.jass.GetPlayerController(killerOwner) == Core.jass.MAP_CONTROL_USER then
            Core.Player.addGold(killerOwner, info.bounty)
            local dx, dy = Core.Unit.getXY(dyingUnit)
            Core.Effect.floatText("+" .. info.bounty .. "G", dx, dy, { r = 255, g = 215, b = 40 })
        end
    end

    checkWaveClear()
end

---定期向未推进的存活怪物重发进攻基地指令
local function reissueMonsterOrders()
    if Defense.state.isGameOver then
        return false
    end
    for u in Core.Util.safePairs(_activeMonsters) do
        if Core.Unit.isAlive(u) then
            Core.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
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
    Core.Event.onUnitDeath(onUnitDeath)
    Core.Timer.every(Config.reissueInterval, reissueMonsterOrders)
    startCountdown(1, Config.prepareFirstWave)
end

return Waves
