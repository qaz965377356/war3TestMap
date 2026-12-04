-- 五系元素附着、英雄武器附魔与反应聚爆定制 3D 特效测试（EL1~EL4）
-- 运行方式：lua tests/element_vfx_spec.lua
package.path = "scripts/?.lua;scripts/?/init.lua;" .. package.path

local function noop() end
local function identity(x) return x end
local function eq(actual, expected, label)
    assert(actual == expected, (label or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function makeWorld()
    local w = {
        modules = {},
        effects = {},
        timedEffects = {},
        deathHandlers = {},
        gold = { [0] = 20000 },
        native = {},
        units = {},
        nextHandle = 100,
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
        },
        Player = {
            get = identity,
            idOf = identity,
            name = function(p) return "P" .. tostring(p) end,
            owner = function(u) return u and u.owner or nil end,
            localPlayer = function() return 0 end,
            isLocal = function(p) return p == 0 end,
            activeUsers = function() return { 0 } end,
            isUser = function(p) return p == 0 end,
            forEachUser = function(fn) fn(0, 0) end,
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
            setState = noop,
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
                    vertexColor = { 255, 255, 255, 255 },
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
            typeId = function(u) return u and u.id or 0 end,
            handleId = function(u) return u and u.handle or 0 end,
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
            setState = noop,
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
            setVertexColor = function(u, r, g, b, a) u.vertexColor = { r, g, b, a } end,
            pause = function(u, on) u.paused = on end,
            setInvulnerable = noop,
            setScale = noop,
            addAbility = function(u, id) u.abilities[id] = 1 end,
            removeAbility = function(u, id) u.abilities[id] = nil end,
            getAbilityLevel = function(u, id) return u.abilities[id] or 0 end,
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
        Effect = {
            burst = noop,
            floatText = noop,
            attach = function(path, unit, point)
                local rec = { path = path, unit = unit, point = point, destroyed = false }
                w.effects[#w.effects + 1] = rec
                return rec
            end,
            destroy = function(rec)
                if rec then rec.destroyed = true end
            end,
            timed = function(path, x, y, dur, scale)
                w.timedEffects[#w.timedEffects + 1] = { path = path, x = x, y = y, dur = dur, scale = scale }
            end,
        },
        UI = { isAvailable = function() return false end },
        Board = { create = function() return { setCell = noop, show = noop } end },
        Sync = { on = noop, send = noop },
        Event = {
            on = noop,
            emit = noop,
            onUnitDeath = function(fn) table.insert(w.deathHandlers, fn) end,
            onUnitAttacked = noop,
            onHeroLevelUp = noop,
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
                if sec == 0.05 or sec == 0.1 then
                    w.buffTick = fn
                end
                return { cancel = noop }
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

    function w.die(u, killer)
        u.hp = 0
        for _, fn in ipairs(w.deathHandlers) do
            fn(u, killer)
        end
    end

    return w, B
end

local function activeEffects(w, unit, point)
    local out = {}
    for _, e in ipairs(w.effects) do
        if not e.destroyed and (unit == nil or e.unit == unit) and (point == nil or e.point == point) then
            out[#out + 1] = e
        end
    end
    return out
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

spec("EL1: all 5 elements mount dedicated custom overhead & chest MDX models, refresh idempotently, and swap cleanly", function()
    local w, B = makeWorld()
    local Elements = w.load("core.element_system")
    Elements.init()

    local expected = {
        fire = { [[elements\models\ElementMarkFire.mdx]], [[elements\models\ElementEnchantFire.mdx]] },
        frost = { [[elements\models\ElementMarkFrost.mdx]], [[elements\models\ElementEnchantFrost.mdx]] },
        water = { [[elements\models\ElementMarkWater.mdx]], [[elements\models\ElementEnchantWater.mdx]] },
        thunder = { [[elements\models\ElementMarkThunder.mdx]], [[elements\models\ElementEnchantThunder.mdx]] },
        light = { [[elements\models\ElementMarkLight.mdx]], [[elements\models\ElementEnchantLight.mdx]] },
    }

    local order = { "fire", "frost", "water", "thunder", "light" }
    local target = B.Unit.create(11, "ugho", 100, 200)
    for _, el in ipairs(order) do
        local paths = expected[el]
        Elements.afterDamage(target, el)
        eq(Elements.getBuff(target), el, "attached element " .. el)
        local oh = activeEffects(w, target, "overhead")
        local ch = activeEffects(w, target, "chest")
        eq(#oh, 1, el .. " single overhead handle")
        eq(#ch, 1, el .. " single chest handle")
        eq(oh[1].path, paths[1], el .. " custom overhead model")
        eq(ch[1].path, paths[2], el .. " custom chest model")
    end

    -- 同元素重复命中不重复创建句柄
    local countBefore = #w.effects
    Elements.afterDamage(target, "light")
    eq(#w.effects, countBefore, "same element refresh creates no duplicate handles")

    -- 死亡立即销毁全部附着特效
    w.die(target, nil)
    eq(#activeEffects(w, target), 0, "death cleans up all element attach handles")
end)

spec("EL2/EL4: hero weapon enchant mounts custom MDX on weapon, stays idempotent, survives devour, and cleans up on death/revive/finish", function()
    local w, B = makeWorld()
    local Equipment = w.load("modules.equip_system")
    local Hero = w.load("modules.hero_system")
    local Match = w.load("core.match_state")
    Equipment.init()

    local hero = Hero.createForPlayer(0, { id = "H001", name = "Warlord", primary = "str", stats = { maxHp = 1280 } })
    eq(#activeEffects(w, hero, "weapon"), 0, "no enchant weapon -> no weapon vfx")

    -- 装备冰刃 w11
    Equipment.acquireNative(0, "w11")
    local wfx = activeEffects(w, hero, "weapon")
    eq(#wfx, 1, "w11 mounts frost weapon vfx")
    eq(wfx[1].path, [[elements\models\ElementEnchantFrost.mdx]], "frost weapon model")

    -- 幂等重算不重建句柄
    local totalBefore = #w.effects
    Equipment.applyHeroStats(0)
    eq(#w.effects, totalBefore, "idempotent applyHeroStats does not recreate weapon vfx")

    -- 吞噬冰刃后脱空原生 6 格，英雄仍保留冰附魔微光
    Equipment.buyDevourPill(0)
    eq(Equipment.devour(0, 1), true, "devour w11")
    wfx = activeEffects(w, hero, "weapon")
    eq(#wfx, 1, "devoured enchant remains active on weapon")
    eq(wfx[1].path, [[elements\models\ElementEnchantFrost.mdx]], "devoured frost vfx preserved")

    -- 穿戴火刃 w12（原生 6 格优先级高于吞噬收藏）切换为火附魔微光
    Equipment.acquireNative(0, "w12")
    wfx = activeEffects(w, hero, "weapon")
    eq(#wfx, 1, "single weapon vfx after switching to fire")
    eq(wfx[1].path, [[elements\models\ElementEnchantFire.mdx]], "switched to fire weapon model")

    -- 英雄死亡立即清理，复活自动重挂
    w.die(hero, nil)
    eq(#activeEffects(w, hero, "weapon"), 0, "hero death clears weapon enchant vfx")
    hero.hp = hero.maxHp
    Equipment.onHeroRevived(0)
    wfx = activeEffects(w, hero, "weapon")
    eq(#wfx, 1, "hero revive restores weapon enchant vfx")
    eq(wfx[1].path, [[elements\models\ElementEnchantFire.mdx]], "restored fire weapon model")

    -- 局终 100% 清理
    Match.finish("victory")
    eq(#activeEffects(w, hero, "weapon"), 0, "match finish clears weapon enchant vfx")
end)

spec("EL3: elemental reaction consumes mark and spawns custom ElementReactBurst.mdx; ICD blocks repeat", function()
    local w, B = makeWorld()
    local Elements = w.load("core.element_system")
    Elements.init()

    local src = B.Unit.create(0, "H000", 0, 0)
    local target = B.Unit.create(11, "uabo", 200, 300)

    -- 挂火
    Elements.afterDamage(target, "fire")
    eq(#activeEffects(w, target), 2, "fire mark mounted")

    -- 冰属性引爆融化
    w.timedEffects = {}
    local mult = Elements.beforeDamage(target, "frost", src)
    eq(mult, 2.0, "melt reaction x2.0")
    eq(Elements.getBuff(target), nil, "reaction consumes attached fire mark")
    eq(#activeEffects(w, target), 0, "reaction destroys mark vfx handles")

    local foundBurst = false
    for _, fx in ipairs(w.timedEffects) do
        if fx.path == [[elements\models\ElementReactBurst.mdx]] then
            foundBurst = true
            break
        end
    end
    assert(foundBurst, "custom ElementReactBurst.mdx played on reaction")

    -- 6s ICD 内挂水再打雷不触发反应与聚爆
    Elements.afterDamage(target, "water")
    w.timedEffects = {}
    local icdMult = Elements.beforeDamage(target, "thunder", src)
    eq(icdMult, 1, "reaction blocked during 6s ICD")
    eq(#w.timedEffects, 0, "no burst vfx during ICD")
end)

print(string.format("\nelement_vfx_spec: %d passed, %d failed", passed, failed))
assert(failed == 0)
