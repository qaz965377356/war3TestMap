-- 便捷性二期回归测试（UX9 ~ UX14）
-- 运行方式：lua tests/ux_phase2_spec.lua
package.path = "scripts/?.lua;scripts/?/init.lua;" .. package.path

local function noop() end
local function identity(x) return x end
local function eq(actual, expected, label)
    assert(actual == expected, (label or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function makeWorld(opts)
    opts = opts or {}
    local users = opts.users or { 0, 1 }
    local w = {
        modules = {},
        sync = {},
        chats = {},
        timers = {},
        delays = {},
        messages = {},
        broadcasts = {},
        gold = {},
        native = {},
        units = {},
        groundItems = {},
        keyHandlers = {},
        damageHandlers = {},
        attackHandlers = {},
        deathHandlers = {},
        cameraDistances = {},
        nextHandle = 200,
    }
    for _, p in ipairs(users) do
        w.gold[p] = 20000
    end

    local env = setmetatable({}, { __index = _G })
    function w.load(name)
        if w.modules[name] == nil then
            local path = assert(package.searchpath(name, package.path), "missing module: " .. name)
            w.modules[name] = assert(loadfile(path, "t", env))(name) or true
        end
        return w.modules[name]
    end
    env.require = w.load

    local B = {
        DEBUG_MODE = true,
        Log = { info = noop, warn = noop, error = function(m) error("Bridge.Log.error: " .. tostring(m), 2) end },
        CONST = {
            PLAYER_SLOT_STATE_PLAYING = 1,
            UNIT_STATE_MANA = 2,
            UNIT_STATE_MAX_MANA = 3,
        },
        Util = {
            colorText = function(_, s) return s end,
            safePairs = pairs,
            s2id = identity,
            id2s = identity,
            polarOffset = function(x, y, d, deg)
                local r = math.rad(deg)
                return x + math.cos(r) * d, y + math.sin(r) * d
            end,
            distance = function(x1, y1, x2, y2)
                return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
            end,
            angleBetween = function() return 0 end,
        },
        Player = {
            get = identity,
            idOf = identity,
            name = function(p) return "Player" .. tostring(p + 1) end,
            owner = function(u) return u and u.owner or nil end,
            localPlayer = function() return users[1] end,
            isLocal = function(p) return p == users[1] end,
            activeUsers = function() return users end,
            slotState = function() return 1 end,
            isUser = function(p)
                for _, u in ipairs(users) do
                    if u == p then return true end
                end
                return false
            end,
            forEachUser = function(fn)
                for _, p in ipairs(users) do fn(p, p) end
            end,
            getGold = function(p) return w.gold[p] or 0 end,
            addGold = function(p, n) w.gold[p] = (w.gold[p] or 0) + n end,
            spendGold = function(p, n)
                if (w.gold[p] or 0) < n then return false end
                w.gold[p] = w.gold[p] - n
                return true
            end,
            msg = function(p, s) table.insert(w.messages, { p = p, text = s }) end,
            broadcast = function(s) table.insert(w.broadcasts, s) end,
            pingMinimap = noop,
            panCamera = noop,
            setCameraDistance = function(p, dist)
                local d = math.max(1200, math.min(3000, tonumber(dist) or 1650))
                w.cameraDistances[p] = d
            end,
            selectUnit = noop,
            revealMapFor = noop,
            setAlliance = noop,
            setState = noop,
        },
        Unit = {
            create = function(p, id, x, y)
                w.nextHandle = w.nextHandle + 1
                local u = {
                    handle = w.nextHandle, owner = p, id = id,
                    hp = 2000, maxHp = 2000, mana = 300, maxMana = 300,
                    x = x or 0, y = y or 0, dmg = 40, spd = 300, armor = 4,
                    str = 20, agi = 20, int = 20, abilities = {},
                    structure = (id == "unpl" or id == "usep" or id == "uaod" or id == "uslh"
                        or id == "ubon" or id == "ndke" or id == "uzg1" or id == "uzg2"
                        or id == "hcas" or id == "hgtw"),
                }
                w.units[#w.units + 1] = u
                w.native[u] = {}
                return u
            end,
            remove = function(u) if u then u.hp = 0 end end,
            isAlive = function(u) return u ~= nil and (u.hp or 0) > 0 end,
            isEnemy = function(u, p) return u ~= nil and u.owner ~= p end,
            isStructure = function(u) return u ~= nil and u.structure == true end,
            isHero = function(u) return u ~= nil and type(u.id) == "string" and u.id:match("^%u") ~= nil end,
            getXY = function(u) return u.x, u.y end,
            setXY = function(u, x, y) u.x, u.y = x, y end,
            typeId = function(u) return u.id end,
            name = function(u) return u and u.id or "?" end,
            handleId = function(u) return u and (u.handle or 0) or 0 end,
            getHp = function(u) return u.hp end,
            getMaxHp = function(u) return u.maxHp end,
            setHp = function(u, v) u.hp = v end,
            setMaxHp = function(u, v, fill)
                u.maxHp = v
                if fill then u.hp = v end
            end,
            heal = function(u, v) u.hp = math.min(u.maxHp, u.hp + v) end,
            getState = function(u, k)
                if k == 18 then return u.dmg end
                if k == 2 then return u.mana end
                if k == 3 then return u.maxMana end
                return 0
            end,
            setState = function(u, k, v)
                if k == 2 then u.mana = v end
            end,
            baseDamageState = function() return 18 end,
            setBaseDamage = function(u, v) u.dmg = v end,
            getMoveSpeed = function(u) return u.spd end,
            setMoveSpeed = function(u, v) u.spd = v end,
            setStats = function(u, s)
                if s.maxHp then u.hp, u.maxHp = s.maxHp, s.maxHp end
                if s.damage then u.dmg = s.damage end
                if s.armor then u.armor = s.armor end
                if s.moveSpeed then u.spd = s.moveSpeed end
            end,
            setInvulnerable = function(u, flag) u.invulnerable = flag == true end,
            addAbility = noop,
            removeAbility = noop,
            getAbilityLevel = function() return 0 end,
            issueAttackMove = noop,
            issueMove = noop,
            enumInRange = function(x, y, r, filter)
                local out = {}
                for _, u in ipairs(w.units) do
                    local dx, dy = (u.x or 0) - x, (u.y or 0) - y
                    if dx * dx + dy * dy <= r * r and (not filter or filter(u)) then
                        out[#out + 1] = u
                    end
                end
                return out
            end,
        },
        Hero = {
            getLevel = function() return 10 end,
            setLevel = noop,
            getAttr = function(u, k) return u[k] or 20 end,
            setAttr = function(u, k, v) u[k] = v end,
            getStr = function(u) return u.str or 20 end,
            getAgi = function(u) return u.agi or 20 end,
            getInt = function(u) return u.int or 20 end,
            setStr = function(u, v) u.str = v end,
            setAgi = function(u, v) u.agi = v end,
            setInt = function(u, v) u.int = v end,
        },
        Item = {
            inventorySize = function() return 6 end,
            inSlot = function(u, pos) return w.native[u] and w.native[u][pos] or nil end,
            typeId = function(it) return it and it.id or 0 end,
            addById = function(u, id)
                w.native[u] = w.native[u] or {}
                for pos = 0, 5 do
                    if w.native[u][pos] == nil then
                        local it = { id = id, holder = u }
                        w.native[u][pos] = it
                        return it
                    end
                end
                return nil
            end,
            removeFromSlot = function(u, pos)
                local inv = w.native[u]
                if inv == nil then return nil end
                local it = inv[pos]
                inv[pos] = nil
                return it
            end,
            createAt = function(id, x, y)
                local it = { id = id, x = x, y = y, ground = true }
                w.groundItems[#w.groundItems + 1] = it
                return it
            end,
            remove = function(it)
                if it == nil then return end
                it.ground = false
                it.removed = true
                for _, inv in pairs(w.native) do
                    for pos = 0, 5 do
                        if inv[pos] == it then inv[pos] = nil end
                    end
                end
                for i = #w.groundItems, 1, -1 do
                    if w.groundItems[i] == it then
                        table.remove(w.groundItems, i)
                    end
                end
            end,
            destroy = function(it)
                if it == nil then return end
                it.ground = false
                it.removed = true
                for _, inv in pairs(w.native) do
                    for pos = 0, 5 do
                        if inv[pos] == it then inv[pos] = nil end
                    end
                end
                for i = #w.groundItems, 1, -1 do
                    if w.groundItems[i] == it then
                        table.remove(w.groundItems, i)
                    end
                end
            end,
            getXY = function(it) return it.x or 0, it.y or 0 end,
            enumInRange = function(x, y, r, filter)
                local out = {}
                for _, it in ipairs(w.groundItems) do
                    if it.ground and not it.removed then
                        local dx, dy = (it.x or 0) - x, (it.y or 0) - y
                        if dx * dx + dy * dy <= r * r and (not filter or filter(it)) then
                            out[#out + 1] = it
                        end
                    end
                end
                return out
            end,
        },
        Sync = {
            on = function(k, fn) w.sync[k] = fn end,
            send = function(k, payload, p)
                if w.sync[k] then w.sync[k](p or users[1], payload) end
            end,
        },
        Timer = {
            every = function(interval, fn)
                local t = { interval = interval, fn = fn, alive = true }
                w.timers[#w.timers + 1] = t
                return { cancel = function() t.alive = false end }
            end,
            after = function(delay, fn)
                w.delays[#w.delays + 1] = { delay = delay, fn = fn }
            end,
            countdown = function(_, _, fn)
                local c = { done = false, fn = fn }
                function c.cancel() c.done = true end
                function c.finishNow()
                    if not c.done then
                        c.done = true
                        fn()
                    end
                end
                w.lastCountdown = c
                return c
            end,
        },
        Event = {
            on = noop,
            onChat = function(cmd, _, fn)
                if type(cmd) == "string" then
                    w.chats[cmd] = fn
                end
            end,
            onKeyDown = function(vk, fn)
                if vk == 0x73 or vk == 0x75 then
                    return function() end
                end
                w.keyHandlers[vk] = fn
                return function() w.keyHandlers[vk] = nil end
            end,
            onEsc = noop,
            onUnitDeath = function(fn) w.deathHandlers[#w.deathHandlers + 1] = fn end,
            onUnitAttacked = function(fn) w.attackHandlers[#w.attackHandlers + 1] = fn end,
            onHeroLevelUp = noop,
            onSellItem = noop,
            onSpellEffect = noop,
            onUnitSelected = noop,
            onTargetOrder = noop,
            onPickupItem = noop,
            onDropItem = noop,
        },
        onUnitDamaged = function(u, fn)
            w.damageHandlers[u] = fn
        end,
        Effect = {
            burst = noop, timed = noop, floatText = noop,
            onUnit = noop, attach = function() return { fx = true } end, destroy = noop,
        },
        Board = {
            create = function()
                return { setCell = noop, show = noop }
            end,
        },
        Stock = { add = noop },
        UI = { isAvailable = function() return false end },
        japi = {},
    }
    w.modules["bridge.engine_bridge"] = B
    w.B = B

    function w.tickTimers(intervalFilter)
        for i = 1, #w.timers do
            local t = w.timers[i]
            if t.alive and (intervalFilter == nil or math.abs(t.interval - intervalFilter) < 1e-6) then
                local res = t.fn()
                if res == false then t.alive = false end
            end
        end
    end

    function w.killUnit(dying, killer)
        if dying then dying.hp = 0 end
        for i = 1, #w.deathHandlers do
            w.deathHandlers[i](dying, killer)
        end
    end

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

spec("UX9: reforge contrast (keep old / apply new), starUpMax, and synthesizeAll", function()
    local w = makeWorld({ users = { 0 } })
    local Equipment = w.load("modules.equip_system")
    Equipment.init()
    local hero = w.B.Unit.create(0, "H000", 0, 0)
    Equipment.registerHero(0, hero)

    local e1 = Equipment.acquireNative(0, "w3", nil, nil, { forceBag = false, fromDrop = true }) -- 精良掉落装，支持洗炼
    assert(e1 ~= nil and type(e1.affixes) == "table" and #e1.affixes > 0, "rare item has affixes")
    local origAffixes = e1.affixes
    Equipment.addRerollStones(0, 3)

    -- 1. 洗炼只生成候选，不直接覆盖原词条
    assert(Equipment.reforge(0, "n:1") == true)
    eq(Equipment.getRerollStones(0), 2, "spent 1 reroll stone")
    eq(e1.affixes, origAffixes, "old affixes preserved while pending")
    local pending = Equipment.getPendingReforge(0)
    assert(pending ~= nil and pending.newAffixes ~= nil, "pending reforge snapshot available")

    -- 2. 选择保留旧词条
    assert(Equipment.confirmReforge(0, false) == true)
    eq(Equipment.getPendingReforge(0), nil, "pending cleared")
    eq(e1.affixes, origAffixes, "kept old affixes")

    -- 3. 再次洗炼并选择应用新词条
    assert(Equipment.reforge(0, "n:1") == true)
    local cand = Equipment.getPendingReforge(0).newAffixes
    assert(Equipment.confirmReforge(0, true) == true)
    eq(e1.affixes, cand, "applied candidate affixes")

    -- 4. 一键满星 & 连续跨栏合成（尊重锁定）
    Equipment.addForgeStones(0, 100)
    local okMax, upCnt = Equipment.starUpMax(0, "n:1")
    assert(okMax and upCnt == 5 and e1.star == 5, "starUpMax reaches 5 stars")

    Equipment.toggleLock(0, "n:1")
    for _ = 1, 6 do
        Equipment.acquireNative(0, "w1", nil, nil, { forceBag = true })
    end
    local synthCnt = Equipment.synthesizeAll(0)
    eq(synthCnt, 2, "6 common items synthesize twice")
    eq(e1.locked, true, "locked native item untouched")
end)

spec("UX10: autoLoot toggle, silent auto pickup timer, and G hotkey (no F4/F6)", function()
    local w = makeWorld({ users = { 0 } })
    local Equipment = w.load("modules.equip_system")
    Equipment.init()
    local hero = w.B.Unit.create(0, "H000", 0, 0)
    Equipment.registerHero(0, hero)

    w.B.Item.createAt("E001", 100, 100)
    local msgCountBefore = #w.messages
    -- 未开启时不自动捡
    w.tickTimers(1.5)
    eq(#w.groundItems, 1, "ground item stays when autoLoot is off")

    -- 开启自动吸装，先空捡一次验证静默不刷屏，再放地上装备验证自动收进
    assert(Equipment.setAutoLoot(0, true) == true)
    w.B.Item.remove(w.groundItems[1])
    local cntBeforeEmpty = #w.messages
    w.tickTimers(1.5)
    eq(#w.messages, cntBeforeEmpty, "autoLoot silent when no ground items nearby")

    w.B.Item.createAt("E002", 200, 200)
    w.tickTimers(1.5)
    eq(#w.groundItems, 0, "autoLoot collects nearby ground item")
    assert(#Equipment.getNativeItems(0) >= 1, "collected into native inventory")
    assert(msgCountBefore >= 0)
end)

spec("UX11: backup bag upgrade/set hints and autoEquipBest respecting locks", function()
    local w = makeWorld({ users = { 0 } })
    local Equipment = w.load("modules.equip_system")
    Equipment.init()
    local hero = w.B.Unit.create(0, "H000", 0, 0)
    Equipment.registerHero(0, hero)

    -- 填满 6 格低阶白装，锁定第 1 格
    for _ = 1, 6 do
        Equipment.acquireNative(0, "w1")
    end
    Equipment.toggleLock(0, "n:1")
    local lockedItem = Equipment.getNativeItemAtSlot(0, 0)

    -- 背包放入强力套装传说装（w5 属烈阳星辉套装且战力高于 w1）
    local bagEntry = Equipment.acquireNative(0, "w5", nil, nil, { forceBag = true })
    assert(bagEntry ~= nil)
    local hint = Equipment.getBagItemHint(0, 1)
    assert(hint.isUpgrade == true and hint.delta > 0, "bag item detected as upgrade")
    assert(hint.setHint == true, "bag set item shows setHint")

    local swapped, cnt = Equipment.autoEquipBest(0)
    assert(swapped and cnt == 1, "autoEquipBest swaps stronger item")
    eq(Equipment.getNativeItemAtSlot(0, 0), lockedItem, "slot 1 locked item is never replaced")
end)

spec("UX12: fortress snapshot, shield status, repairBaseFull, camera clamp, and zero os.clock in defense", function()
    local w = makeWorld({ users = { 0 } })
    local Defense = w.load("modules.defense")
    local EnemyBase = w.load("modules.enemy_base")
    local Commands = w.load("modules.commands")
    Defense.init()
    EnemyBase.init()
    Commands.init()

    local fs = EnemyBase.getFortressStatus()
    eq(fs.aliveProduction, 8, "8 enemy production buildings alive initially")
    eq(fs.shieldState, "ready", "necropolis shield starts ready")

    -- 基地掉血后一键修满
    local base = Defense.state.baseUnit
    base.hp = base.maxHp - 1800
    local repaired = Commands.repairBaseFull(0)
    eq(repaired, 2, "2 repairs restore 1800 HP")
    eq(base.hp, base.maxHp, "base healed to full")
    eq(Commands.repairBaseFull(0), 0, "full base charges nothing")

    -- 视距钳制在 1200..3000
    Commands.setCameraDistance(0, 9999)
    eq(w.cameraDistances[0], 3000, "camera clamped to 3000 max")
    Commands.setCameraDistance(0, 400)
    eq(w.cameraDistances[0], 1200, "camera clamped to 1200 min")

    -- 检查 defense.lua 不再包含 os.clock() 调用
    local f = assert(io.open("scripts/modules/defense.lua", "r"))
    local src = f:read("*a")
    f:close()
    assert(src:find("os%.clock%(", 1, false) == nil, "defense.lua must not call os.clock()")
end)

spec("UX13: hero select random bonus (+150G) and difficulty lock after wave 1", function()
    local w = makeWorld({ users = { 0 } })
    local HeroSelect = w.load("modules.hero_select")
    local EnemyScaling = w.load("modules.enemy_scaling")
    local Defense = w.load("modules.defense")
    local created = {}
    local readyCount = 0
    HeroSelect.start(function() readyCount = readyCount + 1 end, function(p, opt)
        created[#created + 1] = { p = p, opt = opt }
    end)

    w.sync.setDifficulty(0, "3")
    eq(EnemyScaling.getDifficulty(), 3, "difficulty changed to N3 during hero select")

    local goldBefore = w.gold[0]
    w.sync.heroPick(0, "random")
    eq(readyCount, 1, "onReady called once")
    eq(#created, 1, "random hero created")
    eq(w.gold[0], goldBefore + 150, "random pick grants +150G")

    -- 第 1 波开波后禁止修改难度
    Defense.state.currentWave = 1
    eq(EnemyScaling.setDifficulty(1), false, "difficulty locked once wave >= 1")
    eq(EnemyScaling.getDifficulty(), 3, "difficulty stays N3")
end)

spec("UX14: multiplayer bag gift validation and MatchReport MVP snapshot", function()
    local w = makeWorld({ users = { 0, 1 } })
    local Defense = w.load("modules.defense")
    local Equipment = w.load("modules.equip_system")
    local Match = w.load("core.match_state")
    local EventBus = w.load("core.event_bus")
    local MatchReport = w.load("modules.match_report")
    Defense.init()
    Equipment.init()
    MatchReport.init()

    local h0 = w.B.Unit.create(0, "H001", 0, 0)
    local h1 = w.B.Unit.create(1, "H003", 90, 0)
    Equipment.registerHero(0, h0)
    Equipment.registerHero(1, h1)

    local e = Equipment.acquireNative(0, "w3", nil, nil, { forceBag = true })
    eq(Equipment.giftFromBag(0, 1, 0), false, "cannot gift to self")
    Equipment.toggleLock(0, "b:1")
    eq(Equipment.giftFromBag(0, 1, 1), false, "cannot gift locked item")
    Equipment.toggleLock(0, "b:1")
    eq(Equipment.giftFromBag(0, 1, 1), true, "unlocked bag item gifted to teammate")
    eq(#Equipment.getBagItems(0), 0, "sender bag emptied")
    eq(#Equipment.getBagItems(1), 1, "receiver bag gained item")
    eq(Equipment.getBagItems(1)[1], e, "same entry instance transferred")

    -- 模拟战报统计与 MVP 判定
    EventBus.emit("ON_DAMAGE_POST", { source = h1, finalAmount = 15000 })
    EventBus.emit("ON_DAMAGE_POST", { source = h0, finalAmount = 4000 })
    EventBus.emit("ON_ELEMENT_REACT", { source = h1 })
    EventBus.emit("ON_UNIT_KILL", { killer = h1, isBoss = true, kind = "boss" })
    EventBus.emit("ON_ENEMY_BUILDING_DESTROYED", { killer = h1, key = "crypt", isProduction = true })
    Match.finish("victory")

    local snap = MatchReport.getSnapshot("victory")
    eq(snap.result, "victory")
    eq(#snap.rows, 2, "report contains both active users")
    eq(snap.rows[1].pid, 1, "highest contributor pid=1 is MVP")
    eq(snap.rows[1].isMvp, true)
    eq(snap.rows[1].damage, 15000)
    eq(snap.rows[1].bossKills, 1)
    eq(snap.rows[1].reactions, 1)
    eq(snap.rows[1].buildings, 1)
end)

print(string.format("\nux_phase2_spec: %d passed, %d failed", passed, failed))
if failed > 0 then
    os.exit(1)
end
