-- 逐风游侠·希尔维娅（H007）回归测试：RG1–RG6 敏捷远程射手全机制与边界清理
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

local function makeWorld()
    local w = {
        now = 0,
        nextHandle = 100,
        units = {},
        timers = {},
        hits = {},
        slows = {},
        fx = {},
        sounds = {},
        attrSources = {},
        recalcCalls = 0,
        spellHandlers = {},
        deathHandlers = {},
        eventListeners = {},
        buffs = {},
        state = {
            currentWave = 1,
            isGameOver = false,
            heroSpecWidget = { [0] = "ranger" },
            heroPassiveKey = { [0] = "ranger" },
            heroSpec = {},
        },
        matchOver = false,
    }

    local function dist(x1, y1, x2, y2)
        return math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    end

    local function createUnit(owner, typeId, x, y, hp, mana, maxMana, agiVal)
        w.nextHandle = w.nextHandle + 1
        local u = {
            handle = w.nextHandle,
            owner = owner,
            typeId = typeId,
            x = x or 0,
            y = y or 0,
            hp = hp or 1000,
            maxHp = hp or 1000,
            mana = mana or 300,
            maxMana = maxMana or 300,
            level = 5,
            agi = agiVal or 36,
            str = 16,
            int = 16,
            dmg = 80,
            moveSpeed = 325,
            facing = 0,
            isHero = (owner == 0 and typeId == "H007"),
            structure = false,
            abilities = typeId == "H007" and { A041 = 1, A042 = 1, A043 = 1, A044 = 1, A045 = 1 } or {},
        }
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
            local h = { target = u, key = opts.key, def = opts, data = opts.data or {}, remain = opts.duration or 1, onDetach = opts.onDetach }
            if old ~= nil then
                if old.timer then old.timer.cancel() end
                h.data = old.data
                if opts.onRefresh then opts.onRefresh(h) end
            else
                if opts.onAttach then opts.onAttach(h) end
            end
            h.timer = addTimer(opts.duration or 1, false, function()
                if w.buffs[u] and w.buffs[u][opts.key] == h then
                    w.buffs[u][opts.key] = nil
                    if h.onDetach then h.onDetach(h) end
                end
            end)
            w.buffs[u][opts.key] = h
            return h
        end,
        remove = function(u, key)
            local h = w.buffs[u] and w.buffs[u][key] or nil
            if h ~= nil then
                if h.timer then h.timer.cancel() end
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
        CONST = { UNIT_STATE_MANA = 2, UNIT_STATE_MAX_MANA = 3 },
        Util = RealUtil,
        Log = { info = noop, warn = noop, error = noop },
        Player = {
            owner = function(u) return u and u.owner or 0 end,
            idOf = function(p) return p or 0 end,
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
            setFacing = function(u, deg) if u then u.facing = deg end end,
            setAnimation = noop,
            baseDamageState = function() return 18 end,
            getState = function(u, st)
                if u == nil then return 0 end
                if st == 2 then return u.mana end
                if st == 3 then return u.maxMana end
                if st == 18 then return u.dmg end
                return 0
            end,
            setState = function(u, st, v)
                if u == nil then return end
                if st == 2 then u.mana = math.max(0, math.min(u.maxMana, v)) end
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
            getAgi = function(u) return u and u.agi or 0 end,
        },
        Timer = {
            after = function(dt, fn) return addTimer(dt, false, fn) end,
            every = function(dt, fn) return addTimer(dt, true, fn) end,
        },
        Effect = {
            timed = function(model, x, y, dur, optsScale)
                local fx = { kind = "timed", model = model, x = x, y = y, dur = dur, opts = optsScale, destroyed = false }
                w.fx[#w.fx + 1] = fx
                return fx
            end,
            destroy = function(fx) if fx then fx.destroyed = true end end,
            floatText = noop,
        },
        PlaySoundAt = function(path, x, y) w.sounds[#w.sounds + 1] = { path = path, x = x, y = y } end,
        Event = {
            onSpellEffect = function(idOrNil, fn)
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
        recalc = function() w.recalcCalls = w.recalcCalls + 1 end,
    }

    local Damage = {
        TYPE_MAGIC = "magic",
        TYPE_PHYSICAL = "physical",
        pickNearestEnemies = function(x, y, radius, count, owner, exclude)
            local list = Bridge.Unit.enumInRange(x, y, radius, function(u)
                return u ~= exclude and Bridge.Unit.isAlive(u) and not Bridge.Unit.isStructure(u) and Bridge.Unit.isEnemy(u, owner)
            end)
            table.sort(list, function(a, b)
                local da = (a.x - x) ^ 2 + (a.y - y) ^ 2
                local db = (b.x - x) ^ 2 + (b.y - y) ^ 2
                if da ~= db then return da < db end
                return a.handle < b.handle
            end)
            while #list > count do list[#list] = nil end
            return list
        end,
        rollSpellCrit = function() return 1 end,
        fire = function(opts)
            if w.matchOver or opts.target == nil or opts.target.hp <= 0 then
                return 0
            end
            w.hits[#w.hits + 1] = {
                source = opts.source,
                target = opts.target,
                amount = opts.amount,
                element = opts.element,
                isSecondary = opts.isSecondary == true,
                t = w.now,
            }
            opts.target.hp = math.max(0, opts.target.hp - opts.amount)
            return opts.amount
        end,
    }

    local Skills = {
        applySlow = function(target, ratio, dur)
            w.slows[#w.slows + 1] = { target = target, ratio = ratio, dur = dur }
        end,
    }

    local Match = { isOver = function() return w.matchOver or w.state.isGameOver end }
    local _entityTags = {}
    local Entity = {
        register = function(u, opts) _entityTags[u] = (opts and opts.tags) or {} end,
        hasTag = function(u, tag) return _entityTags[u] ~= nil and _entityTags[u][tag] == true end,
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
        "bridge.engine_bridge", "core.event_bus", "core.match_state",
        "core.entity", "core.damage_pipeline", "core.buff_manager",
        "core.attr_manager", "modules.skills", "modules.skills.hero_ranger",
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
    package.loaded["modules.skills"] = Skills

    local Ranger = require("modules.skills.hero_ranger")
    Ranger.init()

    function w.castSpell(idStr, caster, tx, ty)
        local list = w.spellHandlers[idStr]
        if list ~= nil then
            for i = 1, #list do
                list[i](caster, toId(idStr), tx, ty)
            end
        end
    end

    function w.killUnit(u)
        u.hp = 0
        for i = 1, #w.deathHandlers do
            w.deathHandlers[i](u)
        end
    end

    function w.emit(name, ctx) EventBus.emit(name, ctx) end

    w.Ranger = Ranger
    w.BuffManager = BuffManager
    return w
end

-- ------------------------------------------------------------------
-- RG1: 被动 追风箭意（叠层、第3箭齐射标印、到期自动清理属性来源）
-- ------------------------------------------------------------------
spec("RG1: passive stacks focus up to 6, triggers 3rd-hit split volley with mark, and cleans up on expiry", function()
    local w = makeWorld()
    local hero = w.createUnit(0, "H007", 0, 0, 820, 300, 300, 36)
    local t1 = w.createUnit(1, "ugho", 500, 0, 3000)
    local t2 = w.createUnit(1, "ugho", 560, 40, 3000)
    local t3 = w.createUnit(1, "ugho", 600, -40, 3000)
    w.Ranger.setupForPlayer(0, hero)

    w.emit("ON_HERO_ATTACK_HIT", { source = hero, target = t1, amount = 80 })
    eq(w.Ranger.getState(0).stacks, 1, "stack 1 on hit 1")
    eq(w.attrSources[0].rng_focus.agi, 4, "stack 1 grants +4 agi")
    eq(#w.hits, 0, "no extra volley before 3rd hit")

    w.emit("ON_HERO_ATTACK_HIT", { source = hero, target = t1, amount = 80 })
    w.emit("ON_HERO_ATTACK_HIT", { source = hero, target = t1, amount = 80 })
    eq(w.Ranger.getState(0).stacks, 3, "stack 3 on hit 3")
    eq(#w.hits, 2, "3rd hit fires 2 extra split arrows")
    assertTrue(w.hits[1].isSecondary and w.hits[2].isSecondary, "volley arrows marked isSecondary")
    assertTrue(w.BuffManager.get(t1, "ranger_mark") ~= nil, "primary target marked on 3rd hit")
    assertTrue(w.BuffManager.get(t2, "ranger_mark") ~= nil, "secondary target marked on 3rd hit")

    w.advance(6.2)
    eq(w.Ranger.getState(0).stacks, 0, "focus stacks expired after 6s")
    eq(w.attrSources[0].rng_focus, nil, "AttrManager source removed on expiry")
end)

-- ------------------------------------------------------------------
-- RG2: Q 穿云裂箭（920码走廊穿刺、击退小兵、引爆印记+回蓝、专属+60%）
-- ------------------------------------------------------------------
spec("RG2: Q pierces corridor, knocks back creeps, detonates mark for bonus damage & mana", function()
    local w = makeWorld()
    local hero = w.createUnit(0, "H007", 0, 0, 820, 100, 300, 40)
    local marked = w.createUnit(1, "ugho", 300, 0, 5000)
    local unmarked = w.createUnit(1, "ugho", 700, 20, 5000)
    local out = w.createUnit(1, "ugho", 500, 420, 5000) -- 半宽 115 与追风 320 之外
    w.Ranger.setupForPlayer(0, hero)

    -- 预先打 3 下使 marked 身上带有猎风印记
    for _ = 1, 3 do
        w.emit("ON_HERO_ATTACK_HIT", { source = hero, target = marked, amount = 50 })
    end
    w.hits = {}
    hero.mana = 100

    w.castSpell("A041", hero, 600, 0)
    eq(#w.hits, 2, "Q hits both corridor enemies up to 920 range")
    assertTrue(w.hits[1].amount > w.hits[2].amount * 1.25, "detonating mark deals +30% bonus damage")
    eq(w.BuffManager.get(marked, "ranger_mark"), nil, "mark consumed on detonation")
    assertTrue(w.BuffManager.get(unmarked, "ranger_mark") ~= nil, "unmarked enemy receives mark")
    assertTrue(marked.x > 300, "ordinary creep knocked back along Q axis")
    assertTrue(hero.mana > 100, "detonating mark restored mana")
    eq(out.hp, 5000, "out-of-corridor enemy untouched")
end)

-- ------------------------------------------------------------------
-- RG3: W 霜风箭雨（锁地 3 波减速 + 引爆印记停步 + 死亡中止后续波次）
-- ------------------------------------------------------------------
spec("RG3: W 3 waves slow enemies, stagger marked targets, and abort after hero death", function()
    local w = makeWorld()
    local hero = w.createUnit(0, "H007", 0, 0, 820, 300, 300, 40)
    local enemy = w.createUnit(1, "ugho", 600, 0, 5000)
    w.Ranger.setupForPlayer(0, hero)

    w.BuffManager.apply(enemy, { key = "ranger_mark", duration = 5, data = {} })
    w.castSpell("A042", hero, 600, 0)
    eq(#w.hits, 1, "W wave 1 hits immediately")
    assertTrue(#w.slows >= 1, "W applies frost slow")
    assertTrue(w.BuffManager.get(enemy, "ranger_stagger") ~= nil, "W detonating mark applies stagger")

    w.advance(0.36)
    eq(#w.hits, 2, "W wave 2 hits at 0.35s")
    w.killUnit(hero)
    w.advance(0.50)
    eq(#w.hits, 2, "W wave 3 aborted after hero death")
end)

-- ------------------------------------------------------------------
-- RG4: E 逐风后跃（延迟 0.05s 位移 + 原点 traps + +75移速/+20%暴击/+2分裂箭及清理）
-- ------------------------------------------------------------------
spec("RG4: E vaults backward after 0.05s, traps origin enemies, grants haste/crit/split and expires cleanly", function()
    local w = makeWorld()
    local hero = w.createUnit(0, "H007", 0, 0, 820, 300, 300, 40)
    local near = w.createUnit(1, "ugho", 120, 0, 3000)
    w.Ranger.setupForPlayer(0, hero)

    w.castSpell("A043", hero, 200, 0)
    eq(hero.x, 0, "no synchronous teleport on cast frame")
    eq(#w.hits, 1, "origin frost trap damaged nearby enemy")
    assertTrue(w.attrSources[0].rng_haste ~= nil, "haste AttrManager source attached")
    eq(w.attrSources[0].rng_haste.split, 2, "E grants +2 split arrows")
    eq(w.attrSources[0].rng_haste.crit, 20, "E grants +20% crit")

    w.advance(0.06)
    approx(hero.x, -340, 1.0, "hero vaulted 340 units backward away from target")
    assertTrue(near.hp < 3000, "origin enemy damaged")

    w.advance(4.6)
    eq(w.attrSources[0].rng_haste, nil, "haste AttrManager source cleaned after 4.5s")
end)

-- ------------------------------------------------------------------
-- RG5: R 星陨万箭（5波+终结裁决 + 预警销毁 + 死亡中止）
-- ------------------------------------------------------------------
spec("RG5: R fires 5 waves plus finale stagger and cleans telegraph fx", function()
    local w = makeWorld()
    local hero = w.createUnit(0, "H007", 0, 0, 820, 300, 300, 40)
    local enemy = w.createUnit(1, "ugho", 500, 0, 20000)
    w.Ranger.setupForPlayer(0, hero)

    w.castSpell("A044", hero, 500, 0)
    local warnFx = w.fx[1]
    assertTrue(warnFx ~= nil and not warnFx.destroyed, "telegraph fx created")
    w.advance(1.80)
    eq(#w.hits, 6, "5 waves + 1 finale hit target")
    assertTrue(warnFx.destroyed, "telegraph fx destroyed on finale")
    assertTrue(w.BuffManager.get(enemy, "ranger_stagger") ~= nil, "finale applied stagger")
end)

-- ------------------------------------------------------------------
-- RG6: 配置一致性（heroes_cfg / skills_cfg / buff_vfx_cfg / talents_cfg）
-- ------------------------------------------------------------------
spec("RG6: configs register H007, A041~A045, buffs and exclusive gold cards", function()
    local HeroesCfg = require("config.heroes_cfg")
    local SkillsCfg = require("config.skills_cfg")
    local BuffVfxCfg = require("config.buff_vfx_cfg")
    local TalentsCfg = require("config.talents_cfg")

    local found = nil
    for i = 1, #HeroesCfg.heroSelect.options do
        if HeroesCfg.heroSelect.options[i].id == "H007" then
            found = HeroesCfg.heroSelect.options[i]
        end
    end
    assertTrue(found ~= nil, "H007 registered in heroSelect.options")
    eq(found.primary, "agi", "ranger primary is agi")
    eq(found.passive, "A045", "ranger passive A045")
    eq(found.specWidget, "ranger", "specWidget is ranger")
    for _, id in ipairs({ "A041", "A042", "A043", "A044" }) do
        assertTrue(SkillsCfg.skillCooldowns[id] ~= nil, "cooldown registered for " .. id)
    end
    for _, key in ipairs({ "ranger_focus", "ranger_mark", "ranger_haste", "ranger_stagger" }) do
        assertTrue(BuffVfxCfg.visuals[key] ~= nil, "buff visual registered for " .. key)
    end
    assertTrue(TalentsCfg.heroExclusive.H007 ~= nil and #TalentsCfg.heroExclusive.H007 == 2, "H007 has 2 exclusive gold cards")
end)

print(string.format("\n[ranger_spec] passed=%d failed=%d", passed, failed))
if failed > 0 then
    os.exit(1)
end
