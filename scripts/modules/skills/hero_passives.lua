---[L3] 六大经典英雄被动机制实现 + 专属微件数据源
---对应物编可见被动技能 A021~A026：
---  solar    (H000 烈阳星术师): 施法叠星炎印记 (1~5层，+6%法爆/+5%法伤/层)，满5层爆发260码火环
---  warlord  (H001 斗神·破军):  损失生命每10% +4%物爆/+5攻击 (上限+32%暴/+40攻)，击杀回4%血
---  gale     (H002 疾风·千刃):  每4次攻击或技能命中斩出220码光刃 (60+等级*12+敏捷*1.6)
---  mountain (Hmkg 山丘之王):   常驻+6甲/+15%最大生命；受击25%触发260码震地反击+减速 (2s ICD)
---  paladin  (Hpal 圣骑士):     每3s治疗自身及600码友军3%生命；HP<30%自动获25%最大生命4s护盾 (30s CD)
---  archmage (Hamg 大法师):     常驻+10%CDR/每秒回2.5%蓝；触发元素反应回12%蓝并4s内+25%法爆伤害

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local Defense = require "modules.defense"
local Equipment = require "modules.equip_system"
local Damage = require "core.damage_pipeline"
local BuffManager = require "core.buff_manager"
local AttrManager = require "core.attr_manager"

---@class HeroPassives
local HeroPassives = {}

local _inited = false
local _galeHits = {} -- pid -> 0..3
local _warlordTiers = {} -- pid -> integer
local _shieldFxByHero = {} -- unit -> effect handle

local function setPassiveHud(pid, title, ratio, text, icon)
    Defense.state.heroSpec = Defense.state.heroSpec or {}
    Defense.state.heroSpec[pid] = Defense.state.heroSpec[pid] or {}
    Defense.state.heroSpec[pid].passive = {
        title = title,
        ratio = math.max(0, math.min(1, ratio or 0)),
        text = text,
        icon = icon,
    }
end

local function passiveKeyOf(pid)
    return Defense.state.heroPassiveKey ~= nil and Defense.state.heroPassiveKey[pid] or nil
end

local function heroOptionOf(pid)
    return Defense.state.heroOptionByPid ~= nil and Defense.state.heroOptionByPid[pid] or nil
end

local function clearPaladinShieldFx(u)
    local fx = _shieldFxByHero[u]
    if fx ~= nil then
        Bridge.Effect.destroy(fx)
        _shieldFxByHero[u] = nil
    end
end

---为非维拉/非霍克英雄初始化固定被动与微件显示（hero_system.createForPlayer 调用）
---@param pid integer
---@param option table|nil
function HeroPassives.setupForPlayer(pid, option)
    local key = option ~= nil and option.passiveKey or passiveKeyOf(pid)
    if key == nil then
        return
    end
    local icon = option ~= nil and option.passiveIcon or [[ReplaceableTextures\PassiveButtons\PASBTNEvasion.blp]]
    local HeroReg = require "modules.hero_system"
    local hero = HeroReg.get(Bridge.Player.get(pid))

    if key == "solar" then
        setPassiveHud(pid, "星炎炽核 0/5", 0, "施法叠层 +6%法爆/+5%法伤，满5层引爆", icon)
    elseif key == "warlord" then
        _warlordTiers[pid] = nil
        setPassiveHud(pid, "破军战意 0层", 0, "低血增伤暴击 (+4%暴/+5攻/10%损血) 击杀+4%血", icon)
    elseif key == "gale" then
        _galeHits[pid] = 0
        setPassiveHud(pid, "疾影连锋 0/4", 0, "第4次命中触发光刃追击 (220码光系AOE)", icon)
    elseif key == "mountain" then
        local baseHp = option ~= nil and option.stats ~= nil and option.stats.maxHp or 1100
        local hpBonus = math.floor(baseHp * 0.15)
        AttrManager.setSource(pid, "passive_mountain", { armor = 6, hp = hpBonus })
        Equipment.applyHeroStats(pid)
        setPassiveHud(pid, "泰山磐石 +6甲", 1, string.format("常驻 +%d生命 +6甲 | 受击25%%震地反击", hpBonus), icon)
    elseif key == "paladin" then
        setPassiveHud(pid, "圣光庇护 就绪", 1, "每3s群疗3%生命 | HP<30%自动25%护盾", icon)
    elseif key == "archmage" then
        AttrManager.setSource(pid, "passive_archmage", { cdr = 10 })
        Equipment.applyHeroStats(pid)
        setPassiveHud(pid, "奥术涌泉 +10%CDR", 1, "每秒回2.5%蓝 | 元素反应+12%蓝/+25%法爆伤", icon)
    end
    local _ = hero
end

---尝试触发山丘之王震地反击
local function tryMountainCounter(hero, pid, sourceUnit)
    if passiveKeyOf(pid) ~= "mountain" or not Bridge.Unit.isAlive(hero) then
        return
    end
    if BuffManager.get(hero, "passive_mtn_icd") ~= nil then
        return
    end
    if math.random(100) > 25 then
        return
    end
    BuffManager.apply(hero, { key = "passive_mtn_icd", duration = 2.0 })
    local lv = math.max(1, Bridge.Hero.getLevel(hero) or 1)
    local strVal = math.max(0, Bridge.Hero.getStr(hero, true) or 0)
    local dmg = 70 + lv * 14 + strVal * 1.8
    local hx, hy = Bridge.Unit.getXY(hero)
    local owner = Bridge.Player.owner(hero)
    local Skills = require "modules.skills"
    Bridge.Effect.timed([[Abilities\Spells\Orc\WarStomp\WarStompCaster.mdx]], hx, hy, 0.9, 1.35, { core = true })
    Bridge.Effect.floatText("磐石反震!", hx, hy, { r = 255, g = 195, b = 90, size = 0.024, z = 55 })
    local targets = Bridge.Unit.enumInRange(hx, hy, 260, function(u)
        return Bridge.Unit.isAlive(u) and not Bridge.Unit.isStructure(u) and Bridge.Unit.isEnemy(u, owner)
    end)
    for i = 1, #targets do
        Damage.fire {
            source = hero, target = targets[i],
            amount = dmg, type = Damage.TYPE_PHYSICAL, isSecondary = true,
        }
        Skills.applySlow(targets[i], 0.25, 2.0)
    end
    if #targets == 0 and sourceUnit ~= nil and Bridge.Unit.isAlive(sourceUnit) then
        Damage.fire {
            source = hero, target = sourceUnit,
            amount = dmg, type = Damage.TYPE_PHYSICAL, isSecondary = true,
        }
    end
end

---初始化全部 6 项常规英雄被动事件
function HeroPassives.init()
    if _inited then
        return
    end
    _inited = true

    -- 1) 烈阳星术师 H000：施法叠层 / 满5层爆发
    EventBus.on("ON_SPELL_CAST", function(ctx)
        local pid = ctx.pid
        if pid == nil or passiveKeyOf(pid) ~= "solar" then
            return
        end
        local hero = ctx.caster
        if not Bridge.Unit.isAlive(hero) then
            return
        end
        local opt = heroOptionOf(pid)
        local icon = opt ~= nil and opt.passiveIcon or nil
        local b = BuffManager.get(hero, "passive_solar_stack")
        local stacks = b ~= nil and (b.data.stacks or 0) or 0

        if stacks >= 5 then
            -- 消费 5 层：引爆 260 码星火
            BuffManager.remove(hero, "passive_solar_stack")
            local lv = math.max(1, Bridge.Hero.getLevel(hero) or 1)
            local intVal = math.max(0, Bridge.Hero.getInt(hero, true) or 0)
            local burst = 120 + lv * 20 + intVal * 2.0
            local tx = ctx.tx
            local ty = ctx.ty
            if tx == nil or ty == nil or (tx == 0 and ty == 0) then
                tx, ty = Bridge.Unit.getXY(hero)
            end
            Bridge.Effect.timed([[Abilities\Spells\Other\Incinerate\FireLordDeathExplode.mdx]], tx, ty, 1.1, 1.6, { core = true })
            Bridge.Effect.timed([[Abilities\Spells\Human\FlameStrike\FlameStrike1.mdx]], tx, ty, 0.9, 1.3, { core = true })
            Bridge.Effect.floatText("星炎爆发 " .. math.floor(burst) .. "!", tx, ty,
                { r = 255, g = 110, b = 45, size = 0.026, z = 60 })
            local owner = Bridge.Player.owner(hero)
            local targets = Bridge.Unit.enumInRange(tx, ty, 260, function(u)
                return Bridge.Unit.isAlive(u) and not Bridge.Unit.isStructure(u) and Bridge.Unit.isEnemy(u, owner)
            end)
            for i = 1, #targets do
                Damage.fire {
                    source = hero, target = targets[i],
                    amount = burst, type = Damage.TYPE_MAGIC, element = "fire", isSecondary = true,
                }
            end
            setPassiveHud(pid, "星炎炽核 0/5 (已爆发)", 0, "施法叠层 +6%法爆/+5%法伤，满5层引爆", icon)
            return
        end

        local nextStacks = stacks + 1
        BuffManager.apply(hero, {
            key = "passive_solar_stack",
            duration = 8.0,
            data = { stacks = nextStacks },
            onAttach = function()
                AttrManager.setSource(pid, "passive_solar", { spellCrit = nextStacks * 6 })
                Equipment.applyHeroStats(pid)
            end,
            onRefresh = function(h)
                h.data.stacks = nextStacks
                AttrManager.setSource(pid, "passive_solar", { spellCrit = nextStacks * 6 })
                Equipment.applyHeroStats(pid)
            end,
            onDetach = function()
                AttrManager.removeSource(pid, "passive_solar")
                Equipment.applyHeroStats(pid)
                if passiveKeyOf(pid) == "solar" then
                    setPassiveHud(pid, "星炎炽核 0/5", 0, "施法叠层 +6%法爆/+5%法伤，满5层引爆", icon)
                end
            end,
        })
        setPassiveHud(pid,
            nextStacks >= 5 and "星炎炽核 5/5 [满层就绪!]" or string.format("星炎炽核 %d/5", nextStacks),
            nextStacks / 5,
            string.format("当前 +%d%%法爆 / +%d%%技能伤%s", nextStacks * 6, nextStacks * 5, nextStacks >= 5 and " (下次施法引爆)" or ""),
            icon)
    end)

    -- 伤害前置放大：烈阳星术师印记 +5%/层；圣骑士自动盾拦截 Damage.fire
    EventBus.on("ON_DAMAGE_PRE", function(ctx)
        if not ctx.isSecondary then
            local srcPid = ctx.source ~= nil and Equipment.getHeroPid(ctx.source) or nil
            if srcPid ~= nil and passiveKeyOf(srcPid) == "solar" and ctx.damageType == Damage.TYPE_MAGIC then
                local b = BuffManager.get(ctx.source, "passive_solar_stack")
                local stacks = b ~= nil and (b.data.stacks or 0) or 0
                if stacks > 0 then
                    ctx.amount = ctx.amount * (1 + stacks * 0.05)
                end
            end
        end
        local shield = ctx.target ~= nil and BuffManager.get(ctx.target, "passive_pal_shield") or nil
        if shield ~= nil and not ctx.isSecondary and (ctx.amount or 0) > 0 then
            local remain = shield.data.remain - ctx.amount
            if remain >= 0 then
                shield.data.remain = remain
                ctx.cancel = true
                ctx.amount = 0
            else
                ctx.amount = -remain
                shield.data.remain = 0
                BuffManager.remove(ctx.target, "passive_pal_shield")
            end
        end
    end)

    -- 原生普攻受击：圣骑士护盾 + 山丘之王反击
    EventBus.on("ON_HERO_ATTACK_DAMAGED", function(ctx)
        local hero = ctx.target
        if hero == nil then
            return
        end
        local pid = Equipment.getHeroPid(hero)
        if pid == nil then
            return
        end
        local shield = BuffManager.get(hero, "passive_pal_shield")
        if shield ~= nil and (ctx.amount or 0) > 0 then
            local absorb = math.min(shield.data.remain, ctx.amount)
            shield.data.remain = shield.data.remain - absorb
            ctx.absorbed = (ctx.absorbed or 0) + absorb
            if shield.data.remain <= 0 then
                BuffManager.remove(hero, "passive_pal_shield")
            end
        end
        tryMountainCounter(hero, pid, ctx.source)
    end)

    -- 2) 疾风·千刃每4次命中斩击（普攻命中 + 技能命中）
    ---@param source unit
    ---@param target unit
    local function addGaleHit(source, target)
        local srcPid = source ~= nil and Equipment.getHeroPid(source) or nil
        if srcPid == nil or passiveKeyOf(srcPid) ~= "gale"
            or not Bridge.Unit.isAlive(source) or target == nil
            or not Bridge.Unit.isAlive(target) then
            return
        end
        local hits = (_galeHits[srcPid] or 0) + 1
        local opt = heroOptionOf(srcPid)
        local icon = opt ~= nil and opt.passiveIcon or nil
        if hits >= 4 then
            _galeHits[srcPid] = 0
            local lv = math.max(1, Bridge.Hero.getLevel(source) or 1)
            local agiVal = math.max(0, Bridge.Hero.getAgi(source, true) or 0)
            local dmg = 60 + lv * 12 + agiVal * 1.6
            local tx, ty = Bridge.Unit.getXY(target)
            local owner = Bridge.Player.owner(source)
            Bridge.Effect.timed([[Abilities\Spells\Orc\Shockwave\ShockwaveMissile.mdx]], tx, ty, 0.45,
                { scale = 1.0, yawDeg = math.random(0, 359) }, { core = true })
            Bridge.Effect.timed([[Abilities\Spells\Human\HolyBolt\HolyBoltSpecialArt.mdx]], tx, ty, 0.7, 1.2, { core = true })
            Bridge.Effect.floatText("风刃追击 " .. math.floor(dmg) .. "!", tx, ty,
                { r = 170, g = 240, b = 255, size = 0.022, z = 55 })
            local targets = Bridge.Unit.enumInRange(tx, ty, 220, function(u)
                return Bridge.Unit.isAlive(u) and not Bridge.Unit.isStructure(u) and Bridge.Unit.isEnemy(u, owner)
            end)
            for i = 1, #targets do
                Damage.fire {
                    source = source, target = targets[i],
                    amount = dmg, type = Damage.TYPE_MAGIC, element = "light", isSecondary = true,
                }
            end
            setPassiveHud(srcPid, "疾影连锋 0/4 (触发!)", 0, "第4次命中触发光刃追击 (220码光系AOE)", icon)
        else
            _galeHits[srcPid] = hits
            setPassiveHud(srcPid, string.format("疾影连锋 %d/4", hits), hits / 4, "再命中 " .. (4 - hits) .. " 次斩出光刃", icon)
        end
    end

    -- 原生普攻命中（引擎自动攻击无法进入 Damage.fire，单独计数）
    EventBus.on("ON_HERO_ATTACK_HIT", function(ctx)
        addGaleHit(ctx.source, ctx.target)
    end)

    -- 技能/框架伤害命中（排除派生伤害与普攻派生伤害，避免同一次挥砍重复计数）
    EventBus.on("ON_DAMAGE_POST", function(ctx)
        if ctx.isSecondary or ctx.fromNativeAttack then
            return
        end
        addGaleHit(ctx.source, ctx.target)

        local tgtPid = ctx.target ~= nil and Equipment.getHeroPid(ctx.target) or nil
        if tgtPid ~= nil then
            tryMountainCounter(ctx.target, tgtPid, ctx.source)
        end
    end)

    -- 3) 斗神击杀回复 4% 最大生命
    EventBus.on("ON_UNIT_KILL", function(ctx)
        if ctx.killer == nil then
            return
        end
        local pid = Equipment.getHeroPid(ctx.killer)
        if pid == nil or passiveKeyOf(pid) ~= "warlord" or not Bridge.Unit.isAlive(ctx.killer) then
            return
        end
        local heal = math.max(1, Bridge.Unit.getMaxHp(ctx.killer) * 0.04)
        Bridge.Unit.heal(ctx.killer, heal)
        Bridge.Effect.onUnit([[Abilities\Spells\Human\InnerFire\InnerFireTarget.mdl]], ctx.killer, "origin", 0.7)
    end)

    -- 4) 大法师元素反应回蓝 + 4s 法爆伤加成
    EventBus.on("ON_ELEMENT_REACT", function()
        local HeroReg = require "modules.hero_system"
        for pid = 0, 3 do
            if passiveKeyOf(pid) == "archmage" then
                local hero = HeroReg.get(Bridge.Player.get(pid))
                if hero ~= nil and Bridge.Unit.isAlive(hero) then
                    local maxMp = Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MAX_MANA) or 0
                    local curMp = Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MANA) or 0
                    Bridge.Unit.setState(hero, Bridge.CONST.UNIT_STATE_MANA, math.min(maxMp, curMp + maxMp * 0.12))
                    local hx, hy = Bridge.Unit.getXY(hero)
                    Bridge.Effect.onUnit([[Abilities\Spells\Human\Brilliance\Brilliance.mdl]], hero, "origin", 0.9)
                    Bridge.Effect.floatText("奥术涌泉 +" .. math.floor(maxMp * 0.12) .. "蓝", hx, hy,
                        { r = 110, g = 210, b = 255, size = 0.020, z = 55 })
                    local opt = heroOptionOf(pid)
                    local icon = opt ~= nil and opt.passiveIcon or nil
                    BuffManager.apply(hero, {
                        key = "passive_archmage_react",
                        duration = 4.0,
                        onAttach = function()
                            AttrManager.setSource(pid, "passive_archmage_react", { spellCritDmg = 25 })
                            Equipment.applyHeroStats(pid)
                        end,
                        onDetach = function()
                            AttrManager.removeSource(pid, "passive_archmage_react")
                            Equipment.applyHeroStats(pid)
                        end,
                    })
                    setPassiveHud(pid, "奥术涌泉 +25%法爆伤", 1, "反应增益激活中 (4s) | 常驻+10%CDR", icon)
                end
            end
        end
    end)

    -- 5) 1 秒周期被动心跳：斗神低血狂战 / 圣骑士群疗+低血盾 / 大法师回蓝
    local tickSec = 0
    Bridge.Timer.every(1.0, function()
        if Defense.state.isGameOver then
            return false
        end
        tickSec = tickSec + 1
        local HeroReg = require "modules.hero_system"
        for pid = 0, 3 do
            local key = passiveKeyOf(pid)
            if key ~= nil and key ~= "vela" and key ~= "hawke" then
                local hero = HeroReg.get(Bridge.Player.get(pid))
                local opt = heroOptionOf(pid)
                local icon = opt ~= nil and opt.passiveIcon or nil
                if hero ~= nil and Bridge.Unit.isAlive(hero) then
                    if key == "warlord" then
                        local hp = Bridge.Unit.getHp(hero)
                        local maxHp = math.max(1, Bridge.Unit.getMaxHp(hero))
                        local missingPct = math.max(0, math.floor((1 - hp / maxHp) * 100))
                        local tiers = math.min(8, math.floor(missingPct / 10))
                        if _warlordTiers[pid] ~= tiers then
                            _warlordTiers[pid] = tiers
                            AttrManager.setSource(pid, "passive_warlord", { crit = tiers * 4, dmg = tiers * 5 })
                            Equipment.applyHeroStats(pid)
                        end
                        -- 战意层数 > 0：身上常驻战意燃烧（状态栏图标 + 特效）；回到 0 层立即消失
                        if tiers > 0 then
                            BuffManager.apply(hero, { key = "passive_warlord_tier", duration = 2.0 })
                        elseif BuffManager.get(hero, "passive_warlord_tier") ~= nil then
                            BuffManager.remove(hero, "passive_warlord_tier")
                        end
                        setPassiveHud(pid, string.format("破军战意 %d层", tiers), tiers / 8,
                            string.format("+%d%%暴击 +%d攻击 | 击杀回4%%生命", tiers * 4, tiers * 5), icon)
                    elseif key == "paladin" then
                        local hp = Bridge.Unit.getHp(hero)
                        local maxHp = math.max(1, Bridge.Unit.getMaxHp(hero))
                        if tickSec % 3 == 0 then
                            local hx, hy = Bridge.Unit.getXY(hero)
                            local owner = Bridge.Player.owner(hero)
                            local allies = Bridge.Unit.enumInRange(hx, hy, 600, function(u)
                                return Bridge.Unit.isAlive(u) and not Bridge.Unit.isStructure(u) and not Bridge.Unit.isEnemy(u, owner)
                            end)
                            for i = 1, #allies do
                                local a = allies[i]
                                local aMax = Bridge.Unit.getMaxHp(a)
                                if Bridge.Unit.getHp(a) < aMax then
                                    Bridge.Unit.heal(a, math.max(1, aMax * 0.03))
                                    if i <= 4 then
                                        Bridge.Effect.onUnit([[Abilities\Spells\Human\HolyBolt\HolyBoltSpecialArt.mdx]], a, "origin", 0.7)
                                    end
                                end
                            end
                        end
                        if hp / maxHp < 0.30 and BuffManager.get(hero, "passive_pal_gate") == nil then
                            BuffManager.apply(hero, { key = "passive_pal_gate", duration = 30.0 })
                            local shVal = math.floor(maxHp * 0.25)
                            BuffManager.apply(hero, {
                                key = "passive_pal_shield",
                                duration = 4.0,
                                data = { remain = shVal },
                                onAttach = function(h)
                                    clearPaladinShieldFx(h.target)
                                    _shieldFxByHero[h.target] = Bridge.Effect.attach([[Abilities\Spells\Human\DivineShield\DivineShieldTarget.mdx]], h.target, "origin")
                                    local hx, hy = Bridge.Unit.getXY(h.target)
                                    Bridge.Effect.floatText("圣光护盾 +" .. shVal, hx, hy, { r = 255, g = 235, b = 120, size = 0.025, z = 60 })
                                end,
                                onDetach = function(h)
                                    clearPaladinShieldFx(h.target)
                                end,
                            })
                        end
                        local sh = BuffManager.get(hero, "passive_pal_shield")
                        if sh ~= nil then
                            setPassiveHud(pid, "圣光护盾 " .. math.floor(sh.data.remain), 1, "低血圣盾吸收中 | 每3s群疗3%", icon)
                        else
                            local cd = BuffManager.get(hero, "passive_pal_gate") ~= nil
                            setPassiveHud(pid, cd and "圣光庇护 (盾冷却中)" or "圣光庇护 圣盾就绪", cd and 0.4 or 1,
                                "每3s治疗周围友军3%生命 | HP<30%自动护盾", icon)
                        end
                    elseif key == "archmage" then
                        local maxMp = Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MAX_MANA) or 0
                        local curMp = Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MANA) or 0
                        if curMp < maxMp then
                            Bridge.Unit.setState(hero, Bridge.CONST.UNIT_STATE_MANA, math.min(maxMp, curMp + maxMp * 0.025))
                        end
                        local react = BuffManager.get(hero, "passive_archmage_react") ~= nil
                        setPassiveHud(pid, react and "奥术涌泉 +25%法爆伤" or "奥术涌泉 +10%CDR", 1,
                            string.format("每秒+%.0f蓝 | 反应回12%%蓝并增法爆伤", maxMp * 0.025), icon)
                    end
                end
            end
        end
    end)

    Bridge.Log.info("[HeroPassives] 6 名经典英雄被动机制初始化完成（A021~A026）")
end

return HeroPassives
