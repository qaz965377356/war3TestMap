---玩家英雄 4 个自定义技能（Q/W/E/R）与多段华丽特效结算模块
---所有特效路径均已在 War3 1.27a MPQ 实测存在，并严格回收持久句柄防止泄露

local Bridge = require "bridge.engine_bridge"
local SkillsConfig = require "config.skills_cfg"
local Match = require "core.match_state"
local Damage = require "core.damage_pipeline"
local BuffManager = require "core.buff_manager"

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
    warStomp = [[Abilities\Spells\Orc\WarStomp\WarStompCaster.mdx]],
    whirlwind = [[Abilities\Spells\NightElf\Whirlwind\WhirlwindCaster.mdx]],
    innerFire = [[Abilities\Spells\Human\InnerFire\InnerFireTarget.mdl]],
    frostOrb = [[Abilities\Weapons\FrostWyrm\FrostWyrmMissile.mdl]],
    fireBurst = [[common\models\VfxSpellFireBurst.mdx]],
    frostCircle = [[common\models\VfxSpellFrostNova.mdx]],
    holyAura = [[common\models\VfxSpellHolyAura.mdx]],
}

-- Buff key：技能减速 / 圣炎灵盾（生命周期承载于 core.buff_manager，死亡自动回收）
local KEY_SLOW = "skill_slow"
local KEY_HOLY_SHIELD = "skill_holy_shield"

---读取英雄当前等级与总智力（含绿字属性）
---@param caster unit
---@return integer level, number intVal
local function getHeroPower(caster)
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local intVal = math.max(0, Bridge.Hero.getInt(caster, true) or 0)
    return lv, intVal
end

-- 圣炎灵盾临时护甲改用原生物品护甲技能：AId5(+5) + AId1(+1)
-- 说明：japi.SetUnitState 对护甲(0x20)在该环境下不生效，直接附加护甲能力最可靠
local SHIELD_ARMOR_ABILITIES = { "AId5", "AId1" }

---为英雄临时附加护甲技能，返回实际成功添加的技能ID列表
---@param caster unit
---@return integer[]
local function addShieldArmor(caster)
    local added = {}
    for i = 1, #SHIELD_ARMOR_ABILITIES do
        local abilId = SHIELD_ARMOR_ABILITIES[i]
        local numId = Bridge.Util.s2id(abilId)
        if Bridge.Unit.getAbilityLevel(caster, numId) <= 0 then
            Bridge.Unit.addAbility(caster, abilId, 1)
            if Bridge.Unit.getAbilityLevel(caster, numId) > 0 then
                added[#added + 1] = numId
            end
        end
    end
    return added
end

---移除临时附加的护甲技能
---@param caster unit
---@param added integer[]|nil
local function removeShieldArmor(caster, added)
    if added == nil then
        return
    end
    for i = 1, #added do
        Bridge.Unit.removeAbility(caster, added[i])
    end
end

---向目标施加可刷新减速（承载于统一 Buff 引擎：重复命中刷新时长，到期/死亡精确恢复基准移速）
---@param target unit
---@param ratio number 减速比例 (0..0.9)
---@param duration number 持续秒数
local function applySlow(target, ratio, duration)
    if not Bridge.Unit.isAlive(target) then
        return
    end
    BuffManager.apply(target, {
        key = KEY_SLOW,
        duration = duration,
        data = { ratio = ratio },
        onAttach = function(handle)
            local baseSpeed = Bridge.Unit.getMoveSpeed(handle.target)
            if baseSpeed == nil or baseSpeed <= 0 then
                baseSpeed = 270
            end
            handle.data.baseSpeed = baseSpeed
            Bridge.Unit.setMoveSpeed(handle.target, math.max(60, baseSpeed * (1 - handle.data.ratio)))
        end,
        onDetach = function(handle)
            if Bridge.Unit.isAlive(handle.target) and handle.data.baseSpeed ~= nil then
                Bridge.Unit.setMoveSpeed(handle.target, handle.data.baseSpeed)
            end
        end,
    })
end

---向目标施加技能减速（暗金特效 frost_echo 等外部系统复用入口）
---@param target unit
---@param ratio number 减速比例 (0..0.9)
---@param duration number 持续秒数
function Skills.applySlow(target, ratio, duration)
    applySlow(target, ratio, duration)
end

---销毁圣炎灵盾环绕火球句柄
---@param orbs effect[]|nil
local function destroyOrbs(orbs)
    if orbs == nil then
        return
    end
    for i = 1, #orbs do
        Bridge.Effect.destroy(orbs[i])
        orbs[i] = nil
    end
end

---清理或重置指定英雄身上的圣炎灵盾状态（特效/护甲/移速回收由 Buff onDetach 完成）
---@param caster unit
local function clearShieldState(caster)
    BuffManager.remove(caster, KEY_HOLY_SHIELD)
end

---对圆形范围内敌方单位造成魔法伤害
---@param caster unit 施法者
---@param owner player 施法者玩家
---@param x number 中心X
---@param y number 中心Y
---@param radius number 半径
---@param dmg number 伤害值
---@param onHitFn (fun(target:unit))|nil 命中回调
---@param critMult number|nil 法术暴击倍率（Damage.rollSpellCrit 判定结果，默认 1）
---@param element string|nil 伤害元素（"fire"/"frost"/nil=无属性；参与元素反应）
---@return unit[] 命中单位列表
local function damageEnemiesInRange(caster, owner, x, y, radius, dmg, onHitFn, critMult, element)
    local targets = Bridge.Unit.enumInRange(x, y, radius, function(u)
        return Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isStructure(u)
            and Bridge.Unit.isEnemy(u, owner)
    end)
    -- 经统一伤害框架：元素反应（融化/灵息）→ 法术暴击 → 引擎护甲减免 → 元素附着
    for i = 1, #targets do
        local target = targets[i]
        Damage.fire {
            source = caster, target = target,
            amount = dmg,
            type = Damage.TYPE_MAGIC,
            element = element,
            spellCritMult = critMult,
        }
        if onHitFn ~= nil then
            onHitFn(target)
        end
    end
    return targets
end

---沿圆环放置朝外发散的方向性特效（方向从环心指向特效位置，视觉与位置严格一致）
---@param x number 环心X
---@param y number 环心Y
---@param radius number 环半径
---@param count number 特效数量
---@param modelPath string 模型路径
---@param opts { angleOffset:number|nil, duration:number|nil, scale:number|nil }|nil
local function radialDirectionalRing(x, y, radius, count, modelPath, opts)
    local cfg = opts or {}
    local duration = cfg.duration or 0.7
    local scale = cfg.scale or 1.0
    for i = 1, count do
        local deg = (i - 1) * 360 / count + (cfg.angleOffset or 0)
        local px, py = Bridge.Util.polarOffset(x, y, radius, deg)
        Bridge.Effect.timed(modelPath, px, py, duration, { scale = scale, yawDeg = deg }, { core = true })
    end
end

---Q 技能：炽焰陨星（陨落预警 -> 爆裂重击 -> 4圈螺旋火墙 + 3跳焦土灼烧）
---@param caster unit
---@param tx number
---@param ty number
local function castBlazingMeteor(caster, tx, ty)
    local owner = Bridge.Player.owner(caster)
    local lv, intVal = getHeroPower(caster)
    local critMult = Damage.rollSpellCrit(caster, tx, ty)
    local burstDmg = 90 + lv * 18 + intVal * 2.8
    local dotDmg = 25 + lv * 5 + intVal * 0.7

    -- 0.0s 施法与落地预警阵 + 天火陨石
    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Effect.onUnit(VFX.markChaos, caster, "origin", 0.9)
    Bridge.Effect.timed(VFX.flameTarget, tx, ty, 1.3, 1.35, { core = true })
    Bridge.Effect.timed(VFX.infernal, tx, ty, 1.4, 1.25, { core = true })
    Bridge.Effect.floatText("炽焰陨星!", tx, ty, { r = 255, g = 120, b = 45, size = 0.025, z = 60 })

    -- 0.35s 中心剧烈爆裂与主伤害
    Bridge.Timer.after(0.35, function()
        if Match.isOver() then
            return
        end
        Bridge.Effect.timed(VFX.fireExplode, tx, ty, 1.2, 1.7, { core = true })
        Bridge.Effect.timed(VFX.fireBurst, tx, ty, 0.95, 280 / 200, { core = true })
        Bridge.Effect.timed(VFX.volcano, tx, ty, 1.2, 1.05, { core = true })
        Bridge.Effect.timed(VFX.thunderClap, tx, ty, 1.0, 1.3, { core = true })

        local hits = damageEnemiesInRange(caster, owner, tx, ty, 280, burstDmg, function(target)
            Bridge.Effect.onUnit(VFX.flameEmbers, target, "chest", 0.9)
        end, critMult, "fire")
        if #hits > 0 then
            Bridge.Effect.floatText(string.format("陨星 %d!", math.floor(burstDmg)), tx, ty, {
                r = 255, g = 90, b = 40, size = 0.026,
            })
        end
    end)

    -- 0.45s 起扩散 4 圈螺旋烈焰阵
    local ringStep = 0
    Bridge.Timer.after(0.45, function()
        Bridge.Timer.every(0.15, function()
            ringStep = ringStep + 1
            if ringStep > 4 or Match.isOver() then
                return false
            end
            local radius = 110 + (ringStep - 1) * 60
            local count = 6 + ringStep * 2
            for i = 1, count do
                local deg = ((i - 1) / count) * 360 + ringStep * 22
                local px, py = Bridge.Util.polarOffset(tx, ty, radius, deg)
                Bridge.Effect.timed(VFX.flameRing, px, py, 0.75, 0.7)
            end
            if ringStep >= 4 then
                return false
            end
        end)
    end)

    -- 0.75s 起每 0.4s 共 3 次焦土灼烧
    local burnTick = 0
    Bridge.Timer.after(0.75, function()
        Bridge.Timer.every(0.4, function()
            burnTick = burnTick + 1
            if burnTick > 3 or Match.isOver() then
                return false
            end
            for i = 1, 5 do
                local deg = ((i - 1) / 5) * 360 + burnTick * 30
                local px, py = Bridge.Util.polarOffset(tx, ty, 180, deg)
                Bridge.Effect.timed(VFX.flameEmbers, px, py, 0.65, 1.1)
            end
            damageEnemiesInRange(caster, owner, tx, ty, 300, dotDmg, nil, critMult, "fire")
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
    local owner = Bridge.Player.owner(caster)
    local lv, intVal = getHeroPower(caster)
    local critMult = Damage.rollSpellCrit(caster, tx, ty)
    local waveDmg = 42 + lv * 8 + intVal * 1.2
    local shatterDmg = 65 + lv * 12 + intVal * 1.5

    -- 0.0s 六角星阵初始化
    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Effect.onUnit(VFX.brilliance, caster, "origin", 0.8)
    Bridge.Effect.timed(VFX.blizzard, tx, ty, 1.3, 1.45, { core = true })
    Bridge.Effect.floatText("极寒星阵!", tx, ty, { r = 110, g = 220, b = 255, size = 0.025, z = 60 })
    for i = 1, 6 do
        local px, py = Bridge.Util.polarOffset(tx, ty, 240, (i - 1) * 60)
        Bridge.Effect.timed(VFX.frostNova, px, py, 1.0, 0.95, { core = true })
    end

    -- 0.15s 起共 4 波旋转暴雪（每 0.30s）
    local waveStep = 0
    Bridge.Timer.after(0.15, function()
        Bridge.Timer.every(0.3, function()
            waveStep = waveStep + 1
            if waveStep > 4 or Match.isOver() then
                return false
            end

            for i = 1, 6 do
                local deg = (i - 1) * 60 + waveStep * 25
                local dist = 100 + (waveStep % 2) * 110
                local px, py = Bridge.Util.polarOffset(tx, ty, dist, deg)
                Bridge.Effect.timed(VFX.blizzard, px, py, 0.7, 1.0)
            end
            for i = 1, 3 do
                local deg = (i - 1) * 120 + waveStep * 40
                local px, py = Bridge.Util.polarOffset(tx, ty, 200, deg)
                Bridge.Effect.timed(VFX.breathFrost, px, py, 0.65, 1.1)
            end

            damageEnemiesInRange(caster, owner, tx, ty, 320, waveDmg, function(target)
                applySlow(target, 0.40, 3.0)
                Bridge.Effect.onUnit(VFX.frostDamage, target, "chest", 0.8)
            end, critMult, "frost")

            if waveStep >= 4 then
                return false
            end
        end)
    end)

    -- 1.40s 终结冰晶碎裂
    Bridge.Timer.after(1.40, function()
        if Match.isOver() then
            return
        end
        Bridge.Effect.timed(VFX.frostNova, tx, ty, 1.1, 1.85, { core = true })
        Bridge.Effect.timed(VFX.frostCircle, tx, ty, 1.05, 330 / 220, { core = true })
        for i = 1, 8 do
            local px, py = Bridge.Util.polarOffset(tx, ty, 220, (i - 1) * 45)
            Bridge.Effect.timed(VFX.frostNova, px, py, 0.9, 1.0, { core = true })
        end
        local hits = damageEnemiesInRange(caster, owner, tx, ty, 330, shatterDmg, function(target)
            applySlow(target, 0.40, 3.0)
        end, critMult, "frost")
        if #hits > 0 then
            Bridge.Effect.floatText(string.format("冰晶碎裂 %d!", math.floor(shatterDmg)), tx, ty, {
                r = 110, g = 220, b = 255, size = 0.025,
            })
        end
    end)
end

---E 技能：圣炎灵盾（瞬间治疗 + +6护甲/+20%移速5秒 + 4颗3D环绕凤凰火球与10次灼烧脉冲）
---@param caster unit
local function castHolyFlameShield(caster)
    local owner = Bridge.Player.owner(caster)
    local lv, intVal = getHeroPower(caster)
    local healAmount = 140 + lv * 25 + intVal * 3.5
    local pulseDmg = 28 + lv * 6 + intVal * 0.9
    local duration = 5.0
    local armorBonus = 6
    local speedRatio = 0.20

    -- 先清理旧的护盾/火球，避免反复释放叠加护甲或泄露特效句柄
    clearShieldState(caster)

    local hx, hy = Bridge.Unit.getXY(caster)
    local critMult = Damage.rollSpellCrit(caster, hx, hy)
    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Unit.heal(caster, healAmount)
    Bridge.Effect.onUnit(VFX.holyBolt, caster, "origin", 1.1)
    Bridge.Effect.timed(VFX.resurrect, hx, hy, 1.2, 1.3, { core = true })
    Bridge.Effect.onUnit(VFX.divineShield, caster, "origin", duration)
    Bridge.Effect.onUnit(VFX.brilliance, caster, "origin", duration)
    Bridge.Effect.timed(VFX.holyAura, hx, hy, 1.4, 260 / 180, { core = true })
    Bridge.Effect.floatText(string.format("圣炎灵盾 +%d!", math.floor(healAmount)), hx, hy, {
        r = 110, g = 255, b = 140, size = 0.025, z = 60,
    })

    local baseSpeed = Bridge.Unit.getMoveSpeed(caster)
    if baseSpeed == nil or baseSpeed <= 0 then
        baseSpeed = 320
    end

    -- 圣盾状态承载于统一 Buff 引擎：onAttach 挂护甲/加速/火球，onTick 驱动轨迹与脉冲，onDetach 全量回收
    BuffManager.apply(caster, {
        key = KEY_HOLY_SHIELD,
        duration = duration,
        interval = 0.05,
        data = {
            owner = owner,
            pulseDmg = pulseDmg,
            critMult = critMult,
            baseSpeed = baseSpeed,
            speedRatio = speedRatio,
            armorAbils = nil,
            orbs = {},
            step = 0,
            maxSteps = 100, -- 100 帧 × 0.05s = 5s
        },
        onAttach = function(handle)
            handle.data.armorAbils = addShieldArmor(handle.target)
            Bridge.Unit.setMoveSpeed(handle.target, handle.data.baseSpeed * (1 + handle.data.speedRatio))
            local ox0, oy0 = Bridge.Unit.getXY(handle.target)
            for i = 1, 4 do
                local deg = (i - 1) * 90
                local ox, oy = Bridge.Util.polarOffset(ox0, oy0, 175, deg)
                handle.data.orbs[i] = Bridge.Effect.create(VFX.phoenixOrb, ox, oy, { scale = 1.25, z = 60 })
            end
        end,
        onTick = function(handle)
            local cx, cy = Bridge.Unit.getXY(handle.target)
            handle.data.step = handle.data.step + 1
            local baseAngle = handle.data.step * 9
            for i = 1, 4 do
                local orb = handle.data.orbs[i]
                if orb ~= nil then
                    local deg = baseAngle + (i - 1) * 90
                    local ox, oy = Bridge.Util.polarOffset(cx, cy, 175, deg)
                    local oz = 55 + 25 * math.sin(math.rad(deg * 2))
                    Bridge.Effect.move(orb, ox, oy, oz)
                end
            end
            -- 每 10 帧（0.5s）触发一次灼烧脉冲
            if handle.data.step % 10 == 0 then
                damageEnemiesInRange(handle.target, handle.data.owner, cx, cy, 260, handle.data.pulseDmg, function(target)
                    Bridge.Effect.onUnit(VFX.flameEmbers, target, "chest", 0.6)
                end, handle.data.critMult)
            end
            if handle.data.step >= handle.data.maxSteps then
                return false -- 返回 false 由 Buff 引擎执行 onDetach 收尾
            end
        end,
        onDetach = function(handle)
            destroyOrbs(handle.data.orbs)
            removeShieldArmor(handle.target, handle.data.armorAbils)
            -- 圣盾临时护甲移除后，通知装备系统重新断言装备护甲（护甲技能池共用 AId 系列）
            Bridge.Event.emit("eq_armor_restore", handle.target)
            if Bridge.Unit.isAlive(handle.target) then
                Bridge.Unit.setMoveSpeed(handle.target, handle.data.baseSpeed)
            end
        end,
    })
end

---R 技能：星辰天罚（苍穹十芒星阵 -> 2.6秒12帧天雷星陨齐射 + 6跳轰击 -> 终焉超新星大爆裂）
---@param caster unit
---@param tx number
---@param ty number
local function castAstralJudgment(caster, tx, ty)
    local owner = Bridge.Player.owner(caster)
    local lv, intVal = getHeroPower(caster)
    local critMult = Damage.rollSpellCrit(caster, tx, ty)
    local tickDmg = 58 + lv * 14 + intVal * 1.8
    local finaleDmg = 160 + lv * 35 + intVal * 4.5

    local skyPool = { VFX.starfallTarget, VFX.monsoonBolt, VFX.infernal }

    -- 0.0s 中心星坠主阵 + 半径 380 十点星芒阵
    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Effect.onUnit(VFX.starfallCaster, caster, "origin", 1.0)
    Bridge.Effect.timed(VFX.starfallCaster, tx, ty, 2.8, 2.0, { core = true })
    Bridge.Effect.floatText("星辰天罚!", tx, ty, { r = 255, g = 215, b = 60, size = 0.028, z = 68 })
    for i = 1, 10 do
        local deg = (i - 1) * 36
        local px, py = Bridge.Util.polarOffset(tx, ty, 380, deg)
        Bridge.Effect.timed(VFX.holyBolt, px, py, 1.0, 1.1, { core = true })
        Bridge.Effect.timed(VFX.starfallTarget, px, py, 1.1, 0.9, { core = true })
    end

    -- 0.2s ~ 2.6s 每 0.2s 共 12 帧天罚轰击（确定性黄金角螺旋落点，保持多人绝对同步）
    local frameIdx = 0
    Bridge.Timer.after(0.2, function()
        Bridge.Timer.every(0.2, function()
            frameIdx = frameIdx + 1
            if frameIdx > 12 or Match.isOver() then
                return false
            end

            for k = 1, 3 do
                local deg = frameIdx * 137.508 + (k - 1) * 120
                local radius = 70 + ((frameIdx * 79 + k * 97) % 310)
                local px, py = Bridge.Util.polarOffset(tx, ty, radius, deg)
                local model = skyPool[((frameIdx + k) % 3) + 1]
                Bridge.Effect.timed(model, px, py, 0.9, 1.1)
            end

            -- 穿插外圈火柱渲染天火阵势
            local fDeg = frameIdx * 30
            local fx1, fy1 = Bridge.Util.polarOffset(tx, ty, 330, fDeg)
            local fx2, fy2 = Bridge.Util.polarOffset(tx, ty, 330, fDeg + 180)
            Bridge.Effect.timed(VFX.flameRing, fx1, fy1, 0.75, 0.85)
            Bridge.Effect.timed(VFX.flameRing, fx2, fy2, 0.75, 0.85)

            -- 每 0.4s（偶数帧，共 6 跳）结算一次范围轰击与 30% 微减速
            if frameIdx % 2 == 0 then
                damageEnemiesInRange(caster, owner, tx, ty, 400, tickDmg, function(target)
                    applySlow(target, 0.30, 1.0)
                end, critMult, "fire")
            end

            if frameIdx >= 12 then
                return false
            end
        end)
    end)

    -- 2.75s 终焉超新星大爆裂
    Bridge.Timer.after(2.75, function()
        if Match.isOver() then
            return
        end
        Bridge.Effect.timed(VFX.doomDeath, tx, ty, 1.5, 1.85, { core = true })
        Bridge.Effect.timed(VFX.fireExplode, tx, ty, 1.5, 2.2, { core = true })
        Bridge.Effect.timed(VFX.resurrect, tx, ty, 1.4, 1.8, { core = true })

        for i = 1, 12 do
            local deg = (i - 1) * 30
            local px, py = Bridge.Util.polarOffset(tx, ty, 290, deg)
            local edgeModel = (i % 2 == 0) and VFX.shockwave or VFX.starfallTarget
            Bridge.Effect.timed(edgeModel, px, py, 1.0, 1.1)
        end

        local hits = damageEnemiesInRange(caster, owner, tx, ty, 420, finaleDmg, nil, critMult, "fire")
        if #hits > 0 then
            Bridge.Effect.floatText(string.format("天罚终焉 %d!", math.floor(finaleDmg)), tx, ty, {
                r = 255, g = 215, b = 40, size = 0.028,
            })
        end
    end)
end

-- 注意：MPQ 验证确认 FireLordDeathExplode/Phoenix_Missile 等，以下按 MPQ 实测后缀统一（Phoenix_Missile 为 .mdx）
VFX.phoenixOrb = [[Abilities\Weapons\PhoenixMissile\Phoenix_Missile.mdx]]

---初始化自定义技能事件及单位死亡清理
function Skills.init()
    local mountain = require "modules.skills.hero_mountain"
    local mountainType = Bridge.Util.s2id("Hmkg")
    mountain.init()
    local gale = require "modules.skills.hero_gale"
    gale.init()
    local warlord = require "modules.skills.hero_warlord"
    warlord.init()
    local dragonknight = require "modules.skills.hero_dragonknight"
    dragonknight.init()
    local ranger = require "modules.skills.hero_ranger"
    ranger.init()
    Bridge.Event.onSpellEffect(SkillsConfig.skills.q, function(caster, _, tx, ty)
        -- 共用通魔槽和冷却，只在山丘之王自己的施法事件上替换陨星。
        if Bridge.Unit.typeId(caster) == mountainType then
            return mountain.cast(caster, tx, ty)
        end
        castBlazingMeteor(caster, tx, ty)
    end)
    Bridge.Event.onSpellEffect(SkillsConfig.skills.w, function(caster, _, tx, ty)
        castFrostArray(caster, tx, ty)
    end)
    Bridge.Event.onSpellEffect(SkillsConfig.skills.e, function(caster)
        castHolyFlameShield(caster)
    end)
    Bridge.Event.onSpellEffect(SkillsConfig.skills.r, function(caster, _, tx, ty)
        castAstralJudgment(caster, tx, ty)
    end)

    Bridge.Log.info("[Skills] 已注册 12 个自定义英雄技能（烈阳/山丘、破军 hero_warlord、疾风 hero_gale）")
end

return Skills
