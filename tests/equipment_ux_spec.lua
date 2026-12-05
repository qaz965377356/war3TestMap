-- 路线 A 装备体系与操作便捷度回归测试（EQ1~EQ6, UX2~UX6）
-- 运行方式：lua tests/equipment_ux_spec.lua
package.path = "scripts/?.lua;scripts/?/init.lua;" .. package.path

local function noop() end
local function identity(x) return x end
local function eq(actual, expected, label)
    assert(actual == expected, (label or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function makeWorld(users)
    users = users or { 0, 1 }
    local w = {
        modules = {},
        sync = {},
        events = {},
        timers = {},
        delays = {},
        messages = {},
        broadcasts = {},
        gold = {},
        native = {},
        escHandlers = {},
        keyHandlers = {},
        targetOrderHandlers = {},
        attackHandlers = {},
        selectHandlers = {},
        deselectHandlers = {},
        units = {},
        groundItems = {},
        orders = {},
        createFailCount = 0,
        createCalls = {},
        nextHandle = 100,
    }
    for _, p in ipairs(users) do
        w.gold[p] = 10000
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
        Log = { info = noop, warn = noop, error = function(msg) error("Bridge.Log.error: " .. tostring(msg), 2) end },
        CONST = {
            PLAYER_SLOT_STATE_PLAYING = 1,
            UNIT_STATE_MANA = 2,
            UNIT_STATE_MAX_MANA = 3,
            PLAYER_COLOR_RED = 0,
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
            panCamera = function(p, x, y) w.lastCamera = { p = p, x = x, y = y } end,
            selectUnit = noop,
            revealMapFor = noop,
            setAlliance = noop,
            setState = noop,
        },
        Unit = {
            create = function(p, id, x, y)
                table.insert(w.createCalls, { p = p, id = id, x = x, y = y })
                if w.createFailCount > 0 then
                    w.createFailCount = w.createFailCount - 1
                    return nil
                end
                w.nextHandle = w.nextHandle + 1
                local u = {
                    handle = w.nextHandle,
                    owner = p,
                    id = id,
                    hp = 1000,
                    maxHp = 1000,
                    mana = 200,
                    maxMana = 200,
                    x = x or 0,
                    y = y or 0,
                    dmg = 30,
                    spd = 280,
                    armor = 2,
                    str = 20,
                    agi = 20,
                    int = 20,
                    abilities = {},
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
            handleId = function(u) return u.handle or 0 end,
            getHp = function(u) return u.hp end,
            getMaxHp = function(u) return u.maxHp end,
            setHp = function(u, v) u.hp = v end,
            setMaxHp = function(u, v) u.maxHp = v end,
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
            end,
            setInvulnerable = noop,
            setScale = noop,
            setColor = noop,
            addAbility = function(u, id) u.abilities[id] = 1 end,
            removeAbility = function(u, id) u.abilities[id] = nil end,
            getAbilityLevel = function(u, id) return u.abilities[id] or 0 end,
            isSelected = function(u, p) return w.selectedUnit == u and p == users[1] end,
            enumInRange = function(x, y, r, filter)
                local out = {}
                for i = 1, #w.units do
                    local u = w.units[i]
                    local dx, dy = (u.x or 0) - x, (u.y or 0) - y
                    if dx * dx + dy * dy <= r * r and (filter == nil or filter(u)) then
                        out[#out + 1] = u
                    end
                end
                return out
            end,
            orderPoint = function(u, order, x, y)
                table.insert(w.orders, { u = u, order = order, x = x, y = y })
            end,
        },
        Hero = {
            setLevel = noop,
            getStr = function(u) return u.str end,
            getAgi = function(u) return u.agi end,
            getInt = function(u) return u.int end,
            setStr = function(u, v) u.str = v end,
            setAgi = function(u, v) u.agi = v end,
            setInt = function(u, v) u.int = v end,
        },
        Item = {
            inventorySize = function() return 6 end,
            inSlot = function(u, pos)
                local inv = w.native[u]
                return inv and inv[pos] or nil
            end,
            typeId = function(it) return it and it.typeId or 0 end,
            handleId = function(it) return it and it.handle or 0 end,
            getXY = function(it) return it and it.x or 0, it and it.y or 0 end,
            isOwned = function(it) return it ~= nil and it.owned == true end,
            isAlive = function(it) return it ~= nil and it.alive ~= false end,
            addById = function(u, typeId)
                local inv = w.native[u]
                if inv == nil then return nil end
                for pos = 0, 5 do
                    if inv[pos] == nil then
                        w.nextHandle = w.nextHandle + 1
                        local it = { handle = w.nextHandle, typeId = typeId, owned = true, alive = true }
                        inv[pos] = it
                        return it
                    end
                end
                return nil
            end,
            createAt = function(typeId, x, y)
                w.nextHandle = w.nextHandle + 1
                local it = { handle = w.nextHandle, typeId = typeId, ground = true, owned = false, alive = true, x = x or 0, y = y or 0 }
                w.groundItems[#w.groundItems + 1] = it
                return it
            end,
            removeFromSlot = function(u, pos)
                local inv = w.native[u]
                if inv == nil then return nil end
                local it = inv[pos]
                inv[pos] = nil
                return it
            end,
            destroy = function(it)
                if it then it.alive = false end
            end,
            enumInRange = function(x, y, r, filter)
                local out = {}
                for i = 1, #w.groundItems do
                    local it = w.groundItems[i]
                    if it.alive ~= false and not it.owned then
                        local dx, dy = (it.x or 0) - x, (it.y or 0) - y
                        if dx * dx + dy * dy <= r * r and (filter == nil or filter(it)) then
                            out[#out + 1] = it
                        end
                    end
                end
                table.sort(out, function(a, b) return (a.handle or 0) < (b.handle or 0) end)
                return out
            end,
        },
        Stock = { add = noop },
        Effect = { burst = noop, floatText = noop, timed = noop, onUnit = noop, attach = noop, destroy = noop },
        UI = { isAvailable = function() return false end },
        Board = { create = function() return { setCell = noop, show = noop } end },
        Sync = {
            on = function(name, fn) w.sync[name] = fn end,
            send = function(name, payload)
                if w.sync[name] then w.sync[name](users[1], payload) end
            end,
        },
        Event = {
            onUnitDeath = function(fn) w.events.death = fn end,
            onUnitAttacked = function(fn) table.insert(w.attackHandlers, fn) end,
            onSpellEffect = noop,
            onPickupItem = noop,
            onDropItem = noop,
            onSellItem = noop,
            onHeroLevelUp = function(fn) w.events.levelUp = fn end,
            onChat = noop,
            on = noop,
            onEsc = function(fn) table.insert(w.escHandlers, fn) end,
            onKeyDown = function(code, fn) w.keyHandlers[code] = fn end,
            onTargetOrder = function(fn) table.insert(w.targetOrderHandlers, fn) end,
        },
        onUnitDamaged = function() return noop end,
        onUnitSelected = function(fn) table.insert(w.selectHandlers, fn); return noop end,
        onUnitDeselected = function(fn) table.insert(w.deselectHandlers, fn); return noop end,
        Timer = {
            every = function(t, fn) table.insert(w.timers, { t, fn }); return { cancel = noop } end,
            after = function(t, fn) table.insert(w.delays, { t, fn }); return { cancel = noop } end,
        },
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

spec("EQ1: per-player stones/autoSalvage isolation and no 1G test items in shop", function()
    local w = makeWorld({ 0, 1 })
    local Equipment = w.load("modules.equip_system")
    local ItemsCfg = w.load("config.items_cfg")
    Equipment.init()
    local h0 = w.B.Unit.create(0, "H000")
    local h1 = w.B.Unit.create(1, "H000")
    Equipment.registerHero(0, h0)
    Equipment.registerHero(1, h1)

    -- 商店不得出售测试装备 tt1/tt2
    local shopItems = Equipment.getShopItems()
    for i = 1, #shopItems do
        assert(shopItems[i].equipId ~= "tt1" and shopItems[i].equipId ~= "tt2",
            "test items must not appear in formal shop: " .. tostring(shopItems[i].equipId))
    end

    -- 强化石 / 洗炼石 / 自动熔炼按玩家隔离
    Equipment.addForgeStones(0, 20)
    Equipment.addRerollStones(0, 3)
    Equipment.setAutoSalvage(0, 2)
    eq(Equipment.getForgeStones(0), 20, "P0 forgeStones")
    eq(Equipment.getForgeStones(1), 0, "P1 forgeStones isolated")
    eq(Equipment.getRerollStones(0), 3, "P0 rerollStones")
    eq(Equipment.getRerollStones(1), 0, "P1 rerollStones isolated")
    eq(Equipment.getAutoSalvage(0), 2, "P0 autoSalvage")
    eq(Equipment.getAutoSalvage(1), 0, "P1 autoSalvage isolated")

    -- 全队发放（单参数兼容）应同时发给全部在线玩家
    Equipment.addRerollStones(2)
    eq(Equipment.getRerollStones(0), 5, "team grant P0")
    eq(Equipment.getRerollStones(1), 2, "team grant P1")
    assert(ItemsCfg.sets ~= nil and #ItemsCfg.sets >= 4, "lightweight sets configured")
end)

spec("EQ2: virtual devour pill never occupies native slots; lock blocks salvage/sell/devour/synth", function()
    local w = makeWorld({ 0 })
    local Equipment = w.load("modules.equip_system")
    Equipment.init()
    local h0 = w.B.Unit.create(0, "H000")
    Equipment.registerHero(0, h0)

    eq(Equipment.buyDevourPill(0), true, "buy pill")
    eq(Equipment.getPillCount(0), 1, "pill count 1")
    eq(#Equipment.getNativeItems(0), 0, "pill does not consume native slot")
    for pos = 0, 5 do
        eq(w.B.Item.inSlot(h0, pos), nil, "native slot " .. pos .. " stays empty")
    end

    local e1 = Equipment.acquireNative(0, "w1")
    assert(e1 ~= nil)
    eq(Equipment.toggleLock(0, "n:1"), true, "lock native slot 1")
    eq(e1.locked, true, "entry locked")
    eq(Equipment.salvageItem(0, 1), false, "locked item cannot be salvaged")
    eq(Equipment.sellNative(0, 1), false, "locked item cannot be sold")
    eq(Equipment.devour(0, 1), false, "locked item cannot be devoured")
    eq(#Equipment.getNativeItems(0), 1, "locked item preserved")

    -- 解锁后可正常吞噬
    eq(Equipment.toggleLock(0, "n:1"), true, "unlock native slot 1")
    eq(e1.locked, false)
    eq(Equipment.devour(0, 1), true, "unlocked item devoured with virtual pill")
    eq(Equipment.getPillCount(0), 0, "virtual pill consumed")
    eq(#Equipment.getCollection(0), 1, "added to devour collection")
end)

spec("EQ3: bidirectional storeToBag and smart swapBagWithNative replace lowest unlocked native item", function()
    local w = makeWorld({ 0 })
    local Equipment = w.load("modules.equip_system")
    Equipment.init()
    local h0 = w.B.Unit.create(0, "H000")
    Equipment.registerHero(0, h0)

    -- 塞满 6 格：第 1 格低阶 w1 锁定，第 2 格低阶 h1 未锁，其余高阶 w4
    Equipment.acquireNative(0, "w1")
    Equipment.acquireNative(0, "h1")
    for _ = 1, 4 do
        Equipment.acquireNative(0, "w4")
    end
    Equipment.toggleLock(0, "n:1") -- 锁住第 1 格 w1

    -- 第 7 件 w5 进入备用背包
    local w5 = Equipment.acquireNative(0, "w5")
    w5.star = 3
    eq(#Equipment.getBagItems(0), 1, "w5 in backup bag")

    -- 一键穿戴替换：跳过锁定的第 1 格 w1，应替换最弱未锁定的第 2 格 h1
    eq(Equipment.swapBagWithNative(0, 1), true, "smart swap succeeds")
    local natives = Equipment.getNativeItems(0)
    local hasW5, hasW1, hasH1 = false, false, false
    for i = 1, #natives do
        if natives[i].cfg.id == "w5" and natives[i].entry.star == 3 then hasW5 = true end
        if natives[i].cfg.id == "w1" and natives[i].entry.locked then hasW1 = true end
        if natives[i].cfg.id == "h1" then hasH1 = true end
    end
    assert(hasW5, "w5 moved to native with star preserved")
    assert(hasW1, "locked w1 remained untouched")
    assert(not hasH1, "unlocked weakest h1 swapped out")
    eq(Equipment.entryId(Equipment.getBagItems(0)[1]), "h1", "h1 returned to backup bag")

    -- 存入备用背包：把第 3 格存回备用背包
    eq(Equipment.storeToBag(0, 3), true, "store native slot to backup bag")
    eq(#Equipment.getNativeItems(0), 5, "5 native items left")
    eq(#Equipment.getBagItems(0), 2, "2 items in backup bag")

    -- 全部锁定时不能自动替换
    Equipment.takeOutFromBag(0, 2) -- 重新填满 6 格
    for s = 1, 6 do
        local _, entry = Equipment.getNativeItemAtSlot(0, s - 1)
        if entry and not entry.locked then
            Equipment.toggleLock(0, "n:" .. s)
        end
    end
    eq(Equipment.swapBagWithNative(0, 1), false, "all-locked native refuses auto swap")
end)

spec("EQ4: autoSalvage only salvages drops (not shop/synth), salvageAll skips locked/mythic, star refund works", function()
    local w = makeWorld({ 0 })
    local Equipment = w.load("modules.equip_system")
    Equipment.init()
    local h0 = w.B.Unit.create(0, "H000")
    Equipment.registerHero(0, h0)

    Equipment.setAutoSalvage(0, 2) -- 自动熔炼 <= 优秀(2)

    -- 掉落绿装 -> 自动熔炼进个人强化石，不入包
    local dropped = Equipment.acquireNative(0, "w2", 0, 0, { fromDrop = true })
    eq(dropped, nil, "auto-salvaged drop returns nil")
    eq(#Equipment.getNativeItems(0), 0, "native stayed clean")
    eq(Equipment.getForgeStones(0), 2, "received rarity 2 salvage stones")

    -- 商店购买白装 -> 不触发自动熔炼！
    eq(Equipment.buyFromShop(0, "w1"), true, "shop buy bypasses auto-salvage")
    eq(#Equipment.getNativeItems(0), 1, "bought w1 kept in native slot")

    -- 升星后出售返还金币 + 50% 强化石
    Equipment.addForgeStones(0, 20)
    eq(Equipment.starUpItem(0, 1), true, "star up to +1 (cost 5)")
    local stonesBeforeSell = Equipment.getForgeStones(0)
    local goldBeforeSell = w.B.Player.getGold(0)
    eq(Equipment.sellNative(0, 1), true, "sell native item")
    assert(w.B.Player.getGold(0) > goldBeforeSell, "received sell gold")
    assert(Equipment.getForgeStones(0) >= stonesBeforeSell + 2, "refunded partial star stones")

    -- 备用背包一键熔炼跳过锁定与暗金
    for _ = 1, 6 do Equipment.acquireNative(0, "w4") end
    local bagLow = Equipment.acquireNative(0, "w1")
    local bagLocked = Equipment.acquireNative(0, "h1")
    local bagMythic = Equipment.acquireNative(0, "w5", 0, 0, { mythic = true })
    assert(bagLow and bagLocked and bagMythic)
    Equipment.toggleLock(0, "b:2")
    local ok, cnt = Equipment.salvageAll(0, 6)
    eq(ok, true)
    eq(cnt, 1, "only unlocked non-mythic w1 salvaged")
    eq(#Equipment.getBagItems(0), 2, "locked and mythic preserved")
end)

spec("EQ5: cross-inventory synthesize preserves max star, respects locks, and biases output slot", function()
    local w = makeWorld({ 0 })
    local Equipment = w.load("modules.equip_system")
    Equipment.init()
    local h0 = w.B.Unit.create(0, "H000")
    Equipment.registerHero(0, h0)

    -- 6 格放 2 把 w1（一把 3 星）+ 4 件 w4（占满）
    local e1 = Equipment.acquireNative(0, "w1")
    e1.star = 3
    Equipment.acquireNative(0, "w1")
    for _ = 1, 4 do Equipment.acquireNative(0, "w4") end
    -- 备用背包放 1 把 w1（跨栏凑齐 3 把武器 w1）
    Equipment.acquireNative(0, "w1")

    eq(Equipment.synthesizeAny(0), true, "cross-inventory synth succeeds")
    eq(#Equipment.getBagItems(0), 0, "backup w1 consumed")
    -- 新装备应是 2 阶武器（因为 3 把材料都是 weapon），且继承 3 星，并落回原生 6 格
    local natives = Equipment.getNativeItems(0)
    local found = nil
    for i = 1, #natives do
        if natives[i].cfg.rarity == 2 then
            found = natives[i]
        end
    end
    assert(found ~= nil, "upgraded rarity 2 item created in native inventory")
    eq(found.cfg.slot, "weapon", "majority slot weapon preserved")
    eq(found.entry.star, 3, "max star 3 inherited")
end)

spec("EQ5-anti-loop: high-tier synthesis breaks single-item chest lock and avoids owned duplicates", function()
    local w = makeWorld({ 0 })
    local Equipment = w.load("modules.equip_system")
    Equipment.init()
    local h0 = w.B.Unit.create(0, "H005")
    Equipment.registerHero(0, h0)

    -- 1) 3 件 5 阶唯一胸甲 c4 合成暗金：不再被单部位池锁死为第 4 件 c4，而是从 5 阶暗金池选其他未持有装备
    for _ = 1, 3 do Equipment.acquireNative(0, "c4") end
    eq(Equipment.synthesizeAny(0), true, "legendary-to-mythic synth succeeds")
    local natives = Equipment.getNativeItems(0)
    eq(#natives, 1, "one mythic produced")
    eq(natives[1].entry.mythic ~= nil, true, "output is mythic")
    assert(natives[1].cfg.id ~= "c4", "breaks single-item chest loop on rarity 5->6")

    -- 2) 英雄已持有 c4 时，2 件 4 阶胸甲 c6 + 1 件武器 w4 合成 5 阶：放宽全池避免产出重复 c4
    Equipment.acquireNative(0, "c4")
    Equipment.acquireNative(0, "c6")
    Equipment.acquireNative(0, "c6")
    Equipment.acquireNative(0, "w4")
    eq(Equipment.synthesizeAny(0), true, "2+1 mixed rarity 4 synth succeeds")
    local newRarity5 = 0
    local dupC4 = 0
    for _, hit in ipairs(Equipment.getNativeItems(0)) do
        if hit.cfg.id == "c4" then
            dupC4 = dupC4 + 1
        elseif hit.cfg.rarity == 5 and hit.entry.mythic == nil then
            newRarity5 = newRarity5 + 1
        end
    end
    eq(dupC4, 1, "did not produce duplicate c4 chest")
    eq(newRarity5, 1, "produced another unowned rarity 5 item")
end)

spec("EQ6: set resonance activates across native + collection without double-counting duplicates", function()
    local w = makeWorld({ 0 })
    local Equipment = w.load("modules.equip_system")
    Equipment.init()
    local h0 = w.B.Unit.create(0, "H000")
    Equipment.registerHero(0, h0)

    -- 两件相同秘法权杖 w6 只算 1 件，不触发 2 件套
    Equipment.acquireNative(0, "w6")
    Equipment.acquireNative(0, "w6")
    local active1 = Equipment.getActiveSets(0)
    eq(active1["arcane"] and active1["arcane"].count or 0, 1, "duplicate item counts once")
    local cdrBefore = Equipment.getStats(0).cdr

    -- 吞噬一件秘法之冠 h5（清掉随机词条以精确断言套装本身 +10% cdr），跨原生 + 图鉴凑齐 2 件秘法共鸣
    Equipment.buyDevourPill(0)
    local h5Entry = Equipment.acquireNative(0, "h5")
    h5Entry.affixes = nil
    Equipment.devour(0, 3)
    local active2 = Equipment.getActiveSets(0)
    eq(active2["arcane"].count, 2, "2 unique pieces across native + collection")
    eq(Equipment.getStats(0).cdr, cdrBefore + 10, "2-piece arcane set +10% cdr active")
end)

spec("UX3: talent roll does not force-popup during active wave combat, pops in prep phase when clear", function()
    local w = makeWorld({ 0 })
    local Defense = w.load("modules.defense")
    local Talent = w.load("modules.talent_system")
    Talent.init()
    local showCalls = 0
    local origShow = Talent.showPanel
    Talent.showPanel = function()
        showCalls = showCalls + 1
        origShow()
    end

    -- 激战期：wavePhase 为进攻中，不应强弹
    Defense.state.wavePhase = "第 4 波激战"
    Talent.roll(0, "normal")
    eq(Talent.getPendingCount(0), 1, "talent queued during combat")
    eq(showCalls, 0, "no forced popup during active wave")

    -- 准备期且无弹窗时：允许自动弹出
    Defense.state.wavePhase = "准备中"
    Talent.roll(0, "normal")
    eq(Talent.getPendingCount(0), 2, "second talent queued")
    eq(showCalls, 1, "auto-popups in prep phase when no modal open")
end)

spec("UX4: challenge purchaseDirect with autoTp teleports player hero on success", function()
    local w = makeWorld({ 0 })
    local Defense = w.load("modules.defense")
    local Hero = w.load("modules.hero_system")
    local Challenge = w.load("modules.challenge_system")
    local ChallengesCfg = w.load("config.challenges_cfg")
    w.load("modules.equip_system").init()
    Challenge.init()
    local hero = Hero.createForPlayer(0, { id = "H000", name = "Test", primary = "int", stats = { maxHp = 1000 } })
    hero.x, hero.y = 0, 0
    Defense.state.currentWave = 4

    eq(Challenge.purchaseDirect(0, "gold", { autoTp = true }), true, "gold challenge started with autoTp")
    assert(math.abs(hero.x - (ChallengesCfg.spawnX + 180)) < 1, "hero teleported to arena X")
    assert(math.abs(hero.y - ChallengesCfg.spawnY) < 1, "hero teleported to arena Y")
end)

spec("UX5: batch hero stat upgrade and batch army upgrade stop cleanly on gold/max", function()
    local w = makeWorld({ 0 })
    local Hero = w.load("modules.hero_system")
    local Army = w.load("modules.army")
    w.modules["modules.ally_ai"] = { refreshAllFighters = noop }
    w.load("modules.equip_system").init()
    Hero.createForPlayer(0, { id = "H000", name = "Test", primary = "str", stats = { maxHp = 1000 } })
    w.gold[0] = 6000

    local done = Hero.upgradeStatsBatch(0, 5)
    eq(done, 5, "batch upgraded hero 5 times")
    eq(Hero.getUpgradeCount(0), 5, "upgrade count is 5")

    Army.init()
    local armyDone = Army.upgradeBatch(0, "atk", 5)
    eq(armyDone, 5, "batch upgraded army atk 5 times")
end)

spec("UX6: buildTower retries deterministic candidate offsets when first position fails", function()
    local w = makeWorld({ 0 })
    local Hero = w.load("modules.hero_system")
    local Commands = w.load("modules.commands")
    w.load("modules.equip_system").init()
    Commands.init()
    Hero.createForPlayer(0, { id = "H000", name = "Test", primary = "str", stats = { maxHp = 1000 } })

    w.createFailCount = 2 -- 前 2 个候选位置失败，第 3 个应成功
    w.createCalls = {}
    Commands.buildTower(0)
    eq(Commands.getTowerCount(0), 1, "tower built on 3rd candidate offset")
    eq(#w.createCalls, 3, "tried 3 deterministic candidate positions")
end)

spec("UX1/UX2: UiPool tracks topLayer for battleCard visibility and ESC closes top modal", function()
    local w = makeWorld({ 0 })
    w.B.UI.setVisible = noop
    local UiPool = w.load("ui.ui_pool")
    local observed = {}
    UiPool.onModalStateChanged(function(isOpen, topName, topLayer)
        table.insert(observed, { isOpen = isOpen, topName = topName, topLayer = topLayer })
    end)

    UiPool.register("pet", 101, { layer = 2, group = "drawer", visible = false })
    UiPool.register("talent", 102, { layer = 3, visible = false })
    assert(#w.escHandlers == 1, "ESC handler registered once")

    UiPool.open("pet")
    eq(UiPool.topModal(), "pet")
    eq(UiPool.topLayer(), 2, "L2 drawer reports layer 2 so battleCard stays visible")

    UiPool.open("talent")
    eq(UiPool.topModal(), "talent")
    eq(UiPool.topLayer(), 3, "L3 modal reports layer 3")

    -- 本机按 ESC 关闭最顶层 L3 弹窗
    w.escHandlers[1](0)
    eq(UiPool.topModal(), nil, "ESC closed top modal")
    eq(UiPool.topLayer(), 0)
end)

spec("EQ4-extra: sortBag orders by lock > rarity > score and compareWithWeakestNative computes diff", function()
    local w = makeWorld({ 0 })
    local Equipment = w.load("modules.equip_system")
    Equipment.init()
    local h0 = w.B.Unit.create(0, "H000")
    Equipment.registerHero(0, h0)

    for _ = 1, 6 do Equipment.acquireNative(0, "w1") end
    local low = Equipment.acquireNative(0, "w1")
    local high = Equipment.acquireNative(0, "w5")
    local lockedLow = Equipment.acquireNative(0, "h1")
    assert(low and high and lockedLow)
    Equipment.toggleLock(0, "b:3") -- 锁定 h1

    eq(Equipment.sortBag(0), true)
    local bag = Equipment.getBagItems(0)
    eq(Equipment.entryId(bag[1]), "h1", "locked item sorted first")
    eq(Equipment.entryId(bag[2]), "w5", "higher rarity/score sorted before w1")
    eq(Equipment.entryId(bag[3]), "w1", "lowest unlocked item sorted last")

    local diff, weakSlot = Equipment.compareWithWeakestNative(0, bag[2])
    assert(diff > 0, "w5 has positive score diff over w1")
    eq(weakSlot, 1, "deterministic weakest native slot 1")
end)

spec("UX2-safety: Bridge.Event.onKeyDown blocks F4/F6, Alt/Ctrl/Shift modifiers, chatbox, and inactive window", function()
    local registered = {}
    local state = { windowActive = true, chatOpen = false, keysDown = {} }
    local fakeXG = {
        jass = {},
        japi = {
            DzTriggerRegisterKeyEventByCode = function(_, vk, _, _, fn) registered[vk] = fn end,
            DzIsWindowActive = function() return state.windowActive end,
            DzIsChatBoxOpen = function() return state.chatOpen end,
            DzIsKeyDown = function(vk) return state.keysDown[vk] == true end,
        },
        Timer = { every = noop, after = noop },
        Board = {},
        Sync = {},
        UI = { Anchor = {} },
        Util = {},
        Log = { info = noop, warn = noop, error = noop, errorHandle = noop },
        Event = { onUnitDeath = noop },
        Player = {},
        Unit = {},
        Effect = {},
    }
    local env = setmetatable({}, { __index = _G })
    env.require = function(name)
        if name == "xg.init" then return fakeXG end
        return require(name)
    end
    local B = assert(loadfile("scripts/bridge/engine_bridge.lua", "t", env))()

    local hits = 0
    -- F4 (0x73) 与 F6 (0x75) 必须被硬屏蔽，绝不注册进引擎
    B.Event.onKeyDown(0x73, function() hits = hits + 1 end)
    B.Event.onKeyDown(0x75, function() hits = hits + 1 end)
    eq(registered[0x73], nil, "F4 must never be registered")
    eq(registered[0x75], nil, "F6 must never be registered")

    -- F5 (0x74) 正常注册，但在按住 Alt / 聊天开启 / 窗口失焦时不触发
    B.Event.onKeyDown(0x74, function() hits = hits + 1 end)
    assert(type(registered[0x74]) == "function", "F5 registered")
    state.keysDown[0x12] = true -- Alt 按下
    registered[0x74]()
    eq(hits, 0, "Alt modifier suppresses hotkey")
    state.keysDown[0x12] = false
    state.chatOpen = true
    registered[0x74]()
    eq(hits, 0, "chat box suppresses hotkey")
    state.chatOpen = false
    state.windowActive = false
    registered[0x74]()
    eq(hits, 0, "inactive window suppresses hotkey")
    state.windowActive = true
    registered[0x74]()
    eq(hits, 1, "clean F5 fires once")
end)

spec("TW1: towers scale with wave & army upgrades; built towers trigger frost slow + 3-target multishot while gift tower stays single-target", function()
    local w = makeWorld({ 0 })
    local Defense = w.load("modules.defense")
    local Hero = w.load("modules.hero_system")
    local Commands = w.load("modules.commands")
    local Army = w.load("modules.army")
    local WavesCfg = w.load("config.waves_cfg")
    w.modules["modules.ally_ai"] = { refreshAllFighters = noop }

    -- 校验开局赠塔血量维持 650（保留 H1 / E4 / F4 第 4 波破阵契约），攻击与自建塔大幅增强
    eq(WavesCfg.initialTowerStats.maxHp, 650, "gift tower base maxHp preserved for Wave 4 breacher")
    assert(WavesCfg.builtTowerStats.damage >= 80 and WavesCfg.builtTowerStats.maxHp >= 1300, "built tower base buffed")

    -- 注册 1 座赠塔，随后初始化 Commands 与 Army
    local gift = w.B.Unit.create(0, "hgtw", -320, -170)
    gift.hp, gift.maxHp = 650, 650
    w.load("modules.equip_system").init()
    Commands.init()
    Army.init()
    Hero.createForPlayer(0, { id = "H000", name = "Test", primary = "str", stats = { maxHp = 1000 } })

    -- 玩家自建 1 座箭塔
    Commands.buildTower(0)
    local built = nil
    for i = 1, #w.units do
        if w.units[i].id == "hgtw" and w.units[i] ~= gift then built = w.units[i] end
    end
    assert(built ~= nil, "player built tower exists")
    local builtDmgLv0 = built.dmg
    local builtHpLv0 = built.maxHp

    -- 升级军团攻击与生命，防御塔应同步实时成长
    w.gold[0] = 10000
    Army.upgradeBatch(0, "atk", 3)
    Army.upgradeBatch(0, "hp", 2)
    assert(built.dmg > builtDmgLv0, "built tower damage scales with army atk upgrade")
    assert(built.maxHp > builtHpLv0, "built tower maxHp scales with army hp upgrade")

    -- 波次推进也提升防御塔属性
    local dmgBeforeWave = built.dmg
    Defense.state.currentWave = 5
    Commands.refreshAllTowers(false)
    assert(built.dmg > dmgBeforeWave, "tower damage scales with wave")

    -- 攻击战术测试：拦截 Damage.fire 与 Skills.applySlow
    local slows, splitHits = {}, {}
    w.modules["modules.skills"] = {
        applySlow = function(t, ratio, dur) slows[#slows + 1] = { t = t, ratio = ratio, dur = dur } end,
    }
    w.modules["core.damage_pipeline"] = {
        TYPE_PHYSICAL = "physical",
        fire = function(o)
            splitHits[#splitHits + 1] = o
            o.target.hp = math.max(0, o.target.hp - o.amount)
            return o.amount
        end,
    }
    w.modules["core.buff_manager"] = {
        get = function() return nil end,
        apply = noop,
    }

    local e1 = w.B.Unit.create(11, "ugho", 100, 0)
    local e2 = w.B.Unit.create(11, "ugho", 180, 0)
    local e3 = w.B.Unit.create(11, "ugho", 220, 40)
    local e4 = w.B.Unit.create(11, "ugho", 260, -40)

    -- 赠塔攻击：仅减速主目标，不触发多重齐射
    for i = 1, #w.attackHandlers do w.attackHandlers[i](e1, gift) end
    eq(#slows, 1, "gift tower slows primary target")
    eq(#splitHits, 0, "gift tower does not multishot")

    -- 自建塔攻击：减速主目标 + 额外命中 2 个附近敌人（isSecondary = true，按 handleId 顺序）
    for i = 1, #w.attackHandlers do w.attackHandlers[i](e1, built) end
    eq(#splitHits, 2, "built tower multishots 2 extra targets")
    eq(splitHits[1].isSecondary, true, "multishot marked secondary")
    eq(splitHits[1].target, e2, "deterministic handleId order target 1")
    eq(splitHits[2].target, e3, "deterministic handleId order target 2")
    eq(e4.hp, 1000, "capped at 2 extra targets")
end)

spec("EQ7: full 6-slot hero picks up ground items via right-click (near & walk-up) and one-click area loot", function()
    local w = makeWorld({ 0 })
    local Equipment = w.load("modules.equip_system")
    local ItemsCfg = w.load("config.items_cfg")
    Equipment.init()
    local h0 = w.B.Unit.create(0, "H000", 0, 0)
    Equipment.registerHero(0, h0)

    -- 填满 6 格原生装备
    for _ = 1, 6 do Equipment.acquireNative(0, "w1") end
    eq(#Equipment.getNativeItems(0), 6, "native 6 slots full")
    eq(#Equipment.getBagItems(0), 0, "backup bag empty")

    -- 1. 450 码内右键地面装备：立即收入备用背包并销毁地面句柄
    local w2Type = ItemsCfg.itemById["w2"].itemTypeId
    local nearItem = w.B.Item.createAt(w2Type, 200, 0)
    assert(#w.targetOrderHandlers >= 1, "targetOrder listener registered")
    w.targetOrderHandlers[1](h0, 851971, nil, nearItem)
    eq(#Equipment.getBagItems(0), 1, "near ground item collected into backup bag")
    eq(Equipment.entryId(Equipment.getBagItems(0)[1]), "w2")
    eq(nearItem.alive, false, "ground item handle destroyed")

    -- 2. 超过 450 码右键地面装备：下达移动指令，走近 320 码内由 reconcileAll 自动收入
    local farItem = w.B.Item.createAt(w2Type, 900, 0)
    w.orders = {}
    w.targetOrderHandlers[1](h0, 851971, nil, farItem)
    eq(#Equipment.getBagItems(0), 1, "not collected yet while far")
    eq(#w.orders, 1, "move order issued toward far item")
    eq(w.orders[1].x, 900)
    h0.x, h0.y = 700, 0 -- 走近至 200 码内
    Equipment.reconcileAll()
    eq(#Equipment.getBagItems(0), 2, "auto-collected on arrival")
    eq(farItem.alive, false)

    -- 3. 一键拾取附近地面装备（bagLootGround / lootNearbyGroundItems）
    local g1 = w.B.Item.createAt(w2Type, 750, 50)
    local g2 = w.B.Item.createAt(w2Type, 800, -50)
    local gTooFar = w.B.Item.createAt(w2Type, 5000, 0)
    local picked = Equipment.lootNearbyGroundItems(0, 1200)
    eq(picked, 2, "area loot picked 2 items within 1200")
    eq(#Equipment.getBagItems(0), 4, "bag now has 4 items")
    eq(g1.alive, false)
    eq(g2.alive, false)
    eq(gTooFar.alive, true, "out-of-range item left untouched")
end)

spec("UX8: native item tooltip auto-hides on focus leave, modal open, deselect, ESC, and click", function()
    local w = makeWorld({ 0 })
    local btnEvents = {}
    local focusFrame = nil
    local windowActive = true
    local boxVisible = false
    local invBtns = { [0] = "inv_btn_0", [1] = "inv_btn_1", [2] = "inv_btn_2", [3] = "inv_btn_3", [4] = "inv_btn_4", [5] = "inv_btn_5" }

    w.B.UI = {
        Anchor = { TOP = 1, BOTTOM = 2, LEFT = 3, RIGHT = 4, TOP_LEFT = 5, BOTTOM_LEFT = 6 },
        Align = { LEFT = 1, LEFT_TOP = 2 },
        Event = { ENTER = "enter", LEAVE = "leave", CLICK = "click" },
        isAvailable = function() return true end,
        getGameUI = function() return "game_ui" end,
        createBackdrop = function(n) return n end,
        createText = function(n) return n end,
        setText = noop,
        setSize = noop,
        setAlpha = noop,
        setAbsPos = noop,
        setRelPos = noop,
        setIgnoreTrackEvents = noop,
        setVisible = noop,
        getInventoryBarButton = function(idx) return invBtns[idx] end,
        getFrameRect = function() return nil end,
        getMouseFocusFrame = function() return focusFrame, true end,
        isWindowActive = function() return windowActive end,
        onEvent = function(btn, ev, fn)
            btnEvents[btn] = btnEvents[btn] or {}
            btnEvents[btn][ev] = fn
        end,
    }
    w.modules["ui.ui_kit"] = {
        CreateBox = function()
            return {
                root = "tip_root",
                setVisible = function(v) boxVisible = v == true end,
                setSize = noop,
            }
        end,
    }

    local UiPool = w.load("ui.ui_pool")
    local Equipment = w.load("modules.equip_system")
    local Hero = w.load("modules.hero_system")
    Equipment.init()
    local h0 = Hero.createForPlayer(0, { id = "H000", name = "Test", primary = "int", stats = { maxHp = 1000 } })
    Equipment.acquireNative(0, "w1")
    w.selectedUnit = h0

    local ItemTip = w.load("ui.native_item_tip")
    ItemTip.init()
    -- 触发 tryBind 延迟计时器
    for i = 1, #w.delays do w.delays[i][2]() end
    assert(btnEvents["inv_btn_0"] ~= nil and btnEvents["inv_btn_0"].enter ~= nil, "slot 0 bound")

    local watchdog = nil
    for i = 1, #w.timers do
        if w.timers[i][1] == 0.10 then watchdog = w.timers[i][2] end
    end
    assert(watchdog ~= nil, "0.10s watchdog registered")

    -- 1. 悬停显示 -> 鼠标焦点离开（LEAVE 丢失）-> 看门狗立即隐藏
    focusFrame = "inv_btn_0"
    btnEvents["inv_btn_0"].enter()
    eq(boxVisible, true, "tooltip shown on ENTER")
    eq(ItemTip.isVisible(), true)
    focusFrame = nil -- 模拟鼠标移回 3D 世界但 LEAVE 未触发
    watchdog()
    eq(boxVisible, false, "watchdog hid sticky tooltip after mouse focus left")
    eq(ItemTip.isVisible(), false)

    -- 2. 打开弹窗立即隐藏
    focusFrame = "inv_btn_0"
    btnEvents["inv_btn_0"].enter()
    eq(ItemTip.isVisible(), true)
    UiPool.register("pet", 999, { layer = 2, visible = false })
    UiPool.open("pet")
    eq(ItemTip.isVisible(), false, "modal open hid tooltip")
    UiPool.close("pet")

    -- 3. 取消选中单位立即隐藏
    focusFrame = "inv_btn_0"
    btnEvents["inv_btn_0"].enter()
    eq(ItemTip.isVisible(), true)
    for i = 1, #w.deselectHandlers do w.deselectHandlers[i](h0, 0) end
    eq(ItemTip.isVisible(), false, "unit deselect hid tooltip")

    -- 4. 点击槽位立即隐藏
    focusFrame = "inv_btn_0"
    btnEvents["inv_btn_0"].enter()
    eq(ItemTip.isVisible(), true)
    btnEvents["inv_btn_0"].click()
    eq(ItemTip.isVisible(), false, "slot click hid tooltip")
end)

spec("UX-HUD: battleCard clears native TimerDialog and sysRibbon buttons avoid text wrap", function()
    local UiLayoutCfg = require("config.ui_layout_cfg")
    local bc = UiLayoutCfg.hud.battleCard
    assert(bc.top <= 0.530, "battleCard.top must sit below native TimerDialog (y~0.538..0.572)")
    assert(bc.top - bc.fullH >= 0.280, "battleCard bottom stays well above command card")

    local rc = UiLayoutCfg.hud.sysRibbon
    local btnW = (rc.w - 5 * 0.002) / 6
    local textW = btnW - 0.013 - 0.0025 - 0.003
    assert(textW >= 0.032, "sysRibbon 6-button text width must fit '装备F3' on single line without wrap")
end)

spec("UX8-1based: native item tooltip binds 1..6 (including bottom-right slot 6) even when index 0 is non-nil, and uses absPos", function()
    local w = makeWorld({ 0 })
    local btnEvents = {}
    local absCalls, relCalls = 0, 0
    local boxVisible = false
    local lastTitle = ""
    -- 模拟 KKWE 1 基返回：0 号位返回占位/父句柄，1..6 为 6 个真实物品格按钮
    local invBtns = {
        [0] = "dummy_header",
        [1] = "inv_1", [2] = "inv_2", [3] = "inv_3", [4] = "inv_4", [5] = "inv_5", [6] = "inv_6",
    }

    w.B.UI = {
        Anchor = { TOP = 1, BOTTOM = 2, LEFT = 3, RIGHT = 4, TOP_LEFT = 5, BOTTOM_LEFT = 6 },
        Align = { LEFT = 1, LEFT_TOP = 2 },
        Event = { ENTER = "enter", LEAVE = "leave", CLICK = "click" },
        isAvailable = function() return true end,
        getGameUI = function() return "game_ui" end,
        createBackdrop = function(n) return n end,
        createText = function(n) return n end,
        setText = function(f, t) if f == "native_item_tip_title" then lastTitle = t end end,
        setSize = noop,
        setAlpha = noop,
        setAbsPos = function() absCalls = absCalls + 1 end,
        setRelPos = function(f, _, rel)
            if rel == "inv_6" or rel == "inv_1" then relCalls = relCalls + 1 end
        end,
        setIgnoreTrackEvents = noop,
        setVisible = noop,
        getInventoryBarButton = function(idx) return invBtns[idx] end,
        getFrameRect = function() return nil end,
        getMouseFocusFrame = function() return "inv_6", true end,
        isWindowActive = function() return true end,
        onEvent = function(btn, ev, fn)
            btnEvents[btn] = btnEvents[btn] or {}
            btnEvents[btn][ev] = fn
        end,
    }
    w.modules["ui.ui_kit"] = {
        CreateBox = function()
            return {
                root = "tip_root",
                setVisible = function(v) boxVisible = v == true end,
                setSize = noop,
            }
        end,
    }

    local Equipment = w.load("modules.equip_system")
    local Hero = w.load("modules.hero_system")
    Equipment.init()
    local h0 = Hero.createForPlayer(0, { id = "H000", name = "Test", primary = "str", stats = { maxHp = 1000 } })
    -- 填满 6 格，第 6 格（右下角，0 基 slot=5）放 w8 斗神战刃
    for _ = 1, 5 do Equipment.acquireNative(0, "w1") end
    Equipment.acquireNative(0, "w8")
    w.selectedUnit = h0

    local ItemTip = w.load("ui.native_item_tip")
    ItemTip.init()
    for i = 1, #w.delays do w.delays[i][2]() end

    assert(btnEvents["inv_6"] ~= nil and btnEvents["inv_6"].enter ~= nil, "bottom-right slot 6 (index 6) must be bound")
    assert(btnEvents["dummy_header"] == nil, "dummy index 0 must not steal slot 0")
    btnEvents["inv_6"].enter()
    eq(boxVisible, true, "slot 6 tooltip shown")
    assert(string.find(lastTitle, "斗神战刃", 1, true) ~= nil, "slot 6 shows 6th item (w8)")
    assert(absCalls >= 1 and relCalls == 0, "tooltip uses setAbsPos instead of anchoring to native SimpleButton")
end)

spec("F10-Safety: Bridge.onUnitDamaged uses single shared trigger and never calls DestroyTrigger synchronously on death", function()
    local trigCreated, trigDestroyed, trigDisabled = 0, 0, 0
    local deathCb = nil
    local afterQueue = {}
    local fakeXG = {
        jass = {
            EVENT_UNIT_DAMAGED = 52,
            GetHandleId = function(u) return u.hid end,
            CreateTrigger = function() trigCreated = trigCreated + 1; return { id = trigCreated } end,
            TriggerRegisterUnitEvent = noop,
            TriggerAddAction = noop,
            DisableTrigger = function() trigDisabled = trigDisabled + 1 end,
            TriggerClearActions = noop,
            DestroyTrigger = function() trigDestroyed = trigDestroyed + 1 end,
        },
        japi = {},
        Timer = {
            every = noop,
            after = function(dt, fn) afterQueue[#afterQueue + 1] = { dt = dt, fn = fn } end,
        },
        Board = {}, Sync = {}, UI = { Anchor = {} },
        Util = require("xg.util"),
        Log = { info = noop, warn = noop, error = noop, errorHandle = noop },
        Event = {
            onUnitDeath = function(fn) deathCb = fn end,
        },
        Player = {},
        Unit = {
            isHero = function(u) return u.isHero == true end,
            isAlive = function(u) return u.alive ~= false end,
        },
        Effect = {},
    }
    local env = setmetatable({}, { __index = _G })
    env.require = function(name)
        if name == "xg.init" then return fakeXG end
        return require(name)
    end
    local B = assert(loadfile("scripts/bridge/engine_bridge.lua", "t", env))()

    -- 注册 210 个普通怪并逐一死亡：全程只建 1 个触发器，死亡回调内 DestroyTrigger 次数严格为 0
    for i = 1, 210 do
        local u = { hid = 1000 + i, alive = true }
        B.onUnitDamaged(u, noop)
        u.alive = false
        deathCb(u)
    end
    eq(trigCreated, 1, "only 1 shared trigger created for 210 units")
    eq(trigDestroyed, 0, "never calls DestroyTrigger synchronously inside death/damage stack")
    assert(#afterQueue == 1, "scheduled deferred recycle once threshold reached")

    -- 执行延迟重建 + 5 秒延迟销毁，此时才安全销毁旧触发器
    afterQueue[1].fn()
    eq(trigCreated, 2, "recycled into fresh shared trigger")
    eq(trigDisabled, 1, "old trigger disabled first")
    eq(trigDestroyed, 0, "old trigger waits 5s before DestroyTrigger")
    afterQueue[2].fn()
    eq(trigDestroyed, 1, "old trigger safely destroyed asynchronously")
end)

spec("WarlordSet-Cleave: 3-piece warlord set cleaves nearby enemies with timed directional VFX even when crit kills primary", function()
    local w = makeWorld({ 0 })
    local damagedCbs = {}
    local timedFx = {}
    local fireHits = {}
    w.B.onUnitDamaged = function(u, fn) damagedCbs[u] = fn; return noop end
    w.B.Effect.timed = function(model, x, y, dur, opts)
        timedFx[#timedFx + 1] = { model = model, x = x, y = y, dur = dur, opts = opts }
    end
    w.B.Effect.burst = noop
    w.B.Effect.floatText = noop
    w.B.Util.angleBetween = function(x1, y1, x2, y2) return math.deg(math.atan(y2 - y1, x2 - x1)) end
    w.B.Unit.enumInRange = function(x, y, r, filterFn)
        local out = {}
        for i = 1, #w.units do
            local u = w.units[i]
            local dx, dy = (u.x or 0) - x, (u.y or 0) - y
            if dx * dx + dy * dy <= r * r and (filterFn == nil or filterFn(u)) then
                out[#out + 1] = u
            end
        end
        return out
    end
    w.modules["core.damage_pipeline"] = {
        TYPE_PHYSICAL = "physical",
        TYPE_MAGIC = "magic",
        configure = noop,
        bind = noop,
        applyLifesteal = noop,
        rollPhysicalCrit = function() return true, 2.0 end,
        pickNearestEnemies = function() return {} end,
        fire = function(o)
            fireHits[#fireHits + 1] = o
            o.target.hp = math.max(0, (o.target.hp or 100) - o.amount)
            return o.amount
        end,
    }
    w.modules["core.element_system"] = { beforeDamage = function() return 1 end, afterDamage = noop, getEnchantFx = noop }

    local Equipment = w.load("modules.equip_system")
    Equipment.init()
    local h0 = w.B.Unit.create(0, "H001", 0, 0)
    Equipment.registerHero(0, h0)
    Equipment.acquireNative(0, "w8")
    Equipment.acquireNative(0, "h7")
    Equipment.acquireNative(0, "o5")

    local primary = w.B.Unit.create(12, "ugho", 120, 0)
    primary.hp = 50 -- 暴击直接击杀主目标
    local side = w.B.Unit.create(12, "ugho", 220, 30)
    side.hp = 1000
    Equipment.watchUnit(primary)

    damagedCbs[primary](100, h0, primary)
    assert(primary.hp == 0, "primary killed by crit")
    assert(side.hp < 1000, "nearby enemy took warlord 3-piece cleave damage")
    assert(#timedFx >= 1 and timedFx[1].opts and timedFx[1].opts.yawDeg ~= nil,
        "cleave plays timed directional VfxSlashHorizontal instead of burst")
end)

spec("SplitBow: w14 split arrows hit up to 3 nearest enemies with core directional VFX even when crit kills primary", function()
    local w = makeWorld({ 0 })
    local damagedCbs = {}
    local timedFx = {}
    w.B.onUnitDamaged = function(u, fn) damagedCbs[u] = fn; return noop end
    w.B.Effect.timed = function(model, x, y, dur, opts, meta)
        timedFx[#timedFx + 1] = { model = model, x = x, y = y, dur = dur, opts = opts, meta = meta }
    end
    w.B.Effect.burst = noop
    w.B.Effect.floatText = noop
    w.B.Util.angleBetween = function(x1, y1, x2, y2) return math.deg(math.atan(y2 - y1, x2 - x1)) end
    w.B.Unit.enumInRange = function(x, y, r, filterFn)
        local out = {}
        for i = 1, #w.units do
            local u = w.units[i]
            local dx, dy = (u.x or 0) - x, (u.y or 0) - y
            if dx * dx + dy * dy <= r * r and (filterFn == nil or filterFn(u)) then
                out[#out + 1] = u
            end
        end
        return out
    end
    w.modules["core.damage_pipeline"] = {
        TYPE_PHYSICAL = "physical",
        TYPE_MAGIC = "magic",
        configure = noop,
        bind = noop,
        applyLifesteal = noop,
        rollPhysicalCrit = function() return true, 1.5 end,
        pickNearestEnemies = function(x, y, r, cnt, owner, excl)
            local out = {}
            for i = 1, #w.units do
                local u = w.units[i]
                if u ~= excl and u.owner ~= owner and (u.hp or 0) > 0 then
                    local dx, dy = (u.x or 0) - x, (u.y or 0) - y
                    if dx * dx + dy * dy <= r * r then out[#out + 1] = u end
                end
            end
            while #out > cnt do out[#out] = nil end
            return out
        end,
        fire = function(o)
            o.target.hp = math.max(0, (o.target.hp or 100) - o.amount)
            return o.amount
        end,
    }
    w.modules["core.element_system"] = { beforeDamage = function() return 1 end, afterDamage = noop, getEnchantFx = noop }

    local Equipment = w.load("modules.equip_system")
    Equipment.init()
    local h0 = w.B.Unit.create(0, "H003", 0, 0)
    Equipment.registerHero(0, h0)
    Equipment.acquireNative(0, "w14") -- 鹰神长弓 split=3

    local primary = w.B.Unit.create(12, "ugho", 300, 0)
    primary.hp = 40
    local e1 = w.B.Unit.create(12, "ugho", 360, 40); e1.hp = 1000
    local e2 = w.B.Unit.create(12, "ugho", 380, -40); e2.hp = 1000
    local e3 = w.B.Unit.create(12, "ugho", 400, 20); e3.hp = 1000
    Equipment.watchUnit(primary)

    timedFx = {}
    damagedCbs[primary](100, h0, primary)
    assert(primary.hp == 0, "primary killed by crit")
    assert(e1.hp < 1000 and e2.hp < 1000 and e3.hp < 1000, "all 3 split arrow targets damaged")
    local splitCoreFx = 0
    for i = 1, #timedFx do
        if timedFx[i].meta and timedFx[i].meta.core and timedFx[i].opts and timedFx[i].opts.yawDeg ~= nil then
            splitCoreFx = splitCoreFx + 1
        end
    end
    assert(splitCoreFx >= 3, "split arrow plays core directional VFX for all 3 split targets")
end)

print(string.format("equipment_ux_spec: %d passed, %d failed", passed, failed))
if failed ~= 0 then os.exit(1) end
