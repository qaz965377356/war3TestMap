---悬赏任务模块（KK 防守图经典玩法）
---随波数轮换随机悬赏目标（歼灭亡灵/猎杀精英/讨伐首领），全队击杀计数，完成后全员金币奖励
---进度实时显示在多面板第 8 行；击杀事件由 waves/enemy_base/events 以 enemy.killed 派发

local Bridge = require "bridge.engine_bridge"
local Config = require "config.init"
local Defense = require "modules.defense"

---@class GameQuest
local Quest = {}

---@type table|nil 当前悬赏 { kind, name, need, got, reward }
local _quest = nil
local _boardTextTimerStarted = false
local _inited = false

---按当前波数生成一条随机悬赏
local function makeQuest()
    local wave = math.max(1, Defense.state.currentWave)
    local pool = {
        { kind = "normal", name = "歼灭亡灵",   need = 20 + wave * 2,          reward = 300 + wave * 30 },
        { kind = "elite",  name = "猎杀精英",   need = 2 + math.floor(wave / 4), reward = 500 + wave * 40 },
        { kind = "boss",   name = "讨伐首领",   need = 1,                      reward = 800 + wave * 60 },
    }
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
end

---获取悬赏进度文本（多面板第 8 行）
---@return string
function Quest.progressText()
    if _quest == nil then
        return "等待开启"
    end
    return string.format("%s %d/%d（+%dG）", _quest.name, _quest.got, _quest.need, _quest.reward)
end

---击杀事件处理
---@param kind string normal/elite/boss/...
local function onEnemyKilled(kind)
    if _quest == nil or Defense.state.isGameOver then
        return
    end
    if _quest.kind ~= kind then
        return
    end
    _quest.got = _quest.got + 1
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
end

---初始化
function Quest.init()
    if _inited then
        return
    end
    _inited = true

    Bridge.Event.on("enemy.killed", onEnemyKilled)
    Bridge.Timer.every(1.0, function()
        if Defense.state.isGameOver or Defense.state.currentWave <= 0 then
            return
        end
        if _quest == nil then
            makeQuest()
        end
        -- 进度刷新到多面板第 8 行
        local board = Defense.state.board
        if board ~= nil then
            board:setCell(8, 2, Quest.progressText())
        end
    end)

    Bridge.Log.info("[Quest] 悬赏任务已启用（歼灭/精英/首领轮换）")
end

return Quest
