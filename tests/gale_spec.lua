-- 疾风·千刃（剑圣 H002）技能组 GL1 自动化回归测试
-- 覆盖 Q 瞬影拔刀斩 / W 疾风剑意 / E 寒岚剑刃风暴 / R 无双瞬狱斩 的正反例与边界清理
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
        anims = {},
        tips = {},
        attrSources = {},
        applyCalls = 0,
        rawAgiWrites = 0,
        rawSpeedWrites = 0,
        galeBonusCalls = 0,
        spellHandlers = {},
        deathHandlers = {},
        buffs = {},
        state = { currentWave = 1, isGameOver = false },
    }

    local function dist(x1, y1, x2, y2)
        return math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    end

    local function createUnit(owner, typeId, x, y, hp, agi)
        w.nextHandle = w.nextHandle + 1
        local u = {
            handle = w.nextHandle,
            owner = owner,
            typeId = typeId,
            x = x or 0,
            y = y or 0,
            hp = hp or 1000,
            maxHp = hp or 1000,
            level = 5,
            agi = agi or 60,
            facing = 0,
            invuln = false,
            structure = false,
            abilities = { A009 = 1, A010 = 1, A011 = 1, A012 = 1 },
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

    function w.kill(u)
        u.hp = 0
        for i = 1, #w.deathHandlers do
            w.deathHandlers[i](u)
        end
        -- 模拟 BuffManager 死亡回收
        local map = w.buffs[u]
        if map then
            for k, h in pairs(map) do
                map[k] = nil
                if h.onDetach then h.onDetach(h) end
            end
        end
    end

    local B = {
        Player = {
            owner = function(u) return u and u.owner or 0 end,
            idOf = function(p) return p or 0 end,
            activeUsers = function() return { 0 } end,
            forEachUser = function(fn) fn(0, 0) end,
        },
        Unit = {
            isAlive = function(u) return u ~= nil and u.hp > 0 end,
            isStructure = function(u) return u ~= nil and u.structure == true end,
            isEnemy = function(u, p) return u ~= nil and u.owner ~= p end,
            typeId = function(u) return u and u.typeId or "" end,
            handleId = function(u) return u and u.handle or 0 end,
            getXY = function(u) return u.x, u.y end,
            setXY = function(u, x, y) u.x, u.y = x, y end,
            getHp = function(u) return u.hp end,
            getMaxHp = function(u) return u.maxHp end,
            setFacing = function(u, deg) u.facing = deg end,
            setInvulnerable = function(u, flag) u.invuln = flag == true end,
            setAnimation = function(u, anim)
                w.anims[#w.anims + 1] = { u = u, anim = anim, at = w.now }
                u.lastAnim = anim
            end,
            setMoveSpeed = function() w.rawSpeedWrites = w.rawSpeedWrites + 1 end,
            getMoveSpeed = function() return 320 end,
            getAbilityLevel = function(u, id) return (u and u.abilities and u.abilities[id]) or 0 end,
            enumInRange = function(x, y, r, filter)
                local out = {}
                -- 故意逆序返回以验证模块内部确定性排序
                for i = #w.units, 1, -1 do
                    local u = w.units[i]
                    if dist(x, y, u.x, u.y) <= r and (not filter or filter(u)) then
                        out[#out + 1] = u
                    end
                end
                return out
            end,
        },
        Hero = {
            getLevel = function(u) return u.level or 1 end,
            getAgi = function(u) return u.agi or 0 end,
            setAgi = function() w.rawAgiWrites = w.rawAgiWrites + 1 end,
        },
        Timer = {
            after = function(sec, fn) return addTimer(sec, false, fn) end,
            every = function(sec, fn) return addTimer(sec, true, fn) end,
        },
        Event = {
            onSpellEffect = function(id, fn) w.spellHandlers[id] = fn end,
            onUnitDeath = function(fn) w.deathHandlers[#w.deathHandlers + 1] = fn end,
        },
        Effect = {
            timed = function(path, x, y, dur, scale)
                w.fx[#w.fx + 1] = { kind = "timed", path = path, x = x, y = y, dur = dur, scale = scale }
            end,
            onUnit = function(path, u, pt, dur)
                w.fx[#w.fx + 1] = { kind = "unit", path = path, u = u, pt = pt, dur = dur }
            end,
            create = function(path, x, y)
                local h = { path = path, x = x, y = y, alive = true }
                w.fx[#w.fx + 1] = { kind = "create", h = h }
                return h
            end,
            move = function(h, x, y) if h then h.x, h.y = x, y end end,
            destroy = function(h) if h then h.alive = false end end,
            floatText = noop,
        },
        Util = {
            s2id = function(s) return s end,
            id2s = function(s) return s end,
            angleBetween = function(x1, y1, x2, y2)
                return math.deg(math.atan(y2 - y1, x2 - x1))
            end,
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
        },
        PlaySoundAt = function(path, x, y)
            w.sounds[#w.sounds + 1] = { path = path, x = x, y = y }
        end,
        setAbilityArt = noop,
        setAbilityTip = function(u, id, tip) w.tips[id] = tip end,
        setAbilityUberTip = noop,
        Log = { info = noop, warn = noop, error = noop },
    }

    local BuffManager = {
        apply = function(u, opts)
            w.buffs[u] = w.buffs[u] or {}
            local old = w.buffs[u][opts.key]
            local h = { target = u, key = opts.key, data = opts.data or {}, onDetach = opts.onDetach }
            if old ~= nil then
                if old.timer then old.timer.cancel() end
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
        get = function(u, key) return w.buffs[u] and w.buffs[u][key] or nil end,
    }

    local AttrManager = {
        setSource = function(pid, key, tbl)
            w.attrSources[pid] = w.attrSources[pid] or {}
            w.attrSources[pid][key] = tbl
        end,
        removeSource = function(pid, key)
            if w.attrSources[pid] then w.attrSources[pid][key] = nil end
        end,
        recalc = function() w.applyCalls = w.applyCalls + 1 end,
    }

    local Damage = {
        TYPE_MAGIC = "magic",
        TYPE_PHYSICAL = "physical",
        rollSpellCrit = function() return 1 end,
        fire = function(o)
            w.hits[#w.hits + 1] = {
                source = o.source,
                target = o.target,
                amount = o.amount,
                type = o.type,
                element = o.element,
                isSecondary = o.isSecondary == true,
                at = w.now,
            }
            o.target.hp = math.max(0, o.target.hp - o.amount)
            return o.amount
        end,
    }

    local Skills = {
        applySlow = function(t, ratio, dur)
            w.slows[#w.slows + 1] = { target = t, ratio = ratio, dur = dur }
        end,
    }

    local EventBus = {
        on = noop,
        emit = noop,
    }

    local Entity = {
        getHeroPid = function(u) return u and u.owner or nil end,
        getHero = function() return w.hero end,
    }

    package.loaded["bridge.engine_bridge"] = B
    package.loaded["core.match_state"] = { isOver = function() return w.state.isGameOver end }
    package.loaded["core.entity"] = Entity
    package.loaded["core.damage_pipeline"] = Damage
    package.loaded["core.buff_manager"] = BuffManager
    package.loaded["core.attr_manager"] = AttrManager
    package.loaded["core.event_bus"] = EventBus
    package.loaded["modules.defense"] = nil
    package.loaded["modules.equip_system"] = nil
    package.loaded["modules.skills"] = Skills
    package.loaded["modules.hero_system"] = nil
    package.loaded["modules.skills.hero_gale"] = nil

    w.Gale = require("modules.skills.hero_gale")
    w.Gale.init()
    w.hero = createUnit(0, "H002", 0, 0, 1000, 60)
    return w
end

spec("GL1-Q: corridor dash slash hits inside corridor + delayed echo burst, ignores outside & cancels on death", function()
    local w = makeWorld()
    local in1 = w.createUnit(11, "ugho", 180, 0, 2000)
    local in2 = w.createUnit(11, "ugho", 420, 60, 2000)
    local outSide = w.createUnit(11, "ugho", 250, 260, 2000) -- 横向超出走廊宽度
    local outFar = w.createUnit(11, "ugho", 800, 0, 2000)   -- 超出最大冲刺距离

    w.Gale.castQ(w.hero, 500, 0)
    w.advance(0.25)
    -- 冲刺完成，英雄位移到约 (500, 0)，走廊内 2 名敌人受到一段斩击（光属性），外部 2 名不受伤
    assert(math.abs(w.hero.x - 500) < 10, "hero dashed to clamped target")
    eq(#w.hits, 2, "initial dash hit 2 corridor targets")
    eq(w.hits[1].target, in1, "deterministic handleId order first")
    eq(w.hits[2].target, in2, "deterministic handleId order second")
    eq(w.hits[1].element, "light", "Q uses light element")
    eq(outSide.hp, 2000, "side enemy outside corridor untouched")
    eq(outFar.hp, 2000, "far enemy beyond dash untouched")

    -- 再过 0.40s：延迟居合回响二段斩爆命中 2 名标记目标并减速
    w.advance(0.45)
    eq(#w.hits, 4, "delayed echo hit 2 marked targets")
    assert(#w.slows >= 2, "echo burst slowed targets")

    -- 反例：冲刺期间死亡，不触发二段斩爆
    local w2 = makeWorld()
    local e = w2.createUnit(11, "ugho", 220, 0, 2000)
    w2.Gale.castQ(w2.hero, 400, 0)
    w2.advance(0.10)
    w2.kill(w2.hero)
    local hitsAtDeath = #w2.hits
    w2.advance(1.0)
    eq(#w2.hits, hitsAtDeath, "no echo damage after hero dies")
    local _ = e
end)

spec("GL1-W: uses AttrManager (no raw SetHeroAgi/setMoveSpeed), deals wind burst, cleans up on expiry and death", function()
    local w = makeWorld()
    local near = w.createUnit(11, "ugho", 180, 0, 2000)
    local far = w.createUnit(11, "ugho", 500, 0, 2000)

    w.Gale.castW(w.hero)
    eq(w.rawAgiWrites, 0, "must not directly mutate SetHeroAgi")
    eq(w.rawSpeedWrites, 0, "must not directly mutate setMoveSpeed")
    local src = w.attrSources[0] and w.attrSources[0]["skill_gale_stance"]
    assert(src ~= nil and src.agi >= 45 and src.spd >= 70 and src.crit >= 15, "AttrManager source applied")
    eq(#w.hits, 1, "cast wind burst hit near enemy")
    eq(w.hits[1].target, near, "hit near enemy")
    eq(far.hp, 2000, "far enemy untouched")

    -- 到期回收
    w.advance(7.5)
    eq(w.attrSources[0]["skill_gale_stance"], nil, "source removed after duration")

    -- 死亡立即回收
    w.Gale.castW(w.hero)
    assert(w.attrSources[0]["skill_gale_stance"] ~= nil)
    w.kill(w.hero)
    eq(w.attrSources[0]["skill_gale_stance"], nil, "source removed on death")
end)

spec("GL1-E: spin animation + AttrManager speed + high-cadence frost pulses & outer cleave + clean cancel", function()
    local w = makeWorld()
    local inner = w.createUnit(11, "ugho", 180, 0, 10000)
    local outer = w.createUnit(11, "ugho", 310, 0, 10000) -- 仅每 3 跳外圈寒岚裂斩可命中

    w.Gale.castE(w.hero)
    eq(w.hero.lastAnim, "spin", "plays Blademaster spin animation")
    assert(w.attrSources[0]["skill_blade_storm"] ~= nil, "spin speed source applied")

    w.advance(1.15) -- 3 次 0.35s 脉冲：第 3 次触发外圈寒岚裂斩
    local innerHits, outerHits = 0, 0
    for i = 1, #w.hits do
        if w.hits[i].target == inner then innerHits = innerHits + 1 end
        if w.hits[i].target == outer then outerHits = outerHits + 1 end
    end
    assert(innerHits >= 3, "inner target hit by high-cadence pulses")
    assert(outerHits >= 1, "outer target hit by every-3rd frost cleave")

    -- 结束后清理速度来源、特效并恢复 stand 动画
    w.advance(4.0)
    eq(w.attrSources[0]["skill_blade_storm"], nil, "storm speed source cleaned")
    eq(w.hero.lastAnim, "stand", "restored stand animation")

    -- 死亡立即中止并不再继续产生伤害
    local w2 = makeWorld()
    w2.createUnit(11, "ugho", 150, 0, 10000)
    w2.Gale.castE(w2.hero)
    w2.advance(0.4)
    w2.kill(w2.hero)
    local countAtDeath = #w2.hits
    w2.advance(5.0)
    eq(#w2.hits, countAtDeath, "no pulses after death")
    eq(w2.attrSources[0]["skill_blade_storm"], nil, "speed source cleaned on death")
end)

spec("GL1-R: omnislash grants temporary invulnerability, spreads slashes across enemies, guarantees invuln cleanup", function()
    local w = makeWorld()
    local e1 = w.createUnit(11, "ugho", 200, 0, 5000)
    local e2 = w.createUnit(11, "ugho", 350, 120, 5000)
    local e3 = w.createUnit(11, "ugho", 260, -140, 5000)

    w.Gale.castR(w.hero, 260, 0)
    eq(w.hero.invuln, true, "invulnerable during omnislash")
    w.advance(1.6)
    -- 9 跳均应分摊到全部 3 名敌人
    local seen = {}
    for i = 1, #w.hits do seen[w.hits[i].target] = true end
    assert(seen[e1] and seen[e2] and seen[e3], "omnislash hit all 3 enemies")

    -- 终段结算完毕：解除无敌并打出烈焰终结爆发
    w.advance(0.6)
    eq(w.hero.invuln, false, "invulnerability cleanly lifted after finale")
    assert(#w.hits >= 12, "9 slashes + finale burst hits")

    -- 反例：局终立即解除无敌并停止后续斩击
    local w2 = makeWorld()
    w2.createUnit(11, "ugho", 200, 0, 5000)
    w2.Gale.castR(w2.hero, 200, 0)
    eq(w2.hero.invuln, true)
    w2.advance(0.4)
    w2.state.isGameOver = true
    local hitsAtEnd = #w2.hits
    w2.advance(2.5)
    eq(w2.hero.invuln, false, "invulnerability lifted on game over")
    eq(#w2.hits, hitsAtEnd, "no hits after game over")
end)

print(string.format("gale_spec: %d passed, %d failed", passed, failed))
if failed ~= 0 then os.exit(1) end
