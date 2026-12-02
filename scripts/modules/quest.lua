---悬赏任务模块（KK 防守图经典玩法）
---随波数轮换随机悬赏目标（歼灭亡灵/猎杀精英/讨伐首领），全队击杀计数，完成后全员金币奖励
---进度实时显示在多面板第 8 行；击杀事件由 waves/enemy_base/events 以 enemy.killed 派发

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local Config = require "config.init"
local Defense = require "modules.defense"

---@class GameQuest
local Quest = {}

---@type table|nil 当前悬赏 { kind, name, need, got, reward }
local _quest = nil
local _inited = false

---按当前波数生成一条随机悬赏（低波次屏蔽尚未出现的精英/首领目标）
local function makeQuest()
    local wave = math.max(1, Defense.state.currentWave)
    local pool = {
        { kind = "normal", name = "歼灭亡灵", need = 20 + wave * 2, reward = 300 + wave * 30 },
    }
    if wave >= 3 then
        pool[#pool + 1] = { kind = "elite", name = "猎杀精英", need = 2 + math.floor(wave / 4), reward = 500 + wave * 40 }
    end
    if wave >= 5 then
        pool[#pool + 1] = { kind = "boss", name = "讨伐首领", need = 1, reward = 800 + wave * 60 }
    end
    local pick = pool[math.random(#pool)]
    _quest = {
        kind = pick.kind,
        name = pick.name,
        need = pick.need,
        got = 0,
        reward = pick.reward,
    }
    Bridge.Player.broadcast(Bridge.Util.colorText("ffdd44",
        string.format("【悬赏任务】%s：击杀 %d 名目标，完成后全员获得 %d 金币！",
            _quest.name, _quest.need, _quest.reward)), 6)
    local board = Defense.state.board
    if board ~= nil then
        board:setCell(7, 2, Quest.progressText())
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
    _quest.got = _quest.got + 1
    local board = Defense.state.board
    if board ~= nil then
        board:setCell(7, 2, Quest.progressText())
    end
    if _quest.got >= _quest.need then
        local reward = _quest.reward
        local name = _quest.name
        Bridge.Player.forEachUser(function(p)
            Bridge.Player.addGold(p, reward)
        end)
        Bridge.Player.broadcast(Bridge.Util.colorText("66ff66",
            string.format("【悬赏完成】%s 达成！全员获得 %d 金币！", name, reward)), 6)
        makeQuest()
    end
end

---测试用：强制设置当前悬赏
---@param kind string
---@param need integer
function Quest.force(kind, need)
    local rewards = { normal = 300, elite = 500, boss = 800 }
    _quest = {
        kind = kind,
        name = (kind == "normal" and "歼灭亡灵") or (kind == "elite" and "猎杀精英") or "讨伐首领",
        need = need,
        got = 0,
        reward = rewards[kind] or 300,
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
