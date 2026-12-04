---悬赏任务模块（KK 防守图经典玩法）
---随波数轮换随机悬赏目标（歼灭亡灵/猎杀精英/讨伐首领），全队击杀计数，完成后全员金币奖励
---进度实时显示在多面板第 8 行；击杀事件由 waves/enemy_base/events 以 enemy.killed 派发

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local Config = require "config.init"
local Defense = require "modules.defense"

---@class GameQuest
local Quest = {}

---@type table|nil 当前悬赏 { kind, name, need, got, reward, stoneType, stoneCount }
local _quest = nil
local _inited = false
local _baseHitThisWave = false

local function hasAliveEnemyBuildings()
    local okEb, EnemyBase = pcall(require, "modules.enemy_base")
    if okEb and type(EnemyBase) == "table" and type(EnemyBase.getFortressStatus) == "function" then
        local st = EnemyBase.getFortressStatus()
        return (st.aliveProduction or 0) > 0 or (st.aliveTowers or 0) > 0
    end
    return false
end

---按当前波数生成一条随机悬赏（低波次屏蔽尚未出现的精英/首领目标，并融入动态战术悬赏）
local function makeQuest()
    local wave = math.max(1, Defense.state.currentWave)
    local pool = {
        { kind = "normal", name = "歼灭亡灵", need = 20 + wave * 2, reward = 300 + wave * 30 },
    }
    if wave >= 2 then
        pool[#pool + 1] = {
            kind = "react", name = "元素共振", need = 12 + wave * 2,
            reward = 260 + wave * 25, stoneType = "reroll", stoneCount = 1,
        }
        pool[#pool + 1] = {
            kind = "nodamage", name = "铜墙铁壁", need = 1,
            reward = 320 + wave * 35, stoneType = "forge", stoneCount = 2,
        }
    end
    if wave >= 3 then
        pool[#pool + 1] = {
            kind = "elite", name = "猎杀精英", need = 2 + math.floor(wave / 4),
            reward = 500 + wave * 40, stoneType = "forge", stoneCount = 2,
        }
        if hasAliveEnemyBuildings() then
            pool[#pool + 1] = {
                kind = "structure", name = "拔除据点", need = 1,
                reward = 550 + wave * 45, stoneType = "forge", stoneCount = 3,
            }
        end
    end
    if wave >= 5 then
        pool[#pool + 1] = {
            kind = "boss", name = "讨伐首领", need = 1,
            reward = 800 + wave * 60, stoneType = "reroll", stoneCount = 1,
        }
    end
    local pick = pool[math.random(#pool)]
    _quest = {
        kind = pick.kind,
        name = pick.name,
        need = pick.need,
        got = 0,
        reward = pick.reward,
        stoneType = pick.stoneType,
        stoneCount = pick.stoneCount or 0,
    }
    local stoneHint = ""
    if _quest.stoneCount > 0 then
        stoneHint = string.format(" + 全员 %d %s", _quest.stoneCount,
            _quest.stoneType == "reroll" and "洗炼石" or "强化石")
    end
    Bridge.Player.broadcast(Bridge.Util.colorText("ffdd44",
        string.format("【悬赏任务】%s：目标 %d，完成后全员获得 %d 金币%s！",
            _quest.name, _quest.need, _quest.reward, stoneHint)), 6)
    local board = Defense.state.board
    if board ~= nil then
        board:setCell(7, 2, Quest.progressText())
    end
end

---统一推进当前悬赏计数并在达成后发放金币与养成石
local function advanceQuest(delta)
    if _quest == nil or Defense.state.isGameOver then
        return
    end
    _quest.got = _quest.got + (delta or 1)
    local board = Defense.state.board
    if board ~= nil then
        board:setCell(7, 2, Quest.progressText())
    end
    if _quest.got >= _quest.need then
        local reward = _quest.reward
        local name = _quest.name
        local stoneType = _quest.stoneType
        local stoneCount = _quest.stoneCount or 0
        Bridge.Player.forEachUser(function(p)
            Bridge.Player.addGold(p, reward)
        end)
        local extraMsg = ""
        if stoneCount > 0 then
            local okEq, Equipment = pcall(require, "modules.equip_system")
            if okEq and type(Equipment) == "table" then
                if stoneType == "reroll" and type(Equipment.addRerollStones) == "function" then
                    Equipment.addRerollStones(stoneCount)
                    extraMsg = string.format("、%d 洗炼石", stoneCount)
                elseif stoneType == "forge" and type(Equipment.addForgeStones) == "function" then
                    Equipment.addForgeStones(stoneCount)
                    extraMsg = string.format("、%d 强化石", stoneCount)
                end
            end
        end
        Bridge.Player.broadcast(Bridge.Util.colorText("66ff66",
            string.format("【悬赏完成】%s 达成！全员获得 %d 金币%s！", name, reward, extraMsg)), 6)
        makeQuest()
    end
end

---获取悬赏进度文本（多面板第 7 行）
---@return string
function Quest.progressText()
    if _quest == nil then
        return "等待第1波开启"
    end
    return string.format("%s %d/%d（+%dG）", _quest.name, _quest.got, _quest.need, _quest.reward)
end

---只读获取当前悬赏状态（供右上角自绘战局情报卡读取）
---@return table|nil { kind, name, got, need, reward }
function Quest.getState()
    if _quest == nil then
        return nil
    end
    return {
        kind   = _quest.kind,
        name   = _quest.name,
        got    = _quest.got,
        need   = _quest.need,
        reward = _quest.reward,
    }
end

---击杀事件处理（订阅 EventBus ON_UNIT_KILL）
---@param ctx table|string
local function onUnitKill(ctx)
    if _quest == nil or Defense.state.isGameOver then
        return
    end
    local kind = type(ctx) == "table" and ctx.kind or ctx
    local matched = (_quest.kind == kind)
    if _quest.kind == "boss" and (kind == "boss" or kind == "finalboss" or kind == "enemyhero" or kind == "challenge") then
        matched = true
    end
    if not matched then
        return
    end
    advanceQuest(1)
end

---测试用：强制设置当前悬赏
---@param kind string
---@param need integer
function Quest.force(kind, need)
    local rewards = { normal = 300, elite = 500, boss = 800, react = 300, structure = 550, nodamage = 350 }
    local names = {
        normal = "歼灭亡灵", elite = "猎杀精英", boss = "讨伐首领",
        react = "元素共振", structure = "拔除据点", nodamage = "铜墙铁壁",
    }
    local stones = {
        react = { "reroll", 1 },
        structure = { "forge", 3 },
        nodamage = { "forge", 2 },
    }
    local st = stones[kind]
    _quest = {
        kind = kind,
        name = names[kind] or "悬赏任务",
        need = need,
        got = 0,
        reward = rewards[kind] or 300,
        stoneType = st and st[1] or nil,
        stoneCount = st and st[2] or 0,
    }
    local board = Defense.state.board
    if board ~= nil then
        board:setCell(7, 2, Quest.progressText())
    end
end

---初始化
function Quest.init()
    if _inited then
        return
    end
    _inited = true

    local initBoard = Defense.state.board
    if initBoard ~= nil then
        initBoard:setCell(7, 2, Quest.progressText())
    end

    EventBus.on("ON_UNIT_KILL", onUnitKill)
    EventBus.on("ON_ELEMENT_REACT", function()
        if _quest ~= nil and _quest.kind == "react" and not Defense.state.isGameOver then
            advanceQuest(1)
        end
    end)
    EventBus.on("ON_ENEMY_BUILDING_DESTROYED", function()
        if _quest ~= nil and _quest.kind == "structure" and not Defense.state.isGameOver then
            advanceQuest(1)
        end
    end)
    EventBus.on("ON_WAVE_STATE", function(_, phase)
        if Defense.state.isGameOver then
            return
        end
        if phase == "spawn" or phase == "fighting" then
            _baseHitThisWave = false
        elseif phase == "clear" then
            if _quest ~= nil and _quest.kind == "nodamage" and not _baseHitThisWave then
                advanceQuest(1)
            end
        end
    end)
    EventBus.on("ON_DAMAGE_POST", function(ctx)
        if ctx ~= nil and ctx.target == Defense.state.baseUnit and (ctx.finalAmount or 0) > 0 then
            _baseHitThisWave = true
        end
    end)
    Bridge.Event.onUnitAttacked(function(attackedUnit)
        if attackedUnit ~= nil and attackedUnit == Defense.state.baseUnit then
            _baseHitThisWave = true
        end
    end)
    Bridge.Timer.every(1.0, function()
        if Defense.state.isGameOver or Defense.state.currentWave <= 0 then
            return
        end
        if _quest == nil then
            makeQuest()
        end
        -- 进度刷新到多面板第 7 行（第 6 行为最高战力，第 8 行为快捷操作）
        local board = Defense.state.board
        if board ~= nil then
            board:setCell(7, 2, Quest.progressText())
        end
    end)

    Bridge.Log.info("[Quest] 悬赏任务已启用（歼灭/精英/首领轮换）")
end

return Quest
