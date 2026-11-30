---挑战训练场模块（KK 防守图经典玩法）
---基地西侧魔法宝库 NPC 为挑战入口：宝库带原生「出售物品」能力，货架上架四类挑战令，
---玩家选中己方单位右键宝库购买，购买瞬间在西方训练场召唤对应首领，击杀获取对应奖励：
---  黄金挑战 → 击杀获大额金币   经验挑战 → 高等级首领（击杀大量经验）
---  装备挑战 → 必掉高品质装备   天赋挑战 → 全员金卡三选一
---金币由原生商店按物品售价自动扣除；波次未解锁/首领存活/冷却中时购买会被 Lua 侧退款并提示。
---挑战首领独立计数，不影响清波判定；同屏最多一个首领，每类有独立冷却。

local Core = require "core.init"
local Config = require "game.config"
local Defense = require "game.defense"
local Equipment = require "game.equipment"
local Talent = require "game.talent"

---@class GameChallenge
local Challenge = {}

local HALL_TYPE = "n001" -- 魔法宝库商店（nmgv 底 + 物编原生商店能力 Aneu/Asid，见 update_object_data.py）
local HALL_X = -800
local HALL_Y = -480
local SPAWN_X = -1230       -- 训练场首领降临点（宝库西侧空地）
local SPAWN_Y = -330

-- 挑战类型配置
-- item: 物编挑战令物品（物品 goldcost 与 cost 一致，由商店扣费）
-- wave: 解锁波次；cost: 退款用金额；cooldown: 冷却秒数
local CHALLENGES = {
    gold = {
        name = "黄金挑战", item = "I000", cost = 300, wave = 2, cooldown = 45,
        desc = "召唤黄金首领，击杀获大额金币",
        icon = [[ReplaceableTextures\CommandButtons\BTNChestOfGold.blp]],
    },
    xp = {
        name = "经验挑战", item = "I001", cost = 400, wave = 2, cooldown = 45,
        desc = "召唤高等级首领，击杀获海量经验",
        icon = [[ReplaceableTextures\CommandButtons\BTNTomeBrown.blp]],
    },
    gear = {
        name = "装备挑战", item = "I002", cost = 800, wave = 4, cooldown = 60,
        desc = "召唤装备首领，必掉两件高品质装备",
        icon = [[ReplaceableTextures\CommandButtons\BTNThoriumArmor.blp]],
    },
    talent = {
        name = "天赋挑战", item = "I003", cost = 1500, wave = 6, cooldown = 90,
        desc = "召唤天赋首领，击杀全员金卡三选一",
        icon = [[ReplaceableTextures\CommandButtons\BTNTomeOfRetraining.blp]],
    },
}

local VFX_BY_KIND = {
    gold = [[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]],
    xp = [[Abilities\Spells\Human\Resurrect\ResurrectCaster.mdx]],
    gear = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]],
    talent = [[Abilities\Spells\NightElf\Starfall\StarfallTarget.mdx]],
}

local VFX_SUMMON = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]]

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
    for kind, cfg in pairs(CHALLENGES) do
        if Core.Util.s2id(cfg.item) == itemId then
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
    local cfg = CHALLENGES[kind]
    if cfg ~= nil then
        Core.jass.AddItemToStock(_hall, Core.Util.s2id(cfg.item), 1, 1)
    end
end

---召唤挑战首领（同步上下文；金币已由商店扣除，失败时退款）
---@param p player 付费玩家
---@param kind string
---@return boolean 是否成功
function Challenge.purchase(p, kind)
    local cfg = CHALLENGES[kind]
    if cfg == nil then
        return false
    end

    local function refund(reason)
        Core.Player.addGold(p, cfg.cost)
        Core.Player.msg(p, Core.Util.colorText("ff9933", string.format("%s 购买无效（%s），已退还 %d 金币。", cfg.name, reason, cfg.cost)), 6)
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
    local enemy = Core.Player.get(Config.enemyPlayerIndex)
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

    local boss = Core.Unit.create(enemy, typeId, SPAWN_X, SPAWN_Y, 270)
    if boss == nil then
        return refund("召唤失败")
    end
    Core.Unit.setStats(boss, { maxHp = hp, damage = damage, armor = armor, scale = scale })
    if kind == "xp" or kind == "talent" then
        pcall(Core.jass.SetHeroLevel, boss, 2 + wave, true) -- 高等级 → 击杀经验丰厚
    end
    _activeBoss = boss
    _activeKind = kind
    _bossKind[boss] = kind
    _cooldowns[kind] = now + cfg.cooldown
    Equipment.watchUnit(boss)
    restock(kind)

    Core.Effect.timed(VFX_BY_KIND[kind] or VFX_SUMMON, SPAWN_X, SPAWN_Y, 1.5, 1.6)
    Core.Player.broadcast(Core.Util.colorText("ffaa44",
        string.format("【挑战训练场】%s 已降临训练场！击杀可获：%s！", cfg.name, cfg.desc)), 7)
    Core.Player.pingMinimap(SPAWN_X, SPAWN_Y, 5, 120, 200, 255)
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
    local p = Core.jass.GetOwningPlayer(buyingUnit)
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
            local owner = Core.jass.GetOwningPlayer(killingUnit)
            if owner ~= nil and Core.jass.GetPlayerController(owner) == Core.jass.MAP_CONTROL_USER then
                Core.Player.addGold(owner, bounty)
                Core.Player.msg(owner, Core.Util.colorText("ffdd44", string.format("黄金挑战完成！获得 %d 金币！", bounty)), 6)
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
    Core.Player.msg(p, Core.Util.colorText("ffcc00", "=== 挑战训练场（基地西侧魔法宝库）==="), 12)
    Core.Player.msg(p, Core.Util.colorText("cccccc", "选中你的单位右键魔法宝库，购买挑战令即可召唤首领："), 12)
    local keys = { "gold", "xp", "gear", "talent" }
    for i = 1, #keys do
        local cfg = CHALLENGES[keys[i]]
        Core.Player.msg(p, string.format("%s（%d 金币，第 %d 波解锁）- %s", cfg.name, cfg.cost, cfg.wave, cfg.desc), 12)
    end
end

---初始化：魔法宝库商店、货架、售出监听、死亡结算与聊天指令
function Challenge.init()
    if _inited then
        return
    end
    _inited = true

    -- 挑战训练场商店（魔法宝库 n001，中立 passive：所有玩家都可右键购买）
    _hall = Core.Unit.create(Core.Player.get(15), HALL_TYPE, HALL_X, HALL_Y, 270)
    if _hall ~= nil and _hall ~= 0 then
        Core.jass.SetUnitInvulnerable(_hall, true)
        -- 上架四类挑战令（原生货架；售出后由 SELL 事件补货）
        for kind, cfg in pairs(CHALLENGES) do
            Core.jass.AddItemToStock(_hall, Core.Util.s2id(cfg.item), 1, 1)
        end
    else
        Core.Log.warn("[Challenge] 魔法宝库创建失败，挑战入口不可用")
        _hall = nil
    end

    Core.Event.onUnitDeath(function(dyingUnit, killingUnit)
        if _bossKind[dyingUnit] ~= nil then
            onChalBossDeath(dyingUnit, killingUnit)
        end
    end)

    Core.Event.onSellItem(onSellItem)

    Core.Event.onChat("-chal", true, function(p)
        sendChallengeList(p)
    end)

    Core.Log.info("[Challenge] 挑战训练场初始化完成（魔法宝库上架 4 类挑战令）")
end

return Challenge
