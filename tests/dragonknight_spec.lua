-- 炽焰龙裔·赤龙骑士（H005 / H006）回归测试：DK1–DK6 全正反例、双形态切换与边界清理
package.path = "scripts/?.lua;scripts/?/init.lua;" .. package.path

local passed, failed = 0, 0
local function spec(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print("OK   " .. name)
    else
        failed = failed + 1
        print("FAIL " .. name .. "\n  " .. tostring(err))
    end
end

local function eq(a, b, msg)
    if a ~= b then
        error(string.format("%s: expected %s, got %s", msg or "mismatch", tostring(b), tostring(a)), 2)
    end
end

local function assertTrue(cond, msg)
    if not cond then
        error(msg or "expected true", 2)
    end
end

local function approx(a, b, eps, msg)
    if math.abs((a or 0) - (b or 0)) > (eps or 1e-4) then
        error(string.format("%s: expected ~%s, got %s", msg or "approx mismatch", tostring(b), tostring(a)), 2)
    end
end

local function noop() end

local function makeWorld(opts)
    local w = {
        now = 0,
        nextHandle = 100,
        units = {},
        timers = {},
        hits = {},
        slows = {},
        fx = {},
        sounds = {},
        msgs = {},
        coolCalls = {},
        artCalls = {},
        permanentCalls = {},
        attrSources = {},
        applyCalls = 0,
        spellHandlers = {},
        anySpellHandlers = {},
        deathHandlers = {},
        eventListeners = {},
        buffs = {},
        state = {
            currentWave = 1,
            isGameOver = false,
            heroSpecWidget = { [0] = "dragonknight" },
            heroPassiveKey = { [0] = "dragonknight" },
            heroSpec = {},
        },
        matchOver = false,
        cdr = 0,
    }

    local function dist(x1, y1, x2, y2)
        return math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    end

    local function createUnit(owner, typeId, x, y, hp, mana, maxMana, intVal)
        w.nextHandle = w.nextHandle + 1
        local u = {
            handle = w.nextHandle,
            owner = owner,
            typeId = typeId,
            x = x or 0,
            y = y or 0,
            hp = hp or 1000,
            maxHp = hp or 1000,
            mana = mana or 440,
            maxMana = maxMana or 440,
            level = 5,
            int = intVal or 40,
            str = 24,
            moveSpeed = 305,
            facing = 0,
            isHero = (owner == 0 and (typeId == "H005" or typeId == "H006")),
            isBoss = false,
            structure = false,
            abilities = {},
        }
        if typeId == "H005" then
            u.abilities = { A029 = 1, A030 = 1, A031 = 1, A032 = 1, A033 = 1, A034 = 1 }
        elseif typeId == "H006" then
            u.abilities = { A035 = 1, A036 = 1, A037 = 1, A038 = 1, A033 = 1, A034 = 1 }
        end
        w.units[#w.units + 1] = u
        return u
    end
    w.createUnit = createUnit

    local function addTimer(dt, repeatFlag, fn)
        local t = { dt = dt, due = w.now + dt, repeatFlag = repeatFlag, fn = fn, active = true }
        function t.cancel() t.active = false end
        w.timers[#w.timers + 1] = t
        return t
    end

    function w.advance(sec)
        local target = w.now + sec
        while true do
            local best = nil
            for i = 1, #w.timers do
                local t = w.timers[i]
                if t.active and t.due <= target + 1e-9 then
                    if best == nil or t.due < best.due then
                        best = t
                    end
                end
            end
            if best == nil then break end
            w.now = best.due
            if best.repeatFlag then
                best.due = w.now + best.dt
                if best.fn() == false then
                    best.active = false
                end
            else
                best.active = false
                best.fn()
            end
        end
        w.now = target
    end

    local EventBus = {
        on = function(name, fn)
            w.eventListeners[name] = w.eventListeners[name] or {}
            local list = w.eventListeners[name]
            list[#list + 1] = fn
            return function()
                for i = 1, #list do
                    if list[i] == fn then list[i] = nil end
                end
            end
        end,
        emit = function(name, ctx)
            local list = w.eventListeners[name]
            if list == nil then return end
            for i = 1, #list do
                if list[i] ~= nil then list[i](ctx) end
            end
        end,
    }

    local BuffManager = {
        apply = function(u, opts)
            w.buffs[u] = w.buffs[u] or {}
            local old = w.buffs[u][opts.key]
            local h = { target = u, key = opts.key, def = opts, data = opts.data or {}, onDetach = opts.onDetach }
            if old ~= nil then
                if old.timer then old.timer.cancel() end
                if old.tickTimer then old.tickTimer.cancel() end
                h.data = old.data
                if opts.onRefresh then opts.onRefresh(h) end
            else
                if opts.onAttach then opts.onAttach(h) end
            end
            h.timer = addTimer(opts.duration or 1, false, function()
                if h.tickTimer then h.tickTimer.cancel() end
                if w.buffs[u] and w.buffs[u][opts.key] == h then
                    w.buffs[u][opts.key] = nil
                    if h.onDetach then h.onDetach(h) end
                end
            end)
            if opts.tickInterval ~= nil and opts.tickInterval > 0 and opts.onTick ~= nil then
                h.tickTimer = addTimer(opts.tickInterval, true, function()
                    if not (w.buffs[u] and w.buffs[u][opts.key] == h) then
                        return false
                    end
                    return opts.onTick(h)
                end)
            end
            w.buffs[u][opts.key] = h
            return h
        end,
        remove = function(u, key)
            local h = w.buffs[u] and w.buffs[u][key] or nil
            if h ~= nil then
                if h.timer then h.timer.cancel() end
                if h.tickTimer then h.tickTimer.cancel() end
                w.buffs[u][key] = nil
                if h.onDetach then h.onDetach(h) end
            end
        end,
        get = function(u, key)
            return w.buffs[u] and w.buffs[u][key] or nil
        end,
    }

    local function toId(id)
        if type(id) == "string" then
            local a, b, c, d = id:byte(1, 4)
            return ((a * 256 + b) * 256 + c) * 256 + d
        end
        return id
    end
    local function toStr(id)
        if type(id) == "string" then return id end
        local d = id % 256; id = math.floor(id / 256)
        local c = id % 256; id = math.floor(id / 256)
        local b = id % 256; id = math.floor(id / 256)
        return string.char(id, b, c, d)
    end

    local RealUtil = require "xg.util"

    local Bridge = {
        CONST = {
            UNIT_STATE_MANA = 2,
            UNIT_STATE_MAX_MANA = 3,
        },
        now = function() return w.now end,
        Util = RealUtil,
        Log = { info = noop, warn = noop, error = noop },
        Player = {
            owner = function(u) return u and u.owner or 0 end,
            idOf = function(p) return p or 0 end,
            get = function(pid) return pid end,
            activeUsers = function() return { 0 } end,
            msg = function(_, msg) w.msgs[#w.msgs + 1] = msg end,
        },
        Unit = {
            isAlive = function(u) return u ~= nil and u ~= 0 and u.hp > 0 end,
            isStructure = function(u) return u ~= nil and u.structure == true end,
            isHero = function(u) return u ~= nil and u.isHero == true end,
            isEnemy = function(u, p) return u ~= nil and u.owner ~= p end,
            typeId = function(u) return u and toId(u.typeId) or 0 end,
            handleId = function(u) return u and u.handle or 0 end,
            getXY = function(u) return u.x, u.y end,
            setXY = function(u, x, y) u.x, u.y = x, y end,
            getHp = function(u) return u and u.hp or 0 end,
            getMaxHp = function(u) return u and u.maxHp or 0 end,
            setHp = function(u, v) if u then u.hp = math.max(0, math.min(u.maxHp, v)) end end,
            getState = function(u, st)
                if u == nil then return 0 end
                if st == 2 then return u.mana end
                if st == 3 then return u.maxMana end
                return 0
            end,
            setState = function(u, st, v)
                if u == nil then return end
                if st == 2 then u.mana = math.max(0, math.min(u.maxMana, v)) end
                if st == 3 then u.maxMana = math.max(0, v) end
            end,
            setMoveSpeed = function(u, spd) if u then u.moveSpeed = spd end end,
            getMoveSpeed = function(u) return u and u.moveSpeed or 300 end,
            setFacing = function(u, deg) if u then u.facing = deg end end,
            getAbilityLevel = function(u, id)
                if u == nil then return 0 end
                return u.abilities[toStr(id)] or 0
            end,
            addAbility = function(u, id, lv)
                if u ~= nil then u.abilities[toStr(id)] = lv or 1 end
            end,
            removeAbility = function(u, id)
                if u ~= nil then u.abilities[toStr(id)] = nil end
            end,
            makeAbilityPermanent = function(u, id)
                w.permanentCalls[#w.permanentCalls + 1] = { u = u, id = toStr(id) }
            end,
            morphViaReverseBearForm = function(u, morphId)
                local ms = toStr(morphId)
                if ms == "A039" then
                    u.typeId = "H006"
                    return true
                elseif ms == "A040" then
                    u.typeId = "H005"
                    return true
                end
                return false
            end,
            enumInRange = function(x, y, radius, filterFn)
                local out = {}
                for i = 1, #w.units do
                    local u = w.units[i]
                    if dist(x, y, u.x, u.y) <= radius and (filterFn == nil or filterFn(u)) then
                        out[#out + 1] = u
                    end
                end
                return out
            end,
        },
        Hero = {
            getLevel = function(u) return u and u.level or 1 end,
            getInt = function(u) return u and u.int or 0 end,
            getStr = function(u) return u and u.str or 0 end,
        },
        Timer = {
            after = function(dt, fn) return addTimer(dt, false, fn) end,
            every = function(dt, fn) return addTimer(dt, true, fn) end,
        },
        Effect = {
            YAW_OFFSET_DEG = 0,
            timed = function(model, x, y, dur, optsScale)
                local fx = { kind = "timed", model = model, x = x, y = y, dur = dur, opts = optsScale, destroyed = false }
                w.fx[#w.fx + 1] = fx
                return fx
            end,
            attach = function(model, u, pt)
                local fx = { kind = "attach", model = model, unit = u, pt = pt, destroyed = false }
                w.fx[#w.fx + 1] = fx
                return fx
            end,
            destroy = function(fx) if fx then fx.destroyed = true end end,
            floatText = noop,
        },
        PlaySoundAt = function(path, x, y) w.sounds[#w.sounds + 1] = { path = path, x = x, y = y } end,
        setAbilityTip = noop,
        setAbilityUberTip = noop,
        setAbilityArt = function(u, id, path)
            w.artCalls[#w.artCalls + 1] = { u = u, id = toStr(id), path = path }
        end,
        setAbilityCooldown = function(u, id, cool, maxCool)
            w.coolCalls[#w.coolCalls + 1] = { u = u, id = toStr(id), cool = cool, maxCool = maxCool }
        end,
        Event = {
            onSpellEffect = function(idOrNil, fn)
                if idOrNil == nil then
                    w.anySpellHandlers[#w.anySpellHandlers + 1] = fn
                    return
                end
                local k = toStr(idOrNil)
                w.spellHandlers[k] = w.spellHandlers[k] or {}
                w.spellHandlers[k][#w.spellHandlers[k] + 1] = fn
            end,
            onUnitDeath = function(fn)
                w.deathHandlers[#w.deathHandlers + 1] = fn
            end,
        },
    }

    local AttrManager = {
        setSource = function(pid, key, tbl)
            w.attrSources[pid] = w.attrSources[pid] or {}
            w.attrSources[pid][key] = tbl
        end,
        removeSource = function(pid, key)
            if w.attrSources[pid] then
                w.attrSources[pid][key] = nil
            end
        end,
        recalc = function() w.applyCalls = w.applyCalls + 1 end,
    }

    local Equipment = {
        getHeroPid = function(u) return u and u.isHero and u.owner or nil end,
        applyHeroStats = function() w.applyCalls = w.applyCalls + 1 end,
    }

    local Damage = {
        TYPE_MAGIC = "magic",
        TYPE_PHYSICAL = "physical",
        fire = function(opts)
            if w.matchOver or opts.target == nil or opts.target.hp <= 0 then
                return 0
            end
            local ctx = {
                source = opts.source,
                target = opts.target,
                amount = opts.amount,
                damageType = opts.type or "magic",
                element = opts.element,
                isSecondary = opts.isSecondary == true,
                cancel = false,
            }
            EventBus.emit("ON_DAMAGE_PRE", ctx)
            if ctx.cancel or ctx.amount <= 0 then
                return 0
            end
            w.hits[#w.hits + 1] = {
                source = opts.source,
                target = opts.target,
                amount = ctx.amount,
                element = opts.element,
                isSecondary = ctx.isSecondary,
                t = w.now,
            }
            opts.target.hp = math.max(0, opts.target.hp - ctx.amount)
            return ctx.amount
        end,
    }

    local Skills = {
        applySlow = function(target, ratio, dur)
            w.slows[#w.slows + 1] = { target = target, ratio = ratio, dur = dur }
        end,
    }

    local Match = { isOver = function() return w.matchOver or w.state.isGameOver end }
    local CdrManager = { getHeroCdr = function() return w.cdr end, cancelUnitPlans = noop }
    local _entityTags = {}
    local Entity = {
        register = function(u, opts)
            _entityTags[u] = (opts and opts.tags) or {}
        end,
        hasTag = function(u, tag)
            return _entityTags[u] ~= nil and _entityTags[u][tag] == true
        end,
        getHeroPid = function(u) return u and u.owner or nil end,
        getHero = function(pid)
            for i = 1, #w.units do
                local u = w.units[i]
                if u.isHero and u.owner == pid then return u end
            end
            return nil
        end,
        getHeroSpecWidget = function(pid) return w.state.heroSpecWidget and w.state.heroSpecWidget[pid] or nil end,
        getHeroPassiveKey = function(pid) return w.state.heroPassiveKey and w.state.heroPassiveKey[pid] or nil end,
        ensureHeroSpec = function(pid, key, defaults)
            w.state.heroSpec[pid] = w.state.heroSpec[pid] or {}
            if w.state.heroSpec[pid][key] == nil then
                local copy = {}
                for k, v in pairs(defaults or {}) do copy[k] = v end
                w.state.heroSpec[pid][key] = copy
            end
            return w.state.heroSpec[pid][key]
        end,
    }
    w.Entity = Entity

    for _, mod in ipairs({
        "bridge.engine_bridge",
        "core.event_bus",
        "core.match_state",
        "core.entity",
        "core.damage_pipeline",
        "core.buff_manager",
        "core.attr_manager",
        "core.cdr_manager",
        "modules.defense",
        "modules.equip_system",
        "modules.hero_system",
        "modules.skills",
        "modules.skills.hero_dragonknight",
    }) do
        package.loaded[mod] = nil
    end

    package.loaded["bridge.engine_bridge"] = Bridge
    package.loaded["core.event_bus"] = EventBus
    package.loaded["core.match_state"] = Match
    package.loaded["core.entity"] = Entity
    package.loaded["core.damage_pipeline"] = Damage
    package.loaded["core.buff_manager"] = BuffManager
    package.loaded["core.attr_manager"] = AttrManager
    if opts and opts.useRealCdr then
        local RealCdr = require("core.cdr_manager")
        RealCdr.bind(function() return { cdr = w.cdr } end, function(u) return u and u.owner or nil end)
        RealCdr.init()
        w.RealCdr = RealCdr
    else
        package.loaded["core.cdr_manager"] = CdrManager
    end
    package.loaded["modules.skills"] = Skills

    local DK = require("modules.skills.hero_dragonknight")
    DK.init()

    function w.castSpell(idStr, caster, tx, ty, targetUnit)
        for i = 1, #w.anySpellHandlers do
            w.anySpellHandlers[i](caster, toId(idStr), tx, ty, targetUnit)
        end
        local list = w.spellHandlers[idStr]
        if list ~= nil then
            for i = 1, #list do
                list[i](caster, toId(idStr), tx, ty, targetUnit)
            end
        end
    end

    function w.killHero(u)
        u.hp = 0
        for i = 1, #w.deathHandlers do
            w.deathHandlers[i](u, nil)
        end
    end

    function w.emit(name, ctx)
        EventBus.emit(name, ctx)
    end

    w.DK = DK
    w.BuffManager = BuffManager
    return w
end

-- ------------------------------------------------------------------
-- DK1: >=50% 法力变身、高速耗蓝归零强退、<50% 拒变、手动按 D 提前退出、死亡/局终清理
-- ------------------------------------------------------------------
spec("DK1: mana < 50% blocks transform and resets D cooldown without morphing", function()
    local w = makeWorld()
    local hero = w.createUnit(0, "H005", 0, 0, 1000, 200, 440, 30) -- 45.4%
    w.DK.setupForPlayer(0, hero)

    w.castSpell("A033", hero)
    eq(hero.typeId, "H005", "should remain human H005")
    eq(w.DK.getState(0).isDragon, false, "state should stay human")
    assertTrue(hero.abilities.A029 == 1 and hero.abilities.A035 == nil, "human skills kept")
    assertTrue(#w.coolCalls >= 1 and w.coolCalls[#w.coolCalls].cool == 0, "D cooldown cleared on reject")
end)

spec("DK1: mana >= 50% morphs to H006 red dragon, swaps skills, drains mana to 0 and reverts", function()
    local w = makeWorld()
    local hero = w.createUnit(0, "H005", 0, 0, 1000, 240, 440, 30) -- 54.5%
    local creep = w.createUnit(1, "h001", 120, 0, 2000)
    w.DK.setupForPlayer(0, hero)

    w.castSpell("A033", hero)
    eq(hero.typeId, "H006", "morphed to dragon H006")
    eq(w.DK.getState(0).isDragon, true, "state isDragon=true")
    assertTrue(hero.abilities.A035 == 1 and hero.abilities.A029 == nil, "dragon skills active")
    assertTrue(creep.x > 120, "transform burst pushed ordinary creep")
    assertTrue(#w.hits == 1, "transform burst hit nearby creep")

    -- 每秒扣 440*0.055 + 12 = 36.2；240 蓝约 6.63s 耗尽
    w.advance(7.0)
    eq(hero.typeId, "H005", "mana depleted forced revert to H005")
    eq(w.DK.getState(0).isDragon, false, "state reverted to human")
    eq(hero.mana, 0, "mana at 0 after forced revert")
    assertTrue(hero.abilities.A029 == 1 and hero.abilities.A035 == nil, "human skills restored")
end)

spec("DK1: manual revert by pressing D preserves remaining mana and cleans dragon form", function()
    local w = makeWorld()
    local hero = w.createUnit(0, "H005", 0, 0, 1000, 440, 440, 30)
    w.DK.setupForPlayer(0, hero)

    w.castSpell("A033", hero)
    w.advance(2.0)
    local manaBeforeRevert = hero.mana
    assertTrue(manaBeforeRevert > 200, "still has >200 mana after 2s")

    w.castSpell("A033", hero)
    eq(hero.typeId, "H005", "reverted manually to H005")
    approx(hero.mana, manaBeforeRevert, 0.5, "manual revert keeps remaining mana")
    eq(w.BuffManager.get(hero, "dragon_form"), nil, "dragon_form buff cleared")
end)

spec("DK1: death and game over stop drain timer and revert form safely", function()
    local w = makeWorld()
    local hero = w.createUnit(0, "H005", 0, 0, 1000, 440, 440, 30)
    w.DK.setupForPlayer(0, hero)
    w.castSpell("A033", hero)
    eq(hero.typeId, "H006", "entered dragon form")

    w.killHero(hero)
    eq(hero.typeId, "H005", "death forces revert to H005")
    local manaAfterDeath = hero.mana
    w.advance(3.0)
    eq(hero.mana, manaAfterDeath, "drain timer stopped after death")

    -- 复活并再次开龙后触发局终
    hero.hp = 1000
    hero.mana = 440
    w.DK.setupForPlayer(0, hero)
    w.castSpell("A033", hero)
    w.state.isGameOver = true
    w.matchOver = true
    w.advance(1.0)
    eq(hero.typeId, "H005", "game over forces revert to H005")
end)

-- ------------------------------------------------------------------
-- DK2: 被动 龙血熔炉（人形态回蓝叠层 / 龙形态停回蓝+溅射+满蓝增伤）
-- ------------------------------------------------------------------
spec("DK2: human attacks/kills restore mana and stack furnace; dragon attacks splash without gaining mana", function()
    local w = makeWorld()
    local hero = w.createUnit(0, "H005", 0, 0, 1000, 100, 400, 30)
    local e1 = w.createUnit(1, "h001", 90, 0, 2000)
    local e2 = w.createUnit(1, "h001", 150, 0, 2000)
    w.DK.setupForPlayer(0, hero)

    w.emit("ON_HERO_ATTACK_HIT", { source = hero, target = e1, amount = 50 })
    -- 400 * 0.035 + 6 = 20 -> 120
    approx(hero.mana, 120, 0.1, "human attack restores mana")
    eq(w.DK.getState(0).furnaceStacks, 1, "furnace stacked to 1")
    eq(w.attrSources[0].dk_furnace.int, 4, "AttrManager furnace int source")

    w.emit("ON_UNIT_KILL", { killer = hero, victim = e2 })
    -- 400 * 0.06 = 24 -> 144
    approx(hero.mana, 144, 0.1, "human kill restores 6% mana")
    eq(w.DK.getState(0).furnaceStacks, 2, "furnace stacked to 2")

    -- 补满蓝化龙：普攻不回蓝，改为 180 码 isSecondary 溅射
    hero.mana = 400
    w.castSpell("A033", hero)
    w.hits = {}
    local manaBefore = hero.mana
    w.emit("ON_HERO_ATTACK_HIT", { source = hero, target = e1, amount = 50 })
    eq(hero.mana, manaBefore, "dragon attack must NOT restore mana")
    eq(#w.hits, 2, "dragon attack splashed to e1 and e2 within 180")
    assertTrue(w.hits[1].isSecondary and w.hits[2].isSecondary, "dragon splash marked isSecondary")
end)

-- ------------------------------------------------------------------
-- DK3: Q 断龙刺(单体) <-> 炽焰吐息(群体) + 破甲引爆 + 跨形态继承冷却
-- ------------------------------------------------------------------
spec("DK3: human Q single target + sunder + mana gain; dragon Q AoE corridor + detonates sunder + carries cooldown", function()
    local w = makeWorld()
    local hero = w.createUnit(0, "H005", 0, 0, 1000, 180, 400, 40)
    local t1 = w.createUnit(1, "h001", 160, 0, 3000)
    local t2 = w.createUnit(1, "h001", 420, 60, 3000)
    local out = w.createUnit(1, "h001", 420, 300, 3000) -- 半宽 185 之外
    w.DK.setupForPlayer(0, hero)

    -- 负例：对超距目标不空回蓝且重置 A029 冷却
    local farTarget = w.createUnit(1, "h001", 900, 0, 3000)
    w.coolCalls = {}
    w.castSpell("A029", hero, 900, 0, farTarget)
    eq(#w.hits, 0, "out-of-range human Q deals no damage")
    eq(hero.mana, 180, "out-of-range human Q does not gain mana")
    local qReset = false
    for i = 1, #w.coolCalls do
        if w.coolCalls[i].id == "A029" and w.coolCalls[i].cool == 0 then
            qReset = true
        end
    end
    assertTrue(qReset, "out-of-range human Q resets A029 cooldown")

    -- 中距离正例（420 码，模拟边缘施法 + 碰撞体积 + 前摇拉扯）仍能稳定命中
    local midTarget = w.createUnit(1, "h001", 420, 0, 3000)
    w.castSpell("A029", hero, midTarget.x, midTarget.y, midTarget)
    eq(#w.hits, 1, "mid-range 420 human Q hits reliably")
    approx(hero.mana, 220, 0.1, "mid-range human Q gained 10% maxMana (40)")
    midTarget.hp = 0 -- 清理临时标靶，避免影响后续龙形态 Q 数量统计
    w.hits = {}
    hero.mana = 180

    -- 正例：单体命中 t1，造成伤害 + 破甲 + 停步 + 回 10% 蓝(40)
    w.castSpell("A029", hero, t1.x, t1.y, t1)
    eq(#w.hits, 1, "human Q hits single target only")
    eq(w.hits[1].target, t1, "hit targetUnit from 5th param")
    approx(hero.mana, 220, 0.1, "human Q gained 10% maxMana (40)")
    assertTrue(w.BuffManager.get(t1, "dragon_sunder") ~= nil, "sunder applied")
    assertTrue(w.BuffManager.get(t1, "dragon_stagger") ~= nil, "stagger applied")

    -- 推进 2 秒后开启龙形态：Q 切为 A035 且继承剩余 ~5s 冷却
    w.advance(2.0)
    w.coolCalls = {}
    w.castSpell("A033", hero)
    eq(hero.abilities.A035, 1, "A035 added")
    eq(hero.abilities.A029, nil, "A029 removed")
    local qCdSet = false
    for i = 1, #w.coolCalls do
        if w.coolCalls[i].id == "A035" and w.coolCalls[i].cool > 4.5 and w.coolCalls[i].cool <= 5.1 then
            qCdSet = true
        end
    end
    assertTrue(qCdSet, "dragon Q inherited remaining cooldown (~5s)")

    -- 龙形态 Q 炽焰吐息：按 handleId 升序命中 t1 和 t2，不命中走廊外单位，且 t1 引爆破甲伤害更高
    w.hits = {}
    w.castSpell("A035", hero, 500, 0)
    eq(#w.hits, 2, "dragon Q hits both corridor targets")
    eq(w.hits[1].target, t1, "sorted by handleId: t1 first")
    eq(w.hits[2].target, t2, "sorted by handleId: t2 second")
    assertTrue(w.hits[1].amount > w.hits[2].amount * 1.20, "sunder bonus detonated on t1")
    eq(w.BuffManager.get(t1, "dragon_sunder"), nil, "sunder consumed on dragon Q detonation")
    assertTrue(out.hp == 3000, "outside corridor target untouched")
end)

-- ------------------------------------------------------------------
-- DK4: W 龙焰横扫 <-> 陨星龙弹（锁地三波 + 死亡中止）
-- ------------------------------------------------------------------
spec("DK4: human W AoE + mana per hit cap; dragon W 3 locked waves abort on death", function()
    local w = makeWorld()
    local hero = w.createUnit(0, "H005", 0, 0, 1000, 100, 500, 35)
    local targets = {}
    for i = 1, 8 do
        targets[i] = w.createUnit(1, "h001", 120 + i * 10, 0, 4000)
    end
    w.DK.setupForPlayer(0, hero)

    w.castSpell("A030", hero)
    eq(#w.hits, 8, "human W hits all 8 enemies in 300")
    -- 上限 9% * 500 = 45
    approx(hero.mana, 145, 0.1, "human W mana capped at 9% maxMana")

    -- 变龙放 W 到远端 (900, 0)，第 1 波后立刻死亡中止第 3 波
    hero.mana = 500
    w.castSpell("A033", hero)
    w.hits = {}
    local farEnemy = w.createUnit(1, "h001", 920, 0, 5000)
    w.castSpell("A036", hero, 900, 0)
    eq(#w.hits, 1, "dragon W wave 1 hit immediately")
    w.advance(0.26)
    eq(#w.hits, 2, "dragon W wave 2 hit at 0.25s")
    w.killHero(hero)
    w.advance(0.30)
    eq(#w.hits, 2, "dragon W wave 3 aborted after hero death")
    assertTrue(farEnemy.hp < 5000, "farEnemy took damage")
end)

-- ------------------------------------------------------------------
-- DK5: E 龙鳞护佑(自身) <-> 龙威烈域(友军光环 + 灼烧 + 到期清理)
-- ------------------------------------------------------------------
spec("DK5: human E self shield & mana tick; dragon E ally aura & enemy burn clean up on expiry", function()
    local w = makeWorld()
    local hero = w.createUnit(0, "H005", 0, 0, 1000, 300, 500, 40)
    local ally = w.createUnit(0, "Hpal", 180, 0, 1000, 200, 300, 20)
    local enemy = w.createUnit(1, "h001", 200, 0, 3000)
    w.DK.setupForPlayer(0, hero)

    w.castSpell("A031", hero)
    assertTrue(w.attrSources[0].dk_scale ~= nil, "human E AttrManager source attached")
    local absorbed = w.hits
    -- 护盾拦截 100 点伤害
    local dmgDealt = package.loaded["core.damage_pipeline"].fire {
        source = enemy, target = hero, amount = 100, type = "magic",
    }
    eq(dmgDealt, 0, "dragon scale shield absorbed 100 magic damage")
    eq(hero.hp, 1000, "hero hp intact")

    -- 推进 2 秒：每秒回复 4% * 500 = 20 -> 340；满 6 秒后护盾与属性来源应清除
    w.advance(2.1)
    assertTrue(hero.mana >= 339, "human E ticked mana regen")
    w.advance(4.2)
    eq(w.attrSources[0].dk_scale, nil, "human E AttrManager cleaned after 6s")

    -- 变龙开 E 龙威烈域
    hero.mana = 500
    w.castSpell("A033", hero)
    w.hits = {}
    w.castSpell("A037", hero)
    assertTrue(w.BuffManager.get(hero, "dragon_domain_self") ~= nil, "domain self buff active")
    assertTrue(w.BuffManager.get(ally, "dragon_domain_ally") ~= nil, "domain ally buff active")
    assertTrue(#w.hits >= 1, "domain immediately burned enemy")
    -- 验证友军受龙威赐福 +15% 增伤
    w.hits = {}
    package.loaded["core.damage_pipeline"].fire {
        source = ally, target = enemy, amount = 100, type = "magic",
    }
    approx(w.hits[1].amount, 115, 0.1, "ally gained +15% domain damage amp")

    -- 退回人形态时强制清理领域光环与特效
    w.castSpell("A033", hero)
    eq(w.BuffManager.get(hero, "dragon_domain_self"), nil, "domain self cleared on revert")
    eq(w.BuffManager.get(ally, "dragon_domain_ally"), nil, "domain ally cleared on revert")
end)

-- ------------------------------------------------------------------
-- DK6: R 斩龙断空 <-> 烬世龙灾（预警期间退回人形态仍安全结算，死亡/局终中止并回收特效）
-- ------------------------------------------------------------------
spec("DK6: human R corridor + stagger + 25% mana; dragon R 3 pillars survive form revert and clean warnFx", function()
    local w = makeWorld()
    local hero = w.createUnit(0, "H005", 0, 0, 1000, 100, 400, 40)
    local enemy = w.createUnit(1, "h001", 400, 0, 8000)
    w.DK.setupForPlayer(0, hero)

    w.castSpell("A032", hero, 500, 0)
    eq(#w.hits, 0, "human R has 0.22s windup before hitting")
    w.advance(0.25)
    eq(#w.hits, 1, "human R hit corridor enemy after windup")
    approx(hero.mana, 200, 0.1, "human R restored 25% maxMana (100)")
    assertTrue(w.BuffManager.get(enemy, "dragon_stagger") ~= nil, "human R applied stagger")

    -- 化龙施放 R 到 (400, 0)，期间手动切回人形态，三连炎柱仍应完成且预警特效销毁
    hero.mana = 400
    w.castSpell("A033", hero)
    w.hits = {}
    w.fx = {}
    w.castSpell("A038", hero, 400, 0)
    local warnFx = w.fx[1]
    assertTrue(warnFx ~= nil and not warnFx.destroyed, "warning fx created")
    w.advance(0.20)
    w.castSpell("A033", hero) -- 提前切回人形态
    w.advance(0.85)
    eq(#w.hits, 3, "all 3 dragon R pillars struck safely after revert")
    assertTrue(warnFx.destroyed, "warning fx destroyed after pillar 1")
end)

-- ------------------------------------------------------------------
-- 配置一致性校验
-- ------------------------------------------------------------------
spec("Config: heroes_cfg, skills_cfg, buff_vfx_cfg register H005/H006 and A029~A038", function()
    local HeroesCfg = require("config.heroes_cfg")
    local SkillsCfg = require("config.skills_cfg")
    local BuffVfxCfg = require("config.buff_vfx_cfg")

    local found = nil
    for i = 1, #HeroesCfg.heroSelect.options do
        if HeroesCfg.heroSelect.options[i].id == "H005" then
            found = HeroesCfg.heroSelect.options[i]
        end
    end
    assertTrue(found ~= nil, "H005 registered in heroSelect.options")
    eq(#HeroesCfg.heroSelect.options, 10, "total hero roster count is 10")
    eq(found.primary, "int", "dragonknight primary is int")
    eq(found.trait, "A033", "trait A033 set")
    eq(found.passive, "A034", "passive A034 set")
    eq(found.specWidget, "dragonknight", "specWidget is dragonknight")

    for _, id in ipairs({ "A029", "A030", "A031", "A032", "A033", "A035", "A036", "A037", "A038" }) do
        assertTrue(SkillsCfg.skillCooldowns[id] ~= nil, "cooldown registered for " .. id)
    end
    for _, key in ipairs({
        "dragon_form", "dragon_furnace", "dragon_burn", "dragon_sunder",
        "dragon_stagger", "dragon_scale_buff", "dragon_scale_shield",
        "dragon_domain_self", "dragon_domain_ally",
    }) do
        assertTrue(BuffVfxCfg.visuals[key] ~= nil, "buff visual registered for " .. key)
    end
end)

spec("DK-Regression: real xg.util handles zero-distance dragon Q and human R safely", function()
    local w = makeWorld()
    local hero = w.createUnit(0, "H005", 100, 100, 1000, 400, 400, 40)
    local enemy = w.createUnit(1, "h001", 260, 100, 5000)
    w.DK.setupForPlayer(0, hero)

    -- 零距离施放人形态 R 不报错，默认向 +X 方向发射并命中目标
    w.castSpell("A032", hero, 100, 100)
    w.advance(0.25)
    assertTrue(#w.hits >= 1, "zero-distance human R falls back to +X direction without error")

    -- 化龙后向正北 (90°) 施放龙形态 Q，校验特效直接传世界角 90°（不抵消 YAW_OFFSET_DEG）
    hero.mana = 400
    w.castSpell("A033", hero)
    eq(hero.typeId, "H006", "morphed to dragon")
    w.fx = {}
    w.castSpell("A035", hero, 100, 350)
    assertTrue(w.fx[1] ~= nil and type(w.fx[1].opts) == "table", "dragon Q spawned directional breath fx")
    approx(w.fx[1].opts.yawDeg, 90, 1e-4, "dragon Q breath yawDeg matches world angle directly")

    -- 化龙后零距离施放龙形态 Q 不报错且命中 +X 走廊目标
    w.hits = {}
    w.castSpell("A035", hero, 100, 100)
    assertTrue(#w.hits >= 1, "zero-distance dragon Q falls back to +X direction without error")

    -- 切回人形态后再在身旁存在普通怪与 boss 标签单位时再次化龙，无 isBoss nil 报错且仅推普通怪
    w.castSpell("A033", hero)
    eq(hero.typeId, "H005", "reverted to human")
    local creep = w.createUnit(1, "h002", 180, 100, 5000)
    local boss = w.createUnit(1, "h003", 200, 100, 5000)
    w.Entity.register(boss, { tags = { boss = true } })
    hero.mana = 400
    w.castSpell("A033", hero)
    eq(hero.typeId, "H006", "re-morphed to dragon near enemies without error")
    assertTrue(creep.x > 180, "non-heavy creep pushed by transform burst")
    eq(boss.x, 200, "boss-tagged unit not pushed by transform burst")
    w.castSpell("A033", hero)
    eq(hero.typeId, "H005", "reverted back to human cleanly")
end)

spec("DK-Regression: morphing with active CDR cancels pending remount and never mixes human/dragon skills", function()
    local w = makeWorld({ useRealCdr = true })
    w.cdr = 25
    local hero = w.createUnit(0, "H005", 0, 0, 1000, 400, 400, 40)
    local enemy = w.createUnit(1, "h001", 200, 0, 5000)
    w.DK.setupForPlayer(0, hero)

    -- 人形态带 25% CDR 施放 Q(A029, 7s->5.25s) 与 W(A030, 10s->7.5s)
    w.castSpell("A029", hero, 200, 0, enemy)
    w.castSpell("A030", hero)
    w.advance(1.0)

    -- 1.0s 时化龙，立即断言仅持有龙形态技能
    w.castSpell("A033", hero)
    eq(hero.typeId, "H006", "morphed to dragon with active CDR")
    for _, hid in ipairs({ "A029", "A030", "A031", "A032" }) do
        eq(hero.abilities[hid] or 0, 0, "human skill removed on morph: " .. hid)
    end
    for _, did in ipairs({ "A035", "A036", "A037", "A038" }) do
        eq(hero.abilities[did] or 0, 1, "dragon skill present on morph: " .. did)
    end

    -- 推进 +8.0s 跨过人形态 CDR 到期点，人形态技能绝不可被旧计时器挂回
    w.advance(8.0)
    for _, hid in ipairs({ "A029", "A030", "A031", "A032" }) do
        eq(hero.abilities[hid] or 0, 0, "human skill stayed absent after CDR window: " .. hid)
    end
    for _, did in ipairs({ "A035", "A036", "A037", "A038" }) do
        eq(hero.abilities[did] or 0, 1, "dragon skill stayed intact: " .. did)
    end

    -- 龙形态施放 W(A036, 10s->7.5s)，1.0s 后手动切回人形态，再跨过 8.0s 窗口
    w.castSpell("A036", hero, 200, 0)
    w.advance(1.0)
    w.castSpell("A033", hero)
    eq(hero.typeId, "H005", "reverted to human with active CDR")
    w.advance(8.0)
    for _, did in ipairs({ "A035", "A036", "A037", "A038" }) do
        eq(hero.abilities[did] or 0, 0, "dragon skill stayed absent after revert CDR window: " .. did)
    end
    for _, hid in ipairs({ "A029", "A030", "A031", "A032" }) do
        eq(hero.abilities[hid] or 0, 1, "human skill intact after revert: " .. hid)
    end

    -- 反例：即便绕过 cancelUnitPlans 直接移除技能，CdrManager 自身门禁也不会把已移除技能挂回（使用独立技能避开 DK 0.5s 心跳自愈补齐）
    local u2 = w.createUnit(0, "H001", 0, 0, 1000, 400, 400, 40)
    u2.abilities["A005"] = 1
    w.castSpell("A005", u2)
    u2.abilities["A005"] = nil
    w.advance(8.0)
    eq(u2.abilities["A005"] or 0, 0, "CdrManager gate refuses to re-add already removed ability")

    -- 反例：死亡前排期的 CDR 计时器在死亡并原地复活后不会再次触发误重挂
    u2.abilities["A005"] = 1
    w.castSpell("A005", u2)
    w.killHero(u2)
    u2.hp = u2.maxHp
    u2.abilities["A005"] = nil
    w.advance(8.0)
    eq(u2.abilities["A005"] or 0, 0, "death-cancelled CDR plan does not fire after revive")
end)

print(string.format("\n[dragonknight_spec] passed=%d failed=%d", passed, failed))
if failed > 0 then
    os.exit(1)
end
