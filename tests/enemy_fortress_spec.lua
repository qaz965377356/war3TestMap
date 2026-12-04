-- 敌方要塞前哨防线、产线复仇 BOSS 与主城半血魔神锁血回归测试（EF1-EF3）
-- 运行：lua tests/enemy_fortress_spec.lua
package.path = "scripts/?.lua;scripts/?/init.lua;" .. package.path

local function noop() end
local function identity(x) return x end
local function eq(actual, expected, label)
    assert(actual == expected, (label or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function makeWorld(userIds)
    userIds = userIds or { 0 }
    local nextHid = 100
    local w = {
        modules = {},
        units = {},
        deaths = {},
        damaged = {},
        timers = {},
        delays = {},
        messages = {},
        drops = {},
        orders = {},
        destroyedFx = {},
        talentsGranted = 0,
        nextFx = 1,
    }
    local env = setmetatable({}, { __index = _G })
    function w.load(name)
        if w.modules[name] == nil then
            local path = assert(package.searchpath(name, package.path), "missing module: " .. name)
            w.modules[name] = assert(loadfile(path, "t", env))(name) or true
        end
        return w.modules[name]
    end
    env.require = w.load

    function w.die(u, killer)
        if u == nil or u.dead then
            return
        end
        u.dead = true
        u.hp = 0
        for i = 1, #w.deaths do
            w.deaths[i](u, killer)
        end
    end

    local function nativeHit(src, dst, amount)
        if dst == nil or dst.dead or dst.hp <= 0 or dst.invulnerable then
            return
        end
        if w.damaged[dst] then
            w.damaged[dst](amount, src, dst)
        end
        if dst.invulnerable then
            return
        end
        dst.hp = dst.hp - amount
        if dst.hp <= 0 then
            w.die(dst, src)
        end
    end

    function w.nativeAttack(src, dst, amount)
        nativeHit(src, dst, amount)
    end

    function w.flushDelays()
        local list = w.delays
        w.delays = {}
        for i = 1, #list do
            list[i][2]()
        end
    end

    function w.tickOneSecond()
        for i = 1, #w.timers do
            if w.timers[i][1] == 1.0 then
                w.timers[i][2]()
            end
        end
    end

    local B = {
        Log = { info = noop, warn = noop, error = noop },
        CONST = { PLAYER_SLOT_STATE_PLAYING = 1 },
        Util = {
            colorText = function(_, s) return s end,
            safePairs = pairs,
            s2id = identity,
            id2s = identity,
            polarOffset = function(x, y, dist, deg)
                local rad = math.rad(deg or 0)
                return x + dist * math.cos(rad), y + dist * math.sin(rad)
            end,
            distance = function(x1, y1, x2, y2)
                return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
            end,
        },
        Player = {
            get = identity,
            idOf = identity,
            name = tostring,
            owner = function(u) return u and u.owner or 0 end,
            activeUsers = function() return userIds end,
            isUser = function(p)
                for i = 1, #userIds do
                    if userIds[i] == p then return true end
                end
                return false
            end,
            forEachUser = function(fn)
                for i = 1, #userIds do fn(userIds[i], userIds[i]) end
            end,
            slotState = function() return 1 end,
            broadcast = function(s) w.messages[#w.messages + 1] = s end,
            msg = noop,
            pingMinimap = noop,
            addGold = function(_, g) w.goldAdded = (w.goldAdded or 0) + g end,
        },
        Unit = {
            create = function(p, id, x, y, facing)
                nextHid = nextHid + 1
                local u = {
                    hid = nextHid,
                    owner = p,
                    id = id,
                    x = x or 0,
                    y = y or 0,
                    facing = facing or 270,
                    hp = 1000,
                    maxHp = 1000,
                    damage = 50,
                    armor = 0,
                    invulnerable = false,
                }
                w.units[#w.units + 1] = u
                return u
            end,
            handleId = function(u) return u.hid end,
            damage = nativeHit,
            damageTrue = nativeHit,
            isAlive = function(u) return u ~= nil and u.hp > 0 end,
            isEnemy = function(u, p) return u.owner ~= p end,
            isStructure = function(u)
                return u.id == "unpl" or u.id == "usep" or u.id == "uaod" or u.id == "uslh"
                    or u.id == "ubon" or u.id == "ndke" or u.id == "uzg1" or u.id == "uzg2"
            end,
            isHero = function(u) return u.id:match("^%u") ~= nil end,
            getXY = function(u) return u.x, u.y end,
            typeId = function(u) return u.id end,
            getHp = function(u) return u.hp end,
            setHp = function(u, hp) u.hp = hp end,
            getMaxHp = function(u) return u.maxHp end,
            heal = function(u, amt) u.hp = math.min(u.maxHp, u.hp + amt) end,
            setInvulnerable = function(u, flag) u.invulnerable = flag and true or false end,
            setBaseDamage = function(u, dmg) u.damage = dmg end,
            setStats = function(u, s)
                if s.maxHp then u.hp, u.maxHp = s.maxHp, s.maxHp end
                if s.damage then u.damage = s.damage end
                if s.armor then u.armor = s.armor end
                if s.scale then u.scale = s.scale end
            end,
            issueAttackMove = function(u, tx, ty)
                w.orders[#w.orders + 1] = { unit = u, tx = tx, ty = ty }
            end,
            issueMove = noop,
            issueAttackTarget = noop,
            enumInRange = function() return {} end,
            getAbilityLevel = function() return 0 end,
            getState = function() return 500 end,
        },
        onUnitDamaged = function(u, fn)
            w.damaged[u] = fn
            return function() w.damaged[u] = nil end
        end,
        Hero = { setLevel = function(u, lv) u.level = lv end },
        Effect = {
            burst = noop,
            floatText = noop,
            timed = noop,
            attach = function(path, u, pt)
                local fx = { id = w.nextFx, path = path, unit = u, pt = pt }
                w.nextFx = w.nextFx + 1
                return fx
            end,
            destroy = function(fx)
                if fx ~= nil then
                    w.destroyedFx[fx.id] = true
                end
            end,
        },
        Event = {
            onUnitDeath = function(fn) w.deaths[#w.deaths + 1] = fn end,
        },
        Timer = {
            every = function(t, fn) w.timers[#w.timers + 1] = { t, fn }; return { cancel = noop } end,
            after = function(t, fn) w.delays[#w.delays + 1] = { t, fn }; return { cancel = noop } end,
        },
    }

    w.modules["bridge.engine_bridge"] = B
    w.modules["core.unit_marker"] = { attach = noop }
    w.modules["modules.equip_system"] = {
        watchUnit = noop,
        dropFromKill = function(_, victim, kind)
            w.drops[#w.drops + 1] = { victim = victim, kind = kind }
        end,
    }
    w.modules["modules.talent_system"] = {
        grantGoldToAll = function()
            w.talentsGranted = w.talentsGranted + 1
        end,
    }
    w.modules["modules.defense"] = {
        state = { currentWave = 4, isGameOver = false },
        onVictory = function()
            w.victory = true
            w.modules["modules.defense"].state.isGameOver = true
            w.load("core.match_state").finish("victory")
        end,
    }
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

spec("EF1: 6 forward towers + 2 rear towers spawn symmetrically with high attack and multiplayer scaling", function()
    local w1 = makeWorld({ 0 })
    w1.load("modules.enemy_base").init()

    local forward = {}
    local rear = {}
    local necropolis
    for _, u in ipairs(w1.units) do
        if u.id == "uzg1" or u.id == "uzg2" then
            if u.y < 2600 then
                forward[#forward + 1] = u
            else
                rear[#rear + 1] = u
            end
        elseif u.id == "unpl" then
            necropolis = u
        end
    end
    eq(#forward, 6, "6 forward enemy fortress towers")
    eq(#rear, 2, "2 rear enemy fortress towers")
    eq(necropolis.maxHp, 14000, "1P necropolis maxHp remains 14000")

    local frostCount = 0
    for _, t in ipairs(forward) do
        assert(t.damage >= 195, "forward tower damage >= 195, got " .. tostring(t.damage))
        assert(t.armor >= 12, "forward tower armor >= 12")
        if t.id == "uzg2" then frostCount = frostCount + 1 end
    end
    eq(frostCount, 2, "2 flank Nerubian frost towers (uzg2)")

    -- 4 人缩放下前哨塔攻防与血量同步放大
    local w4 = makeWorld({ 0, 1, 2, 3 })
    w4.load("modules.enemy_base").init()
    local scaledGate
    for _, u in ipairs(w4.units) do
        if u.id == "uzg1" and u.y == 2240 then
            scaledGate = u
            break
        end
    end
    assert(scaledGate ~= nil, "4P gate tower exists")
    assert(math.abs(scaledGate.maxHp - 4600 * 2.80) < 0.1, "4P gate tower maxHp scaled 2.8x")
    assert(math.abs(scaledGate.damage - 250 * 1.36) < 0.1, "4P gate tower damage scaled 1.36x")
end)

spec("EF2: destroying each production building spawns its themed retaliation boss once and orders attack-move", function()
    local w = makeWorld({ 0 })
    local EnemyBase = w.load("modules.enemy_base")
    EnemyBase.init()
    local killer = w.B.Unit.create(0, "H000", 0, 0)

    local buildings = {}
    local laneCrypts = {}
    for _, u in ipairs(w.units) do
        if u.id == "usep" and u.y == 2500 then buildings.crypt = u
        elseif u.id == "uaod" then buildings.altar = u
        elseif u.id == "uslh" then buildings.abattoir = u
        elseif u.id == "ubon" then buildings.boneyard = u
        elseif u.id == "ndke" then buildings.portal = u
        elseif u.id == "usep" and u.y < 2200 then laneCrypts[#laneCrypts + 1] = u
        end
    end
    eq(#laneCrypts, 3, "3 lane crypts created")

    local expected = {
        { u = buildings.crypt,    id = "Ucrl", talent = true },
        { u = buildings.altar,    id = "Ulic", talent = true },
        { u = buildings.abattoir, id = "uabo", talent = true },
        { u = buildings.boneyard, id = "ufro", talent = true },
        { u = buildings.portal,   id = "ninf", talent = true },
        { u = laneCrypts[1],      id = "Udea", talent = false },
        { u = laneCrypts[2],      id = "Udre", talent = false },
        { u = laneCrypts[3],      id = "Ulic", talent = false },
    }

    for idx, entry in ipairs(expected) do
        local beforeCount = #w.units
        local beforeTalents = w.talentsGranted
        w.die(entry.u, killer)
        eq(#w.units, beforeCount + 1, "building " .. idx .. " spawns 1 retaliation boss")
        local spawned = w.units[#w.units]
        eq(spawned.id, entry.id, "building " .. idx .. " boss id")
        eq(spawned.x, entry.u.x, "spawns at destroyed building X")
        eq(spawned.y, entry.u.y, "spawns at destroyed building Y")
        local lastOrder = w.orders[#w.orders]
        eq(lastOrder.unit, spawned, "boss ordered to attack-move")
        eq(lastOrder.tx, 0, "target base X")
        eq(lastOrder.ty, -350, "target base Y")

        -- 击杀复仇 BOSS：掉落 boss 装备，仅主城产线给金卡，且不进入祭坛复活
        w.die(spawned, killer)
        eq(w.drops[#w.drops].kind, "boss", "retaliation boss drops boss loot")
        eq(w.talentsGranted, beforeTalents + (entry.talent and 1 or 0), "gold talent rule for building " .. idx)
    end

    -- 推进 100 秒也不应复活任何复仇 BOSS
    local countAfter = #w.units
    for _ = 1, 100 do
        w.tickOneSecond()
    end
    eq(#w.units, countAfter, "retaliation bosses never queue for altar respawn")
end)

spec("EF3-A: Damage.fire overkill at 50% locks necropolis invulnerable, spawns Nplh demon boss, and unlocks on kill", function()
    local w = makeWorld({ 0 })
    local Damage = w.load("core.damage_pipeline")
    local EnemyBase = w.load("modules.enemy_base")
    EnemyBase.init()

    local hero = w.B.Unit.create(0, "H001", 0, 2400)
    local necropolis
    for _, u in ipairs(w.units) do
        if u.id == "unpl" then necropolis = u break end
    end
    assert(necropolis ~= nil, "necropolis exists")

    -- 高于 50% 的伤害不触发无敌
    Damage.fire { source = hero, target = necropolis, amount = 4000, type = Damage.TYPE_TRUE, silent = true }
    eq(necropolis.hp, 10000, "above 50% takes full damage")
    eq(necropolis.invulnerable, false, "not invulnerable above 50%")

    -- 单发巨额溢伤（12000）试图秒杀：截断至 50% (7000) 并立即无敌 + 召唤 Nplh
    local countBefore = #w.units
    Damage.fire { source = hero, target = necropolis, amount = 12000, type = Damage.TYPE_TRUE, silent = true }
    eq(necropolis.hp, 7000, "necropolis clamped cleanly at 50% HP (7000)")
    eq(necropolis.invulnerable, true, "necropolis becomes invulnerable")
    assert(not w.victory, "cannot skip demon phase via one-shot overkill")
    eq(#w.units, countBefore + 1, "demon boss spawned")
    local demon = w.units[#w.units]
    eq(demon.id, "Nplh", "demon boss is Nplh Pit Lord")

    -- 无敌期间后续 Damage.fire 被拦截取消
    local blocked = Damage.fire { source = hero, target = necropolis, amount = 5000, type = Damage.TYPE_TRUE, silent = true }
    eq(blocked, 0, "subsequent Damage.fire cancelled while locked")
    eq(necropolis.hp, 7000, "hp unchanged while locked")

    -- 恶魔半血狂暴并召唤 2 只地狱火
    demon.hp = demon.maxHp * 0.45
    local beforeSummon = #w.units
    w.tickOneSecond()
    eq(#w.units, beforeSummon + 2, "demon boss summons 2 infernals at <=50% HP")

    -- 击杀深渊魔王：破盾解除无敌、销毁护盾特效、掉落 finalboss + 金卡，之后主城可被摧毁获胜
    local talentsBefore = w.talentsGranted
    w.die(demon, hero)
    eq(necropolis.invulnerable, false, "invulnerable lifted after demon boss dies")
    eq(w.destroyedFx[1], true, "shield VFX destroyed")
    eq(w.drops[#w.drops].kind, "finalboss", "demon boss drops finalboss loot")
    eq(w.talentsGranted, talentsBefore + 1, "demon boss grants gold talent")

    -- 不二次触发半血无敌，直接击碎主城获胜
    Damage.fire { source = hero, target = necropolis, amount = 8000, type = Damage.TYPE_TRUE, silent = true }
    eq(necropolis.hp, 0, "necropolis takes lethal damage after shield breaks")
    eq(w.victory, true, "victory triggered once necropolis dies")
end)

spec("EF3-B: native auto-attack lethal overkill saves necropolis at 50% HP and softlock fallback unlocks if demon disappears", function()
    local w = makeWorld({ 0 })
    w.load("modules.enemy_base").init()
    local attacker = w.B.Unit.create(0, "H002", 0, 2400)
    local necropolis
    for _, u in ipairs(w.units) do
        if u.id == "unpl" then necropolis = u break end
    end

    -- 满血直接遭受原生 20000 致命伤害（模拟极端高攻/攻城车秒杀）
    w.nativeAttack(attacker, necropolis, 20000)
    w.flushDelays()
    eq(necropolis.invulnerable, true, "native lethal hit still triggers invulnerability")
    eq(necropolis.hp, 7000, "native lethal hit clamped to 50% HP")
    assert(not w.victory, "native lethal hit cannot bypass demon phase")

    local demon = w.units[#w.units]
    eq(demon.id, "Nplh", "demon boss spawned on native hit")

    -- 模拟魔神未走死亡回调而异常消失：productionTick 兜底解锁防卡关
    demon.hp = 0
    w.tickOneSecond()
    eq(necropolis.invulnerable, false, "productionTick fallback unlocks shield if demon missing")
end)

spec("EF2/EF3 negative: post-victory building death spawns no retaliation boss", function()
    local w = makeWorld({ 0 })
    w.load("modules.enemy_base").init()
    local defense = w.load("modules.defense")
    defense.state.isGameOver = true
    local crypt
    for _, u in ipairs(w.units) do
        if u.id == "usep" and u.y == 2500 then crypt = u break end
    end
    local countBefore = #w.units
    w.die(crypt, nil)
    eq(#w.units, countBefore, "no retaliation boss spawns after game over")
end)

print(string.format("enemy_fortress_spec: %d passed, %d failed", passed, failed))
if failed ~= 0 then
    os.exit(1)
end
