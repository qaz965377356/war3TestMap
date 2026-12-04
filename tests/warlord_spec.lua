-- 斗神·破军（H001 Ogrh）方案 A 重做回归测试：WL1–WL5 全正反例与边界清理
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

local function assertTrue(cond, msg)
    if not cond then
        error(msg or "expected true", 2)
    end
end

local function approx(a, b, eps, msg)
    if math.abs((a or 0) - (b or 0)) > (eps or 1e-4) then
        error(string.format("%s: expected ~%s, got %s", msg or "approx mismatch", tostring(b), tostring(a)), 2)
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
        rawStrWrites = 0,
        rawSpeedWrites = 0,
        rawPauseCalls = 0,
        enableFlyCalls = 0,
        spellHandlers = {},
        endCastHandlers = {},
        deathHandlers = {},
        eventListeners = {},
        buffs = {},
        state = {
            currentWave = 1,
            isGameOver = false,
            heroSpecWidget = { [0] = "warlord" },
            heroPassiveKey = { [0] = "warlord" },
            heroSpec = {},
        },
        matchOver = false,
    }

    local function dist(x1, y1, x2, y2)
        return math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    end

    local function createUnit(owner, typeId, x, y, hp, str)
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
            str = str or 50,
            baseDamage = 40,
            facing = 0,
            timeScale = 1.0,
            flyHeight = 0,
            scale = 1.0,
            isHero = (owner == 0 and typeId == "H001"),
            structure = false,
            abilities = { A005 = 1, A006 = 1, A007 = 1, A008 = 1, A022 = 1 },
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

    local EventBus = {
        on = function(name, fn)
            w.eventListeners[name] = w.eventListeners[name] or {}
            local list = w.eventListeners[name]
            list[#list + 1] = fn
            return function()
                for i = 1, #list do
                    if list[i] == fn then list[i] = nil end
                end
            end
        end,
        emit = function(name, ctx)
            local list = w.eventListeners[name]
            if list == nil then return end
            for i = 1, #list do
                if list[i] ~= nil then list[i](ctx) end
            end
        end,
    }

    local BuffManager = {
        apply = function(u, opts)
            w.buffs[u] = w.buffs[u] or {}
            local old = w.buffs[u][opts.key]
            local h = { target = u, key = opts.key, def = opts, data = opts.data or {}, onDetach = opts.onDetach }
            if old ~= nil then
                if old.timer then old.timer.cancel() end
                h.data = old.data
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
        isPaused = function(u)
            local map = w.buffs[u]
            if map == nil then return false end
            for _, h in pairs(map) do
                if h.def and h.def.pausesUnit then
                    return true
                end
            end
            return false
        end,
    }

    function w.kill(u)
        u.hp = 0
        for i = 1, #w.deathHandlers do
            w.deathHandlers[i](u)
        end
        local map = w.buffs[u]
        if map then
            local keys = {}
            for k in pairs(map) do keys[#keys + 1] = k end
            for i = 1, #keys do
                local h = map[keys[i]]
                if h then
                    if h.timer then h.timer.cancel() end
                    map[keys[i]] = nil
                    if h.onDetach then h.onDetach(h) end
                end
            end
        end
    end

    local B = {
        Player = {
            owner = function(u) return u and u.owner or 0 end,
            idOf = function(p) return p or 0 end,
            get = function(pid) return pid end,
            activeUsers = function() return { 0 } end,
            forEachUser = function(fn) fn(0, 0) end,
        },
        Unit = {
            isAlive = function(u) return u ~= nil and u.hp > 0 end,
            isStructure = function(u) return u ~= nil and u.structure == true end,
            isHero = function(u) return u ~= nil and u.isHero == true end,
            isEnemy = function(u, p) return u ~= nil and u.owner ~= p end,
            typeId = function(u) return u and u.typeId or 0 end,
            handleId = function(u) return u and u.handle or 0 end,
            getXY = function(u) return u.x, u.y end,
            setXY = function(u, x, y) u.x, u.y = x, y end,
            getHp = function(u) return u.hp end,
            setHp = function(u, hp) u.hp = hp end,
            getMaxHp = function(u) return u.maxHp end,
            heal = function(u, amt)
                if u and u.hp > 0 then
                    u.hp = math.min(u.maxHp, u.hp + amt)
                end
            end,
            getBaseDamage = function(u) return u.baseDamage or 40 end,
            setFacing = function(u, deg) u.facing = deg end,
            setAnimation = function(u, anim)
                w.anims[#w.anims + 1] = { u = u, anim = anim, at = w.now }
                u.lastAnim = anim
            end,
            setTimeScale = function(u, s) u.timeScale = s end,
            enableFly = function() w.enableFlyCalls = w.enableFlyCalls + 1 end,
            setFlyHeight = function(u, h) u.flyHeight = h end,
            setScale = function(u, s) u.scale = s end,
            setPaused = function() w.rawPauseCalls = w.rawPauseCalls + 1 end,
            setMoveSpeed = function() w.rawSpeedWrites = w.rawSpeedWrites + 1 end,
            getAbilityLevel = function(u, id) return (u and u.abilities and u.abilities[id]) or 0 end,
            enumInRange = function(x, y, r, filter)
                local out = {}
                -- 逆序扫描验证模块确定性排序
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
            getStr = function(u) return u.str or 0 end,
            setStr = function() w.rawStrWrites = w.rawStrWrites + 1 end,
        },
        Timer = {
            after = function(sec, fn) return addTimer(sec, false, fn) end,
            every = function(sec, fn) return addTimer(sec, true, fn) end,
        },
        Event = {
            onSpellEffect = function(id, fn) w.spellHandlers[id] = fn end,
            onSpellEndCast = function(id, fn) w.endCastHandlers[id] = fn end,
            onUnitDeath = function(fn) w.deathHandlers[#w.deathHandlers + 1] = fn end,
        },
        Effect = {
            YAW_OFFSET_DEG = -270,
            timed = function(path, x, y, dur, optsScale)
                w.fx[#w.fx + 1] = { kind = "timed", path = path, x = x, y = y, dur = dur, opts = optsScale }
            end,
            onUnit = function(path, u, pt, dur)
                w.fx[#w.fx + 1] = { kind = "unit", path = path, u = u, pt = pt, dur = dur }
            end,
            attach = function(path, u, pt)
                local h = { kind = "attach", path = path, u = u, pt = pt, alive = true }
                w.fx[#w.fx + 1] = { kind = "attach", h = h }
                return h
            end,
            create = function(path, x, y, opts)
                local h = { kind = "create", path = path, x = x, y = y, scale = opts and opts.scale or 1, alive = true }
                w.fx[#w.fx + 1] = { kind = "create", h = h }
                return h
            end,
            setScale = function(h, sc) if h then h.scale = sc end end,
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
        setAbilityTip = function(u, id, tip) w.tips[id] = tip end,
        setAbilityUberTip = noop,
        Log = { info = noop, warn = noop, error = noop },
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
        fire = function(opts)
            local ctx = {
                source = opts.source,
                target = opts.target,
                amount = opts.amount or 0,
                damageType = opts.type or "magic",
                element = opts.element,
                isSecondary = opts.isSecondary == true,
                cancel = false,
            }
            EventBus.emit("ON_DAMAGE_PRE", ctx)
            if ctx.cancel or ctx.amount <= 0 then
                return 0
            end
            if ctx.target and ctx.target.hp > 0 then
                ctx.target.hp = math.max(0, ctx.target.hp - ctx.amount)
            end
            w.hits[#w.hits + 1] = {
                source = ctx.source,
                target = ctx.target,
                amount = ctx.amount,
                type = ctx.damageType,
                element = ctx.element,
                isSecondary = ctx.isSecondary,
                at = w.now,
            }
            return ctx.amount
        end,
    }

    local SkillsStub = {
        applySlow = function(target, ratio, duration)
            w.slows[#w.slows + 1] = { target = target, ratio = ratio, duration = duration, at = w.now }
        end,
    }

    local heroRef = nil
    local EntityStub = {
        getHeroPid = function(u) return u and u.owner == 0 and u.isHero and 0 or nil end,
        getHero = function(pid) return pid == 0 and heroRef or nil end,
        getHeroSpecWidget = function(pid) return w.state.heroSpecWidget and w.state.heroSpecWidget[pid] or nil end,
        getHeroPassiveKey = function(pid) return w.state.heroPassiveKey and w.state.heroPassiveKey[pid] or nil end,
        ensureHeroSpec = function(pid, key, defaults)
            w.state.heroSpec[pid] = w.state.heroSpec[pid] or {}
            if w.state.heroSpec[pid][key] == nil then
                local copy = {}
                for k, v in pairs(defaults or {}) do copy[k] = v end
                w.state.heroSpec[pid][key] = copy
            end
            return w.state.heroSpec[pid][key]
        end,
    }

    local loaded = {
        ["bridge.engine_bridge"] = B,
        ["core.event_bus"] = EventBus,
        ["core.match_state"] = { isOver = function() return w.matchOver or w.state.isGameOver end },
        ["core.entity"] = EntityStub,
        ["core.damage_pipeline"] = Damage,
        ["core.buff_manager"] = BuffManager,
        ["core.attr_manager"] = AttrManager,
        ["modules.skills"] = SkillsStub,
    }

    local saved = {}
    for k, v in pairs(loaded) do
        saved[k] = package.loaded[k]
        package.loaded[k] = v
    end
    for _, banned in ipairs({ "modules.defense", "modules.equip_system", "modules.hero_system", "modules.skills.hero_warlord" }) do
        saved[banned] = package.loaded[banned]
        package.loaded[banned] = nil
    end

    local Warlord = require "modules.skills.hero_warlord"
    Warlord.init()
    heroRef = createUnit(0, "H001", 0, 0, 1000, 50)
    Warlord.setupForPlayer(0, heroRef)
    w.hero = heroRef
    w.Warlord = Warlord
    w.Damage = Damage
    w.EventBus = EventBus
    w.BuffManager = BuffManager

    function w.teardown()
        for k, v in pairs(saved) do
            package.loaded[k] = v
        end
        package.loaded["modules.hero_system"] = nil
    end

    return w
end

spec("WL1 破军血铠：低血攻防双联动、原生普攻减伤与击杀回血", function()
    local w = makeWorld()
    local ok, err = pcall(function()
        local h = w.hero
        local enemy = w.createUnit(1, "u001", 120, 0, 2000, 0)
        -- 损失 50% 生命 -> 5 层血铠（+30 攻/+15%暴击、20% 减伤、+30% 主动增伤）
        h.hp = 500
        w.advance(0.6)
        local st = w.Warlord.getState(0)
        eq(st.tiers, 5, "50% missing hp should give 5 tiers")
        eq(st.drPct, 20, "5 tiers drPct")
        eq(st.ampPct, 30, "5 tiers ampPct")
        eq(w.attrSources[0].warlord_blood.dmg, 30, "blood atk via AttrManager")
        eq(w.attrSources[0].warlord_blood.crit, 15, "blood crit via AttrManager")
        eq(w.rawStrWrites, 0, "must not mutate hero str raw")

        -- 主动技能伤害（5 层 +30% 增伤）
        local dealt = w.Damage.fire { source = h, target = enemy, amount = 100, type = "physical" }
        approx(dealt, 130, 0.01, "5 tiers active dmg amp +30%")

        -- 承受敌方 Damage.fire 攻击（20% 减伤 -> 80）
        local inc = w.Damage.fire { source = enemy, target = h, amount = 100, type = "magic" }
        approx(inc, 80, 0.01, "5 tiers dr -20%")

        -- 承受敌方原生普攻（ON_HERO_ATTACK_DAMAGED）
        h.hp = 500
        w.advance(0.6)
        local atkCtx = { target = h, source = enemy, amount = 100, absorbed = 0 }
        w.EventBus.emit("ON_HERO_ATTACK_DAMAGED", atkCtx)
        approx(atkCtx.absorbed, 20, 0.01, "native attack dr absorbed")

        -- 击杀回复 4% 最大生命（1000 * 0.04 = 40）
        h.hp = 400
        w.EventBus.emit("ON_UNIT_KILL", { killer = h, victim = enemy })
        approx(h.hp, 440, 0.01, "kill heals 4% maxHp")
    end)
    w.teardown()
    if not ok then error(err, 0) end
end)

spec("WL2 Q 断岳蓄力斩：可提前打断释放与满蓄三档跃升/动作对齐/余震", function()
    local w = makeWorld()
    local ok, err = pcall(function()
        local h = w.hero
        local near = w.createUnit(1, "u001", 320, 0, 2000, 0)
        local far = w.createUnit(1, "u002", 560, 0, 2000, 0)
        local side = w.createUnit(1, "u003", 250, 220, 2000, 0)

        -- 1) 提前打断（约 0.4s -> 1 档迅斩：不命中 560 码远端与 220 码侧方）
        w.spellHandlers["A005"](h, "A005", 400, 0)
        eq(h.lastAnim, "attack slam", "Q windup starts attack slam")
        w.advance(0.25)
        approx(h.timeScale, 0.06, 0.001, "Q freezes at apex timeScale=0.06")
        w.advance(0.15) -- 总 0.40s
        w.endCastHandlers["A005"](h, "A005")
        approx(h.timeScale, 1.80, 0.01, "Q release speeds up swing to 1.80")
        assertTrue(near.hp < 2000, "near target hit by early Q")
        eq(far.hp, 2000, "far target out of early Q corridor")
        eq(side.hp, 2000, "side target out of corridor")

        -- 预览创建句柄应在释放后立即销毁，0.28s 后恢复 timeScale=1.0
        local previewsAlive = 0
        for i = 1, #w.fx do
            if w.fx[i].kind == "create" and w.fx[i].h.alive then previewsAlive = previewsAlive + 1 end
        end
        eq(previewsAlive, 0, "preview handle destroyed on release")
        w.advance(0.32)
        approx(h.timeScale, 1.0, 0.001, "timeScale restored to 1.0")

        -- 2) 蓄满 3 档：命中 560 码远端、施加 0.6s 停步、0.35s 后触发火属性余震
        local nearBefore = near.hp
        local farBefore = far.hp
        w.hits = {}
        w.spellHandlers["A005"](h, "A005", 600, 0)
        w.advance(1.90) -- 超过 maxCharge 1.80s 自动释放
        assertTrue(far.hp < farBefore, "full charge hits 560 dist target")
        assertTrue((nearBefore - near.hp) > 250, "full charge deals much higher damage")
        assertTrue(w.BuffManager.isPaused(far), "full charge applies 0.6s stagger")
        w.advance(0.40) -- 触发 0.35s 延迟熔岩余震
        local hasAftershock = false
        for i = 1, #w.hits do
            if w.hits[i].isSecondary and w.hits[i].element == "fire" then
                hasAftershock = true
            end
        end
        assertTrue(hasAftershock, "full charge triggers delayed fire aftershock")
    end)
    w.teardown()
    if not ok then error(err, 0) end
end)

spec("WL2 反例：蓄力中被硬控暂停或死亡时干净中止且不挥空", function()
    local w = makeWorld()
    local ok, err = pcall(function()
        local h = w.hero
        local enemy = w.createUnit(1, "u001", 200, 0, 2000, 0)

        -- 硬控暂停中止
        w.spellHandlers["A005"](h, "A005", 300, 0)
        w.advance(0.25)
        w.BuffManager.apply(h, { key = "enemy_stun", duration = 1.0, pausesUnit = true })
        w.advance(0.10)
        approx(h.timeScale, 1.0, 0.001, "paused charge restores timeScale=1.0")
        eq(enemy.hp, 2000, "aborted charge must not deal damage")
        eq(w.Warlord.getState(0).charging, false, "charging cleared")
        w.endCastHandlers["A005"](h, "A005")
        eq(enemy.hp, 2000, "subsequent endCast must not fire stale charge")
    end)
    w.teardown()
    if not ok then error(err, 0) end
end)

spec("WL3 W 破阵跃击：Amrf 腾空归零、外推杂兵、碎甲裂痕供 Q 引爆及空中死亡保护", function()
    local w = makeWorld()
    local ok, err = pcall(function()
        local h = w.hero
        local creep = w.createUnit(1, "u001", 460, 0, 2000, 0)
        local enemyHero = w.createUnit(1, "H999", 520, 0, 2000, 0)
        enemyHero.isHero = true

        w.spellHandlers["A006"](h, "A006", 400, 0)
        w.advance(0.20) -- 空中
        assertTrue(w.enableFlyCalls >= 1, "Amrf fly enabled")
        assertTrue(h.flyHeight > 50, "hero airborne mid-leap")
        w.advance(0.30) -- 落地
        approx(h.flyHeight, 0, 0.001, "flyHeight zeroed on landing")
        approx(h.x, 400, 0.5, "hero arrived at leap target")
        assertTrue(creep.x > 460, "normal creep pushed outward")
        approx(enemyHero.x, 520, 0.01, "enemy hero not pushed")
        assertTrue(w.BuffManager.get(creep, "warlord_sunder") ~= nil, "sunder debuff applied")

        -- Q 引爆碎甲裂痕（+35% 增伤并消耗印记）
        local beforeHp = creep.hp
        local unSunderedBefore = enemyHero.hp
        w.BuffManager.remove(enemyHero, "warlord_sunder")
        w.spellHandlers["A005"](h, "A005", 600, 0)
        w.endCastHandlers["A005"](h, "A005")
        local sunderDealt = beforeHp - creep.hp
        local plainDealt = unSunderedBefore - enemyHero.hp
        assertTrue(sunderDealt > plainDealt * 1.30, "Q detonates sunder for +35% bonus")
        eq(w.BuffManager.get(creep, "warlord_sunder"), nil, "sunder consumed")

        -- 空中死亡必须归零高度且不落地结算
        h.x, h.y, h.flyHeight = 0, 0, 0
        local hpBefore = enemyHero.hp
        w.spellHandlers["A006"](h, "A006", 350, 0)
        w.advance(0.18)
        w.kill(h)
        approx(h.flyHeight, 0, 0.001, "mid-air death zeros flyHeight")
        w.advance(0.40)
        eq(enemyHero.hp, hpBefore, "dead leap must not trigger landing damage")
    end)
    w.teardown()
    if not ok then error(err, 0) end
end)

spec("WL4 E 燃血战体：控血留 1 血、体型/属性回收与 Q 蓄力提速 35%", function()
    local w = makeWorld()
    local ok, err = pcall(function()
        local h = w.hero
        local enemy = w.createUnit(1, "u001", 300, 0, 2000, 0)

        -- 1 HP 不自杀
        h.hp = 1
        w.spellHandlers["A007"](h, "A007")
        eq(h.hp, 1, "1 HP cast E does not kill hero")
        assertTrue(w.Warlord.getState(0).shieldRemain > 100, "grants base blood shield at 1 HP")

        -- 满血开 E：扣 15%、体型 1.18x、AttrManager 挂护甲吸血移速、Q 蓄力 1.38s 即满蓄
        h.hp = 1000
        w.spellHandlers["A007"](h, "A007")
        approx(h.hp, 850, 0.1, "E consumes 15% current hp")
        approx(h.scale, 1.18, 0.001, "E enlarges scale to 1.18")
        eq(w.attrSources[0].warlord_stance.armor, 8, "E armor via AttrManager")
        eq(w.attrSources[0].warlord_stance.leech, 14, "E leech via AttrManager")
        eq(w.attrSources[0].warlord_stance.spd, 45, "E spd via AttrManager")

        -- E 态下 1.38s 即可自动蓄满 Q
        w.spellHandlers["A005"](h, "A005", 500, 0)
        w.advance(1.38)
        assertTrue(enemy.hp < 2000, "E speeds up Q charge to auto-release within 1.38s")
        eq(w.Warlord.getState(0).charging, false, "Q auto-released in E stance")

        -- 到期 100% 回收体型与属性源
        w.advance(5.0)
        approx(h.scale, 1.0, 0.001, "E expiry restores scale=1.0")
        eq(w.attrSources[0].warlord_stance, nil, "E expiry removes warlord_stance attr")
        eq(w.rawSpeedWrites, 0, "must not raw-write move speed")
    end)
    w.teardown()
    if not ok then error(err, 0) end
end)

spec("WL5 R 斗神灭阵：三段推进、绝境低血斩杀与死亡中止", function()
    local w = makeWorld()
    local ok, err = pcall(function()
        local h = w.hero
        local target = w.createUnit(1, "u001", 420, 0, 5000, 0)
        h.hp = 200 -- 80% 损血 -> 满额绝境斩杀 +60% 且血铠 8 层 +48%

        w.spellHandlers["A008"](h, "A008", 500, 0)
        w.advance(0.30)
        approx(h.x, 120, 0.5, "R step 1 advances 120")
        eq(h.lastAnim, "attack", "R step 1 anim attack")

        w.advance(0.40) -- 0.70s 过第 2 段
        approx(h.x, 260, 0.5, "R step 2 advances +140 = 260")
        eq(h.lastAnim, "attack - 2", "R step 2 anim attack - 2")

        w.advance(0.50) -- 1.20s 过第 3 段
        approx(h.x, 400, 0.5, "R step 3 advances +140 = 400")
        eq(h.lastAnim, "attack slam", "R step 3 anim attack slam")
        assertTrue(target.hp < 3500, "R 3-hit low-hp execute deals heavy burst")
        assertTrue(w.BuffManager.isPaused(target), "R finale applies 0.7s stagger")

        -- 死亡必须停止后续段位
        h.x, h.hp = 0, 1000
        local hpSnap = target.hp
        w.spellHandlers["A008"](h, "A008", 500, 0)
        w.advance(0.30) -- 第 1 段后死亡
        w.kill(h)
        local afterKillHp = target.hp
        w.advance(1.20)
        eq(target.hp, afterKillHp, "dead hero must not execute R steps 2/3")
        assertTrue(hpSnap >= afterKillHp, "step 1 before death dealt damage")
    end)
    w.teardown()
    if not ok then error(err, 0) end
end)

print(string.format("\n[warlord_spec] %d passed, %d failed", passed, failed))
if failed > 0 then
    os.exit(1)
end
