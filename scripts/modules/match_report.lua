---局终战报统计模块（UX14）
---订阅 ON_DAMAGE_POST / ON_UNIT_KILL / ON_ELEMENT_REACT / ON_ENEMY_BUILDING_DESTROYED；
---对局结束时汇总各玩家伤害、击杀、Boss 击杀、元素反应、拆毁建筑、战力与 MVP，并弹出战报面板。

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local Match = require "core.match_state"
local Defense = require "modules.defense"

---@class GameMatchReport
local MatchReport = {}

local _inited = false
local _statsByPid = {}

local function ensurePlayerStats(pid, p)
    if pid == nil or pid < 0 then
        return nil
    end
    local rec = _statsByPid[pid]
    if rec == nil then
        rec = {
            pid = pid,
            name = p ~= nil and tostring(Bridge.Player.name(p) or ("P" .. (pid + 1))) or ("P" .. (pid + 1)),
            damage = 0,
            kills = 0,
            bossKills = 0,
            reactions = 0,
            buildings = 0,
        }
        _statsByPid[pid] = rec
    elseif p ~= nil then
        rec.name = tostring(Bridge.Player.name(p) or rec.name)
    end
    return rec
end

local function userOwnerOf(unit)
    if unit == nil or unit == 0 then
        return nil, nil
    end
    local owner = Bridge.Player.owner(unit)
    if owner == nil or not Bridge.Player.isUser(owner) then
        return nil, nil
    end
    return owner, Bridge.Player.idOf(owner)
end

---只读获取当前战报汇总快照（支持无 UI 环境单测与结算面板渲染）
---@param result string|nil
---@return table
function MatchReport.getSnapshot(result)
    local users = Bridge.Player.activeUsers()
    local rows = {}
    local okEq, Equipment = pcall(require, "modules.equip_system")
    local okSc, EnemyScaling = pcall(require, "modules.enemy_scaling")
    local okHero, Hero = pcall(require, "modules.hero_system")

    for i = 1, #users do
        local p = users[i]
        local pid = Bridge.Player.idOf(p)
        local rec = ensurePlayerStats(pid, p)
        local opt = Defense.state.heroOptionByPid and Defense.state.heroOptionByPid[pid] or nil
        local heroUnit = (okHero and type(Hero) == "table" and type(Hero.get) == "function") and Hero.get(p) or nil
        local heroName = (opt ~= nil and opt.name) or (heroUnit ~= nil and Bridge.Unit.name(heroUnit)) or "未选英雄"
        local power = (okEq and type(Equipment) == "table" and type(Equipment.getScore) == "function")
            and (Equipment.getScore(p) or 0) or 0
        local mvpScore = rec.damage + rec.kills * 500 + rec.bossKills * 8000 + rec.buildings * 6000 + rec.reactions * 250
        rows[#rows + 1] = {
            pid = pid,
            playerName = rec.name,
            heroName = heroName,
            damage = math.floor(rec.damage + 0.5),
            kills = rec.kills,
            bossKills = rec.bossKills,
            reactions = rec.reactions,
            buildings = rec.buildings,
            power = power,
            mvpScore = mvpScore,
            isMvp = false,
        }
    end

    table.sort(rows, function(a, b)
        if a.mvpScore ~= b.mvpScore then
            return a.mvpScore > b.mvpScore
        end
        return a.pid < b.pid
    end)
    if #rows > 0 then
        rows[1].isMvp = true
    end

    local diffCfg = (okSc and type(EnemyScaling) == "table" and type(EnemyScaling.getDifficultyConfig) == "function")
        and EnemyScaling.getDifficultyConfig() or { level = 1, name = "N1 常规" }
    local elapsed = type(Defense.getElapsedSeconds) == "function" and Defense.getElapsedSeconds() or 0

    return {
        result = result or Match.getResult() or "unknown",
        difficulty = diffCfg.level or 1,
        diffName = diffCfg.name or "N1 常规",
        wave = Defense.state.currentWave or 0,
        totalWaves = Defense.state.totalWaves or 10,
        endless = Defense.state.endlessMode == true,
        elapsedSeconds = elapsed,
        totalKills = Defense.state.totalKills or 0,
        rows = rows,
    }
end

function MatchReport.init()
    if _inited then
        return
    end
    _inited = true

    EventBus.on("ON_DAMAGE_POST", function(ctx)
        if Defense.state.isGameOver or type(ctx) ~= "table" then
            return
        end
        local owner, pid = userOwnerOf(ctx.source)
        if pid == nil then
            return
        end
        local rec = ensurePlayerStats(pid, owner)
        if rec ~= nil then
            rec.damage = rec.damage + math.max(0, tonumber(ctx.finalAmount) or 0)
        end
    end)

    EventBus.on("ON_UNIT_KILL", function(ctx)
        if Defense.state.isGameOver or type(ctx) ~= "table" then
            return
        end
        local owner, pid = userOwnerOf(ctx.killer)
        if pid == nil then
            return
        end
        local rec = ensurePlayerStats(pid, owner)
        if rec ~= nil then
            rec.kills = rec.kills + 1
            if ctx.isBoss or ctx.kind == "boss" or ctx.kind == "finalboss" or ctx.kind == "challenge" then
                rec.bossKills = rec.bossKills + 1
            end
        end
    end)

    EventBus.on("ON_ELEMENT_REACT", function(ctx)
        if Defense.state.isGameOver or type(ctx) ~= "table" then
            return
        end
        local owner, pid = userOwnerOf(ctx.source)
        if pid == nil then
            return
        end
        local rec = ensurePlayerStats(pid, owner)
        if rec ~= nil then
            rec.reactions = rec.reactions + 1
        end
    end)

    EventBus.on("ON_ENEMY_BUILDING_DESTROYED", function(ctx)
        if Defense.state.isGameOver or type(ctx) ~= "table" then
            return
        end
        local owner, pid = userOwnerOf(ctx.killer)
        if pid == nil then
            return
        end
        local rec = ensurePlayerStats(pid, owner)
        if rec ~= nil then
            rec.buildings = rec.buildings + 1
        end
    end)

    Match.onFinish(function(result)
        local snap = MatchReport.getSnapshot(result)
        local mvp = snap.rows[1]
        if mvp ~= nil then
            Bridge.Player.broadcast(Bridge.Util.colorText("ffd166",
                string.format("【本局战报】难度 %s | 波次 %d | 用时 %ds | MVP：%s(%s) 输出 %d / 击杀 %d / 反应 %d",
                    snap.diffName, snap.wave, snap.elapsedSeconds, mvp.playerName, mvp.heroName,
                    mvp.damage, mvp.kills, mvp.reactions)), 15)
        end
        local okUi, PanelReport = pcall(require, "ui.panel_match_report")
        if okUi and type(PanelReport) == "table" and type(PanelReport.show) == "function" then
            PanelReport.show(snap)
        end
    end)

    Bridge.Log.info("[MatchReport] 战报统计模块已启用")
end

return MatchReport
