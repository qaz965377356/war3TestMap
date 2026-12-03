-- lua tests/mountain_spec.lua (from map root). No War3 installation required.
-- Real Bridge, xg spell filter/unit enumeration, Damage, Elements, CDR and BuffManager.
package.path = './scripts/?.lua;./scripts/?/init.lua;' .. package.path
local util = require 'xg.util'
local function noop() end
local units, hits, trails, impacts, errors, roster = {}, {}, {}, {}, {}, {}
local actions, spell, dying = {}, {}, nil
local now, jobs, rolls, guard, reverse, cdr = 0, {}, 0, false, false, 0
local function schedule(seconds, fn, period)
    local t = { at = now + seconds, fn = fn, period = period }
    jobs[#jobs + 1] = t
    return { cancel = function() t.cancelled = true end }
end
local function advance(seconds)
    local finish = now + seconds
    while true do
        local idx
        for i, t in ipairs(jobs) do
            if t.at <= finish + 1e-8 and (not idx or t.at < jobs[idx].at) then idx = i end
        end
        if not idx then break end
        local t = table.remove(jobs, idx)
        now = t.at
        if not t.cancelled and t.fn() ~= false and t.period then schedule(t.period, t.fn, t.period) end
    end
    now = finish
end
local timer = { after = schedule, every = function(s, f) return schedule(s, f, s) end }
local function logError(e) errors[#errors + 1] = tostring(e) end
local log = { info = noop, error = logError, errorHandle = logError }
local native = {
    EVENT_PLAYER_UNIT_SPELL_EFFECT = 'spell', EVENT_PLAYER_UNIT_DEATH = 'death',
    Player = function(i) return i + 1 end, GetPlayerId = function(p) return p - 1 end,
    CreateTrigger = function() return {} end,
    TriggerRegisterPlayerUnitEvent = function(trig, _, kind) trig.kind = kind end,
    TriggerAddAction = function(trig, fn) actions[trig.kind] = fn end,
    GetSpellAbilityUnit = function() return spell[1] end, GetSpellAbilityId = function() return spell[2] end,
    GetSpellTargetX = function() return spell[3] end, GetSpellTargetY = function() return spell[4] end,
    GetSpellTargetUnit = noop, GetTriggerUnit = function() return dying end, GetKillingUnit = noop,
    GetOwningPlayer = function(u) return u.owner end, GetUnitTypeId = function(u) return u.typeId end,
    GetHandleId = function(u) return u.id end, GetUnitX = function(u) return u.x end,
    GetUnitY = function(u) return u.y end, GetWidgetLife = function(u) return u.hp end,
    UNIT_TYPE_DEAD = 'dead', UNIT_TYPE_STRUCTURE = 'structure', UNIT_TYPE_HERO = 'hero',
    IsUnitType = function(u, k) return u[k] == true end, IsUnitEnemy = function(u, p) return u.owner ~= p end,
    GetHeroLevel = function(u) return u.level or 2 end, GetHeroStr = function(u) return u.str or 30 end,
    GetHeroInt = function() return 20 end, SetUnitAnimation = noop,
    GetUnitAbilityLevel = function(u, id) return u.abilities[id] or 0 end,
    UnitRemoveAbility = function(u, id) u.abilities[id] = nil; u.card = {}; u.removes = u.removes + 1 end,
    UnitAddAbility = function(u, id) u.abilities[id] = 1 end,
    IsUnitPaused = function(u) return u.paused == true end,
    PauseUnit = function(u, v) assert(u.typeId ~= 0, 'paused removed handle'); u.paused = v end,
    -- A reposition/stop/reissued order is observable, not silently accepted as an AI-preserving stun.
    SetUnitPosition = function(u, x, y) u.x, u.y, u.order = x, y, 'reposition' end,
    IssuePointOrder = function(u, order) u.order = order end, IssueTargetOrder = function(u, order) u.order = order end,
    IssueImmediateOrder = function(u, order) u.order = order end,
    GetUnitMoveSpeed = function(u) return u.speed end, SetUnitMoveSpeed = function(u, s) u.speed = s end,
    CreateGroup = function() return {} end, DestroyGroup = noop,
    GroupEnumUnitsInRange = function(g, x, y, r)
        for i = 1, #units do
            local u = units[reverse and #units + 1 - i or i]
            if (x - u.x)^2 + (y - u.y)^2 <= r*r then g[#g + 1] = u end
        end
    end,
    FirstOfGroup = function(g) return g[1] end,
    GroupRemoveUnit = function(g, u) assert(table.remove(g, 1) == u) end,
    UnitDamageTarget = function(_, target, amount)
        assert(guard, 'engine damage outside Damage.fire guard')
        target.hp = target.hp - amount
        hits[#hits + 1] = target
        return true
    end,
}
local q = util.s2id('A001')
local function writeCard(field)
    return function(u, id, text)
        assert(id == q and u.abilities[id] == 1, 'not an owned A001 instance')
        u.card[field] = text
        return true
    end
end
local japi = { DzSetUnitAbilityArt = writeCard('art'), DzSetUnitAbilityTip = writeCard('tip'),
    DzSetUnitAbilityUberTip = writeCard('desc') }
package.loaded['jass.common'], package.loaded['jass.japi'], package.loaded['xg.log'] = native, japi, log
local fx = {
    timed = function(model, x, y, _, opts) trails[#trails + 1] = {model, x, y, opts} end,
    onUnit = function(model, u) impacts[#impacts + 1] = {model, u} end,
    floatText = noop, attach = function() return {} end, destroy = noop,
}
local player = { forEachUser = function(fn) for i = 1, #roster do fn(i, i-1) end end }
package.loaded['xg.init'] = { Util = util, Event = require 'xg.event', Unit = require 'xg.unit', Player = player,
    Effect = fx, Timer = timer, Log = log, jass = native, japi = japi }
package.loaded['modules.defense'] = { state = { isGameOver = false } }
package.loaded['modules.equip_system'] = { rollSpellCrit = function() rolls = rolls + 1; return 1 end }
package.loaded['modules.hero_system'] = { get = function(p) return roster[p] end }
local cfg, bus = require 'config.init', require 'core.event_bus'
local buffs, damage, cd = require 'core.buff_manager', require 'core.damage_pipeline', require 'core.cdr_manager'
local skills = require 'modules.skills'
local contexts, casts = {}, {}
bus.on('ON_DAMAGE_POST', function(ctx) contexts[#contexts + 1] = ctx end)
bus.on('ON_SPELL_CAST', function(ctx) casts[#casts + 1] = ctx end)
damage.bind(nil, nil, nil, function(on) guard = on end)
cd.bind(function() return { cdr = cdr } end, function(u) return u.hero and u.owner - 1 or nil end)
skills.init(); buffs.init(); cd.init()
local function unit(id, x, y, owner)
    local u = { typeId = util.s2id(id), id = #units + 1, x = x, y = y, owner = owner, hp = 10000,
        speed = 320, order = 'original attack-move', abilities = {}, card = {}, removes = 0 }
    u.hero = id:sub(1, 1) == 'H'
    if u.hero then u.abilities[q] = 1 end
    units[#units + 1] = u
    return u
end
local function cast(hero, x, y) spell = {hero, q, x, y}; actions.spell() end
local function count(list, value)
    local n = 0
    for _, v in ipairs(list) do if v == value then n = n + 1 end end
    return n
end
local passed, failed = 0, 0
local function check(name, f)
    units, hits, trails, impacts, contexts, casts, errors, roster = {}, {}, {}, {}, {}, {}, {}, {}
    cdr, rolls, reverse = 0, 0, false
    local ok, err = pcall(f)
    if errors[1] then ok, err = false, table.concat(errors, '\n') end -- Bridge catches listener exceptions
    if ok then passed = passed + 1; print('PASS ' .. name)
    else failed = failed + 1; print('FAIL ' .. name .. ': ' .. tostring(err)) end
    for _, u in ipairs(units) do buffs.removeAll(u) end
end
check('finite corridor: start/end/side corners, behind, elite, enemy/live/non-building filter', function()
    local hero = unit('Hmkg', 100, -50, 1)
    local near = unit('hfoo', 132, -50, 2)
    local elite = unit('Hpal', 400, 40, 2) -- also covers hero-type elites; not just ordinary footmen
    local corner = unit('hfoo', 740, -140, 2)
    local start = unit('hfoo', 100, 40, 2)
    local excluded = {unit('hfoo', 99, -50, 2), unit('hfoo', 741, -50, 2), unit('hfoo', 470, 41, 2),
        unit('hfoo', 500, -141, 2), unit('hfoo', 140, -50, 1), unit('hhou', 500, -50, 2), unit('hfoo', 500, -50, 2)}
    excluded[6].structure, excluded[7].hp = true, 0
    cast(hero, 1200, -50); advance(2.5)
    assert(count(hits, near) == 1, 'A001 missed enemy next to Hmkg (still a ground meteor?)')
    for _, u in ipairs({elite, corner, start}) do assert(count(hits, u) == 1, 'missed/doubled corridor boundary') end
    for _, u in ipairs(excluded) do assert(count(hits, u) == 0, 'hit behind/outside/invalid target') end
    assert(#hits == 4 and #contexts == 4 and rolls == 1, 'not one skill settlement per target')
    local order = hits; hits, reverse = {}, true
    cast(hero, 1200, -50); advance(2.5)
    for i, u in ipairs(order) do assert(hits[i] == u, 'group order changed settlement order') end
end)
check('short oblique aim: full reach, axial hammer trail and feedback only on hit', function()
    local hero = unit('Hmkg', -40, 70, 1)
    local target = unit('hfoo', -340, 470, 2) -- 500 forward along (-3,4)
    unit('hfoo', -340 + 0.8*91, 470 + 0.6*91, 2); unit('hfoo', 20, -10, 2)
    cast(hero, -46, 78); advance(1)
    assert(#hits == 1 and hits[1] == target and #contexts == 1 and contexts[1].source == hero)
    assert(contexts[1].element ~= 'fire' and contexts[1].damageType == 'magic')
    local trailMin, trailMax, n = math.huge, -math.huge, 0
    for _, e in ipairs(trails) do
        local rx, ry = e[2] - hero.x, e[3] - hero.y
        assert(math.abs(rx*0.8 + ry*0.6) < 0.01, 'radial effect outside cast axis')
        if type(e[4]) == 'table' and e[4].yawDeg then
            local a = math.rad(e[4].yawDeg)
            assert(math.cos(a)*(-0.6) + math.sin(a)*0.8 > 0.999, 'misaligned VFX yaw')
            local d = rx*(-0.6) + ry*0.8
            n, trailMin, trailMax = n+1, math.min(trailMin, d), math.max(trailMax, d)
        end
    end
    assert(n >= 2 and trailMax > trailMin, 'missing directional telegraph')
    local impact = false
    for _, e in ipairs(impacts) do if e[2] == target then impact = true else assert(e[2] == hero) end end
    assert(impact, 'missing target impact')
end)
check('zero aim: no invented direction, control or spell-crit roll', function()
    local hero, t = unit('Hmkg', -20, 70, 1), unit('hfoo', -20, 70, 2)
    cast(hero, -20, 70); advance(2.5)
    assert(#hits == 0 and #trails == 0 and not t.paused and rolls == 0)
    assert(#casts == 1 and casts[1].abilityId == q and casts[1].baseCd == 6)
end)
check('repeat casts and passive slow: refresh stagger, preserve AI and external speed writes', function()
    local hero, t = unit('Hmkg', 0, 0, 1), unit('hfoo', 300, 0, 2)
    skills.applySlow(t, 0.25, 1.0); assert(t.speed == 240)
    cast(hero, 700, 0); assert(t.paused and t.speed == 240)
    advance(0.2); cast(hero, 700, 0); advance(0.24)
    assert(t.paused and count(hits, t) == 2, 'first expiry cut short second hit')
    advance(0.3); assert(not t.paused and t.speed == 240, 'stagger erased pre-existing slow')
    advance(0.4); assert(t.speed == 320 and #buffs.list(t) == 0)
    cast(hero, 700, 0); t.speed = 416 -- e.g. elite aura wrote a new speed during the pause
    advance(0.6); assert(not t.paused and t.speed == 416 and t.order == 'original attack-move')
end)
local function freeze(hero, t)
    for _, element in ipairs({'water', 'frost'}) do damage.fire { source=hero, target=t, amount=1, element=element } end
    assert(t.paused and buffs.get(t, 'element_frozen'), 'failed to create real water/frost reaction')
end
check('a pre-existing native pause is not released by hammer or frost', function()
    local hero, t = unit('Hmkg', 0, 0, 1), unit('hfoo', 300, 0, 2)
    t.paused = true
    cast(hero, 700, 0); freeze(hero, t); advance(1.2)
    assert(t.paused, 'a buff released a pause it did not acquire')
    assert(not buffs.get(t, 'mountain_stagger') and not buffs.get(t, 'element_frozen'))
end)
check('element freeze before/after hammer: later owner does not get unlocked early', function()
    local hero, t = unit('Hmkg', 0, 0, 1), unit('hfoo', 300, 0, 2)
    freeze(hero, t); cast(hero, 700, 0); advance(0.45)
    assert(t.paused and buffs.get(t, 'element_frozen'), 'hammer cleared prior freeze')
    advance(0.4); assert(not t.paused)
    t = unit('hfoo', 310, 0, 2)
    cast(hero, 700, 0); advance(0.2); freeze(hero, t); advance(0.3)
    assert(t.paused and buffs.get(t, 'element_frozen'), 'hammer expiry cleared subsequent freeze')
    advance(0.6); assert(not t.paused and t.order == 'original attack-move')
end)
check('death during hammer extension of expiring frost: revival cannot retain the pause', function()
    local hero, t = unit('Hmkg', 0, 0, 1), unit('Hpal', 300, 0, 2)
    freeze(hero, t); advance(0.55); cast(hero, 700, 0); advance(0.22)
    assert(t.paused, 'hammer did not cover its own short stop') -- original 0.7s freeze alone would now be over
    dying, t.hp, t.dead = t, 0, true; actions.death()
    t.hp, t.dead = 10000, false
    assert(not t.paused and #buffs.list(t) == 0, 'hammer-extended freeze left revived hero paused')
end)
check('death, removal and lethal/cancelled hits: no retained control', function()
    local hero, t = unit('Hmkg', 0, 0, 1), unit('Hpal', 300, 0, 2)
    cast(hero, 700, 0); assert(t.paused)
    dying, t.hp, t.dead = t, 0, true; actions.death()
    t.hp, t.dead = 10000, false -- same handle on hero revival
    assert(not t.paused and #buffs.list(t) == 0, 'revived paused')
    cast(hero, 700, 0); t.typeId, t.hp = 0, 0; advance(0.6)
    assert(#buffs.list(t) == 0, 'stale removed unit')
    local lethal = unit('hfoo', 40, 0, 2); lethal.hp = 1
    cast(hero, 700, 0); assert(lethal.hp <= 0 and not lethal.paused and #buffs.list(lethal) == 0)
    local shielded = unit('hfoo', 130, 0, 2)
    local unsub = bus.on('ON_DAMAGE_PRE', function(ctx) if ctx.target == shielded then ctx.cancel = true end end)
    cast(hero, 700, 0); unsub(); assert(count(hits, shielded) == 0 and not shielded.paused)
end)
check('H000/Hpal/Hamg: original fire meteor at clicked point, including three burns', function()
    for _, id in ipairs({'H000', 'Hpal', 'Hamg'}) do
        units, hits, contexts = {}, {}, {}
        local hero = unit(id, 0, 0, 1)
        local near, impact = unit('hfoo', 60, 0, 2), unit('hfoo', 700, 180, 2)
        cast(hero, 700, 0); assert(#hits == 0, 'meteor lost its telegraph'); advance(2.5)
        assert(count(hits, near) == 0 and count(hits, impact) == 4, id .. ' no longer casts meteor')
        for _, ctx in ipairs(contexts) do assert(ctx.element == 'fire' and ctx.source == hero) end
        buffs.removeAll(impact)
    end
    assert(cfg.skills.q == 'A001' and cfg.skillCooldowns.A001 == 6 and cfg.skillElements.A001 == 'fire')
end)
check('selection and command card: instance-only label, including A001 CDR remount', function()
    local hero, other = unit('Hmkg', 0, 0, 1), unit('Hpal', 1800, 0, 2)
    roster = {hero, other}
    local option
    for _, o in ipairs(cfg.heroSelect.options) do if o.id == 'Hmkg' then option = o end end
    assert(option and option.desc:find('Q', 1, true) and option.desc:find('直线', 1, true), 'selection still hides true Q')
    bus.emitWaveState(1, 'prepare', {}, 20)
    assert(hero.card.art and hero.card.tip and hero.card.desc and hero.card.desc:find('直线', 1, true), 'no per-unit label')
    assert(next(other.card) == nil, 'rewrote another hero')
    cdr = 25; cast(hero, 700, 0); assert(#casts == 1 and casts[1].baseCd == 6)
    advance(4.49); assert(hero.removes == 0); advance(0.22)
    assert(hero.removes == 1 and hero.abilities[q] == 1 and hero.card.tip and hero.card.art, 'CDR remount lost Q/label')
    assert(next(other.card) == nil)
end)
check('KK tooltip functions unavailable: selection and gameplay still work', function()
    local hero, t = unit('Hmkg', 0, 0, 1), unit('hfoo', 120, 0, 2)
    roster = {hero}
    japi.DzSetUnitAbilityArt, japi.DzSetUnitAbilityTip, japi.DzSetUnitAbilityUberTip = nil, nil, nil
    bus.emitWaveState(1, 'prepare', {}, 20); cast(hero, 700, 0); advance(1)
    assert(next(hero.card) == nil and count(hits, t) == 1 and not t.paused)
end)
print(('mountain_spec: %d passed, %d failed'):format(passed, failed))
if failed > 0 then os.exit(1) end
