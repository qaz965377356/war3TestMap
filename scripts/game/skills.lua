---玩家英雄 4 个自定义技能（Q/W/E/R）与多段华丽特效结算模块
---所有特效路径均已在 War3 1.27a MPQ 实测存在，并严格回收持久句柄防止泄露

local Core = require "core.init"
local Config = require "game.config"
local Defense = require "game.defense"

---@class GameSkills
local Skills = {}

local VFX = {
    flameRing = [[Abilities\Spells\Human\FlameStrike\FlameStrike1.mdx]],
    flameTarget = [[Abilities\Spells\Human\FlameStrike\FlameStrikeTarget.mdx]],
    flameEmbers = [[Abilities\Spells\Human\FlameStrike\FlameStrikeEmbers.mdx]],
    infernal = [[Units\Demon\Infernal\InfernalBirth.mdx]],
    fireExplode = [[Abilities\Spells\Other\Incinerate\FireLordDeathExplode.mdx]],
    volcano = [[Abilities\Spells\Other\Volcano\VolcanoDeath.mdx]],
    thunderClap = [[Abilities\Spells\Human\Thunderclap\ThunderClapCaster.mdx]],
    markChaos = [[Abilities\Spells\Human\MarkOfChaos\MarkOfChaosTarget.mdx]],
    frostNova = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget.mdx]],
    blizzard = [[Abilities\Spells\Human\Blizzard\BlizzardTarget.mdx]],
    breathFrost = [[Abilities\Spells\Other\BreathOfFrost\BreathOfFrostMissile.mdx]],
    frostDamage = [[Abilities\Spells\Other\FrostDamage\FrostDamage.mdx]],
    holyBolt = [[Abilities\Spells\Human\HolyBolt\HolyBoltSpecialArt.mdx]],
    resurrect = [[Abilities\Spells\Human\Resurrect\ResurrectCaster.mdx]],
    divineShield = [[Abilities\Spells\Human\DivineShield\DivineShieldTarget.mdx]],
    brilliance = [[Abilities\Spells\Human\Brilliance\Brilliance.mdx]],
    phoenixOrb = [[Abilities\Weapons\PhoenixMissile\Phoenix_Missile.mdl]],
    starfallCaster = [[Abilities\Spells\NightElf\Starfall\StarfallCaster.mdx]],
    starfallTarget = [[Abilities\Spells\NightElf\Starfall\StarfallTarget.mdx]],
    monsoonBolt = [[Abilities\Spells\Other\Monsoon\MonsoonBoltTarget.mdx]],
    doomDeath = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]],
    shockwave = [[Abilities\Spells\Orc\Shockwave\ShockwaveMissile.mdx]],
}

-- 注意：MPQ 验证确认 FireLordDeathExplode/Phoenix_Missile 等，以下按 MPQ 实测后缀统一（Phoenix_Missile 为 .mdx）
VFX.phoenixOrb = [[Abilities\Weapons\PhoenixMissile\Phoenix_Missile.mdx]]

---@type table<unit, { baseSpeed:number, token:integer }>
local _slowState = {}

---@type table<unit, { baseSpeed:number, armorBonus:number, token:integer, orbs:effect[] }>
local _shieldState = {}

local _slowTokenSeq = 0
local _shieldTokenSeq = 0

---读取英雄当前等级与总智力（含绿字属性）
---@param caster unit
---@return integer level, number intVal
local function getHeroPower(caster)
    local lv = math.max(1, Core.jass.GetHeroLevel(caster) or 1)
    local intVal = math.max(0, Core.jass.GetHeroInt(caster, true) or 0)
    return lv, intVal
end

---安全修改单位护甲增量（经 Core.Unit.addArmor 走 japi.SetUnitState 扩展接口）
---@param u unit
---@param delta number
local function adjustArmor(u, delta)
    if delta ~= 0 then
        Core.Unit.addArmor(u, delta)
    end
end

---向目标施加可刷新减速，不重复叠加且到期精确恢复基准移速
---@param target unit
---@param ratio number 减速比例 (0..0.9)
---@param duration number 持续秒数
local function applySlow(target, ratio, duration)
    if not Core.Unit.isAlive(target) then
        return
    end

    _slowTokenSeq = _slowTokenSeq + 1
    local token = _slowTokenSeq
    local state = _slowState[target]
    if state == nil then
        local baseSpeed = Core.jass.GetUnitMoveSpeed(target)
        if baseSpeed == nil or baseSpeed <= 0 then
            baseSpeed = 270
        end
        state = { baseSpeed = baseSpeed, token = token }
        _slowState[target] = state
    else
        state.token = token
    end

    local slowedSpeed = math.max(60, state.baseSpeed * (1 - ratio))
    Core.jass.SetUnitMoveSpeed(target, slowedSpeed)

    Core.Timer.after(duration, function()
        local cur = _slowState[target]
        if cur ~= nil and cur.token == token then
            _slowState[target] = nil
            if Core.Unit.isAlive(target) then
                Core.jass.SetUnitMoveSpeed(target, cur.baseSpeed)
            end
        end
    end)
end

---销毁圣炎灵盾环绕火球句柄
---@param orbs effect[]|nil
local function destroyOrbs(orbs)
    if orbs == nil then
        return
    end
    for i = 1, #orbs do
        Core.Effect.destroy(orbs[i])
        orbs[i] = nil
    end
end

---清理或重置指定英雄身上的圣炎灵盾状态
---@param caster unit
local function clearShieldState(caster)
    local entry = _shieldState[caster]
    if entry == nil then
        return
    end
    _shieldState[caster] = nil
    destroyOrbs(entry.orbs)
    if Core.Unit.isAlive(caster) then
        adjustArmor(caster, -entry.armorBonus)
        Core.jass.SetUnitMoveSpeed(caster, entry.baseSpeed)
    end
end

---对圆形范围内敌方单位造成魔法伤害
---@param caster unit 施法者
---@param owner player 施法者玩家
---@param x number 中心X
---@param y number 中心Y
---@param radius number 半径
---@param dmg number 伤害值
---@param onHitFn (fun(target:unit))|nil 命中回调
---@return unit[] 命中单位列表
local function damageEnemiesInRange(caster, owner, x, y, radius, dmg, onHitFn)
    local targets = Core.Unit.enumInRange(x, y, radius, function(u)
        return Core.Unit.isAlive(u)
            and not Core.Unit.isStructure(u)
            and Core.Unit.isEnemy(u, owner)
    end)
    for i = 1, #targets do
        local target = targets[i]
        Core.Unit.damage(caster, target, dmg, true)
        if onHitFn ~= nil then
            onHitFn(target)
        end
    end
    return targets
end

---Q 技能：炽焰陨星（陨落预警 -> 爆裂重击 -> 4圈螺旋火墙 + 3跳焦土灼烧）
---@param caster unit
---@param tx number
---@param ty number
local function castBlazingMeteor(caster, tx, ty)
    local owner = Core.jass.GetOwningPlayer(caster)
    local lv, intVal = getHeroPower(caster)
    local burstDmg = 90 + lv * 18 + intVal * 2.8
    local dotDmg = 25 + lv * 5 + intVal * 0.7

    -- 0.0s 施法与落地预警阵 + 天火陨石
    Core.Effect.onUnit(VFX.markChaos, caster, "origin", 0.9)
    Core.Effect.timed(VFX.flameTarget, tx, ty, 1.3, 1.35)
    Core.Effect.timed(VFX.infernal, tx, ty, 1.4, 1.2)

    -- 0.35s 中心剧烈爆裂与主伤害
    Core.Timer.after(0.35, function()
        if Defense.state.isGameOver then
            return
        end
        Core.Effect.timed(VFX.fireExplode, tx, ty, 1.2, 1.65)
        Core.Effect.timed(VFX.volcano, tx, ty, 1.2, 1.0)
        Core.Effect.timed(VFX.thunderClap, tx, ty, 1.0, 1.3)

        local hits = damageEnemiesInRange(caster, owner, tx, ty, 280, burstDmg, function(target)
            Core.Effect.onUnit(VFX.flameEmbers, target, "chest", 0.9)
        end)
        if #hits > 0 then
            Core.Effect.floatText(string.format("陨星 %d!", math.floor(burstDmg)), tx, ty, {
                r = 255, g = 90, b = 40, size = 0.026,
            })
        end
    end)

    -- 0.45s 起扩散 4 圈螺旋烈焰阵
    local ringStep = 0
    Core.Timer.after(0.45, function()
        Core.Timer.every(0.15, function()
            ringStep = ringStep + 1
            if ringStep > 4 or Defense.state.isGameOver then
                return false
            end
            local radius = 110 + (ringStep - 1) * 60
            local count = 6 + ringStep * 2
            for i = 1, count do
                local deg = ((i - 1) / count) * 360 + ringStep * 22
                local px, py = Core.Util.polarOffset(tx, ty, radius, deg)
                Core.Effect.timed(VFX.flameRing, px, py, 0.75, 0.7)
            end
            if ringStep >= 4 then
                return false
            end
        end)
    end)

    -- 0.75s 起每 0.4s 共 3 次焦土灼烧
    local burnTick = 0
    Core.Timer.after(0.75, function()
        Core.Timer.every(0.4, function()
            burnTick = burnTick + 1
            if burnTick > 3 or Defense.state.isGameOver then
                return false
            end
            for i = 1, 5 do
                local deg = ((i - 1) / 5) * 360 + burnTick * 30
                local px, py = Core.Util.polarOffset(tx, ty, 180, deg)
                Core.Effect.timed(VFX.flameEmbers, px, py, 0.65, 1.1)
            end
            damageEnemiesInRange(caster, owner, tx, ty, 300, dotDmg)
            if burnTick >= 3 then
                return false
            end
        end)
    end)
end

---W 技能：极寒星阵（六芒冰阵展开 -> 4波旋转暴雪+40%减速 -> 终结冰晶碎裂）
---@param caster unit
---@param tx number
---@param ty number
local function castFrostArray(caster, tx, ty)
    local owner = Core.jass.GetOwningPlayer(caster)
    local lv, intVal = getHeroPower(caster)
    local waveDmg = 42 + lv * 8 + intVal * 1.2
    local shatterDmg = 65 + lv * 12 + intVal * 1.5

    -- 0.0s 六角星阵初始化
    Core.Effect.timed(VFX.blizzard, tx, ty, 1.3, 1.4)
    for i = 1, 6 do
        local px, py = Core.Util.polarOffset(tx, ty, 240, (i - 1) * 60)
        Core.Effect.timed(VFX.frostNova, px, py, 1.0, 0.9)
    end

    -- 0.15s 起共 4 波旋转暴雪（每 0.30s）
    local waveStep = 0
    Core.Timer.after(0.15, function()
        Core.Timer.every(0.3, function()
            waveStep = waveStep + 1
            if waveStep > 4 or Defense.state.isGameOver then
                return false
            end

            for i = 1, 6 do
                local deg = (i - 1) * 60 + waveStep * 25
                local dist = 100 + (waveStep % 2) * 110
                local px, py = Core.Util.polarOffset(tx, ty, dist, deg)
                Core.Effect.timed(VFX.blizzard, px, py, 0.7, 1.0)
            end
            for i = 1, 3 do
                local deg = (i - 1) * 120 + waveStep * 40
                local px, py = Core.Util.polarOffset(tx, ty, 200, deg)
                Core.Effect.timed(VFX.breathFrost, px, py, 0.65, 1.1)
            end

            damageEnemiesInRange(caster, owner, tx, ty, 320, waveDmg, function(target)
                applySlow(target, 0.40, 3.0)
                Core.Effect.onUnit(VFX.frostDamage, target, "chest", 0.8)
            end)

            if waveStep >= 4 then
                return false
            end
        end)
    end)

    -- 1.40s 终结冰晶碎裂
    Core.Timer.after(1.40, function()
        if Defense.state.isGameOver then
            return
        end
        Core.Effect.timed(VFX.frostNova, tx, ty, 1.1, 1.8)
        for i = 1, 8 do
            local px, py = Core.Util.polarOffset(tx, ty, 220, (i - 1) * 45)
            Core.Effect.timed(VFX.frostNova, px, py, 0.9, 1.0)
        end
        local hits = damageEnemiesInRange(caster, owner, tx, ty, 330, shatterDmg, function(target)
            applySlow(target, 0.40, 3.0)
        end)
        if #hits > 0 then
            Core.Effect.floatText(string.format("冰晶碎裂 %d!", math.floor(shatterDmg)), tx, ty, {
                r = 110, g = 220, b = 255, size = 0.025,
            })
        end
    end)
end

---E 技能：圣炎灵盾（瞬间治疗 + +6护甲/+20%移速5秒 + 4颗3D环绕凤凰火球与10次灼烧脉冲）
---@param caster unit
local function castHolyFlameShield(caster)
    local owner = Core.jass.GetOwningPlayer(caster)
    local lv, intVal = getHeroPower(caster)
    local healAmount = 140 + lv * 25 + intVal * 3.5
    local pulseDmg = 28 + lv * 6 + intVal * 0.9
    local duration = 5.0
    local armorBonus = 6
    local speedRatio = 0.20

    -- 先清理旧的护盾/火球，避免反复释放叠加护甲或泄露特效句柄
    clearShieldState(caster)

    local hx, hy = Core.Unit.getXY(caster)
    Core.Unit.heal(caster, healAmount)
    Core.Effect.onUnit(VFX.holyBolt, caster, "origin", 1.1)
    Core.Effect.timed(VFX.resurrect, hx, hy, 1.2, 1.2)
    Core.Effect.onUnit(VFX.divineShield, caster, "origin", duration)
    Core.Effect.onUnit(VFX.brilliance, caster, "origin", duration)
    Core.Effect.floatText(string.format("+%d 生命!", math.floor(healAmount)), hx, hy, {
        r = 110, g = 255, b = 140, size = 0.024,
    })

    local baseSpeed = Core.jass.GetUnitMoveSpeed(caster)
    if baseSpeed == nil or baseSpeed <= 0 then
        baseSpeed = 320
    end
    adjustArmor(caster, armorBonus)
    Core.jass.SetUnitMoveSpeed(caster, baseSpeed * (1 + speedRatio))

    _shieldTokenSeq = _shieldTokenSeq + 1
    local token = _shieldTokenSeq
    local orbs = {}
    for i = 1, 4 do
        local deg = (i - 1) * 90
        local ox, oy = Core.Util.polarOffset(hx, hy, 175, deg)
        orbs[i] = Core.Effect.create(VFX.phoenixOrb, ox, oy, { scale = 1.25, z = 60 })
    end

    _shieldState[caster] = {
        baseSpeed = baseSpeed,
        armorBonus = armorBonus,
        token = token,
        orbs = orbs,
    }

    -- 每 0.05s 更新 4 颗火球 3D 旋转轨迹，每 10 帧（0.5s）触发一次灼烧脉冲（共 10 次）
    local step = 0
    local maxSteps = 100
    Core.Timer.every(0.05, function()
        local entry = _shieldState[caster]
        if entry == nil or entry.token ~= token then
            return false
        end
        if Defense.state.isGameOver or not Core.Unit.isAlive(caster) or step >= maxSteps then
            clearShieldState(caster)
            return false
        end

        step = step + 1
        local cx, cy = Core.Unit.getXY(caster)
        local baseAngle = step * 9
        for i = 1, 4 do
            local orb = entry.orbs[i]
            if orb ~= nil then
                local deg = baseAngle + (i - 1) * 90
                local ox, oy = Core.Util.polarOffset(cx, cy, 175, deg)
                local oz = 55 + 25 * math.sin(math.rad(deg * 2))
                Core.Effect.move(orb, ox, oy, oz)
            end
        end

        if step % 10 == 0 then
            damageEnemiesInRange(caster, owner, cx, cy, 260, pulseDmg, function(target)
                Core.Effect.onUnit(VFX.flameEmbers, target, "chest", 0.6)
            end)
        end

        if step >= maxSteps then
            clearShieldState(caster)
            return false
        end
    end)
end

---R 技能：星辰天罚（苍穹十芒星阵 -> 2.6秒12帧天雷星陨齐射 + 6跳轰击 -> 终焉超新星大爆裂）
---@param caster unit
---@param tx number
---@param ty number
local function castAstralJudgment(caster, tx, ty)
    local owner = Core.jass.GetOwningPlayer(caster)
    local lv, intVal = getHeroPower(caster)
    local tickDmg = 58 + lv * 14 + intVal * 1.8
    local finaleDmg = 160 + lv * 35 + intVal * 4.5

    local skyPool = { VFX.starfallTarget, VFX.monsoonBolt, VFX.infernal }

    -- 0.0s 中心星坠主阵 + 半径 380 十点星芒阵
    Core.Effect.timed(VFX.starfallCaster, tx, ty, 2.8, 2.0)
    for i = 1, 10 do
        local deg = (i - 1) * 36
        local px, py = Core.Util.polarOffset(tx, ty, 380, deg)
        Core.Effect.timed(VFX.holyBolt, px, py, 1.0, 1.1)
        Core.Effect.timed(VFX.starfallTarget, px, py, 1.1, 0.9)
    end

    -- 0.2s ~ 2.6s 每 0.2s 共 12 帧天罚轰击（确定性黄金角螺旋落点，保持多人绝对同步）
    local frameIdx = 0
    Core.Timer.after(0.2, function()
        Core.Timer.every(0.2, function()
            frameIdx = frameIdx + 1
            if frameIdx > 12 or Defense.state.isGameOver then
                return false
            end

            for k = 1, 3 do
                local deg = frameIdx * 137.508 + (k - 1) * 120
                local radius = 70 + ((frameIdx * 79 + k * 97) % 310)
                local px, py = Core.Util.polarOffset(tx, ty, radius, deg)
                local model = skyPool[((frameIdx + k) % 3) + 1]
                Core.Effect.timed(model, px, py, 0.9, 1.1)
            end

            -- 穿插外圈火柱渲染天火阵势
            local fDeg = frameIdx * 30
            local fx1, fy1 = Core.Util.polarOffset(tx, ty, 330, fDeg)
            local fx2, fy2 = Core.Util.polarOffset(tx, ty, 330, fDeg + 180)
            Core.Effect.timed(VFX.flameRing, fx1, fy1, 0.75, 0.85)
            Core.Effect.timed(VFX.flameRing, fx2, fy2, 0.75, 0.85)

            -- 每 0.4s（偶数帧，共 6 跳）结算一次范围轰击与 30% 微减速
            if frameIdx % 2 == 0 then
                damageEnemiesInRange(caster, owner, tx, ty, 400, tickDmg, function(target)
                    applySlow(target, 0.30, 1.0)
                end)
            end

            if frameIdx >= 12 then
                return false
            end
        end)
    end)

    -- 2.75s 终焉超新星大爆裂
    Core.Timer.after(2.75, function()
        if Defense.state.isGameOver then
            return
        end
        Core.Effect.timed(VFX.doomDeath, tx, ty, 1.5, 1.8)
        Core.Effect.timed(VFX.fireExplode, tx, ty, 1.5, 2.2)
        Core.Effect.timed(VFX.resurrect, tx, ty, 1.4, 1.8)

        for i = 1, 12 do
            local deg = (i - 1) * 30
            local px, py = Core.Util.polarOffset(tx, ty, 290, deg)
            local edgeModel = (i % 2 == 0) and VFX.shockwave or VFX.starfallTarget
            Core.Effect.timed(edgeModel, px, py, 1.0, 1.1)
        end

        local hits = damageEnemiesInRange(caster, owner, tx, ty, 420, finaleDmg)
        if #hits > 0 then
            Core.Effect.floatText(string.format("天罚终焉 %d!", math.floor(finaleDmg)), tx, ty, {
                r = 255, g = 215, b = 40, size = 0.028,
            })
        end
    end)
end

---初始化 4 个自定义技能事件及单位死亡清理
function Skills.init()
    Core.Event.onSpellEffect(Config.skills.q, function(caster, _, tx, ty)
        castBlazingMeteor(caster, tx, ty)
    end)
    Core.Event.onSpellEffect(Config.skills.w, function(caster, _, tx, ty)
        castFrostArray(caster, tx, ty)
    end)
    Core.Event.onSpellEffect(Config.skills.e, function(caster)
        castHolyFlameShield(caster)
    end)
    Core.Event.onSpellEffect(Config.skills.r, function(caster, _, tx, ty)
        castAstralJudgment(caster, tx, ty)
    end)

    Core.Event.onUnitDeath(function(dyingUnit)
        _slowState[dyingUnit] = nil
        if _shieldState[dyingUnit] ~= nil then
            clearShieldState(dyingUnit)
        end
    end)

    Core.Log.info("[Skills] 已注册 4 个自定义英雄技能 (Q/W/E/R)")
end

return Skills
