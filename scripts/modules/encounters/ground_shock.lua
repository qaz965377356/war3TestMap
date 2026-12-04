---[L3] 首领地面震荡：视觉与判定共用落点/半径，读条只用同步游戏时间。
local Bridge = require "bridge.engine_bridge"
local Damage = require "core.damage_pipeline"
local Shock = {}
local RING = [[common\models\VfxTelegraphCircle.mdx]]
local RING_RADIUS = 200 -- VfxTelegraphCircle 参考半径
local DOOM = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]]
local STOMP = [[common\models\VfxShockwaveRing.mdx]]
local STOMP_RADIUS = 250 -- VfxShockwaveRing 参考半径

---施法时有有效目标才起手；锁地时命中对象在读条结束时重新确定。
---@param boss unit
---@param cast table x/y/radius/windup/damage/fountainType；isCurrent 检查施法者与本场战斗
function Shock.cast(boss, cast)
    local function inArea()
        local owner = Bridge.Player.owner(boss)
        return Bridge.Unit.enumInRange(cast.x, cast.y, cast.radius, function(u)
            return Bridge.Unit.isAlive(u) and Bridge.Unit.isEnemy(u, owner)
                and Bridge.Unit.typeId(u) ~= cast.fountainType
        end)
    end
    local function impact(targets)
        Bridge.Effect.timed(DOOM, cast.x, cast.y, 1.2, 1.4, { core = true })
        Bridge.Effect.timed(STOMP, cast.x, cast.y, 1.0, { scale = cast.radius / STOMP_RADIUS }, { core = true })
        Bridge.Effect.floatText("暗影震荡!", cast.x, cast.y, { r = 220, g = 80, b = 255, size = 0.025 })
        table.sort(targets, function(a, b) return Bridge.Unit.handleId(a) < Bridge.Unit.handleId(b) end)
        for i = 1, #targets do
            if not cast.isCurrent() then break end
            Damage.fire { source = boss, target = targets[i], amount = cast.damage, type = Damage.TYPE_MAGIC }
        end
    end
    local first = inArea()
    if #first == 0 then return end
    if cast.windup <= 0 then
        impact(first)
        return
    end
    Bridge.Effect.timed(RING, cast.x, cast.y, cast.windup, { scale = cast.radius / RING_RADIUS }, { core = true })
    Bridge.Effect.floatText("震荡蓄力 · 离开符文圈", cast.x, cast.y, { r = 255, g = 155, b = 65, size = 0.024 })
    Bridge.Timer.after(cast.windup, function()
        if cast.isCurrent() then impact(inArea()) end
    end)
end

return Shock
