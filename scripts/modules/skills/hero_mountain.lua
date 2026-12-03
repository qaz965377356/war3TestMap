---山丘 Q：点选只给方向；同一次施法从英雄脚下结算一条有平头端点的走廊。
local Bridge = require "bridge.engine_bridge"
local Damage = require "core.damage_pipeline"
local Buffs = require "core.buff_manager"
local Events = require "core.event_bus"
local Defense = require "modules.defense"
local Equipment = require "modules.equip_system"

local Mountain = {}
local MOUNTAIN = Bridge.Util.s2id("Hmkg")
local Q = Bridge.Util.s2id("A001")
local STAGGER = "mountain_stagger"
local HAMMER = [[Abilities\Spells\Human\StormBolt\StormBoltMissile.mdl]]
local WAKE = [[Abilities\Spells\Orc\Shockwave\ShockwaveMissile.mdx]]
local IMPACT = [[Abilities\Spells\Other\Monsoon\MonsoonBoltTarget.mdx]]

local function config() return require("config.skills_cfg").mountainQ end

-- 同一招刷新自身时长；与冰冻分别持有暂停，不改单位移速、坐标或行军指令。
local function stagger(target, seconds)
    Buffs.apply(target, { key = STAGGER, duration = seconds, pausesUnit = true })
end

function Mountain.cast(caster, tx, ty)
    if Defense.state.isGameOver or not Bridge.Unit.isAlive(caster) then return end
    local ox, oy = Bridge.Unit.getXY(caster)
    local dx, dy = tx - ox, ty - oy
    local distance = math.sqrt(dx * dx + dy * dy)
    if distance < 0.001 then return end -- 不凭空选方向，也不退还共享 A001 的 CD
    dx, dy = dx / distance, dy / distance

    local c = config()
    local length, width = c.length, c.halfWidth
    local yaw = Bridge.Util.angleBetween(ox, oy, tx, ty)
    Bridge.Unit.setAnimation(caster, "attack")
    Bridge.Effect.floatText(c.name, ox, oy, { r = 255, g = 205, b = 95, z = 58, size = 0.024 })
    -- 一把飞锤 + 同向的三段裂痕；即便平台不支持 yaw，位置仍只沿截击轴线排列。
    for i = 1, 4 do
        local d = length * i / 4
        Bridge.Effect.timed(i == 4 and HAMMER or WAKE, ox + dx * d, oy + dy * d, 0.45,
            { yawDeg = yaw, scale = i == 4 and 1.45 or 0.85 }, { core = true })
    end

    local owner = Bridge.Player.owner(caster)
    local half = length / 2
    -- 外接圆略加余量以包含浮点边角；精确裁剪在投影上做，而非多个重叠伤害圆。
    local targets = Bridge.Unit.enumInRange(ox + dx * half, oy + dy * half,
        math.sqrt(half * half + width * width) + 1, function(u)
            if not Bridge.Unit.isAlive(u) or Bridge.Unit.isStructure(u) or not Bridge.Unit.isEnemy(u, owner) then
                return false
            end
            local x, y = Bridge.Unit.getXY(u)
            local rx, ry = x - ox, y - oy
            local along, across = rx * dx + ry * dy, rx * dy - ry * dx
            return along >= -1e-6 and along <= length + 1e-6 and math.abs(across) <= width + 1e-6
        end)
    table.sort(targets, function(a, b) return Bridge.Unit.handleId(a) < Bridge.Unit.handleId(b) end)
    local amount = c.baseDamage + c.perLevel * Bridge.Hero.getLevel(caster) + c.perStr * Bridge.Hero.getStr(caster, true)
    local crit = Equipment.rollSpellCrit(caster, ox, oy)
    for i = 1, #targets do
        local u = targets[i]
        local dealt = Damage.fire { source = caster, target = u, amount = amount, type = Damage.TYPE_MAGIC,
            spellCritMult = crit } -- 无属性；不改共享 A001 的火标签
        if dealt > 0 and Bridge.Unit.isAlive(u) then
            Bridge.Effect.onUnit(IMPACT, u, "origin", c.stopSeconds)
            stagger(u, c.stopSeconds)
        end
    end
end

local function label(hero)
    if Bridge.Unit.typeId(hero) ~= MOUNTAIN or Bridge.Unit.getAbilityLevel(hero, Q) <= 0 then return end
    local c = config()
    Bridge.setAbilityArt(hero, Q, c.icon)
    Bridge.setAbilityTip(hero, Q, c.name .. " [Q]")
    Bridge.setAbilityUberTip(hero, Q, string.format("向点选方向锤击 %d 码直线，宽 %d 码；命中造成力量加成的伤害并停步 %.1f 秒。",
        c.length, c.halfWidth * 2, c.stopSeconds))
end

local inited = false
function Mountain.init()
    if inited then return end
    inited = true
    -- 首波准备在所有玩家领到技能后同步触发。不能从本地选中事件去改技能实例。
    Events.on("ON_WAVE_STATE", function(wave, phase)
        if wave == 1 and phase == "prepare" then
            local Hero = require "modules.hero_system"
            Bridge.Player.forEachUser(function(p) label(Hero.get(p)) end)
        end
    end)
    -- CDR 的兜底会移除再添加 A001，丢失实例外观；只在重挂后补标注，不碰冷却本身。
    Events.on("ON_SPELL_CAST", function(ctx)
        if ctx.abilityId ~= Q or ctx.pid == nil or Bridge.Unit.typeId(ctx.caster) ~= MOUNTAIN then return end
        local cdr = require("core.cdr_manager").getHeroCdr(ctx.pid)
        if cdr > 0 then
            Bridge.Timer.after(ctx.baseCd * (1 - cdr / 100) + 0.1, function() label(ctx.caster) end)
        end
    end)
end

return Mountain
