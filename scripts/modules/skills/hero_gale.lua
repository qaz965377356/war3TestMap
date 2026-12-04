---[L3] 疾风·千刃（剑圣 H002）专属技能组（A009~A012）
---Q 瞬影拔刀斩：高速穿刺走廊 + 0.35s 延迟居合回响二段斩爆（光属性）
---W 疾风剑意：经 AttrManager 提供等级成长敏捷/移速/暴击，施放瞬发 280 码风刃震荡
---E 寒岚剑刃风暴：播放 spin 旋转动画 + 移速加成 + 0.35s 高频寒刃 + 每 3 跳外圈寒岚裂斩（冰属性）
---R 无双瞬狱斩：无敌 9 段高速瞬身连斩（均摊目标）+ 终段 400 码烈焰十字剑阵（火属性）

local Bridge = require "bridge.engine_bridge"
local Match = require "core.match_state"
local Entity = require "core.entity"
local Damage = require "core.damage_pipeline"
local BuffManager = require "core.buff_manager"
local AttrManager = require "core.attr_manager"
local EventBus = require "core.event_bus"

---@class HeroGale
local Gale = {}

local GALE_TYPE = Bridge.Util.s2id("H002")
local ABIL_Q = Bridge.Util.s2id("A009")
local ABIL_W = Bridge.Util.s2id("A010")
local ABIL_E = Bridge.Util.s2id("A011")
local ABIL_R = Bridge.Util.s2id("A012")

local KEY_GALE_STANCE = "skill_gale_stance"
local KEY_BLADE_STORM = "skill_blade_storm"

-- 全部特效与音效均采用本仓库已实测验证的 War3 1.27a 原版 MPQ 路径
local VFX = {
    shockwave   = [[Abilities\Spells\Orc\Shockwave\ShockwaveMissile.mdx]],
    whirlwind   = [[Abilities\Spells\NightElf\Whirlwind\WhirlwindCaster.mdx]],
    starfall    = [[Abilities\Spells\NightElf\Starfall\StarfallTarget.mdx]],
    holyBolt    = [[Abilities\Spells\Human\HolyBolt\HolyBoltSpecialArt.mdx]],
    frostNova   = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget.mdx]],
    frostDamage = [[Abilities\Spells\Other\FrostDamage\FrostDamage.mdx]],
    breathFrost = [[Abilities\Spells\Other\BreathOfFrost\BreathOfFrostMissile.mdx]],
    frostOrb    = [[Abilities\Weapons\FrostWyrm\FrostWyrmMissile.mdl]],
    fireExplode = [[Abilities\Spells\Other\Incinerate\FireLordDeathExplode.mdx]],
    flameTarget = [[Abilities\Spells\Human\FlameStrike\FlameStrikeTarget.mdx]],
    doomDeath   = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]],
    brilliance  = [[Abilities\Spells\Human\Brilliance\Brilliance.mdl]],
    phoenixOrb  = [[Abilities\Weapons\PhoenixMissile\Phoenix_Missile.mdx]],
    slashH      = [[common\models\VfxSlashHorizontal.mdx]],
    slashX      = [[common\models\VfxSlashCross.mdx]],
    frostCircle = [[common\models\VfxSpellFrostNova.mdx]],
    coneWave    = [[common\models\VfxShockwaveCone.mdx]],
}

local SFX = {
    slash = [[Abilities\Spells\NightElf\Starfall\StarfallCaster1.wav]],
    wind  = [[Abilities\Spells\Orc\ChainLightning\ChainLightning1.wav]],
    frost = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget1.wav]],
    fire  = [[Abilities\Spells\Human\FlameStrike\FlameStrikeBirth1.wav]],
}

local _stormState = {} -- unit -> { token, pid, orbs }
local _stormSeq = 0
local _danceState = {} -- unit -> { token, invuln }
local _danceSeq = 0
local _inited = false

local function getSwiftPower(caster)
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local agiVal = math.max(0, Bridge.Hero.getAgi(caster, true) or 0)
    return lv, agiVal
end

local function applySlow(target, ratio, duration)
    local ok, Skills = pcall(require, "modules.skills")
    if ok and type(Skills) == "table" and type(Skills.applySlow) == "function" then
        Skills.applySlow(target, ratio, duration)
    end
end

local function enumEnemiesSorted(owner, x, y, radius, extraFilter)
    local list = Bridge.Unit.enumInRange(x, y, radius, function(u)
        if not Bridge.Unit.isAlive(u) or Bridge.Unit.isStructure(u) or not Bridge.Unit.isEnemy(u, owner) then
            return false
        end
        if extraFilter ~= nil and not extraFilter(u) then
            return false
        end
        return true
    end)
    table.sort(list, function(a, b)
        return Bridge.Unit.handleId(a) < Bridge.Unit.handleId(b)
    end)
    return list
end

local function radialBladeRing(cx, cy, radius, count, model, duration, scale)
    local stepDeg = 360 / count
    for i = 1, count do
        local deg = (i - 1) * stepDeg
        local px, py = Bridge.Util.polarOffset(cx, cy, radius, deg)
        Bridge.Effect.timed(model, px, py, duration, { scale = scale, yawDeg = deg })
    end
end

local function destroyOrbs(orbs)
    if orbs == nil then
        return
    end
    for i = 1, #orbs do
        if orbs[i] ~= nil then
            Bridge.Effect.destroy(orbs[i])
            orbs[i] = nil
        end
    end
end

local function resolveHeroPid(u)
    if u == nil or u == 0 then
        return nil
    end
    local pid = Entity.getHeroPid(u)
    if pid ~= nil then
        return pid
    end
    local owner = Bridge.Player.owner(u)
    return owner ~= nil and Bridge.Player.idOf(owner) or nil
end

---清理寒岚剑刃风暴状态（结束、死亡、局终或重复施放时 100% 回收）
local function clearStorm(caster)
    local st = _stormState[caster]
    if st == nil then
        return
    end
    _stormState[caster] = nil
    destroyOrbs(st.orbs)
    if st.pid ~= nil then
        AttrManager.removeSource(st.pid, KEY_BLADE_STORM)
        AttrManager.recalc(st.pid)
    end
    BuffManager.remove(caster, KEY_BLADE_STORM)
    if Bridge.Unit.isAlive(caster) then
        pcall(Bridge.Unit.setAnimation, caster, "stand")
    end
end

---结束无双瞬狱斩并保证解除临时无敌
local function finishDance(caster)
    local st = _danceState[caster]
    if st == nil then
        return
    end
    _danceState[caster] = nil
    if st.invuln then
        Bridge.Unit.setInvulnerable(caster, false)
    end
    if Bridge.Unit.isAlive(caster) then
        pcall(Bridge.Unit.setAnimation, caster, "stand")
    end
end

------------------------------------------------------------------
-- Q 瞬影拔刀斩（A009，点目标，光属性）
-- 0.06s 起手 → 4 段高速影闪穿行走廊（0.16s）→ 一段拔刀穿刺 → 0.35s 居合回响二段斩爆
------------------------------------------------------------------
function Gale.castQ(caster, tx, ty)
    if Match.isOver() or not Bridge.Unit.isAlive(caster) then
        return
    end
    local owner = Bridge.Player.owner(caster)
    local lv, agiVal = getSwiftPower(caster)
    local critMult = Damage.rollSpellCrit(caster, tx, ty)
    local dashDmg = 55 + lv * 12 + agiVal * 1.15
    local echoDmg = 75 + lv * 15 + agiVal * 1.45

    local ox, oy = Bridge.Unit.getXY(caster)
    local dx, dy, rawDist = Bridge.Util.directionTo(ox, oy, tx or ox, ty or oy, 0.001)
    if rawDist < 0.001 then
        dx, dy = 1, 0
        rawDist = 360
    end
    local dashLen = math.max(240, math.min(620, rawDist))
    local halfWidth = 130
    local ex, ey = ox + dx * dashLen, oy + dy * dashLen
    local dashDeg = Bridge.Util.angleBetween(ox, oy, ex, ey)

    if type(Bridge.Unit.setFacing) == "function" then
        Bridge.Unit.setFacing(caster, dashDeg)
    end
    pcall(Bridge.Unit.setAnimation, caster, "attack")
    Bridge.Effect.timed(VFX.starfall, ox, oy, 0.45, 0.95, { core = true })
    Bridge.Effect.floatText("瞬影拔刀!", ox, oy, { r = 185, g = 245, b = 255, size = 0.025, z = 62 })
    if type(Bridge.PlaySoundAt) == "function" then
        Bridge.PlaySoundAt(SFX.slash, ox, oy, 60, 0.12)
    end

    -- 0.06s 后开始 4 步高速影闪穿刺，既避免通魔跟随打断退 CD，又保持极快手感
    Bridge.Timer.after(0.06, function()
        if Match.isOver() or not Bridge.Unit.isAlive(caster) then
            return
        end
        local step = 0
        local totalSteps = 4
        Bridge.Timer.every(0.04, function()
            if Match.isOver() or not Bridge.Unit.isAlive(caster) then
                return false
            end
            step = step + 1
            local ratio = step / totalSteps
            local nx = ox + dx * (dashLen * ratio)
            local ny = oy + dy * (dashLen * ratio)
            Bridge.Unit.setXY(caster, nx, ny)
            Bridge.Effect.timed(VFX.shockwave, nx, ny, 0.35, { scale = 0.95, yawDeg = dashDeg }, { core = true })
            if step % 2 == 0 then
                Bridge.Effect.timed(VFX.slashH, nx, ny, 0.45, { scale = 0.72, yawDeg = dashDeg })
            end

            if step < totalSteps then
                return
            end

            -- 落点定身收刀姿态 + 走廊一段穿刺斩（使用几何平头走廊投影，与视觉轨迹严格一致）
            pcall(Bridge.Unit.setAnimation, caster, "attack slam")
            Bridge.Effect.timed(VFX.holyBolt, ex, ey, 0.55, 1.15, { core = true })

            local midX, midY = (ox + ex) / 2, (oy + ey) / 2
            local halfLen = dashLen / 2
            local searchR = math.sqrt(halfLen * halfLen + halfWidth * halfWidth) + 1
            local corridorHits = enumEnemiesSorted(owner, midX, midY, searchR, function(u)
                local ux, uy = Bridge.Unit.getXY(u)
                local along, across = Bridge.Util.corridorProjection(ox, oy, dx, dy, ux, uy)
                return along >= -1e-6 and along <= dashLen + 1e-6 and math.abs(across) <= halfWidth + 1e-6
            end)

            local marked = {}
            for i = 1, #corridorHits do
                local target = corridorHits[i]
                Damage.fire {
                    source = caster, target = target,
                    amount = dashDmg, type = Damage.TYPE_MAGIC,
                    element = "light", spellCritMult = critMult,
                }
                if Bridge.Unit.isAlive(target) then
                    marked[#marked + 1] = target
                    Bridge.Effect.onUnit(VFX.starfall, target, "chest", 0.38)
                end
            end

            -- 0.35s 居合回响二段斩爆：所有被穿刺标记的目标 + 落点 220 码内敌人同步受十字斩爆
            Bridge.Timer.after(0.35, function()
                if Match.isOver() or not Bridge.Unit.isAlive(caster) then
                    return
                end
                local seen = {}
                local echoTargets = {}
                for i = 1, #marked do
                    local u = marked[i]
                    if Bridge.Unit.isAlive(u) and not seen[u] then
                        seen[u] = true
                        echoTargets[#echoTargets + 1] = u
                    end
                end
                local nearEnd = enumEnemiesSorted(owner, ex, ey, 220)
                for i = 1, #nearEnd do
                    local u = nearEnd[i]
                    if not seen[u] then
                        seen[u] = true
                        echoTargets[#echoTargets + 1] = u
                    end
                end
                table.sort(echoTargets, function(a, b)
                    return Bridge.Unit.handleId(a) < Bridge.Unit.handleId(b)
                end)

                Bridge.Effect.timed(VFX.shockwave, ex, ey, 0.45, { scale = 1.15, yawDeg = dashDeg + 45 }, { core = true })
                Bridge.Effect.timed(VFX.shockwave, ex, ey, 0.45, { scale = 1.15, yawDeg = dashDeg - 45 }, { core = true })
                Bridge.Effect.timed(VFX.slashX, ex, ey, 0.65, { scale = 220 / 200, yawDeg = dashDeg }, { core = true })
                if type(Bridge.PlaySoundAt) == "function" then
                    Bridge.PlaySoundAt(SFX.slash, ex, ey, 60, 0.12)
                end

                for i = 1, #echoTargets do
                    local target = echoTargets[i]
                    local ux, uy = Bridge.Unit.getXY(target)
                    Bridge.Effect.timed(VFX.holyBolt, ux, uy, 0.55, 1.0)
                    Damage.fire {
                        source = caster, target = target,
                        amount = echoDmg, type = Damage.TYPE_MAGIC,
                        element = "light", spellCritMult = critMult,
                    }
                    if Bridge.Unit.isAlive(target) then
                        applySlow(target, 0.25, 1.8)
                    end
                end
                if #echoTargets > 0 then
                    Bridge.Effect.floatText(string.format("居合斩爆 %d!", math.floor(echoDmg)), ex, ey, {
                        r = 255, g = 240, b = 165, size = 0.025, z = 64,
                    })
                end
            end)

            return false
        end)
    end)
end

------------------------------------------------------------------
-- W 疾风剑意（A010，无目标，自我增益 + 瞬发风刃震荡）
-- 经 AttrManager 挂载成长敏捷/移速/物理暴击，彻底消除裸改属性冲突
------------------------------------------------------------------
function Gale.castW(caster)
    if Match.isOver() or not Bridge.Unit.isAlive(caster) then
        return
    end
    local owner = Bridge.Player.owner(caster)
    local pid = resolveHeroPid(caster)
    local lv, agiVal = getSwiftPower(caster)
    local duration = 7.0
    local agiBonus = 35 + lv * 3
    local spdBonus = 90
    local critBonus = 20
    local burstDmg = 45 + lv * 8 + agiVal * 0.9

    local hx, hy = Bridge.Unit.getXY(caster)
    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Effect.onUnit(VFX.whirlwind, caster, "origin", 0.9)
    Bridge.Effect.onUnit(VFX.brilliance, caster, "origin", duration)
    Bridge.Effect.onUnit(VFX.phoenixOrb, caster, "weapon", duration)
    radialBladeRing(hx, hy, 220, 8, VFX.shockwave, 0.45, 0.85)
    Bridge.Effect.floatText(string.format("疾风剑意 +%d敏/+%d%%暴!", agiBonus, critBonus), hx, hy, {
        r = 140, g = 240, b = 255, size = 0.023, z = 62,
    })
    if type(Bridge.PlaySoundAt) == "function" then
        Bridge.PlaySoundAt(SFX.wind, hx, hy, 60, 0.12)
    end

    -- 统一挂入 AttrManager + BuffManager（刷新、到期、死亡自动回收）
    BuffManager.apply(caster, {
        key = KEY_GALE_STANCE,
        duration = duration,
        data = { pid = pid, agi = agiBonus, spd = spdBonus, crit = critBonus },
        onAttach = function(h)
            if h.data.pid ~= nil then
                AttrManager.setSource(h.data.pid, KEY_GALE_STANCE, {
                    agi = h.data.agi, spd = h.data.spd, crit = h.data.crit,
                })
                AttrManager.recalc(h.data.pid)
            end
        end,
        onRefresh = function(h)
            h.data.agi, h.data.spd, h.data.crit = agiBonus, spdBonus, critBonus
            if h.data.pid ~= nil then
                AttrManager.setSource(h.data.pid, KEY_GALE_STANCE, {
                    agi = agiBonus, spd = spdBonus, crit = critBonus,
                })
                AttrManager.recalc(h.data.pid)
            end
        end,
        onDetach = function(h)
            if h.data.pid ~= nil then
                AttrManager.removeSource(h.data.pid, KEY_GALE_STANCE)
                AttrManager.recalc(h.data.pid)
            end
        end,
    })

    -- 拔剑气浪：立即斩击周围 280 码敌人并减速，触发被动疾影连锋计数
    local targets = enumEnemiesSorted(owner, hx, hy, 280)
    for i = 1, #targets do
        local u = targets[i]
        Damage.fire {
            source = caster, target = u,
            amount = burstDmg, type = Damage.TYPE_PHYSICAL,
        }
        if Bridge.Unit.isAlive(u) then
            applySlow(u, 0.30, 2.0)
            Bridge.Effect.onUnit(VFX.starfall, u, "chest", 0.45)
        end
    end
end

------------------------------------------------------------------
-- E 寒岚剑刃风暴（A011，无目标，冰属性）
-- 播放剑圣原生 spin 旋转动画 + 移速加成 + 0.35s 高频寒刃 + 每 3 跳外圈寒岚裂斩
------------------------------------------------------------------
function Gale.castE(caster)
    if Match.isOver() or not Bridge.Unit.isAlive(caster) then
        return
    end
    local owner = Bridge.Player.owner(caster)
    local pid = resolveHeroPid(caster)
    local lv, agiVal = getSwiftPower(caster)
    local critMult = Damage.rollSpellCrit(caster)
    local pulseDmg = 28 + lv * 6 + agiVal * 0.65
    local outerDmg = pulseDmg * 1.5
    local duration = 4.2
    local innerRadius = 275
    local outerRadius = 330

    clearStorm(caster)

    local hx, hy = Bridge.Unit.getXY(caster)
    pcall(Bridge.Unit.setAnimation, caster, "spin")
    Bridge.Effect.onUnit(VFX.whirlwind, caster, "origin", duration)
    Bridge.Effect.floatText("寒岚剑刃风暴!", hx, hy, { r = 135, g = 230, b = 255, size = 0.026, z = 64 })
    if type(Bridge.PlaySoundAt) == "function" then
        Bridge.PlaySoundAt(SFX.frost, hx, hy, 60, 0.12)
    end

    _stormSeq = _stormSeq + 1
    local token = _stormSeq
    local orbs = {}
    for i = 1, 4 do
        local deg = (i - 1) * 90
        local ox, oy = Bridge.Util.polarOffset(hx, hy, 185, deg)
        orbs[i] = Bridge.Effect.create(VFX.frostOrb, ox, oy, { scale = 1.45, z = 50 })
    end
    _stormState[caster] = { token = token, pid = pid, orbs = orbs }

    if pid ~= nil then
        AttrManager.setSource(pid, KEY_BLADE_STORM, { spd = 50 })
        AttrManager.recalc(pid)
    end
    BuffManager.apply(caster, { key = KEY_BLADE_STORM, duration = duration })

    -- 0.05s 更新旋转轨迹，每 7 步（0.35s）一次高频切割，共 12 次（4.2s）
    local step = 0
    local maxSteps = 84
    local pulseCount = 0
    Bridge.Timer.every(0.05, function()
        local entry = _stormState[caster]
        if entry == nil or entry.token ~= token then
            return false
        end
        if Match.isOver() or not Bridge.Unit.isAlive(caster) or step >= maxSteps then
            clearStorm(caster)
            return false
        end

        step = step + 1
        local cx, cy = Bridge.Unit.getXY(caster)
        local baseAngle = step * 18
        for i = 1, #entry.orbs do
            local orb = entry.orbs[i]
            if orb ~= nil then
                local deg = baseAngle + (i - 1) * 90
                local ox, oy = Bridge.Util.polarOffset(cx, cy, 185, deg)
                local oz = 35 + 25 * math.abs(math.sin(math.rad(deg * 2)))
                Bridge.Effect.move(orb, ox, oy, oz)
            end
        end

        if step % 7 == 0 then
            pulseCount = pulseCount + 1
            if pulseCount % 2 == 1 then
                pcall(Bridge.Unit.setAnimation, caster, "spin")
            end
            -- 切线刃风表现
            for i = 1, 4 do
                local deg = baseAngle + (i - 1) * 90
                local px, py = Bridge.Util.polarOffset(cx, cy, innerRadius - 40, deg)
                Bridge.Effect.timed(VFX.shockwave, px, py, 0.28, { scale = 0.72, yawDeg = deg + 90 })
            end
            local targets = enumEnemiesSorted(owner, cx, cy, innerRadius)
            for i = 1, #targets do
                local u = targets[i]
                Damage.fire {
                    source = caster, target = u,
                    amount = pulseDmg, type = Damage.TYPE_MAGIC,
                    element = "frost", spellCritMult = critMult,
                }
                if Bridge.Unit.isAlive(u) then
                    applySlow(u, 0.25, 1.2)
                    Bridge.Effect.onUnit(VFX.frostDamage, u, "chest", 0.4)
                end
            end

            -- 每 3 跳释放一次外圈寒岚裂斩（330 码冰爆，清场爽快感核心）
            if pulseCount % 3 == 0 then
                radialBladeRing(cx, cy, outerRadius - 30, 8, VFX.breathFrost, 0.45, 0.9)
                Bridge.Effect.timed(VFX.frostNova, cx, cy, 0.65, 1.35, { core = true })
                Bridge.Effect.timed(VFX.frostCircle, cx, cy, 0.95, outerRadius / 220, { core = true })
                if type(Bridge.PlaySoundAt) == "function" then
                    Bridge.PlaySoundAt(SFX.frost, cx, cy, 60, 0.15)
                end
                local outerTargets = enumEnemiesSorted(owner, cx, cy, outerRadius)
                for i = 1, #outerTargets do
                    local u = outerTargets[i]
                    Damage.fire {
                        source = caster, target = u,
                        amount = outerDmg, type = Damage.TYPE_MAGIC,
                        element = "frost", spellCritMult = critMult,
                    }
                    if Bridge.Unit.isAlive(u) then
                        applySlow(u, 0.32, 1.6)
                    end
                end
            end
        end

        if step >= maxSteps then
            clearStorm(caster)
            return false
        end
    end)
end

------------------------------------------------------------------
-- R 无双瞬狱斩（A012，点目标，火属性）
-- 无敌 9 段高速瞬身连斩（均摊目标优先）+ 终段 400 码烈焰十字剑阵
------------------------------------------------------------------
function Gale.castR(caster, tx, ty)
    if Match.isOver() or not Bridge.Unit.isAlive(caster) then
        return
    end
    local owner = Bridge.Player.owner(caster)
    local lv, agiVal = getSwiftPower(caster)
    local critMult = Damage.rollSpellCrit(caster, tx, ty)
    local slashDmg = 55 + lv * 11 + agiVal * 1.05
    local finaleDmg = 180 + lv * 32 + agiVal * 2.8
    local centerX = tx or 0
    local centerY = ty or 0
    if tx == nil or ty == nil then
        centerX, centerY = Bridge.Unit.getXY(caster)
    end

    finishDance(caster)
    _danceSeq = _danceSeq + 1
    local token = _danceSeq
    _danceState[caster] = { token = token, invuln = true }
    Bridge.Unit.setInvulnerable(caster, true)

    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Effect.timed(VFX.whirlwind, centerX, centerY, 0.85, 1.25, { core = true })
    radialBladeRing(centerX, centerY, 380, 10, VFX.holyBolt, 0.65, 0.9)
    Bridge.Effect.floatText("无双瞬狱斩!", centerX, centerY, { r = 255, g = 185, b = 110, size = 0.029, z = 70 })
    if type(Bridge.PlaySoundAt) == "function" then
        Bridge.PlaySoundAt(SFX.fire, centerX, centerY, 70, 0.12)
    end

    local hitCounts = {}
    local slashIdx = 0
    local totalSlashes = 9
    local prevX, prevY = Bridge.Unit.getXY(caster)

    local function triggerFinale()
        local st = _danceState[caster]
        if st == nil or st.token ~= token then
            return
        end
        finishDance(caster)
        if Match.isOver() or not Bridge.Unit.isAlive(caster) then
            return
        end

        -- 终段落点选最高血量存活敌人或原施法中心，打出 400 码烈焰十字剑阵
        local candidates = enumEnemiesSorted(owner, centerX, centerY, 520)
        local fx, fy = centerX, centerY
        if #candidates > 0 then
            local bossTarget = candidates[1]
            local maxHp = Bridge.Unit.getHp(bossTarget)
            for i = 2, #candidates do
                local hp = Bridge.Unit.getHp(candidates[i])
                if hp > maxHp then
                    maxHp = hp
                    bossTarget = candidates[i]
                end
            end
            fx, fy = Bridge.Unit.getXY(bossTarget)
        end
        Bridge.Unit.setXY(caster, fx, fy)
        pcall(Bridge.Unit.setAnimation, caster, "attack slam")

        Bridge.Effect.timed(VFX.doomDeath, fx, fy, 1.2, 1.65, { core = true })
        Bridge.Effect.timed(VFX.flameTarget, fx, fy, 1.0, 1.6, { core = true })
        Bridge.Effect.timed(VFX.slashX, fx, fy, 0.75, 400 / 200, { core = true })
        local finaleYaw = (prevX ~= fx or prevY ~= fy) and Bridge.Util.angleBetween(prevX, prevY, fx, fy) or 0
        Bridge.Effect.timed(VFX.coneWave, fx, fy, 0.80, { scale = 1.1, yawDeg = finaleYaw }, { core = true })
        radialBladeRing(fx, fy, 380, 12, VFX.shockwave, 0.65, 1.05)
        if type(Bridge.PlaySoundAt) == "function" then
            Bridge.PlaySoundAt(SFX.fire, fx, fy, 80, 0.12)
        end

        local hits = enumEnemiesSorted(owner, fx, fy, 400)
        for i = 1, #hits do
            Damage.fire {
                source = caster, target = hits[i],
                amount = finaleDmg, type = Damage.TYPE_MAGIC,
                element = "fire", spellCritMult = critMult,
            }
        end
        if #hits > 0 then
            Bridge.Effect.floatText(string.format("瞬狱终结 %d!", math.floor(finaleDmg)), fx, fy, {
                r = 255, g = 135, b = 75, size = 0.029, z = 72,
            })
        end
    end

    Bridge.Timer.after(0.08, function()
        local st0 = _danceState[caster]
        if st0 == nil or st0.token ~= token then
            return
        end
        if Match.isOver() or not Bridge.Unit.isAlive(caster) then
            finishDance(caster)
            return
        end

        local function doOneSlash()
            local st = _danceState[caster]
            if st == nil or st.token ~= token then
                return false
            end
            if Match.isOver() or not Bridge.Unit.isAlive(caster) then
                finishDance(caster)
                return false
            end

            slashIdx = slashIdx + 1
            local candidates = enumEnemiesSorted(owner, centerX, centerY, 520)
            local chosen = nil
            if #candidates > 0 then
                -- 确定性均摊：优先斩向被命中次数最少的敌人，同次数按 handleId 升序
                table.sort(candidates, function(a, b)
                    local ca, cb = hitCounts[a] or 0, hitCounts[b] or 0
                    if ca ~= cb then
                        return ca < cb
                    end
                    return Bridge.Unit.handleId(a) < Bridge.Unit.handleId(b)
                end)
                chosen = candidates[1]
                hitCounts[chosen] = (hitCounts[chosen] or 0) + 1
            end

            local nx, ny, faceDeg
            if chosen ~= nil then
                local ex, ey = Bridge.Unit.getXY(chosen)
                local angle = (slashIdx * 137.508) % 360
                nx, ny = Bridge.Util.polarOffset(ex, ey, 75, angle)
                faceDeg = Bridge.Util.angleBetween(nx, ny, ex, ey)
            else
                local radius = 260 * (1 - slashIdx / (totalSlashes + 1)) + 45
                local angle = (slashIdx * 137.508) % 360
                nx, ny = Bridge.Util.polarOffset(centerX, centerY, radius, angle)
                faceDeg = Bridge.Util.angleBetween(prevX, prevY, nx, ny)
            end

            local moveDeg = Bridge.Util.angleBetween(prevX, prevY, nx, ny)
            local midX, midY = (prevX + nx) / 2, (prevY + ny) / 2
            Bridge.Unit.setXY(caster, nx, ny)
            if type(Bridge.Unit.setFacing) == "function" then
                Bridge.Unit.setFacing(caster, faceDeg)
            end
            pcall(Bridge.Unit.setAnimation, caster, slashIdx % 2 == 0 and "attack slam" or "attack")

            Bridge.Effect.timed(VFX.shockwave, midX, midY, 0.25, { scale = 0.78, yawDeg = moveDeg })
            Bridge.Effect.timed(VFX.shockwave, nx, ny, 0.30, { scale = 0.88, yawDeg = faceDeg })
            Bridge.Effect.timed(VFX.slashH, nx, ny, 0.45, { scale = 190 / 200, yawDeg = faceDeg })
            Bridge.Effect.timed(VFX.fireExplode, nx, ny, 0.35, 0.72)
            if type(Bridge.PlaySoundAt) == "function" then
                Bridge.PlaySoundAt(SFX.slash, nx, ny, 60, 0.10)
            end

            local cleaveTargets = enumEnemiesSorted(owner, nx, ny, 190)
            if chosen ~= nil and Bridge.Unit.isAlive(chosen) then
                local hasChosen = false
                for i = 1, #cleaveTargets do
                    if cleaveTargets[i] == chosen then hasChosen = true; break end
                end
                if not hasChosen then
                    cleaveTargets[#cleaveTargets + 1] = chosen
                end
            end
            for i = 1, #cleaveTargets do
                local u = cleaveTargets[i]
                Damage.fire {
                    source = caster, target = u,
                    amount = slashDmg, type = Damage.TYPE_MAGIC,
                    element = "fire", spellCritMult = critMult,
                }
                if Bridge.Unit.isAlive(u) then
                    applySlow(u, 0.20, 1.0)
                end
            end
            prevX, prevY = nx, ny

            if slashIdx >= totalSlashes then
                Bridge.Timer.after(0.28, triggerFinale)
                return false
            end
            return true
        end

        if doOneSlash() then
            Bridge.Timer.every(0.16, doOneSlash)
        end
    end)
end

---为疾风·千刃动态刷新命令卡技能名与说明
local function labelHero(hero)
    if hero == nil or hero == 0 or Bridge.Unit.typeId(hero) ~= GALE_TYPE then
        return
    end
    if Bridge.Unit.getAbilityLevel(hero, ABIL_Q) > 0 then
        Bridge.setAbilityTip(hero, ABIL_Q, "瞬影拔刀斩 [Q]")
        Bridge.setAbilityUberTip(hero, ABIL_Q,
            "向目标方向极速影闪 240~620 码，斩击 260 码宽走廊内全部敌人并留下剑气印记；0.35 秒后引爆居合回响二段光刃斩并减速 25%。")
    end
    if Bridge.Unit.getAbilityLevel(hero, ABIL_W) > 0 then
        Bridge.setAbilityTip(hero, ABIL_W, "疾风剑意 [W]")
        Bridge.setAbilityUberTip(hero, ABIL_W,
            "瞬间震荡周围 280 码敌人并减速 30%；7 秒内大幅提升敏捷（35+等级×3）、+90 移速与 +20% 物理暴击率。")
    end
    if Bridge.Unit.getAbilityLevel(hero, ABIL_E) > 0 then
        Bridge.setAbilityTip(hero, ABIL_E, "寒岚剑刃风暴 [E]")
        Bridge.setAbilityUberTip(hero, ABIL_E,
            "化作高速旋转剑刃风暴 4.2 秒（+50 移速），每 0.35 秒切割周围 275 码敌人造成冰伤与减速；每第 3 跳额外释放 330 码寒岚裂斩。")
    end
    if Bridge.Unit.getAbilityLevel(hero, ABIL_R) > 0 then
        Bridge.setAbilityTip(hero, ABIL_R, "无双瞬狱斩 [R]")
        Bridge.setAbilityUberTip(hero, ABIL_R,
            "进入无敌状态在目标区域 520 码内极速瞬身连斩 9 次（优先分摊不同敌人），终段引爆 400 码烈焰十字剑阵造成巨额火属性伤害。")
    end
end

function Gale.init()
    if _inited then
        return
    end
    _inited = true

    Bridge.Event.onSpellEffect("A009", function(caster, _, tx, ty)
        Gale.castQ(caster, tx, ty)
    end)
    Bridge.Event.onSpellEffect("A010", function(caster)
        Gale.castW(caster)
    end)
    Bridge.Event.onSpellEffect("A011", function(caster)
        Gale.castE(caster)
    end)
    Bridge.Event.onSpellEffect("A012", function(caster, _, tx, ty)
        Gale.castR(caster, tx, ty)
    end)

    Bridge.Event.onUnitDeath(function(dyingUnit)
        if _stormState[dyingUnit] ~= nil then
            clearStorm(dyingUnit)
        end
        if _danceState[dyingUnit] ~= nil then
            finishDance(dyingUnit)
        end
    end)

    EventBus.on("ON_WAVE_STATE", function(wave, phase)
        if wave == 1 and phase == "prepare" then
            Bridge.Player.forEachUser(function(_, pid)
                labelHero(Entity.getHero(pid))
            end)
        end
    end)
    EventBus.on("ON_HERO_CREATED", function(ctx)
        if ctx ~= nil and ctx.hero ~= nil then
            labelHero(ctx.hero)
        end
    end)
    EventBus.on("ON_SPELL_CAST", function(ctx)
        if ctx == nil or ctx.caster == nil or Bridge.Unit.typeId(ctx.caster) ~= GALE_TYPE then
            return
        end
        if ctx.abilityId == ABIL_Q or ctx.abilityId == ABIL_W or ctx.abilityId == ABIL_E or ctx.abilityId == ABIL_R then
            local okCdr, Cdr = pcall(require, "core.cdr_manager")
            local cdr = (okCdr and type(Cdr) == "table" and type(Cdr.getHeroCdr) == "function" and ctx.pid ~= nil)
                and Cdr.getHeroCdr(ctx.pid) or 0
            if cdr > 0 and ctx.baseCd ~= nil then
                Bridge.Timer.after(ctx.baseCd * (1 - cdr / 100) + 0.1, function()
                    labelHero(ctx.caster)
                end)
            end
        end
    end)

    Bridge.Log.info("[HeroGale] 疾风·千刃（H002）重制技能组 A009~A012 注册完成")
end

return Gale
