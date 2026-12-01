---[L3] 元素织咒师·维拉（智力系 · 高频元素反应 · 聚怪阵地）
---白板通魔 + Lua 蓝图技能（A013~A016）；物编就绪前技能无法施放，逻辑可先行冒烟。
---核心机制：W 切换当前元素（火→冰→雷），反应触发共鸣叠层（每层 +1.2%CDR +1.8%法爆，
---上限 10 层，经源追踪属性池挂载），共鸣达 5/10 层充能棱镜（R 消耗 2 棱镜强化）。
---专属微件数据：Defense.state.heroSpec[pid].vela = { element, resonance, prism }

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local Config = require "config.init"
local Defense = require "modules.defense"
local Equipment = require "modules.equip_system"
local Damage = require "core.damage_pipeline"
local AttrManager = require "core.attr_manager"
local Elements = require "core.element_system"

---@class HeroVela
local Vela = {}

-- 技能 ID（物编白板通魔；与 heroes_cfg.skills 映射一致）
local ABIL = { q = "A013", w = "A014", e = "A015", r = "A016" }

-- 元素循环顺序（W 切换）
local ELEMENT_CYCLE = { "fire", "frost", "thunder" }
local ELEMENT_FX = {
    fire = [[Abilities\Spells\Human\FlameStrike\FlameStrikeTarget.mdx]],
    frost = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget.mdx]],
    thunder = [[Abilities\Spells\Other\Monsoon\MonsoonBoltTarget.mdx]],
}
local MAX_RESONANCE = 10
local RESONANCE_CDR_PER = 1.2   -- 每层 CDR%
local RESONANCE_SPELLCRIT_PER = 1.8 -- 每层法爆%

---读取玩家维拉状态（微件数据层）
---@param pid integer
---@return table
function Vela.getState(pid)
    Defense.state.heroSpec = Defense.state.heroSpec or {}
    Defense.state.heroSpec[pid] = Defense.state.heroSpec[pid] or {}
    Defense.state.heroSpec[pid].vela = Defense.state.heroSpec[pid].vela
        or { element = ELEMENT_CYCLE[1], resonance = 0, prism = 0 }
    return Defense.state.heroSpec[pid].vela
end

---把共鸣层数写入源追踪属性池
local function applyResonanceAttrs(pid, resonance)
    AttrManager.setSource(pid, "vela_resonance", {
        cdr = math.floor(resonance * RESONANCE_CDR_PER * 10) / 10,
        spellCrit = math.floor(resonance * RESONANCE_SPELLCRIT_PER * 10) / 10,
    })
    Equipment.applyHeroStats(pid)
end

---维拉被动：元素反应共鸣（全场反应均计数，限维拉在场）
---@param caster unit 反应来源施法者
local function onElementReact(ctx)
    local source = ctx.sourceUnit or nil
    -- 反应上下文无 source：由目标方统计——只要维拉英雄存在即叠层（队伍共享反应节奏）
    local ownerPid = nil
    Defense.state.heroSpec = Defense.state.heroSpec or {}
    for pid, spec in Bridge.Util.safePairs(Defense.state.heroSpec) do
        if spec.vela ~= nil then
            ownerPid = pid
            break
        end
    end
    if ownerPid == nil then
        return
    end
    local st = Vela.getState(ownerPid)
    if st.resonance < MAX_RESONANCE then
        st.resonance = st.resonance + 1
        -- 棱镜充能：共鸣 5 / 10 层各充 1（上限 2）
        if st.resonance == 5 or st.resonance == MAX_RESONANCE then
            st.prism = math.min(2, st.prism + 1)
        end
        applyResonanceAttrs(ownerPid, st.resonance)
        local HeroReg = require "modules.hero_system"
        local h = HeroReg.get(Bridge.Player.get(ownerPid))
        if h ~= nil and Bridge.Unit.isAlive(h) then
            local hx, hy = Bridge.Unit.getXY(h)
            Bridge.Effect.floatText("共鸣 " .. st.resonance .. "/" .. MAX_RESONANCE, hx, hy,
                { r = 184, g = 107, b = 255, size = 0.018 })
        end
    end
end

---Q：元素裂弹（对区域造成当前元素伤害）
---@param caster unit
---@param tx number
---@param ty number
local function castElementBurst(caster, tx, ty)
    local owner = Bridge.Player.owner(caster)
    local pid = Equipment.getHeroPid(caster)
    local st = pid ~= nil and Vela.getState(pid) or nil
    local element = st ~= nil and st.element or "fire"
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local intVal = math.max(0, Bridge.Hero.getInt(caster) or 0)
    local critMult = Equipment.rollSpellCrit(caster, tx, ty)
    local dmg = 120 + lv * 22 + intVal * 2.5

    Bridge.Effect.timed(ELEMENT_FX[element] or ELEMENT_FX.fire, tx, ty, 1.0, 1.4, { core = true })
    local targets = Bridge.Unit.enumInRange(tx, ty, 260, function(u)
        return Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isStructure(u)
            and Bridge.Unit.isEnemy(u, owner)
    end)
    for i = 1, #targets do
        Damage.fire {
            source = caster, target = targets[i],
            amount = dmg, type = Damage.TYPE_MAGIC,
            element = element, spellCritMult = critMult,
        }
    end
    if #targets > 0 then
        Bridge.Effect.floatText("元素裂弹 · " .. (Elements.ELEMENTS[element] ~= nil and Elements.ELEMENTS[element].name or element),
            tx, ty, { r = 255, g = 200, b = 120, size = 0.022 })
    end
end

---W：灵枢切换（火 → 冰 → 雷循环）
---@param caster unit
local function castElementShift(caster)
    local pid = Equipment.getHeroPid(caster)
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
    local hx, hy = Bridge.Unit.getXY(caster)
    Bridge.Effect.timed(ELEMENT_FX[st.element] or ELEMENT_FX.fire, hx, hy, 0.9, 1.0, { core = true })
    Bridge.Effect.floatText("当前元素：" .. (Elements.ELEMENTS[st.element] ~= nil and Elements.ELEMENTS[st.element].name or st.element),
        hx, hy, { r = 200, g = 220, b = 255, size = 0.024, lifespan = 2.0 })
end

---E：共鸣新星（大范围当前元素爆发；目标已有异质附着时必然反应 → 高频叠共鸣）
---@param caster unit
local function castResonanceNova(caster)
    local owner = Bridge.Player.owner(caster)
    local pid = Equipment.getHeroPid(caster)
    local st = pid ~= nil and Vela.getState(pid) or nil
    local element = st ~= nil and st.element or "fire"
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local intVal = math.max(0, Bridge.Hero.getInt(caster) or 0)
    local critMult = Equipment.rollSpellCrit(caster)
    local dmg = 90 + lv * 16 + intVal * 2.0
    local cx, cy = Bridge.Unit.getXY(caster)

    Bridge.Effect.timed(ELEMENT_FX[element] or ELEMENT_FX.fire, cx, cy, 1.1, 2.0, { core = true })
    local targets = Bridge.Unit.enumInRange(cx, cy, 380, function(u)
        return Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isStructure(u)
            and Bridge.Unit.isEnemy(u, owner)
    end)
    for i = 1, #targets do
        Damage.fire {
            source = caster, target = targets[i],
            amount = dmg, type = Damage.TYPE_MAGIC,
            element = element, spellCritMult = critMult,
        }
    end
end

---R：棱镜天象（消耗 2 棱镜：三元素连射大范围轰炸；棱镜不足时降级为单元素强袭）
---@param caster unit
---@param tx number
---@param ty number
local function castPrismStorm(caster, tx, ty)
    local owner = Bridge.Player.owner(caster)
    local pid = Equipment.getHeroPid(caster)
    local st = pid ~= nil and Vela.getState(pid) or nil
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local intVal = math.max(0, Bridge.Hero.getInt(caster) or 0)
    local critMult = Equipment.rollSpellCrit(caster, tx, ty)
    local empowered = st ~= nil and st.prism >= 2
    if empowered and st ~= nil then
        st.prism = st.prism - 2
    end
    local waves = empowered and ELEMENT_CYCLE or { st ~= nil and st.element or "fire" }
    local baseDmg = 160 + lv * 26 + intVal * 3.0

    Bridge.Player.broadcast(Bridge.Util.colorText("b86bff",
        empowered and "【棱镜天象】维拉释放双棱镜全部力量，三元素天象轰落！" or "【棱镜天象】维拉引导元素天象轰炸！"), 6)

    for w = 1, #waves do
        local element = waves[w]
        Bridge.Timer.after(0.35 * (w - 1), function()
            if Defense.state.isGameOver then
                return
            end
            Bridge.Effect.timed(ELEMENT_FX[element] or ELEMENT_FX.fire, tx, ty, 0.9, 2.2, { core = true })
            local targets = Bridge.Unit.enumInRange(tx, ty, 420, function(u)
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

---初始化：技能注册 + 共鸣被动 + 微件数据层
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

    EventBus.on("ON_ELEMENT_REACT", function(ctx)
        onElementReact(ctx)
    end)

    Bridge.Log.info("[Vela] 元素织咒师·维拉技能注册完成（A013~A016；物编就绪后可施放）")
end

return Vela
