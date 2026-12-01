---[L3] 铁幕统帅·霍克（力量系 · 友军指挥官 · 嘲讽反伤）
---白板通魔 + Lua 蓝图技能（A017~A020）；物编就绪前技能无法施放，逻辑可先行冒烟。
---核心机制：W 震荡壁垒（吸收护盾 + 反伤，Buff 引擎承载）；E 威慑嘲讽（周围敌人强制
---攻击自己）；R 全军总攻（10 秒全军伤害增幅 + 自身死战减伤）。
---专属微件数据：Defense.state.heroSpec[pid].hawke = { shieldRemain, shieldMax, rallyRemain }

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local Config = require "config.init"
local Defense = require "modules.defense"
local Equipment = require "modules.equip_system"
local Damage = require "core.damage_pipeline"
local BuffManager = require "core.buff_manager"

---@class HeroHawke
local Hawke = {}

-- 技能 ID（物编白板通魔；与 heroes_cfg.skills 映射一致）
local ABIL = { q = "A017", w = "A018", e = "A019", r = "A020" }

local KEY_WALL_SHIELD = "hawke_wall_shield"
local KEY_WALL_THORNS = "hawke_wall_thorns"

---读取玩家霍克状态（微件数据层）
---@param pid integer
---@return table
function Hawke.getState(pid)
    Defense.state.heroSpec = Defense.state.heroSpec or {}
    Defense.state.heroSpec[pid] = Defense.state.heroSpec[pid] or {}
    Defense.state.heroSpec[pid].hawke = Defense.state.heroSpec[pid].hawke
        or { shieldRemain = 0, shieldMax = 0, rallyRemain = 0 }
    return Defense.state.heroSpec[pid].hawke
end

---估算英雄攻击力（0x12 基础攻击 + 骰子均值）
local function heroAttackPower(hero)
    local base = Bridge.Unit.getBaseDamage(hero)
    return base + 2.5
end

---Q：盾猛（单体 150% 攻击力伤害 + 3 秒小型格挡盾）
---@param caster unit
---@param tx number
---@param ty number
local function castShieldBash(caster, tx, ty)
    local owner = Bridge.Player.owner(caster)
    local ap = heroAttackPower(caster)
    local targets = Bridge.Unit.enumInRange(tx, ty, 200, function(u)
        return Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isStructure(u)
            and Bridge.Unit.isEnemy(u, owner)
    end)
    for i = 1, #targets do
        Damage.fire {
            source = caster, target = targets[i],
            amount = ap * 1.5, type = Damage.TYPE_PHYSICAL,
        }
    end
    -- 盾猛小盾：吸收 攻击力×2（3 秒，Buff 承载，经 ON_DAMAGE_PRE 通用吸收钩子）
    local shieldVal = ap * 2
    BuffManager.apply(caster, {
        key = KEY_WALL_SHIELD,
        duration = 3,
        data = { remain = shieldVal },
        onAttach = function(h)
            Bridge.Effect.onUnit([[Abilities\Spells\Human\DivineShield\DivineShieldTarget.mdx]], h.target, "origin", 1.0)
        end,
        onDetach = function(h)
            local pid = Equipment.getHeroPid(h.target)
            if pid ~= nil then
                local st = Hawke.getState(pid)
                st.shieldRemain = 0
            end
        end,
    })
    if #targets > 0 then
        Bridge.Effect.floatText("盾猛！", tx, ty, { r = 255, g = 220, b = 120, size = 0.026 })
    end
end

---W：震荡壁垒（8 秒：吸收护盾 + 反伤；微件实时显示吸收量）
---@param caster unit
local function castShockWall(caster)
    local pid = Equipment.getHeroPid(caster)
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local strVal = math.max(0, Bridge.Hero.getStr(caster) or 0)
    local shieldVal = 200 + lv * 80 + strVal * 4

    BuffManager.apply(caster, {
        key = KEY_WALL_SHIELD,
        duration = 8,
        data = { remain = shieldVal },
        onAttach = function(h)
            Bridge.Effect.onUnit([[Abilities\Spells\Human\Thunderclap\ThunderClapCaster.mdx]], h.target, "origin", 0.9)
            local p2 = Equipment.getHeroPid(h.target)
            if p2 ~= nil then
                local st = Hawke.getState(p2)
                st.shieldMax = shieldVal
                st.shieldRemain = shieldVal
            end
            Bridge.Effect.floatText("壁垒 +" .. math.floor(shieldVal), Bridge.Unit.getXY(h.target),
                { r = 140, g = 210, b = 255, size = 0.024 })
        end,
        onDetach = function(h)
            local p2 = Equipment.getHeroPid(h.target)
            if p2 ~= nil then
                local st = Hawke.getState(p2)
                st.shieldRemain = 0
                st.shieldMax = 0
            end
        end,
    })
    -- 反伤 buff：ON_DAMAGE_POST 钩子按 buff 存在反弹 20%
    BuffManager.apply(caster, {
        key = KEY_WALL_THORNS,
        duration = 8,
        data = { reflect = 0.20 },
    })
    Bridge.Player.broadcast(Bridge.Util.colorText("66ddff",
        "【震荡壁垒】霍克展开钢铁壁垒，吸收伤害并震慑来敌！"), 5)
end

---技能减速安全入口（延迟 require 防循环）
local function applySlowSafe(target, ratio, duration)
    local Skills = require "modules.skills"
    Skills.applySlow(target, ratio, duration)
end

---E：威慑嘲讽（周围 450 敌人强制攻击霍克 3 秒 + 减速）
---@param caster unit
local function castTaunt(caster)
    local owner = Bridge.Player.owner(caster)
    local cx, cy = Bridge.Unit.getXY(caster)
    local targets = Bridge.Unit.enumInRange(cx, cy, 450, function(u)
        return Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isStructure(u)
            and Bridge.Unit.isEnemy(u, owner)
    end)
    for i = 1, #targets do
        Bridge.Unit.orderTarget(targets[i], "attack", caster)
        BuffManager.apply(targets[i], {
            key = "hawke_taunted",
            duration = 3,
        })
        applySlowSafe(targets[i], 0.25, 3.0)
    end
    Bridge.Effect.timed([[Abilities\Spells\Orc\WarStomp\WarStompCaster.mdx]], cx, cy, 0.9, 1.4, { core = true })
    Bridge.Effect.floatText("威慑！", cx, cy, { r = 255, g = 120, b = 90, size = 0.028 })
end

---R：全军总攻（10 秒全军伤害增幅 30% + 自身死战减伤 30%；微件显示倒计时）
---@param caster unit
local function castRally(caster)
    Defense.state.hawkeRallyTicks = 10
    local pid = Equipment.getHeroPid(caster)
    if pid ~= nil then
        Hawke.getState(pid).rallyRemain = 10
    end
    -- 死战：减伤 30%（ON_DAMAGE_PRE 钩子按 buff 判定）
    BuffManager.apply(caster, { key = "hawke_rally_self", duration = 10 })
    Bridge.Effect.timed([[Abilities\Spells\Human\Resurrect\ResurrectCaster.mdx]], Bridge.Unit.getXY(caster), 1.2, 1.6, { core = true })
    Bridge.Player.broadcast(Bridge.Util.colorText("ff6a3d",
        "【全军总攻】钢铁阵线全线突击！友军伤害 +30%（10 秒）！"), 6)
end

---初始化：技能注册 + 壁垒反伤/死战减伤/全军增幅钩子 + 1s 心跳
function Hawke.init()
    Bridge.Event.onSpellEffect(ABIL.q, function(caster, _, tx, ty)
        castShieldBash(caster, tx, ty)
    end)
    Bridge.Event.onSpellEffect(ABIL.w, function(caster)
        castShockWall(caster)
    end)
    Bridge.Event.onSpellEffect(ABIL.e, function(caster)
        castTaunt(caster)
    end)
    Bridge.Event.onSpellEffect(ABIL.r, function(caster)
        castRally(caster)
    end)

    -- 壁垒反伤：目标为持壁垒 buff 的霍克时反弹
    EventBus.on("ON_DAMAGE_POST", function(ctx)
        local thorns = BuffManager.get(ctx.target, KEY_WALL_THORNS)
        if thorns ~= nil and not ctx.isSecondary and (ctx.finalAmount or 0) >= 1 then
            Damage.fire {
                source = ctx.target, target = ctx.source,
                amount = ctx.finalAmount * (thorns.data.reflect or 0.2),
                type = Damage.TYPE_MAGIC, silent = true, isSecondary = true,
            }
        end
    end)

    -- 死战减伤：全军总攻期间霍克受伤 -30%；全军伤害 +30%（敌方阵营除外）
    EventBus.on("ON_DAMAGE_PRE", function(ctx)
        if ctx.isSecondary then
            return
        end
        if BuffManager.get(ctx.target, "hawke_rally_self") ~= nil then
            ctx.amount = ctx.amount * 0.7
        end
        if (Defense.state.hawkeRallyTicks or 0) > 0 then
            local srcOwner = Bridge.Player.owner(ctx.source)
            if srcOwner ~= nil and srcOwner ~= Bridge.Player.get(Config.enemyPlayerIndex) then
                ctx.amount = ctx.amount * 1.3
            end
        end
    end)

    -- 1s 心跳：全军总攻倒计时 + 壁垒护盾微件同步（吸收量随 PRE 扣减）
    Bridge.Timer.every(1.0, function()
        if (Defense.state.hawkeRallyTicks or 0) > 0 then
            Defense.state.hawkeRallyTicks = Defense.state.hawkeRallyTicks - 1
        end
        -- 微件护盾读数同步
        for pid, spec in Bridge.Util.safePairs(Defense.state.heroSpec or {}) do
            local hk = spec.hawke
            if hk ~= nil and hk.shieldMax > 0 then
                local hero = require("modules.hero_system").get(Bridge.Player.get(pid))
                if hero ~= nil then
                    local shield = BuffManager.get(hero, KEY_WALL_SHIELD)
                    hk.shieldRemain = shield ~= nil and math.floor(shield.data.remain) or 0
                end
            end
            if hk ~= nil then
                hk.rallyRemain = Defense.state.hawkeRallyTicks or 0
            end
        end
        if (Defense.state.hawkeRallyTicks or 0) <= 0 then
            Defense.state.hawkeRallyTicks = nil
        end
    end)

    -- 通用护盾吸收（盾猛/壁垒共用）：ON_DAMAGE_PRE 扣减 remain
    EventBus.on("ON_DAMAGE_PRE", function(ctx)
        local shield = BuffManager.get(ctx.target, KEY_WALL_SHIELD)
        if shield ~= nil and not ctx.isSecondary and ctx.amount > 0 then
            local remain = shield.data.remain - ctx.amount
            if remain >= 0 then
                shield.data.remain = remain
                ctx.cancel = true
                ctx.amount = 0
            else
                ctx.amount = -remain
                shield.data.remain = 0
                BuffManager.remove(ctx.target, KEY_WALL_SHIELD)
            end
        end
    end)

    Bridge.Log.info("[Hawke] 铁幕统帅·霍克技能注册完成（A017~A020；物编就绪后可施放）")
end

return Hawke
