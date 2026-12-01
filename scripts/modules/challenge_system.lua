---挑战训练场模块（KK 防守图经典玩法）
---基地西侧魔法宝库 NPC 为挑战入口：宝库带原生「出售物品」能力，货架上架四类挑战令，
---玩家选中己方单位右键宝库购买，购买瞬间在西方训练场召唤对应首领，击杀获取对应奖励：
---  黄金挑战 → 击杀获大额金币   经验挑战 → 高等级首领（击杀大量经验）
---  装备挑战 → 必掉高品质装备   天赋挑战 → 全员金卡三选一
---金币由原生商店按物品售价自动扣除；波次未解锁/首领存活/冷却中时购买会被 Lua 侧退款并提示。
---挑战首领独立计数，不影响清波判定；同屏最多一个首领，每类有独立冷却。

local Bridge = require "bridge.engine_bridge"
local Config = require "config.init"
local ChallengesCfg = require "config.challenges_cfg"
local Defense = require "modules.defense"
local Equipment = require "modules.equip_system"
local Talent = require "modules.talent_system"

---@class GameChallenge
local Challenge = {}


---@type table<string, integer> 各类挑战冷却截止时间（os.clock 秒）
local _cooldowns = {}
---@type unit|nil 当前存活的挑战首领
local _activeBoss = nil
---@type string|nil 当前首领的挑战类型
local _activeKind = nil
---@type table<unit, string> 首领 -> 挑战类型（死亡结算）
local _bossKind = {}
---@type unit|nil 魔法宝库商店建筑
local _hall = nil
local _inited = false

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
    local now = os.clock()
    if _cooldowns[kind] ~= nil and now < _cooldowns[kind] then
        return refund(string.format("冷却中，剩余 %d 秒", math.ceil(_cooldowns[kind] - now)))
    end

    -- 首领属性随波数成长（挑战难度低于同波怪物，收益定向）
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local hp = (1400 + wave * 350) * 1.6
    local damage = 30 + wave * 10
    local armor = 3 + math.floor(wave / 3)
    local scale = 1.3 + wave * 0.04

    local typeId = "uabo"
    if kind == "xp" or kind == "talent" then
        typeId = "Udea" -- 英雄型首领：击杀经验更高
    elseif kind == "gear" then
        typeId = "Udre"
    end
    if kind == "talent" then
        hp = (2000 + wave * 500) * 1.6
        damage = 40 + wave * 12
        armor = 4 + math.floor(wave / 3)
    end

    local boss = Bridge.Unit.create(enemy, typeId, ChallengesCfg.spawnX, ChallengesCfg.spawnY, 270)
    if boss == nil then
        return refund("召唤失败")
    end
    Bridge.Unit.setStats(boss, { maxHp = hp, damage = damage, armor = armor, scale = scale })
    if kind == "xp" or kind == "talent" then
        pcall(Bridge.Hero.setLevel, boss, 2 + wave, true) -- 高等级 → 击杀经验丰厚
    end
    _activeBoss = boss
    _activeKind = kind
    _bossKind[boss] = kind
    _cooldowns[kind] = now + cfg.cooldown
    Equipment.watchUnit(boss)
    restock(kind)

    Bridge.Effect.timed(ChallengesCfg.vfxByKind[kind] or ChallengesCfg.vfxSummon, ChallengesCfg.spawnX, ChallengesCfg.spawnY, 1.5, 1.6)
    Bridge.Player.broadcast(Bridge.Util.colorText("ffaa44",
        string.format("【挑战训练场】%s 已降临训练场！击杀可获：%s！", cfg.name, cfg.desc)), 7)
    Bridge.Player.pingMinimap(ChallengesCfg.spawnX, ChallengesCfg.spawnY, 5, 120, 200, 255)
    return true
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

---首领死亡结算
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
        Equipment.dropFromKill(killingUnit, dyingUnit, "challenge")
    elseif kind == "talent" then
        Talent.grantGoldToAll()
    end
    -- 经验挑战：击杀经验由引擎按首领等级结算，无需额外发放
end

---输出挑战列表到聊天区（说明与解锁条件）
---@param p player
local function sendChallengeList(p)
    if p == nil then
        return
    end
    Bridge.Player.msg(p, Bridge.Util.colorText("ffcc00", "=== 挑战训练场（基地西侧魔法宝库）==="), 12)
    Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "选中你的单位右键魔法宝库，购买挑战令即可召唤首领："), 12)
    local keys = ChallengesCfg.order
    for i = 1, #keys do
        local cfg = ChallengesCfg.challenges[keys[i]]
        Bridge.Player.msg(p, string.format("%s（%d 金币，第 %d 波解锁）- %s", cfg.name, cfg.cost, cfg.wave, cfg.desc), 12)
    end
end

---初始化：魔法宝库商店、货架、售出监听、死亡结算与聊天指令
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

    Bridge.Event.onChat("-chal", true, function(p)
        sendChallengeList(p)
    end)

    Bridge.Log.info("[Challenge] 挑战训练场初始化完成（魔法宝库上架 4 类挑战令）")
end

return Challenge
