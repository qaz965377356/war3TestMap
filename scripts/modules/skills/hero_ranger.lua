---[L3] 逐风游侠·希尔维娅（H007 敏捷 · 远程箭雨 · 穿刺风筝）专属技能模块
---650 码远程敏捷射手（基于 Nbrn），高机动风筝 + 猎风印记引爆 + 分裂箭雨清场。
---  被动 A045 追风箭意：普攻叠层（上限 6 层，加敏捷/物暴/移速），每 3 次普攻射出 2 支追风箭并附着【猎风印记】
---  Q    A041 穿云裂箭：920 码直线穿刺光箭，击退普通敌兵并引爆【猎风印记】额外造成 +30%/+60% 伤害与回蓝
---  W    A042 霜风箭雨：锁地 340 码三波冰霜箭雨覆盖减速，命中带印记敌人触发短暂停步并减 E 冷却
---  E    A043 逐风后跃：向指令反向（或正后方）轻盈跃出 340 码并在原地留下霜风陷阱，同时获得 4.5s 移速/物暴与 +2 分裂箭
---  R    A044 星陨万箭：440 码天穹预警后 5 波星光箭雨倾泻 + 终结巨箭裁决，引爆全场印记并施加震慑停步

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local Match = require "core.match_state"
local Entity = require "core.entity"
local Damage = require "core.damage_pipeline"
local BuffManager = require "core.buff_manager"
local AttrManager = require "core.attr_manager"
local Skills = require "modules.skills"

---@class HeroRanger
local Ranger = {}

local HERO_TYPE_STR = "H007"
local HERO_TYPE = Bridge.Util.s2id(HERO_TYPE_STR)
local ABIL_E_STR = "A043"

local KEY_FOCUS = "ranger_focus"
local KEY_MARK = "ranger_mark"
local KEY_HASTE = "ranger_haste"
local KEY_STAGGER = "ranger_stagger"

local ATTR_FOCUS = "rng_focus"
local ATTR_HASTE = "rng_haste"

local VFX_ARROW_PIERCE = [[Abilities\Spells\Orc\Shockwave\ShockwaveMissile.mdx]]
local VFX_FROST_NOVA = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget.mdx]]
local VFX_BLIZZARD = [[Abilities\Spells\Human\Blizzard\BlizzardTarget.mdx]]
local VFX_STARFALL_CAST = [[Abilities\Spells\NightElf\Starfall\StarfallCaster.mdx]]
local VFX_STARFALL_HIT = [[Abilities\Spells\NightElf\Starfall\StarfallTarget.mdx]]
local VFX_HOLY_BOLT = [[Abilities\Spells\Human\HolyBolt\HolyBoltSpecialArt.mdx]]
local VFX_RING = [[common\models\VfxShockwaveRing.mdx]]
local VFX_TELEGRAPH = [[common\models\VfxTelegraphCircle.mdx]]
local VFX_FROST_CIRCLE = [[common\models\VfxSpellFrostNova.mdx]]

local SFX_ARROW = [[Abilities\Weapons\SearingArrow\SearingArrowMissileLaunch1.wav]]
local SFX_FROST = [[Abilities\Weapons\SearingArrow\SearingArrowTarget1.wav]]
local SFX_STARFALL = [[Abilities\Spells\Human\FlameStrike\FlameStrikeTargetWaveNonLoop1.wav]]
local SFX_WIND = [[Abilities\Spells\Orc\Shockwave\Shockwave.wav]]

local _sessions = {} -- hero -> { hits, stacks, wSeq, rSeq }
local _inited = false

local function cfg()
    return require("config.balance_cfg").ranger
end

local function isGameEnded()
    if Match.isOver() then
        return true
    end
    local ok, Defense = pcall(require, "modules.defense")
    return ok and type(Defense) == "table" and Defense.state ~= nil and Defense.state.isGameOver == true
end

local function isRangerUnit(u)
    if u == nil or u == 0 then
        return false
    end
    return Bridge.Unit.typeId(u) == HERO_TYPE
end

local function heroPidOf(u)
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

local function isRangerActiveForPid(pid)
    if pid == nil then
        return false
    end
    if Entity.getHeroSpecWidget(pid) == "ranger" or Entity.getHeroPassiveKey(pid) == "ranger" then
        return true
    end
    local h = Entity.getHero(pid)
    return h ~= nil and isRangerUnit(h)
end

local function hasExclusiveFlag(pid, flag)
    if pid == nil or flag == nil then
        return false
    end
    local ex = Entity.ensureHeroSpec(pid, "exclusive_flags", {})
    return ex[flag] == true
end

local function ensureSession(hero)
    local s = _sessions[hero]
    if s == nil then
        s = { hits = 0, stacks = 0, wSeq = 0, rSeq = 0 }
        _sessions[hero] = s
    end
    return s
end

local function getHeroPower(hero)
    local lv = math.max(1, Bridge.Hero.getLevel(hero) or 1)
    local agiVal = math.max(0, Bridge.Hero.getAgi(hero, true) or 0)
    local ap = 0
    if type(Bridge.Unit.getState) == "function" and type(Bridge.Unit.baseDamageState) == "function" then
        ap = math.max(0, (Bridge.Unit.getState(hero, Bridge.Unit.baseDamageState()) or 0) + 2.5)
    end
    return lv, agiVal, ap
end

local function syncHudState(pid, hero)
    if pid == nil then
        return
    end
    local s = hero ~= nil and ensureSession(hero) or { hits = 0, stacks = 0 }
    local st = Entity.ensureHeroSpec(pid, "ranger", {
        stacks = 0,
        maxStacks = 6,
        hits = 0,
        hasteRemain = 0,
        bonusSplit = 0,
    })
    local focusBuff = hero ~= nil and BuffManager.get(hero, KEY_FOCUS) or nil
    local hasteBuff = hero ~= nil and BuffManager.get(hero, KEY_HASTE) or nil
    st.stacks = focusBuff ~= nil and (focusBuff.data.stacks or s.stacks or 0) or 0
    st.maxStacks = cfg().passive.maxStacks
    st.hits = s.hits or 0
    st.hasteRemain = hasteBuff ~= nil and math.max(0, hasteBuff.remain or 0) or 0
    st.bonusSplit = hasteBuff ~= nil and (hasteBuff.data.split or 0) or 0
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

local function enumCorridorEnemies(owner, ox, oy, dx, dy, length, halfWidth)
    local half = length / 2
    local searchR = math.sqrt(half * half + halfWidth * halfWidth) + 1
    return enumEnemiesSorted(owner, ox + dx * half, oy + dy * half, searchR, function(u)
        local ux, uy = Bridge.Unit.getXY(u)
        local along, across = Bridge.Util.corridorProjection(ox, oy, dx, dy, ux, uy)
        return along >= -1e-6 and along <= length + 1e-6 and math.abs(across) <= halfWidth + 1e-6
    end)
end

local function safeDirection(hx, hy, tx, ty)
    local dx, dy, dist = Bridge.Util.directionTo(hx, hy, tx or hx, ty or hy, 0.001)
    if dist < 0.001 then
        dx, dy = 1, 0
    end
    local deg = Bridge.Util.angleBetween(hx, hy, hx + dx * 100, hy + dy * 100)
    return dx, dy, deg
end

local function isHeavyTarget(target)
    return Bridge.Unit.isHero(target)
        or Bridge.Unit.isStructure(target)
        or (type(Entity.hasTag) == "function" and Entity.hasTag(target, "boss"))
end

local function playSfx(path, x, y, cd)
    if type(Bridge.PlaySoundAt) == "function" then
        Bridge.PlaySoundAt(path, x, y, 70, cd or 0.08)
    end
end

local function applyStagger(target, dur)
    if not Bridge.Unit.isAlive(target) or (dur or 0) <= 0 then
        return
    end
    BuffManager.apply(target, {
        key = KEY_STAGGER,
        duration = dur,
        pausesUnit = true,
    })
end

local function applyMark(target, dur)
    if not Bridge.Unit.isAlive(target) then
        return
    end
    BuffManager.apply(target, {
        key = KEY_MARK,
        duration = dur or cfg().passive.markDur,
        data = {},
    })
end

---尝试消耗目标身上的【猎风印记】，返回增伤倍率与是否成功引爆
local function tryDetonateMark(caster, pid, target, extraOnDetonate)
    local mark = BuffManager.get(target, KEY_MARK)
    if mark == nil then
        return 1.0, false
    end
    BuffManager.remove(target, KEY_MARK)
    local p = cfg().passive
    local isEx = hasExclusiveFlag(pid, "ranger_pierce_mark")
    local bonus = isEx and (p.markBonusEx or 0.60) or (p.markBonus or 0.30)

    if (p.markManaGain or 0) > 0 then
        local cur = Bridge.Unit.getState(caster, Bridge.CONST.UNIT_STATE_MANA) or 0
        local maxMp = math.max(1, Bridge.Unit.getState(caster, Bridge.CONST.UNIT_STATE_MAX_MANA) or 1)
        Bridge.Unit.setState(caster, Bridge.CONST.UNIT_STATE_MANA, math.min(maxMp, cur + p.markManaGain))
    end
    if extraOnDetonate then
        local tx, ty = Bridge.Unit.getXY(target)
        Bridge.Effect.timed(VFX_HOLY_BOLT, tx, ty, 0.55, 0.95)
        Bridge.Effect.floatText("印记引爆!", tx, ty, { r = 140, g = 255, b = 180, size = 0.022, z = 58 })
    end
    return 1 + bonus, true
end

local function stackFocus(hero, pid, addCount)
    local p = cfg().passive
    local cur = BuffManager.get(hero, KEY_FOCUS)
    local prev = cur ~= nil and (cur.data.stacks or 0) or 0
    local nextStacks = math.min(p.maxStacks, prev + (addCount or 1))
    local s = ensureSession(hero)
    s.stacks = nextStacks

    local function writeFocusAttrs(stacks)
        if pid ~= nil then
            AttrManager.setSource(pid, ATTR_FOCUS, {
                agi = stacks * p.agiPerStack,
                crit = stacks * p.critPerStack,
                spd = stacks * p.spdPerStack,
            })
            AttrManager.recalc(pid)
        end
    end

    BuffManager.apply(hero, {
        key = KEY_FOCUS,
        duration = p.stackDur,
        data = { stacks = nextStacks },
        onAttach = function()
            writeFocusAttrs(nextStacks)
        end,
        onRefresh = function(h)
            h.data.stacks = nextStacks
            writeFocusAttrs(nextStacks)
        end,
        onDetach = function()
            s.stacks = 0
            if pid ~= nil then
                AttrManager.removeSource(pid, ATTR_FOCUS)
                AttrManager.recalc(pid)
                syncHudState(pid, hero)
            end
        end,
    })
    if pid ~= nil then
        syncHudState(pid, hero)
    end
end

---初始化指定玩家的逐风游侠会话与专属 HUD 数据
function Ranger.setupForPlayer(pid, hero)
    if hero == nil or hero == 0 or not isRangerUnit(hero) then
        return
    end
    ensureSession(hero)
    if pid ~= nil then
        syncHudState(pid, hero)
    end
end

function Ranger.getState(pid)
    return Entity.ensureHeroSpec(pid, "ranger", {
        stacks = 0,
        maxStacks = 6,
        hits = 0,
        hasteRemain = 0,
        bonusSplit = 0,
    })
end

------------------------------------------------------------------
-- Q 穿云裂箭（920 码直线穿刺光箭 + 击退小兵 + 引爆印记 + 无印记者挂印记）
------------------------------------------------------------------
function Ranger.castQ(caster, tx, ty)
    if not isRangerUnit(caster) or not Bridge.Unit.isAlive(caster) or isGameEnded() then
        return false
    end
    local q = cfg().q
    local pid = heroPidOf(caster)
    local owner = Bridge.Player.owner(caster)
    local hx, hy = Bridge.Unit.getXY(caster)
    local dx, dy, deg = safeDirection(hx, hy, tx, ty)
    if type(Bridge.Unit.setFacing) == "function" then
        Bridge.Unit.setFacing(caster, deg)
    end
    pcall(Bridge.Unit.setAnimation, caster, "attack")

    playSfx(SFX_ARROW, hx, hy, 0.06)
    for step = 1, 4 do
        local dist = q.length * step / 4
        Bridge.Effect.timed(VFX_ARROW_PIERCE, hx + dx * dist, hy + dy * dist, 0.45,
            { scale = 1.05, yawDeg = deg }, { core = (step == 1 or step == 4) })
    end
    Bridge.Effect.floatText("穿云裂箭!", hx, hy, { r = 135, g = 245, b = 185, size = 0.025, z = 62 })

    local lv, agiVal, ap = getHeroPower(caster)
    local baseDmg = q.dmgBase + lv * q.dmgPerLv + agiVal * q.dmgPerAgi + ap * q.dmgPerAp
    local enemies = enumCorridorEnemies(owner, hx, hy, dx, dy, q.length, q.halfWidth)

    if #enemies > 0 and hasExclusiveFlag(pid, "ranger_pierce_mark") then
        stackFocus(caster, pid, 2)
    end

    for i = 1, #enemies do
        local u = enemies[i]
        local markMult, detonated = tryDetonateMark(caster, pid, u, true)
        Damage.fire {
            source = caster,
            target = u,
            amount = baseDmg * markMult,
            type = Damage.TYPE_PHYSICAL,
            element = "light",
        }
        if Bridge.Unit.isAlive(u) then
            if not detonated then
                applyMark(u)
            end
            if not isHeavyTarget(u) and q.pushDist > 0 then
                local ux, uy = Bridge.Unit.getXY(u)
                Bridge.Unit.setXY(u, ux + dx * q.pushDist, uy + dy * q.pushDist)
            end
        end
    end
    if pid ~= nil then
        syncHudState(pid, caster)
    end
    return true
end

------------------------------------------------------------------
-- W 霜风箭雨（锁地 340 码 3 波冰霜箭雨 + 减速 + 引爆印记停步）
------------------------------------------------------------------
function Ranger.castW(caster, tx, ty)
    if not isRangerUnit(caster) or not Bridge.Unit.isAlive(caster) or isGameEnded() then
        return false
    end
    local w = cfg().w
    local pid = heroPidOf(caster)
    local owner = Bridge.Player.owner(caster)
    local hx, hy = Bridge.Unit.getXY(caster)
    local lockX = tx or hx
    local lockY = ty or hy
    local s = ensureSession(caster)
    s.wSeq = (s.wSeq or 0) + 1
    local mySeq = s.wSeq

    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Effect.timed(VFX_FROST_CIRCLE, lockX, lockY, 1.0, w.radius / 220, { core = true })
    Bridge.Effect.floatText("霜风箭雨!", lockX, lockY, { r = 120, g = 225, b = 255, size = 0.025, z = 62 })

    local function strikeWave(wi)
        if isGameEnded() or not Bridge.Unit.isAlive(caster) or s.wSeq ~= mySeq then
            return
        end
        playSfx(SFX_FROST, lockX, lockY, 0.06)
        Bridge.Effect.timed(VFX_BLIZZARD, lockX, lockY, 0.85, w.radius / 230, { core = true })
        Bridge.Effect.timed(VFX_FROST_NOVA, lockX, lockY, 0.75, 1.15, { core = true })
        for k = 1, 4 do
            local deg = (k - 1) * 90 + wi * 30
            local px, py = Bridge.Util.polarOffset(lockX, lockY, w.radius * 0.52, deg)
            Bridge.Effect.timed(VFX_BLIZZARD, px, py, 0.65, 0.85)
        end

        local lv, agiVal = getHeroPower(caster)
        local dmg = w.dmgBase + lv * w.dmgPerLv + agiVal * w.dmgPerAgi
        local critMult = type(Damage.rollSpellCrit) == "function" and Damage.rollSpellCrit(caster, lockX, lockY) or 1
        local enemies = enumEnemiesSorted(owner, lockX, lockY, w.radius)
        for i = 1, #enemies do
            local u = enemies[i]
            local markMult, detonated = tryDetonateMark(caster, pid, u, false)
            Damage.fire {
                source = caster,
                target = u,
                amount = dmg * markMult,
                type = Damage.TYPE_MAGIC,
                element = "frost",
                spellCritMult = critMult,
            }
            if Bridge.Unit.isAlive(u) then
                Skills.applySlow(u, w.slowRatio, w.slowDur)
                if detonated then
                    applyStagger(u, w.markStaggerDur)
                end
            end
        end
    end

    for wi = 1, #w.waveDelays do
        local delay = w.waveDelays[wi]
        if delay <= 0 then
            strikeWave(wi)
        else
            Bridge.Timer.after(delay, function()
                strikeWave(wi)
            end)
        end
    end
    return true
end

------------------------------------------------------------------
-- E 逐风后跃（延迟 0.05s 反向位移 + 原点霜风陷阱 + 移速/物暴/分裂箭增益）
------------------------------------------------------------------
function Ranger.castE(caster, tx, ty)
    if not isRangerUnit(caster) or not Bridge.Unit.isAlive(caster) or isGameEnded() then
        return false
    end
    local e = cfg().e
    local pid = heroPidOf(caster)
    local owner = Bridge.Player.owner(caster)
    local hx, hy = Bridge.Unit.getXY(caster)
    local dx, dy = safeDirection(hx, hy, tx, ty)
    -- 向目标方向的反方向后跃（风筝拉扯）
    local backX, backY = -dx, -dy
    local targetX, targetY = hx + backX * e.dashDist, hy + backY * e.dashDist

    playSfx(SFX_WIND, hx, hy, 0.08)
    Bridge.Effect.timed(VFX_FROST_NOVA, hx, hy, 0.80, e.trapRadius / 200, { core = true })
    Bridge.Effect.timed(VFX_RING, hx, hy, 0.70, e.trapRadius / 220, { core = true })
    Bridge.Effect.floatText("逐风后跃!", hx, hy, { r = 135, g = 255, b = 215, size = 0.024, z = 62 })

    -- 原点霜风陷阱伤害与强减速
    local lv, agiVal = getHeroPower(caster)
    local trapDmg = e.dmgBase + lv * e.dmgPerLv + agiVal * e.dmgPerAgi
    local critMult = type(Damage.rollSpellCrit) == "function" and Damage.rollSpellCrit(caster, hx, hy) or 1
    local enemies = enumEnemiesSorted(owner, hx, hy, e.trapRadius)
    for i = 1, #enemies do
        local u = enemies[i]
        Damage.fire {
            source = caster,
            target = u,
            amount = trapDmg,
            type = Damage.TYPE_MAGIC,
            element = "frost",
            spellCritMult = critMult,
        }
        if Bridge.Unit.isAlive(u) then
            Skills.applySlow(u, e.slowRatio, e.slowDur)
            applyMark(u)
        end
    end

    -- 挂载逐风疾步增益（移速 + 物暴 + 额外分裂箭）
    local function writeHasteAttrs()
        if pid ~= nil then
            AttrManager.setSource(pid, ATTR_HASTE, {
                spd = e.buffSpd,
                crit = e.buffCrit,
                split = e.buffSplit,
            })
            AttrManager.recalc(pid)
        end
    end
    BuffManager.apply(caster, {
        key = KEY_HASTE,
        duration = e.buffDur,
        data = { split = e.buffSplit },
        onAttach = function()
            writeHasteAttrs()
        end,
        onRefresh = function(h)
            h.data.split = e.buffSplit
            writeHasteAttrs()
        end,
        onDetach = function()
            if pid ~= nil then
                AttrManager.removeSource(pid, ATTR_HASTE)
                AttrManager.recalc(pid)
                syncHudState(pid, caster)
            end
        end,
    })

    -- 延迟位移（避开同帧改坐标打断通魔导致退 CD）
    Bridge.Timer.after(e.startDelay, function()
        if isGameEnded() or not Bridge.Unit.isAlive(caster) then
            return
        end
        Bridge.Unit.setXY(caster, targetX, targetY)
        Bridge.Effect.timed(VFX_HOLY_BOLT, targetX, targetY, 0.55, 0.95, { core = true })
    end)

    if pid ~= nil then
        syncHudState(pid, caster)
    end
    return true
end

------------------------------------------------------------------
-- R 星陨万箭（440 码锁地预警 + 5 波光箭齐射 + 终结星陨裁决）
------------------------------------------------------------------
function Ranger.castR(caster, tx, ty)
    if not isRangerUnit(caster) or not Bridge.Unit.isAlive(caster) or isGameEnded() then
        return false
    end
    local r = cfg().r
    local pid = heroPidOf(caster)
    local owner = Bridge.Player.owner(caster)
    local hx, hy = Bridge.Unit.getXY(caster)
    local lockX = tx or hx
    local lockY = ty or hy
    local s = ensureSession(caster)
    s.rSeq = (s.rSeq or 0) + 1
    local mySeq = s.rSeq

    pcall(Bridge.Unit.setAnimation, caster, "spell")
    playSfx(SFX_STARFALL, lockX, lockY, 0.08)
    local warnFx = Bridge.Effect.timed(VFX_TELEGRAPH, lockX, lockY, r.finaleDelay + 0.1, r.radius / 200, { core = true })
    Bridge.Effect.timed(VFX_STARFALL_CAST, lockX, lockY, r.finaleDelay, 1.8, { core = true })
    Bridge.Effect.floatText("星陨万箭!", lockX, lockY, { r = 255, g = 230, b = 115, size = 0.028, z = 68 })

    local critMult = type(Damage.rollSpellCrit) == "function" and Damage.rollSpellCrit(caster, lockX, lockY) or 1

    local function strikeWave(wi)
        if isGameEnded() or not Bridge.Unit.isAlive(caster) or s.rSeq ~= mySeq then
            if warnFx ~= nil then
                Bridge.Effect.destroy(warnFx)
                warnFx = nil
            end
            return
        end
        for k = 1, 5 do
            local deg = (k - 1) * 72 + wi * 24
            local px, py = Bridge.Util.polarOffset(lockX, lockY, r.radius * 0.58, deg)
            Bridge.Effect.timed(VFX_STARFALL_HIT, px, py, 0.70, 1.05)
        end
        local lv, agiVal = getHeroPower(caster)
        local dmg = r.waveDmgBase + lv * r.waveDmgPerLv + agiVal * r.waveDmgPerAgi
        local enemies = enumEnemiesSorted(owner, lockX, lockY, r.radius)
        for i = 1, #enemies do
            local u = enemies[i]
            local markMult = tryDetonateMark(caster, pid, u, false)
            Damage.fire {
                source = caster,
                target = u,
                amount = dmg * markMult,
                type = Damage.TYPE_MAGIC,
                element = "light",
                spellCritMult = critMult,
            }
            if Bridge.Unit.isAlive(u) then
                Skills.applySlow(u, 0.30, 1.2)
            end
        end
    end

    for wi = 1, #r.waveDelays do
        Bridge.Timer.after(r.waveDelays[wi], function()
            strikeWave(wi)
        end)
    end

    Bridge.Timer.after(r.finaleDelay, function()
        if warnFx ~= nil then
            Bridge.Effect.destroy(warnFx)
            warnFx = nil
        end
        if isGameEnded() or not Bridge.Unit.isAlive(caster) or s.rSeq ~= mySeq then
            return
        end
        playSfx(SFX_STARFALL, lockX, lockY, 0.05)
        Bridge.Effect.timed(VFX_RING, lockX, lockY, 0.95, r.radius / 220, { core = true })
        Bridge.Effect.timed(VFX_STARFALL_HIT, lockX, lockY, 1.25, 2.0, { core = true })
        local lv, agiVal = getHeroPower(caster)
        local dmg = r.finaleDmgBase + lv * r.finaleDmgPerLv + agiVal * r.finaleDmgPerAgi
        local enemies = enumEnemiesSorted(owner, lockX, lockY, r.radius)
        for i = 1, #enemies do
            local u = enemies[i]
            Damage.fire {
                source = caster,
                target = u,
                amount = dmg,
                type = Damage.TYPE_MAGIC,
                element = "light",
                spellCritMult = critMult,
            }
            if Bridge.Unit.isAlive(u) then
                applyStagger(u, r.finaleStaggerDur)
            end
        end
    end)
    return true
end

------------------------------------------------------------------
-- 初始化：注册 A041~A044 施法 + A045 追风箭意普攻联动 + 死亡/局终清理
------------------------------------------------------------------
function Ranger.init()
    if _inited then
        return
    end
    _inited = true

    if type(Bridge.PreloadSound) == "function" then
        Bridge.PreloadSound(SFX_ARROW)
        Bridge.PreloadSound(SFX_FROST)
        Bridge.PreloadSound(SFX_STARFALL)
        Bridge.PreloadSound(SFX_WIND)
    end

    Bridge.Event.onSpellEffect(Bridge.Util.s2id("A041"), function(caster, _, tx, ty)
        Ranger.castQ(caster, tx, ty)
    end)
    Bridge.Event.onSpellEffect(Bridge.Util.s2id("A042"), function(caster, _, tx, ty)
        Ranger.castW(caster, tx, ty)
    end)
    Bridge.Event.onSpellEffect(Bridge.Util.s2id("A043"), function(caster, _, tx, ty)
        Ranger.castE(caster, tx, ty)
    end)
    Bridge.Event.onSpellEffect(Bridge.Util.s2id("A044"), function(caster, _, tx, ty)
        Ranger.castR(caster, tx, ty)
    end)

    -- 被动 A045：普攻叠追风箭意（上限 6 层），每 3 次普攻射出追风分裂箭并附着猎风印记
    EventBus.on("ON_HERO_ATTACK_HIT", function(ctx)
        if isGameEnded() or ctx == nil then
            return
        end
        local hero = ctx.source
        if hero == nil or not isRangerUnit(hero) or not Bridge.Unit.isAlive(hero) then
            return
        end
        local pid = heroPidOf(hero)
        if pid == nil or not isRangerActiveForPid(pid) then
            return
        end
        stackFocus(hero, pid, 1)

        local p = cfg().passive
        local s = ensureSession(hero)
        s.hits = (s.hits or 0) + 1
        local target = ctx.target
        if s.hits >= p.volleyEvery then
            s.hits = 0
            if target ~= nil and target ~= 0 and Bridge.Unit.isAlive(target) then
                applyMark(target)
                local tx, ty = Bridge.Unit.getXY(target)
                local owner = Bridge.Player.owner(hero)
                local lv, agiVal = getHeroPower(hero)
                local volleyDmg = p.volleyBase + lv * p.volleyPerLv + agiVal * p.volleyPerAgi
                local extra = hasExclusiveFlag(pid, "ranger_split_barrage") and 1 or 0
                local extras = Damage.pickNearestEnemies(tx, ty, p.volleyRadius, p.volleyExtraTargets + extra, owner, target)
                local hx, hy = Bridge.Unit.getXY(hero)
                for i = 1, #extras do
                    local u = extras[i]
                    local ux, uy = Bridge.Unit.getXY(u)
                    local deg = Bridge.Util.angleBetween(hx, hy, ux, uy)
                    Bridge.Effect.timed(VFX_ARROW_PIERCE, ux, uy, 0.45, { scale = 0.88, yawDeg = deg }, { core = true })
                    Damage.fire {
                        source = hero,
                        target = u,
                        amount = volleyDmg,
                        type = Damage.TYPE_PHYSICAL,
                        element = "light",
                        isSecondary = true,
                        isSkill = true,
                        fromNativeAttack = true,
                    }
                    if Bridge.Unit.isAlive(u) then
                        applyMark(u)
                    end
                end
                if #extras > 0 then
                    Bridge.Effect.floatText(string.format("追风齐射 x%d", #extras), tx, ty,
                        { r = 150, g = 245, b = 195, size = 0.020, z = 54 })
                end
            end
        end
        syncHudState(pid, hero)
    end)

    Bridge.Event.onUnitDeath(function(dyingUnit)
        if not isRangerUnit(dyingUnit) then
            return
        end
        local s = ensureSession(dyingUnit)
        s.wSeq = (s.wSeq or 0) + 1
        s.rSeq = (s.rSeq or 0) + 1
        s.stacks = 0
        s.hits = 0
        local pid = heroPidOf(dyingUnit)
        if pid ~= nil then
            AttrManager.removeSource(pid, ATTR_FOCUS)
            AttrManager.removeSource(pid, ATTR_HASTE)
            AttrManager.recalc(pid)
            syncHudState(pid, dyingUnit)
        end
    end)

    Bridge.Log.info("[HeroRanger] 逐风游侠·希尔维娅（H007）技能组 A041~A045 注册完成")
end

return Ranger
