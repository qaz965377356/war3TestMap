---防守基地与全局状态模块
---负责视野、玩家同盟、基地/箭塔/泉水创建、受击警报、胜负判定与多面板刷新

local Bridge = require "bridge.engine_bridge"
local Config = require "config.init"
local Match = require "core.match_state"
local EventBus = require "core.event_bus"

---@class GameDefense
local Defense = {}

---全局对局状态
Defense.state = {
    baseUnit = nil,
    fountainUnit = nil,
    isGameOver = false,
    currentWave = 0,
    totalWaves = #Config.waves,
    wavePhase = "准备中",
    aliveMonsters = 0,
    totalKills = 0,
    board = nil,
    bestPowerScore = 0,
    bestPowerName = "-",
    playerBuiltTowers = {},
    playerUpgradeCount = {},
}

local _lastAlertSec = -999
local _elapsedSec = 0
local _getLiveTowerCount

---由防守组合根注入全队存活塔查询，避免 Defense 与 Commands 相互加载。
---@param getCount fun():integer
function Defense.bindLiveTowerCount(getCount)
    _getLiveTowerCount = getCount
end

---统计当前全员已额外建造的防御塔总数
---@return integer
local function countTotalBuiltTowers()
    local total = 0
    for _, cnt in Bridge.Util.safePairs(Defense.state.playerBuiltTowers) do
        total = total + cnt
    end
    return total
end

---只读获取当前全员已额外建造的防御塔总数（供战局情报卡读取）
---@return integer
function Defense.getTotalBuiltTowers()
    return countTotalBuiltTowers()
end

---刷新右上角原生多面板数据
---@return boolean|nil 返回 false 时自动结束定时刷新
function Defense.refreshBoard()
    local st = Defense.state
    local board = st.board
    if board == nil then
        return false
    end

    board:setCell(1, 2, string.format("第 %d/%d 波 (%s)", st.currentWave, st.totalWaves, st.wavePhase))

    local hpText = "已摧毁"
    if Bridge.Unit.isAlive(st.baseUnit) then
        local hp = math.floor(Bridge.Unit.getHp(st.baseUnit) + 0.5)
        local maxHp = math.floor(Bridge.Unit.getMaxHp(st.baseUnit) + 0.5)
        hpText = string.format("%d / %d", hp, maxHp)
    end
    board:setCell(2, 2, hpText)
    board:setCell(3, 2, tostring(st.aliveMonsters))
    board:setCell(4, 2, tostring(st.totalKills))
    board:setCell(5, 2, string.format("%d 座", _getLiveTowerCount and _getLiveTowerCount() or 0))

    if st.isGameOver then
        return false
    end
end

---初始化原生多面板（DzFrame 可用时改由 ui/hud_battle_card.lua 接管）
local function createScoreBoard()
    if Bridge.UI.isAvailable() then
        return
    end
    local board = Bridge.Board.create("烈阳守望", 8, 2, { 0.085, 0.14 })
    board:setCell(1, 1, Bridge.Util.colorText("ffcc00", "当前波次"))
    board:setCell(2, 1, Bridge.Util.colorText("66ff66", "基地生命"))
    board:setCell(3, 1, Bridge.Util.colorText("ff6666", "场上怪物"))
    board:setCell(4, 1, Bridge.Util.colorText("66ccff", "总击杀数"))
    board:setCell(5, 1, Bridge.Util.colorText("ffaa44", "存活箭塔"))
    board:setCell(6, 1, Bridge.Util.colorText("cc88ff", "最高战力"))
    board:setCell(7, 1, Bridge.Util.colorText("ffdd44", "悬赏任务"))
    board:setCell(8, 1, Bridge.Util.colorText("cccccc", "快捷操作"))
    board:setCell(8, 2, "左侧UI面板 / -help / -eq")

    Defense.state.board = board
    Defense.refreshBoard()
    board:show(true)

    Bridge.Timer.every(0.5, Defense.refreshBoard)
end

---设置玩家视野、同盟关系及初始金币
local function setupPlayers()
    local users = Bridge.Player.activeUsers()
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)

    for i = 1, #users do
        local p = users[i]
        local pid = Bridge.Player.idOf(p)
        Defense.state.playerBuiltTowers[pid] = 0
        Defense.state.playerUpgradeCount[pid] = 0

        Bridge.Player.revealMapFor(p)
        Bridge.Player.setAlliance(p, enemy, false)
        Bridge.Player.setState(p, Bridge.CONST.PLAYER_STATE_RESOURCE_GOLD, Config.initialGold)

        for j = i + 1, #users do
            Bridge.Player.setAlliance(p, users[j], true)
        end
    end
end

---创建基地、初始箭塔与生命之泉
local function spawnBaseStructures()
    local owner = Bridge.Player.get(0)

    local base = Bridge.Unit.create(owner, Config.base.typeId, Config.base.x, Config.base.y, 270)
    Bridge.Unit.setStats(base, {
        maxHp = Config.base.maxHp,
        armor = Config.base.armor,
    })
    Defense.state.baseUnit = base

    for i = 1, #Config.towers do
        local t = Config.towers[i]
        local tower = Bridge.Unit.create(owner, t.typeId, t.x, t.y, 90)
        if tower ~= nil then
            Bridge.Unit.setStats(tower, Config.initialTowerStats)
        end
    end

    local fountain = Bridge.Unit.create(owner, Config.fountain.typeId, Config.fountain.x, Config.fountain.y, 270)
    if fountain ~= nil then
        Bridge.Unit.setInvulnerable(fountain, true)
    end
    Defense.state.fountainUnit = fountain
end

local BASE_ARMOR_ABILITIES = {
    { 8, "AId8" },
    { 7, "AId7" },
    { 5, "AId5" },
    { 4, "AId4" },
    { 3, "AId3" },
    { 2, "AId2" },
    { 1, "AId1" },
}

local function applyBaseArmorBonus(base, bonusArmor)
    if type(Bridge.Unit.removeAbility) ~= "function" or type(Bridge.Unit.addAbility) ~= "function" then
        return
    end
    for i = 1, #BASE_ARMOR_ABILITIES do
        Bridge.Unit.removeAbility(base, Bridge.Util.s2id(BASE_ARMOR_ABILITIES[i][2]))
    end
    local remaining = math.max(0, math.min(30, math.floor(bonusArmor or 0)))
    for i = 1, #BASE_ARMOR_ABILITIES do
        local value = BASE_ARMOR_ABILITIES[i][1]
        if remaining >= value then
            remaining = remaining - value
            Bridge.Unit.addAbility(base, Bridge.Util.s2id(BASE_ARMOR_ABILITIES[i][2]))
        end
    end
end

---按当前波次幂等强化主基地城堡生命与护甲
---@param wave integer|nil
function Defense.refreshBaseStats(wave)
    local base = Defense.state.baseUnit
    if base == nil or not Bridge.Unit.isAlive(base) then
        return
    end
    local w = math.max(0, math.floor(tonumber(wave) or Defense.state.currentWave or 0))
    local cfg = Config.base or {}
    local targetMax = (cfg.maxHp or 4200) + w * (cfg.waveHp or 0)
    local curMax = Bridge.Unit.getMaxHp(base) or targetMax
    if targetMax > curMax and type(Bridge.Unit.setMaxHp) == "function" then
        Bridge.Unit.setMaxHp(base, targetMax, false)
        if type(Bridge.Unit.heal) == "function" then
            Bridge.Unit.heal(base, targetMax - curMax)
        end
    end
    local bonusArmor = math.floor(w / 3) * (cfg.waveArmorPer3 or 0)
    applyBaseArmorBonus(base, bonusArmor)
end

---保留旧调用入口；己方基地和敌方主城竞争同一个一次性终态。
function Defense.onVictory()
    return Match.finish("victory")
end

function Defense.onDefeat()
    return Match.finish("defeat")
end

-- isGameOver 是旧波次/装备/HUD 的兼容投影；无论由哪个入口 finish，先同步它再刷新表现。
Match.onFinish(function(result)
    local st = Defense.state
    st.isGameOver = true
    st.wavePhase = result == "victory" and "已胜利" or result == "defeat" and "已失败" or "已结束"
    Defense.refreshBoard()

    if result == "victory" then
        local hp = Bridge.Unit.isAlive(st.baseUnit) and math.floor(Bridge.Unit.getHp(st.baseUnit) + 0.5) or 0
        Bridge.Player.broadcast(
            Bridge.Util.colorText("33ff66", "【胜利】")
                .. string.format(" 敌方亡灵主城已被摧毁！总击杀 %d，基地剩余生命 %d。", st.totalKills, hp), 20)
        Bridge.Effect.burst(Config.hero.levelupModel, Config.base.x, Config.base.y)
        Bridge.Log.info("[Defense] 防守胜利, totalKills=", st.totalKills, "baseHp=", hp)
    elseif result == "defeat" then
        Bridge.Player.broadcast(
            Bridge.Util.colorText("ff3333", "【防守失败】")
                .. string.format(" 基地已被摧毁！坚持到第 %d/%d 波，总击杀 %d。", st.currentWave, st.totalWaves, st.totalKills), 20)
        Bridge.Log.info("[Defense] 防守失败, wave=", st.currentWave, "totalKills=", st.totalKills)
    end
end)

---获取本局同步已运行秒数（1s 步进，无 os.clock 客户端差异）
---@return integer
function Defense.getElapsedSeconds()
    return _elapsedSec
end

---初始化防守场景与全局事件
function Defense.init()
    setupPlayers()
    spawnBaseStructures()
    createScoreBoard()

    Bridge.Timer.every(1.0, function()
        if Defense.state.isGameOver then
            return false
        end
        _elapsedSec = _elapsedSec + 1
    end)

    -- 基地受击警告（8秒节流，基于同步游戏时钟）
    Bridge.Event.onUnitAttacked(function(attackedUnit)
        if Defense.state.isGameOver or attackedUnit ~= Defense.state.baseUnit then
            return
        end
        if _elapsedSec - _lastAlertSec >= (Config.base.alertCooldown or 8) then
            _lastAlertSec = _elapsedSec
            Bridge.Player.broadcast(Bridge.Util.colorText("ff4444", "【警报】基地正在遭受攻击！"), 5)
            Bridge.Player.pingMinimap(Config.base.x, Config.base.y, 4, 255, 40, 40)
        end
    end)

    -- 基地被摧毁判定失败
    Bridge.Event.onUnitDeath(function(dyingUnit)
        if dyingUnit == Defense.state.baseUnit then
            Defense.onDefeat()
        end
    end)

    -- 波次开战时同步提升基地生命与护甲
    EventBus.on("ON_WAVE_STATE", function(_, phase)
        if phase == "spawn" or phase == "fighting" then
            Defense.refreshBaseStats(Defense.state.currentWave or 0)
        end
    end)

    Bridge.Log.info("[Defense] 基地、箭塔与多面板初始化完成")
end

return Defense
