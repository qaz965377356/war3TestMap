-- 跨类型玩法无防守依赖验证（FW5 / FW6）：肉鸽爬塔（含真实 HeroGale 技能）、纯物理生存、2v2 对抗
package.path = "scripts/?.lua;scripts/?/init.lua;" .. package.path

local function noop() end
local function eq(actual, expected, label)
    assert(actual == expected, (label or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function createWorld(opts)
    opts = opts or {}
    local users = opts.users or { 0 }
    local serverStore = opts.serverStore or {}
    local nextHid = 200
    local w = {
        now = 0,
        modules = {},
        forbidden = {},
        errors = {},
        units = {},
        deaths = {},
        spellHandlers = {},
        timers = {},
        sync = {},
        damaged = {},
        alliances = {},
        destroyedFx = {},
        hits = {},
    }
    -- 严苛防守隔离校验：多玩法场景绝对不允许触碰防守模式任何业务模块
    for _, bad in ipairs({
        "modes.defense", "modules.defense", "modules.ally_base", "modules.enemy_base",
        "modules.wave_director", "modules.equip_system", "modules.hero_system",
        "modules.hero_select", "config.waves_cfg",
    }) do
        w.forbidden[bad] = true
    end

    local env = setmetatable({}, { __index = _G })
    function w.load(name)
        if w.forbidden[name] then
            error("forbidden defense dependency in multi-genre mode: " .. name, 2)
        end
        if w.modules[name] == nil then
            local path = assert(package.searchpath(name, package.path), "missing module: " .. name)
            w.modules[name] = assert(loadfile(path, "t", env))(name) or true
        end
        return w.modules[name]
    end
    env.require = w.load

    local function dist(x1, y1, x2, y2)
        return math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    end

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

    local B
    local function dealDamage(src, dst, amt, isMagic)
        if dst == nil or dst.hp <= 0 then return end
        w.hits[#w.hits + 1] = { source = src, target = dst, amount = amt, isMagic = isMagic == true }
        if w.damaged[dst] then w.damaged[dst](amt, src, dst) end
        dst.hp = dst.hp - amt
        if dst.hp <= 0 then
            dst.hp = 0
            for i = 1, #w.deaths do
                w.deaths[i](dst, src)
            end
        end
    end

    B = {
        DEBUG_MODE = true,
        Log = { info = noop, warn = noop, error = function(m) w.errors[#w.errors + 1] = m end },
        CONST = { UNIT_STATE_MANA = 2, UNIT_STATE_MAX_MANA = 3 },
        Util = {
            safePairs = pairs,
            s2id = function(s) return s end,
            id2s = function(s) return s end,
            colorText = function(_, s) return s end,
            angleBetween = function(x1, y1, x2, y2) return math.deg(math.atan(y2 - y1, x2 - x1)) end,
            polarOffset = function(x, y, r, deg)
                local rad = math.rad(deg)
                return x + r * math.cos(rad), y + r * math.sin(rad)
            end,
            directionTo = function(x1, y1, x2, y2, eps)
                local dx, dy = x2 - x1, y2 - y1
                local d = math.sqrt(dx * dx + dy * dy)
                if d < (eps or 0.001) then return 0, 0, 0 end
                return dx / d, dy / d, d
            end,
            corridorProjection = function(ox, oy, dx, dy, px, py)
                local rx, ry = px - ox, py - oy
                return rx * dx + ry * dy, -rx * dy + ry * dx
            end,
            clamp = function(v, lo, hi)
                if v < lo then return lo end
                if v > hi then return hi end
                return v
            end,
        },
        Player = {
            get = function(i) return i end,
            idOf = function(p) return p end,
            owner = function(u) return u and u.owner or 0 end,
            activeUsers = function() return users end,
            forEachUser = function(fn) for i = 1, #users do fn(users[i], i) end end,
            localPlayer = function() return users[1] end,
            isLocal = function(p) return p == users[1] end,
            setAlliance = function(a, b, allied)
                w.alliances[#w.alliances + 1] = { a = a, b = b, allied = allied }
            end,
            msg = noop,
            broadcast = noop,
        },
        Unit = {
            create = function(p, id, x, y, facing)
                nextHid = nextHid + 1
                local u = {
                    hid = nextHid,
                    owner = p,
                    id = id,
                    hp = 500,
                    maxHp = 500,
                    dmg = 30,
                    spd = 320,
                    level = 5,
                    str = 20,
                    agi = 40,
                    int = 15,
                    x = x or 0,
                    y = y or 0,
                    facing = facing or 270,
                    structure = false,
                    invuln = false,
                    abilities = { A009 = 1, A010 = 1, A011 = 1, A012 = 1 },
                }
                w.units[u] = true
                return u
            end,
            remove = function(u)
                u.hp = 0
                w.units[u] = nil
            end,
            kill = function(u)
                u.hp = 0
                for i = 1, #w.deaths do w.deaths[i](u, nil) end
            end,
            handleId = function(u) return u and u.hid or 0 end,
            typeId = function(u) return u and u.id or "" end,
            isAlive = function(u) return u ~= nil and u.hp > 0 and w.units[u] ~= nil end,
            isHero = function(u) return type(u.id) == "string" and u.id:match("^%u") ~= nil end,
            isStructure = function(u) return u.structure == true end,
            isEnemy = function(u, p)
                local Team = w.modules["core.team"]
                if Team ~= nil and Team.getPlayerTeam(u.owner) ~= nil and Team.getPlayerTeam(p) ~= nil then
                    return Team.areEnemies(u.owner, p)
                end
                return u.owner ~= p
            end,
            getXY = function(u) return u.x, u.y end,
            setXY = function(u, x, y) u.x, u.y = x, y end,
            setFacing = function(u, deg) u.facing = deg end,
            setInvulnerable = function(u, flag) u.invuln = flag == true end,
            setAnimation = noop,
            getHp = function(u) return u.hp end,
            getMaxHp = function(u) return u.maxHp end,
            setHp = function(u, hp) u.hp = math.max(0, math.min(u.maxHp, hp)) end,
            setMaxHp = function(u, mh, fill)
                u.maxHp = mh
                if fill then u.hp = mh end
            end,
            heal = function(u, amt) u.hp = math.min(u.maxHp, u.hp + (amt or 0)) end,
            getState = function(u, st)
                if st == 0 then return u.dmg end
                return 0
            end,
            baseDamageState = function() return 0 end,
            setBaseDamage = function(u, d) u.dmg = d end,
            getMoveSpeed = function(u) return u.spd end,
            setMoveSpeed = function(u, s) u.spd = s end,
            getAbilityLevel = function(u, id) return (u.abilities and u.abilities[id]) or 0 end,
            addAbility = function(u, id) u.abilities[id] = 1 end,
            removeAbility = function(u, id) u.abilities[id] = nil end,
            enumInRange = function(x, y, r, filter)
                local out = {}
                for u in pairs(w.units) do
                    if dist(x, y, u.x, u.y) <= r and (filter == nil or filter(u)) then
                        out[#out + 1] = u
                    end
                end
                return out
            end,
            damage = function(src, dst, amt) dealDamage(src, dst, amt, true) end,
            damageTrue = function(src, dst, amt) dealDamage(src, dst, amt, false) end,
            reviveHero = function(u, x, y) u.hp = u.maxHp; u.x, u.y = x, y end,
        },
        Hero = {
            getLevel = function(u) return u.level or 1 end,
            getAttr = function(u, k) return u[k] or 10 end,
            setAttr = function(u, k, v) u[k] = v end,
            getStr = function(u) return u.str end,
            getAgi = function(u) return u.agi end,
            getInt = function(u) return u.int end,
            setStr = function(u, v) u.str = v end,
            setAgi = function(u, v) u.agi = v end,
            setInt = function(u, v) u.int = v end,
        },
        Effect = {
            create = function(path, x, y) return { path = path, x = x, y = y } end,
            move = function(fx, x, y) if fx then fx.x, fx.y = x, y end end,
            destroy = function(fx) w.destroyedFx[#w.destroyedFx + 1] = fx end,
            timed = noop,
            onUnit = noop,
            burst = noop,
            floatText = noop,
        },
        Event = {
            onUnitDeath = function(fn) w.deaths[#w.deaths + 1] = fn end,
            onSpellEffect = function(id, fn) w.spellHandlers[id] = fn end,
            onChat = noop,
            onEsc = noop,
            emit = noop,
        },
        onUnitDamaged = function(u, fn)
            w.damaged[u] = fn
            return function() w.damaged[u] = nil end
        end,
        Sync = {
            on = function(k, fn) w.sync[k] = fn end,
            send = function(k, payload) if w.sync[k] then w.sync[k](users[1], payload) end end,
        },
        UI = { isAvailable = function() return false end },
        Timer = {
            after = function(sec, fn) return addTimer(sec, false, fn) end,
            every = function(sec, fn) return addTimer(sec, true, fn) end,
        },
        Archive = {
            isServerAvailable = function() return true end,
            loadServer = function(p, key)
                local ps = serverStore[p]
                if ps ~= nil and ps[key] ~= nil then return ps[key], 0 end
                return nil, -1
            end,
            saveServer = function(p, key, v)
                serverStore[p] = serverStore[p] or {}
                serverStore[p][key] = v
                return true
            end,
            isLocalFallbackAllowed = function() return false end,
        },
        PlaySoundAt = noop,
        setAbilityArt = noop,
        setAbilityTip = noop,
        setAbilityUberTip = noop,
    }
    w.modules["bridge.engine_bridge"] = B
    w.B = B
    return w
end

local passed, failed = 0, 0
local function spec(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print("PASS  " .. name)
    else
        failed = failed + 1
        print("FAIL  " .. name .. "\n      " .. tostring(err))
    end
end

spec("Roguelike tower climb runs via mode.start + real HeroGale + Draft + Relic + Meta with zero defense modules", function()
    local store = {}
    local w = createWorld({ users = { 0 }, serverStore = store })

    -- 注册肉鸽爬塔模式（仅使用 L1 core + L2 systems + ui_core + HeroGale 技能）
    local galeHero
    local relicPreHits = 0
    local proc
    w.modules["config.mode_cfg"] = { active = "tower_roguelike" }
    w.modules["modes.tower_roguelike"] = {
        start = function()
            local Team = w.load("core.team")
            local Proc = w.load("core.procedure")
            local Projectile = w.load("core.projectile")
            local Match = w.load("core.match_state")
            local Entity = w.load("core.entity")
            local Meta = w.load("systems.meta_progression")
            local HeroRegistry = w.load("systems.hero_registry")
            local Arena = w.load("systems.arena_spawner")
            local Draft = w.load("systems.draft_system")
            local Relics = w.load("systems.relic_system")
            local Gale = w.load("modules.skills.hero_gale")

            Entity.init()
            Team.presetPvE({ 0 }, { 12 }, { allySpawns = { { x = 0, y = 0 } } })
            Meta.init({ mapKey = "tower_roguelike", maxClears = 50, allStatsPerClear = 2 })
            Relics.define({
                id = "blade_seal",
                name = "剑印",
                attrs = { dmg = 50 },
                onDamagePre = function(ev)
                    relicPreHits = relicPreHits + 1
                    ev.amount = ev.amount + 200
                end,
            })
            Draft.registerPool("floor_blessings", {
                {
                    id = "pick_blade_seal",
                    title = "炽风剑印",
                    desc = "攻击+50，技能增伤+200",
                    rarity = 4,
                    apply = function(pid)
                        Relics.grant(pid, "blade_seal", 1)
                    end,
                },
            })
            HeroRegistry.register({
                id = "H002",
                unitType = "H002",
                name = "疾风·千刃",
                primary = "agi",
                initFn = function() Gale.init() end,
            })
            galeHero = HeroRegistry.spawnHero(0, { id = "H002" })

            proc = Proc.create("tower")
            proc:add("room_1", {
                onEnter = function()
                    -- 发射一枚残留弹道（检验切房清理）并刷第 1 间怪
                    Projectile.launch({
                        source = galeHero,
                        targetX = 900, targetY = 0,
                        speed = 100,
                        scope = "room_1",
                        model = "orphan.mdx",
                    })
                    Arena.startRoom({
                        scope = "room_1",
                        waves = { { unitType = "u_mob", count = 1, x = 150, y = 0, hp = 120 } },
                        onClear = function()
                            proc:dispatch("room_cleared")
                        end,
                    })
                end,
                onEvent = function(_, evt)
                    if evt == "room_cleared" then
                        Arena.cleanupRoom("room_1")
                        proc:transition("draft")
                    end
                end,
            }):add("draft", {
                onEnter = function()
                    Draft.roll(0, { poolId = "floor_blessings", count = 1 })
                end,
                onEvent = function(_, evt)
                    if evt == "draft_picked" then
                        proc:transition("room_2")
                    end
                end,
            }):add("room_2", {
                onEnter = function()
                    Arena.startRoom({
                        scope = "room_2",
                        waves = { { unitType = "u_boss", count = 1, x = 250, y = 0, hp = 100 } },
                        onClear = function()
                            Match.finish("victory")
                        end,
                    })
                end,
            })
            proc:start("room_1")
        end,
    }

    w.load("modules.main").start()
    eq(proc:current(), "room_1")
    -- 用真实 Gale Q 技能（A009 瞬影拔刀斩）斩杀 room_1 敌人
    w.spellHandlers["A009"](galeHero, nil, 300, 0)
    w.advance(0.5)
    eq(proc:current(), "draft", "clearing room_1 transitions cleanly to draft")
    eq(#w.destroyedFx, 1, "orphan projectile effect cleaned when leaving room_1")

    -- 通过 UiSync 请求完成 3 选 1 拾取遗物并进入 room_2
    w.sync["draft_pick"](0, { index = 1 })
    proc:dispatch("draft_picked")
    eq(proc:current(), "room_2")
    assert(galeHero.dmg >= 80, "relic +50 dmg applied onto Gale via StatApplier")

    -- room_2 用统一伤害管线触发遗物 onDamagePre 击杀 Boss 通关并存盘
    local bossList = w.load("core.entity").listByScope("room_2")
    eq(#bossList, 1)
    w.load("core.damage_pipeline").fire({ source = galeHero, target = bossList[1], amount = 50, silent = true })
    assert(relicPreHits >= 1, "relic onDamagePre fired in roguelike combat")
    eq(w.load("core.match_state").getResult(), "victory")
    eq(w.load("systems.meta_progression").getRecord(0).clears, 1, "roguelike victory persisted to archive")
    eq(#w.errors, 0, w.errors[1])
end)

spec("Survival mode runs without elements (ElementPlugin disabled) and without defense modules", function()
    local w = createWorld({ users = { 0, 1 } })
    w.modules["config.mode_cfg"] = { active = "survival_phys" }
    w.modules["modes.survival_phys"] = {
        start = function()
            local Team = w.load("core.team")
            local Elem = w.load("systems.element_plugin")
            local Arena = w.load("systems.arena_spawner")
            local HeroReg = w.load("systems.hero_registry")
            local Damage = w.load("core.damage_pipeline")
            local Match = w.load("core.match_state")

            Elem.disable()
            Team.presetFFA({ 0, 1 })
            HeroReg.register({ id = "H_SURV", unitType = "H001", name = "幸存者" })
            local h0 = HeroReg.spawnHero(0, { id = "H_SURV", x = 0, y = 0 })
            local mobs = Arena.startRoom({
                scope = "surv_w1",
                owner = 12,
                waves = { { unitType = "n_zomb", count = 2, x = 200, y = 0, hp = 500 } },
            })
            -- 虽然带了 element 字段，但 Elem.disable() 后绝不挂火/触发双倍融化
            Damage.fire({ source = h0, target = mobs[1], amount = 100, element = "fire", silent = true })
            eq(w.load("core.element_system").getBuff(mobs[1]), nil, "disabled element system attaches no buff")
            Damage.fire({ source = h0, target = mobs[1], amount = 100, element = "frost", silent = true })
            eq(mobs[1].hp, 300, "no melt multiplier when ElementPlugin disabled")
            eq(Match.finish("survived"), true)
        end,
    }
    w.load("modules.main").start()
    eq(w.load("core.match_state").getResult(), "survived")
    eq(#w.errors, 0, w.errors[1])
end)

spec("2v2 PvP mode enforces team alliances and unit-keyed AttrManager isolation", function()
    local w = createWorld({ users = { 0, 1, 2, 3 } })
    w.modules["config.mode_cfg"] = { active = "pvp_2v2" }
    w.modules["modes.pvp_2v2"] = {
        start = function()
            local Team = w.load("core.team")
            local Attr = w.load("core.attr_manager")
            local StatApplier = w.load("core.stat_applier")
            local Damage = w.load("core.damage_pipeline")
            local Match = w.load("core.match_state")

            Team.presetTwoTeams({ 0, 1 }, { 2, 3 }, {
                spawnsA = { { x = -1200, y = 0 } },
                spawnsB = { { x = 1200, y = 0 } },
            })
            local u0 = w.B.Unit.create(0, "H_A1", -1200, 0)
            local u1 = w.B.Unit.create(1, "H_A2", -1100, 0)
            local u2 = w.B.Unit.create(2, "H_B1", 1200, 0)
            eq(w.B.Unit.isEnemy(u1, 0), false, "same team players are allies")
            eq(w.B.Unit.isEnemy(u2, 0), true, "opposite teams are enemies")

            -- 按单位句柄挂载独立属性源并单向应用
            Attr.setApplier(function(unit, total) StatApplier.apply(unit, total) end)
            StatApplier.registerUnit(u0, { primary = "str", primaryDmgMult = 2 })
            StatApplier.registerUnit(u2, { primary = "agi", primaryDmgMult = 2 })
            Attr.setSource(u0, "pvp_tier", { str = 10, hp = 200 })
            Attr.setSource(u2, "pvp_tier", { agi = 5 })
            Attr.recalc(u0)
            Attr.recalc(u2)
            eq(u0.maxHp, 700)
            eq(u2.maxHp, 500)

            -- 友军攻击不扣血（若业务判断 isEnemy），敌军击杀后决出胜负
            Damage.fire({ source = u0, target = u2, amount = 500, silent = true })
            eq(u2.hp, 0)
            eq(Match.finish("team_a_win"), true)
        end,
    }
    w.load("modules.main").start()
    eq(w.load("core.match_state").getResult(), "team_a_win")
    eq(#w.errors, 0, w.errors[1])
end)

print(string.format("\nmulti_genre_spec: %d passed, %d failed", passed, failed))
if failed > 0 then
    os.exit(1)
end
