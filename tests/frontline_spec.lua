-- 仓库根目录执行：lua tests/frontline_spec.lua（引擎边界替身，真实 Lua 玩法模块）。
package.path = 'scripts/?.lua;scripts/?/init.lua;' .. package.path

local Rules = require 'config.frontline_cfg'
local guardEdge = -Rules.guardRadius -- 守在塔外侧，避免误以施法者为圆心
local passed = 0
local function test(name, fn)
    fn()
    passed = passed + 1
    print('ok - ' .. name)
end

local function eq(actual, expected, why)
    assert(actual == expected, ('%s: expected %s, got %s'):format(why, tostring(expected), tostring(actual)))
end

local function world()
    local w = { now = 0, timers = {}, units = {}, hits = {}, warnings = {}, floats = {}, deaths = {},
        red = { id = 0, team = 'home' }, blue = { id = 1, team = 'home' },
        ai = { id = 2, team = 'home' }, enemy = { id = 11, team = 'enemy' },
        neutral = { id = 15, team = 'neutral' }, mainHeroes = {}, state = { playerBuiltTowers = {} } }
    w.humans = { w.red, w.blue }
    local function create(owner, rawcode, x, y, hp)
        local u = { id = #w.units + 1, owner = owner, type = rawcode, x = x, y = y, hp = hp, maxHp = hp }
        w.units[#w.units + 1] = u
        return u
    end
    w.create = create
    w.base = create(w.red, 'hcas', 2000, 0, 3000)
    w.state.baseUnit = w.base
    w.tower = create(w.red, 'hgtw', 0, 0, 650)
    w.elite = create(w.enemy, 'uabo', 500, 0, 2900) -- 第 4 波正式精英，原生攻击/移动不由替身模拟

    local function every(dt, fn)
        assert(dt > 0)
        local timer = { dt = dt, due = w.now + dt }
        function timer.cancel() timer.fn = nil end
        timer.fn = fn
        w.timers[#w.timers + 1] = timer
        return timer
    end
    function w.untilTime(finish)
        assert(finish >= w.now)
        while true do
            local nextTimer
            for _, t in ipairs(w.timers) do
                if t.fn and t.due <= finish and (not nextTimer or t.due < nextTimer.due) then nextTimer = t end
            end
            if not nextTimer then break end
            w.now = nextTimer.due
            nextTimer.due = w.now + nextTimer.dt
            if nextTimer.fn() == false then nextTimer.cancel() end -- 与 xg.timer.every 相同
        end
        w.now = finish
    end
    function w.kill(u)
        u.hp = 0
        for _, cb in ipairs(w.deaths) do cb(u) end
    end
    local function alive(u) return u ~= nil and u ~= 0 and u.hp > 0 end
    local U = {
        isAlive = alive, typeId = function(u) return u.type end, handleId = function(u) return u.id end,
        getXY = function(u) return u.x, u.y end,
        isEnemy = function(u, p) return u.owner.team ~= 'neutral' and p.team ~= 'neutral' and u.owner.team ~= p.team end,
        enumInRange = function(x, y, r, filter)
            local list = {}
            for _, u in ipairs(w.units) do
                if (u.x-x)^2 + (u.y-y)^2 <= r*r and (not filter or filter(u)) then list[#list+1] = u end
            end
            return list
        end,
    }
    local players = { [0] = w.red, w.blue, w.ai, [11] = w.enemy }
    local P = {
        get = function(id) return players[id] end, idOf = function(p) return p.id end,
        owner = function(u) return u.owner end, activeUsers = function() return w.humans end,
        broadcast = function(text) w.warnings[#w.warnings+1] = { at = w.now, text = text } end,
        pingMinimap = function(x,y) w.lastPing = { x, y } end,
    }
    local bridge = { Unit = U, Player = P, Timer = { every = every },
        Event = { onUnitDeath = function(cb) w.deaths[#w.deaths+1] = cb end },
        Util = { s2id = function(s) return s end, colorText = function(_, s) return s end },
        Effect = { floatText = function(s,x,y) w.floats[#w.floats+1] = { text = s, x = x, y = y } end } }
    w.bridge = bridge
    package.loaded['bridge.engine_bridge'] = bridge
    package.loaded['modules.defense'] = { state = w.state }
    package.loaded['modules.hero_system'] = { get = function(p) return w.mainHeroes[p] end }
    package.loaded['core.damage_pipeline'] = { TYPE_TRUE = 'true', fire = function(o)
        assert(alive(o.source) and alive(o.target) and U.isEnemy(o.target, o.source.owner))
        w.hits[#w.hits+1] = { source = o.source, target = o.target, amount = o.amount, at = w.now }
        o.target.hp = math.max(0, o.target.hp - o.amount)
        return o.amount
    end }
    package.loaded['modules.frontline'] = nil
    return w
end

test('无人箭塔先得到可定位的预警，满 3 秒才受到一击', function()
    local w = world()
    require('modules.frontline').watchBreacher(w.elite)
    w.untilTime(0.25)
    eq(#w.warnings, 1, '预警次数')
    assert(w.warnings[1].text:find('破阵') and w.warnings[1].text:find('主英雄'), '预警说明了反制办法')
    eq(w.lastPing[1], w.tower.x, '小地图预警 X')
    eq(w.lastPing[2], w.tower.y, '小地图预警 Y')
    w.untilTime(3.24)
    eq(w.tower.hp, 650, '预警到结算之间的完整窗口')
    w.untilTime(3.25)
    eq(#w.hits, 1, '不是一击多段')
    eq(w.hits[1].source, w.elite, '来源为该精英')
    eq(w.hits[1].target, w.tower, '命中预警的塔')
    eq(w.tower.hp, 490, '650 HP 赠塔只受 160 伤害')
end)

test('相同精英、箭塔、时钟：仅真人登记的存活主英雄回防能打断', function()
    for _, relief in ipairs({'无人', 'AI', '宠物', '幻象', '阵亡', '已离场玩家', '真人'}) do
        local w = world()
        local main = w.create(w.blue, 'Hmkg', 1800, 0, 1000)
        local ai = w.create(w.ai, 'Hmkg', 1800, 0, 1000)
        local pet = w.create(w.blue, 'nshe', 1800, 0, 150)
        local illusion = w.create(w.blue, 'Hmkg', 1800, 0, 1000)
        w.mainHeroes[w.blue], w.mainHeroes[w.ai] = main, ai
        require('modules.frontline').watchBreacher(w.elite)
        w.untilTime(2.75)
        eq(#w.warnings, 1, relief .. ' 对照组均已读条')
        if relief == 'AI' then ai.x = guardEdge
        elseif relief == '宠物' then pet.x = guardEdge
        elseif relief == '幻象' then illusion.x = guardEdge
        elseif relief == '阵亡' then main.x, main.hp = guardEdge, 0
        elseif relief == '已离场玩家' then main.x, w.humans = guardEdge, {w.red}
        elseif relief == '真人' then main.x = guardEdge end -- 锁定建筑的边界，不是精英周围
        w.untilTime(3.25)
        eq(w.tower.hp, relief == '真人' and 650 or 490, relief)
    end
end)

test('主英雄原地驻防时不预警；短暂回防也清空旧进度，离开后重读整条', function()
    local w = world()
    local main = w.create(w.red, 'Hpal', guardEdge, 0, 1000)
    w.mainHeroes[w.red] = main
    require('modules.frontline').watchBreacher(w.elite)
    w.untilTime(4)
    eq(#w.warnings, 0, '在场阻止开始')
    main.x = guardEdge - 1
    w.untilTime(6.75)
    eq(#w.warnings, 1, '出圈后首次预警')
    main.x = guardEdge
    w.untilTime(7) -- 即使只回防一个同步 tick
    main.x = guardEdge - 1
    w.untilTime(10.24)
    eq(#w.warnings, 2, '重新预警')
    eq(w.tower.hp, 650, '不续旧读条')
    w.untilTime(10.25)
    eq(w.tower.hp, 490, '新读条满三秒')
end)

test('没有有效建筑时不预警；仅实际己方城堡能在 640 边界受击', function()
    local w = world()
    w.tower.hp, w.base.x = 0, w.elite.x + 641
    for _, pair in ipairs({{w.enemy, 'hcas'}, {w.enemy, 'hgtw'}, {w.neutral, 'hgtw'},
        {w.red, 'nfoh'}, {w.red, 'ngme'}, {w.red, 'hcas'}}) do
        w.create(pair[1], pair[2], w.elite.x, 0, 1000)
    end
    require('modules.frontline').watchBreacher(w.elite)
    w.untilTime(4)
    eq(#w.warnings, 0, '不打敌方同型建筑、中立塔、泉水、商店、非基地城堡或尸体')
    w.base.x = w.elite.x + 640
    w.untilTime(7.25)
    eq(#w.hits, 1, '边界内一次')
    eq(w.hits[1].target, w.base, '指定的己方城堡')
    eq(w.base.hp, 2760, '城堡 240 点')
end)

test('锁定的塔死亡、易主或精英出圈不转移旧读条；对新塔必须重新预警', function()
    for _, lost in ipairs({'死亡', '易主', '距离'}) do
        local w = world()
        require('modules.frontline').watchBreacher(w.elite)
        w.untilTime(3)
        if lost == '死亡' then w.kill(w.tower)
        elseif lost == '易主' then w.tower.owner = w.enemy
        else w.elite.x = 641 end
        local nextTower = w.create(w.ai, 'hgtw', w.elite.x + 5, 0, 750)
        w.untilTime(3.25)
        eq(#w.hits, 0, lost .. ' 没有旧伤害')
        w.untilTime(6.24)
        eq(nextTower.hp, 750, lost .. ' 新塔不继承进度')
        w.untilTime(6.5)
        eq(#w.warnings, 2, lost .. ' 第二个目标独立预警')
        eq(w.hits[1].target, nextTower, lost .. ' 盟军电脑的箭塔同样可被锁定')
    end
end)

test('同距按同步句柄 ID 选塔；开始后即使出现更近的塔也不换靶', function()
    local w = world()
    w.create(w.blue, 'hgtw', 1000, 0, 750)
    local oldEnum = w.bridge.Unit.enumInRange
    w.bridge.Unit.enumInRange = function(...)
        local list = oldEnum(...)
        local reversed = {}
        for i = #list, 1, -1 do reversed[#reversed+1] = list[i] end
        return reversed
    end
    require('modules.frontline').watchBreacher(w.elite)
    w.untilTime(1)
    w.create(w.blue, 'hgtw', 501, 0, 750)
    w.untilTime(3.25)
    eq(w.hits[1].target, w.tower, '倒序枚举不改变同距选择')
end)

test('重复注册不叠加：冷却满 8 秒才可再预警，每只最多两击且耗尽即停表', function()
    local w = world()
    local watch = require('modules.frontline').watchBreacher
    eq(watch(w.elite), true, '首次注册')
    w.untilTime(2)
    eq(watch(w.elite), false, '读条中重复注册')
    w.untilTime(11.24)
    eq(#w.hits, 1, '一击进入冷却')
    eq(#w.warnings, 1, '冷却期间不预警')
    eq(watch(w.elite), false, '冷却中不重置')
    w.untilTime(14.24)
    eq(#w.warnings, 2, '冷却结束重新读条')
    eq(#w.hits, 1, '新读条也必须满三秒')
    w.untilTime(14.25)
    eq(w.tower.hp, 330, '无人守塔吃到两击但未被直接抹去')
    eq(watch(w.elite), false, '耗尽后也不能再领两次')
    w.untilTime(100)
    eq(#w.hits, 2, '整场每只精英的上限')
    for _, timer in ipairs(w.timers) do eq(timer.fn, nil, '没有空转的精英轮询') end
    local other = w.create(w.enemy, 'uabo', 500, 0, 2900)
    eq(watch(other), true, '另一只精英有独立次数')
    w.untilTime(103.25)
    eq(w.tower.hp, 170, '第二只仍可读条一次')
end)

test('精英阵亡或局终取消未完成读条，拒绝无效注册，不留计时器', function()
    for _, reason in ipairs({'阵亡', '局终'}) do
        local w = world()
        local watch = require('modules.frontline').watchBreacher
        eq(watch(nil), false, '空句柄')
        eq(watch(0), false, '零句柄')
        eq(watch(w.tower), false, '不是敌方单位')
        watch(w.elite)
        w.untilTime(3)
        if reason == '阵亡' then w.kill(w.elite) else w.state.isGameOver = true end
        w.untilTime(20)
        eq(#w.hits, 0, reason .. ' 后不得结算')
        eq(watch(w.elite), false, reason .. ' 后不接受注册')
        for _, timer in ipairs(w.timers) do eq(timer.fn, nil, '所有精英计时器释放') end
    end
end)

local noop = function() end
local function commandsWorld()
    local w = world()
    w.gift = w.create(w.red, 'hgtw', 320, -170, 650)
    w.create(w.enemy, 'hgtw', 300, -170, 650)
    w.create(w.neutral, 'hgtw', 400, -170, 650)
    w.create(w.red, 'hgtw', 0, 0, 0) -- 死亡/没有成功创建的赠塔不能靠配置补数
    w.mainHeroes[w.red] = w.create(w.red, 'Hmkg', -1000, 0, 1000)
    w.mainHeroes[w.blue] = w.create(w.blue, 'Hpal', 1000, 0, 1000)
    w.red.gold, w.blue.gold = 5000, 5000
    local b = w.bridge
    b.Player.localPlayer = function() return w.localPlayer end
    b.Player.getGold = function(p) return p.gold end
    b.Player.msg = noop
    b.Player.spendGold = function(p, cost)
        if p.gold < cost then return false end
        p.gold = p.gold - cost
        return true
    end
    b.Player.addGold = function(p, n) p.gold = p.gold + n end
    b.Unit.create = function(p, id, x, y)
        if w.failCreate then return 0 end
        w.lastBuilt = w.create(p, id, x, y, 1)
        return w.lastBuilt
    end
    b.Unit.setStats = function(u, stats) u.hp, u.maxHp = stats.maxHp, stats.maxHp end
    b.Unit.getHp = function(u) return u.hp end
    b.Unit.getMaxHp = function(u) return u.maxHp end
    b.Unit.heal = function(u, n) u.hp = math.min(u.maxHp, u.hp + n) end
    b.Event.onChat, b.Effect.burst, b.Log = noop, noop, { info = noop }
    w.actions = {}
    package.loaded['core.ui_sync'] = { register = function(k, cb)
        assert(not w.actions[k], '重复注册同步命令 ' .. k)
        w.actions[k] = cb
    end }
    package.loaded['modules.defense'].refreshBoard = noop
    package.loaded['modules.wave_director'] = { isCountingDown = function() return false end }
    package.loaded['ui.panel_pet'] = {}
    package.loaded['modules.commands'] = nil
    w.commands = require 'modules.commands'
    w.commands.init()
    return w
end

test('全队存活塔含两座赠塔；双人分别用自己的存活自建名额与价格', function()
    local w = commandsWorld()
    local c = w.commands
    eq(c.getLiveTowerCount(), 2, '只算存活友方 hgtw，不算敌方/中立/尸体')
    eq(c.getTowerCount(w.red), 0, '赠塔不给红色玩家记账')
    w.actions.tower(w.red)
    local redTower = w.lastBuilt
    w.actions.tower(w.red)
    w.actions.tower(w.blue)
    eq(c.getLiveTowerCount(), 5, '赠塔与双方的自建塔')
    eq(c.getTowerCount(w.red), 2, '红方个人槽')
    eq(c.getTowerCount(w.blue), 1, '蓝方个人槽')
    eq(w.red.gold, 4680, '红方依次花 140、180')
    eq(w.blue.gold, 4860, '蓝方首塔仍为 140')
    w.kill(w.gift)
    eq(c.getLiveTowerCount(), 4, '赠塔死后不再计数')
    eq(c.getTowerCount(w.red), 2, '赠塔阵亡不返个人名额')
    redTower.owner = w.blue -- 建造者身份不随后续同盟交接而改变
    w.kill(redTower)
    w.kill(redTower)
    eq(c.getLiveTowerCount(), 3, '自建塔只扣除一次')
    eq(c.getTowerCount(w.red), 1, '只返给建造者')
    eq(c.getTowerCount(w.blue), 1, '不扣别人的槽')
    eq(c.getTowerCost(w.red), 180, '下座价格按存活自建数回落')
    w.tower.owner = w.enemy
    eq(c.getLiveTowerCount(), 2, '当前已转敌的塔不属于我方总数')
end)

test('个人限六座、不能超建，满额不扣钱；死亡后可重建', function()
    local w = commandsWorld()
    w.commands.init() -- 不能再收录一次赠塔或重复挂回调
    for _ = 1, 6 do w.actions.tower(w.red) end
    local fullGold = w.red.gold
    w.actions.tower(w.red)
    eq(w.commands.getTowerCount(w.red), 6, '限额为个人存活自建塔，不是全队总数')
    eq(w.commands.getLiveTowerCount(), 8, '六座自建加两座赠塔')
    eq(w.red.gold, fullGold, '满额不扣钱')
    w.actions.tower(w.blue)
    eq(w.commands.getLiveTowerCount(), 9, '红方满额不妨碍蓝方建造')
    w.kill(w.lastBuilt)
    w.actions.tower(w.blue)
    eq(w.commands.getTowerCount(w.blue), 1, '蓝方可重建')
    eq(w.blue.gold, 4720, '蓝方重建仍只花 140')
end)

test('建造失败退款不占名额；修城只治城堡、满血不付费，局终后两指令无效', function()
    local w = commandsWorld()
    w.failCreate = true
    w.actions.tower(w.red)
    eq(w.red.gold, 5000, '引擎返回零句柄也退款')
    eq(w.commands.getLiveTowerCount(), 2, '失败不增塔')
    w.tower.hp, w.base.hp = 300, 2000
    w.actions.repair(w.red)
    eq(w.base.hp, 2900, '120 金修城 900')
    eq(w.tower.hp, 300, '不顺带修塔')
    eq(w.red.gold, 4880, '修城仍是经济决策')
    w.base.hp = 3000
    w.actions.repair(w.red)
    eq(w.red.gold, 4880, '满血拒绝扣款')
    w.state.isGameOver, w.base.hp, w.failCreate = true, 2000, false
    w.actions.tower(w.red); w.actions.repair(w.red)
    eq(w.red.gold, 4880, '局终不再消费')
    eq(w.commands.getLiveTowerCount(), 2, '局终拒绝建造')
    eq(w.base.hp, 2000, '局终拒绝维修')
end)

-- 真实 HUD 的 init / 周期刷新 / hover 回调；记录写到引擎 Frame 的文字，不模拟布局像素。
local function renderHud(w)
    local b = w.bridge
    local text, buttons = {}, {}
    local function control(opts)
        return { root = opts.name, setAlpha = noop, setVisible = noop, setText = noop, setSize = noop,
            setTitle = noop, setBorderTex = noop, setFillTex = noop, setRatio = noop, onClose = noop }
    end
    b.UI = { Anchor = {}, Align = {}, Event = {}, isAvailable = function() return true end,
        getGameUI = function() return 'root' end, createBackdrop = function(name) return name end,
        createText = function(name, _, s) text[name] = s; return name end,
        setText = function(frame, s) text[frame] = s end, setAbsPos = noop, setRelPos = noop,
        setIgnoreTrackEvents = noop, setVisible = noop, setAlpha = noop, onEvent = noop,
        createActionButton = function(opts)
            buttons[opts.name] = opts
            return { root = opts.name, setEnabledStyle = noop,
                setSubText = function(s) text[opts.name .. '_sub'] = s end }
        end }
    b.japi = { DzCreateFrameByTagName = function(_, name) return name end, DzFrameSetSize = noop,
        DzFrameSetAllPoints = noop }
    package.loaded['ui.ui_kit'] = { Color = b.Util.colorText, FormatNumber = tostring,
        CreateBox = control, CreateButton = control, CreateProgressBar = control, CreatePanel = control }
    package.loaded['ui.ui_pool'] = { onModalStateChanged = noop, register = noop, isVisible = function() return false end }
    package.loaded['ui_core.ui_kit'] = package.loaded['ui.ui_kit']
    package.loaded['ui_core.ui_pool'] = package.loaded['ui.ui_pool']
    package.loaded['modules.hero_system'].getUpgradeCost = function() return 100 end
    package.loaded['modules.hero_system'].getUpgradeCount = function() return 0 end
    package.loaded['modules.quest'] = { getState = noop }
    package.loaded['modules.shop_upgrade'] = {}
    package.loaded['modules.ally_ai'] = { getLaneFighterCounts = function() return {} end,
        getTacticState = function() return { ready = {}, defs = {hold={}, push_all={}, volley={}} } end }
    package.loaded['modules.challenge_system'] = { getEntryStates = function()
        return { gear = {}, trial = {}, goblin = {} } end }
    package.loaded['modules.defense'].getTotalBuiltTowers = function() -- 旧接口：**不含**赠塔
        return w.commands.getTowerCount(w.red) + w.commands.getTowerCount(w.blue)
    end
    package.loaded['ui.hud_battle_card'], package.loaded['ui.hud_tactics_bar'] = nil, nil
    require('ui.hud_battle_card').init()
    require('ui.hud_tactics_bar').init()
    return text, buttons
end

test('真实 HUD：全队存活塔数不除以个人上限，按钮/悬浮提示使用本机建造者', function()
    local w = commandsWorld()
    w.actions.tower(w.red); w.actions.tower(w.red); w.actions.tower(w.blue)
    w.localPlayer = w.blue
    -- 本地渲染可以检查已登记句柄，不得创建单位组或改变登记。
    w.bridge.Unit.enumInRange = function() error('HUD 不得枚举引擎单位组') end
    local text, buttons = renderHud(w)
    eq(text.hud_bc_m3_val, '5', '战局卡只呈现双方+赠塔的实数')
    eq(text.hud_bc_m3_lbl, '存活塔', '标签说明分子')
    eq(text.def_ui_act_tower_sub, '我 1/6', '短按钮只显示本机蓝色名额')
    buttons.def_ui_act_tower.onEnter()
    assert(text.def_ui_tip_body:find('个人自建 1/6') and text.def_ui_tip_body:find('180 金'), '蓝色价格与个人进度')
    w.localPlayer = w.red
    w.kill(w.gift)
    w.untilTime(0.5)
    eq(text.hud_bc_m3_val, '4', '赠塔死后战局卡更新')
    eq(text.def_ui_act_tower_sub, '我 2/6', '红方看到自己的名额')
    assert(text.def_ui_tip_body:find('个人自建 2/6') and text.def_ui_tip_body:find('220 金'), '悬浮时同步刷新本机价格')
    eq(w.red.gold, 4680, '显示/悬浮不消费')
    buttons.def_ui_act_recall.onEnter()
    assert(text.def_ui_tip_body:find('标记建筑') and text.def_ui_tip_body:find('无需施法'), '回城落点不是全图打断；已有按钮提示如何完成回防')
end)

print(('%d frontline tests passed'):format(passed))
