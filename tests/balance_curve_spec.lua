-- 方案 A 数值重构、多人缩放、基地防御塔、渐进吞噬、套装保留与近战对空回归测试（NB1~NB7）
-- 运行方式：lua tests/balance_curve_spec.lua
package.path = "scripts/?.lua;scripts/?/init.lua;" .. package.path

local function noop() end
local function identity(x) return x end
local function eq(actual, expected, label)
    assert(actual == expected, (label or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function makeWorld(users)
    users = users or { 0 }
    local isUserMap = {}
    for _, p in ipairs(users) do
        isUserMap[p] = true
    end

    local w = {
        modules = {},
        gold = {},
        native = {},
        units = {},
        events = {},
        levelHandlers = {},
        timers = {},
        nextHandle = 100,
        heroLevels = {},
        controllers = {},
    }
    for i = 0, 15 do
        w.gold[i] = 20000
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
            MAP_CONTROL_COMPUTER = 2,
            PLAYER_STATE_RESOURCE_GOLD = 1,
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
        },
        Player = {
            get = identity,
            idOf = identity,
            name = function(p) return "P" .. tostring(p) end,
            owner = function(u) return u and u.owner or nil end,
            localPlayer = function() return users[1] end,
            isLocal = function(p) return p == users[1] end,
            activeUsers = function() return users end,
            slotState = function(p) return isUserMap[p] and 1 or 0 end,
            isUser = function(p) return isUserMap[p] == true end,
            isComputer = function(p) return w.controllers[p] == 2 end,
            setController = function(p, c) w.controllers[p] = c end,
            setName = noop,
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
            msg = noop,
            broadcast = noop,
            pingMinimap = noop,
            panCamera = noop,
            selectUnit = noop,
            revealMapFor = noop,
            setAlliance = noop,
            setState = function(p, state, val)
                if state == 1 then w.gold[p] = val end
            end,
        },
        Unit = {
            create = function(p, id, x, y)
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
            damage = function(_, target, amt)
                if target ~= nil then
                    target.hp = math.max(0, (target.hp or 0) - (amt or 0))
                end
            end,
            damageTrue = function(_, target, amt)
                if target ~= nil then
                    target.hp = math.max(0, (target.hp or 0) - (amt or 0))
                end
            end,
            getMoveSpeed = function(u) return u.spd end,
            setMoveSpeed = function(u, v) u.spd = v end,
            setStats = function(u, s)
                if s.maxHp then u.hp, u.maxHp = s.maxHp, s.maxHp end
                if s.damage then u.dmg = s.damage end
                if s.armor then u.armor = s.armor end
                if s.moveSpeed then u.spd = s.moveSpeed end
            end,
            setInvulnerable = noop,
            setScale = noop,
            setColor = noop,
            addAbility = function(u, id) u.abilities[id] = 1 end,
            removeAbility = function(u, id) u.abilities[id] = nil end,
            getAbilityLevel = function(u, id) return u.abilities[id] or 0 end,
            issueAttackMove = noop,
            issueMove = noop,
            issueAttackTarget = noop,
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
        },
        Hero = {
            setLevel = function(u, lv) w.heroLevels[u] = lv end,
            getLevel = function(u) return w.heroLevels[u] or 1 end,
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
            removeFromSlot = function(u, pos)
                local inv = w.native[u]
                if inv == nil then return nil end
                local it = inv[pos]
                inv[pos] = nil
                return it
            end,
            destroy = function(it) if it then it.alive = false end end,
        },
        Stock = { add = noop },
        Effect = { burst = noop, floatText = noop, timed = noop, onUnit = noop, attach = noop, destroy = noop },
        UI = { isAvailable = function() return false end },
        Board = { create = function() return { setCell = noop, show = noop } end },
        Sync = { on = noop, send = noop },
        Event = {
            on = noop,
            emit = noop,
            onUnitDeath = function(fn) w.events.death = fn end,
            onUnitAttacked = noop,
            onHeroLevelUp = function(fn) table.insert(w.levelHandlers, fn) end,
            onSpellEffect = noop,
            onPickupItem = noop,
            onDropItem = noop,
            onUseItem = noop,
            onSellItem = noop,
            onTargetOrder = noop,
            onChat = noop,
            onEsc = noop,
            onKeyDown = noop,
        },
        Timer = {
            after = noop,
            every = function(sec, fn)
                table.insert(w.timers, { sec = sec, fn = fn })
            end,
        },
        onUnitDamaged = function() return noop end,
        onUnitSelected = function() return noop end,
        onUnitDeselected = function() return noop end,
    }
    w.modules["bridge.engine_bridge"] = B
    w.modules["core.unit_marker"] = { attach = noop, clear = noop }
    w.modules["modules.skills.hero_passives"] = { setupForPlayer = noop, onKill = noop }
    w.modules["modules.skills.hero_vela"] = { syncOrb = noop }
    w.modules["modules.skills"] = { applySlow = noop }
    w.modules["ui.hud_top_bar"] = { updatePower = noop, refresh = noop }
    w.modules["ui.hud_battle_card"] = { refresh = noop }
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

spec("NB1: 1~10 wave curve scales smoothly into endgame and EnemyScaling starts at 1.0x / 90s", function()
    local w = makeWorld({ 0 })
    local WavesCfg = w.load("config.waves_cfg")
    local ChallengesCfg = w.load("config.challenges_cfg")
    local EnemyScaling = w.load("modules.enemy_scaling")

    assert(WavesCfg.waves[1].groups[1].hp <= 360, "wave 1 smoothed")
    assert(WavesCfg.waves[5].groups[3].hp >= 12000, "wave 5 boss buffed")
    assert(WavesCfg.waves[9].groups[2].hp >= 13000, "wave 9 elite scaled up")
    assert(WavesCfg.waves[10].groups[3].hp >= 48000, "wave 10 final boss scaled up")
    assert(ChallengesCfg.gearTiers[5].hpMult >= 5.5, "T5 gear boss scaled up")

    eq(WavesCfg.enemyScaling.interval, 90, "enemy scaling interval 90s")
    eq(WavesCfg.enemyScaling.baseHpMult, 1.0, "tier 0 hp mult is 1.0")
    eq(WavesCfg.enemyScaling.baseDmgMult, 1.0, "tier 0 dmg mult is 1.0")
    local sm0 = EnemyScaling.getSpawnMult()
    eq(sm0.hp, 1.0, "initial spawn hp mult 1.0")
    eq(sm0.dmg, 1.0, "initial spawn dmg mult 1.0")
end)

spec("NB2: multiplayer scales down AI teammates (2/1/0/0) and scales up enemy stats & fortress", function()
    local counts = { [1] = 2, [2] = 1, [3] = 0, [4] = 0 }
    local expectedHp = { [1] = 1.00, [2] = 1.55, [3] = 2.15, [4] = 2.80 }
    local expectedDmg = { [1] = 1.00, [2] = 1.12, [3] = 1.24, [4] = 1.36 }
    local expectedArmor = { [1] = 0, [2] = 1, [3] = 2, [4] = 3 }

    for n = 1, 4 do
        local users = {}
        for i = 0, n - 1 do users[#users + 1] = i end
        local w = makeWorld(users)
        local AITeam = w.load("modules.ally_ai")
        local EnemyScaling = w.load("modules.enemy_scaling")
        AITeam.init()
        eq(#AITeam.getAIPlayers(), counts[n], n .. " human(s) AI teammate count")
        eq(EnemyScaling.getUserCount(), n, "detected user count")
        local pm = EnemyScaling.getPlayerCountMult()
        eq(pm.hp, expectedHp[n], n .. " human(s) enemy hp mult")
        eq(pm.dmg, expectedDmg[n], n .. " human(s) enemy dmg mult")
        eq(pm.armor, expectedArmor[n], n .. " human(s) enemy extra armor")
        local sm = EnemyScaling.getSpawnMult()
        eq(sm.hp, expectedHp[n], "spawn mult inherits player hp mult")
    end

    -- 4 人模式下敌方要塞主城（unpl）应按 2.8x 放大至 39200 HP
    local w4 = makeWorld({ 0, 1, 2, 3 })
    w4.modules["modules.equip_system"] = { watchUnit = noop }
    w4.modules["modules.talent_system"] = { grantGoldToAll = noop }
    local EnemyBase = w4.load("modules.enemy_base")
    EnemyBase.init()
    local necropolis
    for _, u in ipairs(w4.units) do
        if u.id == "unpl" then necropolis = u break end
    end
    assert(necropolis ~= nil, "enemy necropolis created")
    eq(necropolis.maxHp, 14000 * 2.80, "4-player necropolis maxHp scaled 2.8x")
end)

spec("NB3: castle base buffed with idempotent per-wave growth while gift tower stays 650 HP", function()
    local w = makeWorld({ 0 })
    local WavesCfg = w.load("config.waves_cfg")
    local Defense = w.load("modules.defense")
    local UpgradesCfg = w.load("config.upgrades_cfg")

    eq(WavesCfg.base.maxHp, 4200, "castle base maxHp 4200")
    eq(WavesCfg.base.armor, 8, "castle base armor 8")
    eq(WavesCfg.initialTowerStats.maxHp, 650, "gift tower base maxHp preserved at 650")
    assert(WavesCfg.builtTowerStats.maxHp >= 1650 and WavesCfg.builtTowerStats.damage >= 105, "built tower buffed")
    eq(UpgradesCfg.costs.repairBase, 120, "repair cost 120")
    eq(UpgradesCfg.costs.repairAmount, 900, "repair amount 900")

    Defense.init()
    local base = Defense.state.baseUnit
    eq(base.maxHp, 4200, "spawned castle starts at 4200 HP")
    base.hp = 3500
    Defense.refreshBaseStats(3)
    eq(base.maxHp, 5400, "wave 3 castle maxHp 4200 + 3*400 = 5400")
    eq(base.hp, 4700, "wave 3 castle heals +1200 delta")
    eq(base.abilities["AId1"], 1, "wave 3 grants +1 armor via AId1")

    -- 同波重复刷新幂等，不再次叠加
    Defense.refreshBaseStats(3)
    eq(base.maxHp, 5400, "idempotent refresh keeps maxHp")
    eq(base.hp, 4700, "idempotent refresh does not overheal")
end)

spec("NB4: -up tightened to 160+65n (+3); talent procs every 2 levels, minEnemyMult=0.75, reroll escalates and resets", function()
    local w = makeWorld({ 0 })
    local Hero = w.load("modules.hero_system")
    local Talent = w.load("modules.talent_system")
    local Defense = w.load("modules.defense")
    local UpgradesCfg = w.load("config.upgrades_cfg")
    local TalentsCfg = w.load("config.talents_cfg")
    w.modules["modules.ally_ai"] = { refreshAllFighters = noop }
    w.load("modules.equip_system").init()
    Talent.init()

    local hero = Hero.createForPlayer(0, { id = "H000", name = "Test", primary = "int", stats = { maxHp = 1000 } })
    eq(UpgradesCfg.costs.upgradeBase, 160, "upgradeBase 160")
    eq(UpgradesCfg.costs.upgradeStep, 65, "upgradeStep 65")
    eq(UpgradesCfg.costs.upgradeAmount, 3, "upgradeAmount 3")
    eq(Hero.getUpgradeCost(0), 160, "first -up costs 160")
    eq(Hero.upgradeStatsBatch(0, 2), 2, "2 upgrades succeed (160 + 225)")
    eq(Hero.getUpgradeCost(0), 290, "third -up costs 290")

    -- 仅偶数级触发肉鸽三选一
    w.heroLevels[hero] = 2
    for _, h in ipairs(w.levelHandlers) do h(hero) end
    eq(Talent.getPendingCount(0), 1, "Lv.2 triggers talent")
    w.heroLevels[hero] = 3
    for _, h in ipairs(w.levelHandlers) do h(hero) end
    eq(Talent.getPendingCount(0), 1, "Lv.3 does NOT trigger talent")
    w.heroLevels[hero] = 4
    for _, h in ipairs(w.levelHandlers) do h(hero) end
    eq(Talent.getPendingCount(0), 2, "Lv.4 triggers second talent")

    -- 刷新费用同张卡 300 -> 450 -> 600，选卡后下一张回到 300
    eq(Talent.getRerollCost(0), 300, "initial reroll 300")
    eq(Talent.reroll(0), true, "first reroll")
    eq(Talent.getRerollCost(0), 450, "second reroll 450")
    eq(Talent.reroll(0), true, "second reroll")
    eq(Talent.getRerollCost(0), 600, "third reroll 600")
    local pickId = Talent.getPending(0).ids[1]
    eq(Talent.pick(0, pickId), true, "pick first pending card")
    eq(Talent.getRerollCost(0), 300, "next card reroll resets to 300")

    -- 敌方减益下限锁定 0.75
    eq(TalentsCfg.minEnemyMult, 0.75, "minEnemyMult is 0.75")
    for _ = 1, 8 do
        Talent.offer(0, "e_hp", "gold")
        Talent.pick(0, "e_hp")
    end
    eq(Defense.state.enemyDebuff.hpMult, 0.75, "enemy hp debuff clamped at 0.75")
end)

spec("NB5: progressive devour pill 3000+500n (cannot bypass by hoarding), crit 100% cap, affix floor, w6 legendary", function()
    local w = makeWorld({ 0 })
    local Equipment = w.load("modules.equip_system")
    local ItemsCfg = w.load("config.items_cfg")
    local Hero = w.load("modules.hero_system")
    local AttrManager = w.load("core.attr_manager")
    Equipment.init()
    Hero.createForPlayer(0, { id = "H000", name = "Mage", primary = "int", stats = { maxHp = 1000 } })

    -- 法系传说武器 w6
    eq(ItemsCfg.itemById.w6.rarity, 5, "w6 upgraded to rarity 5")
    assert(ItemsCfg.itemById.w6.stats.int >= 30, "w6 grants strong int")

    -- 渐进吞噬丹：买囤也计入 n，吞噬后价格继续按 collection + pills 保持正确
    eq(Equipment.getDevourPillPrice(0), 3000, "1st pill 3000G")
    eq(Equipment.buyDevourPill(0), true, "buy 1st pill")
    eq(Equipment.getDevourPillPrice(0), 3500, "2nd pill 3500G even before consuming 1st")
    eq(Equipment.buyDevourPill(0), true, "buy 2nd pill")
    eq(Equipment.getDevourPillPrice(0), 4000, "3rd pill 4000G")

    Equipment.acquireNative(0, "w1")
    eq(Equipment.devour(0, 1), true, "devour w1 consumes 1 pill -> 1 collection + 1 pill")
    eq(Equipment.getDevourPillPrice(0), 4000, "collection(1)+pills(1)=2 => still 4000G")

    -- 暴击与法术暴击上限 100% 截断
    AttrManager.setSource(0, "test_crit", { crit = 135, spellCrit = 140 })
    local total = AttrManager.getTotal(0)
    eq(total.crit, 100, "crit capped at 100%")
    eq(total.spellCrit, 100, "spellCrit capped at 100%")

    -- 高品阶掉落词条不低于保底
    Equipment.acquireNative(0, "w5") -- rarity 5, floorRatio=0.35
    local bagList = Equipment.getNativeItems(0)
    local w5Entry = bagList[1] and bagList[1].entry or nil
    assert(w5Entry ~= nil and w5Entry.affixes ~= nil and #w5Entry.affixes >= 2, "rarity 5 has >=2 affixes")
    local byKey = {}
    for _, def in ipairs(ItemsCfg.affixPool) do byKey[def.key] = def end
    for _, af in ipairs(w5Entry.affixes) do
        local def = byKey[af.key]
        local floorVal = math.floor(def.min + (def.max - def.min) * 0.35 + 0.5)
        assert(af.val >= floorVal, "rarity 5 affix >= 35% floor: " .. af.key)
    end
end)

spec("NB6: devouring set items with empty native 6 slots preserves 2/3-piece set bonuses in AttrManager", function()
    local w = makeWorld({ 0 })
    local Equipment = w.load("modules.equip_system")
    local Hero = w.load("modules.hero_system")
    Equipment.init()
    Hero.createForPlayer(0, { id = "H001", name = "Warlord", primary = "str", stats = { maxHp = 1280 } })

    for _ = 1, 3 do
        eq(Equipment.buyDevourPill(0), true, "buy pill")
    end

    -- 依次获得并吞噬 斗神套（w8, h7, o5），每次都清空原生 6 格
    for _, id in ipairs({ "w8", "h7", "o5" }) do
        Equipment.acquireNative(0, id)
        -- 清除随机词条，保证只测基础+套装数值
        local list = Equipment.getNativeItems(0)
        list[1].entry.affixes = nil
        eq(Equipment.devour(0, 1), true, "devour set item " .. id)
    end

    eq(#Equipment.getNativeItems(0), 0, "native 6 slots completely empty")
    eq(#Equipment.getCollection(0), 3, "3 items in devour collection")
    local sets = Equipment.getActiveSets(0)
    eq(sets.warlord.count, 3, "warlord 3-piece active purely from collection")

    local s = Equipment.getStats(0)
    -- w8(cleave=0)+h7(0)+o5(0) + 3件套 cleave+25 => 25
    eq(s.cleave, 25, "3-piece warlord set cleave +25 active after devour")
    -- w8(dmg=125)+3件套(dmg=45) => 170
    eq(s.dmg, 170, "base + 3-piece warlord set dmg 170 active after devour")
    -- w8(str=24)+h7(str=20)+o5(str=14)+3件套(str=15) => 73
    eq(s.str, 73, "base + 3-piece warlord set str 73 active after devour")

    -- 原生穿同件 w8 不重复累加套装进度
    Equipment.acquireNative(0, "w8")
    local setsAfter = Equipment.getActiveSets(0)
    eq(setsAfter.warlord.count, 3, "duplicate w8 in native does not exceed 3")
end)

spec("NB7: late-game skill scaling & spellAmp lift 25-min skill damage without altering early baseline or native attacks", function()
    local w = makeWorld({ 0 })
    local Bridge = w.load("bridge.engine_bridge")
    local Defense = w.load("modules.defense")
    local Equipment = w.load("modules.equip_system")
    local Hero = w.load("modules.hero_system")
    local Damage = w.load("core.damage_pipeline")
    local AttrManager = w.load("core.attr_manager")
    Defense.init()
    Equipment.init()
    Damage.configure({
        baseCritDamage = 180,
        skillScaling = { enabled = true, apBaseline = 120, apDivisor = 300, lvPivot = 6, lvPer = 0.08 },
    })

    local hero = Hero.createForPlayer(0, { id = "H005", name = "DK", primary = "int", stats = { maxHp = 920 } })
    local foe = Bridge.Unit.create(11, "ugho", 100, 0)
    foe.maxHp = 999999
    foe.hp = 999999

    -- 1) 前期基线：Lv3 / AP=60 / spellAmp=0 => 技能倍率严格 1.0x
    w.heroLevels[hero] = 3
    Bridge.Unit.setBaseDamage(hero, 57.5) -- +2.5 = 60 AP
    local dealtEarly = Damage.fire { source = hero, target = foe, amount = 200, type = Damage.TYPE_MAGIC }
    eq(math.floor(dealtEarly + 0.5), 200, "early game skill damage stays at 1.0x baseline")

    -- 2) 25 分钟后期：Lv22 / AP=1320 / spellAmp=80% / spellCrit=100%
    -- growthMult = 1 + (1320-120)/300 + (22-6)*0.08 = 1 + 4 + 1.28 = 6.28
    -- ampMult = 1.80; auto spellCrit (180%) => 200 * 6.28 * 1.80 * 1.80 = 4069.44
    w.heroLevels[hero] = 22
    AttrManager.setSource(0, "test_late", { spellAmp = 80, spellCrit = 100 })
    AttrManager.recalc(0)
    Bridge.Unit.setBaseDamage(hero, 1317.5) -- +2.5 = 1320 AP
    local dealtLate = Damage.fire { source = hero, target = foe, amount = 200, type = Damage.TYPE_MAGIC }
    assert(dealtLate > 4000 and dealtLate < 4150, "late-game skill damage scales ~20x with AP+Lv+spellAmp+autoSpellCrit")

    -- 3) 普攻派生伤害 (fromNativeAttack) 不受 skillScaling / spellAmp 重复放大
    local dealtNativeDerived = Damage.fire {
        source = hero, target = foe, amount = 200, type = Damage.TYPE_PHYSICAL, fromNativeAttack = true,
    }
    eq(math.floor(dealtNativeDerived + 0.5), 200, "fromNativeAttack bypasses skillScaling and spellAmp")
end)

print(string.format("\nbalance_curve_spec: %d passed, %d failed", passed, failed))
assert(failed == 0)
