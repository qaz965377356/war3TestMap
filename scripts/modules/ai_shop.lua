---AI 英雄专属商店模块
---电脑操作的英雄在金币充足时自动购买两类商品（无 UI，纯同步逻辑）：
---  1. 自身装备：攻击结晶 / 生命结晶 / 护甲结晶（仅对购买者英雄生效）
---  2. 团队增益装备：军团战旗 / 军团圣盾 / 军团壁垒（对全体 AI 部队与 AI 英雄生效，带全图播报）
---购买走部队属性确定性重放通道（rec.shopBonus / Defense.state.talentArmy），升级复活不丢失

local Bridge = require "bridge.engine_bridge"
local Config = require "config.init"
local Defense = require "modules.defense"
local AITeam = require "modules.ally_ai"

---@class GameAiShop
local AiShop = {}

local VFX_BUY = [[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]]
local TICK_INTERVAL = 3.0
-- 购买装备后至少保留的造兵资金，避免 AI 把金币全花在商店、兵营却造不出兵
local TRAIN_RESERVE = 300

-- 商店目录
-- self：仅购买者英雄生效（累计进 rec.shopBonus，经属性重放生效）
-- team：全体 AI 部队生效（累计进 Defense.state.talentArmy，与玩家军团天赋同管线）
local SELF_ITEMS = {
    { id = "s_atk",   name = "攻击结晶", price = 500, key = "atk",   value = 15,  cap = 10 },
    { id = "s_hp",    name = "生命结晶", price = 450, key = "hp",    value = 400, cap = 10 },
    { id = "s_armor", name = "护甲结晶", price = 600, key = "armor", value = 3,   cap = 8 },
}
local TEAM_ITEMS = {
    { id = "t_flag",   name = "军团战旗", price = 900,  key = "atk",   value = 10,  cap = 8 },
    { id = "t_shield", name = "军团圣盾", price = 900,  key = "hp",    value = 250, cap = 8 },
    { id = "t_wall",   name = "军团壁垒", price = 1000, key = "armor", value = 1,   cap = 6 },
}

local function scaledItemValue(item)
    local wave = math.max(0, Defense.state.currentWave or 0)
    if wave < 6 then
        return item.value
    end
    local mult = 1 + math.floor((wave - 4) / 2) * 0.35
    return math.max(item.value, math.floor(item.value * mult + 0.5))
end

---@type table<unit, table<string, integer>> 英雄 -> 各类自身装备已购数量
local _boughtByUnit = {}
---@type table<string, integer> 团队装备已购总数
local _teamBought = {}
local _inited = false

---获取英雄的自身装备购买计数表
---@param hero unit
---@return table
local function getBought(hero)
    local t = _boughtByUnit[hero]
    if t == nil then
        t = {}
        _boughtByUnit[hero] = t
    end
    return t
end

---执行一次购买并广播
---@param rec table 英雄部队记录
---@param item table 商品
---@param isTeam boolean
---@return boolean 是否购买成功
local function buy(rec, item, isTeam)
    local player = rec.player
    if not Bridge.Player.spendGold(player, item.price) then
        return false
    end

    local val = scaledItemValue(item)
    if isTeam then
        Defense.state.talentArmy = Defense.state.talentArmy or { atk = 0, hp = 0, armor = 0 }
        Defense.state.talentArmy[item.key] = (Defense.state.talentArmy[item.key] or 0) + val
        _teamBought[item.id] = (_teamBought[item.id] or 0) + 1
        AITeam.refreshAllFighters()
        Bridge.Player.broadcast(Bridge.Util.colorText("66ddff",
            string.format("【军团商店】AI 英雄购得「%s」！全体友军部队 %s +%d（金币 -%d）",
                item.name, item.name, val, item.price)), 6)
    else
        rec.shopBonus = rec.shopBonus or { atk = 0, hp = 0, armor = 0 }
        rec.shopBonus[item.key] = (rec.shopBonus[item.key] or 0) + val
        getBought(rec.unit)[item.id] = (getBought(rec.unit)[item.id] or 0) + 1
        AITeam.refreshFighterStats(rec)
        local hx, hy = Bridge.Unit.getXY(rec.unit)
        Bridge.Effect.burst(VFX_BUY, hx, hy)
        Bridge.Effect.floatText(item.name .. " +1", hx, hy, { r = 180, g = 220, b = 255, size = 0.02 })
    end
    return true
end

---单个 AI 英雄的购买决策：先团队增益（全队受益优先），再自身装备
---@param rec table
local function shopForHero(rec)
    if rec.unit == nil or not Bridge.Unit.isAlive(rec.unit) then
        return
    end
    local gold = Bridge.Player.getGold(rec.player)
    local spendable = gold - TRAIN_RESERVE
    if spendable < 450 then
        return
    end

    -- 1. 团队增益（数量未达上限且买得起）
    for i = 1, #TEAM_ITEMS do
        local item = TEAM_ITEMS[i]
        if (_teamBought[item.id] or 0) < item.cap and spendable >= item.price then
            if buy(rec, item, true) then
                return -- 每 3 秒最多购买一件
            end
        end
    end

    -- 2. 自身装备
    local bought = getBought(rec.unit)
    for i = 1, #SELF_ITEMS do
        local item = SELF_ITEMS[i]
        if (bought[item.id] or 0) < item.cap and spendable >= item.price then
            if buy(rec, item, false) then
                return
            end
        end
    end
end

---商店心跳（供计时器与测试调用）
function AiShop.tick()
    if Defense.state.isGameOver then
        return false
    end
    if Defense.state.currentWave <= 0 then
        return
    end
    AITeam.forEachFighter(function(rec)
        if rec.isHero then
            shopForHero(rec)
        end
    end)
end

---初始化
function AiShop.init()
    if _inited then
        return
    end
    _inited = true
    Bridge.Timer.every(TICK_INTERVAL, AiShop.tick)
    Bridge.Log.info("[AiShop] AI 英雄专属商店已启用（自身装备 + 团队增益装备）")
end

return AiShop
