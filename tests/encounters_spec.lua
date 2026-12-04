-- 从 Waves.start 驱动真正的准备期、出兵、死亡与首领回调，不添加生产测试开关。
package.path = 'scripts/?.lua;scripts/?/init.lua;' .. package.path
local noop = function() end

-- 跳过无关波和随机词缀；指定波次的兵量、塔位、赏金和首领配置取自地图源表。
local function encounter(number, useFurious, realFrontline)
    local cfg = dofile('scripts/config/waves_cfg.lua')
    cfg.waveEvents = { interval = 1000, chance = 0 }
    cfg.affixStartWave = useFurious and 3 or 100
    cfg.affixes = { { key = 'furious', name = '狂暴', color = 'ff4444', aoe = true } }
    for i = 1, number - 1 do
        cfg.waves[i] = { name = '对照波', groups = {}, clearBonus = 0 }
    end
    local st = { currentWave = 0, aliveMonsters = 0, totalKills = 0, totalWaves = #cfg.waves, isGameOver = false }
    local w = { messages = {}, created = {}, watched = {}, units = {}, hits = {}, timers = {}, pending = {}, fx = {}, cfg = cfg, st = st }
    function w.unit(owner, id, x, y)
        local u = { owner = owner, id = id, x = x, y = y, hp = 100, maxHp = 100, handle = #w.units + 1 }
        w.units[#w.units + 1] = u
        return u
    end
    local bridge = {
        Unit = {
            create = function(owner, id, x, y)
                local u = w.unit(owner, id, x, y)
                w.created[#w.created + 1] = u
                return u
            end,
            setStats = function(u, s) u.hp, u.maxHp = s.maxHp, s.maxHp end,
            issueAttackMove = noop,
            isAlive = function(u) return u ~= nil and u.hp > 0 end,
            isEnemy = function(u, owner) return u.owner ~= owner end,
            isStructure = function(u) return u.structure end,
            typeId = function(u) return u.id end, name = function(u) return u.id end,
            getArmor = function() return 0 end, handleId = function(u) return u.handle end,
            getXY = function(u) return u.x, u.y end,
            getHp = function(u) return u.hp end, getMaxHp = function(u) return u.maxHp end,
            enumInRange = function(x, y, r, pred)
                -- 故意逆序枚举，捕捉结算顺序依赖枚举偶然顺序的问题。
                local found = {}
                for i = #w.units, 1, -1 do
                    local u = w.units[i]
                    if (u.x - x)^2 + (u.y - y)^2 <= r*r and pred(u) then found[#found + 1] = u end
                end
                return found
            end,
        },
        Player = {
            get = function(p) return p end, owner = function(u) return u.owner end,
            forEachUser = noop, pingMinimap = noop,
            broadcast = function(s) w.messages[#w.messages + 1] = s end,
        },
        Timer = {
            every = function(sec, fn) w.timers[sec] = fn; return { cancel = noop } end,
            after = function(sec, fn)
                w.pending[#w.pending + 1] = { sec = sec, fn = fn }
                return { cancel = noop }
            end,
            countdown = function(_, _, fn) w.expire = fn; return { finishNow = fn } end,
        },
        Util = {
            s2id = function(s) return s end, colorText = function(_, s) return s end, safePairs = pairs,
            polarOffset = function(x, y, r, deg)
                return x + r * math.cos(math.rad(deg)), y + r * math.sin(math.rad(deg))
            end,
        },
        Event = { onUnitDeath = function(fn) w.die = fn end }, Log = { info = noop },
        Effect = { floatText = noop, burst = noop, timed = function(path, x, y, duration, scale)
            w.fx[#w.fx + 1] = { path = path, x = x, y = y, duration = duration, scale = scale }
        end },
    }
    package.loaded['bridge.engine_bridge'] = bridge
    package.loaded['config.init'] = cfg
    package.loaded['modules.defense'] = { state = st, refreshBoard = noop }
    package.loaded['core.event_bus'] = { on = noop, emitWaveState = noop, emitUnitKill = noop }
    package.loaded['modules.equip_system'] = { watchUnit = noop, dropFromKill = noop }
    package.loaded['modules.enemy_scaling'] = { getSpawnMult = function() return { hp = 1, dmg = 1, armor = 0 } end }
    package.loaded['core.damage_pipeline'] = { TYPE_MAGIC = 'magic', fire = function(o) w.hits[#w.hits + 1] = o end }
    package.loaded['modules.talent_system'] = { grantWavePicks = noop, grantGoldToAll = noop }
    package.loaded['core.unit_marker'] = { attach = noop }
    package.loaded['core.buff_manager'] = {}
    package.loaded['modules.hero_system'] = {}
    package.loaded['modules.frontline'] = { watchBreacher = function(u) w.watched[#w.watched + 1] = u end }

    if realFrontline then
        -- 此分支加载真实 Frontline，保留两个同频计时器，按注册顺序驱动它们。
        local rules = require('config.frontline_cfg')
        local callbacks, every = {}, bridge.Timer.every
        bridge.Timer.every = function(dt, fn)
            if dt ~= rules.tick then return every(dt, fn) end
            local entry = { fn = fn }
            callbacks[#callbacks + 1] = entry
            return { cancel = function() entry.fn = nil end }
        end
        function w.advanceFrontline(ticks)
            for _ = 1, ticks do
                for i = 1, #callbacks do
                    local entry = callbacks[i]
                    if entry.fn and entry.fn() == false then entry.fn = nil end
                end
            end
        end
        bridge.Player.activeUsers = function() return { 0 } end
        bridge.Unit.isEnemy = function(u, p) return (u.owner == cfg.enemyPlayerIndex) ~= (p == cfg.enemyPlayerIndex) end
        package.loaded['modules.hero_system'].get = function(p) return p == 0 and w.mainHero or nil end
        package.loaded['core.damage_pipeline'].TYPE_TRUE = 'true'
        package.loaded['core.damage_pipeline'].fire = function(o)
            w.hits[#w.hits + 1] = o
            o.target.hp = math.max(0, o.target.hp - o.amount)
        end
        package.loaded['modules.frontline'] = nil
    end
    package.loaded['modules.encounters.ground_shock'] = nil
    package.loaded['modules.wave_director'] = nil
    w.waves = require('modules.wave_director')
    w.waves.start()
    for _ = 1, number - 1 do assert(w.waves.skipCountdown()) end
    function w.spawn(early)
        if early then assert(w.waves.skipCountdown()) else w.expire() end
        local count = 0
        repeat
            count = count + 1
            assert(count <= 40, '出兵队列未结束')
        until w.timers[cfg.spawnInterval]() == false
        return w.created[#w.created]
    end
    return w
end

local function bossFixture(wave, furious)
    local w = encounter(wave, furious)
    local boss = w.spawn(false)
    boss.x, boss.y = 0, 0
    local stay = w.unit(0, 'hero', 0, 0)
    local out = w.unit(0, 'hero', 20, 0)
    local late = w.unit(0, 'hero', 900, 0)
    w.unit(0, 'nfoh', 0, 0)
    w.unit(11, 'ally', 0, 0)
    return w, boss, stay, out, late
end

local passed = 0
local function test(name, fn)
    fn()
    passed = passed + 1
    print('OK ' .. name)
end

test('第4波预警与提前开波；编队和登记一致', function()
    local w = encounter(4)
    local msg = table.concat(w.messages, '\n')
    assert(msg:find('左路') and msg:find('破阵'), '准备期未预告左路破阵')
    w.spawn(true)
    assert(#w.created == 20 and w.st.aliveMonsters == 20)
    for i = 1, 18 do
        local lane = w.cfg.spawnPoints[(i - 1) % 3 + 1]
        assert(w.created[i].x == lane.x and w.created[i].y == lane.y, '普通怪按原顺序轮转')
    end
    for i = 19, 20 do
        local u = w.created[i]
        assert(u.id == 'uabo' and u.x == w.cfg.spawnPoints[1].x and w.watched[i - 18] == u,
            '两只破阵精英必须同路且只登记一次')
    end
    assert(#w.watched == 2)
    local other = encounter(3)
    other.spawn(false)
    assert(#other.watched == 0 and #other.created == 22, '第3波精英不参与破阵')
end)

test('调整主攻路线和精英数量只改配置，预警与实际编队一致', function()
    local w = encounter(1)
    w.cfg.waves[2] = { name = '测试主攻', mainLane = 3, clearBonus = 0, groups = {
        { typeId = 'ucry', count = 3, hp = 100, damage = 1, armor = 0, bounty = 1, elite = true, breacher = true },
    } }
    w.spawn(true)
    for i = 1, #w.created do
        w.created[i].hp = 0
        w.die(w.created[i], nil)
    end
    local msg = table.concat(w.messages, '\n')
    assert(msg:find('右路') and msg:find('3 名破阵精英'), '主攻预警没有反映配置人数和路线')
    w.spawn(true)
    assert(#w.watched == 3)
    for i = 1, #w.watched do assert(w.watched[i].x == w.cfg.spawnPoints[3].x) end
end)

test('第5波锁地1秒，出圈不伤、晚入圈会中、泉水免伤', function()
    local w, boss, stay, out, late = bossFixture(5)
    w.timers[6.5]()
    assert(#w.hits == 0, '预警开始时不应已扣血')
    assert(#w.pending == 1 and w.pending[1].sec == 1, '必须等一秒后重新判定')
    assert(#w.fx > 0, '没有地面预警')
    boss.x, out.x, late.x = 1000, 301, 300
    w.pending[1].fn()
    assert(#w.hits == 2 and w.hits[1].target == stay and w.hits[2].target == late,
        '锁定原地、边界有效、按稳定顺序结算')
    assert(w.hits[1].amount == 140)
end)

test('预警中死亡、替换或局终不再结算', function()
    for _, why in ipairs({ 'dead', 'replaced', 'over' }) do
        local w, boss = bossFixture(5)
        w.timers[6.5]()
        assert(#w.pending == 1, '未进入可取消的预警阶段')
        if why == 'dead' then boss.hp = 0
        elseif why == 'replaced' then w.die(boss, nil)
        else w.st.isGameOver = true end
        w.pending[1].fn()
        assert(#w.hits == 0, why)
    end
end)

test('狂暴词缀不能绕过第5波预警；第10波仍立即结算', function()
    local w = bossFixture(5, true)
    for _ = 1, 6 do w.timers[1]() end
    assert(#w.hits == 0, '狂暴词缀叠加了不可躲的即时范围技')
    local final = bossFixture(10)
    final.timers[5.5]()
    assert(#final.pending == 0 and #final.hits == 2 and final.hits[1].amount == 140 * 1.5 or final.hits[1].amount == 220)
end)

test('两条召唤血线各触发一次、狂暴伤害保留', function()
    local w, boss = bossFixture(5)
    boss.hp = boss.maxHp * .7
    w.timers[6.5]()
    assert(#w.created == 18, '70%召唤五只')
    boss.hp = boss.maxHp * .4
    w.timers[6.5]()
    assert(#w.created == 23, '40%再召唤五只')
    w.timers[6.5]()
    assert(#w.created == 23 and #w.pending == 3, '不可重复召唤')
    w.pending[3].fn()
    assert(w.hits[1].amount == 210)
end)

test('本地读取横幅不改变波次；横幅由同步心跳过期', function()
    local w = encounter(1)
    w.cfg.waveEvents.interval = 2
    local roll = math.random
    math.random = function() return 1 end
    w.spawn(true)
    for i = 1, #w.created do
        w.created[i].hp = 0
        w.die(w.created[i], nil)
    end
    math.random = roll
    local ev = w.waves.getActiveEvent()
    assert(ev and ev.key == 'gold', '第2波准备时应有六秒事件')
    local clock = os.clock
    os.clock = function() return 1e9 end
    local observed = w.waves.getActiveEvent()
    os.clock = clock
    assert(observed == ev, '本地 CPU 时钟或 HUD 读取不应清空事件')
    for _ = 1, 5 do w.timers[1]() end
    assert(w.waves.getActiveEvent() == ev)
    w.timers[1]()
    assert(w.waves.getActiveEvent() == nil, '同步六秒后即使没人刷新 HUD 也须清理')
end)

test('正式第4波接真实防线：只有主英雄回防才能中断两次攻城', function()
    local rules = require('config.frontline_cfg')
    for _, relief in ipairs({ false, true }) do
        local w = encounter(4, false, true)
        w.spawn(true)
        local left, right = w.cfg.towers[1], w.cfg.towers[2]
        local tower = w.unit(0, 'hgtw', left.x, left.y)
        tower.hp, tower.maxHp = 650, 650
        w.mainHero = w.unit(0, 'Hmkg', right.x, right.y) -- 守右塔不能隔路替左塔解除破阵。
        w.unit(0, 'pet', left.x, left.y)
        w.unit(2, 'Hmkg', left.x, left.y)
        for i = 19, 20 do w.created[i].x, w.created[i].y = left.x + 100, left.y end
        w.advanceFrontline(1)
        if relief then w.mainHero.x = left.x + rules.guardRadius end
        w.advanceFrontline(math.ceil(rules.windup / rules.tick))
        assert(#w.hits == (relief and 0 or 2), '无人回防时两只正式精英各结算一次')
        assert(tower.hp == 650 - (relief and 0 or 2 * rules.towerDamage), '到场中断两次破阵')
    end
end)

test('局终后延迟到达的首领死亡不再结算奖励或击杀事件', function()
    local w, boss = bossFixture(5)
    local notified = 0
    local function record() notified = notified + 1 end
    package.loaded['modules.equip_system'].dropFromKill = record
    package.loaded['modules.talent_system'].grantGoldToAll = record
    package.loaded['core.event_bus'].emitUnitKill = record
    w.st.isGameOver, boss.hp = true, 0
    w.die(boss, nil)
    assert(notified == 0 and w.st.totalKills == 0, '结束后的首领死亡仍在结算')
end)

print(('%d encounter tests passed'):format(passed))
