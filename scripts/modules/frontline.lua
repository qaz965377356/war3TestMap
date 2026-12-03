---第 4 波正式精英的额外攻城读条；只由同步出怪流程注册，不给单位下达任何指令。
local Bridge = require 'bridge.engine_bridge'
local Config = require 'config.init'
local Rules = require 'config.frontline_cfg'
local Defense = require 'modules.defense'
local Hero = require 'modules.hero_system'
local Damage = require 'core.damage_pipeline'

local Frontline = {}
local Unit, Player = Bridge.Unit, Bridge.Player
local TOWER_TYPE = Bridge.Util.s2id('hgtw')

local function onDefendingSide(u)
    return not Unit.isEnemy(u, Player.get(0)) and Unit.isEnemy(u, Player.get(Config.enemyPlayerIndex))
end

---只读（不枚举/创建句柄）；HUD 总数与破阵共享同一防守方箭塔定义。
function Frontline.isLiveTower(u)
    return Unit.isAlive(u) and Unit.typeId(u) == TOWER_TYPE and onDefendingSide(u)
end

local function isHomeBuilding(u)
    if u == Defense.state.baseUnit then return Unit.isAlive(u) and onDefendingSide(u) end
    return Frontline.isLiveTower(u)
end

local function distanceSq(u, x, y)
    local ux, uy = Unit.getXY(u)
    return (ux - x)^2 + (uy - y)^2
end

-- 只查选人登记的句柄；activeUsers 已排除电脑及离场席位。
local function hasGuard(target)
    local x, y = Unit.getXY(target)
    local users = Player.activeUsers()
    for i = 1, #users do
        local p = users[i]
        local hero = Hero.get(p)
        if Unit.isAlive(hero) and Player.owner(hero) == p and not Unit.isEnemy(hero, Player.get(0))
            and distanceSq(hero, x, y) <= Rules.guardRadius^2 then
            return true
        end
    end
    return false
end

local function nearestBuilding(unit)
    local x, y = Unit.getXY(unit)
    local list = Unit.enumInRange(x, y, Rules.breachRadius, isHomeBuilding)
    local best, dist
    for i = 1, #list do
        local u = list[i]
        local d = distanceSq(u, x, y)
        if not best or d < dist or (d == dist and Unit.handleId(u) < Unit.handleId(best)) then
            best, dist = u, d
        end
    end
    return best
end

local function warn(target, seconds)
    local x, y = Unit.getXY(target)
    local name = target == Defense.state.baseUnit and '城堡' or '箭塔'
    Player.pingMinimap(x, y, seconds, 255, 140, 30)
    Player.broadcast(('【破阵】%s将在 %g 秒后受击！主英雄进入标记建筑 %g 范围可打断。')
        :format(name, seconds, Rules.guardRadius), seconds)
    Bridge.Effect.floatText(('破阵 · %g 秒'):format(seconds), x, y, { r = 255, g = 160, b = 60 })
end

-- nil：未登记；timer：正观察；false：次数已耗尽，死亡后释放（lightuserdata 不能靠弱键回收）。
local watches = {}
local deathHook = false

---仅在同步出怪流程对正式破阵精英调用。返回 true 表示新登记；重复/无效/局终为 false。
---@param unit unit|nil
---@return boolean
function Frontline.watchBreacher(unit)
    local enemy = Player.get(Config.enemyPlayerIndex)
    if Defense.state.isGameOver or not Unit.isAlive(unit) or Player.owner(unit) ~= enemy
        or watches[unit] ~= nil then return false end
    if not deathHook then
        deathHook = true
        Bridge.Event.onUnitDeath(function(u)
            local timer = watches[u]
            if timer then timer.cancel() end
            watches[u] = nil
        end)
    end

    local tick, readyAt, strikes = 0, 0, 0
    local target, finishAt
    local dt = Rules.tick
    local windupTicks = math.ceil(math.max(3, Rules.windup) / dt)
    local cooldownTicks = math.ceil(Rules.cooldown / dt)
    watches[unit] = Bridge.Timer.every(dt, function()
        if Defense.state.isGameOver or not Unit.isAlive(unit) or Player.owner(unit) ~= enemy then
            watches[unit] = nil
            return false
        end
        tick = tick + 1
        if tick < readyAt then return end
        if not target then
            local candidate = nearestBuilding(unit)
            if candidate and not hasGuard(candidate) then
                target, finishAt = candidate, tick + windupTicks
                warn(target, windupTicks * dt)
            end
            return
        end
        if not isHomeBuilding(target) or distanceSq(unit, Unit.getXY(target)) > Rules.breachRadius^2 then
            target = nil -- 旧建筑失效；下个 tick 才允许重新选靶、预警
            return
        end
        local x, y = Unit.getXY(target)
        if hasGuard(target) then
            Bridge.Effect.floatText('回防 · 破阵中断', x, y, { r = 100, g = 245, b = 170 })
            target = nil
            return
        end
        if tick < finishAt then return end

        strikes = strikes + 1
        local spent = strikes >= Rules.maxStrikes
        if spent then watches[unit] = false end -- Damage.fire 可同步触发死亡/局终
        local damage = Damage.fire({ source = unit, target = target, type = Damage.TYPE_TRUE, silent = true,
            amount = target == Defense.state.baseUnit and Rules.castleDamage or Rules.towerDamage })
        if damage and damage > 0 then
            Bridge.Effect.floatText(('破阵 -%d'):format(math.floor(damage)), x, y, { r = 255, g = 105, b = 75 })
        end
        if spent then return false end
        target, readyAt = nil, tick + cooldownTicks
    end)
    return true
end

return Frontline
