---[L3] 铁幕统帅·霍克（力量系 · 统帅指挥官 · 破甲反震）
---白板通魔 + Lua 蓝图技能（A017~A020）+ 可见被动（A028 钢铁阵线）。
---全部数值集中在 config/balance_cfg.lua（BalanceCfg.hawke），本文件只负责机制与表现：
---  * 被动 A028 钢铁阵线：周边友军提供自身护甲/攻击（有上限）；霍克存活时常驻提升全军 AI 攻/血/甲，
---    每秒回友军生命；霍克身上挂常驻指挥光环（hawke_presence）作为全军增益的光环源。
---  * Q 裂阵盾击：突进猛击高额物理伤害(含力量/攻击/护甲加成)+减速，自获护盾并群疗友军。
---  * W 震荡壁垒：范围雷鸣冲击，获厚盾并群疗，受击触发范围反震雷波（内置冷却）。
---  * E 威慑破甲：强嘲 + 物理伤害 + 破甲印记（受友军伤害增加）+ 命中回血。
---  * R 全军总攻：圣光震击 + 范围群疗，持续期间全队伤害提升、AI 部队额外提升攻速移速，
---    范围内友军与全部友军英雄/AI 部队挂「全军总攻」状态（hawke_rally，全程可见），自身减伤并每秒战意脉冲。
---专属状态数据：Entity.ensureHeroSpec(pid, "hawke", ...) = { shieldRemain, shieldMax, rallyRemain, allyCount, armorBonus, dmgBonus, thornsEst }

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local Match = require "core.match_state"
local Entity = require "core.entity"
local Damage = require "core.damage_pipeline"
local BuffManager = require "core.buff_manager"
local AttrManager = require "core.attr_manager"

---@class HeroHawke
local Hawke = {}

local ABIL = { q = "A017", w = "A018", e = "A019", r = "A020" }

local KEY_WALL_SHIELD = "hawke_wall_shield"
local KEY_WALL_THORNS = "hawke_wall_thorns"
local KEY_THORNS_ICD  = "hawke_thorns_icd"
local KEY_VULN        = "hawke_vulnerable"
local KEY_RALLY_SELF  = "hawke_rally_self"
local KEY_RALLY_ALLY  = "hawke_rally"
local KEY_PRESENCE    = "hawke_presence"

local PRESENCE_REFRESH = 1.6 -- 钢铁阵线光环状态刷新时长（秒）；1s 心跳续期，死亡由 Buff 引擎自动回收

local VFX_SHIELD    = [[Abilities\Spells\Human\DivineShield\DivineShieldTarget.mdx]]
local VFX_DEVOTION  = [[Abilities\Spells\Human\DevotionAura\DevotionAura.mdl]]
local VFX_THUNDER   = [[Abilities\Spells\Human\Thunderclap\ThunderClapCaster.mdx]]
local VFX_STOMP     = [[Abilities\Spells\Orc\WarStomp\WarStompCaster.mdx]]
local VFX_SHOCKWAVE = [[Abilities\Spells\Orc\Shockwave\ShockwaveMissile.mdx]]
local VFX_HOLY      = [[Abilities\Spells\Human\HolyBolt\HolyBoltSpecialArt.mdx]]
local VFX_MONSOON   = [[Abilities\Spells\Other\Monsoon\MonsoonBoltTarget.mdx]]
local VFX_RESURRECT = [[Abilities\Spells\Human\Resurrect\ResurrectCaster.mdx]]
local VFX_INNERFIRE = [[Abilities\Spells\Human\InnerFire\InnerFireTarget.mdl]]
local VFX_COMMAND   = [[Abilities\Spells\Orc\CommandAura\CommandAura.mdl]]
local VFX_MARK      = [[Abilities\Spells\Human\MarkOfChaos\MarkOfChaosTarget.mdl]]
local VFX_FAERIE    = [[Abilities\Spells\NightElf\FaerieFire\FaerieFireTarget.mdl]]
local VFX_RING      = [[common\models\VfxShockwaveRing.mdx]]
local VFX_AURA      = [[common\models\VfxSpellHolyAura.mdx]]

local _auraAppliedByPid = {} -- pid -> { armor, dmg }

---读取霍克平衡数值（每次 require：-reload 后新数值立即生效）
---@return table
local function cfg()
    return require("config.balance_cfg").hawke
end

---读取玩家霍克状态（状态栏数据层）
---@param pid integer
---@return table
function Hawke.getState(pid)
    return Entity.ensureHeroSpec(pid, "hawke", {
        shieldRemain = 0, shieldMax = 0, rallyRemain = 0,
        allyCount = 0, armorBonus = 0, dmgBonus = 0, thornsEst = 0,
    })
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

local function heroArmorTotal(hero, pid)
    local stats = pid ~= nil and AttrManager.getTotal(pid) or nil
    local equipArmor = stats ~= nil and (stats.armor or 0) or 0
    local unitArmor = Bridge.Unit.getArmor(hero) or 0
    return math.max(equipArmor, unitArmor)
end

---同步霍克护盾数值到状态栏数据
local function syncShieldState(hero, shieldMaxHint)
    local pid = resolveHeroPid(hero)
    if pid == nil then
        return
    end
    local c = cfg()
    local st = Hawke.getState(pid)
    local shield = BuffManager.get(hero, KEY_WALL_SHIELD)
    local remain = shield ~= nil and math.max(0, math.floor(shield.data.remain)) or 0
    st.shieldRemain = remain
    if shieldMaxHint ~= nil and shieldMaxHint > (st.shieldMax or 0) then
        st.shieldMax = math.floor(shieldMaxHint)
    elseif remain <= 0 then
        st.shieldMax = 0
    end
    local lv = math.max(1, Bridge.Hero.getLevel(hero) or 1)
    local strVal = math.max(0, Bridge.Hero.getStr(hero, true) or 0)
    st.thornsEst = math.floor(strVal * c.w.thornsFlatPerStr + lv * c.w.thornsFlatPerLv
        + remain * c.w.thornsReflect)
end

local function destroyHandleList(list)
    if list == nil then
        return
    end
    for i = 1, #list do
        Bridge.Effect.destroy(list[i])
        list[i] = nil
    end
end

local function applyPersistentShield(hero, duration, shieldVal, withAura)
    BuffManager.apply(hero, {
        key = KEY_WALL_SHIELD,
        duration = duration,
        data = { remain = shieldVal, fx = {} },
        onAttach = function(h)
            destroyHandleList(h.data.fx)
            local e1 = Bridge.Effect.attach(VFX_SHIELD, h.target, "origin")
            if e1 ~= nil then h.data.fx[#h.data.fx + 1] = e1 end
            if withAura then
                local e2 = Bridge.Effect.attach(VFX_DEVOTION, h.target, "origin")
                if e2 ~= nil then h.data.fx[#h.data.fx + 1] = e2 end
            end
            syncShieldState(h.target, shieldVal)
        end,
        onRefresh = function(h)
            if shieldVal > (h.data.remain or 0) then
                h.data.remain = shieldVal
            end
            syncShieldState(h.target, h.data.remain)
        end,
        onDetach = function(h)
            destroyHandleList(h.data.fx)
            syncShieldState(h.target, 0)
        end,
    })
end

---治疗周围友军非建筑单位百分比最大生命
local function healNearbyAllies(caster, x, y, radius, pct, withVfx)
    local owner = Bridge.Player.owner(caster)
    local allies = Bridge.Unit.enumInRange(x, y, radius, function(u)
        return Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isStructure(u)
            and not Bridge.Unit.isEnemy(u, owner)
    end)
    for i = 1, #allies do
        local a = allies[i]
        local maxHp = Bridge.Unit.getMaxHp(a)
        if maxHp > 0 and Bridge.Unit.getHp(a) < maxHp then
            Bridge.Unit.heal(a, math.max(1, maxHp * pct))
            if withVfx and i <= 10 then
                Bridge.Effect.onUnit(VFX_HOLY, a, "origin", 0.9)
            end
        end
    end
    return allies
end

local function radialRing(x, y, radius, count, modelPath, scale)
    for i = 1, count do
        local deg = (i - 1) * (360 / count)
        local px, py = Bridge.Util.polarOffset(x, y, radius, deg)
        Bridge.Effect.timed(modelPath, px, py, 0.75, { scale = scale or 1.0, yawDeg = deg }, { core = true })
    end
end

local function heroAttackPower(hero)
    return (Bridge.Unit.getBaseDamage(hero) or 0) + 5
end

local function applySlowSafe(target, ratio, duration)
    require("modules.skills").applySlow(target, ratio, duration)
end

local function activePidList()
    local out = {}
    if type(Bridge.Player.activeUsers) == "function" then
        local users = Bridge.Player.activeUsers()
        for i = 1, #users do
            out[#out + 1] = Bridge.Player.idOf(users[i])
        end
    elseif type(Bridge.Player.forEachUser) == "function" then
        Bridge.Player.forEachUser(function(_, pid)
            out[#out + 1] = pid
        end)
    end
    return out
end

---遍历全部友军玩家英雄（不含霍克自身）与 AI 部队
---@param fn fun(unit:unit)
local function forEachRallyTarget(fn)
    local pids = activePidList()
    for i = 1, #pids do
        local pid = pids[i]
        if Entity.getHeroSpecWidget(pid) ~= "hawke" then
            local h = Entity.getHero(pid)
            if h ~= nil and Bridge.Unit.isAlive(h) then
                fn(h)
            end
        end
    end
    local fighters = Entity.listByTag("ally_fighter")
    for i = 1, #fighters do
        local u = fighters[i]
        if u ~= nil and u ~= 0 and Bridge.Unit.isAlive(u) then
            fn(u)
        end
    end
end

---总攻期间为尚未带有「全军总攻」状态的友军英雄/AI 部队补挂（新参战单位、施放时不在范围内的英雄）
local function refreshRallyBuffs(remainSeconds)
    forEachRallyTarget(function(u)
        if BuffManager.get(u, KEY_RALLY_ALLY) == nil then
            BuffManager.apply(u, { key = KEY_RALLY_ALLY, duration = remainSeconds })
        end
    end)
    EventBus.emit("ON_HAWKE_RALLY_SYNC", { action = "apply", remain = remainSeconds })
end

---总攻结束：移除全部友军身上的「全军总攻」状态
local function removeRallyBuffs()
    forEachRallyTarget(function(u)
        BuffManager.remove(u, KEY_RALLY_ALLY)
    end)
    EventBus.emit("ON_HAWKE_RALLY_SYNC", { action = "remove" })
end

---Q：裂阵盾击（突进冲击高额物理伤害 + 减速 + 自身护盾 + 群疗友军）
local function castShieldBash(caster, tx, ty)
    local c = cfg()
    local q = c.q
    local owner = Bridge.Player.owner(caster)
    local pid = resolveHeroPid(caster)
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local strVal = math.max(0, Bridge.Hero.getStr(caster, true) or 0)
    local ap = heroAttackPower(caster)
    local armor = heroArmorTotal(caster, pid)
    local hx, hy = Bridge.Unit.getXY(caster)
    if tx == nil or ty == nil or (tx == 0 and ty == 0) then
        tx, ty = hx, hy
    end

    pcall(Bridge.Unit.setAnimation, caster, "attack")
    local dist = Bridge.Util.distance(hx, hy, tx, ty)
    if dist > q.dashRange and dist <= 480 then
        local deg = Bridge.Util.angleBetween(hx, hy, tx, ty)
        local nx, ny = Bridge.Util.polarOffset(hx, hy, math.min(q.dashRange, dist - 70), deg)
        Bridge.Unit.setXY(caster, nx, ny)
    end

    Bridge.Effect.timed(VFX_STOMP, tx, ty, 1.0, 1.4, { core = true })
    Bridge.Effect.timed(VFX_THUNDER, tx, ty, 1.0, 1.3, { core = true })
    Bridge.Effect.timed(VFX_RING, tx, ty, 0.85, q.radius / 250, { core = true })
    radialRing(tx, ty, 200, 8, VFX_SHOCKWAVE, 0.9)

    local dmg = q.dmgBase + lv * q.dmgPerLv + strVal * q.dmgPerStr + ap * q.dmgPerAp + armor * q.dmgPerArmor
    local targets = Bridge.Unit.enumInRange(tx, ty, q.radius, function(u)
        return Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isStructure(u)
            and Bridge.Unit.isEnemy(u, owner)
    end)
    for i = 1, #targets do
        Damage.fire {
            source = caster, target = targets[i],
            amount = dmg, type = Damage.TYPE_PHYSICAL,
        }
        applySlowSafe(targets[i], q.slowRatio, q.slowDur)
    end
    Bridge.Effect.floatText("裂阵盾击 " .. math.floor(dmg) .. "!", tx, ty,
        { r = 255, g = 220, b = 100, size = 0.026, z = 60 })

    local shieldVal = q.shieldBase + lv * q.shieldPerLv + strVal * q.shieldPerStr
    applyPersistentShield(caster, q.shieldDur, shieldVal, false)
    healNearbyAllies(caster, tx, ty, q.healRadius, q.healPct, true)
end

---W：震荡壁垒（范围雷鸣爆破 + 厚盾 + 群疗 + 范围壁垒反震）
local function castShockWall(caster)
    local c = cfg()
    local w = c.w
    local owner = Bridge.Player.owner(caster)
    local pid = resolveHeroPid(caster)
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local strVal = math.max(0, Bridge.Hero.getStr(caster, true) or 0)
    local armor = heroArmorTotal(caster, pid)
    local hx, hy = Bridge.Unit.getXY(caster)

    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Effect.timed(VFX_STOMP, hx, hy, 1.1, 1.6, { core = true })
    Bridge.Effect.timed(VFX_THUNDER, hx, hy, 1.1, 1.6, { core = true })
    Bridge.Effect.timed(VFX_RING, hx, hy, 0.9, w.radius / 250, { core = true })
    radialRing(hx, hy, 250, 8, VFX_MONSOON, 1.0)

    local dmg = w.dmgBase + lv * w.dmgPerLv + strVal * w.dmgPerStr + armor * w.dmgPerArmor
    local critMult = type(Damage.rollSpellCrit) == "function" and Damage.rollSpellCrit(caster, hx, hy) or 1
    local targets = Bridge.Unit.enumInRange(hx, hy, w.radius, function(u)
        return Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isStructure(u)
            and Bridge.Unit.isEnemy(u, owner)
    end)
    for i = 1, #targets do
        Damage.fire {
            source = caster, target = targets[i],
            amount = dmg, type = Damage.TYPE_MAGIC, element = "thunder",
            spellCritMult = critMult,
        }
    end

    local shieldVal = w.shieldBase + lv * w.shieldPerLv + strVal * w.shieldPerStr
    applyPersistentShield(caster, w.shieldDur, shieldVal, true)
    healNearbyAllies(caster, hx, hy, w.healRadius, w.healPct, true)
    Bridge.Effect.floatText("震荡壁垒 +" .. math.floor(shieldVal) .. "!", hx, hy,
        { r = 130, g = 225, b = 255, size = 0.027, z = 62 })

    -- 壁垒反震：常驻雷电护盾特效由 buff_vfx_cfg 登记，挂载即生效
    BuffManager.apply(caster, {
        key = KEY_WALL_THORNS,
        duration = w.thornsDur,
        data = { reflect = w.thornsReflect },
    })
    Bridge.Player.broadcast(Bridge.Util.colorText("66ddff",
        "【震荡壁垒】霍克引爆雷鸣冲击并展开壁垒，受击将触发范围反震！"), 5)
end

---E：威慑破甲（强嘲 + 伤害 + 破甲增伤印记 + 回复自身）
local function castTaunt(caster)
    local c = cfg()
    local e = c.e
    local owner = Bridge.Player.owner(caster)
    local cx, cy = Bridge.Unit.getXY(caster)
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local strVal = math.max(0, Bridge.Hero.getStr(caster, true) or 0)

    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Effect.timed(VFX_STOMP, cx, cy, 1.1, 1.7, { core = true })
    Bridge.Effect.timed(VFX_MARK, cx, cy, 1.1, 1.5, { core = true })
    Bridge.Effect.timed(VFX_RING, cx, cy, 0.95, e.radius / 250, { core = true })
    radialRing(cx, cy, 320, 10, VFX_SHOCKWAVE, 1.0)

    local dmg = e.dmgBase + lv * e.dmgPerLv + strVal * e.dmgPerStr
    local targets = Bridge.Unit.enumInRange(cx, cy, e.radius, function(u)
        return Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isStructure(u)
            and Bridge.Unit.isEnemy(u, owner)
    end)
    for i = 1, #targets do
        local u = targets[i]
        Bridge.Unit.orderTarget(u, "attack", caster)
        Damage.fire {
            source = caster, target = u,
            amount = dmg, type = Damage.TYPE_PHYSICAL,
        }
        applySlowSafe(u, e.slowRatio, e.slowDur)
        BuffManager.apply(u, {
            key = KEY_VULN,
            duration = e.vulnDur,
            data = { mult = e.vulnMult, fx = {} },
            onAttach = function(h)
                local fx = Bridge.Effect.attach(VFX_FAERIE, h.target, "overhead")
                if fx ~= nil then h.data.fx[#h.data.fx + 1] = fx end
            end,
            onDetach = function(h)
                destroyHandleList(h.data.fx)
            end,
        })
    end
    if #targets > 0 then
        local heal = Bridge.Unit.getMaxHp(caster) * math.min(e.healCap, #targets * e.healPerTarget)
        Bridge.Unit.heal(caster, heal)
    end
    Bridge.Effect.floatText("威慑破甲 +" .. math.floor((e.vulnMult - 1) * 100 + 0.5) .. "%易伤!", cx, cy,
        { r = 255, g = 120, b = 85, size = 0.028, z = 64 })
end

---R：全军总攻（圣光震击 + 范围群疗 + 全队增伤/AI 强化 + 自身减伤与战意脉冲）
local function castRally(caster)
    local c = cfg()
    local r = c.r
    local owner = Bridge.Player.owner(caster)
    local pid = resolveHeroPid(caster)
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local strVal = math.max(0, Bridge.Hero.getStr(caster, true) or 0)
    local cx, cy = Bridge.Unit.getXY(caster)

    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Entity.setGlobal("hawkeOwner", owner)
    Entity.setGlobal("hawkeRallyTicks", r.rallyTicks)
    if pid ~= nil then
        Hawke.getState(pid).rallyRemain = r.rallyTicks
    end

    Bridge.Effect.timed(VFX_RESURRECT, cx, cy, 1.5, 2.1, { core = true })
    Bridge.Effect.timed(VFX_STOMP, cx, cy, 1.2, 1.9, { core = true })
    Bridge.Effect.timed(VFX_AURA, cx, cy, 1.6, r.radius / 180, { core = true })
    radialRing(cx, cy, 380, 10, VFX_HOLY, 1.25)

    local castDmg = r.dmgBase + lv * r.dmgPerLv + strVal * r.dmgPerStr
    local critMult = type(Damage.rollSpellCrit) == "function" and Damage.rollSpellCrit(caster, cx, cy) or 1
    local targets = Bridge.Unit.enumInRange(cx, cy, r.radius, function(u)
        return Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isStructure(u)
            and Bridge.Unit.isEnemy(u, owner)
    end)
    for i = 1, #targets do
        Damage.fire {
            source = caster, target = targets[i],
            amount = castDmg, type = Damage.TYPE_MAGIC, element = "light",
            spellCritMult = critMult,
        }
        applySlowSafe(targets[i], r.slowRatio, r.slowDur)
    end

    -- 友军群疗 + 圣光；友军（不含自身）挂「全军总攻」状态（常驻特效 + 状态栏图标）
    local allies = healNearbyAllies(caster, cx, cy, r.healRadius, r.healPct, false)
    for i = 1, #allies do
        local a = allies[i]
        if a ~= caster then
            BuffManager.apply(a, { key = KEY_RALLY_ALLY, duration = r.rallyTicks })
        end
        if i <= 14 then
            Bridge.Effect.onUnit(VFX_HOLY, a, "origin", 1.0)
        end
    end
    -- 全队增伤是全场生效的：范围外的友军英雄与 AI 部队同样挂上状态
    refreshRallyBuffs(r.rallyTicks)

    -- 霍克自身持续期间减伤 + 每秒战意光脉冲
    local pulseDmgBase = r.pulseBase
    local pulsePerLv = r.pulsePerLv
    local pulsePerStr = r.pulsePerStr
    local pulseRadius = r.pulseRadius
    BuffManager.apply(caster, {
        key = KEY_RALLY_SELF,
        duration = r.rallyTicks,
        interval = 1.0,
        data = { fx = {} },
        onAttach = function(h)
            destroyHandleList(h.data.fx)
            local e1 = Bridge.Effect.attach(VFX_COMMAND, h.target, "origin")
            local e2 = Bridge.Effect.attach(VFX_INNERFIRE, h.target, "origin")
            if e1 ~= nil then h.data.fx[#h.data.fx + 1] = e1 end
            if e2 ~= nil then h.data.fx[#h.data.fx + 1] = e2 end
        end,
        onTick = function(h)
            if Match.isOver() or not Bridge.Unit.isAlive(h.target) then
                return false
            end
            local ux, uy = Bridge.Unit.getXY(h.target)
            local uOwner = Bridge.Player.owner(h.target)
            local hLv = math.max(1, Bridge.Hero.getLevel(h.target) or 1)
            local hStr = math.max(0, Bridge.Hero.getStr(h.target, true) or 0)
            local pulseDmg = pulseDmgBase + hLv * pulsePerLv + hStr * pulsePerStr
            local enemies = Bridge.Unit.enumInRange(ux, uy, pulseRadius, function(u)
                return Bridge.Unit.isAlive(u) and not Bridge.Unit.isStructure(u) and Bridge.Unit.isEnemy(u, uOwner)
            end)
            if #enemies > 0 then
                Bridge.Effect.timed(VFX_HOLY, ux, uy, 0.8, 1.5, { core = true })
                for i = 1, #enemies do
                    Damage.fire {
                        source = h.target, target = enemies[i],
                        amount = pulseDmg, type = Damage.TYPE_MAGIC, element = "light", isSecondary = true,
                    }
                end
            end
        end,
        onDetach = function(h)
            destroyHandleList(h.data.fx)
        end,
    })

    EventBus.emit("ON_ALLY_BUFF_CHANGED", { source = "hawke_rally" })
    Bridge.Effect.floatText("全军总攻! 全队+" .. math.floor((r.teamMult - 1) * 100 + 0.5) .. "%伤害", cx, cy,
        { r = 255, g = 215, b = 70, size = 0.030, z = 70 })
    Bridge.Player.broadcast(Bridge.Util.colorText("ff6a3d",
        string.format("【全军总攻】钢铁阵线全线突击！友军回血%d%%、伤害大幅提升（%d秒）！",
            math.floor(r.healPct * 100 + 0.5), r.rallyTicks)), 6)
end

---触发壁垒反震脉冲（范围雷波，内置冷却）
local function triggerThornsPulse(hero, attacker, rawAmount)
    if not Bridge.Unit.isAlive(hero) or (rawAmount or 0) < 1 then
        return
    end
    local thorns = BuffManager.get(hero, KEY_WALL_THORNS)
    if thorns == nil or BuffManager.get(hero, KEY_THORNS_ICD) ~= nil then
        return
    end
    local w = cfg().w
    BuffManager.apply(hero, { key = KEY_THORNS_ICD, duration = w.thornsIcd })

    local lv = math.max(1, Bridge.Hero.getLevel(hero) or 1)
    local strVal = math.max(0, Bridge.Hero.getStr(hero, true) or 0)
    local reflect = thorns.data.reflect or w.thornsReflect
    local waveDmg = rawAmount * reflect + strVal * w.thornsFlatPerStr + lv * w.thornsFlatPerLv
    local hx, hy = Bridge.Unit.getXY(hero)
    local owner = Bridge.Player.owner(hero)

    Bridge.Effect.timed(VFX_THUNDER, hx, hy, 0.75, 1.25, { core = true })
    Bridge.Effect.floatText("壁垒反震 " .. math.floor(waveDmg) .. "!", hx, hy,
        { r = 160, g = 220, b = 255, size = 0.022, z = 58 })

    local targets = Bridge.Unit.enumInRange(hx, hy, w.thornsRadius, function(u)
        return Bridge.Unit.isAlive(u) and not Bridge.Unit.isStructure(u) and Bridge.Unit.isEnemy(u, owner)
    end)
    for i = 1, #targets do
        Damage.fire {
            source = hero, target = targets[i],
            amount = waveDmg, type = Damage.TYPE_MAGIC, element = "thunder",
            silent = true, isSecondary = true,
        }
    end
    if #targets == 0 and attacker ~= nil and Bridge.Unit.isAlive(attacker) then
        Damage.fire {
            source = hero, target = attacker,
            amount = waveDmg, type = Damage.TYPE_MAGIC, element = "thunder",
            silent = true, isSecondary = true,
        }
    end
end

---初始化：技能注册 + 壁垒反震/破甲易伤/死战减伤/全军增幅/钢铁阵线被动 + 1s 心跳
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

    -- 壁垒反震（Damage.fire 路径）
    EventBus.on("ON_DAMAGE_POST", function(ctx)
        if not ctx.isSecondary and BuffManager.get(ctx.target, KEY_WALL_THORNS) ~= nil then
            triggerThornsPulse(ctx.target, ctx.source, ctx.finalAmount or 0)
        end
    end)

    -- 减伤/破甲/总攻/护盾（Damage.fire 路径）
    EventBus.on("ON_DAMAGE_PRE", function(ctx)
        if ctx.isSecondary then
            return
        end
        local c = cfg()
        if BuffManager.get(ctx.target, KEY_RALLY_SELF) ~= nil then
            ctx.amount = ctx.amount * (1 - c.r.selfDr)
        end
        local hawkeOwner = Entity.getGlobal("hawkeOwner")
        if (Entity.getGlobal("hawkeRallyTicks") or 0) > 0 then
            if ctx.source ~= nil and hawkeOwner ~= nil and not Bridge.Unit.isEnemy(ctx.source, hawkeOwner) then
                ctx.amount = ctx.amount * c.r.teamMult
            end
        end
        local vuln = BuffManager.get(ctx.target, KEY_VULN)
        if vuln ~= nil then
            local srcOwner = ctx.source ~= nil and Bridge.Player.owner(ctx.source) or nil
            if srcOwner ~= nil and Bridge.Unit.isEnemy(ctx.target, srcOwner) then
                ctx.amount = ctx.amount * (vuln.data.mult or c.e.vulnMult)
            end
        end
        local shield = BuffManager.get(ctx.target, KEY_WALL_SHIELD)
        if shield ~= nil and ctx.amount > 0 then
            local remain = shield.data.remain - ctx.amount
            if remain >= 0 then
                shield.data.remain = remain
                ctx.cancel = true
                ctx.amount = 0
                syncShieldState(ctx.target)
            else
                ctx.amount = -remain
                shield.data.remain = 0
                BuffManager.remove(ctx.target, KEY_WALL_SHIELD)
            end
        end
    end)

    -- 敌方原生普攻受击路径（死战减伤 + 壁垒护盾吸收 + 壁垒反震）
    EventBus.on("ON_HERO_ATTACK_DAMAGED", function(ctx)
        local hero = ctx.target
        local afterRally = ctx.amount or 0
        if BuffManager.get(hero, KEY_RALLY_SELF) ~= nil and afterRally > 0 then
            local reduced = afterRally * cfg().r.selfDr
            ctx.absorbed = (ctx.absorbed or 0) + reduced
            afterRally = afterRally - reduced
        end
        local shield = BuffManager.get(hero, KEY_WALL_SHIELD)
        if shield ~= nil and afterRally > 0 then
            local absorb = math.min(shield.data.remain, afterRally)
            shield.data.remain = shield.data.remain - absorb
            ctx.absorbed = (ctx.absorbed or 0) + absorb
            if shield.data.remain <= 0 then
                BuffManager.remove(hero, KEY_WALL_SHIELD)
            else
                syncShieldState(hero)
            end
        end
        triggerThornsPulse(hero, ctx.source, ctx.amount or 0)
    end)

    -- 1s 心跳：全军总攻倒计时与状态补挂/回收 + 钢铁阵线常驻光环 + 群疗 + 友军英雄增益
    local heartTick = 0
    Bridge.Timer.every(1.0, function()
        if Match.isOver() then
            return false
        end
        heartTick = heartTick + 1
        local c = cfg()
        local p = c.passive
        local rallyEnded = false
        local rallyTicks = Entity.getGlobal("hawkeRallyTicks") or 0
        if rallyTicks > 0 then
            rallyTicks = rallyTicks - 1
            if rallyTicks <= 0 then
                Entity.setGlobal("hawkeRallyTicks", nil)
                rallyEnded = true
            else
                Entity.setGlobal("hawkeRallyTicks", rallyTicks)
                -- 总攻进行中：新参战部队/新复活英雄补挂状态
                refreshRallyBuffs(rallyTicks)
            end
        end
        if rallyEnded then
            removeRallyBuffs()
        end

        local pids = activePidList()
        local anyHawkeAlive = false
        local aliveHawkes = {}

        for ui = 1, #pids do
            local pid = pids[ui]
            if Entity.getHeroSpecWidget(pid) == "hawke" then
                local hk = Hawke.getState(pid)
                local hero = Entity.getHero(pid)
                if hero ~= nil and Bridge.Unit.isAlive(hero) then
                    anyHawkeAlive = true
                    Entity.setGlobal("hawkeOwner", Bridge.Player.owner(hero))
                    local hx, hy = Bridge.Unit.getXY(hero)
                    local hLv = math.max(1, Bridge.Hero.getLevel(hero) or 1)
                    aliveHawkes[#aliveHawkes + 1] = { pid = pid, hero = hero, x = hx, y = hy, lv = hLv }
                    local owner = Bridge.Player.owner(hero)
                    local allies = Bridge.Unit.enumInRange(hx, hy, p.allyRadius, function(u)
                        return u ~= hero
                            and Bridge.Unit.isAlive(u)
                            and not Bridge.Unit.isStructure(u)
                            and not Bridge.Unit.isEnemy(u, owner)
                    end)
                    local allyCount = math.min(p.allyCountCap, #allies)
                    local armorBonus = math.min(p.allyArmorCap, allyCount * p.allyArmorPer)
                    local dmgBonus = math.min(p.allyDmgCap, allyCount * p.allyDmgPer)
                    if hk.armorBonus ~= armorBonus or hk.dmgBonus ~= dmgBonus then
                        AttrManager.setSource(pid, "hawke_frontline", { armor = armorBonus, dmg = dmgBonus })
                        AttrManager.recalc(pid)
                    end
                    hk.allyCount = allyCount
                    hk.armorBonus = armorBonus
                    hk.dmgBonus = dmgBonus

                    -- 钢铁阵线回血光环：每秒为半径内受伤友军回复生命
                    for i = 1, #allies do
                        local a = allies[i]
                        local aMax = Bridge.Unit.getMaxHp(a)
                        if aMax > 0 and Bridge.Unit.getHp(a) < aMax then
                            Bridge.Unit.heal(a, math.max(1, aMax * p.regenPct))
                            if heartTick % 2 == 0 and i <= 6 then
                                Bridge.Effect.onUnit(VFX_HOLY, a, "origin", 0.7)
                            end
                        end
                    end

                    -- 钢铁阵线光环源：霍克身上常驻指挥光环（全军增益的可见表现；死亡由 Buff 引擎自动回收）
                    BuffManager.apply(hero, { key = KEY_PRESENCE, duration = PRESENCE_REFRESH })

                    syncShieldState(hero)
                end
                hk.rallyRemain = Entity.getGlobal("hawkeRallyTicks") or 0
            end
        end

        -- 友军玩家英雄增益（半径内 +护甲 / +攻击）
        for ui = 1, #pids do
            local pid2 = pids[ui]
            if Entity.getHeroSpecWidget(pid2) ~= "hawke" then
                local h2 = Entity.getHero(pid2)
                local bestArmor, bestDmg = 0, 0
                if h2 ~= nil and Bridge.Unit.isAlive(h2) then
                    local x2, y2 = Bridge.Unit.getXY(h2)
                    for i = 1, #aliveHawkes do
                        local hkEntry = aliveHawkes[i]
                        if Bridge.Util.distance(x2, y2, hkEntry.x, hkEntry.y) <= p.allyRadius then
                            bestArmor = math.max(bestArmor, p.heroAuraArmor)
                            bestDmg = math.max(bestDmg, p.heroAuraDmgBase + hkEntry.lv * p.heroAuraDmgPerLv)
                        end
                    end
                end
                local prev = _auraAppliedByPid[pid2]
                if bestArmor > 0 then
                    if prev == nil or prev.armor ~= bestArmor or prev.dmg ~= bestDmg then
                        AttrManager.setSource(pid2, "hawke_aura", { armor = bestArmor, dmg = bestDmg })
                        AttrManager.recalc(pid2)
                        _auraAppliedByPid[pid2] = { armor = bestArmor, dmg = bestDmg }
                    end
                elseif prev ~= nil then
                    AttrManager.removeSource(pid2, "hawke_aura")
                    AttrManager.recalc(pid2)
                    _auraAppliedByPid[pid2] = nil
                end
            end
        end

        local presenceFlipped = (Entity.getGlobal("hawkePresence") == true) ~= anyHawkeAlive
        Entity.setGlobal("hawkePresence", anyHawkeAlive)
        if rallyEnded or presenceFlipped then
            EventBus.emit("ON_ALLY_BUFF_CHANGED", { source = "hawke" })
        end
    end)

    Bridge.Log.info("[Hawke] 铁幕统帅·霍克技能注册完成（A017~A020；被动 A028）")
end

return Hawke
