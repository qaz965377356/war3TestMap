---[L3] 挑战训练场（KK 防守图经典玩法 + 三大主动挑战扩展）
---入口一：基地西侧魔法宝库 NPC（原生商店）购买四类挑战令：
---  黄金挑战 → 击杀获大额金币   经验挑战 → 高等级首领（击杀大量经验）
---  装备挑战 → 传奇装备 Boss（T1~T5 阶位，击败进阶，掉落随阶位升档）
---  天赋挑战 → 全员金卡三选一
---入口二：挑战面板（UI 同步动作）直接召唤：
---  元素试炼碑 → 30 秒内对训练场区域敌人完成 15 次元素反应 → 全员天赋三选一
---  秘境哥布林 → 25 秒内击杀运宝哥布林 → 海量金币 + 洗炼石；超时则卷款逃逸
---挑战首领独立计数，不影响清波判定；同屏最多一个首领，冷却统一按 tick 计数（联机确定性）。

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local UiSync = require "core.ui_sync"
local Config = require "config.init"
local ChallengesCfg = require "config.challenges_cfg"
local Defense = require "modules.defense"
local EnemyScaling = require "modules.enemy_scaling"
local Equipment = require "modules.equip_system"
local Talent = require "modules.talent_system"
local UnitMarker = require "core.unit_marker"

---@class GameChallenge
local Challenge = {}

---@type table<string, integer> 各类挑战冷却截止 tick（1s 计数，联机确定性）
local _cooldownEnd = {}
local _tick = 0
---@type unit|nil 当前存活的首领单位
local _activeBoss = nil
---@type string|nil 当前首领的挑战类型
local _activeKind = nil
---@type table<unit, string> 首领 -> 挑战类型（死亡结算）
local _bossKind = {}
---@type table<unit, integer> 首领 -> 阶位（gear Boss 用）
local _bossTier = {}
---@type unit|nil 魔法宝库商店建筑
local _hall = nil
local _inited = false

-- 元素试炼碑运行态：{ x, y, count, need, remainTicks, radius, stele }
---@type table|nil
local _trial = nil
-- 秘境哥布林运行态：{ unit, remainTicks, gold, stones }
---@type table|nil
local _goblin = nil

---按物品 ID 反查挑战类型
---@param itemId integer
---@return string|nil
local function kindByItemId(itemId)
    for i = 1, #ChallengesCfg.order do
        local kind = ChallengesCfg.order[i]
        local cfg = ChallengesCfg.challenges[kind]
        if Bridge.Util.s2id(cfg.item) == itemId then
            return kind
        end
    end
    return nil
end

---补充货架：被购买后立即补 1 件库存（商店原生库存买一件少一件）
---@param kind string
local function restock(kind)
    if _hall == nil or _hall == 0 then
        return
    end
    local cfg = ChallengesCfg.challenges[kind]
    if cfg ~= nil then
        Bridge.Stock.add(_hall, Bridge.Util.s2id(cfg.item), 1, 1)
    end
end

---冷却校验（tick 计数，联机确定性）
---@param kind string
---@return boolean ready
---@return integer 剩余秒
local function cooldownReady(kind)
    local endTick = _cooldownEnd[kind]
    if endTick == nil or _tick >= endTick then
        return true, 0
    end
    return false, endTick - _tick
end

---标记冷却
local function markCooldown(kind)
    local cd = 45
    if ChallengesCfg.challenges[kind] ~= nil then
        cd = ChallengesCfg.challenges[kind].cooldown or 45
    elseif kind == "trial" then
        cd = ChallengesCfg.trial.cooldown
    elseif kind == "goblin" then
        cd = ChallengesCfg.goblin.cooldown
    end
    _cooldownEnd[kind] = _tick + cd
end

---读取已解锁的最高装备阶位（击败 Tn 解锁 Tn+1）
---@return integer
function Challenge.getMaxGearTier()
    local beaten = Defense.state.gearTierBeaten or 0
    return math.min(5, beaten + 1)
end

---读取当前选定的装备阶位
---@return integer
function Challenge.getGearTier()
    return math.min(Defense.state.gearTierSelected or 1, Challenge.getMaxGearTier())
end

---设定装备阶位（同步回调；未解锁阶位自动钳制）
---@param p player
---@param tier integer
---@return boolean
function Challenge.setGearTier(p, tier)
    tier = math.floor(tonumber(tier) or 1)
    local maxTier = Challenge.getMaxGearTier()
    if tier < 1 then
        tier = 1
    end
    if tier > maxTier then
        if p ~= nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff9933",
                string.format("阶位 T%d 尚未解锁（需先击败 T%d）", tier, maxTier)), 4)
        end
        tier = maxTier
    end
    Defense.state.gearTierSelected = tier
    if p ~= nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("f5c451",
            string.format("传奇装备 Boss 阶位已切换为 T%d", tier)), 4)
    end
    return true
end

---召唤挑战首领（同步上下文；金币已由商店扣除，失败时退款）
---@param p player 付费玩家
---@param kind string
---@return boolean 是否成功
function Challenge.purchase(p, kind)
    local cfg = ChallengesCfg.challenges[kind]
    if cfg == nil then
        return false
    end

    local function refund(reason)
        Bridge.Player.addGold(p, cfg.cost)
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", string.format("%s 购买无效（%s），已退还 %d 金币。", cfg.name, reason, cfg.cost)), 6)
        restock(kind)
        return false
    end

    if Defense.state.isGameOver then
        -- 游戏已结束，金币无意义，不退款也不再召唤
        return false
    end
    local wave = Defense.state.currentWave
    if wave < cfg.wave then
        return refund(string.format("需通关第 %d 波，当前第 %d 波", cfg.wave, wave))
    end
    if _activeBoss ~= nil then
        return refund("训练场首领存活中")
    end
    local ready, remain = cooldownReady(kind)
    if not ready then
        return refund(string.format("冷却中，剩余 %d 秒", remain))
    end

    -- 首领属性随波数与真人人数成长
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local pm = type(EnemyScaling.getPlayerCountMult) == "function"
        and EnemyScaling.getPlayerCountMult()
        or { hp = 1.0, dmg = 1.0, armor = 0 }
    local hp = (2000 + wave * 900) * 1.6 * pm.hp
    local damage = (38 + wave * 14) * pm.dmg
    local armor = 4 + math.floor(wave / 2) + (pm.armor or 0)
    local scale = 1.3 + wave * 0.04

    -- 装备挑战：传奇装备 Boss 阶位（T1~T5 强度与掉落随阶位提升）
    local tier = 1
    if kind == "gear" then
        tier = Challenge.getGearTier()
        local tierCfg = ChallengesCfg.gearTiers[tier]
        hp = hp * tierCfg.hpMult
        damage = damage * tierCfg.dmgMult
    end
    if kind == "xp" or kind == "talent" then
        hp = (2600 + wave * 1150) * 1.6 * pm.hp
        damage = (46 + wave * 16) * pm.dmg
        armor = 5 + math.floor(wave / 2) + (pm.armor or 0)
    end

    local typeId = "uabo"
    if kind == "xp" or kind == "talent" then
        typeId = "Udea" -- 英雄型首领：击杀经验更高
    elseif kind == "gear" then
        typeId = "Udre"
    end

    local boss = Bridge.Unit.create(enemy, typeId, ChallengesCfg.spawnX, ChallengesCfg.spawnY, 270)
    if boss == nil then
        return refund("召唤失败")
    end
    Bridge.Unit.setStats(boss, { maxHp = hp, damage = damage, armor = armor, scale = scale })
    if kind == "xp" or kind == "talent" then
        pcall(Bridge.Hero.setLevel, boss, 2 + wave, true) -- 高等级 → 击杀经验丰厚
    end
    if kind == "gear" and tier >= 4 then
        -- 高阶位 legendary 视觉：体型放大 + 猩红染色
        Bridge.Unit.setScale(boss, scale * 1.15, scale * 1.15, scale * 1.15)
        pcall(Bridge.Unit.setColor, boss, Bridge.CONST.PLAYER_COLOR_RED)
    end
    _activeBoss = boss
    _activeKind = kind
    _bossKind[boss] = kind
    _bossTier[boss] = tier
    markCooldown(kind)
    Equipment.watchUnit(boss)
    restock(kind)

    local tierNote = kind == "gear" and string.format("（T%d）", tier) or ""
    UnitMarker.attach(boss, {
        overheadFx = [[Abilities\Spells\Other\TalkToMe\TalkToMe.mdl]],
        originFx = [[Abilities\Spells\Other\Doom\DoomTarget.mdl]],
        label = "【挑战首领" .. tierNote .. "】",
        color = { 255, 190, 70 },
        size = 0.025,
        z = 78,
    })
    Bridge.Effect.timed(ChallengesCfg.vfxByKind[kind] or ChallengesCfg.vfxSummon, ChallengesCfg.spawnX, ChallengesCfg.spawnY, 1.5, 1.6, { core = true })
    Bridge.Player.broadcast(Bridge.Util.colorText("ffaa44",
        string.format("【挑战训练场】%s%s 已降临训练场！击杀可获：%s！", cfg.name, tierNote, cfg.desc)), 7)
    Bridge.Player.pingMinimap(ChallengesCfg.spawnX, ChallengesCfg.spawnY, 5, 120, 200, 255)
    return true
end

------------------------------------------------------------------
-- 元素试炼碑
------------------------------------------------------------------

---开启元素试炼（同步回调；opts.autoTp=true 时成功后自动传送发起者）
---@param p player|nil 发起玩家
---@param opts table|nil
---@return boolean ok
function Challenge.startTrial(p, opts)
    local cfg = ChallengesCfg.trial
    if Defense.state.isGameOver then
        return false
    end
    if Defense.state.currentWave < cfg.wave then
        if p ~= nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff9933",
                string.format("元素试炼碑需通关第 %d 波解锁。", cfg.wave)), 4)
        end
        return false
    end
    if _activeBoss ~= nil or _trial ~= nil then
        if p ~= nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "训练场已被占用。"), 4)
        end
        return false
    end
    local ready, remain = cooldownReady("trial")
    if not ready then
        if p ~= nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff9933",
                string.format("试炼冷却中（剩余 %d 秒）。", remain)), 4)
        end
        return false
    end

    -- 试炼碑实体（中立被动 15 号玩家）+ 4 只高血低攻试炼靶怪
    local stele = nil
    if cfg.typeId ~= nil then
        stele = Bridge.Unit.create(Bridge.Player.get(15), cfg.typeId, cfg.x, cfg.y, 270)
        if stele ~= nil then
            Bridge.Unit.setInvulnerable(stele, true)
        end
    end
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local wave = math.max(1, Defense.state.currentWave)
    local dummies = {}
    for i = 1, 4 do
        local px, py = Bridge.Util.polarOffset(cfg.x, cfg.y, 220, (i - 1) * 90)
        local d = Bridge.Unit.create(enemy, "ugho", px, py, 270)
        if d ~= nil then
            Bridge.Unit.setStats(d, { maxHp = 2800 + wave * 600, damage = 8 + wave * 2, armor = 2, moveSpeed = 120 })
            Equipment.watchUnit(d)
            dummies[#dummies + 1] = d
        end
    end

    _trial = {
        x = cfg.x, y = cfg.y,
        count = 0,
        need = cfg.need,
        remainTicks = cfg.window,
        radius = cfg.radius,
        stele = stele,
        dummies = dummies,
    }
    markCooldown("trial")
    if stele ~= nil then
        UnitMarker.attach(stele, {
            overheadFx = [[Abilities\Spells\Other\TalkToMe\TalkToMe.mdl]],
            originFx = [[Abilities\Spells\Human\Brilliance\Brilliance.mdl]],
            labelFn = function()
                if _trial == nil then
                    return nil
                end
                return string.format("【元素试炼 %d/%d】", _trial.count, _trial.need)
            end,
            color = { 92, 225, 230 },
            size = 0.025,
            z = 80,
        })
    end
    for i = 1, #dummies do
        UnitMarker.attach(dummies[i], {
            originFx = [[Abilities\Spells\Human\Brilliance\Brilliance.mdl]],
            tint = { 120, 225, 255, 255 },
            label = "【试炼靶怪】",
            color = { 120, 225, 255 },
            size = 0.021,
        })
    end
    Bridge.Effect.timed([[Abilities\Spells\NightElf\Starfall\StarfallTarget.mdx]], cfg.x, cfg.y, 2.0, 2.0, { core = true })
    Bridge.Player.broadcast(Bridge.Util.colorText("5CE1E6",
        string.format("【元素试炼碑】试炼开启！%d 秒内对石碑区域敌人完成 %d 次元素反应，全员获天赋三选一！",
            cfg.window, cfg.need)), 8)
    Bridge.Player.pingMinimap(cfg.x, cfg.y, 5, 90, 220, 230)
    if opts ~= nil and opts.autoTp == true and p ~= nil then
        Challenge.teleportToArena(p)
    end
    return true
end

---清理试炼碑与靶怪
local function cleanupTrial()
    if _trial == nil then
        return
    end
    if _trial.stele ~= nil then
        UnitMarker.clear(_trial.stele)
        Bridge.Unit.remove(_trial.stele)
    end
    if _trial.dummies ~= nil then
        for i = 1, #_trial.dummies do
            local d = _trial.dummies[i]
            if d ~= nil and d ~= 0 then
                UnitMarker.clear(d)
                Bridge.Unit.remove(d)
            end
        end
    end
    _trial = nil
end

---试炼每秒推进（倒计时/进度播报）
local function trialTick()
    if _trial == nil then
        return
    end
    _trial.remainTicks = _trial.remainTicks - 1
    if _trial.remainTicks <= 0 then
        if _trial.count < _trial.need then
            Bridge.Player.broadcast(Bridge.Util.colorText("ff6666",
                string.format("【元素试炼碑】试炼失败（%d/%d）！石碑黯然熄灭。", _trial.count, _trial.need)), 6)
        end
        cleanupTrial()
    elseif _trial.remainTicks % 10 == 0 and _trial.count < _trial.need then
        Bridge.Player.broadcast(Bridge.Util.colorText("5CE1E6",
            string.format("【元素试炼碑】进度 %d/%d，剩余 %d 秒", _trial.count, _trial.need, _trial.remainTicks)), 4)
    end
end

---反应计数（ON_ELEMENT_REACT；只统计训练场区域内的敌方目标）
---@param ctx table 反应上下文
local function onElementReact(ctx)
    if _trial == nil or ctx.target == nil then
        return
    end
    if not Bridge.Unit.isAlive(ctx.target) then
        return
    end
    local owner = Bridge.Player.owner(ctx.target)
    if owner ~= Bridge.Player.get(Config.enemyPlayerIndex) then
        return
    end
    local tx, ty = Bridge.Unit.getXY(ctx.target)
    local dx, dy = tx - _trial.x, ty - _trial.y
    if dx * dx + dy * dy > _trial.radius * _trial.radius then
        return
    end
    _trial.count = _trial.count + 1
    if _trial.count >= _trial.need then
        Bridge.Player.broadcast(Bridge.Util.colorText("66ff66",
            "【元素试炼碑】试炼达成！全员获得天赋三选一！"), 7)
        Talent.grantWavePicks()
        cleanupTrial()
    end
end

------------------------------------------------------------------
-- 秘境哥布林
------------------------------------------------------------------

---释放贪婪秘境哥布林（同步回调；opts.autoTp=true 时成功后自动传送发起者）
---@param p player|nil 发起玩家
---@param opts table|nil
---@return boolean ok
function Challenge.releaseGoblin(p, opts)
    local cfg = ChallengesCfg.goblin
    if Defense.state.isGameOver then
        return false
    end
    if Defense.state.currentWave < cfg.wave then
        if p ~= nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff9933",
                string.format("贪婪秘境需通关第 %d 波解锁。", cfg.wave)), 4)
        end
        return false
    end
    if _activeBoss ~= nil or _goblin ~= nil then
        if p ~= nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "训练场已被占用。"), 4)
        end
        return false
    end
    local ready, remain = cooldownReady("goblin")
    if not ready then
        if p ~= nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff9933",
                string.format("哥布林冷却中（剩余 %d 秒）。", remain)), 4)
        end
        return false
    end
    if cfg.cost > 0 and p ~= nil then
        if not Bridge.Player.spendGold(p, cfg.cost) then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff6666",
                string.format("金币不足（需要 %d 金币）。", cfg.cost)), 4)
            return false
        end
    end

    local wave = Defense.state.currentWave
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local pm = type(EnemyScaling.getPlayerCountMult) == "function"
        and EnemyScaling.getPlayerCountMult()
        or { hp = 1.0, dmg = 1.0, armor = 0 }
    -- 哥布林高血高移速：25 秒 DPS 考核（血量随波数与人数成长）
    local hp = (4200 + wave * 1400) * 1.4 * pm.hp
    local goblin = Bridge.Unit.create(enemy, cfg.typeId, cfg.x, cfg.y, 270)
    if goblin == nil then
        -- 物编未就绪：回退用憎恶模型缩小替代（保证玩法可用）
        goblin = Bridge.Unit.create(enemy, "uabo", cfg.x, cfg.y, 270)
        if goblin == nil then
            if cfg.cost > 0 and p ~= nil then
                Bridge.Player.addGold(p, cfg.cost)
            end
            return false
        end
        Bridge.Unit.setScale(goblin, 0.9, 0.9, 0.9)
    end
    Bridge.Unit.setStats(goblin, { maxHp = hp, damage = 10, armor = 2, moveSpeed = 360 })

    _goblin = {
        unit = goblin,
        remainTicks = cfg.window,
        gold = cfg.baseGold + wave * cfg.goldPerWave,
        stones = cfg.stones,
    }
    _bossKind[goblin] = "goblin"
    _activeBoss = goblin
    _activeKind = "goblin"
    markCooldown("goblin")
    Equipment.watchUnit(goblin)
    UnitMarker.attach(goblin, {
        overheadFx = [[Abilities\Spells\Other\TalkToMe\TalkToMe.mdl]],
        originFx = [[Abilities\Spells\Human\InnerFire\InnerFireTarget.mdl]],
        tint = { 255, 230, 80, 255 },
        scale = 1.15,
        labelFn = function()
            if _goblin == nil then
                return nil
            end
            return string.format("【秘境哥布林 %ds】", _goblin.remainTicks)
        end,
        color = { 255, 225, 70 },
        size = 0.025,
        z = 75,
    })

    Bridge.Effect.timed([[Abilities\Spells\Human\Resurrect\ResurrectCaster.mdx]], cfg.x, cfg.y, 1.5, 1.6, { core = true })
    Bridge.Player.broadcast(Bridge.Util.colorText("f5c451",
        string.format("【贪婪秘境】运宝哥布林现身！%d 秒内击杀可获 %d 金币 + %d 洗炼石，否则它将卷款逃逸！",
            cfg.window, _goblin.gold, _goblin.stones)), 8)
    Bridge.Player.pingMinimap(cfg.x, cfg.y, 5, 250, 210, 80)
    if opts ~= nil and opts.autoTp == true and p ~= nil then
        Challenge.teleportToArena(p)
    end
    return true
end

---哥布林每秒推进：倒计时 + 向西南逃窜
local function goblinTick()
    if _goblin == nil then
        return
    end
    _goblin.remainTicks = _goblin.remainTicks - 1
    local u = _goblin.unit
    if u ~= nil and Bridge.Unit.isAlive(u) then
        local ux, uy = Bridge.Unit.getXY(u)
        if _goblin.remainTicks % 4 == 0 then
            -- 每 4 秒向西南逃窜一段（模拟卷款跑路）
            Bridge.Unit.orderPoint(u, "move", ux - 260, uy - 200)
        end
        if _goblin.remainTicks % 2 == 0 then
            Bridge.Effect.timed([[Abilities\Spells\Human\Resurrect\ResurrectCaster.mdx]], ux, uy, 0.9, 1.0)
        end
        if _goblin.remainTicks % 3 == 0 then
            Bridge.Player.pingMinimap(ux, uy, 2.5, 255, 215, 70)
        end
    end
    if _goblin.remainTicks <= 0 then
        Bridge.Player.broadcast(Bridge.Util.colorText("ff9933",
            "【贪婪秘境】哥布林卷款逃逸！下次别让它跑了！"), 6)
        if u ~= nil and Bridge.Unit.isAlive(u) then
            local gx, gy = Bridge.Unit.getXY(u)
            Bridge.Effect.timed([[Abilities\Spells\Human\MassTeleport\MassTeleportTarget.mdx]],
                gx, gy, 1.0, 1.2)
            UnitMarker.clear(u)
            Bridge.Unit.remove(u)
        end
        _bossKind[u] = nil
        if _activeBoss == u then
            _activeBoss = nil
            _activeKind = nil
        end
        _goblin = nil
    end
end

---商店售出挑战令：定位挑战类型并触发召唤
---@param sellingUnit unit
---@param buyingUnit unit
---@param soldItem item
---@param itemId integer
local function onSellItem(sellingUnit, buyingUnit, soldItem, itemId)
    if _hall == nil or sellingUnit ~= _hall then
        return
    end
    local kind = kindByItemId(itemId)
    if kind == nil then
        return
    end
    local p = Bridge.Player.owner(buyingUnit)
    if p == nil then
        return
    end
    Challenge.purchase(p, kind)
end

---首领/哥布林死亡结算
---@param dyingUnit unit
---@param killingUnit unit
local function onChalBossDeath(dyingUnit, killingUnit)
    local kind = _bossKind[dyingUnit]
    _bossKind[dyingUnit] = nil
    if _activeBoss == dyingUnit then
        _activeBoss = nil
        _activeKind = nil
    end
    if kind == nil or Defense.state.isGameOver then
        return
    end
    local wave = math.max(1, Defense.state.currentWave)

    if kind == "gold" then
        local bounty = 700 + wave * 80
        if killingUnit ~= nil then
            local owner = Bridge.Player.owner(killingUnit)
            if owner ~= nil and Bridge.Player.isUser(owner) then
                Bridge.Player.addGold(owner, bounty)
                Bridge.Player.msg(owner, Bridge.Util.colorText("ffdd44", string.format("黄金挑战完成！获得 %d 金币！", bounty)), 6)
            end
        end
    elseif kind == "gear" then
        -- 阶位推进 + 按阶位掉落
        local tier = math.max(1, math.min(5, math.floor(tonumber(_bossTier[dyingUnit]) or 1)))
        local tierCfg = ChallengesCfg.gearTiers[tier] or ChallengesCfg.gearTiers[1]
        local beaten = Defense.state.gearTierBeaten or 0
        if tier > beaten then
            Defense.state.gearTierBeaten = tier
        end
        Bridge.Player.broadcast(Bridge.Util.colorText("ffa93a",
            string.format("【传奇装备】T%d 传奇 Boss 被击杀！%s", tier,
                tier < 5 and ("已解锁 T" .. (tier + 1) .. " 阶位！") or "最高阶位已达成！")), 7)
        -- 件数由 items_cfg.dropRules 各档 rolls 决定（T1:2 → T5:4）
        Equipment.dropFromKill(killingUnit, dyingUnit, tierCfg.dropKind)
        local kOwner = killingUnit ~= nil and Bridge.Player.owner(killingUnit) or nil
        if kOwner ~= nil and Bridge.Player.isUser(kOwner) and type(Equipment.lootNearbyGroundItems) == "function" then
            Equipment.lootNearbyGroundItems(kOwner, 900, { silentEmpty = true })
        end
    elseif kind == "talent" then
        Talent.grantGoldToAll()
    elseif kind == "goblin" then
        if _goblin ~= nil then
            local extraReroll = 0
            if type(EnemyScaling.getDifficultyConfig) == "function" then
                local dc = EnemyScaling.getDifficultyConfig()
                extraReroll = (dc ~= nil and dc.rerollBonus) or 0
            end
            local totalStones = (_goblin.stones or 0) + extraReroll
            Equipment.addRerollStones(totalStones)
            -- 奖励发放：金币给击杀者，洗炼石发给全体在线玩家个人账户
            if killingUnit ~= nil then
                local owner = Bridge.Player.owner(killingUnit)
                if owner ~= nil and Bridge.Player.isUser(owner) then
                    Bridge.Player.addGold(owner, _goblin.gold)
                    Bridge.Player.msg(owner, Bridge.Util.colorText("ffdd44",
                        string.format("贪婪秘境完成！获得 %d 金币！全体玩家洗炼石 +%d（当前 %d）",
                            _goblin.gold, totalStones, Equipment.getRerollStones(owner))), 6)
                end
            end
        end
        _goblin = nil
    end
    EventBus.emitUnitKill({
        killer = killingUnit,
        victim = dyingUnit,
        kind = (kind == "goblin" and "elite" or "challenge"),
        wave = wave,
    })
    -- 经验挑战：击杀经验由引擎按首领等级结算，无需额外发放
end

---读取挑战入口状态（HUD 挑战按钮/面板渲染用，覆盖全部 6 项挑战）
---@return table
function Challenge.getEntryStates()
    local function entry(kind, cfg)
        local ready, remain = cooldownReady(kind)
        return { ready = ready, remain = remain, wave = cfg.wave, cost = cfg.cost or 0 }
    end
    return {
        gold = entry("gold", ChallengesCfg.challenges.gold),
        xp = entry("xp", ChallengesCfg.challenges.xp),
        talent = entry("talent", ChallengesCfg.challenges.talent),
        gear = {
            tier = Challenge.getGearTier(),
            maxTier = Challenge.getMaxGearTier(),
            ready = select(1, cooldownReady("gear")),
            remain = select(2, cooldownReady("gear")),
            wave = ChallengesCfg.challenges.gear.wave,
            cost = ChallengesCfg.challenges.gear.cost,
            busy = _activeBoss ~= nil,
        },
        trial = entry("trial", ChallengesCfg.trial),
        goblin = entry("goblin", ChallengesCfg.goblin),
        busy = _activeBoss ~= nil,
        hasActive = (_activeBoss ~= nil or _trial ~= nil or _goblin ~= nil),
    }
end

---传送玩家英雄至挑战台入口（同步回调）
---@param p player
---@return boolean
function Challenge.teleportToArena(p)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    if _activeBoss == nil and _trial == nil and _goblin == nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "当前没有进行中的挑战。"), 4)
        return false
    end
    local Hero = require "modules.hero_system"
    local hero = Hero.get(p)
    if not Bridge.Unit.isAlive(hero) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "英雄正在复活中，无法传送！"), 4)
        return false
    end
    local tx, ty = ChallengesCfg.spawnX + 180, ChallengesCfg.spawnY
    Bridge.Unit.setXY(hero, tx, ty)
    Bridge.Effect.burst(Config.hero.reviveModel, tx, ty)
    Bridge.Player.panCamera(p, tx, ty, 0.25)
    Bridge.Player.selectUnit(p, hero)
    return true
end

---金币直购挑战（挑战面板用；与 NPC 挑战令同管线，失败自动退款；opts.autoTp=true 时成功后自动传送）
---@param p player
---@param kind string
---@param opts table|nil
---@return boolean
function Challenge.purchaseDirect(p, kind, opts)
    local cfg = ChallengesCfg.challenges[kind]
    if cfg == nil or p == nil then
        return false
    end
    if not Bridge.Player.spendGold(p, cfg.cost) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666",
            string.format("金币不足（%s 需要 %d 金币）。", cfg.name, cfg.cost)), 4)
        return false
    end
    if not Challenge.purchase(p, kind) then
        -- purchase 内部已退款（含冷却/解锁/占用路径）
        return false
    end
    if opts ~= nil and opts.autoTp == true then
        Challenge.teleportToArena(p)
    end
    return true
end

---输出挑战列表到聊天区（说明与解锁条件）
---@param p player
local function sendChallengeList(p)
    if p == nil then
        return
    end
    Bridge.Player.msg(p, Bridge.Util.colorText("ffcc00", "=== 挑战训练场（基地西侧魔法宝库 / 战术栏挑战入口）==="), 12)
    Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "选中你的单位右键魔法宝库购买挑战令，或在挑战面板直接开启："), 12)
    local keys = ChallengesCfg.order
    for i = 1, #keys do
        local cfg = ChallengesCfg.challenges[keys[i]]
        Bridge.Player.msg(p, string.format("%s（%d 金币，第 %d 波解锁）- %s", cfg.name, cfg.cost, cfg.wave, cfg.desc), 12)
    end
    local trial = ChallengesCfg.trial
    Bridge.Player.msg(p, string.format("%s（免费，第 %d 波解锁）- %d 秒内 %d 次元素反应 → 全员天赋三选一",
        trial.name, trial.wave, trial.window, trial.need), 12)
    local goblin = ChallengesCfg.goblin
    Bridge.Player.msg(p, string.format("%s（%d 金币，第 %d 波解锁）- %d 秒内击杀 → 海量金币 + 洗炼石",
        goblin.name, goblin.cost, goblin.wave, goblin.window), 12)
end

---初始化：魔法宝库商店、货架、售出监听、死亡结算、同步通道与聊天指令
function Challenge.init()
    if _inited then
        return
    end
    _inited = true

    -- 挑战训练场商店（魔法宝库 n001，中立 passive：所有玩家都可右键购买）
    _hall = Bridge.Unit.create(Bridge.Player.get(15), ChallengesCfg.hall.typeId, ChallengesCfg.hall.x, ChallengesCfg.hall.y, 270)
    if _hall ~= nil and _hall ~= 0 then
        Bridge.Unit.setInvulnerable(_hall, true)
        -- 上架四类挑战令（原生货架；售出后由 SELL 事件补货）
        for i = 1, #ChallengesCfg.order do
            local cfg = ChallengesCfg.challenges[ChallengesCfg.order[i]]
            Bridge.Stock.add(_hall, Bridge.Util.s2id(cfg.item), 1, 1)
        end
    else
        Bridge.Log.warn("[Challenge] 魔法宝库创建失败，挑战入口不可用")
        _hall = nil
    end

    Bridge.Event.onUnitDeath(function(dyingUnit, killingUnit)
        if _bossKind[dyingUnit] ~= nil then
            onChalBossDeath(dyingUnit, killingUnit)
        end
    end)

    Bridge.Event.onSellItem(onSellItem)

    -- 挑战面板同步通道（支持 ":tp" 后缀自动传送）+ 1s 心跳
    UiSync.register("challengeBuy", function(p, payload)
        local raw = tostring(payload or "")
        local kind, tpFlag = string.match(raw, "^([^:]+):(.+)$")
        if kind ~= nil then
            Challenge.purchaseDirect(p, kind, { autoTp = tpFlag == "tp" })
        else
            Challenge.purchaseDirect(p, raw)
        end
    end)
    UiSync.register("challengeTrial", function(p, payload)
        Challenge.startTrial(p, { autoTp = tostring(payload or "") == "tp" })
    end)
    UiSync.register("challengeGoblin", function(p, payload)
        Challenge.releaseGoblin(p, { autoTp = tostring(payload or "") == "tp" })
    end)
    UiSync.register("challengeGearTier", function(p, payload)
        Challenge.setGearTier(p, tonumber(payload) or 1)
    end)
    UiSync.register("challengeTeleport", function(p)
        Challenge.teleportToArena(p)
    end)
    Bridge.Timer.every(1.0, function()
        _tick = _tick + 1
        trialTick()
        goblinTick()
    end)

    -- 元素试炼：反应计数挂全局事件总线
    EventBus.on("ON_ELEMENT_REACT", onElementReact)

    Bridge.Event.onChat("-chal", true, function(p)
        sendChallengeList(p)
    end)

    Bridge.Log.info("[Challenge] 挑战系统初始化完成（4 类挑战令 + T1~T5 阶位 + 试炼碑 + 秘境哥布林）")
end

return Challenge
