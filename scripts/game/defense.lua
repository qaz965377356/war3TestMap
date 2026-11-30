---防守基地与全局状态模块
---负责视野、玩家同盟、基地/箭塔/泉水创建、受击警报、胜负判定与多面板刷新

local Core = require "core.init"
local Config = require "game.config"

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
    playerBuiltTowers = {},
    playerUpgradeCount = {},
}

local _lastAlertClock = -999

---统计当前全员已额外建造的防御塔总数
---@return integer
local function countTotalBuiltTowers()
    local total = 0
    for _, cnt in Core.Util.safePairs(Defense.state.playerBuiltTowers) do
        total = total + cnt
    end
    return total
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
    if Core.Unit.isAlive(st.baseUnit) then
        local hp = math.floor(Core.Unit.getHp(st.baseUnit) + 0.5)
        local maxHp = math.floor(Core.Unit.getMaxHp(st.baseUnit) + 0.5)
        hpText = string.format("%d / %d", hp, maxHp)
    end
    board:setCell(2, 2, hpText)
    board:setCell(3, 2, tostring(st.aliveMonsters))
    board:setCell(4, 2, tostring(st.totalKills))
    board:setCell(5, 2, string.format("%d 座 (限%d/人)", countTotalBuiltTowers(), Config.costs.maxTowersPerPlayer))

    if st.isGameOver then
        return false
    end
end

---初始化原生多面板
local function createScoreBoard()
    local board = Core.Board.create("烈阳守望", 8, 2, { 0.085, 0.14 })
    board:setCell(1, 1, Core.Util.colorText("ffcc00", "当前波次"))
    board:setCell(2, 1, Core.Util.colorText("66ff66", "基地生命"))
    board:setCell(3, 1, Core.Util.colorText("ff6666", "场上怪物"))
    board:setCell(4, 1, Core.Util.colorText("66ccff", "总击杀数"))
    board:setCell(5, 1, Core.Util.colorText("ffaa44", "已建箭塔"))
    board:setCell(6, 1, Core.Util.colorText("cc88ff", "最高战力"))
    board:setCell(7, 1, Core.Util.colorText("ffdd44", "悬赏任务"))
    board:setCell(8, 1, Core.Util.colorText("cccccc", "快捷操作"))
    board:setCell(8, 2, "左侧UI面板 / -help / -eq")

    Defense.state.board = board
    Defense.refreshBoard()
    board:show(true)

    Core.Timer.every(0.5, Defense.refreshBoard)
end

---设置玩家视野、同盟关系及初始金币
local function setupPlayers()
    local users = Core.Player.activeUsers()
    local enemy = Core.Player.get(Config.enemyPlayerIndex)

    for i = 1, #users do
        local p = users[i]
        local pid = Core.jass.GetPlayerId(p)
        Defense.state.playerBuiltTowers[pid] = 0
        Defense.state.playerUpgradeCount[pid] = 0

        Core.Player.revealMapFor(p)
        Core.Player.setAlliance(p, enemy, false)
        Core.jass.SetPlayerState(p, Core.jass.PLAYER_STATE_RESOURCE_GOLD, Config.initialGold)

        for j = i + 1, #users do
            Core.Player.setAlliance(p, users[j], true)
        end
    end
end

---创建基地、初始箭塔与生命之泉
local function spawnBaseStructures()
    local owner = Core.Player.get(0)

    local base = Core.Unit.create(owner, Config.base.typeId, Config.base.x, Config.base.y, 270)
    Core.Unit.setStats(base, {
        maxHp = Config.base.maxHp,
        armor = Config.base.armor,
    })
    Defense.state.baseUnit = base

    for i = 1, #Config.towers do
        local t = Config.towers[i]
        local tower = Core.Unit.create(owner, t.typeId, t.x, t.y, 90)
        if tower ~= nil then
            Core.Unit.setStats(tower, Config.initialTowerStats)
        end
    end

    local fountain = Core.Unit.create(owner, Config.fountain.typeId, Config.fountain.x, Config.fountain.y, 270)
    if fountain ~= nil then
        Core.jass.SetUnitInvulnerable(fountain, true)
    end
    Defense.state.fountainUnit = fountain
end

---触发防守胜利
function Defense.onVictory()
    local st = Defense.state
    if st.isGameOver then
        return
    end
    st.isGameOver = true
    st.wavePhase = "已胜利"
    Defense.refreshBoard()

    local hp = Core.Unit.isAlive(st.baseUnit) and math.floor(Core.Unit.getHp(st.baseUnit) + 0.5) or 0
    Core.Player.broadcast(
        Core.Util.colorText("33ff66", "【胜利】")
            .. string.format(" 敌方亡灵主城已被摧毁！总击杀 %d，基地剩余生命 %d。", st.totalKills, hp),
        20
    )
    Core.Effect.burst(Config.hero.levelupModel, Config.base.x, Config.base.y)
    Core.Log.info("[Defense] 防守胜利, totalKills=", st.totalKills, "baseHp=", hp)
end

---触发防守失败
function Defense.onDefeat()
    local st = Defense.state
    if st.isGameOver then
        return
    end
    st.isGameOver = true
    st.wavePhase = "已失败"
    Defense.refreshBoard()

    Core.Player.broadcast(
        Core.Util.colorText("ff3333", "【防守失败】")
            .. string.format(" 基地已被摧毁！坚持到第 %d/%d 波，总击杀 %d。", st.currentWave, st.totalWaves, st.totalKills),
        20
    )
    Core.Log.info("[Defense] 防守失败, wave=", st.currentWave, "totalKills=", st.totalKills)
end

---初始化防守场景与全局事件
function Defense.init()
    setupPlayers()
    spawnBaseStructures()
    createScoreBoard()

    -- 基地受击警告（8秒节流）
    Core.Event.onUnitAttacked(function(attackedUnit)
        if Defense.state.isGameOver or attackedUnit ~= Defense.state.baseUnit then
            return
        end
        local now = os.clock()
        if now - _lastAlertClock >= Config.base.alertCooldown then
            _lastAlertClock = now
            Core.Player.broadcast(Core.Util.colorText("ff4444", "【警报】基地正在遭受攻击！"), 5)
            Core.Player.pingMinimap(Config.base.x, Config.base.y, 4, 255, 40, 40)
        end
    end)

    -- 基地被摧毁判定失败
    Core.Event.onUnitDeath(function(dyingUnit)
        if dyingUnit == Defense.state.baseUnit then
            Defense.onDefeat()
        end
    end)

    Core.Log.info("[Defense] 基地、箭塔与多面板初始化完成")
end

return Defense
