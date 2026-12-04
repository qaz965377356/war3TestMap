---[L3] 元素织咒师·维拉（智力系 · 高频元素反应 · 聚怪阵地）
---白板通魔 + Lua 蓝图技能（A013~A016）+ 可见被动（A027 元素共鸣）。
---核心机制：头顶常驻当前元素法球；W 切换当前元素（火→冰→雷），反应触发共鸣叠层（每层 +1.2%CDR +1.8%法爆，
---上限 10 层，经源追踪属性池挂载），共鸣达 5/10 层充能棱镜（R 消耗 2 棱镜升级三元素连射天象）。
---专属微件数据：Entity.ensureHeroSpec(pid, "vela", ...) = { element, resonance, prism }

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local Match = require "core.match_state"
local Entity = require "core.entity"
local Damage = require "core.damage_pipeline"
local AttrManager = require "core.attr_manager"

---@class HeroVela
local Vela = {}

local ABIL = { q = "A013", w = "A014", e = "A015", r = "A016" }

local ELEMENT_CYCLE = { "fire", "frost", "thunder" }
local ELEMENT_LABELS = { fire = "烈焰", frost = "寒冰", thunder = "雷霆" }
local ELEMENT_COLORS = {
    fire = { 255, 110, 60 },
    frost = { 100, 220, 255 },
    thunder = { 210, 140, 255 },
}
local ELEMENT_FX = {
    fire = [[Abilities\Spells\Other\Incinerate\FireLordDeathExplode.mdx]],
    frost = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget.mdx]],
    thunder = [[Abilities\Spells\Other\Monsoon\MonsoonBoltTarget.mdx]],
}
local ELEMENT_PILLAR_FX = {
    fire = [[Units\Demon\Infernal\InfernalBirth.mdx]],
    frost = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget.mdx]],
    thunder = [[Abilities\Spells\Human\Thunderclap\ThunderClapCaster.mdx]],
}
local ELEMENT_ORB_FX = {
    fire = [[vela\models\VelaOrbFire.mdx]],
    frost = [[vela\models\VelaOrbFrost.mdx]],
    thunder = [[vela\models\VelaOrbThunder.mdx]],
}
local ELEMENT_BLOOM_FX = {
    fire = [[vela\models\VelaBloomFire.mdx]],
    frost = [[vela\models\VelaBloomFrost.mdx]],
    thunder = [[vela\models\VelaBloomThunder.mdx]],
}
local ELEMENT_ICONS = {
    fire = {
        q = [[vela\icons\BTNVelaBurstFire.blp]],
        e = [[vela\icons\BTNVelaNovaFire.blp]],
    },
    frost = {
        q = [[vela\icons\BTNVelaBurstFrost.blp]],
        e = [[vela\icons\BTNVelaNovaFrost.blp]],
    },
    thunder = {
        q = [[vela\icons\BTNVelaBurstThunder.blp]],
        e = [[vela\icons\BTNVelaNovaThunder.blp]],
    },
}
local VFX_RUNE_RING = [[vela\models\VelaRuneRing.mdx]]
local VFX_NOVA_RING = [[vela\models\VelaNovaRing.mdx]]
local VFX_PRISM_ARRAY = [[vela\models\VelaPrismArray.mdx]]
local VFX_ARCANE_CAST = [[Abilities\Spells\NightElf\Starfall\StarfallCaster.mdx]]
local VFX_BRILLIANCE  = [[Abilities\Spells\Human\Brilliance\Brilliance.mdl]]
local VFX_DOOM        = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]]
local ELEMENT_SOUNDS = {
    fire = [[Abilities\Spells\Human\FlameStrike\FlameStrikeBirth1.wav]],
    frost = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget1.wav]],
    thunder = [[Abilities\Spells\Orc\ChainLightning\ChainLightning1.wav]],
}
local SOUND_PRISM = [[Abilities\Spells\NightElf\Starfall\StarfallCaster1.wav]]
local ENABLE_DYNAMIC_ICONS = true
local MAX_HIT_FX = 6
local AREA_Q = 260
local AREA_E = 380
local AREA_R = 420
local RUNE_RING_RADIUS = 140
local NOVA_RING_RADIUS = 180
local PRISM_ARRAY_RADIUS = 190
local BLOOM_RADIUS = { fire = 110, frost = 115.5, thunder = 126 }

local function bloomAreaScale(element, area)
    return area / (BLOOM_RADIUS[element] or BLOOM_RADIUS.fire)
end

local function playElementSound(element, x, y)
    Bridge.PlaySoundAt(ELEMENT_SOUNDS[element] or ELEMENT_SOUNDS.fire, x, y, 60, 0.12)
end

local MAX_RESONANCE = 10
local RESONANCE_CDR_PER = 1.2
local RESONANCE_SPELLCRIT_PER = 1.8

local _orbByHero = {} -- unit -> effect handle

---销毁旧头顶元素法球
local function clearVelaOrb(hero)
    local fx = hero ~= nil and _orbByHero[hero] or nil
    if fx ~= nil then
        Bridge.Effect.destroy(fx)
        _orbByHero[hero] = nil
    end
end

local function syncElementIcons(hero, element)
    if not ENABLE_DYNAMIC_ICONS or hero == nil or hero == 0 then
        return
    end
    local icons = ELEMENT_ICONS[element] or ELEMENT_ICONS.fire
    Bridge.setAbilityArt(hero, Bridge.Util.s2id(ABIL.q), icons.q)
    Bridge.setAbilityArt(hero, Bridge.Util.s2id(ABIL.e), icons.e)
end

local function resolveHeroPid(hero)
    if hero == nil or hero == 0 then
        return nil
    end
    local pid = Entity.getHeroPid(hero)
    if pid ~= nil then
        return pid
    end
    local owner = Bridge.Player.owner(hero)
    return owner ~= nil and Bridge.Player.idOf(owner) or nil
end

---同步挂载当前元素法球到维拉头顶/武器
---@param hero unit|nil
---@param element string|nil
function Vela.syncOrb(hero, element)
    if hero == nil or hero == 0 or not Bridge.Unit.isAlive(hero) then
        clearVelaOrb(hero)
        return
    end
    clearVelaOrb(hero)
    local pid = resolveHeroPid(hero)
    local el = element or (pid ~= nil and Vela.getState(pid).element) or "fire"
    syncElementIcons(hero, el)
    local model = ELEMENT_ORB_FX[el] or ELEMENT_ORB_FX.fire
    _orbByHero[hero] = Bridge.Effect.attach(model, hero, "overhead")
end

---读取玩家维拉状态（微件数据层）
---@param pid integer
---@return table
function Vela.getState(pid)
    return Entity.ensureHeroSpec(pid, "vela", { element = ELEMENT_CYCLE[1], resonance = 0, prism = 0 })
end

---把共鸣层数写入源追踪属性池
local function applyResonanceAttrs(pid, resonance)
    AttrManager.setSource(pid, "vela_resonance", {
        cdr = math.floor(resonance * RESONANCE_CDR_PER * 10) / 10,
        spellCrit = math.floor(resonance * RESONANCE_SPELLCRIT_PER * 10) / 10,
    })
    AttrManager.recalc(pid)
end

---维拉被动：元素反应共鸣（全场反应均计数，限维拉在场）
local function onElementReact(ctx)
    local _ = ctx
    local function handlePid(pid)
        if Entity.getHeroSpecWidget(pid) == "vela" then
            local h = Entity.getHero(pid)
            if h ~= nil and Bridge.Unit.isAlive(h) then
                local st = Vela.getState(pid)
                if st.resonance < MAX_RESONANCE then
                    st.resonance = st.resonance + 1
                    if st.resonance == 5 or st.resonance == MAX_RESONANCE then
                        st.prism = math.min(2, st.prism + 1)
                    end
                    applyResonanceAttrs(pid, st.resonance)
                    local hx, hy = Bridge.Unit.getXY(h)
                    Bridge.Effect.onUnit(VFX_BRILLIANCE, h, "origin", 0.9)
                    Bridge.Effect.floatText("共鸣 " .. st.resonance .. "/" .. MAX_RESONANCE, hx, hy,
                        { r = 184, g = 107, b = 255, size = 0.021, z = 62 })
                end
                local exFlags = Entity.ensureHeroSpec(pid, "exclusive_flags", {})
                if exFlags.vela_prism_amp == true and type(ctx) == "table" and ctx.source == h
                    and not ctx.isSecondary and ctx.target ~= nil and Bridge.Unit.isAlive(ctx.target) then
                    Damage.fire {
                        source = h,
                        target = ctx.target,
                        amount = math.max(1, (ctx.amount or 80) * 0.35),
                        type = Damage.TYPE_MAGIC,
                        isSecondary = true,
                        silent = true,
                    }
                end
            end
        end
    end
    if type(Bridge.Player.activeUsers) == "function" then
        local users = Bridge.Player.activeUsers()
        for i = 1, #users do
            handlePid(Bridge.Player.idOf(users[i]))
        end
    elseif type(Bridge.Player.forEachUser) == "function" then
        Bridge.Player.forEachUser(function(_, pid)
            handlePid(pid)
        end)
    end
end

local function playHitEffect(element, targets, attachPoint)
    for i = 1, math.min(#targets, MAX_HIT_FX) do
        Bridge.Effect.onUnit(ELEMENT_FX[element] or ELEMENT_FX.fire, targets[i], attachPoint or "chest", 0.7)
    end
end

---Q：元素裂弹（六符文环 + 元素绽放 + 原版中心爆裂 + 限量命中火花）
local function castElementBurst(caster, tx, ty)
    local owner = Bridge.Player.owner(caster)
    local pid = resolveHeroPid(caster)
    local st = pid ~= nil and Vela.getState(pid) or nil
    local element = st ~= nil and st.element or "fire"
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local intVal = math.max(0, Bridge.Hero.getInt(caster, true) or 0)
    local critMult = Damage.rollSpellCrit(caster, tx, ty)
    local dmg = 135 + lv * 24 + intVal * 2.6

    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Effect.timed(VFX_RUNE_RING, tx, ty, 0.9, { scale = AREA_Q / RUNE_RING_RADIUS }, { core = true })
    Bridge.Effect.timed(ELEMENT_BLOOM_FX[element] or ELEMENT_BLOOM_FX.fire, tx, ty, 1.1, { scale = bloomAreaScale(element, AREA_Q) }, { core = true })
    Bridge.Effect.timed(ELEMENT_FX[element] or ELEMENT_FX.fire, tx, ty, 1.0, 1.55, { core = true })
    playElementSound(element, tx, ty)

    local targets = Bridge.Unit.enumInRange(tx, ty, AREA_Q, function(u)
        return Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isStructure(u)
            and Bridge.Unit.isEnemy(u, owner)
    end)
    playHitEffect(element, targets, "chest")
    for i = 1, #targets do
        Damage.fire {
            source = caster, target = targets[i],
            amount = dmg, type = Damage.TYPE_MAGIC,
            element = element, spellCritMult = critMult,
        }
    end
    local col = ELEMENT_COLORS[element] or ELEMENT_COLORS.fire
    Bridge.Effect.floatText("元素裂弹 · " .. (ELEMENT_LABELS[element] or element) .. "!", tx, ty,
        { r = col[1], g = col[2], b = col[3], size = 0.025, z = 60 })
end

---W：灵枢切换（火 → 冰 → 雷循环 + 符文环 + 小型元素绽放 + 同步图标与法球）
local function castElementShift(caster)
    local pid = resolveHeroPid(caster)
    if pid == nil then
        return
    end
    local st = Vela.getState(pid)
    local nextIdx = 1
    for i = 1, #ELEMENT_CYCLE do
        if ELEMENT_CYCLE[i] == st.element then
            nextIdx = (i % #ELEMENT_CYCLE) + 1
            break
        end
    end
    st.element = ELEMENT_CYCLE[nextIdx]
    Vela.syncOrb(caster, st.element)

    pcall(Bridge.Unit.setAnimation, caster, "spell")
    local hx, hy = Bridge.Unit.getXY(caster)
    Bridge.Effect.timed(VFX_RUNE_RING, hx, hy, 0.65, { scale = 0.55 }, { core = true })
    Bridge.Effect.timed(ELEMENT_BLOOM_FX[st.element] or ELEMENT_BLOOM_FX.fire, hx, hy, 0.55, { scale = 0.45 }, { core = true })
    playElementSound(st.element, hx, hy)
    local col = ELEMENT_COLORS[st.element] or ELEMENT_COLORS.fire
    Bridge.Effect.floatText("切换元素：【" .. (ELEMENT_LABELS[st.element] or st.element) .. "】", hx, hy,
        { r = col[1], g = col[2], b = col[3], size = 0.026, z = 65, lifespan = 2.0 })
end

---E：共鸣新星（外圈收缩 + 元素绽放 + 中心重爆 + 聚怪牵引）
local function castResonanceNova(caster)
    local owner = Bridge.Player.owner(caster)
    local pid = resolveHeroPid(caster)
    local st = pid ~= nil and Vela.getState(pid) or nil
    local element = st ~= nil and st.element or "fire"
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local intVal = math.max(0, Bridge.Hero.getInt(caster, true) or 0)
    local critMult = Damage.rollSpellCrit(caster)
    local dmg = 105 + lv * 18 + intVal * 2.2
    local cx, cy = Bridge.Unit.getXY(caster)

    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Effect.onUnit(VFX_ARCANE_CAST, caster, "origin", 0.7)
    Bridge.Effect.timed(VFX_NOVA_RING, cx, cy, 0.3, { scale = AREA_E / NOVA_RING_RADIUS }, { core = true })
    Bridge.Effect.timed(ELEMENT_BLOOM_FX[element] or ELEMENT_BLOOM_FX.fire, cx, cy, 1.0, { scale = bloomAreaScale(element, AREA_E) }, { core = true })
    Bridge.Effect.timed(ELEMENT_FX[element] or ELEMENT_FX.fire, cx, cy, 0.9, 1.65, { core = true })
    playElementSound(element, cx, cy)

    local targets = Bridge.Unit.enumInRange(cx, cy, AREA_E, function(u)
        return Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isStructure(u)
            and Bridge.Unit.isEnemy(u, owner)
    end)
    playHitEffect(element, targets, "origin")
    for i = 1, #targets do
        local u = targets[i]
        local ux, uy = Bridge.Unit.getXY(u)
        local dx, dy = cx - ux, cy - uy
        local dist = math.sqrt(dx * dx + dy * dy)
        if dist > 120 then
            local pull = math.min(130, dist - 85)
            Bridge.Unit.setXY(u, ux + (dx / dist) * pull, uy + (dy / dist) * pull)
        end
        Damage.fire {
            source = caster, target = u,
            amount = dmg, type = Damage.TYPE_MAGIC,
            element = element, spellCritMult = critMult,
        }
    end
    local col = ELEMENT_COLORS[element] or ELEMENT_COLORS.fire
    Bridge.Effect.floatText("共鸣新星 · 聚怪!", cx, cy,
        { r = col[1], g = col[2], b = col[3], size = 0.026, z = 64 })
end

---R：棱镜天象（八点星阵 + 天柱 + 元素绽放/爆裂 + 地爆）
local function castPrismStorm(caster, tx, ty)
    local owner = Bridge.Player.owner(caster)
    local pid = resolveHeroPid(caster)
    local st = pid ~= nil and Vela.getState(pid) or nil
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local intVal = math.max(0, Bridge.Hero.getInt(caster, true) or 0)
    local critMult = Damage.rollSpellCrit(caster, tx, ty)
    local empowered = st ~= nil and st.prism >= 2
    if empowered and st ~= nil then
        st.prism = st.prism - 2
    end
    local waves = empowered and ELEMENT_CYCLE or { st ~= nil and st.element or "fire" }
    local baseDmg = 175 + lv * 28 + intVal * 3.2

    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Effect.onUnit(VFX_ARCANE_CAST, caster, "origin", 0.9)
    Bridge.Effect.timed(VFX_PRISM_ARRAY, tx, ty, 1.5, { scale = AREA_R / PRISM_ARRAY_RADIUS }, { core = true })
    Bridge.PlaySoundAt(SOUND_PRISM, tx, ty, 80, 0.5)
    Bridge.Effect.floatText(empowered and "棱镜天象 · 三元连爆!" or "棱镜天象 · 轰落!", tx, ty,
        { r = 200, g = 140, b = 255, size = 0.029, z = 70 })
    Bridge.Player.broadcast(Bridge.Util.colorText("b86bff",
        empowered and "【棱镜天象】维拉释放双棱镜全部力量，火/冰/雷三元素天象连轰！" or "【棱镜天象】维拉引导元素天象轰炸！"), 6)

    for w = 1, #waves do
        local element = waves[w]
        Bridge.Timer.after(0.35 * (w - 1), function()
            if Match.isOver() then
                return
            end
            Bridge.Effect.timed(ELEMENT_PILLAR_FX[element] or ELEMENT_PILLAR_FX.fire, tx, ty, 1.1, 2.0, { core = true })
            Bridge.Effect.timed(ELEMENT_BLOOM_FX[element] or ELEMENT_BLOOM_FX.fire, tx, ty, 1.1, { scale = bloomAreaScale(element, AREA_R) }, { core = true })
            Bridge.Effect.timed(ELEMENT_FX[element] or ELEMENT_FX.fire, tx, ty, 1.2, 1.6, { core = true })
            playElementSound(element, tx, ty)
            if w == #waves then
                Bridge.Effect.timed(VFX_DOOM, tx, ty, 1.2, 1.6, { core = true })
            end
            local targets = Bridge.Unit.enumInRange(tx, ty, AREA_R, function(u)
                return Bridge.Unit.isAlive(u)
                    and not Bridge.Unit.isStructure(u)
                    and Bridge.Unit.isEnemy(u, owner)
            end)
            for i = 1, #targets do
                Damage.fire {
                    source = caster, target = targets[i],
                    amount = baseDmg, type = Damage.TYPE_MAGIC,
                    element = element, spellCritMult = critMult,
                }
            end
        end)
    end
end

---初始化：技能注册 + 共鸣被动 + 头顶法球维护
function Vela.init()
    Bridge.Event.onSpellEffect(ABIL.q, function(caster, _, tx, ty)
        castElementBurst(caster, tx, ty)
    end)
    Bridge.Event.onSpellEffect(ABIL.w, function(caster)
        castElementShift(caster)
    end)
    Bridge.Event.onSpellEffect(ABIL.e, function(caster)
        castResonanceNova(caster)
    end)
    Bridge.Event.onSpellEffect(ABIL.r, function(caster, _, tx, ty)
        castPrismStorm(caster, tx, ty)
    end)

    Bridge.Event.onUnitDeath(function(dyingUnit)
        clearVelaOrb(dyingUnit)
    end)

    EventBus.on("ON_ELEMENT_REACT", function(ctx)
        onElementReact(ctx)
    end)

    Bridge.Log.info("[Vela] 元素织咒师·维拉技能注册完成（A013~A016；被动 A027）")
end

return Vela
