-- 玩法深度二期回归测试（GP1 ~ GP6）
-- 运行方式：lua tests/gameplay_depth_spec.lua
package.path = "scripts/?.lua;scripts/?/init.lua;" .. package.path

local function noop() end
local function identity(x) return x end
local function eq(actual, expected, label)
    assert(actual == expected, (label or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function makeWorld(opts)
    opts = opts or {}
    local users = opts.users or { 0 }
    local serverStore = opts.serverStore or {}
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
        damageEvents = {},
        attackHandlers = {},
        deathHandlers = {},
        spellHandlers = {},
        orders = {},
        nextHandle = 300,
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
            directionTo = function(x1, y1, x2, y2)
                local dx, dy = x2 - x1, y2 - y1
                local dist = math.sqrt(dx * dx + dy * dy)
                if dist < 1e-6 then return 0, 0, 0 end
                return dx / dist, dy / dist, dist
            end,
            corridorProjection = function(ox, oy, dx, dy, px, py)
                local rx, ry = px - ox, py - oy
                return rx * dx + ry * dy, -rx * dy + ry * dx
            end,
            angleBetween = function() return 0 end,
        },
        Player = {
            get = identity,
            idOf = identity,
            name = function(p) return "P" .. tostring(p) end,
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
            isComputer = function(p)
                for _, u in ipairs(users) do
                    if u == p then return false end
                end
                return p ~= nil and p < 11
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
                    hp = 1000, maxHp = 1000, mana = 300, maxMana = 300,
                    x = x or 0, y = y or 0, dmg = 40, spd = 300, armor = 4,
                    str = 20, agi = 20, int = 20, abilities = {},
                    structure = (id == "hgtw" or id == "hcas" or id == "unpl"),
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
            setAnimation = noop,
            setFacing = noop,
            setTimeScale = noop,
            addAbility = function(u, id) u.abilities[id] = 1 end,
            removeAbility = function(u, id) u.abilities[id] = nil end,
            getAbilityLevel = function(u, id) return u.abilities[id] or 0 end,
            makeAbilityPermanent = noop,
            issueAttackMove = function(u, x, y)
                w.orders[#w.orders + 1] = { u = u, kind = "attackMove", x = x, y = y }
            end,
            issueMove = function(u, x, y)
                w.orders[#w.orders + 1] = { u = u, kind = "move", x = x, y = y }
            end,
            issueAttackTarget = noop,
            orderTarget = noop,
            pause = noop,
            isPaused = function(u) return u ~= nil and u.paused == true end,
            setPaused = function(u, v) if u then u.paused = v == true end end,
            setVertexColor = noop,
            setScale = noop,
            damage = function(src, tgt, amount)
                if tgt == nil or (tgt.hp or 0) <= 0 then return 0 end
                tgt.hp = math.max(0, tgt.hp - amount)
                w.damageEvents[#w.damageEvents + 1] = { src = src, tgt = tgt, amount = amount }
                return amount
            end,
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
            addById = noop,
            remove = noop,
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
            emit = noop,
            onChat = function(cmd, _, fn)
                if type(cmd) == "string" then w.chats[cmd] = fn end
            end,
            onUnitDeath = function(fn) w.deathHandlers[#w.deathHandlers + 1] = fn end,
            onUnitAttacked = function(fn) w.attackHandlers[#w.attackHandlers + 1] = fn end,
            onSpellEffect = function(id, fn)
                if type(id) == "function" then
                    w.globalSpellHandler = id
                elseif id ~= nil then
                    w.spellHandlers[id] = fn
                end
            end,
            onSpellEndCast = noop,
            onHeroLevelUp = noop,
            onSellItem = noop,
            onPickupItem = noop,
            onDropItem = noop,
            onTargetOrder = noop,
            onUnitSelected = noop,
        },
        onUnitDamaged = noop,
        onUnitSelected = noop,
        Building = {
            setResourceAmount = noop,
        },
        Archive = {
            isServerAvailable = function() return opts.serverAvailable == true end,
            loadServer = function(p, key)
                local ps = serverStore[p]
                if ps ~= nil and ps[key] ~= nil then return ps[key], 0 end
                return nil, -1
            end,
            saveServer = function(p, key, val)
                serverStore[p] = serverStore[p] or {}
                serverStore[p][key] = val
                return true
            end,
            isLocalFallbackAllowed = function() return true end,
        },
        setAbilityArt = noop,
        setAbilityTip = noop,
        setAbilityUberTip = noop,
        setAbilityCooldown = function(u, id, cd)
            w.lastSetCd = { u = u, id = id, cd = cd }
        end,
        Effect = {
            burst = noop, timed = noop, floatText = noop,
            onUnit = noop, attach = function() return {} end, destroy = noop,
        },
        Board = { create = function() return { setCell = noop, show = noop } end },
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

    function w.fireAttack(attacker, target)
        for i = 1, #w.attackHandlers do
            w.attackHandlers[i](target, attacker)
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

spec("GP1: difficulty tiers N1..N4 keep N1 at 1.0x baseline and advance N3 affixes to wave 2", function()
    local w = makeWorld({ users = { 0 } })
    local EnemyScaling = w.load("modules.enemy_scaling")
    local Waves = w.load("modules.wave_director")

    eq(EnemyScaling.getDifficulty(), 1, "default difficulty is N1")
    local m1 = EnemyScaling.getSpawnMult()
    eq(m1.hp, 1.0, "N1 hp mult is 1.0")
    eq(m1.dmg, 1.0, "N1 dmg mult is 1.0")
    eq(m1.armor, 0, "N1 armor add is 0")
    eq(#Waves.debugPickWaveAffixes(2), 0, "N1 has no affixes at wave 2")

    assert(EnemyScaling.setDifficulty(3) == true)
    local m3 = EnemyScaling.getSpawnMult()
    eq(m3.hp, 1.80, "N3 hp mult is 1.80")
    eq(m3.dmg, 1.45, "N3 dmg mult is 1.45")
    eq(m3.armor, 4, "N3 armor add is 4")
    assert(#Waves.debugPickWaveAffixes(2) >= 1, "N3 unlocks wave affixes from wave 2")
end)

spec("GP2: meta milestones unlock/apply in Mode.createHero and heroMask/highestDiff persist across matches", function()
    local serverStore = {}
    -- 预写入 5 次通关档案
    do
        local w0 = makeWorld({ users = { 0 }, serverAvailable = true, serverStore = serverStore })
        local Meta0 = w0.load("systems.meta_progression")
        Meta0.init(w0.load("config.meta_cfg"))
        Meta0.grantClear(0, 5)
    end

    local w = makeWorld({ users = { 0 }, serverAvailable = true, serverStore = serverStore })
    local DefenseMode = w.load("modes.defense")
    DefenseMode.init()
    local opt1 = w.load("config.heroes_cfg").heroSelect.options[2] -- H001 斗神
    local goldBefore = w.gold[0]
    DefenseMode.createHero(0, opt1)

    local Equipment = w.load("modules.equip_system")
    local Defense = w.load("modules.defense")
    local Talent = w.load("modules.talent_system")
    eq(Equipment.getRerollStones(0), 1, "1-clear milestone grants +1 start reroll stone")
    eq(w.gold[0], goldBefore + 200, "3-clear milestone grants +200 start gold")
    eq(Defense.state.freeTalentRerolls[0], 1, "5-clear milestone grants 1 free talent reroll")

    -- 验证免费刷新不扣金币
    Talent.roll(0, "normal")
    local gBeforeReroll = w.gold[0]
    eq(Talent.getRerollCost(0), 0, "first reroll is free with milestone")
    assert(Talent.reroll(0) == true)
    eq(w.gold[0], gBeforeReroll, "free reroll spends 0 gold")
    eq(Talent.getRerollCost(0), 300, "next reroll returns to 300G")

    -- 胜利后记录 heroMask（位 1）和 highestDiff（默认 1）
    local Match = w.load("core.match_state")
    Match.finish("victory")

    local w2 = makeWorld({ users = { 0 }, serverAvailable = true, serverStore = serverStore })
    local Meta2 = w2.load("systems.meta_progression")
    Meta2.init(w2.load("config.meta_cfg"))
    local rec = Meta2.getRecord(0)
    eq(rec.clears, 6, "clears incremented to 6")
    eq(rec.highestDiff, 1, "highestDiff persisted")
    eq(Meta2.countBits(rec.heroMask, 10), 1, "heroMask marks 1 cleared hero")
end)

spec("GP3: hero exclusive gold cards only roll for matching hero and trigger Mountain/Warlord hooks", function()
    local w = makeWorld({ users = { 0 } })
    local Defense = w.load("modules.defense")
    local Hero = w.load("modules.hero_system")
    local Talent = w.load("modules.talent_system")
    local Mountain = w.load("modules.skills.hero_mountain")
    local Entity = w.load("core.entity")
    Defense.init()
    Talent.init()
    Mountain.init()

    local mkgOpt
    for _, o in ipairs(w.load("config.heroes_cfg").heroSelect.options) do
        if o.id == "Hmkg" then mkgOpt = o break end
    end
    local hero = Hero.createForPlayer(0, mkgOpt)
    hero.x, hero.y = 0, 0

    -- 金卡必在首槽刷出山丘专属卡，绝不刷出其他英雄专属卡
    Talent.roll(0, "gold")
    local pending = Talent.getPending(0)
    assert(pending ~= nil and pending.ids[1] ~= nil)
    local TalentsCfg = w.load("config.talents_cfg")
    local firstCard = TalentsCfg.poolById[pending.ids[1]]
    eq(firstCard.kind, "hero_exclusive", "gold roll slot 1 offers exclusive card")
    eq(firstCard.heroId, "Hmkg", "exclusive card belongs to Hmkg")

    -- 强制授予 mkg_hammer_cdr 并测试山丘 Q 命中缩冷钩子
    Talent.offer(0, "ex_mkg_hammer", "gold")
    assert(Talent.pick(0, "ex_mkg_hammer") == true)
    assert(Talent.hasExclusiveFlag(0, "mkg_hammer_cdr") == true)

    local foe = w.B.Unit.create(11, "ugho", 200, 0)
    Mountain.cast(hero, 400, 0)
    assert(foe.hp < 1000, "mountain hammer hits enemy")
    eq(Entity.ensureHeroSpec(0, "mountain_cdr_procs", { count = 0 }).count, 1, "exclusive hammer cdr proc fired")
    assert(w.lastSetCd ~= nil and w.lastSetCd.cd < 8, "Q cooldown reduced by 25%")

    -- 斗神专属金卡不能被山丘抽到，且仅对斗神生效
    local wlOpt
    for _, o in ipairs(w.load("config.heroes_cfg").heroSelect.options) do
        if o.id == "H001" then wlOpt = o break end
    end
    local wlHero = Hero.createForPlayer(0, wlOpt)
    local Warlord = w.load("modules.skills.hero_warlord")
    Warlord.init()
    Talent.offer(0, "ex_wl_blood", "gold")
    assert(Talent.pick(0, "ex_wl_blood") == true)
    assert(Talent.hasExclusiveFlag(0, "warlord_blood_double") == true)
    wlHero.hp = 100
    w.load("core.event_bus").emitUnitKill({ killer = wlHero, victim = foe, kind = "normal" })
    assert(wlHero.hp > 100, "warlord exclusive blood_double heals on kill")
end)

spec("GP3-dedup: consecutive gold cards never duplicate or double-pick hero exclusive talents", function()
    local w = makeWorld({ users = { 0 } })
    local Defense = w.load("modules.defense")
    local Hero = w.load("modules.hero_system")
    local Talent = w.load("modules.talent_system")
    local TalentsCfg = w.load("config.talents_cfg")
    Defense.init()
    Talent.init()

    local dkOpt
    for _, o in ipairs(w.load("config.heroes_cfg").heroSelect.options) do
        if o.id == "H005" then dkOpt = o break end
    end
    Hero.createForPlayer(0, dkOpt)

    -- 连续出现 3 张金卡：前 2 张各自给不同专属卡，第 3 张不再重复出现专属卡
    Talent.roll(0, "gold")
    Talent.roll(0, "gold")
    Talent.roll(0, "gold")
    local q = Talent.getQueue(0)
    eq(#q, 3, "three gold cards queued")
    local ex1 = TalentsCfg.poolById[q[1].ids[1]]
    local ex2 = TalentsCfg.poolById[q[2].ids[1]]
    eq(ex1.kind, "hero_exclusive", "gold 1 offers first exclusive")
    eq(ex2.kind, "hero_exclusive", "gold 2 offers second exclusive")
    assert(ex1.id ~= ex2.id, "consecutive gold cards offer distinct exclusives")
    for s = 1, 3 do
        local opt3 = TalentsCfg.poolById[q[3].ids[s]]
        assert(opt3.kind ~= "hero_exclusive", "third gold card no longer duplicates exclusive")
    end

    -- 强行塞入两张相同专属卡进队列：选完第 1 张后，第 2 张被自动清洗且不能重复领取
    Talent.clearQueue(0)
    Talent.offer(0, "ex_dk_scale", "gold")
    Talent.offer(0, "ex_dk_scale", "gold")
    eq(Talent.pick(0, "ex_dk_scale"), true, "first pick of ex_dk_scale succeeds")
    local intAfterFirst = w.load("modules.equip_system").getStats(0).int
    assert(Talent.hasExclusiveFlag(0, "dk_furnace_scale") == true, "exclusive flag recorded")
    eq(Talent.pick(0, "ex_dk_scale"), false, "second pick of already-owned exclusive is blocked")
    local qAfter = Talent.getQueue(0)
    assert(qAfter ~= nil and #qAfter == 1, "remaining queued card preserved")
    for s = 1, 3 do
        assert(qAfter[1].ids[s] ~= "ex_dk_scale", "duplicate exclusive scrubbed from remaining card")
    end
    eq(w.load("modules.equip_system").getStats(0).int, intAfterFirst, "no double stats granted")
end)

spec("GP4: built tower switches frost/sniper/element modes while gift tower ignores mode; AI focusLane sets target", function()
    local w = makeWorld({ users = { 0 } })
    local Defense = w.load("modules.defense")
    local Hero = w.load("modules.hero_system")
    local Commands = w.load("modules.commands")
    local AITeam = w.load("modules.ally_ai")
    local ElementPlugin = w.load("systems.element_plugin")
    ElementPlugin.enable()
    Defense.init()
    AITeam.init()
    Commands.init()

    local opt = w.load("config.heroes_cfg").heroSelect.options[1]
    local hero = Hero.createForPlayer(0, opt)
    hero.x, hero.y = 0, 0
    Commands.buildTower(0)

    -- 找玩家自建塔（owner=0, 且非开局两座赠塔）
    local builtTower, giftTower
    for _, u in ipairs(w.units) do
        if u.id == "hgtw" then
            if u.x == -320 or u.x == 320 then
                giftTower = u
            else
                builtTower = u
            end
        end
    end
    assert(builtTower ~= nil and giftTower ~= nil)

    -- 切换为破甲狙击模组（sniper）：自建塔攻击造成额外 85% 派生伤害与 4s 易伤
    Commands.setTowerMode(0, "sniper")
    local target = w.B.Unit.create(11, "ugho", builtTower.x + 150, builtTower.y)
    target.maxHp, target.hp = 5000, 5000
    w.fireAttack(builtTower, target)
    assert(target.hp < 5000, "sniper mode built tower deals bonus damage")

    -- 切换为元素增幅模组（element；清除测试攻击间隔 ICD 后再测）
    w.load("core.buff_manager").remove(builtTower, "tower_volley_icd")
    Commands.setTowerMode(0, "element")
    local target2 = w.B.Unit.create(11, "ugho", builtTower.x + 150, builtTower.y)
    target2.maxHp, target2.hp = 5000, 5000
    w.fireAttack(builtTower, target2)
    assert(target2.hp < 5000, "element mode built tower deals elemental splash")

    -- 开局赠塔保持单体，不触发额外溅射
    local gTgt1 = w.B.Unit.create(11, "ugho", giftTower.x + 100, giftTower.y)
    local gTgt2 = w.B.Unit.create(11, "ugho", giftTower.x + 160, giftTower.y)
    gTgt1.maxHp, gTgt1.hp = 5000, 5000
    gTgt2.maxHp, gTgt2.hp = 5000, 5000
    w.fireAttack(giftTower, gTgt1)
    eq(gTgt2.hp, 5000, "gift tower never multishots/splashes regardless of mode")

    -- AI 分路集火
    eq(AITeam.setFocusLane(1, 0), 1, "focus lane set to left (1)")
    eq(AITeam.getFocusLane(), 1)
end)

spec("GP5: dynamic quests (react, structure, nodamage) grant gold and forge/reroll stones", function()
    local w = makeWorld({ users = { 0 } })
    local Defense = w.load("modules.defense")
    local Equipment = w.load("modules.equip_system")
    local Quest = w.load("modules.quest")
    local EventBus = w.load("core.event_bus")
    Defense.init()
    Equipment.init()
    Quest.init()

    Quest.force("react", 2)
    local rBefore = Equipment.getRerollStones(0)
    EventBus.emit("ON_ELEMENT_REACT", {})
    EventBus.emit("ON_ELEMENT_REACT", {})
    eq(Equipment.getRerollStones(0), rBefore + 1, "react quest rewards reroll stone")

    Quest.force("structure", 1)
    local fBefore = Equipment.getForgeStones(0)
    EventBus.emit("ON_ENEMY_BUILDING_DESTROYED", { key = "crypt" })
    eq(Equipment.getForgeStones(0), fBefore + 3, "structure quest rewards forge stones")

    Quest.force("nodamage", 1)
    local fBefore2 = Equipment.getForgeStones(0)
    EventBus.emitWaveState(2, "spawn", {})
    EventBus.emitWaveState(2, "clear", {})
    eq(Equipment.getForgeStones(0), fBefore2 + 2, "nodamage wave clear rewards forge stones")
end)

spec("GP6: skip streak escalates bonus & resets on natural expiry; endless mode starts after wave 10 and keeps single victory", function()
    local w = makeWorld({ users = { 0 } })
    local Defense = w.load("modules.defense")
    local Equipment = w.load("modules.equip_system")
    local Waves = w.load("modules.wave_director")
    local Commands = w.load("modules.commands")
    local Match = w.load("core.match_state")
    Defense.init()
    Equipment.init()
    Commands.init()
    Waves.start()

    local function flushCurrentWave()
        -- 推进刷怪定时器（0.75s）直到本波全部刷出，再击杀全部敌兵自动进下一波倒计时
        for _ = 1, 60 do
            w.tickTimers(0.75)
        end
        for _, u in ipairs(w.units) do
            if u.owner == 11 and u.hp > 0 then
                w.killUnit(u, nil)
            end
        end
    end

    -- 连跳 3 次：每次递增且第 3 次送强化石
    eq(Waves.startEndless(0), false, "cannot start endless before wave 10 clear")
    local g0 = w.gold[0]
    Commands.nextWave(0)
    local g1 = w.gold[0] - g0
    eq(Defense.state.skipStreak, 1, "1st skip streak = 1")

    flushCurrentWave()
    local gBefore2 = w.gold[0]
    Commands.nextWave(0)
    local g2 = w.gold[0] - gBefore2
    eq(Defense.state.skipStreak, 2, "2nd skip streak = 2")
    assert(g2 > g1, "2nd skip grants higher bonus than 1st")

    flushCurrentWave()
    local stonesBefore = Equipment.getForgeStones(0)
    Commands.nextWave(0)
    eq(Defense.state.skipStreak, 3, "3rd skip streak = 3")
    eq(Equipment.getForgeStones(0), stonesBefore + 1, "3-skip streak grants +1 forge stone")

    -- 自然倒计时到期重置 skipStreak
    flushCurrentWave()
    w.lastCountdown.finishNow()
    eq(Defense.state.skipStreak, 0, "natural countdown expiry resets skipStreak")

    -- 清空到第 10 波后可开启无尽波次，且敌主城被毁仍触发一次性胜利
    Defense.state.currentWave = 10
    Defense.state.canStartEndless = true
    eq(Waves.startEndless(0), true, "endless starts after wave 10")
    eq(Defense.state.endlessMode, true)
    eq(Waves.startEndless(0), false, "cannot start endless twice")

    assert(Match.finish("victory") == true)
    eq(Match.finish("defeat"), false, "match terminal remains once-only (M3)")
end)

print(string.format("\ngameplay_depth_spec: %d passed, %d failed", passed, failed))
if failed > 0 then
    os.exit(1)
end
