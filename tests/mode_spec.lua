-- 从仓库根目录运行：lua tests/mode_spec.lua。每个用例用独立的内存模块缓存，不生成文件。
package.path = "scripts/?.lua;scripts/?/init.lua;" .. package.path

local function noop() end
local function identity(x) return x end
local function eq(actual, expected, label)
    assert(actual == expected, (label or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

-- 只替代 War3 原生边界。伤害扣血、死亡派发与选人回调均同步，测试自行推进时钟。
local function world(users)
    local w = { modules = {}, forbidden = {}, deaths = {}, sync = {}, timers = {}, delays = {},
        byType = {}, damaged = {}, messages = {}, errors = {}, actions = {}, abilityAdds = 0 }
    local env = setmetatable({}, { __index = _G })
    function w.load(name)
        if w.forbidden[name] then error("unexpected dependency: " .. name, 2) end
        if w.modules[name] == nil then
            local path = assert(package.searchpath(name, package.path), "missing module: " .. name)
            w.modules[name] = assert(loadfile(path, "t", env))(name) or true
        end
        return w.modules[name]
    end
    env.require = w.load

    function w.die(u, killer)
        u.hp = 0
        for _, onDeath in ipairs(w.deaths) do onDeath(u, killer) end
    end
    local function hit(src, dst, amount)
        if w.failNextHit then w.failNextHit = false; error("injected native damage failure") end
        if w.damaged[dst] then w.damaged[dst](amount, src, dst) end
        dst.hp = dst.hp - amount
        if dst.hp <= 0 then w.die(dst, src) end
    end
    local B = {
        Log = { info = noop, warn = noop, error = function(msg) table.insert(w.errors, msg) end },
        CONST = { PLAYER_SLOT_STATE_PLAYING = 1 },
        Util = { colorText = function(_, s) return s end, safePairs = pairs, s2id = identity, id2s = identity },
        Player = {
            get = identity, idOf = identity, name = tostring, owner = function(u) return u.owner end,
            activeUsers = function() return users end, isUser = function(p) return p == 0 end,
            forEachUser = function(fn) for _, p in ipairs(users) do fn(p, p) end end,
            slotState = function() return 1 end, broadcast = function(s) table.insert(w.messages, s) end,
            msg = noop, pingMinimap = noop, revealMapFor = noop, setAlliance = noop, setState = noop,
            selectUnit = noop, panCamera = noop,
        },
        Unit = {
            create = function(p, id, x, y)
                local u = { owner = p, id = id, hp = 100, maxHp = 100, x = x or 0, y = y or 0 }
                w.byType[id] = u
                return u
            end,
            damage = hit, damageTrue = hit, isAlive = function(u) return u ~= nil and u.hp > 0 end,
            isEnemy = function(u, p) return u.owner ~= p end, isStructure = function(u) return u.structure == true end,
            getXY = function(u) return u.x, u.y end, typeId = function(u) return u.id end,
            getHp = function(u) return u.hp end, getMaxHp = function(u) return u.maxHp end,
            setStats = function(u, s) if s.maxHp then u.hp, u.maxHp = s.maxHp, s.maxHp end end,
            isHero = function(u) return u.id:match("^%u") ~= nil end,
            getAbilityLevel = function() return 0 end, addAbility = function() w.abilityAdds = w.abilityAdds + 1 end,
            getState = function() return 10 end, baseDamageState = function() return 18 end,
            setInvulnerable = noop, setMoveSpeed = noop, getMoveSpeed = function() return 280 end,
            setBaseDamage = noop, setState = noop, removeAbility = noop,
        },
        onUnitDamaged = function(u, fn) w.damaged[u] = fn; return function() w.damaged[u] = nil end end,
        Hero = { setLevel = noop, setStr = noop, setAgi = noop, setInt = noop,
            getStr = function() return 10 end, getAgi = function() return 10 end, getInt = function() return 10 end },
        Item = { inventorySize = function() return 6 end, inSlot = noop },
        Effect = { burst = noop, floatText = noop, attach = noop, destroy = noop, timed = noop },
        UI = { isAvailable = function() return false end },
        Board = { create = function()
            w.cells = {}
            return { setCell = function(_, row, col, s) w.cells[row .. ":" .. col] = s end, show = noop }
        end },
        Sync = { on = function(name, fn) w.sync[name] = fn end },
        Event = {
            onUnitDeath = function(fn) table.insert(w.deaths, fn) end,
            onSpellEffect = function(_, fn) w.cast = fn end, onChat = noop, on = noop,
            onPickupItem = noop, onDropItem = noop, onUnitAttacked = noop, onHeroLevelUp = noop,
        },
        Timer = {
            countdown = function(_, _, fn) w.timeout = fn; return { cancel = noop } end,
            every = function(t, fn) table.insert(w.timers, { t, fn }); return { cancel = noop } end,
            after = function(t, fn) table.insert(w.delays, { t, fn }); return { cancel = noop } end,
        },
    }
    w.modules["bridge.engine_bridge"] = B
    w.B = B
    return w
end

local function noDefense(w)
    for _, name in ipairs({ "modes.defense", "modules.defense", "modules.ally_base", "modules.enemy_base",
        "modules.wave_director", "config.waves_cfg", "modules.hero_system", "modules.equip_system",
        "ui.hud_tactics_bar", "ui.hud_top_bar", "ui.hud_battle_card", "ui.panel_hero_status", "ui.panel_challenge" }) do
        w.forbidden[name] = true
    end
end

local function fixture(w)
    noDefense(w)
    -- 替身模式只存在于本次内存缓存；模式自己的死亡来源向真实事件总线报告击杀。
    w.modules["config.mode_cfg"] = { active = "fixture" }
    w.modules["modes.fixture"] = {
        init = function()
            table.insert(w.actions, "init")
            w.B.Event.onUnitDeath(function(victim, killer)
                w.load("core.event_bus").emitUnitKill { victim = victim, killer = killer, kind = "normal" }
            end)
        end,
        createHero = function(p, option)
            w.hero = w.B.Unit.create(p, option.id)
            table.insert(w.actions, "hero")
        end,
        onReady = function() table.insert(w.actions, "ready") end,
    }
    w.load("modules.main").start()
end

-- 保留旧图的真实双方基地、选人、英雄创建、装备宠物/守卫；其他玩法和 HUD 只记录生命周期。
local function legacy(w)
    for _, name in ipairs({ "core.unit_marker", "modules.terrain", "modules.ally_ai", "modules.ally_base",
        "modules.shop_upgrade", "modules.skills", "modules.skills.hero_vela", "modules.skills.hero_hawke",
        "modules.skills.hero_passives", "modules.commands", "ui.panel_pet", "ui.native_item_tip", "modules.army",
        "modules.enemy_scaling", "core.hot_reload", "modules.talent_system", "modules.ai_shop",
        "modules.challenge_system", "modules.quest", "ui.hud_tactics_bar", "ui.hud_top_bar",
        "ui.hud_battle_card", "ui.panel_hero_status", "ui.panel_challenge", "modules.wave_director" }) do
        local stub = {}; w.modules[name] = stub
        for _, method in ipairs({ "init", "open", "close", "start" }) do
            stub[method] = function() table.insert(w.actions, name .. "." .. method) end
        end
    end
    w.modules["modules.commands"].getLiveTowerCount = function() return w.liveTowers or 0 end
    w.modules["modules.enemy_scaling"].getSpawnMult = function() return { hp = 1, dmg = 1, armor = 0 } end
    w.modules["modules.skills.hero_passives"].setupForPlayer = noop
    w.load("modules.main").start()
end

local passed, failed = 0, 0
local function spec(name, fn)
    local ok, err = pcall(fn)
    if ok then passed = passed + 1; print("PASS  " .. name)
    else failed = failed + 1; print("FAIL  " .. name .. "\n      " .. tostring(err)) end
end

spec("fixture: hero pick, real damage and native death -> kill, no more settlements after finish", function()
    local w = world({ 0 }); fixture(w)
    eq(table.concat(w.actions, ","), "init", "must wait for the player")
    w.sync.heroPick(0, "2"); w.timeout(); w.load("modules.main").start()
    eq(table.concat(w.actions, ","), "init,hero,ready", "create before ready, once")
    eq(w.hero.id, w.load("config.heroes_cfg").heroSelect.options[2].id, "chosen option")
    local damage, bus, match = w.load("core.damage_pipeline"), w.load("core.event_bus"), w.load("core.match_state")
    local target = w.B.Unit.create(11, "test" )
    local pre, post, kill, oldKill = 0, 0, nil, nil
    bus.on("ON_DAMAGE_PRE", function(ctx) pre = pre + 1; ctx.amount = ctx.amount + 5 end)
    bus.on("ON_DAMAGE_POST", function(ctx) post = post + 1; eq(ctx.finalAmount, 105) end)
    bus.on("ON_UNIT_KILL", function(ctx) assert(not kill, "duplicate kill"); kill = ctx end)
    bus.on("enemy.killed", function(kind) oldKill = kind end)
    local opts = { source = w.hero, target = target, amount = 100, silent = true }
    eq(damage.fire(opts), 105); eq(target.hp, 0); eq(kill.killer, w.hero); eq(kill.victim, target); eq(oldKill, "normal")
    eq(match.isOver(), false); eq(match.finish("fixture_done"), true); eq(match.finish("other"), false)
    eq(match.getResult(), "fixture_done"); eq(match.isOver(), true)
    opts.target = w.B.Unit.create(11, "fresh") -- 仍活着的敌人，不能因目标已死而假绿
    eq(damage.fire(opts), 0); eq(opts.target.hp, 100); eq(pre, 1); eq(post, 1); eq(#w.errors, 0, w.errors[1])
end)

spec("fixture: timeout and empty lobby use the same ready hook exactly once", function()
    for _, users in ipairs({ { 0 }, {} }) do
        local w = world(users); fixture(w)
        if #users > 0 then
            w.timeout(); w.sync.heroPick(0, "2")
            eq(w.hero.id, w.load("config.heroes_cfg").heroSelect.options[1].id)
        end
        w.load("modules.main").start()
        eq(table.concat(w.actions, ","), #users > 0 and "init,hero,ready" or "init,ready")
        eq(#w.errors, 0, w.errors[1])
    end
end)

spec("finishing inside a pre-hit or reaction hook cancels the still-pending native hit", function()
    for _, hook in ipairs({ "ON_DAMAGE_PRE", "ON_ELEMENT_REACT" }) do
        local w = world({}); noDefense(w)
        local bus, match = w.load("core.event_bus"), w.load("core.match_state")
        local source, target = w.B.Unit.create(0, "hero"), w.B.Unit.create(11, "enemy")
        w.load("core.element_system").afterDamage(target, "fire")
        local post = 0
        bus.on(hook, function() match.finish("ended_in_hook") end)
        bus.on("ON_DAMAGE_POST", function() post = post + 1 end)
        eq(w.load("core.damage_pipeline").fire {
            source = source, target = target, amount = 10, element = "frost", silent = true,
        }, 0, hook)
        eq(match.getResult(), "ended_in_hook"); eq(target.hp, 100); eq(post, 0); eq(#w.errors, 0, w.errors[1])
    end
end)

spec("elements and CDR observe the independent terminal state, including pending cooldowns", function()
    local w = world({}); noDefense(w)
    local elements, cdr = w.load("core.element_system"), w.load("core.cdr_manager")
    local u = w.B.Unit.create(0, "Hero")
    elements.afterDamage(u, "fire"); eq(elements.getBuff(u), "fire")
    local casts = 0; w.load("core.event_bus").on("ON_SPELL_CAST", function() casts = casts + 1 end)
    cdr.bind(function() return { cdr = 25 } end, function() return 0 end); cdr.init(); w.cast(u, "A001")
    eq(#w.delays, 1); eq(w.delays[1][1], w.load("config.skills_cfg").skillCooldowns.A001 * 0.75)
    w.load("core.match_state").finish("done")
    w.delays[1][2](); w.cast(u, "A001"); eq(casts, 1); eq(#w.delays, 1); eq(w.abilityAdds, 0)
    eq(elements.beforeDamage(u, "frost", u), 1); elements.afterDamage(u, "frost"); eq(elements.getBuff(u), "fire")
    eq(#w.errors, 0, w.errors[1])
end)

local hudOrder = "ui.hud_tactics_bar.init,ui.hud_top_bar.init,ui.hud_battle_card.init,ui.panel_hero_status.init,ui.panel_challenge.open,ui.panel_challenge.close,modules.wave_director.start"
spec("default defense preserves hero/equipment/pet and starts legacy HUD then Waves on ready", function()
    local w = world({ 0 }); legacy(w)
    eq(w.load("config.mode_cfg").active, "defense")
    local equipment = w.load("modules.equip_system")
    assert(equipment.getPetUnit(), "missing equipment pet")
    local before = table.concat(w.actions, ",")
    assert(before:find("ui.panel_pet.init", 1, true) and before:find("ui.native_item_tip.init", 1, true))
    assert(not before:find("ui.hud_tactics_bar.init", 1, true) and not before:find("modules.wave_director.start", 1, true))
    local n = #w.actions; w.sync.heroPick(0, "1"); w.timeout(); w.load("modules.main").start()
    eq(equipment.getHeroPid(w.load("modules.hero_system").get(0)), 0, "original hero equipment registration")
    eq(table.concat(w.actions, ",", n + 1), hudOrder); eq(#w.errors, 0, w.errors[1])
    local empty = world({}); legacy(empty); eq(table.concat(empty.actions, ","):sub(-#hudOrder), hudOrder)
    eq(#empty.errors, 0, empty.errors[1])
end)

spec("native fallback board reports live towers across the team, not a per-player quota", function()
    local w = world({}); legacy(w)
    local defense = w.load("modules.defense")
    defense.state.playerBuiltTowers[0] = 9 -- make the per-player counter distinct from the team's live roster
    for _, live in ipairs({ 3, 2 }) do
        w.liveTowers = live; defense.refreshBoard()
        eq(w.cells["5:2"], live .. " 座", "team towers without a per-player denominator")
        eq(w.cells["5:1"], "存活箭塔")
    end
end)

for _, first in ipairs({ "victory", "defeat", "external" }) do
    spec("default defense: " .. first .. " locks both castles, legacy flag and board once", function()
        local w = world({}); legacy(w)
        local defense, match = w.load("modules.defense"), w.load("core.match_state")
        local own, enemy = assert(defense.state.baseUnit), assert(w.byType.unpl)
        local result = first == "victory" and "victory" or "defeat"
        local initial = #w.messages
        if first == "external" then eq(match.finish(result), true) else w.die(first == "victory" and enemy or own) end
        eq(match.isOver(), true); eq(match.getResult(), result); eq(defense.state.isGameOver, true)
        eq(defense.state.wavePhase, result == "victory" and "已胜利" or "已失败")
        assert(w.cells["1:2"]:find(defense.state.wavePhase, 1, true)); eq(defense.refreshBoard(), false)
        w.die(own); w.die(enemy); w.die(w.byType.Ucrl); defense.onVictory(); defense.onDefeat()
        eq(#w.messages, initial + 1, "one terminal broadcast; no late resident rewards")
        eq(match.getResult(), result); eq(#w.errors, 0, w.errors[1])
    end)
end

spec("lane crypt reinforcements skip boss groups (including boss-only waves)", function()
    for _, onlyBoss in ipairs({ false, true }) do
        local w = world({}); legacy(w)
        w.B.Unit.issueAttackMove = noop
        w.B.Unit.enumInRange = function() return {} end
        w.B.Util.distance = function() return 0 end -- 驻防英雄仍在各自驻点
        local groups = { { typeId = "laneBoss", isBoss = true, hp = 10, damage = 1, armor = 0, bounty = 10 } }
        if not onlyBoss then groups[2] = { typeId = "laneMob", hp = 10, damage = 1, armor = 0, bounty = 10 } end
        w.load("config.init").waves[1] = { groups = groups }
        w.load("modules.defense").state.currentWave = 1
        for _ = 1, 16 do
            for _, timer in ipairs(w.timers) do if timer[1] == 1 then timer[2]() end end
        end
        eq(w.byType.laneBoss, nil, "a boss belongs to the director, not a crypt")
        eq(w.byType.laneMob ~= nil, not onlyBoss); eq(#w.errors, 0, w.errors[1])
    end
end)

spec("real Equipment guard excludes system hits and is released even when native damage throws", function()
    local w = world({ 0 }); legacy(w); w.sync.heroPick(0, "1")
    local equipment, damage = w.load("modules.equip_system"), w.load("core.damage_pipeline")
    local hero, target = assert(w.load("modules.hero_system").get(0)), w.B.Unit.create(11, "enemy")
    equipment.watchUnit(target)
    local hits = 0; w.load("core.event_bus").on("ON_HERO_ATTACK_HIT", function() hits = hits + 1 end)
    local opts = { source = hero, target = target, amount = 12, type = damage.TYPE_PHYSICAL, silent = true }
    eq(damage.fire(opts), 12); eq(target.hp, 88); eq(hits, 0, "system damage must not proc as a basic attack")
    w.B.Unit.damage(hero, target, 1); eq(hits, 1, "unguarded basic attack")
    opts.type = damage.TYPE_TRUE; w.failNextHit = true
    eq(damage.fire(opts), 0); eq(damage.currentDepth(), 0); eq(#w.errors, 1, w.errors[1])
    assert(w.errors[1]:find("injected native damage failure", 1, true))
    w.B.Unit.damage(hero, target, 1); eq(hits, 2, "exception must not leave Equipment muted")
end)

spec("full native inventory overflows into backup bag; take-out and devour work", function()
    local w = world({ 0 }); legacy(w); w.sync.heroPick(0, "1"); w.timeout(); w.load("modules.main").start()
    local equipment = w.load("modules.equip_system")
    assert(w.load("modules.hero_system").get(0), "hero must exist")
    local itemsCfg = w.load("config.items_cfg")
    local cfg = itemsCfg.items[1]
    local native = {}
    w.B.Item.inventorySize = function() return 6 end
    w.B.Item.inSlot = function(_, pos) return native[pos] end
    w.B.Item.typeId = function(it) return it.id end
    w.B.Item.addById = function() return nil end
    w.B.Item.createAt = function() error("equipment must not drop when backup bag has room") end

    local entry = equipment.acquireNative(0, cfg.id)
    assert(entry ~= nil, "overflow equipment must still be granted")
    eq(#equipment.getBagItems(0), 1, "overflow equipment in backup bag")
    eq(#equipment.getNativeItems(0), 0, "native inventory still full")

    local item = { id = cfg.itemTypeId }
    w.B.Item.addById = function() return item end
    native[0] = item
    eq(equipment.takeOutFromBag(0, 1), true)
    eq(#equipment.getBagItems(0), 0, "bag emptied after take-out")
    eq(#equipment.getNativeItems(0), 1, "equipment visible in native inventory")

    -- 吞噬备用背包装备：需要一颗吞噬丹
    native[0] = nil
    w.B.Item.addById = function() return nil end
    assert(equipment.acquireNative(0, cfg.id) ~= nil)
    eq(#equipment.getBagItems(0), 1)
    native[0] = { id = itemsCfg.devourPill.typeId }
    w.B.Item.removeFromSlot = function(_, pos)
        local it = native[pos]
        native[pos] = nil
        return it
    end
    w.B.Item.destroy = noop
    eq(equipment.devourFromBag(0, 1), true)
    eq(#equipment.getBagItems(0), 0, "devoured bag entry removed")
    eq(#equipment.getCollection(0), 1, "devour collection gains entry")
end)

print(string.format("mode_spec: %d passed, %d failed", passed, failed))
if failed ~= 0 then os.exit(1) end
