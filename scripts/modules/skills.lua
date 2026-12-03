---玩家英雄 4 个自定义技能（Q/W/E/R）与多段华丽特效结算模块
---所有特效路径均已在 War3 1.27a MPQ 实测存在，并严格回收持久句柄防止泄露

local Bridge = require "bridge.engine_bridge"
local Config = require "config.init"
local Defense = require "modules.defense"
local Equipment = require "modules.equip_system"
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
}

-- 护甲技能组合表（{数值, 技能ID}，与装备系统同池；降序贪心可表示 0..30 全部整数）
local ARMOR_ABILITY_SET = {
    { 8, "AId8" },
    { 7, "AId7" },
    { 5, "AId5" },
    { 4, "AId4" },
    { 3, "AId3" },
    { 2, "AId2" },
    { 1, "AId1" },
}

---按数值为英雄临时添加护甲技能，返回实际添加的技能ID列表（到期由调用方移除）
---@param caster unit
---@param total integer 护甲加值
---@return integer[]
local function addArmorValue(caster, total)
    local added = {}
    local remaining = total
    for i = 1, #ARMOR_ABILITY_SET do
        local value = ARMOR_ABILITY_SET[i][1]
        if remaining >= value then
            remaining = remaining - value
            local abilId = ARMOR_ABILITY_SET[i][2]
            local numId = Bridge.Util.s2id(abilId)
            if Bridge.Unit.getAbilityLevel(caster, numId) <= 0 then
                Bridge.Unit.addAbility(caster, abilId, 1)
                if Bridge.Unit.getAbilityLevel(caster, numId) > 0 then
                    added[#added + 1] = numId
                end
            end
        end
    end
    return added
end

-- 注意：MPQ 验证确认 FireLordDeathExplode/Phoenix_Missile 等，以下按 MPQ 实测后缀统一（Phoenix_Missile 为 .mdx）
VFX.phoenixOrb = [[Abilities\Weapons\PhoenixMissile\Phoenix_Missile.mdx]]

-- Buff key：技能减速 / 圣炎灵盾（生命周期承载于 core.buff_manager，死亡自动回收）
local KEY_SLOW = "skill_slow"
local KEY_HOLY_SHIELD = "skill_holy_shield"
-- 展示用 Buff key：特效由各自技能逻辑负责，此处只为状态栏提供图标与倒计时（见 config/buff_vfx_cfg）
local KEY_WAR_ROAR = "skill_war_roar"
local KEY_GALE_STANCE = "skill_gale_stance"
local KEY_BLADE_STORM = "skill_blade_storm"

---读取英雄当前等级与总智力（含绿字属性）
---@param caster unit
---@return integer level, number intVal
local function getHeroPower(caster)
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local intVal = math.max(0, Bridge.Hero.getInt(caster, true) or 0)
    return lv, intVal
end

---读取英雄当前等级与总力量（斗神系技能用）
---@param caster unit
---@return integer level, number strVal
local function getMeleePower(caster)
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local strVal = math.max(0, Bridge.Hero.getStr(caster, true) or 0)
    return lv, strVal
end

---读取英雄当前等级与总敏捷（疾风系技能用）
---@param caster unit
---@return integer level, number agiVal
local function getSwiftPower(caster)
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local agiVal = math.max(0, Bridge.Hero.getAgi(caster, true) or 0)
    return lv, agiVal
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
---@param critMult number|nil 法术暴击倍率（Equipment.rollSpellCrit 判定结果，默认 1）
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
    local critMult = Equipment.rollSpellCrit(caster, tx, ty)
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
        if Defense.state.isGameOver then
            return
        end
        Bridge.Effect.timed(VFX.fireExplode, tx, ty, 1.2, 1.7, { core = true })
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
            if ringStep > 4 or Defense.state.isGameOver then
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
            if burnTick > 3 or Defense.state.isGameOver then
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
    local critMult = Equipment.rollSpellCrit(caster, tx, ty)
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
            if waveStep > 4 or Defense.state.isGameOver then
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
        if Defense.state.isGameOver then
            return
        end
        Bridge.Effect.timed(VFX.frostNova, tx, ty, 1.1, 1.85, { core = true })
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
    local critMult = Equipment.rollSpellCrit(caster, hx, hy)
    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Unit.heal(caster, healAmount)
    Bridge.Effect.onUnit(VFX.holyBolt, caster, "origin", 1.1)
    Bridge.Effect.timed(VFX.resurrect, hx, hy, 1.2, 1.3, { core = true })
    Bridge.Effect.onUnit(VFX.divineShield, caster, "origin", duration)
    Bridge.Effect.onUnit(VFX.brilliance, caster, "origin", duration)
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
    local critMult = Equipment.rollSpellCrit(caster, tx, ty)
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
            if frameIdx > 12 or Defense.state.isGameOver then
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
        if Defense.state.isGameOver then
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

---Q 斗神旋风斩（无目标）：化身剑刃风暴，三波剑气向外切割并减速
---@param caster unit
local function castWhirlwindBlade(caster)
    local owner = Bridge.Player.owner(caster)
    local lv, strVal = getMeleePower(caster)
    local critMult = Equipment.rollSpellCrit(caster)
    local waveDmg = 70 + lv * 15 + strVal * 1.5

    -- 剑刃风暴主体：旋风缠绕 + 起手尘土
    pcall(Bridge.Unit.setAnimation, caster, "attack")
    Bridge.Effect.onUnit(VFX.whirlwind, caster, "origin", 1.4)
    local hx0, hy0 = Bridge.Unit.getXY(caster)
    Bridge.Effect.timed(VFX.warStomp, hx0, hy0, 0.85, 1.25, { core = true })
    Bridge.Effect.floatText("斗神旋风斩!", hx0, hy0, { r = 255, g = 140, b = 60, size = 0.025, z = 60 })
    for wave = 1, 3 do
        Bridge.Timer.after((wave - 1) * 0.4, function()
            if Defense.state.isGameOver or not Bridge.Unit.isAlive(caster) then
                return
            end
            local cx, cy = Bridge.Unit.getXY(caster)
            Bridge.Effect.timed(VFX.thunderClap, cx, cy, 0.9, 1.25, { core = true })
            -- 方向性剑气：随波次旋转的放射冲击波（朝外发散）
            radialDirectionalRing(cx, cy, 190, 10, VFX.shockwave, {
                angleOffset = wave * 22, duration = 0.65, scale = 0.9,
            })
            damageEnemiesInRange(caster, owner, cx, cy, 300, waveDmg, function(target)
                applySlow(target, 0.25, 2.0)
            end, critMult, "fire")
        end)
    end
end

---W 斗神冲锋（点目标）：沿路径冲刺切割敌人，冲撞点引爆剑气
---@param caster unit
---@param tx number
---@param ty number
local function castCharge(caster, tx, ty)
    local owner = Bridge.Player.owner(caster)
    local lv, strVal = getMeleePower(caster)
    local critMult = Equipment.rollSpellCrit(caster, tx, ty)
    local hx, hy = Bridge.Unit.getXY(caster)
    local dist = math.min(650, Bridge.Util.distance(hx, hy, tx, ty))
    local deg = Bridge.Util.angleBetween(hx, hy, tx, ty)
    local steps = 6
    local stepDist = dist / steps

    pcall(Bridge.Unit.setAnimation, caster, "attack")
    Bridge.Effect.onUnit(VFX.innerFire, caster, "origin", 0.6)
    Bridge.Effect.floatText("斗神冲锋!", hx, hy, { r = 255, g = 190, b = 70, size = 0.024, z = 58 })

    -- 延迟到通魔跟随时间结束后再位移：SPELL_EFFECT 内直接移动会被引擎判定施法中断并退还 CD
    Bridge.Timer.after(0.20, function()
        if Defense.state.isGameOver or not Bridge.Unit.isAlive(caster) then
            return
        end
        for step = 1, steps do
            Bridge.Timer.after(step * 0.05, function()
                if Defense.state.isGameOver or not Bridge.Unit.isAlive(caster) then
                    return
                end
                local nx, ny = Bridge.Util.polarOffset(hx, hy, stepDist * step, deg)
                Bridge.Unit.setXY(caster, nx, ny)
                -- 冲锋刃光沿冲刺方向（yaw 修正，不再是固定朝向）
                Bridge.Effect.timed(VFX.shockwave, nx, ny, 0.4, { scale = 0.95, yawDeg = deg }, { core = true })
                damageEnemiesInRange(caster, owner, nx, ny, 180, 45 + lv * 9 + strVal * 0.8, nil, critMult)
            end)
        end

        -- 冲撞爆发
        Bridge.Timer.after(steps * 0.05 + 0.1, function()
            if Defense.state.isGameOver or not Bridge.Unit.isAlive(caster) then
                return
            end
            local cx, cy = Bridge.Unit.getXY(caster)
            Bridge.Effect.timed(VFX.thunderClap, cx, cy, 1.0, 1.45, { core = true })
            Bridge.Effect.timed(VFX.fireExplode, cx, cy, 0.9, 1.35, { core = true })
            -- 冲撞点向外爆发的放射刃光
            radialDirectionalRing(cx, cy, 190, 8, VFX.shockwave, { duration = 0.6, scale = 0.9 })
            damageEnemiesInRange(caster, owner, cx, cy, 220, 90 + lv * 18 + strVal * 1.8, function(target)
                applySlow(target, 0.30, 2.0)
            end, critMult)
        end)
    end)
end

---E 斗神战吼（无目标）：回血 + 护甲 + 移速
---@param caster unit
local function castWarRoar(caster)
    local lv, strVal = getMeleePower(caster)
    local healAmount = 120 + lv * 22 + strVal * 3
    local duration = 6.0

    local hx, hy = Bridge.Unit.getXY(caster)
    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Unit.heal(caster, healAmount)
    -- 战吼：震地尘土 + 金色战意燃烧（更有力量系气势）
    Bridge.Effect.timed(VFX.warStomp, hx, hy, 0.9, 1.45, { core = true })
    Bridge.Effect.onUnit(VFX.holyBolt, caster, "origin", 1.0)
    Bridge.Effect.onUnit(VFX.innerFire, caster, "origin", duration)
    Bridge.Effect.onUnit(VFX.divineShield, caster, "origin", duration)
    Bridge.Effect.floatText(string.format("斗神战吼 +%d!", math.floor(healAmount)), hx, hy, {
        r = 110, g = 255, b = 140, size = 0.025, z = 62,
    })
    -- 状态栏展示用 Buff（图标 + 倒计时；特效已在上方挂载，登记表不重复挂）
    BuffManager.apply(caster, { key = KEY_WAR_ROAR, duration = duration })

    -- 临时 +8 护甲经原生物品护甲技能实现，到期移除并通知装备系统重新断言
    local added = addArmorValue(caster, 8)
    local baseSpeed = Bridge.Unit.getMoveSpeed(caster)
    Bridge.Unit.setMoveSpeed(caster, baseSpeed * 1.20)

    Bridge.Timer.after(duration, function()
        BuffManager.remove(caster, KEY_WAR_ROAR)
        if Bridge.Unit.isAlive(caster) then
            Bridge.Unit.setMoveSpeed(caster, baseSpeed)
        end
        for i = 1, #added do
            Bridge.Unit.removeAbility(caster, added[i])
        end
        Bridge.Event.emit("eq_armor_restore", caster)
    end)
end

---R 斗神裂地猛击（点目标）：三连扩大冲击波 + 大幅减速
---@param caster unit
---@param tx number
---@param ty number
local function castGroundSlam(caster, tx, ty)
    local owner = Bridge.Player.owner(caster)
    local lv, strVal = getMeleePower(caster)
    local critMult = Equipment.rollSpellCrit(caster, tx, ty)
    local slams = {
        { delay = 0.0,  radius = 260, dmg = 90 + lv * 18 + strVal * 1.5 },
        { delay = 0.5,  radius = 320, dmg = 125 + lv * 25 + strVal * 2.0 },
        { delay = 1.0,  radius = 380, dmg = 165 + lv * 32 + strVal * 2.5 },
    }

    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Effect.onUnit(VFX.markChaos, caster, "origin", 1.0)
    Bridge.Effect.timed(VFX.markChaos, tx, ty, 1.4, 1.55, { core = true })
    Bridge.Effect.floatText("裂地猛击!", tx, ty, { r = 255, g = 180, b = 70, size = 0.027, z = 64 })
    for _, slam in ipairs(slams) do
        Bridge.Timer.after(slam.delay, function()
            if Defense.state.isGameOver then
                return
            end
            Bridge.Effect.timed(VFX.warStomp, tx, ty, 1.0, 1.55, { core = true })
            -- 裂地冲击波：从震击中心向外发散（yaw 修正，波纹朝外而非固定朝向）
            radialDirectionalRing(tx, ty, slam.radius, 10, VFX.shockwave, {
                duration = 0.7, scale = 1.0,
            })
            damageEnemiesInRange(caster, owner, tx, ty, slam.radius, slam.dmg, function(target)
                applySlow(target, 0.40, 2.0)
            end, critMult, "frost")
        end)
    end

    -- 终焉爆裂
    Bridge.Timer.after(1.3, function()
        if Defense.state.isGameOver then
            return
        end
        Bridge.Effect.timed(VFX.doomDeath, tx, ty, 1.2, 1.85, { core = true })
        damageEnemiesInRange(caster, owner, tx, ty, 400, 60 + lv * 10 + strVal * 1.0, nil, critMult, "frost")
    end)
end

-- ============ 疾风·千刃技能组（A009~A012，敏捷/攻速系） ============

---@type table<unit, { token:integer, agiBase:number, baseSpeed:number }> 疾风之势状态
local _galeState = {}
---@type table<unit, { token:integer, orbs:effect[] }> 剑刃风暴状态
local _stormState = {}
local _galeTokenSeq = 0
local _stormTokenSeq = 0

---还原疾风之势的敏捷与移速加成
---@param caster unit
local function clearGaleState(caster)
    local entry = _galeState[caster]
    if entry == nil then
        return
    end
    _galeState[caster] = nil
    BuffManager.remove(caster, KEY_GALE_STANCE)
    if Bridge.Unit.isAlive(caster) then
        -- 差量还原：吸收 buff 期间升级获得的基础成长
        Bridge.Hero.setAgi(caster, (Bridge.Hero.getAgi(caster, false) or 0) - 40, true)
        Bridge.Unit.setMoveSpeed(caster, entry.baseSpeed)
    end
end

---销毁剑刃风暴环绕剑刃
local function clearStormState(caster)
    local entry = _stormState[caster]
    if entry == nil then
        return
    end
    _stormState[caster] = nil
    BuffManager.remove(caster, KEY_BLADE_STORM)
    destroyOrbs(entry.orbs)
end

---Q 影刃跳劈（点目标）：跃向目标区域劈落，落地三连斩击 + 剑气爆发（数值与旧版三连斩一致）
---@param caster unit
---@param tx number
---@param ty number
local function castLeapSlash(caster, tx, ty)
    local owner = Bridge.Player.owner(caster)
    local lv, agiVal = getSwiftPower(caster)
    local critMult = Equipment.rollSpellCrit(caster, tx, ty)
    local slashDmg = 55 + lv * 10 + agiVal * 0.9

    -- 目标区预视：光刃落点标记 + 落点作用范围环（与 280 伤害半径一致）
    Bridge.Effect.timed(VFX.holyBolt, tx, ty, 0.7, 1.15, { core = true })
    radialDirectionalRing(tx, ty, 270, 10, VFX.holyBolt, { duration = 0.6, scale = 0.75 })
    Bridge.Effect.floatText("影刃跳劈!", tx, ty, { r = 160, g = 240, b = 255, size = 0.025, z = 60 })

    -- 起跳与落地整段延迟到「跟随时间」结束之后：在 SPELL_EFFECT 内直接移动单位
    -- 会被引擎判定为施法中断并退还冷却/耗蓝，导致 Q 偶尔无 CD（通魔跟随时间 0.15s）
    Bridge.Timer.after(0.20, function()
        if Defense.state.isGameOver or not Bridge.Unit.isAlive(caster) then
            return
        end

        local hx, hy = Bridge.Unit.getXY(caster)
        local dist = math.min(450, Bridge.Util.distance(hx, hy, tx, ty))
        local deg = Bridge.Util.angleBetween(hx, hy, tx, ty)

        -- 起跳腾空：施法动作 + 乌鸦形态(Amrf)使地面单位获得真实飞行高度，落地后移除恢复
        pcall(Bridge.Unit.setAnimation, caster, "spell")
        local startX, startY = hx + math.cos(math.rad(deg)) * 30, hy + math.sin(math.rad(deg)) * 30
        Bridge.Unit.setXY(caster, startX, startY)
        pcall(Bridge.Unit.addAbility, caster, Bridge.Util.s2id("Amrf"))
        pcall(Bridge.Unit.setFlyHeight, caster, 320, 0)

        -- 跳跃弧线 12 步（0.42s），沿途留下光刃拖影
        local steps = 12
        for step = 1, steps do
            Bridge.Timer.after(step * 0.035, function()
                if Defense.state.isGameOver or not Bridge.Unit.isAlive(caster) then
                    return
                end
                local nx, ny = Bridge.Util.polarOffset(hx, hy, dist * step / steps, deg)
                Bridge.Unit.setXY(caster, nx, ny)
                pcall(Bridge.Unit.setFlyHeight, caster,
                    math.floor(320 * (1 - math.abs(step / steps * 2 - 1))), 0)
                if step % 2 == 0 then
                    Bridge.Effect.timed(VFX.shockwave, nx, ny, 0.3, { scale = 0.7, yawDeg = deg })
                end
            end)
        end

        -- 落地：三连斩击（每击带攻击动作）+ 剑气爆发
        Bridge.Timer.after(0.45, function()
            if Defense.state.isGameOver or not Bridge.Unit.isAlive(caster) then
                return
            end
            pcall(Bridge.Unit.setFlyHeight, caster, 0, 400)
            pcall(Bridge.Unit.removeAbility, caster, Bridge.Util.s2id("Amrf")) -- 移除乌鸦形态恢复地面
            local lx, ly = Bridge.Unit.getXY(caster)
            Bridge.Effect.timed(VFX.thunderClap, lx, ly, 0.8, 1.2)
            for slash = 1, 3 do
                Bridge.Timer.after(slash * 0.12, function()
                    if Defense.state.isGameOver or not Bridge.Unit.isAlive(caster) then
                        return
                    end
                    pcall(Bridge.Unit.setAnimation, caster, "attack")
                    local sx, sy = Bridge.Unit.getXY(caster)
                    Bridge.Effect.timed(VFX.shockwave, sx, sy, 0.35,
                        { scale = 0.9, yawDeg = deg + slash * 120 })
                    damageEnemiesInRange(caster, owner, sx, sy, 240, slashDmg, nil, critMult, "light")
                end)
            end

            Bridge.Timer.after(0.30, function()
                if Defense.state.isGameOver or not Bridge.Unit.isAlive(caster) then
                    return
                end
                local fx, fy = Bridge.Unit.getXY(caster)
                radialDirectionalRing(fx, fy, 270, 12, VFX.shockwave, { duration = 0.55, scale = 0.85 })
                local burstDmg = 90 + lv * 18 + agiVal * 1.8
                local hits = damageEnemiesInRange(caster, owner, fx, fy, 280, burstDmg, function(target)
                    applySlow(target, 0.25, 1.5)
                end, critMult, "light")
                if #hits > 0 then
                    Bridge.Effect.floatText(string.format("跳劈 %d!", math.floor(burstDmg)), fx, fy, {
                        r = 150, g = 230, b = 255, size = 0.024,
                    })
                end
            end)
        end)
    end)
end

---W 疾风之势（无目标）：+40 敏捷（攻速）与 25% 移速，持续 8 秒
---@param caster unit
local function castGaleStance(caster)
    local duration = 8.0

    -- 重复施放先还原上一段 buff，避免敏捷差量叠加
    clearGaleState(caster)

    local agiBase = Bridge.Hero.getAgi(caster, false) or 0
    Bridge.Hero.setAgi(caster, agiBase + 40, true)
    local baseSpeed = Bridge.Unit.getMoveSpeed(caster)
    if baseSpeed == nil or baseSpeed <= 0 then
        baseSpeed = 320
    end
    Bridge.Unit.setMoveSpeed(caster, baseSpeed * 1.25)

    Bridge.Effect.onUnit(VFX.whirlwind, caster, "origin", 1.2)
    Bridge.Effect.onUnit(VFX.innerFire, caster, "origin", duration)
    -- 武器附着烈焰球：buff 期间武器带特效，状态一目了然
    Bridge.Effect.onUnit(VFX.phoenixOrb, caster, "weapon", duration)
    local hx, hy = Bridge.Unit.getXY(caster)
    Bridge.Effect.floatText("疾风之势！攻速大幅提升", hx, hy, {
        r = 140, g = 235, b = 255, size = 0.022,
    })

    _galeTokenSeq = _galeTokenSeq + 1
    local token = _galeTokenSeq
    _galeState[caster] = { token = token, agiBase = agiBase, baseSpeed = baseSpeed }
    -- 状态栏展示用 Buff（图标 + 倒计时）
    BuffManager.apply(caster, { key = KEY_GALE_STANCE, duration = duration })

    Bridge.Timer.after(duration, function()
        local entry = _galeState[caster]
        if entry ~= nil and entry.token == token then
            clearGaleState(caster)
        end
    end)
end

---E 剑刃风暴（无目标）：四柄寒刃环绕飞旋 5 秒，持续切割周围敌人
---@param caster unit
local function castBladeStorm(caster)
    local owner = Bridge.Player.owner(caster)
    local lv, agiVal = getSwiftPower(caster)
    local critMult = Equipment.rollSpellCrit(caster)
    local pulseDmg = 30 + lv * 6 + agiVal * 0.6
    local duration = 5.0

    -- 重复施放先清理上一轮剑刃
    clearStormState(caster)

    local hx, hy = Bridge.Unit.getXY(caster)
    -- 全程旋风缠绕（可见性主来源）
    pcall(Bridge.Unit.setAnimation, caster, "attack")
    Bridge.Effect.onUnit(VFX.whirlwind, caster, "origin", duration)
    Bridge.Effect.floatText("剑刃风暴!", hx, hy, { r = 140, g = 235, b = 255, size = 0.025, z = 62 })

    _stormTokenSeq = _stormTokenSeq + 1
    local token = _stormTokenSeq
    local orbs = {}
    for i = 1, 6 do
        local deg = (i - 1) * 60
        local ox, oy = Bridge.Util.polarOffset(hx, hy, 185, deg)
        orbs[i] = Bridge.Effect.create(VFX.frostOrb, ox, oy, { scale = 1.5, z = 55 })
    end
    _stormState[caster] = { token = token, orbs = orbs }
    -- 状态栏展示用 Buff（图标 + 倒计时；到期/死亡随 Buff 引擎回收）
    BuffManager.apply(caster, { key = KEY_BLADE_STORM, duration = duration })

    -- 每 0.05s 更新环绕轨迹，每 0.5s 一次切割脉冲（共 10 次）
    local step = 0
    local maxSteps = 100
    Bridge.Timer.every(0.05, function()
        local entry = _stormState[caster]
        if entry == nil or entry.token ~= token then
            return false
        end
        if Defense.state.isGameOver or not Bridge.Unit.isAlive(caster) or step >= maxSteps then
            clearStormState(caster)
            return false
        end

        step = step + 1
        local cx, cy = Bridge.Unit.getXY(caster)
        local baseAngle = step * 14
        for i = 1, #entry.orbs do
            local orb = entry.orbs[i]
            if orb ~= nil then
                local deg = baseAngle + (i - 1) * 60
                local ox, oy = Bridge.Util.polarOffset(cx, cy, 185, deg)
                local oz = 35 + 30 * math.abs(math.sin(math.rad(deg * 2)))
                Bridge.Effect.move(orb, ox, oy, oz)
            end
        end

        if step % 10 == 0 then
            -- 切割脉冲：250 伤害半径外圈寒冰爆裂（寒刃伤害的风格化表现）
            for i = 1, 10 do
                local deg = (i - 1) * 36 + step * 9
                local px, py = Bridge.Util.polarOffset(cx, cy, 250, deg)
                Bridge.Effect.timed(VFX.frostDamage, px, py, 0.45, 1.0)
            end
            damageEnemiesInRange(caster, owner, cx, cy, 250, pulseDmg, function(target)
                applySlow(target, 0.20, 1.0)
                Bridge.Effect.onUnit(VFX.frostDamage, target, "chest", 0.6)
            end, critMult, "frost")
        end

        if step >= maxSteps then
            clearStormState(caster)
            return false
        end
    end)
end

---R 无双乱舞（点目标）：0.2s 一跳连续闪掠敌人（共 12 跳），沿途刃光拖影 + 路径斩击，
---落点优先锁定最近敌人（确定性选取），终段大范围剑气爆发
---@param caster unit
---@param tx number
---@param ty number
local function castBladeDance(caster, tx, ty)
    local owner = Bridge.Player.owner(caster)
    local lv, agiVal = getSwiftPower(caster)
    local critMult = Equipment.rollSpellCrit(caster, tx, ty)
    local tickDmg = 40 + lv * 8 + agiVal * 0.75  -- 每跳伤害（12 跳，总伤与旧版 8 跳基本持平）
    local finaleDmg = 140 + lv * 28 + agiVal * 2.4

    -- 施放预视：目标区中心阵 + 最大作用范围星环（与终焉 420 伤害半径对应）
    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Effect.onUnit(VFX.whirlwind, caster, "origin", 1.0)
    Bridge.Effect.timed(VFX.whirlwind, tx, ty, 0.9, 1.35, { core = true })
    Bridge.Effect.timed(VFX.markChaos, tx, ty, 1.1, 1.65, { core = true })
    Bridge.Effect.floatText("无双乱舞!", tx, ty, { r = 170, g = 240, b = 255, size = 0.028, z = 68 })
    for i = 1, 10 do
        local deg = (i - 1) * 36
        local px, py = Bridge.Util.polarOffset(tx, ty, 400, deg)
        Bridge.Effect.timed(VFX.holyBolt, px, py, 0.9, 0.95, { core = true })
    end

    -- 0.20s 起共 12 跳穿行斩击（每 0.2s，节奏快；晚于通魔跟随时间，避免位移打断施法退还 CD）
    local stepIdx = 0
    local prevX, prevY = Bridge.Unit.getXY(caster)
    Bridge.Timer.after(0.20, function()
        Bridge.Timer.every(0.2, function()
            stepIdx = stepIdx + 1
            if stepIdx > 12 or Defense.state.isGameOver or not Bridge.Unit.isAlive(caster) then
                return false
            end
            local cx, cy = Bridge.Unit.getXY(caster)
            local nx, ny
            -- 优先闪掠最近的敌人（确定性选取，多人同步一致）
            local prey = Damage.pickNearestEnemies(cx, cy, 600, 1, owner, nil)
            if prey[1] ~= nil then
                local ex, ey = Bridge.Unit.getXY(prey[1])
                local deg = Bridge.Util.angleBetween(cx, cy, ex, ey)
                nx, ny = Bridge.Util.polarOffset(ex, ey, 90, deg + 180)
            else
                -- 无目标时绕施法点螺旋
                local radius = 300 * (1 - stepIdx / 13) + 40
                local deg = stepIdx * 137.508
                nx, ny = Bridge.Util.polarOffset(tx, ty, radius, deg)
            end

            -- 拖影：路径中点与落点各一道沿移动方向的刃光 + 中心旋风小段
            local moveDeg = Bridge.Util.angleBetween(prevX, prevY, nx, ny)
            local midX, midY = (prevX + nx) / 2, (prevY + ny) / 2
            Bridge.Effect.timed(VFX.shockwave, midX, midY, 0.3, { scale = 0.7, yawDeg = moveDeg })
            Bridge.Effect.timed(VFX.whirlwind, midX, midY, 0.18, 0.7)
            Bridge.Effect.timed(VFX.shockwave, nx, ny, 0.3, { scale = 0.8, yawDeg = moveDeg })
            Bridge.Effect.timed(VFX.thunderClap, nx, ny, 0.4, 0.85)
            pcall(Bridge.Unit.setAnimation, caster, "attack")

            -- 路径伤害：中点小范围半伤 + 落点全伤（穿行过程持续有伤害）
            damageEnemiesInRange(caster, owner, midX, midY, 220, tickDmg * 0.5, nil, critMult, "fire")
            local stepTargets = damageEnemiesInRange(caster, owner, nx, ny, 280, tickDmg, function(target)
                applySlow(target, 0.20, 1.0)
            end, critMult, "fire")
            if #stepTargets > 0 then
                Bridge.Effect.floatText(string.format("乱舞 %d", math.floor(tickDmg)), nx, ny, {
                    r = 255, g = 160, b = 80, size = 0.017,
                })
            end

            prevX, prevY = nx, ny
            Bridge.Unit.setXY(caster, nx, ny)
            if stepIdx >= 12 then
                return false
            end
        end)
    end)

    -- 终焉剑气爆发
    Bridge.Timer.after(2.9, function()
        if Defense.state.isGameOver or not Bridge.Unit.isAlive(caster) then
            return
        end
        local fx, fy = Bridge.Unit.getXY(caster)
        Bridge.Effect.timed(VFX.doomDeath, fx, fy, 1.3, 1.7)
        Bridge.Effect.timed(VFX.fireExplode, fx, fy, 1.2, 2.0)
        radialDirectionalRing(fx, fy, 400, 14, VFX.shockwave, { duration = 0.7, scale = 1.05 })
        local hits = damageEnemiesInRange(caster, owner, fx, fy, 420, finaleDmg, nil, critMult, "fire")
        if #hits > 0 then
            Bridge.Effect.floatText(string.format("无双乱舞 %d!", math.floor(finaleDmg)), fx, fy, {
                r = 170, g = 240, b = 255, size = 0.028,
            })
        end
    end)
end

---初始化自定义技能事件及单位死亡清理
function Skills.init()
    local mountain = require "modules.skills.hero_mountain"
    local mountainType = Bridge.Util.s2id("Hmkg")
    mountain.init()
    Bridge.Event.onSpellEffect(Config.skills.q, function(caster, _, tx, ty)
        -- 共用通魔槽和冷却，只在山丘之王自己的施法事件上替换陨星。
        if Bridge.Unit.typeId(caster) == mountainType then
            return mountain.cast(caster, tx, ty)
        end
        castBlazingMeteor(caster, tx, ty)
    end)
    Bridge.Event.onSpellEffect(Config.skills.w, function(caster, _, tx, ty)
        castFrostArray(caster, tx, ty)
    end)
    Bridge.Event.onSpellEffect(Config.skills.e, function(caster)
        castHolyFlameShield(caster)
    end)
    Bridge.Event.onSpellEffect(Config.skills.r, function(caster, _, tx, ty)
        castAstralJudgment(caster, tx, ty)
    end)
    -- 斗神·破军技能组（A005~A008）
    Bridge.Event.onSpellEffect("A005", function(caster)
        castWhirlwindBlade(caster)
    end)
    Bridge.Event.onSpellEffect("A006", function(caster, _, tx, ty)
        castCharge(caster, tx, ty)
    end)
    Bridge.Event.onSpellEffect("A007", function(caster)
        castWarRoar(caster)
    end)
    Bridge.Event.onSpellEffect("A008", function(caster, _, tx, ty)
        castGroundSlam(caster, tx, ty)
    end)
    -- 疾风·千刃技能组（A009~A012）
    Bridge.Event.onSpellEffect("A009", function(caster, _, tx, ty)
        castLeapSlash(caster, tx, ty)
    end)
    Bridge.Event.onSpellEffect("A010", function(caster)
        castGaleStance(caster)
    end)
    Bridge.Event.onSpellEffect("A011", function(caster)
        castBladeStorm(caster)
    end)
    Bridge.Event.onSpellEffect("A012", function(caster, _, tx, ty)
        castBladeDance(caster, tx, ty)
    end)

    Bridge.Event.onUnitDeath(function(dyingUnit)
        -- 减速/圣盾由 buff_manager 统一死亡回收；疾风之势/剑刃风暴仍为模块内状态
        if _galeState[dyingUnit] ~= nil then
            clearGaleState(dyingUnit)
        end
        if _stormState[dyingUnit] ~= nil then
            clearStormState(dyingUnit)
        end
    end)

    Bridge.Log.info("[Skills] 已注册 12 个自定义英雄技能（3 英雄 × Q/W/E/R）")
end

return Skills
