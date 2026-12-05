---[L3] 炽焰龙裔·赤龙骑士（H005 血精灵副官剑士 / H006 炽焰真龙）专属技能模块
---DK1 D 龙裔真身（A033）：当前法力 >= 50% 可化身为红龙（H006，560 码远程龙息），高速耗蓝至 0 强制退回人形态，亦可手动按 D 提前退出。
---DK2 被动 龙血熔炉（A034）：人形态普攻与击杀高效回蓝并叠龙血余烬；龙形态停止普攻回蓝，转为远程龙炎溅射+灼烧，技能按法力占比最高 +30% 增伤。
---DK3 Q 断龙刺（A029，人形态单体）<-> 炽焰吐息（A035，龙形态远程范围）
---DK4 W 龙焰横扫（A030，人形态近身群体）<-> 陨星龙弹（A036，龙形态远程三波火雨）
---DK5 E 龙鳞护佑（A031，人形态自身护盾/回蓝）<-> 龙威烈域（A037，龙形态范围护盾/友军光环/灼烧）
---DK6 R 斩龙断空（A032，人形态直线斩波）<-> 烬世龙灾（A038，龙形态三连红龙炎柱）

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local Match = require "core.match_state"
local Entity = require "core.entity"
local Damage = require "core.damage_pipeline"
local BuffManager = require "core.buff_manager"
local AttrManager = require "core.attr_manager"
local Skills = require "modules.skills"

---@class HeroDragonKnight
local DragonKnight = {}

local HUMAN_TYPE_STR = "H005"
local DRAGON_TYPE_STR = "H006"
local HUMAN_TYPE = Bridge.Util.s2id(HUMAN_TYPE_STR)
local DRAGON_TYPE = Bridge.Util.s2id(DRAGON_TYPE_STR)

local ABIL_D_STR = "A033"
local ABIL_PASSIVE_STR = "A034"
local MORPH_TO_DRAGON_STR = "A039"
local MORPH_TO_HUMAN_STR = "A040"

local HUMAN_SLOTS = { q = "A029", w = "A030", e = "A031", r = "A032" }
local DRAGON_SLOTS = { q = "A035", w = "A036", e = "A037", r = "A038" }
local SLOT_ORDER = { "q", "w", "e", "r" }

local KEY_DRAGON_FORM = "dragon_form"
local KEY_FURNACE = "dragon_furnace"
local KEY_BURN = "dragon_burn"
local KEY_SUNDER = "dragon_sunder"
local KEY_STAGGER = "dragon_stagger"
local KEY_SCALE_BUFF = "dragon_scale_buff"
local KEY_SCALE_SHIELD = "dragon_scale_shield"
local KEY_DOMAIN_SELF = "dragon_domain_self"
local KEY_DOMAIN_ALLY = "dragon_domain_ally"

local ATTR_FURNACE = "dk_furnace"
local ATTR_SCALE = "dk_scale"
local ATTR_DOMAIN_PREFIX = "dk_domain_"

local ICON_D_TO_DRAGON = [[dragonknight\icons\BTNDragonFormToggle.blp]]
local ICON_D_TO_HUMAN = [[dragonknight\icons\BTNDragonFormRevert.blp]]

local VFX = {
    transformBurst = [[dragonknight\models\DragonTransformBurst.mdx]],
    lanceThrust = [[dragonknight\models\DragonLanceThrust.mdx]],
    breathCone = [[dragonknight\models\DragonBreathCone.mdx]],
    meteorStrike = [[dragonknight\models\DragonMeteorStrike.mdx]],
    domainAura = [[dragonknight\models\DragonDomainAura.mdx]],
    cataclysm = [[dragonknight\models\DragonCataclysm.mdx]],
    fireExplode = [[Abilities\Spells\Other\Incinerate\FireLordDeathExplode.mdx]],
    flameRing = [[Abilities\Spells\Human\FlameStrike\FlameStrike1.mdx]],
    innerFire = [[Abilities\Spells\Human\InnerFire\InnerFireTarget.mdl]],
    warStomp = [[Abilities\Spells\Orc\WarStomp\WarStompCaster.mdx]],
}

local SFX = {
    dragonRoar  = [[Units\Creeps\BlackDragon\BlackDragonAttack1.wav]],
    transform   = [[Abilities\Spells\Human\FlameStrike\FlameStrikeBirth1.wav]],
    revert      = [[Abilities\Spells\NightElf\Immolation\ImmolationDecay1.wav]],
    shieldLock  = [[Abilities\Spells\Human\Defend\DefendCaster.wav]],
    innerFire   = [[Abilities\Spells\Human\InnerFire\InnerFireBirth.wav]],
    lance       = [[Sound\Units\Combat\MetalHeavySliceMetal1.wav]],
    searLaunch  = [[Abilities\Weapons\SearingArrow\SearingArrowMissileLaunch1.wav]],
    searHit     = [[Abilities\Weapons\SearingArrow\SearingArrowTarget1.wav]],
    fireLaunch  = [[Abilities\Weapons\FireBallMissile\FireBallMissileLaunch1.wav]],
    fireHit     = [[Abilities\Weapons\FireBallMissile\FireBallMissileDeath.wav]],
    flameImpact = [[Abilities\Weapons\LordofFlameMissile\HeroFlameLordMissileImpact.wav]],
    sweep       = [[Units\Orc\HeroBladeMaster\CriticalStrike.wav]],
    ignite      = [[Abilities\Spells\NightElf\Immolation\ImmolationTarget1.wav]],
    breath      = [[Abilities\Spells\Other\BreathOfFire\BreathOfFire1.wav]],
    meteorFall  = [[Abilities\Spells\Other\Volcano\VolcanicRockLaunch1.wav]],
    meteorHit   = [[Abilities\Spells\Demon\RainOfFire\RainOfFireTarget1.wav]],
    shockwave   = [[Abilities\Spells\Orc\Shockwave\Shockwave.wav]],
    cataclysm   = [[Abilities\Spells\Human\FlameStrike\FlameStrikeTargetWaveNonLoop1.wav]],
    incinerate  = [[Abilities\Spells\Other\Incinerate\Incinerate1.wav]],
    quake       = [[Abilities\Spells\Orc\EarthQuake\EarthquakeRock.wav]],
}

local function preloadDragonSounds()
    if type(Bridge.PreloadSound) ~= "function" then
        return
    end
    for _, path in Bridge.Util.safePairs(SFX) do
        Bridge.PreloadSound(path)
    end
end

local function playSfxLayers(layers, x, y, z)
    if type(Bridge.PlaySoundLayer) == "function" then
        Bridge.PlaySoundLayer(layers, x, y, z or 75)
        return
    end
    if type(Bridge.PlaySoundAt) ~= "function" then
        return
    end
    for i = 1, #layers do
        local item = layers[i]
        if item ~= nil and item.path ~= nil then
            local delay = item.delay or 0
            local opts = { volume = item.volume or 122, pitch = item.pitch or 1.0, channel = item.channel or 0 }
            if delay <= 0 then
                Bridge.PlaySoundAt(item.path, x, y, z or 75, item.cd or 0.06, opts)
            else
                Bridge.Timer.after(delay, function()
                    if not Match.isOver() then
                        Bridge.PlaySoundAt(item.path, x, y, z or 75, item.cd or 0.06, opts)
                    end
                end)
            end
        end
    end
end

local _inited = false
local _sessions = {}       -- unit -> session table
local _allyAuraHandles = {} -- allyUnit -> { dkHero = hero, attrKey = key }
local _cdTokenSeq = 0

---@return table
local function cfg()
    return require("config.balance_cfg").dragonknight
end

local function skillsCfg()
    return require("config.skills_cfg")
end

local function isGameEnded()
    return Match.isOver()
end

local function isDragonKnightUnit(u)
    if u == nil or u == 0 then
        return false
    end
    local tid = Bridge.Unit.typeId(u)
    return tid == HUMAN_TYPE or tid == DRAGON_TYPE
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
    if owner == nil then
        return nil
    end
    return Bridge.Player.idOf(owner)
end

local function isDragonKnightActiveForPid(pid)
    if pid == nil then
        return false
    end
    if Entity.getHeroSpecWidget(pid) == "dragonknight" then
        return true
    end
    return Entity.getHeroPassiveKey(pid) == "dragonknight"
end

local function ensureSession(hero)
    local s = _sessions[hero]
    if s == nil then
        s = {
            isDragon = (Bridge.Unit.typeId(hero) == DRAGON_TYPE),
            drainTimer = nil,
            domainTimer = nil,
            domainFx = nil,
            scaleFx = nil,
            rSeq = 0,
            wSeq = 0,
            formSeq = 0,
            slotCd = {}, -- slot -> { endAt = num, maxCd = num, token = int }
            activeTimers = {},
        }
        _sessions[hero] = s
    end
    return s
end

---读取龙裔骑士 HUD 状态数据
---@param pid integer
---@return table
function DragonKnight.getState(pid)
    return Entity.ensureHeroSpec(pid, "dragonknight", {
        isDragon = false,
        manaPct = 100,
        canTransform = true,
        drainPerSec = 0,
        remainSec = 0,
        furnaceStacks = 0,
        shieldRemain = 0,
        shieldMax = 0,
        domainActive = false,
    })
end

local function safeDirection(ox, oy, tx, ty)
    local nx = tx ~= nil and tx or ox
    local ny = ty ~= nil and ty or oy
    local dx, dy, dist = Bridge.Util.directionTo(ox, oy, nx, ny)
    if dist < 1e-6 then
        return 1, 0, 0
    end
    return dx, dy, Bridge.Util.angleBetween(ox, oy, nx, ny)
end

local function nowSec()
    if type(Bridge.now) == "function" then
        return Bridge.now()
    end
    return 0
end

local function getHeroPower(hero)
    local lv = math.max(1, Bridge.Hero.getLevel(hero) or 1)
    local intVal = math.max(0, Bridge.Hero.getInt(hero, true) or 0)
    local strVal = math.max(0, Bridge.Hero.getStr(hero, true) or 0)
    return lv, intVal, strVal
end

local function getSpellDamageAmp(hero)
    local s = _sessions[hero]
    if s == nil or not s.isDragon then
        return 1.0
    end
    local curMana = math.max(0, Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MANA) or 0)
    local maxMana = math.max(1, Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MAX_MANA) or 1)
    local ratio = math.max(0, math.min(1, curMana / maxMana))
    return 1.0 + ratio * cfg().passive.dragonManaAmpMax
end

local function calcDrainPerSec(hero)
    local f = cfg().form
    local maxMana = math.max(1, Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MAX_MANA) or 1)
    return maxMana * f.drainMaxManaPctPerSec + f.drainFlatPerSec
end

local function gainMana(hero, amount, floatColor)
    if hero == nil or hero == 0 or not Bridge.Unit.isAlive(hero) or amount <= 0 then
        return 0
    end
    local maxMana = math.max(1, Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MAX_MANA) or 1)
    local curMana = math.max(0, Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MANA) or 0)
    local nextMana = math.min(maxMana, curMana + amount)
    local gained = nextMana - curMana
    Bridge.Unit.setState(hero, Bridge.CONST.UNIT_STATE_MANA, nextMana)
    if floatColor and gained >= 5 then
        local hx, hy = Bridge.Unit.getXY(hero)
        Bridge.Effect.floatText("+" .. math.floor(gained) .. " 蓝", hx, hy, {
            r = 90, g = 195, b = 255, size = 0.020, z = 58, lifespan = 1.0, fadepoint = 0.5,
        })
    end
    return gained
end

local function sortUnitsByHandleId(list)
    table.sort(list, function(a, b)
        return Bridge.Unit.handleId(a) < Bridge.Unit.handleId(b)
    end)
    return list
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
    return sortUnitsByHandleId(list)
end

local function enumCorridorEnemies(owner, ox, oy, dx, dy, length, halfWidth)
    local half = length * 0.5
    local midX, midY = ox + dx * half, oy + dy * half
    local searchR = math.sqrt(half * half + halfWidth * halfWidth) + 1
    return enumEnemiesSorted(owner, midX, midY, searchR, function(u)
        local ux, uy = Bridge.Unit.getXY(u)
        local along, across = Bridge.Util.corridorProjection(ox, oy, dx, dy, ux, uy)
        return along >= -1e-6 and along <= length + 1e-6 and math.abs(across) <= halfWidth + 1e-6
    end)
end

local function isHeavyTarget(target)
    return Bridge.Unit.isHero(target)
        or Bridge.Unit.isStructure(target)
        or (type(Entity.hasTag) == "function" and Entity.hasTag(target, "boss"))
end

local function applyBurn(caster, target, dur, isSecondary)
    if not Bridge.Unit.isAlive(target) or not Bridge.Unit.isAlive(caster) then
        return
    end
    BuffManager.apply(target, {
        key = KEY_BURN,
        duration = dur,
        tickInterval = 1.0,
        data = { caster = caster, isSecondary = isSecondary == true },
        onTick = function(h)
            if isGameEnded() or not Bridge.Unit.isAlive(h.target) then
                return false
            end
            local src = h.data.caster
            if not Bridge.Unit.isAlive(src) then
                return false
            end
            local lv, intVal = getHeroPower(src)
            local p = cfg().passive
            local dps = p.dragonBurnDpsBase + lv * p.dragonBurnDpsPerLv + intVal * p.dragonBurnDpsPerInt
            Damage.fire {
                source = src,
                target = h.target,
                amount = dps,
                type = Damage.TYPE_MAGIC,
                element = "fire",
                isSecondary = true,
                isSkill = true,
                silent = true,
            }
        end,
    })
end

local function applyStagger(target, dur)
    if not Bridge.Unit.isAlive(target) or dur <= 0 then
        return
    end
    BuffManager.apply(target, {
        key = KEY_STAGGER,
        duration = dur,
        pausesUnit = true,
    })
end

local function syncHudState(pid, hero)
    if pid == nil then
        return
    end
    local st = DragonKnight.getState(pid)
    local s = hero ~= nil and _sessions[hero] or nil
    if hero == nil or hero == 0 or s == nil then
        st.isDragon = false
        st.manaPct = 0
        st.canTransform = false
        st.drainPerSec = 0
        st.remainSec = 0
        st.furnaceStacks = 0
        st.shieldRemain = 0
        st.shieldMax = 0
        st.domainActive = false
        return
    end
    local maxMana = math.max(1, Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MAX_MANA) or 1)
    local curMana = math.max(0, Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MANA) or 0)
    local ratio = math.max(0, math.min(1, curMana / maxMana))
    local drain = calcDrainPerSec(hero)
    local furnace = BuffManager.get(hero, KEY_FURNACE)
    local shield = BuffManager.get(hero, KEY_SCALE_SHIELD)
    local shieldRemain = shield ~= nil and math.max(0, math.floor(shield.data.remain or 0)) or 0

    st.isDragon = s.isDragon == true
    st.manaPct = math.floor(ratio * 100 + 0.5)
    st.canTransform = (not st.isDragon) and (ratio + 1e-6 >= cfg().form.minManaPct)
    st.drainPerSec = st.isDragon and math.floor(drain + 0.5) or 0
    st.remainSec = (st.isDragon and drain > 0) and (curMana / drain) or 0
    st.furnaceStacks = furnace ~= nil and (furnace.data.stacks or 0) or 0
    st.shieldRemain = shieldRemain
    if shieldRemain <= 0 then
        st.shieldMax = 0
    end
    st.domainActive = BuffManager.get(hero, KEY_DOMAIN_SELF) ~= nil
end

local function labelTransformSkill(hero, isDragon)
    if hero == nil or hero == 0 then
        return
    end
    local dId = Bridge.Util.s2id(ABIL_D_STR)
    if Bridge.Unit.getAbilityLevel(hero, dId) <= 0 then
        return
    end
    if isDragon then
        Bridge.setAbilityArt(hero, dId, ICON_D_TO_HUMAN)
        Bridge.setAbilityTip(hero, dId, "解除龙化 [D]")
        Bridge.setAbilityUberTip(hero, dId,
            "提前结束赤龙形态，返回血精灵剑士人形态并保留当前剩余法力；法力耗尽时也会自动退回人形态。")
    else
        Bridge.setAbilityArt(hero, dId, ICON_D_TO_DRAGON)
        Bridge.setAbilityTip(hero, dId, "龙裔真身 [D]")
        Bridge.setAbilityUberTip(hero, dId,
            "法力值达 50% 及以上时唤醒赤龙真身：普攻转为 560 码远程龙息，Q/W/E/R 全部质变为大范围远程技能，持续高速耗蓝。")
    end
end

local function recordSlotCooldown(hero, slot, abilIdStr)
    local s = ensureSession(hero)
    local baseCd = skillsCfg().skillCooldowns[abilIdStr] or 0
    if baseCd <= 0 then
        return
    end
    local pid = heroPidOf(hero)
    local okCdr, Cdr = pcall(require, "core.cdr_manager")
    local cdr = (okCdr and type(Cdr) == "table" and type(Cdr.getHeroCdr) == "function" and pid ~= nil)
        and Cdr.getHeroCdr(pid) or 0
    local actualCd = math.max(0.1, baseCd * (1 - cdr / 100))
    _cdTokenSeq = _cdTokenSeq + 1
    local token = _cdTokenSeq
    s.slotCd[slot] = { endAt = nowSec() + actualCd, maxCd = actualCd, token = token }
    Bridge.Timer.after(actualCd + 0.05, function()
        if isGameEnded() or not Bridge.Unit.isAlive(hero) then
            return
        end
        local cur = s.slotCd[slot]
        if cur ~= nil and cur.token == token then
            s.slotCd[slot] = nil
        end
    end)
end

local function cancelCdrPlans(hero)
    local okCdr, Cdr = pcall(require, "core.cdr_manager")
    if okCdr and type(Cdr) == "table" and type(Cdr.cancelUnitPlans) == "function" then
        Cdr.cancelUnitPlans(hero)
    end
end

local function stripForeignFormAbilities(hero, isDragon)
    local oldSet = isDragon and HUMAN_SLOTS or DRAGON_SLOTS
    for i = 1, #SLOT_ORDER do
        local oldId = oldSet[SLOT_ORDER[i]]
        Bridge.Unit.removeAbility(hero, oldId)
    end
end

local function syncFormAbilities(hero, isDragon)
    local s = ensureSession(hero)
    s.formSeq = (s.formSeq or 0) + 1
    local myFormSeq = s.formSeq
    local targetSet = isDragon and DRAGON_SLOTS or HUMAN_SLOTS
    local oldSet = isDragon and HUMAN_SLOTS or DRAGON_SLOTS
    local tNow = nowSec()

    cancelCdrPlans(hero)
    stripForeignFormAbilities(hero, isDragon)

    for i = 1, #SLOT_ORDER do
        local slot = SLOT_ORDER[i]
        local newId = targetSet[slot]
        if Bridge.Unit.getAbilityLevel(hero, newId) <= 0 then
            Bridge.Unit.addAbility(hero, newId, 1)
        end
        local cdInfo = s.slotCd[slot]
        if cdInfo ~= nil then
            local remain = cdInfo.endAt - tNow
            if remain > 0.05 then
                Bridge.setAbilityCooldown(hero, Bridge.Util.s2id(newId), remain, cdInfo.maxCd)
                local expectedToken = cdInfo.token
                local expectedForm = isDragon
                Bridge.Timer.after(remain, function()
                    if isGameEnded() or not Bridge.Unit.isAlive(hero) then
                        return
                    end
                    local cur = s.slotCd[slot]
                    if cur == nil or cur.token ~= expectedToken or s.isDragon ~= expectedForm then
                        return
                    end
                    s.slotCd[slot] = nil
                    if Bridge.Unit.getAbilityLevel(hero, newId) > 0 then
                        Bridge.Unit.removeAbility(hero, newId)
                        Bridge.Unit.addAbility(hero, newId, 1)
                    end
                end)
            else
                s.slotCd[slot] = nil
            end
        end
    end

    if Bridge.Unit.getAbilityLevel(hero, ABIL_D_STR) <= 0 then
        Bridge.Unit.addAbility(hero, ABIL_D_STR, 1)
    end
    if Bridge.Unit.getAbilityLevel(hero, ABIL_PASSIVE_STR) <= 0 then
        Bridge.Unit.addAbility(hero, ABIL_PASSIVE_STR, 1)
    end
    Bridge.Unit.makeAbilityPermanent(hero, ABIL_D_STR)
    Bridge.Unit.makeAbilityPermanent(hero, ABIL_PASSIVE_STR)
    labelTransformSkill(hero, isDragon)

    -- 次帧兜底：防止 ReverseBearForm 变形帧末或同帧延迟回调把旧形态技能带回
    Bridge.Timer.after(0.0, function()
        if isGameEnded() or not Bridge.Unit.isAlive(hero) then
            return
        end
        if s.formSeq ~= myFormSeq or s.isDragon ~= isDragon then
            return
        end
        for i = 1, #SLOT_ORDER do
            local slot = SLOT_ORDER[i]
            if Bridge.Unit.getAbilityLevel(hero, oldSet[slot]) > 0 then
                Bridge.Unit.removeAbility(hero, oldSet[slot])
            end
            if Bridge.Unit.getAbilityLevel(hero, targetSet[slot]) <= 0 then
                Bridge.Unit.addAbility(hero, targetSet[slot], 1)
            end
        end
    end)
end

local function clearAllyAuraBuffsForHero(dkHero)
    for ally, rec in Bridge.Util.safePairs(_allyAuraHandles) do
        if rec.dkHero == dkHero then
            BuffManager.remove(ally, KEY_DOMAIN_ALLY)
            _allyAuraHandles[ally] = nil
        end
    end
end

local function destroySessionVisuals(hero, s)
    if s.domainFx ~= nil then
        Bridge.Effect.destroy(s.domainFx)
        s.domainFx = nil
    end
    if s.scaleFx ~= nil then
        Bridge.Effect.destroy(s.scaleFx)
        s.scaleFx = nil
    end
    if s.domainTimer ~= nil and s.domainTimer.cancel ~= nil then
        s.domainTimer.cancel()
        s.domainTimer = nil
    end
    clearAllyAuraBuffsForHero(hero)
end

local function stopDrainTimer(s)
    if s.drainTimer ~= nil and s.drainTimer.cancel ~= nil then
        s.drainTimer.cancel()
        s.drainTimer = nil
    end
end

---安全退出龙形态（法力归零、手动按 D、死亡、复活、局终共用）
local function exitDragonForm(hero, reason)
    if hero == nil or hero == 0 then
        return false
    end
    local s = ensureSession(hero)
    stopDrainTimer(s)
    if s.domainTimer ~= nil and s.domainTimer.cancel ~= nil then
        s.domainTimer.cancel()
        s.domainTimer = nil
    end
    clearAllyAuraBuffsForHero(hero)
    if s.domainFx ~= nil then
        Bridge.Effect.destroy(s.domainFx)
        s.domainFx = nil
    end
    BuffManager.remove(hero, KEY_DOMAIN_SELF)
    BuffManager.remove(hero, KEY_DRAGON_FORM)

    local pid = heroPidOf(hero)
    local hpRatio = 1.0
    local maxHp = Bridge.Unit.getMaxHp(hero) or 0
    if maxHp > 0 then
        hpRatio = math.max(0.01, math.min(1.0, (Bridge.Unit.getHp(hero) or maxHp) / maxHp))
    end
    local keepMana = math.max(0, Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MANA) or 0)
    if reason == "mana_empty" then
        keepMana = 0
    end

    local wasDragon = s.isDragon or (Bridge.Unit.typeId(hero) == DRAGON_TYPE)
    s.isDragon = false

    cancelCdrPlans(hero)
    stripForeignFormAbilities(hero, false)
    if Bridge.Unit.typeId(hero) == DRAGON_TYPE then
        Bridge.Unit.morphViaReverseBearForm(hero, MORPH_TO_HUMAN_STR)
    end
    syncFormAbilities(hero, false)

    if pid ~= nil then
        AttrManager.recalc(pid)
    end
    if Bridge.Unit.isAlive(hero) then
        local newMaxHp = math.max(1, Bridge.Unit.getMaxHp(hero) or 1)
        Bridge.Unit.setHp(hero, math.max(1, newMaxHp * hpRatio))
        local newMaxMana = math.max(0, Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MAX_MANA) or 0)
        Bridge.Unit.setState(hero, Bridge.CONST.UNIT_STATE_MANA, math.min(newMaxMana, keepMana))
        Bridge.Unit.setMoveSpeed(hero, cfg().form.humanMoveSpeed)
        if wasDragon and reason ~= "silent" and reason ~= "death" and reason ~= "game_over" then
            local hx, hy = Bridge.Unit.getXY(hero)
            Bridge.Effect.timed(VFX.flameRing, hx, hy, 0.7, 0.95, { core = true })
            playSfxLayers({
                { path = SFX.revert, volume = 90, pitch = 1.02, cd = 0.08 },
            }, hx, hy, 70)
            local owner = Bridge.Player.owner(hero)
            if reason == "mana_empty" and owner ~= nil then
                Bridge.Player.msg(owner, Bridge.Util.colorText("ff9933", "【龙裔真身】法力耗尽，已退回人形态！"), 4)
            end
        end
    end
    if pid ~= nil then
        syncHudState(pid, hero)
    end
    return wasDragon
end

local function enterDragonForm(hero)
    if hero == nil or hero == 0 or not Bridge.Unit.isAlive(hero) or isGameEnded() then
        return false
    end
    local s = ensureSession(hero)
    if s.isDragon then
        return false
    end

    local f = cfg().form
    local maxMana = math.max(1, Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MAX_MANA) or 1)
    local curMana = math.max(0, Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MANA) or 0)
    local owner = Bridge.Player.owner(hero)
    if curMana / maxMana + 1e-6 < f.minManaPct then
        if owner ~= nil then
            Bridge.Player.msg(owner, Bridge.Util.colorText("ff6666",
                string.format("法力不足 50%%（当前 %.0f%%），无法化身为炽焰真龙！", curMana / maxMana * 100)), 4)
        end
        local dId = Bridge.Util.s2id(ABIL_D_STR)
        Bridge.setAbilityCooldown(hero, dId, 0, f.toggleCd)
        Bridge.Unit.removeAbility(hero, ABIL_D_STR)
        Bridge.Unit.addAbility(hero, ABIL_D_STR, 1)
        Bridge.Unit.makeAbilityPermanent(hero, ABIL_D_STR)
        labelTransformSkill(hero, false)
        return false
    end

    local hpRatio = 1.0
    local maxHp = Bridge.Unit.getMaxHp(hero) or 0
    if maxHp > 0 then
        hpRatio = math.max(0.01, math.min(1.0, (Bridge.Unit.getHp(hero) or maxHp) / maxHp))
    end
    local pid = heroPidOf(hero)

    s.isDragon = true
    cancelCdrPlans(hero)
    stripForeignFormAbilities(hero, true)
    if Bridge.Unit.typeId(hero) ~= DRAGON_TYPE then
        Bridge.Unit.morphViaReverseBearForm(hero, MORPH_TO_DRAGON_STR)
    end
    syncFormAbilities(hero, true)

    if pid ~= nil then
        AttrManager.recalc(pid)
    end
    local newMaxHp = math.max(1, Bridge.Unit.getMaxHp(hero) or 1)
    Bridge.Unit.setHp(hero, math.max(1, newMaxHp * hpRatio))
    local newMaxMana = math.max(1, Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MAX_MANA) or 1)
    Bridge.Unit.setState(hero, Bridge.CONST.UNIT_STATE_MANA, math.min(newMaxMana, curMana))
    Bridge.Unit.setMoveSpeed(hero, f.dragonMoveSpeed)

    BuffManager.apply(hero, {
        key = KEY_DRAGON_FORM,
        duration = 9999,
    })

    local hx, hy = Bridge.Unit.getXY(hero)
    playSfxLayers({
        { path = SFX.dragonRoar, volume = 114, pitch = 0.94, cd = 0.08 },
        { path = SFX.transform,  volume = 104, pitch = 0.96, cd = 0.08 },
        { path = SFX.breath,     volume = 86,  pitch = 1.06, delay = 0.06, cd = 0.08 },
    }, hx, hy, 90)
    Bridge.Effect.timed(VFX.transformBurst, hx, hy, 0.95, 1.28, { core = true })
    Bridge.Effect.timed(VFX.flameRing, hx, hy, 0.80, 0.95, { core = true })
    Bridge.Effect.floatText("赤龙降世!", hx, hy, { r = 255, g = 140, b = 45, size = 0.026, z = 72 })

    -- 化龙瞬间冲击波 + 轻推普通敌兵
    local lv, intVal = getHeroPower(hero)
    local burstDmg = (f.burstDmgBase + lv * f.burstDmgPerLv + intVal * f.burstDmgPerInt) * getSpellDamageAmp(hero)
    local burstCrit = type(Damage.rollSpellCrit) == "function" and Damage.rollSpellCrit(hero, hx, hy) or 1
    local enemies = enumEnemiesSorted(owner, hx, hy, f.burstRadius)
    for i = 1, #enemies do
        local u = enemies[i]
        Damage.fire {
            source = hero,
            target = u,
            amount = burstDmg,
            type = Damage.TYPE_MAGIC,
            element = "fire",
            spellCritMult = burstCrit,
        }
        if Bridge.Unit.isAlive(u) and not isHeavyTarget(u) and f.burstPushDist > 0 then
            local ux, uy = Bridge.Unit.getXY(u)
            local dx, dy = ux - hx, uy - hy
            local dist = math.sqrt(dx * dx + dy * dy)
            if dist > 1 then
                Bridge.Unit.setXY(u, ux + dx / dist * f.burstPushDist, uy + dy / dist * f.burstPushDist)
            else
                Bridge.Unit.setXY(u, ux + f.burstPushDist, uy)
            end
        end
    end

    -- 开启高速耗蓝周期计时器
    stopDrainTimer(s)
    s.drainTimer = Bridge.Timer.every(f.drainInterval, function()
        if isGameEnded() or not Bridge.Unit.isAlive(hero) then
            exitDragonForm(hero, isGameEnded() and "game_over" or "death")
            return false
        end
        if not s.isDragon then
            return false
        end
        local cur = math.max(0, Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MANA) or 0)
        local drainTick = calcDrainPerSec(hero) * f.drainInterval
        local nextVal = cur - drainTick
        if nextVal <= 0 then
            Bridge.Unit.setState(hero, Bridge.CONST.UNIT_STATE_MANA, 0)
            exitDragonForm(hero, "mana_empty")
            return false
        end
        Bridge.Unit.setState(hero, Bridge.CONST.UNIT_STATE_MANA, nextVal)
        if pid ~= nil then
            syncHudState(pid, hero)
        end
    end)

    if pid ~= nil then
        syncHudState(pid, hero)
    end
    return true
end

------------------------------------------------------------------
-- D 龙裔真身切换
------------------------------------------------------------------
function DragonKnight.castD(caster)
    if not isDragonKnightUnit(caster) or not Bridge.Unit.isAlive(caster) or isGameEnded() then
        return false
    end
    local s = ensureSession(caster)
    if s.isDragon then
        return exitDragonForm(caster, "manual")
    end
    return enterDragonForm(caster)
end

------------------------------------------------------------------
-- Q1 人形态：断龙刺（单体点目标 + 破甲 + 停步 + 回蓝 10%）
------------------------------------------------------------------
function DragonKnight.castHumanQ(caster, tx, ty, targetUnit)
    if not isDragonKnightUnit(caster) or not Bridge.Unit.isAlive(caster) or isGameEnded() then
        return false
    end
    local owner = Bridge.Player.owner(caster)
    local hq = cfg().humanQ
    local target = targetUnit
    if target == nil or target == 0 or not Bridge.Unit.isAlive(target) or not Bridge.Unit.isEnemy(target, owner) then
        -- 兜底：从点选位置小半径检索最近敌方
        if tx ~= nil and ty ~= nil then
            local near = enumEnemiesSorted(owner, tx, ty, 180)
            target = near[1]
        end
    end
    if target == nil or target == 0 or not Bridge.Unit.isAlive(target) or Bridge.Unit.isStructure(target) then
        if type(Bridge.setAbilityCooldown) == "function" then
            pcall(Bridge.setAbilityCooldown, caster, Bridge.Util.s2id(HUMAN_SLOTS.q), 0)
        end
        return false
    end
    local hx, hy = Bridge.Unit.getXY(caster)
    local ux, uy = Bridge.Unit.getXY(target)
    local dx, dy = ux - hx, uy - hy
    local distSq = dx * dx + dy * dy
    if distSq > hq.maxRange * hq.maxRange then
        if type(Bridge.setAbilityCooldown) == "function" then
            pcall(Bridge.setAbilityCooldown, caster, Bridge.Util.s2id(HUMAN_SLOTS.q), 0)
        end
        if owner ~= nil and type(Bridge.Player.msg) == "function" then
            Bridge.Player.msg(owner, Bridge.Util.colorText("ff9933", "目标距离过远，断龙刺未命中（冷却已重置）。"), 3)
        end
        return false
    end

    local dist = math.sqrt(distSq)
    local deg = Bridge.Util.angleBetween(hx, hy, ux, uy)
    if type(Bridge.Unit.setFacing) == "function" then
        Bridge.Unit.setFacing(caster, deg)
    end
    local thrustScale = math.max(1.08, math.min(1.85, dist / 220))
    Bridge.Effect.timed(VFX.lanceThrust, hx, hy, 0.72, { scale = thrustScale, yawDeg = deg }, { core = true })
    Bridge.Effect.timed(VFX.fireExplode, ux, uy, 0.75, 0.88, { core = true })
    playSfxLayers({
        { path = SFX.lance,   volume = 106, pitch = 1.08, cd = 0.06 },
        { path = SFX.searHit, volume = 92,  pitch = 1.02, delay = 0.04, cd = 0.06 },
    }, ux, uy, 60)

    local lv, intVal, strVal = getHeroPower(caster)
    local dmg = hq.dmgBase + lv * hq.dmgPerLv + intVal * hq.dmgPerInt + strVal * hq.dmgPerStr
    local critMult = type(Damage.rollSpellCrit) == "function" and Damage.rollSpellCrit(caster, ux, uy) or 1
    Damage.fire {
        source = caster,
        target = target,
        amount = dmg,
        type = Damage.TYPE_MAGIC,
        element = "fire",
        spellCritMult = critMult,
    }

    if Bridge.Unit.isAlive(target) then
        BuffManager.apply(target, {
            key = KEY_SUNDER,
            duration = hq.sunderDur,
            data = { bonus = hq.sunderBonus },
        })
        applyStagger(target, hq.staggerDur)
    end

    local maxMana = math.max(1, Bridge.Unit.getState(caster, Bridge.CONST.UNIT_STATE_MAX_MANA) or 1)
    gainMana(caster, maxMana * hq.manaGainPct, true)
    local pid = heroPidOf(caster)
    if pid ~= nil then
        syncHudState(pid, caster)
    end
    return true
end

------------------------------------------------------------------
-- Q2 龙形态：炽焰吐息（远程方向宽走廊群体喷火 + 灼烧 + 引爆破甲）
------------------------------------------------------------------
function DragonKnight.castDragonQ(caster, tx, ty)
    if not isDragonKnightUnit(caster) or not Bridge.Unit.isAlive(caster) or isGameEnded() then
        return false
    end
    local dq = cfg().dragonQ
    local hx, hy = Bridge.Unit.getXY(caster)
    local dx, dy, deg = safeDirection(hx, hy, tx, ty)
    if type(Bridge.Unit.setFacing) == "function" then
        Bridge.Unit.setFacing(caster, deg)
    end

    playSfxLayers({
        { path = SFX.breath,     volume = 114, pitch = 0.96, cd = 0.08 },
        { path = SFX.fireLaunch, volume = 86,  pitch = 1.04, cd = 0.08 },
    }, hx, hy, 85)
    Bridge.Effect.timed(VFX.breathCone, hx, hy, 0.88, { scale = 1.34, yawDeg = deg }, { core = true })
    -- 沿吐息路径推进三段灼地爆炎，强化立体扫荡感
    local burstFracs = { 0.30, 0.58, 0.86 }
    for bi = 1, 3 do
        local distB = dq.length * burstFracs[bi]
        local bx, by = hx + dx * distB, hy + dy * distB
        Bridge.Timer.after(bi * 0.07, function()
            if not isGameEnded() then
                Bridge.Effect.timed(VFX.fireExplode, bx, by, 0.65, 0.78 + bi * 0.12, { core = true })
            end
        end)
    end

    local lv, intVal = getHeroPower(caster)
    local baseDmg = (dq.dmgBase + lv * dq.dmgPerLv + intVal * dq.dmgPerInt) * getSpellDamageAmp(caster)
    local critMult = type(Damage.rollSpellCrit) == "function" and Damage.rollSpellCrit(caster, hx, hy) or 1
    local owner = Bridge.Player.owner(caster)
    local enemies = enumCorridorEnemies(owner, hx, hy, dx, dy, dq.length, dq.halfWidth)

    for i = 1, #enemies do
        local u = enemies[i]
        local dmg = baseDmg
        local sunder = BuffManager.get(u, KEY_SUNDER)
        if sunder ~= nil then
            dmg = dmg * (1 + (sunder.data.bonus or dq.sunderBonus))
            BuffManager.remove(u, KEY_SUNDER)
        end
        Damage.fire {
            source = caster,
            target = u,
            amount = dmg,
            type = Damage.TYPE_MAGIC,
            element = "fire",
            spellCritMult = critMult,
        }
        if Bridge.Unit.isAlive(u) then
            applyBurn(caster, u, dq.burnDur, true)
        end
    end
    return true
end

------------------------------------------------------------------
-- W1 人形态：龙焰横扫（近身 300 码群体 + 减速 + 按命中回蓝）
------------------------------------------------------------------
function DragonKnight.castHumanW(caster)
    if not isDragonKnightUnit(caster) or not Bridge.Unit.isAlive(caster) or isGameEnded() then
        return false
    end
    local hw = cfg().humanW
    local hx, hy = Bridge.Unit.getXY(caster)
    local owner = Bridge.Player.owner(caster)
    playSfxLayers({
        { path = SFX.sweep,  volume = 104, pitch = 0.98, cd = 0.06 },
        { path = SFX.ignite, volume = 86,  pitch = 1.08, cd = 0.06 },
    }, hx, hy, 60)
    Bridge.Effect.timed(VFX.transformBurst, hx, hy, 0.72, hw.radius / 235, { core = true })
    Bridge.Effect.timed(VFX.flameRing, hx, hy, 0.68, 0.92, { core = true })

    local lv, intVal = getHeroPower(caster)
    local dmg = hw.dmgBase + lv * hw.dmgPerLv + intVal * hw.dmgPerInt
    local critMult = type(Damage.rollSpellCrit) == "function" and Damage.rollSpellCrit(caster, hx, hy) or 1
    local enemies = enumEnemiesSorted(owner, hx, hy, hw.radius)
    for i = 1, #enemies do
        local u = enemies[i]
        Damage.fire {
            source = caster,
            target = u,
            amount = dmg,
            type = Damage.TYPE_MAGIC,
            element = "fire",
            spellCritMult = critMult,
        }
        if Bridge.Unit.isAlive(u) then
            Skills.applySlow(u, hw.slowRatio, hw.slowDur)
        end
    end

    if #enemies > 0 then
        local maxMana = math.max(1, Bridge.Unit.getState(caster, Bridge.CONST.UNIT_STATE_MAX_MANA) or 1)
        local ratio = math.min(hw.manaMaxPct, #enemies * hw.manaPerHitPct)
        gainMana(caster, maxMana * ratio, true)
        local pid = heroPidOf(caster)
        if pid ~= nil then
            syncHudState(pid, caster)
        end
    end
    return true
end

------------------------------------------------------------------
-- W2 龙形态：陨星龙弹（远程锁地 380 码三波火雨轰炸）
------------------------------------------------------------------
function DragonKnight.castDragonW(caster, tx, ty)
    if not isDragonKnightUnit(caster) or not Bridge.Unit.isAlive(caster) or isGameEnded() then
        return false
    end
    local dw = cfg().dragonW
    local hx, hy = Bridge.Unit.getXY(caster)
    local lockX = tx or hx
    local lockY = ty or hy
    local s = ensureSession(caster)
    s.wSeq = (s.wSeq or 0) + 1
    local mySeq = s.wSeq
    local owner = Bridge.Player.owner(caster)

    local waveOffsets = {
        { { 0, 0 }, { 145, 78 }, { -135, -92 } },
        { { 0, 0 }, { -140, 88 }, { 130, -96 } },
        { { 0, 0 }, { 120, -110 }, { -125, 105 } },
    }
    local function strikeWave(wi)
        if isGameEnded() or not Bridge.Unit.isAlive(caster) or s.wSeq ~= mySeq then
            return
        end
        local pitchStep = (wi - 1) * 0.05
        playSfxLayers({
            { path = SFX.meteorFall,  volume = 94,  pitch = 0.96 + pitchStep, cd = 0.06 },
            { path = SFX.meteorHit,   volume = 108, pitch = 0.98 + pitchStep, delay = 0.16, cd = 0.06 },
            { path = SFX.flameImpact, volume = 90,  pitch = 1.00 + pitchStep, delay = 0.18, cd = 0.06 },
        }, lockX, lockY, 85)
        Bridge.Effect.timed(VFX.meteorStrike, lockX, lockY, 0.95, dw.radius / 245, { core = true })
        local offs = waveOffsets[((wi - 1) % #waveOffsets) + 1]
        for k = 2, #offs do
            local ox, oy = lockX + offs[k][1], lockY + offs[k][2]
            Bridge.Timer.after((k - 1) * 0.08, function()
                if not isGameEnded() and s.wSeq == mySeq then
                    Bridge.Effect.timed(VFX.meteorStrike, ox, oy, 0.82, dw.radius / 360)
                end
            end)
        end
        local lv, intVal = getHeroPower(caster)
        local dmg = (dw.dmgBase + lv * dw.dmgPerLv + intVal * dw.dmgPerInt) * getSpellDamageAmp(caster)
        local critMult = type(Damage.rollSpellCrit) == "function" and Damage.rollSpellCrit(caster, lockX, lockY) or 1
        local enemies = enumEnemiesSorted(owner, lockX, lockY, dw.radius)
        for i = 1, #enemies do
            local u = enemies[i]
            Damage.fire {
                source = caster,
                target = u,
                amount = dmg,
                type = Damage.TYPE_MAGIC,
                element = "fire",
                spellCritMult = critMult,
            }
            if Bridge.Unit.isAlive(u) then
                Skills.applySlow(u, dw.slowRatio, dw.slowDur)
                applyBurn(caster, u, dw.burnDur, true)
            end
        end
    end

    for wi = 1, #dw.waveDelays do
        local delay = dw.waveDelays[wi]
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
-- E1 人形态：龙鳞护佑（自身护盾 + 护甲/攻速/移速 + 每秒回蓝）
------------------------------------------------------------------
function DragonKnight.castHumanE(caster)
    if not isDragonKnightUnit(caster) or not Bridge.Unit.isAlive(caster) or isGameEnded() then
        return false
    end
    local he = cfg().humanE
    local pid = heroPidOf(caster)
    local lv, intVal = getHeroPower(caster)
    local shieldVal = math.floor(he.shieldBase + lv * he.shieldPerLv + intVal * he.shieldPerInt)
    local s = ensureSession(caster)

    local hx, hy = Bridge.Unit.getXY(caster)
    playSfxLayers({
        { path = SFX.shieldLock, volume = 102, pitch = 1.04, cd = 0.08 },
        { path = SFX.innerFire,  volume = 88,  pitch = 1.08, cd = 0.08 },
    }, hx, hy, 60)
    Bridge.Effect.timed(VFX.domainAura, hx, hy, 0.78, 0.85, { core = true })
    Bridge.Effect.floatText("龙鳞护佑 +" .. shieldVal, hx, hy, { r = 255, g = 215, b = 95, size = 0.024, z = 64 })

    if pid ~= nil then
        DragonKnight.getState(pid).shieldMax = shieldVal
    end
    BuffManager.apply(caster, {
        key = KEY_SCALE_SHIELD,
        duration = he.duration,
        data = { remain = shieldVal, max = shieldVal },
        onRefresh = function(h)
            h.data.remain = math.max(h.data.remain or 0, shieldVal)
            h.data.max = math.max(h.data.max or 0, shieldVal)
            if pid ~= nil then
                DragonKnight.getState(pid).shieldMax = h.data.max
            end
        end,
        onDetach = function()
            if pid ~= nil then
                syncHudState(pid, caster)
            end
        end,
    })

    BuffManager.apply(caster, {
        key = KEY_SCALE_BUFF,
        duration = he.duration,
        tickInterval = 1.0,
        onAttach = function(h)
            if s.scaleFx ~= nil then
                Bridge.Effect.destroy(s.scaleFx)
            end
            s.scaleFx = Bridge.Effect.attach(VFX.innerFire, h.target, "origin")
            if pid ~= nil then
                AttrManager.setSource(pid, ATTR_SCALE, {
                    armor = he.armor,
                    aspd = he.aspd,
                    spd = he.spd,
                })
                AttrManager.recalc(pid)
            end
        end,
        onTick = function(h)
            if isGameEnded() or not Bridge.Unit.isAlive(h.target) then
                return false
            end
            local maxMana = math.max(1, Bridge.Unit.getState(h.target, Bridge.CONST.UNIT_STATE_MAX_MANA) or 1)
            gainMana(h.target, maxMana * he.manaRegenPctPerSec, false)
            if pid ~= nil then
                syncHudState(pid, h.target)
            end
        end,
        onDetach = function()
            if s.scaleFx ~= nil then
                Bridge.Effect.destroy(s.scaleFx)
                s.scaleFx = nil
            end
            if pid ~= nil then
                AttrManager.removeSource(pid, ATTR_SCALE)
                AttrManager.recalc(pid)
                syncHudState(pid, caster)
            end
        end,
    })
    if pid ~= nil then
        syncHudState(pid, caster)
    end
    return true
end

------------------------------------------------------------------
-- E2 龙形态：龙威烈域（强化护盾 + 520 码友军增益光环 + 每秒灼烧敌人）
------------------------------------------------------------------
function DragonKnight.castDragonE(caster)
    if not isDragonKnightUnit(caster) or not Bridge.Unit.isAlive(caster) or isGameEnded() then
        return false
    end
    local de = cfg().dragonE
    local pid = heroPidOf(caster)
    local lv, intVal = getHeroPower(caster)
    local shieldVal = math.floor(de.shieldBase + lv * de.shieldPerLv + intVal * de.shieldPerInt)
    local s = ensureSession(caster)
    local owner = Bridge.Player.owner(caster)

    local hx, hy = Bridge.Unit.getXY(caster)
    playSfxLayers({
        { path = SFX.dragonRoar, volume = 106, pitch = 0.96, cd = 0.08 },
        { path = SFX.innerFire,  volume = 92,  pitch = 0.94, cd = 0.08 },
    }, hx, hy, 85)
    Bridge.Effect.timed(VFX.transformBurst, hx, hy, 0.82, 1.05, { core = true })
    Bridge.Effect.floatText("龙威烈域!", hx, hy, { r = 255, g = 180, b = 60, size = 0.025, z = 68 })

    if pid ~= nil then
        DragonKnight.getState(pid).shieldMax = shieldVal
    end
    BuffManager.apply(caster, {
        key = KEY_SCALE_SHIELD,
        duration = de.duration,
        data = { remain = shieldVal, max = shieldVal },
        onRefresh = function(h)
            h.data.remain = math.max(h.data.remain or 0, shieldVal)
            h.data.max = math.max(h.data.max or 0, shieldVal)
            if pid ~= nil then
                DragonKnight.getState(pid).shieldMax = h.data.max
            end
        end,
    })

    local function pulseDomain()
        if isGameEnded() or not Bridge.Unit.isAlive(caster) or not s.isDragon then
            return false
        end
        local cx, cy = Bridge.Unit.getXY(caster)
        local allies = sortUnitsByHandleId(Bridge.Unit.enumInRange(cx, cy, de.radius, function(u)
            return Bridge.Unit.isAlive(u) and not Bridge.Unit.isStructure(u) and not Bridge.Unit.isEnemy(u, owner)
        end))
        for i = 1, #allies do
            local ally = allies[i]
            local allyPid = heroPidOf(ally)
            local attrKey = ATTR_DOMAIN_PREFIX .. tostring(Bridge.Unit.handleId(ally))
            _allyAuraHandles[ally] = { dkHero = caster, attrKey = attrKey }
            BuffManager.apply(ally, {
                key = KEY_DOMAIN_ALLY,
                duration = de.tickInterval + 0.35,
                data = { dmgAmp = de.allyDmgAmp },
                onAttach = function()
                    if allyPid ~= nil then
                        AttrManager.setSource(allyPid, attrKey, {
                            aspd = de.allyAspd,
                            armor = de.allyArmor,
                        })
                        AttrManager.recalc(allyPid)
                    end
                end,
                onDetach = function()
                    _allyAuraHandles[ally] = nil
                    if allyPid ~= nil then
                        AttrManager.removeSource(allyPid, attrKey)
                        AttrManager.recalc(allyPid)
                    end
                end,
            })
        end

        local enemies = enumEnemiesSorted(owner, cx, cy, de.radius)
        local cLv, cInt = getHeroPower(caster)
        local burnDmg = (de.burnBase + cLv * de.burnPerLv + cInt * de.burnPerInt) * getSpellDamageAmp(caster)
        for i = 1, #enemies do
            Damage.fire {
                source = caster,
                target = enemies[i],
                amount = burnDmg,
                type = Damage.TYPE_MAGIC,
                element = "fire",
                isSecondary = true,
                isSkill = true,
            }
        end
    end

    BuffManager.apply(caster, {
        key = KEY_DOMAIN_SELF,
        duration = de.duration,
        tickInterval = de.tickInterval,
        onAttach = function(h)
            if s.domainFx ~= nil then
                Bridge.Effect.destroy(s.domainFx)
            end
            s.domainFx = Bridge.Effect.attach(VFX.domainAura, h.target, "origin")
            pulseDomain()
        end,
        onTick = function()
            return pulseDomain()
        end,
        onDetach = function()
            if s.domainFx ~= nil then
                Bridge.Effect.destroy(s.domainFx)
                s.domainFx = nil
            end
            clearAllyAuraBuffsForHero(caster)
            if pid ~= nil then
                syncHudState(pid, caster)
            end
        end,
    })

    if pid ~= nil then
        syncHudState(pid, caster)
    end
    return true
end

------------------------------------------------------------------
-- R1 人形态：斩龙断空（0.22s 蓄势后直线 650 码龙魂裂波 + 0.8s 停步 + 回 25% 蓝）
------------------------------------------------------------------
function DragonKnight.castHumanR(caster, tx, ty)
    if not isDragonKnightUnit(caster) or not Bridge.Unit.isAlive(caster) or isGameEnded() then
        return false
    end
    local hr = cfg().humanR
    local hx, hy = Bridge.Unit.getXY(caster)
    local dx, dy, deg = safeDirection(hx, hy, tx, ty)
    if type(Bridge.Unit.setFacing) == "function" then
        Bridge.Unit.setFacing(caster, deg)
    end
    local s = ensureSession(caster)
    s.rSeq = (s.rSeq or 0) + 1
    local mySeq = s.rSeq
    local owner = Bridge.Player.owner(caster)

    Bridge.Effect.timed(VFX.lanceThrust, hx, hy, hr.windup + 0.35, { scale = 1.15, yawDeg = deg }, { core = true })
    playSfxLayers({
        { path = SFX.searLaunch, volume = 92, pitch = 0.96, cd = 0.08 },
        { path = SFX.lance,      volume = 84, pitch = 0.92, cd = 0.08 },
    }, hx, hy, 75)

    local function unleash()
        if isGameEnded() or not Bridge.Unit.isAlive(caster) or s.rSeq ~= mySeq then
            return
        end
        local sx, sy = Bridge.Unit.getXY(caster)
        playSfxLayers({
            { path = SFX.shockwave, volume = 110, pitch = 0.94, cd = 0.06 },
            { path = SFX.breath,    volume = 98,  pitch = 1.02, cd = 0.06 },
        }, sx, sy, 85)
        Bridge.Effect.timed(VFX.breathCone, sx, sy, 0.88, { scale = 1.34, yawDeg = deg }, { core = true })
        Bridge.Effect.timed(VFX.fireExplode, sx + dx * (hr.length * 0.45), sy + dy * (hr.length * 0.45), 0.72, 0.92, { core = true })
        Bridge.Timer.after(0.08, function()
            if not isGameEnded() and s.rSeq == mySeq then
                Bridge.Effect.timed(VFX.fireExplode, sx + dx * (hr.length * 0.82), sy + dy * (hr.length * 0.82), 0.78, 1.05, { core = true })
            end
        end)

        local lv, intVal = getHeroPower(caster)
        local dmg = hr.dmgBase + lv * hr.dmgPerLv + intVal * hr.dmgPerInt
        local critMult = type(Damage.rollSpellCrit) == "function" and Damage.rollSpellCrit(caster, sx, sy) or 1
        local enemies = enumCorridorEnemies(owner, sx, sy, dx, dy, hr.length, hr.halfWidth)
        for i = 1, #enemies do
            local u = enemies[i]
            Damage.fire {
                source = caster,
                target = u,
                amount = dmg,
                type = Damage.TYPE_MAGIC,
                element = "fire",
                spellCritMult = critMult,
            }
            if Bridge.Unit.isAlive(u) then
                applyStagger(u, hr.staggerDur)
            end
        end

        local maxMana = math.max(1, Bridge.Unit.getState(caster, Bridge.CONST.UNIT_STATE_MAX_MANA) or 1)
        gainMana(caster, maxMana * hr.manaGainPct, true)
        local pid = heroPidOf(caster)
        if pid ~= nil then
            syncHudState(pid, caster)
        end
    end

    if hr.windup <= 0 then
        unleash()
    else
        Bridge.Timer.after(hr.windup, unleash)
    end
    return true
end

------------------------------------------------------------------
-- R2 龙形态：烬世龙灾（锁地 460 码预警后三连炎柱爆裂）
------------------------------------------------------------------
function DragonKnight.castDragonR(caster, tx, ty)
    if not isDragonKnightUnit(caster) or not Bridge.Unit.isAlive(caster) or isGameEnded() then
        return false
    end
    local dr = cfg().dragonR
    local hx, hy = Bridge.Unit.getXY(caster)
    local lockX = tx or hx
    local lockY = ty or hy
    local s = ensureSession(caster)
    s.rSeq = (s.rSeq or 0) + 1
    local mySeq = s.rSeq
    local owner = Bridge.Player.owner(caster)

    local warnFx = Bridge.Effect.timed(VFX.domainAura, lockX, lockY, dr.warnDelay + 0.15, dr.radius / 220, { core = true })
    Bridge.Effect.timed(VFX.flameRing, lockX, lockY, dr.warnDelay + 0.10, dr.radius / 270, { core = true })
    playSfxLayers({
        { path = SFX.dragonRoar, volume = 108, pitch = 0.88, cd = 0.08 },
        { path = SFX.ignite,     volume = 86,  pitch = 0.92, cd = 0.08 },
    }, lockX, lockY, 85)

    local pillarAngles = { 0, 2.094, 4.188 }
    local function strikePillar(idx)
        if idx == 1 and warnFx ~= nil then
            Bridge.Effect.destroy(warnFx)
            warnFx = nil
        end
        if isGameEnded() or not Bridge.Unit.isAlive(caster) or s.rSeq ~= mySeq then
            if warnFx ~= nil then
                Bridge.Effect.destroy(warnFx)
                warnFx = nil
            end
            return
        end
        local pPitch = 0.92 + (idx - 1) * 0.07
        local layers = {
            { path = SFX.cataclysm, volume = 110, pitch = pPitch, cd = 0.05 },
            { path = SFX.fireHit,   volume = 94,  pitch = pPitch + 0.04, cd = 0.05 },
        }
        if idx == #dr.pillarDelays then
            layers[#layers + 1] = { path = SFX.incinerate, volume = 102, pitch = 0.94, delay = 0.04, cd = 0.05 }
            layers[#layers + 1] = { path = SFX.quake,      volume = 92,  pitch = 0.92, delay = 0.06, cd = 0.06 }
        end
        playSfxLayers(layers, lockX, lockY, 90)
        Bridge.Effect.timed(VFX.cataclysm, lockX, lockY, 1.15, (dr.radius / 285) * (0.94 + idx * 0.07), { core = true })
        -- 侧翼双炎柱/爆焰点缀，呈现焚天连爆层次
        if idx >= 2 then
            local ang = pillarAngles[((idx - 1) % #pillarAngles) + 1]
            local fxR = dr.radius * 0.42
            Bridge.Effect.timed(VFX.fireExplode, lockX + math.cos(ang) * fxR, lockY + math.sin(ang) * fxR, 0.78, 0.95)
            Bridge.Effect.timed(VFX.fireExplode, lockX - math.cos(ang) * fxR, lockY - math.sin(ang) * fxR, 0.78, 0.95)
        end

        local lv, intVal = getHeroPower(caster)
        local dmg = (dr.dmgBase + lv * dr.dmgPerLv + intVal * dr.dmgPerInt) * getSpellDamageAmp(caster)
        local critMult = type(Damage.rollSpellCrit) == "function" and Damage.rollSpellCrit(caster, lockX, lockY) or 1
        local enemies = enumEnemiesSorted(owner, lockX, lockY, dr.radius)
        for i = 1, #enemies do
            local u = enemies[i]
            Damage.fire {
                source = caster,
                target = u,
                amount = dmg,
                type = Damage.TYPE_MAGIC,
                element = "fire",
                spellCritMult = critMult,
            }
            if Bridge.Unit.isAlive(u) then
                if idx == 1 or idx == #dr.pillarDelays then
                    applyStagger(u, dr.staggerDur)
                end
                applyBurn(caster, u, dr.burnDur, true)
            end
        end
    end

    for pi = 1, #dr.pillarDelays do
        local delay = dr.pillarDelays[pi]
        Bridge.Timer.after(delay, function()
            strikePillar(pi)
        end)
    end
    return true
end

------------------------------------------------------------------
-- 被动 DK2 龙血熔炉 + 龙鳞护盾与龙威友军增伤拦截
------------------------------------------------------------------
local function stackFurnace(hero, pid)
    local p = cfg().passive
    local cur = BuffManager.get(hero, KEY_FURNACE)
    local nextStacks = math.min(p.furnaceMaxStacks, (cur ~= nil and (cur.data.stacks or 0) or 0) + 1)
    BuffManager.apply(hero, {
        key = KEY_FURNACE,
        duration = p.furnaceDur,
        data = { stacks = nextStacks },
        onAttach = function()
            if pid ~= nil then
                AttrManager.setSource(pid, ATTR_FURNACE, {
                    aspd = nextStacks * p.furnaceAspdPerStack,
                    int = nextStacks * p.furnaceIntPerStack,
                })
                AttrManager.recalc(pid)
            end
        end,
        onRefresh = function(h)
            h.data.stacks = nextStacks
            if pid ~= nil then
                AttrManager.setSource(pid, ATTR_FURNACE, {
                    aspd = nextStacks * p.furnaceAspdPerStack,
                    int = nextStacks * p.furnaceIntPerStack,
                })
                AttrManager.recalc(pid)
            end
        end,
        onDetach = function()
            if pid ~= nil then
                AttrManager.removeSource(pid, ATTR_FURNACE)
                AttrManager.recalc(pid)
                syncHudState(pid, hero)
            end
        end,
    })
end

function DragonKnight.setupForPlayer(pid, hero)
    if pid == nil then
        return
    end
    DragonKnight.getState(pid)
    if hero ~= nil and hero ~= 0 then
        local s = ensureSession(hero)
        destroySessionVisuals(hero, s)
        stopDrainTimer(s)
        s.slotCd = {}
        s.rSeq = (s.rSeq or 0) + 1
        s.wSeq = (s.wSeq or 0) + 1
        if Bridge.Unit.typeId(hero) == DRAGON_TYPE then
            exitDragonForm(hero, "silent")
        else
            s.isDragon = false
            syncFormAbilities(hero, false)
        end
        syncHudState(pid, hero)
    end
end

function DragonKnight.init()
    if _inited then
        return
    end
    _inited = true
    preloadDragonSounds()

    Bridge.Event.onSpellEffect(ABIL_D_STR, function(caster)
        DragonKnight.castD(caster)
    end)

    Bridge.Event.onSpellEffect(HUMAN_SLOTS.q, function(caster, _, tx, ty, targetUnit)
        recordSlotCooldown(caster, "q", HUMAN_SLOTS.q)
        DragonKnight.castHumanQ(caster, tx, ty, targetUnit)
    end)
    Bridge.Event.onSpellEffect(HUMAN_SLOTS.w, function(caster)
        recordSlotCooldown(caster, "w", HUMAN_SLOTS.w)
        DragonKnight.castHumanW(caster)
    end)
    Bridge.Event.onSpellEffect(HUMAN_SLOTS.e, function(caster)
        recordSlotCooldown(caster, "e", HUMAN_SLOTS.e)
        DragonKnight.castHumanE(caster)
    end)
    Bridge.Event.onSpellEffect(HUMAN_SLOTS.r, function(caster, _, tx, ty)
        recordSlotCooldown(caster, "r", HUMAN_SLOTS.r)
        DragonKnight.castHumanR(caster, tx, ty)
    end)

    Bridge.Event.onSpellEffect(DRAGON_SLOTS.q, function(caster, _, tx, ty)
        recordSlotCooldown(caster, "q", DRAGON_SLOTS.q)
        DragonKnight.castDragonQ(caster, tx, ty)
    end)
    Bridge.Event.onSpellEffect(DRAGON_SLOTS.w, function(caster, _, tx, ty)
        recordSlotCooldown(caster, "w", DRAGON_SLOTS.w)
        DragonKnight.castDragonW(caster, tx, ty)
    end)
    Bridge.Event.onSpellEffect(DRAGON_SLOTS.e, function(caster)
        recordSlotCooldown(caster, "e", DRAGON_SLOTS.e)
        DragonKnight.castDragonE(caster)
    end)
    Bridge.Event.onSpellEffect(DRAGON_SLOTS.r, function(caster, _, tx, ty)
        recordSlotCooldown(caster, "r", DRAGON_SLOTS.r)
        DragonKnight.castDragonR(caster, tx, ty)
    end)

    -- DK2: 普攻命中（人形态回蓝叠层 / 龙形态远程溅射且绝不回蓝）
    EventBus.on("ON_HERO_ATTACK_HIT", function(ctx)
        if ctx == nil or not isDragonKnightUnit(ctx.source) or not Bridge.Unit.isAlive(ctx.source) then
            return
        end
        local hero = ctx.source
        local pid = heroPidOf(hero)
        if pid == nil or not isDragonKnightActiveForPid(pid) then
            return
        end
        local s = ensureSession(hero)
        local p = cfg().passive

        if not s.isDragon then
            local maxMana = math.max(1, Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MAX_MANA) or 1)
            gainMana(hero, maxMana * p.attackManaPct + p.attackManaFlat, false)
            stackFurnace(hero, pid)
            syncHudState(pid, hero)
            return
        end

        -- 龙形态：远程普攻附带 180 码 isSecondary 龙炎溅射 + 3s 灼烧，绝不回蓝
        local target = ctx.target
        if target ~= nil and target ~= 0 and Bridge.Unit.isAlive(target) then
            local tx, ty = Bridge.Unit.getXY(target)
            local owner = Bridge.Player.owner(hero)
            local lv, intVal = getHeroPower(hero)
            local splashDmg = p.dragonSplashBase + lv * p.dragonSplashPerLv + intVal * p.dragonSplashPerInt
            Bridge.Effect.timed(VFX.fireExplode, tx, ty, 0.55, 0.72)
            local near = enumEnemiesSorted(owner, tx, ty, p.dragonSplashRadius)
            for i = 1, #near do
                local u = near[i]
                Damage.fire {
                    source = hero,
                    target = u,
                    amount = splashDmg,
                    type = Damage.TYPE_MAGIC,
                    element = "fire",
                    isSecondary = true,
                    isSkill = true,
                    fromNativeAttack = true,
                }
                if Bridge.Unit.isAlive(u) then
                    applyBurn(hero, u, p.dragonBurnDur, true)
                end
            end
        end
        syncHudState(pid, hero)
    end)

    -- DK2: 人形态击杀回复 6% 最大法力
    EventBus.on("ON_UNIT_KILL", function(ctx)
        local killer = ctx ~= nil and ctx.killer or nil
        if killer == nil or not isDragonKnightUnit(killer) or not Bridge.Unit.isAlive(killer) then
            return
        end
        local pid = heroPidOf(killer)
        if pid == nil or not isDragonKnightActiveForPid(pid) then
            return
        end
        local s = ensureSession(killer)
        if not s.isDragon then
            local maxMana = math.max(1, Bridge.Unit.getState(killer, Bridge.CONST.UNIT_STATE_MAX_MANA) or 1)
            gainMana(killer, maxMana * cfg().passive.killManaPct, true)
            stackFurnace(killer, pid)
        else
            local exFlags = Entity.ensureHeroSpec(pid, "exclusive_flags", {})
            if exFlags.dk_dragon_sustain == true then
                local maxMana = math.max(1, Bridge.Unit.getState(killer, Bridge.CONST.UNIT_STATE_MAX_MANA) or 1)
                gainMana(killer, maxMana * 0.08, true)
            end
        end
        syncHudState(pid, killer)
    end)

    -- 伤害前拦截：龙炎破甲 +25% 易伤、龙威烈域友军 +15% 增伤、龙鳞护盾吸收
    EventBus.on("ON_DAMAGE_PRE", function(ctx)
        if ctx == nil or ctx.cancel or ctx.isSecondary then
            return
        end
        if ctx.source ~= nil and ctx.source ~= 0 then
            local allyBuff = BuffManager.get(ctx.source, KEY_DOMAIN_ALLY)
            if allyBuff ~= nil and (ctx.amount or 0) > 0 then
                ctx.amount = ctx.amount * (1 + (allyBuff.data.dmgAmp or cfg().dragonE.allyDmgAmp))
            end
        end
        if ctx.target ~= nil and ctx.target ~= 0 and isDragonKnightUnit(ctx.source) then
            local sunder = BuffManager.get(ctx.target, KEY_SUNDER)
            if sunder ~= nil and (ctx.amount or 0) > 0 then
                ctx.amount = ctx.amount * (1 + (sunder.data.bonus or cfg().humanQ.sunderBonus))
            end
        end
        if isDragonKnightUnit(ctx.target) and (ctx.amount or 0) > 0 then
            local shield = BuffManager.get(ctx.target, KEY_SCALE_SHIELD)
            if shield ~= nil then
                local remain = (shield.data.remain or 0) - ctx.amount
                if remain >= 0 then
                    shield.data.remain = remain
                    ctx.cancel = true
                    ctx.amount = 0
                else
                    ctx.amount = -remain
                    shield.data.remain = 0
                    BuffManager.remove(ctx.target, KEY_SCALE_SHIELD)
                end
                local tgtPid = heroPidOf(ctx.target)
                if tgtPid ~= nil then
                    syncHudState(tgtPid, ctx.target)
                end
            end
        end
    end)

    -- 敌方原生普攻受击吸收护盾
    EventBus.on("ON_HERO_ATTACK_DAMAGED", function(ctx)
        local hero = ctx ~= nil and ctx.target or nil
        if hero == nil or not isDragonKnightUnit(hero) then
            return
        end
        local raw = ctx.amount or 0
        if raw <= 0 then
            return
        end
        local shield = BuffManager.get(hero, KEY_SCALE_SHIELD)
        if shield ~= nil then
            local absorb = math.min(shield.data.remain or 0, raw)
            shield.data.remain = (shield.data.remain or 0) - absorb
            ctx.absorbed = (ctx.absorbed or 0) + absorb
            if shield.data.remain <= 0 then
                BuffManager.remove(hero, KEY_SCALE_SHIELD)
            end
            local pid = heroPidOf(hero)
            if pid ~= nil then
                syncHudState(pid, hero)
            end
        end
    end)

    Bridge.Event.onUnitDeath(function(dyingUnit)
        if not isDragonKnightUnit(dyingUnit) then
            return
        end
        local s = ensureSession(dyingUnit)
        s.rSeq = (s.rSeq or 0) + 1
        s.wSeq = (s.wSeq or 0) + 1
        exitDragonForm(dyingUnit, "death")
    end)

    Bridge.Timer.every(0.5, function()
        if isGameEnded() then
            for hero, s in Bridge.Util.safePairs(_sessions) do
                stopDrainTimer(s)
                destroySessionVisuals(hero, s)
            end
            return false
        end
        local function tickPid(pid)
            if isDragonKnightActiveForPid(pid) then
                local hero = Entity.getHero(pid)
                if hero ~= nil and hero ~= 0 then
                    local hs = _sessions[hero]
                    if hs ~= nil and Bridge.Unit.isAlive(hero) then
                        local oldSet = hs.isDragon and HUMAN_SLOTS or DRAGON_SLOTS
                        local targetSet = hs.isDragon and DRAGON_SLOTS or HUMAN_SLOTS
                        for i = 1, #SLOT_ORDER do
                            local slot = SLOT_ORDER[i]
                            if Bridge.Unit.getAbilityLevel(hero, oldSet[slot]) > 0 then
                                Bridge.Unit.removeAbility(hero, oldSet[slot])
                            end
                            if Bridge.Unit.getAbilityLevel(hero, targetSet[slot]) <= 0 then
                                Bridge.Unit.addAbility(hero, targetSet[slot], 1)
                            end
                        end
                    end
                    syncHudState(pid, hero)
                end
            end
        end
        if type(Bridge.Player.activeUsers) == "function" then
            local users = Bridge.Player.activeUsers()
            for i = 1, #users do
                tickPid(Bridge.Player.idOf(users[i]))
            end
        elseif type(Bridge.Player.forEachUser) == "function" then
            Bridge.Player.forEachUser(function(_, pid)
                tickPid(pid)
            end)
        end
    end)

    Bridge.Log.info("[HeroDragonKnight] 炽焰龙裔·赤龙骑士（H005/H006）技能组 A029~A040 注册完成")
end

return DragonKnight
