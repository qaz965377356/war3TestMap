---玩家装备系统核心模块
---背包与穿戴位为纯 Lua 状态；属性通过绿字属性 / japi 扩展属性 / 原生物品护甲技能应用到英雄
---暴击、吸血、反伤在攻击事件中结算，回复按秒结算；击杀掉落与三合一合成自动完成
---注意：护甲加成采用原生物品护甲技能（AId1..AId8），与本环境实测结论一致（japi.SetUnitState 护甲不生效）

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local Config = require "config.init"
local EquipConfig = require "config.items_cfg"
local Defense = require "modules.defense"
local Elements = require "core.element_system"
local Damage = require "core.damage_pipeline"
local CdrManager = require "core.cdr_manager"
local AttrManager = require "core.attr_manager"
local EventBus = require "core.event_bus"
local BuffManager = require "core.buff_manager"
local Match = require "core.match_state"
local Entity = require "core.entity"
local StatApplier = require "core.stat_applier"
local CombatNative = require "core.combat_native"

---@class GameEquipment
local Equipment = {}

local VFX_CRIT_HIT = [[common\models\VfxSlashCross.mdx]]
local VFX_CLEAVE_HIT = [[common\models\VfxSlashHorizontal.mdx]]
local VFX_SPLIT_ARROW = [[Abilities\Spells\Orc\Shockwave\ShockwaveMissile.mdx]]
local VFX_DROP = [[common\models\CommonLootBeam.mdx]]

-- 原生物品护甲技能组合表（{数值, 技能ID}，降序贪心可表示 0..30 全部整数）
local ARMOR_ABILITY_SET = {
    { 8, "AId8" },
    { 7, "AId7" },
    { 5, "AId5" },
    { 4, "AId4" },
    { 3, "AId3" },
    { 2, "AId2" },
    { 1, "AId1" },
}


---@type table<integer, { player:player, hero:unit, bag:string[], equipped:table<string,string|nil>, collection:table[] }>
local _players = {}
---@type table<unit, integer> 英雄 -> 玩家索引
local _pidByHero = {}
---@type table<item, table> 原生物品句柄 -> 装备实例 { cfg, star, affixes, mythic }
local _entryByItem = {}
---@type table<item, boolean> 地面掉落标记（用于满格拾取时判断是否触发个人自动熔炼）
local _groundFromDrop = {}
---@type table<integer, { item:item, expireTick:integer }> 满 6 格右键走近自动拾取队列
local _pendingGroundPickup = {}
local _reconcileTick = 0
---@type table<integer, string> 物品类型整数 ID -> 装备目录 ID
local _cfgIdByItemTypeInt = {}
---@type table<integer, string> pid -> 原生 6 格签名（变化时重算属性）
local _nativeSig = {}
---@type table<integer, { handle:effect, hero:unit, enchant:string }> 英雄武器附魔常驻特效
local _enchantFx = {}
local _devourSeq = 0
---@type unit|nil 装备宠物 NPC
local _petUnit = nil
---@type table<unit, { spd:number, dmg:number }> 英雄创建时与装备无关的基础移速/基础攻击
local _heroBaseline = {}
---@type table<integer, integer> pid -> 当前已应用到英雄的最大生命增量
local _appliedHp = {}
---@type table<integer, { str:integer, agi:integer, int:integer }> pid -> 当前已应用到英雄基础三维的装备加值
local _appliedAttrs = {}
---@type table<unit, integer[]> 英雄 -> 当前挂载的护甲技能整数ID列表
local _appliedArmor = {}
local _inited = false

---查询英雄主属性类型（选人配置 primary 字段；默认力量）
---@param hero unit
---@return string "str"|"agi"|"int"
local function getHeroPrimary(hero)
    if hero ~= nil and hero ~= 0 and Config.heroSelect ~= nil then
        local heroId = Bridge.Util.id2s(Bridge.Unit.typeId(hero))
        for i = 1, #Config.heroSelect.options do
            local opt = Config.heroSelect.options[i]
            if opt.id == heroId then
                return opt.primary or "str"
            end
        end
    end
    return "str"
end

---获取带颜色的装备名（品阶色）
---@param cfg table 装备配置
---@param withRarity boolean|nil 是否附加品阶前缀
---@return string
local function coloredName(cfg, withRarity)
    local rarity = EquipConfig.rarities[cfg.rarity] or EquipConfig.rarities[1]
    local text = cfg.name
    if withRarity then
        text = "[" .. rarity.name .. "]" .. text
    end
    return Bridge.Util.colorText(rarity.color, text)
end

---获取玩家显示名
---@param p player
---@return string
local function playerName(p)
    return tostring(Bridge.Player.name(p) or "?")
end

---获取（或创建）玩家装备数据
---@param p player
---@return table
local function getData(p)
    local pid = Bridge.Player.idOf(p)
    local data = _players[pid]
    if data == nil then
        data = {
            player = p,
            hero = nil,
            bag = {},
            collection = {},
            pills = 0,
            forgeStones = 0,
            rerollStones = 0,
            autoSalvageRarity = 0,
            autoLoot = false,
            pendingReforge = nil,
            activeSets = {},
        }
        _players[pid] = data
    end
    return data
end

local function clearPendingIfMatch(data, entry)
    if data ~= nil and data.pendingReforge ~= nil and (entry == nil or data.pendingReforge.entry == entry) then
        data.pendingReforge = nil
    end
end

local function entryStillOwned(p, data, targetEntry)
    if targetEntry == nil or data == nil then
        return false
    end
    for i = 1, #(data.bag or {}) do
        if data.bag[i] == targetEntry then
            return true
        end
    end
    local hero = data.hero
    if hero ~= nil and hero ~= 0 then
        local size = Bridge.Item.inventorySize(hero)
        for pos = 0, size - 1 do
            local item = Bridge.Item.inSlot(hero, pos)
            if item ~= nil and _entryByItem[item] == targetEntry then
                return true
            end
        end
    end
    return false
end

-- ===== 装备实例（星级 / 随机词条 / 暗金特效 / 锁定保护）=====
local _uidSeq = 0

---创建装备实例
---@param cfgId string 装备目录 ID
---@return table
local function newInstance(cfgId)
    _uidSeq = _uidSeq + 1
    return { uid = "eq_" .. _uidSeq, cfg = cfgId, star = 0, affixes = nil, mythic = nil, locked = false }
end

---实例兼容读取：条目为实例表（新）或 cfgId 字符串（旧）统一取目录 ID
---@param entry table|string|nil
---@return string|nil
local function entryId(entry)
    if type(entry) == "table" then
        return entry.cfg
    end
    return entry
end

---读取实例显示品阶（暗金特效装备按 rarity 6 展示）
---@param entry table|string
---@return integer
local function entryRarity(entry)
    if type(entry) == "table" and entry.mythic ~= nil then
        return 6
    end
    local cfg = EquipConfig.itemById[entryId(entry)]
    return cfg ~= nil and cfg.rarity or 1
end

---roll 随机词条（n 条不重复；整数数值）
---@param rarity integer
---@return table|nil { { key, val }... }
local function rollAffixes(rarity)
    local count = EquipConfig.affixCountByRarity[rarity]
    if count == nil or count <= 0 then
        return nil
    end
    local pool = EquipConfig.affixPool
    local bag = {}
    for i = 1, #pool do
        bag[i] = pool[i]
    end
    for i = #bag, 2, -1 do
        local j = math.random(i)
        bag[i], bag[j] = bag[j], bag[i]
    end
    local floorRatio = (EquipConfig.affixFloorRatioByRarity and EquipConfig.affixFloorRatioByRarity[rarity]) or 0
    local affixes = {}
    for i = 1, math.min(count, #bag) do
        local def = bag[i]
        local low = math.floor(def.min + (def.max - def.min) * floorRatio + 0.5)
        low = math.max(def.min, math.min(def.max, low))
        local val = low + math.random(0, math.floor(def.max - low))
        affixes[i] = { key = def.key, val = val }
    end
    return affixes
end

---计算升星已投入强化石的部分返还（熔炼/出售时生效，避免升星投资归零）
---@param entry table|string|nil
---@return integer
local function starRefundStones(entry)
    if type(entry) ~= "table" then
        return 0
    end
    local star = entry.star or 0
    if star <= 0 then
        return 0
    end
    local spent = 0
    for s = 1, star do
        spent = spent + (EquipConfig.starCost[s] or 0)
    end
    return math.floor(spent * (EquipConfig.starRefundRatio or 0.5))
end

---熔炼价值：品阶强化石 + 升星投入返还
---@param entry table|string
---@return integer
local function salvageValue(entry)
    local rarity = entryRarity(entry)
    return (EquipConfig.salvageValueByRarity[rarity] or 1) + starRefundStones(entry)
end

---深拷贝装备实例（吞噬收藏用，避免与原物品共享词条表）
---@param entry table
---@return table
local function copyEntry(entry)
    local copy = {
        uid = entry.uid,
        cfg = entry.cfg,
        star = entry.star or 0,
        mythic = entry.mythic,
    }
    if entry.affixes ~= nil then
        copy.affixes = {}
        for i = 1, #entry.affixes do
            copy.affixes[i] = { key = entry.affixes[i].key, val = entry.affixes[i].val }
        end
    end
    return copy
end

---随机暗金特效 ID（有序键，保证多端随机结果一致）
---@return string|nil
local function rollMythicId()
    local ids = {}
    for id in Bridge.Util.safePairs(EquipConfig.mythicEffects) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    if #ids == 0 then
        return nil
    end
    return ids[math.random(#ids)]
end

---创建装备实例（按品阶 roll 随机词条；opts.mythic 时绑定暗金特效）
---@param cfgId string 装备目录 ID
---@param cfg table|nil 装备配置
---@param opts table|nil { mythic:boolean|nil }
---@return table entry
local function createEntryInstance(cfgId, cfg, opts)
    local entry = newInstance(cfgId)
    if cfg ~= nil and cfg.rarity ~= nil and EquipConfig.affixCountByRarity[cfg.rarity] ~= nil then
        entry.affixes = rollAffixes(cfg.rarity)
    end
    if opts ~= nil and opts.mythic == true then
        entry.mythic = rollMythicId()
    end
    return entry
end

---把单件装备的星级倍率属性与随机词条累加进属性表
---@param src table
---@param cfg table|nil
---@param entry table|string|nil
local function addEntryStats(src, cfg, entry)
    if cfg == nil or cfg.stats == nil then
        return
    end
    local star = type(entry) == "table" and (entry.star or 0) or 0
    local mult = 1 + (EquipConfig.starBonusPerStar or 12) * star / 100
    local statKeys = {}
    for k, v in Bridge.Util.safePairs(cfg.stats) do
        if type(v) == "number" then
            statKeys[#statKeys + 1] = k
        end
    end
    table.sort(statKeys)
    for j = 1, #statKeys do
        local k = statKeys[j]
        src[k] = (src[k] or 0) + math.floor(cfg.stats[k] * mult + 0.5)
    end
    if type(entry) == "table" and entry.affixes ~= nil then
        for ai = 1, #entry.affixes do
            local aff = entry.affixes[ai]
            src[aff.key] = (src[aff.key] or 0) + aff.val
        end
    end
end

---读取物品类型对应的装备目录 ID
---@param item item
---@return string|nil
local function cfgIdOfItem(item)
    local typeInt = Bridge.Item.typeId(item)
    return _cfgIdByItemTypeInt[typeInt]
end

---读取/补建物品实例（只在同步上下文调用；会 roll 词条）
---@param item item
---@param cfgId string
---@return table
local function ensureEntry(item, cfgId)
    local entry = _entryByItem[item]
    if entry ~= nil and entry.cfg == cfgId then
        return entry
    end
    local cfg = EquipConfig.itemById[cfgId]
    entry = newInstance(cfgId)
    if cfg ~= nil and cfg.rarity ~= nil and EquipConfig.affixCountByRarity[cfg.rarity] ~= nil then
        entry.affixes = rollAffixes(cfg.rarity)
    end
    _entryByItem[item] = entry
    return entry
end

---实例兼容读取目录 ID（面板/外部模块公共入口）
---@param entry table|string|nil
---@return string|nil
function Equipment.entryId(entry)
    return entryId(entry)
end

---读取条目熔炼价值（面板展示用，含升星返还）
---@param entry table|string
---@return integer
function Equipment.salvageValueOf(entry)
    return salvageValue(entry)
end

---读取条目升星返还强化石（出售提示用）
---@param entry table|string
---@return integer
function Equipment.starRefundOf(entry)
    return starRefundStones(entry)
end

---定位默认玩家（兼容不传 player 的旧单人/本地读取）
---@param p player|nil
---@return player|nil
local function resolvePlayer(p)
    if p ~= nil then
        return p
    end
    local lp = Bridge.Player.localPlayer and Bridge.Player.localPlayer() or nil
    if lp ~= nil then
        return lp
    end
    local users = Bridge.Player.activeUsers()
    return users ~= nil and users[1] or nil
end

---读取玩家个人强化石
---@param p player|nil
---@return integer
function Equipment.getForgeStones(p)
    p = resolvePlayer(p)
    if p == nil then
        return 0
    end
    local data = _players[Bridge.Player.idOf(p)]
    return data ~= nil and (data.forgeStones or 0) or 0
end

---读取玩家个人洗炼石
---@param p player|nil
---@return integer
function Equipment.getRerollStones(p)
    p = resolvePlayer(p)
    if p == nil then
        return 0
    end
    local data = _players[Bridge.Player.idOf(p)]
    return data ~= nil and (data.rerollStones or 0) or 0
end

---增加强化石：传 (p, n) 给指定玩家；只传 (n) 给全体在线玩家（兼容全队发奖）
---@param pOrN player|integer
---@param n integer|nil
function Equipment.addForgeStones(pOrN, n)
    if n == nil then
        local delta = math.floor(tonumber(pOrN) or 0)
        if delta == 0 then return end
        Bridge.Player.forEachUser(function(u)
            local data = getData(u)
            data.forgeStones = math.max(0, (data.forgeStones or 0) + delta)
        end)
        return
    end
    if pOrN == nil then return end
    local data = getData(pOrN)
    data.forgeStones = math.max(0, (data.forgeStones or 0) + math.floor(tonumber(n) or 0))
end

---增加洗炼石：传 (p, n) 给指定玩家；只传 (n) 给全体在线玩家（兼容全队发奖）
---@param pOrN player|integer
---@param n integer|nil
function Equipment.addRerollStones(pOrN, n)
    if n == nil then
        local delta = math.floor(tonumber(pOrN) or 0)
        if delta == 0 then return end
        Bridge.Player.forEachUser(function(u)
            local data = getData(u)
            data.rerollStones = math.max(0, (data.rerollStones or 0) + delta)
        end)
        return
    end
    if pOrN == nil then return end
    local data = getData(pOrN)
    data.rerollStones = math.max(0, (data.rerollStones or 0) + math.floor(tonumber(n) or 0))
end

---读取玩家自动熔炼品阶阈值（0=关，1=普通，2=优秀及以下，3=精良及以下）
---@param p player|nil
---@return integer
function Equipment.getAutoSalvage(p)
    p = resolvePlayer(p)
    if p == nil then
        return 0
    end
    local data = _players[Bridge.Player.idOf(p)]
    return data ~= nil and (data.autoSalvageRarity or 0) or 0
end

---计算属性表战力权重分（供整身评分与单件装备对比共用）
---@param s table
---@return number
local function scoreStatsTable(s)
    return (s.dmg or 0) * 2
        + (s.armor or 0) * 6
        + (s.hp or 0) * 0.12
        + ((s.str or 0) + (s.agi or 0) + (s.int or 0)) * 3
        + (s.crit or 0) * 2
        + (s.critDmg or 0) * 0.4
        + (s.spellCrit or 0) * 2
        + (s.spellCritDmg or 0) * 0.4
        + (s.spellAmp or 0) * 2.5
        + (s.cdr or 0) * 4
        + (s.leech or 0) * 3
        + (s.thorn or 0) * 1.2
        + (s.regen or 0) * 2.5
        + (s.cleave or 0) * 2
        + (s.split or 0) * 8
        + (s.spd or 0) * 0.8
end

---计算单件装备评分（基础属性×星级 + 随机词条 + 暗金/附魔/套装加权）
---@param entry table|string|nil
---@return integer
function Equipment.scoreEntry(entry)
    local id = entryId(entry)
    local cfg = id ~= nil and EquipConfig.itemById[id] or nil
    if cfg == nil then
        return 0
    end
    local s = {}
    addEntryStats(s, cfg, entry)
    local score = scoreStatsTable(s)
    if type(entry) == "table" and entry.mythic ~= nil then
        score = score + 140
    end
    if cfg.enchant ~= nil then
        score = score + 35
    end
    if EquipConfig.setByItemId ~= nil and EquipConfig.setByItemId[cfg.id] ~= nil then
        score = score + 20
    end
    return math.floor(score + 0.5)
end

---读取引用条目（"n:原生1..6" 或 "b:备用背包1..20"）
---@param pid integer
---@param ref string
---@return table|nil entry
---@return integer|nil nativeSlot0
---@return integer|nil bagIdx
local function resolveRef(pid, ref)
    local data = _players[pid]
    if data == nil or type(ref) ~= "string" or #ref < 3 then
        return nil, nil, nil
    end
    local kind = string.sub(ref, 1, 2)
    local idx = math.floor(tonumber(string.sub(ref, 3)) or 0)
    if kind == "n:" and idx >= 1 and idx <= EquipConfig.nativeSlots then
        local hero = data.hero
        if hero ~= nil and hero ~= 0 then
            local item = Bridge.Item.inSlot(hero, idx - 1)
            local entry = item ~= nil and _entryByItem[item] or nil
            if entry ~= nil then
                return entry, idx - 1, nil
            end
        end
    elseif kind == "b:" and idx >= 1 and data.bag[idx] ~= nil then
        return data.bag[idx], nil, idx
    end
    return nil, nil, nil
end

---切换装备锁定状态（锁定后不可熔炼、出售、吞噬、一键合成或被自动替换）
---@param p player
---@param ref string "n:1..6" 或 "b:1..20"
---@return boolean
function Equipment.toggleLock(p, ref)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local pid = Bridge.Player.idOf(p)
    local entry, nativeSlot0, bagIdx = resolveRef(pid, ref)
    if entry == nil or type(entry) ~= "table" then
        return false
    end
    entry.locked = not (entry.locked == true)
    EventBus.emit("ON_EQUIP_CHANGED", pid, nativeSlot0 ~= nil and "nativeLock" or "bagLock", entry, entry)
    local cfg = EquipConfig.itemById[entryId(entry)]
    Bridge.Player.msg(p, Bridge.Util.colorText(entry.locked and "ffd166" or "c5d0e0",
        string.format("%s [%s]。", entry.locked and "已锁定" or "已解锁", cfg ~= nil and cfg.name or "装备")), 4)
    return true
end

---升星（同步回调；强化石消耗，每星该装备基础属性 +12%）
---@param p player
---@param ref string "n:1..6" 或 "b:idx"
---@return boolean
function Equipment.starUp(p, ref)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local pid = Bridge.Player.idOf(p)
    local data = getData(p)
    local entry, nativeSlot0 = resolveRef(pid, ref)
    if entry == nil or type(entry) ~= "table" then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "目标不是可升星的装备实例。"), 4)
        return false
    end
    if entry.star >= EquipConfig.maxStar then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "该装备已达最高 5 星！"), 4)
        return false
    end
    local cost = EquipConfig.starCost[entry.star + 1]
    if (data.forgeStones or 0) < cost then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666",
            string.format("强化石不足（升星需要 %d，当前 %d）。熔炼多余装备可获得强化石。", cost, data.forgeStones or 0)), 4)
        return false
    end
    data.forgeStones = data.forgeStones - cost
    entry.star = entry.star + 1
    Equipment.applyHeroStats(pid)
    EventBus.emit("ON_EQUIP_CHANGED", pid, nativeSlot0 ~= nil and "native" or "bag", entry, entry)
    if data.hero ~= nil and Bridge.Unit.isAlive(data.hero) then
        local hx, hy = Bridge.Unit.getXY(data.hero)
        Bridge.Effect.burst([[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]], hx, hy)
    end
    local cfg = EquipConfig.itemById[entry.cfg]
    Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
        string.format("升星成功：%s -> +%d星（基础属性 +%d%%）",
            cfg ~= nil and cfg.name or entry.cfg, entry.star, entry.star * EquipConfig.starBonusPerStar)), 4)
    return true
end

---洗炼（同步回调；1 洗炼石重 roll 词条）
---@param p player
---@param ref string "n:1..6" 或 "b:idx"
---@return boolean
function Equipment.reforge(p, ref, opts)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local pid = Bridge.Player.idOf(p)
    local data = getData(p)
    local entry = resolveRef(pid, ref)
    if entry == nil or type(entry) ~= "table" then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "目标不是可洗炼的装备实例。"), 4)
        return false
    end
    local cfg = EquipConfig.itemById[entry.cfg]
    local rarity = cfg ~= nil and cfg.rarity or 1
    if EquipConfig.affixCountByRarity[rarity] == nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "该品阶装备没有词条可洗炼（精良及以上才有词条）。"), 4)
        return false
    end
    if (data.rerollStones or 0) < EquipConfig.reforgeCost then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666",
            string.format("洗炼石不足（需要 %d）。击杀贪婪秘境哥布林可获得洗炼石。", EquipConfig.reforgeCost)), 4)
        return false
    end
    data.rerollStones = data.rerollStones - EquipConfig.reforgeCost
    local newAffixes = rollAffixes(rarity)
    if opts ~= nil and opts.immediate == true then
        entry.affixes = newAffixes
        clearPendingIfMatch(data, entry)
        Equipment.applyHeroStats(pid)
        EventBus.emit("ON_EQUIP_CHANGED", pid, "reforge", entry, entry)
        Bridge.Player.msg(p, Bridge.Util.colorText("66ff66", "洗炼完成，词条已重随！"), 4)
        return true
    end
    data.pendingReforge = {
        ref = ref,
        entry = entry,
        oldAffixes = entry.affixes,
        newAffixes = newAffixes,
        rarity = rarity,
    }
    EventBus.emit("ON_EQUIP_CHANGED", pid, "reforge_pending", entry, entry)
    Bridge.Player.msg(p, Bridge.Util.colorText("38bdf8",
        "已生成候选洗炼词条，请在装备中心对比并点击「应用新词条」或「保留旧词条」。"), 5)
    return true
end

---读取当前待确认洗炼快照（只读；若原装备已不存在则自动清理）
---@param p player|nil
---@return table|nil
function Equipment.getPendingReforge(p)
    p = resolvePlayer(p)
    if p == nil then
        return nil
    end
    local data = _players[Bridge.Player.idOf(p)]
    if data == nil or data.pendingReforge == nil then
        return nil
    end
    if not entryStillOwned(p, data, data.pendingReforge.entry) then
        data.pendingReforge = nil
        return nil
    end
    return data.pendingReforge
end

---确认或放弃待定洗炼结果（UX9：对比保留）
---@param p player
---@param accept boolean true=应用新词条，false=保留旧词条
---@return boolean
function Equipment.confirmReforge(p, accept)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local pid = Bridge.Player.idOf(p)
    local data = getData(p)
    local pending = data.pendingReforge
    if pending == nil then
        return false
    end
    data.pendingReforge = nil
    if not entryStillOwned(p, data, pending.entry) then
        return false
    end
    if accept == true then
        pending.entry.affixes = pending.newAffixes
        Equipment.applyHeroStats(pid)
        EventBus.emit("ON_EQUIP_CHANGED", pid, "reforge", pending.entry, pending.entry)
        Bridge.Player.msg(p, Bridge.Util.colorText("66ff66", "已应用新洗炼词条！"), 4)
    else
        EventBus.emit("ON_EQUIP_CHANGED", pid, "reforge_keep", pending.entry, pending.entry)
        Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "已保留原有词条。"), 4)
    end
    return true
end

---一键满星（消耗强化石连续升星直至 5 星或石头不足）
---@param p player
---@param ref string "n:1..6" 或 "b:idx"
---@return boolean, integer upgradedCount
function Equipment.starUpMax(p, ref)
    if p == nil or Defense.state.isGameOver then
        return false, 0
    end
    local pid = Bridge.Player.idOf(p)
    local data = getData(p)
    local entry = resolveRef(pid, ref)
    if entry == nil or type(entry) ~= "table" then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "目标不是可升星的装备实例。"), 4)
        return false, 0
    end
    if entry.star >= EquipConfig.maxStar then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "该装备已达最高 5 星！"), 4)
        return false, 0
    end
    local fromStar = entry.star
    local spent = 0
    local upgraded = 0
    while entry.star < EquipConfig.maxStar do
        local cost = EquipConfig.starCost[entry.star + 1]
        if (data.forgeStones or 0) < cost then
            break
        end
        data.forgeStones = data.forgeStones - cost
        spent = spent + cost
        entry.star = entry.star + 1
        upgraded = upgraded + 1
    end
    if upgraded <= 0 then
        local need = EquipConfig.starCost[entry.star + 1]
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666",
            string.format("强化石不足（升星需要 %d，当前 %d）。", need, data.forgeStones or 0)), 4)
        return false, 0
    end
    Equipment.applyHeroStats(pid)
    EventBus.emit("ON_EQUIP_CHANGED", pid, "starUpMax", entry, entry)
    if data.hero ~= nil and Bridge.Unit.isAlive(data.hero) then
        local hx, hy = Bridge.Unit.getXY(data.hero)
        Bridge.Effect.burst([[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]], hx, hy)
    end
    local cfg = EquipConfig.itemById[entry.cfg]
    Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
        string.format("一键满星：%s +%d -> +%d 星（消耗 %d 强化石，基础属性 +%d%%）",
            cfg ~= nil and cfg.name or entry.cfg, fromStar, entry.star, spent,
            entry.star * EquipConfig.starBonusPerStar)), 5)
    return true, upgraded
end

---熔炼备用背包单件（同步回调；尊重锁定；返还品阶石 + 升星返还石）
---@param p player
---@param ref string "b:idx"
---@return boolean
function Equipment.salvage(p, ref)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local pid = Bridge.Player.idOf(p)
    local data = getData(p)
    local entry, _, bagIdx = resolveRef(pid, ref)
    if entry == nil or bagIdx == nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "请选择备用背包中要熔炼的装备。"), 4)
        return false
    end
    if entry.locked then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "该装备已锁定，请先解锁再熔炼。"), 4)
        return false
    end
    clearPendingIfMatch(data, entry)
    local value = salvageValue(entry)
    table.remove(data.bag, bagIdx)
    data.forgeStones = (data.forgeStones or 0) + value
    EventBus.emit("ON_EQUIP_CHANGED", pid, "salvage", entry, nil)
    local cfg = EquipConfig.itemById[entryId(entry)]
    Bridge.Player.msg(p, Bridge.Util.colorText("f5c451",
        string.format("熔炼 [%s] 获得 %d 强化石（当前 %d）。",
            cfg ~= nil and cfg.name or "?", value, data.forgeStones)), 4)
    return true
end

---一键熔炼备用背包中品阶 ≤ maxRarity 的全部未锁定、非暗金装备
---@param p player
---@param maxRarity integer
---@return boolean
---@return integer 熔炼件数
---@return integer 获得强化石
function Equipment.salvageAll(p, maxRarity)
    if p == nil or Defense.state.isGameOver then
        return false, 0, 0
    end
    local pid = Bridge.Player.idOf(p)
    local data = getData(p)
    maxRarity = math.max(1, math.min(6, math.floor(tonumber(maxRarity) or 0)))
    local total = 0
    local count = 0
    for i = #data.bag, 1, -1 do
        local entry = data.bag[i]
        local isLocked = type(entry) == "table" and entry.locked == true
        local isMythic = type(entry) == "table" and entry.mythic ~= nil
        if not isLocked and not isMythic and entryRarity(entry) <= maxRarity then
            clearPendingIfMatch(data, entry)
            total = total + salvageValue(entry)
            count = count + 1
            table.remove(data.bag, i)
        end
    end
    if count > 0 then
        data.forgeStones = (data.forgeStones or 0) + total
        EventBus.emit("ON_EQUIP_CHANGED", pid, "salvageAll", nil, nil)
        Bridge.Player.msg(p, Bridge.Util.colorText("f5c451",
            string.format("一键熔炼 %d 件装备，获得 %d 强化石（当前 %d）。", count, total, data.forgeStones)), 5)
    else
        Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "备用背包中没有符合条件的可熔炼装备（已自动保护锁定与暗金装）。"), 4)
    end
    return true, count, total
end

---切换玩家个人自动熔炼阈值（0=关；1=白；2=绿及以下；3=蓝及以下；仅对掉落生效）
---@param p player
---@param threshold integer
function Equipment.setAutoSalvage(p, threshold)
    if p == nil then
        return
    end
    threshold = math.floor(tonumber(threshold) or 0)
    if threshold ~= 0 then
        threshold = math.max(1, math.min(3, threshold))
    end
    local data = getData(p)
    data.autoSalvageRarity = threshold
    local labels = { [0] = "自动熔炼已关闭", [1] = "自动熔炼：掉落普通(白)装", [2] = "自动熔炼：掉落≤优秀(绿)装", [3] = "自动熔炼：掉落≤精良(蓝)装" }
    Bridge.Player.msg(p, Bridge.Util.colorText("f5c451", labels[threshold] or "自动熔炼已更新"), 4)
end

local refreshEquipSource

---暗金特效查询：英雄是否持有指定暗金（原生装备栏或吞噬收藏）
---@param hero unit
---@param mythicId string
---@return boolean
function Equipment.hasMythic(hero, mythicId)
    local pid = hero ~= nil and _pidByHero[hero] or nil
    local data = pid ~= nil and _players[pid] or nil
    if data == nil then
        return false
    end
    if data.mythicSet == nil then
        refreshEquipSource(pid)
    end
    return data.mythicSet ~= nil and data.mythicSet[mythicId] == true
end

-- 属性键全集（装备 stats 键与源追踪池汇总形状一致）
local STAT_KEYS = {
    "str", "agi", "int", "hp", "dmg", "armor", "spd",
    "crit", "critDmg", "spellCrit", "spellCritDmg", "spellAmp",
    "leech", "thorn", "regen", "cdr", "cleave", "split",
}

---@type table<integer, table> equip 来源属性表（挂载到源追踪属性池，原地重填避免反复建表）
local _equipSource = {}

---把当前生效装备（原生 6 格 + 吞噬收藏 + 套装共鸣）重填进属性池
---@param pid integer
refreshEquipSource = function(pid)
    local src = _equipSource[pid]
    if src == nil then
        src = {}
        _equipSource[pid] = src
    end
    for i = 1, #STAT_KEYS do
        src[STAT_KEYS[i]] = nil
    end
    local data = _players[pid]
    if data == nil then
        return
    end

    data.mythicSet = {}
    data.weaponEnchant = nil
    data.activeSets = {}
    local ownedUniqueIds = {}
    local enchantRarity = -1
    local nativeEnchantLocked = false

    -- 1. 英雄原生 6 格（当前装备栏）
    local hero = data.hero
    if hero ~= nil and hero ~= 0 then
        local size = Bridge.Item.inventorySize(hero)
        for pos = 0, size - 1 do
            local item = Bridge.Item.inSlot(hero, pos)
            local cfgId = item ~= nil and cfgIdOfItem(item) or nil
            local entry = item ~= nil and _entryByItem[item] or nil
            local cfg = cfgId ~= nil and EquipConfig.itemById[cfgId] or nil
            if cfg ~= nil and entry ~= nil then
                ownedUniqueIds[cfg.id] = true
                addEntryStats(src, cfg, entry)
                if entry.mythic ~= nil then
                    data.mythicSet[entry.mythic] = true
                end
                if cfg.slot == "weapon" and cfg.enchant ~= nil and not nativeEnchantLocked then
                    data.weaponEnchant = cfg.enchant
                    nativeEnchantLocked = true
                    enchantRarity = 999
                end
            end
        end
    end

    -- 2. 吞噬收藏（永久生效；不占格）
    local collection = data.collection or {}
    data.collection = collection
    for i = 1, #collection do
        local entry = collection[i]
        local cfg = EquipConfig.itemById[entry.cfg]
        if cfg ~= nil then
            ownedUniqueIds[cfg.id] = true
            addEntryStats(src, cfg, entry)
            if entry.mythic ~= nil then
                data.mythicSet[entry.mythic] = true
            end
            if cfg.slot == "weapon" and cfg.enchant ~= nil
                and not nativeEnchantLocked and (cfg.rarity or 1) > enchantRarity then
                data.weaponEnchant = cfg.enchant
                enchantRarity = cfg.rarity or 1
            end
        end
    end

    -- 3. 轻量化套装共鸣（原生 6 格 + 吞噬收藏合并去重计数，2件/3件逐档叠加）
    local sets = EquipConfig.sets or {}
    for si = 1, #sets do
        local setDef = sets[si]
        local count = 0
        for ii = 1, #setDef.items do
            if ownedUniqueIds[setDef.items[ii]] then
                count = count + 1
            end
        end
        if count > 0 then
            data.activeSets[setDef.id] = { def = setDef, count = count }
            for _, tier in ipairs({ 2, 3 }) do
                local bonus = setDef.bonuses ~= nil and setDef.bonuses[tier] or nil
                if count >= tier and bonus ~= nil and bonus.stats ~= nil then
                    local keys = {}
                    for k, v in Bridge.Util.safePairs(bonus.stats) do
                        if type(v) == "number" then
                            keys[#keys + 1] = k
                        end
                    end
                    table.sort(keys)
                    for ki = 1, #keys do
                        local k = keys[ki]
                        src[k] = (src[k] or 0) + bonus.stats[k]
                    end
                end
            end
        end
    end

    AttrManager.setSource(pid, "equip", src)
end

---读取玩家当前已持有的套装进度（原生 6 格 + 吞噬收藏去重）
---@param p player|nil
---@return table<string, { def:table, count:integer }>
function Equipment.getActiveSets(p)
    p = resolvePlayer(p)
    if p == nil then
        return {}
    end
    local pid = Bridge.Player.idOf(p)
    refreshEquipSource(pid)
    local data = _players[pid]
    return data ~= nil and (data.activeSets or {}) or {}
end

---刷新全部属性来源挂载（equip / talent；upgrade 由 hero_system 挂载）
---@param pid integer
local function refreshAttrSources(pid)
    refreshEquipSource(pid)
    local talents = Defense.state.heroTalents ~= nil and Defense.state.heroTalents[pid] or nil
    if talents ~= nil then
        AttrManager.setSource(pid, "talent", talents)
    end
end

---聚合玩家全部属性来源（源追踪属性池统一出口：装备面板/暴击/CDR/伤害框架共用）
---@param pid integer
---@return table total
local function buildStats(pid)
    local data = _players[pid]
    if data == nil then
        local total = {}
        for i = 1, #STAT_KEYS do
            total[STAT_KEYS[i]] = 0
        end
        return total
    end
    refreshAttrSources(pid)
    return AttrManager.getTotal(pid)
end

-- （旧按部位强化 0~10 星系统已移除：由物品本体升星/洗炼/熔炼养成体系取代，见 starUp/reforge/salvage）

---将护甲加成数值贪心分解为原生物品护甲技能列表
---@param total integer 护甲加成（会被限制到 maxArmorBonus 内）
---@return string[] 四字符技能ID列表
local function decomposeArmor(total)
    local remaining = math.min(math.floor(total), EquipConfig.maxArmorBonus)
    local list = {}
    for i = 1, #ARMOR_ABILITY_SET do
        local value = ARMOR_ABILITY_SET[i][1]
        if remaining >= value then
            remaining = remaining - value
            list[#list + 1] = ARMOR_ABILITY_SET[i][2]
        end
    end
    return list
end

---把护甲技能列表同步到英雄身上（增删差量，避免重复叠加）
---@param hero unit
---@param armorTotal integer
local function applyArmorAbilities(hero, armorTotal)
    local needed = decomposeArmor(armorTotal)
    local current = _appliedArmor[hero]
    if current == nil then
        current = {}
        _appliedArmor[hero] = current
    end

    -- 移除不再需要的
    for i = #current, 1, -1 do
        local keep = false
        for j = 1, #needed do
            if needed[j] == current[i] then
                keep = true
                break
            end
        end
        if not keep then
            Bridge.Unit.removeAbility(hero, Bridge.Util.s2id(current[i]))
            table.remove(current, i)
        end
    end

    -- 补充缺少的
    for j = 1, #needed do
        local exists = false
        for i = 1, #current do
            if current[i] == needed[j] then
                exists = true
                break
            end
        end
        if not exists then
            Bridge.Unit.addAbility(hero, Bridge.Util.s2id(needed[j]))
            current[#current + 1] = needed[j]
        end
    end
end


---单向应用器：把源追踪池截断后的汇总属性写到英雄（委托 StatApplier，再同步武器附魔光效）
---@param pid integer
---@param s table 截断后的汇总属性
local function applyTotalToHero(pid, s)
    local data = _players[pid]
    if data == nil or data.hero == nil then
        return
    end
    local hero = data.hero
    if not (hero ~= nil and hero ~= 0) then
        return
    end

    StatApplier.apply(hero, s)

    -- 英雄武器附魔微光同步（与当前 data.weaponEnchant 一致；同英雄同附魔幂等保留）
    local clearOrSync = _enchantFx[pid]
    local enchant = data.weaponEnchant
    local wantFx = (not Defense.state.isGameOver) and Bridge.Unit.isAlive(hero) and Elements.getEnchantFx(enchant) or nil
    if wantFx == nil then
        if clearOrSync ~= nil then
            if clearOrSync.handle ~= nil then
                Bridge.Effect.destroy(clearOrSync.handle)
            end
            _enchantFx[pid] = nil
        end
    elseif clearOrSync == nil or clearOrSync.hero ~= hero or clearOrSync.enchant ~= enchant then
        if clearOrSync ~= nil and clearOrSync.handle ~= nil then
            Bridge.Effect.destroy(clearOrSync.handle)
        end
        local handle = Bridge.Effect.attach(wantFx, hero, "weapon")
        _enchantFx[pid] = handle ~= nil and { handle = handle, hero = hero, enchant = enchant } or nil
    end
end

---刷新英雄属性（属性变更后的统一入口）：
---重挂载全部来源 → 属性池重算（上限截断）→ 单向应用到英雄
---@param pid integer
function Equipment.applyHeroStats(pid)
    refreshAttrSources(pid)
    AttrManager.recalc(pid)
end

---读取英雄总攻击力估算（0x12 基础攻击已含主属性显式加成，仅需补骰子均值），用于暴击/吸血结算
---@param hero unit
---@return number
local function computeAttackPower(hero)
    local base = Bridge.Unit.getState(hero, Bridge.Unit.baseDamageState())
    return base + 2.5
end

---读取英雄当前武器附魔元素（原生 6 格 → 吞噬收藏 → 旧 equipped）
---@param hero unit
---@return string|nil "fire"|"frost"|"water"|"thunder"|"light"
function Equipment.getWeaponEnchant(hero)
    if hero == nil or hero == 0 then
        return nil
    end
    local pid = _pidByHero[hero]
    local data = pid ~= nil and _players[pid] or nil
    if data == nil then
        return nil
    end
    if data.weaponEnchant == nil and data.mythicSet == nil then
        refreshEquipSource(pid)
    end
    return data.weaponEnchant
end

---法术暴击判定（每次施法判定一次，成功则整次技能伤害放大，蓝字大字体提示）
---供 skills.lua 的 Q/W/E/R 在施法入口调用
---@param hero unit 施法英雄
---@param fx number|nil 提示文字位置X（默认英雄位置）
---@param fy number|nil 提示文字位置Y
---@return number 暴击倍率（未触发返回 1）
function Equipment.rollSpellCrit(hero, fx, fy)
    if hero == nil or Defense.state.isGameOver then
        return 1
    end
    local pid = _pidByHero[hero]
    if pid == nil then
        return 1
    end
    buildStats(pid)
    return Damage.rollSpellCrit(hero, fx, fy)
end

    local onHeroDamaged -- 前向声明
    local _heroDamagedUnsubs = {}

---玩家英雄注册（英雄创建成功后调用，记录属性基线并做首次应用）
---@param p player
---@param hero unit
function Equipment.registerHero(p, hero)
    if p == nil or hero == nil or hero == 0 then
        return
    end
    local pid = Bridge.Player.idOf(p)
    local data = getData(p)
    data.hero = hero
    _pidByHero[hero] = pid
    Entity.bindHero(pid, hero, Entity.getHeroOption(pid))
    StatApplier.registerUnit(hero, {
        primary = getHeroPrimary(hero),
        maxMoveSpeed = EquipConfig.maxMoveSpeed,
        maxArmorBonus = EquipConfig.maxArmorBonus,
        resetBaseline = true,
    })
    _nativeSig[pid] = nil
    if _heroDamagedUnsubs[hero] ~= nil then
        _heroDamagedUnsubs[hero]()
    end
    _heroDamagedUnsubs[hero] = Bridge.onUnitDamaged(hero, onHeroDamaged)
    Equipment.reconcileNative(pid)
    Equipment.applyHeroStats(pid)
    Bridge.Log.info("[Equipment] 玩家", pid, "英雄装备系统已挂接（原生 6 格）")
end

---英雄复活后刷新装备属性（防御性重放，确保死亡/复活不丢失加成）
---@param p player
function Equipment.onHeroRevived(p)
    if p == nil then
        return
    end
    local pid = Bridge.Player.idOf(p)
    local data = _players[pid]
    if data ~= nil and data.hero ~= nil then
        refreshAttrSources(pid)
        StatApplier.onRevived(data.hero, AttrManager.getTotal(pid))
        applyTotalToHero(pid, AttrManager.getTotal(pid))
    end
end

---读取玩家聚合装备属性（装备面板展示用）
---@param p player
---@return table
function Equipment.getStats(p)    if p == nil then
        return buildStats(-1)
    end
    return buildStats(Bridge.Player.idOf(p))
end

---读取玩家装备数据（背包/穿戴位，装备面板展示用；只读，请勿在异步回调中修改）
---@param p player
---@return table|nil
function Equipment.getPlayerData(p)
    if p == nil then
        return nil
    end
    return _players[Bridge.Player.idOf(p)]
end

---英雄句柄 -> 玩家索引（仅登记过的人类英雄，供天赋等模块查询）
---@param hero unit
---@return integer|nil
function Equipment.getHeroPid(hero)
    if hero == nil or hero == 0 then
        return nil
    end
    return _pidByHero[hero]
end

---计算玩家装备战力评分
---@param p player
---@return integer
function Equipment.getScore(p)
    if p == nil then
        return 0
    end
    local pid = Bridge.Player.idOf(p)
    local s = buildStats(pid)
    return math.floor(scoreStatsTable(s) + 0.5)
end

---将一件候选装备与英雄原生 6 格中最弱一格对比战力
---@param p player|nil
---@param entry table|string|nil
---@return integer diff 战力差（6格未满时直接返回候选装评分）
---@return integer|nil targetSlot1 最弱槽位(1..6)，有空位时为 nil
---@return table|nil targetCfg 最弱槽位装备配置
function Equipment.compareWithWeakestNative(p, entry)
    p = resolvePlayer(p)
    local candScore = Equipment.scoreEntry(entry)
    if p == nil or candScore <= 0 then
        return 0, nil, nil
    end
    local natives = Equipment.getNativeItems(p)
    if #natives < EquipConfig.nativeSlots then
        return candScore, nil, nil
    end
    local weakest = nil
    local weakScore = math.huge
    for i = 1, #natives do
        local hit = natives[i]
        if not (hit.entry and hit.entry.locked) then
            local sc = Equipment.scoreEntry(hit.entry)
            if sc < weakScore or (sc == weakScore and weakest ~= nil and hit.slot < weakest.slot) then
                weakScore = sc
                weakest = hit
            end
        end
    end
    if weakest == nil then
        for i = 1, #natives do
            local hit = natives[i]
            local sc = Equipment.scoreEntry(hit.entry)
            if sc < weakScore or (sc == weakScore and weakest ~= nil and hit.slot < weakest.slot) then
                weakScore = sc
                weakest = hit
            end
        end
    end
    if weakest == nil then
        return candScore, nil, nil
    end
    return candScore - weakScore, weakest.slot + 1, weakest.cfg
end

---读取英雄原生 6 格中的装备列表（只读，不补建实例/不 roll 随机）
---@param p player
---@return table[] { slot(0..5), item, cfg, entry }
function Equipment.getNativeItems(p)
    local list = {}
    if p == nil then
        return list
    end
    local pid = Bridge.Player.idOf(p)
    local data = _players[pid]
    local hero = data ~= nil and data.hero or nil
    if hero == nil or hero == 0 then
        return list
    end
    local size = Bridge.Item.inventorySize(hero)
    for pos = 0, size - 1 do
        local item = Bridge.Item.inSlot(hero, pos)
        local cfgId = item ~= nil and cfgIdOfItem(item) or nil
        local entry = item ~= nil and _entryByItem[item] or nil
        local cfg = cfgId ~= nil and EquipConfig.itemById[cfgId] or nil
        if cfg ~= nil and entry ~= nil then
            list[#list + 1] = { slot = pos, item = item, cfg = cfg, entry = entry }
        end
    end
    return list
end

---读取备用背包条目（只读；条目为装备实例表）
---@param p player
---@return table[]
function Equipment.getBagItems(p)
    if p == nil then
        return {}
    end
    local data = _players[Bridge.Player.idOf(p)]
    return data ~= nil and data.bag or {}
end

---备用背包容量
---@return integer
function Equipment.getBagCapacity()
    return EquipConfig.bagSize
end

---按原生格位读取装备信息（只读，不补建实例；供原生物品栏悬浮提示用）
---@param p player
---@param slot0 integer 0 基格位
---@return item|nil, table|nil, table|nil, string|nil
function Equipment.getNativeItemAtSlot(p, slot0)
    if p == nil then
        return nil, nil, nil, nil
    end
    local data = _players[Bridge.Player.idOf(p)]
    local hero = data ~= nil and data.hero or nil
    if hero == nil or hero == 0 then
        return nil, nil, nil, nil
    end
    slot0 = math.floor(tonumber(slot0) or 0)
    local item = Bridge.Item.inSlot(hero, slot0)
    if item == nil then
        return nil, nil, nil, nil
    end
    local cfgId = cfgIdOfItem(item)
    local cfg = cfgId ~= nil and EquipConfig.itemById[cfgId] or nil
    local entry = _entryByItem[item]
    return item, entry, cfg, cfgId
end

---统计吞噬丹数量（原生物品栏 + 备用背包虚拟计数）
---@param p player
---@return integer
function Equipment.getPillCount(p)
    if p == nil then
        return 0
    end
    local data = _players[Bridge.Player.idOf(p)]
    local count = data ~= nil and (data.pills or 0) or 0
    local hero = data ~= nil and data.hero or nil
    if hero == nil or hero == 0 then
        return count
    end
    local pillType = Bridge.Util.s2id(EquipConfig.devourPill.typeId)
    local size = Bridge.Item.inventorySize(hero)
    for pos = 0, size - 1 do
        local item = Bridge.Item.inSlot(hero, pos)
        if item ~= nil and Bridge.Item.typeId(item) == pillType then
            count = count + 1
        end
    end
    return count
end

---查找一个吞噬丹所在格
---@param hero unit
---@return integer|nil slot0
local function findPillSlot(hero)
    local pillType = Bridge.Util.s2id(EquipConfig.devourPill.typeId)
    local size = Bridge.Item.inventorySize(hero)
    for pos = 0, size - 1 do
        local item = Bridge.Item.inSlot(hero, pos)
        if item ~= nil and Bridge.Item.typeId(item) == pillType then
            return pos
        end
    end
    return nil
end

---消耗一颗吞噬丹（优先物品栏实体丹，其次备用背包虚拟计数）
---@param hero unit
---@return boolean
local function consumePill(hero)
    local pillSlot = findPillSlot(hero)
    if pillSlot ~= nil then
        local pill = Bridge.Item.removeFromSlot(hero, pillSlot)
        if pill ~= nil then
            Bridge.Item.destroy(pill)
        end
        return true
    end
    local pid = _pidByHero[hero]
    local data = pid ~= nil and _players[pid] or nil
    if data ~= nil and (data.pills or 0) > 0 then
        data.pills = data.pills - 1
        return true
    end
    return false
end

---按槽位读取原生装备（slot1 为 UI 的 1..6）
---@param p player
---@param slot1 integer|string
---@return item|nil, table|nil, table|nil, integer|nil
local function getNativeItemAt(p, slot1)
    if p == nil then
        return nil, nil, nil, nil
    end
    local data = _players[Bridge.Player.idOf(p)]
    local hero = data ~= nil and data.hero or nil
    if hero == nil or hero == 0 or not Bridge.Unit.isAlive(hero) then
        return nil, nil, nil, nil
    end
    local slot0 = (tonumber(slot1) or 0) - 1
    if slot0 < 0 or slot0 >= Bridge.Item.inventorySize(hero) then
        return nil, nil, nil, nil
    end
    local item = Bridge.Item.inSlot(hero, slot0)
    local cfgId = item ~= nil and cfgIdOfItem(item) or nil
    local entry = item ~= nil and _entryByItem[item] or nil
    local cfg = cfgId ~= nil and EquipConfig.itemById[cfgId] or nil
    if cfg == nil or entry == nil then
        return nil, nil, nil, nil
    end
    return item, entry, cfg, slot0
end

---从英雄物品栏移除并销毁指定物品
---@param hero unit
---@param item item
---@return boolean
local function removeItemFromHero(hero, item)
    local size = Bridge.Item.inventorySize(hero)
    for pos = 0, size - 1 do
        if Bridge.Item.inSlot(hero, pos) == item then
            Bridge.Item.removeFromSlot(hero, pos)
            Bridge.Item.destroy(item)
            _entryByItem[item] = nil
            return true
        end
    end
    return false
end

---向玩家发放原生装备；掉落命中个人自动熔炼阈值时直接转为强化石；
---否则优先进原生 6 格，满格进备用背包，备用背包也满才掉在地面
---@param p player
---@param cfgId string
---@param dropX number|nil
---@param dropY number|nil
---@param opts table|nil { mythic:boolean|nil, fromDrop:boolean|nil, star:integer|nil, forceBag:boolean|nil }
---@return table|nil entry
---@return item|nil item 进入原生物品栏时返回句柄；进入备用背包/掉落/自动熔炼时为 nil
function Equipment.acquireNative(p, cfgId, dropX, dropY, opts)
    if p == nil or Defense.state.isGameOver then
        return nil, nil
    end
    local cfg = EquipConfig.itemById[cfgId]
    local pid = Bridge.Player.idOf(p)
    local data = _players[pid]
    local hero = data ~= nil and data.hero or nil
    if cfg == nil or cfg.itemTypeId == nil or hero == nil or hero == 0 then
        return nil, nil
    end
    local isMythic = opts ~= nil and opts.mythic == true
    local fromDrop = opts ~= nil and opts.fromDrop == true

    -- 自动熔炼：仅对掉落生效（商店购买/合成产物永不自动熔炼），且绝不熔炼暗金装
    local autoR = data.autoSalvageRarity or 0
    if fromDrop and not isMythic and autoR > 0 and (cfg.rarity or 1) <= autoR then
        local value = EquipConfig.salvageValueByRarity[cfg.rarity or 1] or 1
        data.forgeStones = (data.forgeStones or 0) + value
        EventBus.emit("ON_EQUIP_CHANGED", pid, "autoSalvage", nil, nil)
        Bridge.Player.msg(p, Bridge.Util.colorText("f5c451",
            string.format("[自动熔炼] %s -> +%d 强化石（当前 %d）", cfg.name, value, data.forgeStones)), 3)
        return nil, nil
    end

    local typeInt = Bridge.Util.s2id(cfg.itemTypeId)
    local entry = createEntryInstance(cfgId, cfg, opts)
    if opts ~= nil and type(opts.star) == "number" and opts.star > 0 then
        entry.star = math.min(EquipConfig.maxStar, math.floor(opts.star))
    end

    -- 1. 优先放入英雄原生 6 格（除非显式 forceBag）
    local forceBag = opts ~= nil and opts.forceBag == true
    if not forceBag then
        local item = Bridge.Item.addById(hero, typeInt)
        if item ~= nil then
            _entryByItem[item] = entry
            _nativeSig[pid] = nil
            Equipment.applyHeroStats(pid)
            return entry, item
        end
    end

    -- 2. 装备栏已满（或 forceBag）：进入备用背包（纯 Lua 状态，可随时穿戴/替换/养成）
    if #data.bag < EquipConfig.bagSize then
        data.bag[#data.bag + 1] = entry
        EventBus.emit("ON_EQUIP_CHANGED", pid, "backup", nil, entry)
        local diff, weakSlot = Equipment.compareWithWeakestNative(p, entry)
        local extra = (diff > 0 and weakSlot ~= nil)
            and string.format("（比第 %d 格高 +%d 战力，按 F3 装备中心一键替换）", weakSlot, diff)
            or "（按 F3 或 -pet 打开装备中心查看）"
        Bridge.Player.msg(p, Bridge.Util.colorText(entryRarity(entry) >= 4 and "ffd166" or "ff9933",
            string.format("装备栏已满，%s 已放入备用背包%s", coloredName(cfg, true), extra)), 5)
        return entry, nil
    end

    -- 3. 备用背包也满：掉落在英雄脚下，避免装备丢失
    local hx, hy = Bridge.Unit.getXY(hero)
    local item = Bridge.Item.createAt(typeInt, dropX or hx, dropY or hy)
    if item == nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "装备栏与备用背包已满，装备发放失败。"), 4)
        return nil, nil
    end
    _entryByItem[item] = entry
    if fromDrop then
        _groundFromDrop[item] = true
    end
    Bridge.Player.msg(p, Bridge.Util.colorText("ff9933",
        string.format("装备栏与备用背包已满，%s 掉落在英雄脚下。", cfg.name)), 5)
    return entry, item
end

---判断英雄原生物品栏是否已满
---@param hero unit|nil
---@return boolean
local function isNativeInventoryFull(hero)
    if hero == nil or hero == 0 then
        return false
    end
    local size = Bridge.Item.inventorySize(hero)
    if size <= 0 then
        return false
    end
    for pos = 0, size - 1 do
        if Bridge.Item.inSlot(hero, pos) == nil then
            return false
        end
    end
    return true
end

---主动拾取一件地面装备：6 格未满入 6 格，6 格已满直接收入备用背包（完整保留星级/词条/暗金，掉落可触发自动熔炼）
---@param p player
---@param item item
---@param opts table|nil { silent:boolean|nil, fromDrop:boolean|nil }
---@return string|boolean "native"|"bag"|"salvaged"|false
function Equipment.pickupGroundItem(p, item, opts)
    if p == nil or item == nil or item == 0 or Defense.state.isGameOver then
        return false
    end
    local silent = opts ~= nil and opts.silent == true
    local pid = Bridge.Player.idOf(p)
    local data = getData(p)
    local hero = data.hero
    if hero == nil or hero == 0 or not Bridge.Unit.isAlive(hero) then
        if not silent then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "英雄存活时才能拾取装备。"), 4)
        end
        return false
    end
    if type(Bridge.Item.isAlive) == "function" and not Bridge.Item.isAlive(item) then
        return false
    end
    if type(Bridge.Item.isOwned) == "function" and Bridge.Item.isOwned(item) then
        return false
    end
    local cfgId = cfgIdOfItem(item)
    local cfg = cfgId ~= nil and EquipConfig.itemById[cfgId] or nil
    if cfg == nil or cfg.itemTypeId == nil then
        return false
    end

    local entry = _entryByItem[item]
    if entry == nil then
        entry = createEntryInstance(cfgId, cfg)
    end
    local fromDrop = (_groundFromDrop[item] == true) or (opts ~= nil and opts.fromDrop == true)

    -- 1. 掉落物命中自动熔炼阈值（暗金绝不自动熔炼）
    local autoR = data.autoSalvageRarity or 0
    if fromDrop and entry.mythic == nil and autoR > 0 and (cfg.rarity or 1) <= autoR then
        local value = EquipConfig.salvageValueByRarity[cfg.rarity or 1] or 1
        data.forgeStones = (data.forgeStones or 0) + value
        _entryByItem[item] = nil
        _groundFromDrop[item] = nil
        Bridge.Item.destroy(item)
        EventBus.emit("ON_EQUIP_CHANGED", pid, "autoSalvage", nil, nil)
        if not silent then
            Bridge.Player.msg(p, Bridge.Util.colorText("f5c451",
                string.format("[自动熔炼] 拾取 %s -> +%d 强化石（当前 %d）", cfg.name, value, data.forgeStones)), 3)
        end
        return "salvaged"
    end

    -- 2. 原生 6 格有空位时直接放进英雄物品栏
    if not isNativeInventoryFull(hero) then
        local added = Bridge.Item.addById(hero, Bridge.Util.s2id(cfg.itemTypeId))
        if added ~= nil then
            _entryByItem[item] = nil
            _groundFromDrop[item] = nil
            Bridge.Item.destroy(item)
            _entryByItem[added] = entry
            _nativeSig[pid] = nil
            Equipment.applyHeroStats(pid)
            EventBus.emit("ON_EQUIP_CHANGED", pid, "pickupNative", nil, entry)
            if not silent then
                Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
                    string.format("已拾取 %s 进入英雄装备栏。", coloredName(cfg, true))), 4)
            end
            return "native"
        end
    end

    -- 3. 原生 6 格已满：直接收入备用背包，解决满格无法主动捡装合成的痛点
    if #data.bag < EquipConfig.bagSize then
        data.bag[#data.bag + 1] = entry
        _entryByItem[item] = nil
        _groundFromDrop[item] = nil
        Bridge.Item.destroy(item)
        EventBus.emit("ON_EQUIP_CHANGED", pid, "pickupBag", nil, entry)
        local hx, hy = Bridge.Unit.getXY(hero)
        Bridge.Effect.timed(VFX_DROP, hx, hy, 0.9, 0.85)
        if not silent then
            Bridge.Player.msg(p, Bridge.Util.colorText("38bdf8",
                string.format("装备栏已满，已拾取 %s 收入备用背包（%d/%d），按 F3 查看或跨栏合成。",
                    coloredName(cfg, true), #data.bag, EquipConfig.bagSize)), 4)
        end
        return "bag"
    end

    -- 4. 原生 6 格与 20 格备用背包均已满：保留在地面不销毁
    if not silent then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933",
            string.format("装备栏与备用背包均已满（%d/%d），请按 F3 熔炼或合成后再拾取。",
                #data.bag, EquipConfig.bagSize)), 4)
    end
    return false
end

---一键拾取英雄周边指定范围内的全部地面装备（确定性按 handleId 顺序收入 6 格/备用背包）
---@param p player
---@param radius number|nil 拾取半径（地图距离，默认 1200）
---@param opts { silentEmpty:boolean|nil }|nil
---@return integer 实际拾取件数
function Equipment.lootNearbyGroundItems(p, radius, opts)
    if p == nil or Defense.state.isGameOver then
        return 0
    end
    local silentEmpty = opts ~= nil and opts.silentEmpty == true
    local data = getData(p)
    local hero = data.hero
    if hero == nil or hero == 0 or not Bridge.Unit.isAlive(hero) then
        if not silentEmpty then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "英雄存活时才能拾取地面装备。"), 4)
        end
        return 0
    end
    if type(Bridge.Item.enumInRange) ~= "function" then
        return 0
    end
    local hx, hy = Bridge.Unit.getXY(hero)
    local items = Bridge.Item.enumInRange(hx, hy, radius or 1200, function(it)
        return cfgIdOfItem(it) ~= nil
    end)
    if #items == 0 then
        if not silentEmpty then
            Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "附近没有可拾取的地面装备。"), 3)
        end
        return 0
    end
    local nNative, nBag, nSalv = 0, 0, 0
    local stoppedFull = false
    for i = 1, #items do
        local res = Equipment.pickupGroundItem(p, items[i], { silent = true })
        if res == "native" then
            nNative = nNative + 1
        elseif res == "bag" then
            nBag = nBag + 1
        elseif res == "salvaged" then
            nSalv = nSalv + 1
        else
            stoppedFull = true
            break
        end
    end
    local total = nNative + nBag + nSalv
    if total > 0 then
        local parts = {}
        if nNative > 0 then parts[#parts + 1] = nNative .. " 件入装备栏" end
        if nBag > 0 then parts[#parts + 1] = nBag .. " 件入备用背包" end
        if nSalv > 0 then parts[#parts + 1] = nSalv .. " 件自动熔炼" end
        local tail = stoppedFull and "（背包已满，剩余保留在地面）" or ""
        Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
            string.format("已%s拾取 %d 件地面装备（%s）%s",
                silentEmpty and "自动" or "一键", total, table.concat(parts, " / "), tail)), 4)
    elseif stoppedFull and not silentEmpty then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "装备栏与备用背包均已满，无法拾取更多装备。"), 4)
    end
    return total
end

---开关玩家个人自动吸装（UX10；1.5s 周期静默吸附英雄 650 码地面装备）
---@param p player
---@param enabled boolean|nil 缺省则切换开关
---@return boolean
function Equipment.setAutoLoot(p, enabled)
    p = resolvePlayer(p)
    if p == nil then
        return false
    end
    local data = getData(p)
    if enabled == nil then
        data.autoLoot = not (data.autoLoot == true)
    else
        data.autoLoot = enabled == true
    end
    EventBus.emit("ON_EQUIP_CHANGED", Bridge.Player.idOf(p), "autoLoot", nil, nil)
    Bridge.Player.msg(p, Bridge.Util.colorText("38bdf8",
        "自动吸装已" .. (data.autoLoot and "开启（自动收集英雄 650 码内地面装备）" or "关闭") .. "。"), 4)
    return data.autoLoot
end

---查询玩家是否开启自动吸装
---@param p player|nil
---@return boolean
function Equipment.getAutoLoot(p)
    p = resolvePlayer(p)
    if p == nil then
        return false
    end
    local data = _players[Bridge.Player.idOf(p)]
    return data ~= nil and data.autoLoot == true or false
end

---读取备用背包单件的提升与套装角标提示（UX11；纯只读）
---@param p player|nil
---@param bagIdx integer
---@return { isUpgrade:boolean, delta:integer, setHint:boolean, setName:string|nil }
function Equipment.getBagItemHint(p, bagIdx)
    p = resolvePlayer(p)
    local out = { isUpgrade = false, delta = 0, setHint = false, setName = nil }
    if p == nil then
        return out
    end
    local data = _players[Bridge.Player.idOf(p)]
    local entry = data ~= nil and data.bag[bagIdx] or nil
    if entry == nil then
        return out
    end
    local diff, targetSlot1 = Equipment.compareWithWeakestNative(p, entry)
    if targetSlot1 == nil then
        out.isUpgrade = true
        out.delta = diff
    else
        local _, weakEntry = Equipment.getNativeItemAtSlot(p, targetSlot1 - 1)
        if not (weakEntry and weakEntry.locked) and diff > 0 then
            out.isUpgrade = true
            out.delta = diff
        else
            out.delta = diff
        end
    end

    local cid = entryId(entry)
    local setDef = (cid ~= nil and EquipConfig.setByItemId ~= nil) and EquipConfig.setByItemId[cid] or nil
    if setDef ~= nil then
        local owned = false
        local natives = Equipment.getNativeItems(p)
        for i = 1, #natives do
            if entryId(natives[i].entry) == cid then
                owned = true
                break
            end
        end
        if not owned then
            local col = data.collection or {}
            for i = 1, #col do
                if entryId(col[i]) == cid then
                    owned = true
                    break
                end
            end
        end
        if not owned then
            out.setHint = true
            out.setName = setDef.name or setDef.id
        end
    end
    return out
end

---一键智能换装：将备用背包中更高评分的未锁定装备穿入空位或替换未锁定最弱格（UX11）
---@param p player
---@return boolean, integer swappedCount
function Equipment.autoEquipBest(p)
    if p == nil or Defense.state.isGameOver then
        return false, 0
    end
    local data = getData(p)
    if data.hero == nil or not Bridge.Unit.isAlive(data.hero) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "英雄存活时才能一键换装。"), 4)
        return false, 0
    end
    local swapped = 0
    for _ = 1, EquipConfig.nativeSlots do
        local bestIdx, bestScore, bestTargetSlot1 = nil, 0, nil
        for bi = 1, #data.bag do
            local entry = data.bag[bi]
            if type(entry) == "table" and not entry.locked then
                local sc = Equipment.scoreEntry(entry)
                local natives = Equipment.getNativeItems(p)
                if #natives < EquipConfig.nativeSlots then
                    if sc > bestScore then
                        bestIdx, bestScore, bestTargetSlot1 = bi, sc, nil
                    end
                else
                    local diff, slot1 = Equipment.compareWithWeakestNative(p, entry)
                    if slot1 ~= nil then
                        local _, weakEntry = Equipment.getNativeItemAtSlot(p, slot1 - 1)
                        if not (weakEntry and weakEntry.locked) and diff > 0 and sc > bestScore then
                            bestIdx, bestScore, bestTargetSlot1 = bi, sc, slot1
                        end
                    end
                end
            end
        end
        if bestIdx == nil then
            break
        end
        if Equipment.swapBagWithNative(p, bestIdx, bestTargetSlot1) then
            swapped = swapped + 1
        else
            break
        end
    end
    if swapped == 0 then
        Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "身上装备已是最优配置，或空位/未锁定格无可提升装备。"), 4)
    end
    return swapped > 0, swapped
end

---将备用背包中未锁定装备赠予指定在线队友（UX14）
---@param p player
---@param bagIdx integer
---@param targetPid integer
---@return boolean
function Equipment.giftFromBag(p, bagIdx, targetPid)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local pid = Bridge.Player.idOf(p)
    targetPid = math.floor(tonumber(targetPid) or -1)
    if targetPid < 0 or targetPid == pid then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "请选择其他在线队友作为赠予对象。"), 4)
        return false
    end
    local targetPlayer = nil
    Bridge.Player.forEachUser(function(u, uid)
        if uid == targetPid then
            targetPlayer = u
        end
    end)
    if targetPlayer == nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "目标队友不在线。"), 4)
        return false
    end
    local data = getData(p)
    local idx = math.floor(tonumber(bagIdx) or 0)
    local entry = data.bag[idx]
    if entry == nil or type(entry) ~= "table" then
        return false
    end
    if entry.locked then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "已锁定的装备不能赠予队友，请先解锁。"), 4)
        return false
    end
    local targetData = getData(targetPlayer)
    if #targetData.bag >= EquipConfig.bagSize then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933",
            string.format("%s 的备用背包已满，无法接收赠礼。", playerName(targetPlayer))), 4)
        return false
    end
    clearPendingIfMatch(data, entry)
    table.remove(data.bag, idx)
    targetData.bag[#targetData.bag + 1] = entry
    EventBus.emit("ON_EQUIP_CHANGED", pid, "giftOut", entry, nil)
    EventBus.emit("ON_EQUIP_CHANGED", targetPid, "giftIn", nil, entry)
    local cfg = EquipConfig.itemById[entryId(entry)]
    Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
        string.format("已将 %s 赠予队友 %s。", coloredName(cfg, true), playerName(targetPlayer))), 5)
    Bridge.Player.msg(targetPlayer, Bridge.Util.colorText("ffd166",
        string.format("队友 %s 赠予你 %s（已放入备用背包）！", playerName(p), coloredName(cfg, true))), 6)
    return true
end

---把备用背包中的装备取到英雄原生装备栏（需有空位）
---@param p player
---@param bagIdx integer 1 基背包序号
---@return boolean
function Equipment.takeOutFromBag(p, bagIdx)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local pid = Bridge.Player.idOf(p)
    local data = getData(p)
    local idx = math.floor(tonumber(bagIdx) or 0)
    local entry = data.bag[idx]
    local cfg = entry ~= nil and EquipConfig.itemById[entryId(entry)] or nil
    local hero = data.hero
    if entry == nil or cfg == nil or cfg.itemTypeId == nil then
        return false
    end
    if hero == nil or not Bridge.Unit.isAlive(hero) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "英雄存活时才能穿戴装备。"), 4)
        return false
    end
    local item = Bridge.Item.addById(hero, Bridge.Util.s2id(cfg.itemTypeId))
    if item == nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "装备栏已满，可使用「穿戴/替换」直接互换或先存一件回背包。"), 4)
        return false
    end
    table.remove(data.bag, idx)
    _entryByItem[item] = entry
    _nativeSig[pid] = nil
    Equipment.applyHeroStats(pid)
    EventBus.emit("ON_EQUIP_CHANGED", pid, "takeOut", nil, entry)
    local hx, hy = Bridge.Unit.getXY(hero)
    Bridge.Effect.timed(VFX_DROP, hx, hy, 0.9, 0.85)
    Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
        string.format("已穿戴 %s 到英雄装备栏。", coloredName(cfg, true))), 4)
    return true
end

---把英雄原生 6 格中的装备一键存回备用背包（保留星级/词条/暗金/锁定）
---@param p player
---@param slot1 integer|string 1..6
---@return boolean
function Equipment.storeToBag(p, slot1)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local item, entry, cfg = getNativeItemAt(p, slot1)
    if item == nil or type(entry) ~= "table" then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "该格没有可存入备用背包的装备。"), 4)
        return false
    end
    local data = getData(p)
    if #data.bag >= EquipConfig.bagSize then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "备用背包已满，请先熔炼或合成腾出空间。"), 4)
        return false
    end
    if not removeItemFromHero(data.hero, item) then
        return false
    end
    data.bag[#data.bag + 1] = entry
    local pid = Bridge.Player.idOf(p)
    _nativeSig[pid] = nil
    Equipment.applyHeroStats(pid)
    EventBus.emit("ON_EQUIP_CHANGED", pid, "storeToBag", entry, nil)
    Bridge.Player.msg(p, Bridge.Util.colorText("38bdf8",
        string.format("已将 %s 存入备用背包。", coloredName(cfg, true))), 4)
    return true
end

---一键穿戴/替换：原生 6 格有空位直接穿戴；满格时与指定槽位或评分最低的未锁定槽位互换
---@param p player
---@param bagIdx integer 1 基背包序号
---@param targetSlot1 integer|nil 可选目标槽位 (1..6)
---@return boolean
function Equipment.swapBagWithNative(p, bagIdx, targetSlot1)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local pid = Bridge.Player.idOf(p)
    local data = getData(p)
    local hero = data.hero
    local idx = math.floor(tonumber(bagIdx) or 0)
    local entry = data.bag[idx]
    local cfg = entry ~= nil and EquipConfig.itemById[entryId(entry)] or nil
    if entry == nil or cfg == nil or cfg.itemTypeId == nil then
        return false
    end
    if hero == nil or not Bridge.Unit.isAlive(hero) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "英雄存活时才能替换装备。"), 4)
        return false
    end

    -- 1. 尝试直接放进空位
    local directItem = Bridge.Item.addById(hero, Bridge.Util.s2id(cfg.itemTypeId))
    if directItem ~= nil then
        table.remove(data.bag, idx)
        _entryByItem[directItem] = entry
        _nativeSig[pid] = nil
        Equipment.applyHeroStats(pid)
        EventBus.emit("ON_EQUIP_CHANGED", pid, "takeOut", nil, entry)
        local hx, hy = Bridge.Unit.getXY(hero)
        Bridge.Effect.timed(VFX_DROP, hx, hy, 0.9, 0.85)
        Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
            string.format("已穿戴 %s。", coloredName(cfg, true))), 4)
        return true
    end

    -- 2. 6 格已满：找目标原生槽位（指定或评分最低且未锁定）
    local oldItem, oldEntry, oldCfg
    if targetSlot1 ~= nil then
        oldItem, oldEntry, oldCfg = getNativeItemAt(p, targetSlot1)
        if oldItem == nil or oldEntry == nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "目标装备格无效。"), 4)
            return false
        end
        if oldEntry.locked then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "目标装备已锁定，无法替换。"), 4)
            return false
        end
    else
        local natives = Equipment.getNativeItems(p)
        local weakest = nil
        local weakScore = math.huge
        for i = 1, #natives do
            local hit = natives[i]
            if not (hit.entry and hit.entry.locked) then
                local sc = Equipment.scoreEntry(hit.entry)
                if sc < weakScore or (sc == weakScore and weakest ~= nil and hit.slot < weakest.slot) then
                    weakScore = sc
                    weakest = hit
                end
            end
        end
        if weakest == nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "英雄 6 格装备已全部锁定，请先解锁或手动存入背包。"), 4)
            return false
        end
        oldItem, oldEntry, oldCfg = weakest.item, weakest.entry, weakest.cfg
    end

    -- 先移除被换下的原生物品，再塞入新物品（保留双方完整实例属性）
    if not removeItemFromHero(hero, oldItem) then
        return false
    end
    local newItem = Bridge.Item.addById(hero, Bridge.Util.s2id(cfg.itemTypeId))
    if newItem == nil then
        -- 极端回退：把旧物品放回英雄身上，不丢装备
        local restore = Bridge.Item.addById(hero, Bridge.Util.s2id(oldCfg.itemTypeId))
        if restore ~= nil then
            _entryByItem[restore] = oldEntry
        end
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "替换装备失败，已还原原装备。"), 4)
        return false
    end
    _entryByItem[newItem] = entry
    data.bag[idx] = oldEntry
    _nativeSig[pid] = nil
    Equipment.applyHeroStats(pid)
    EventBus.emit("ON_EQUIP_CHANGED", pid, "swap", oldEntry, entry)
    local hx, hy = Bridge.Unit.getXY(hero)
    Bridge.Effect.timed(VFX_DROP, hx, hy, 0.9, 0.85)
    Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
        string.format("已换上 %s，原装备 [%s] 已放回备用背包。",
            coloredName(cfg, true), oldCfg ~= nil and oldCfg.name or "装备")), 4)
    return true
end

---出售英雄原生 6 格中的装备（返还 40% 金币 + 50% 升星强化石；尊重锁定）
---@param p player
---@param slot1 integer|string
---@return boolean
function Equipment.sellNative(p, slot1)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local item, entry, cfg = getNativeItemAt(p, slot1)
    if item == nil or type(entry) ~= "table" or cfg == nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "该格没有可出售的装备。"), 4)
        return false
    end
    if entry.locked then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "该装备已锁定，请先解锁再出售。"), 4)
        return false
    end
    local pid = Bridge.Player.idOf(p)
    local data = getData(p)
    clearPendingIfMatch(data, entry)
    if not removeItemFromHero(data.hero, item) then
        return false
    end
    local gold = math.floor((cfg.price or 0) * EquipConfig.sellRatio)
    local refundStones = starRefundStones(entry)
    Bridge.Player.addGold(p, gold)
    if refundStones > 0 then
        data.forgeStones = (data.forgeStones or 0) + refundStones
    end
    _nativeSig[pid] = nil
    Equipment.applyHeroStats(pid)
    EventBus.emit("ON_EQUIP_CHANGED", pid, "sellNative", entry, nil)
    local extra = refundStones > 0 and string.format(" + 返还 %d 强化石", refundStones) or ""
    Bridge.Player.msg(p, Bridge.Util.colorText("ffdd44",
        string.format("出售 [%s] 获得 %d 金币%s。", cfg.name, gold, extra)), 4)
    return true
end

---整理备用背包（确定性排序：锁定置前 -> 品阶降序 -> 单件评分降序 -> 目录 ID -> uid）
---@param p player
---@return boolean
function Equipment.sortBag(p)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local data = getData(p)
    table.sort(data.bag, function(a, b)
        local la = (type(a) == "table" and a.locked == true) and 1 or 0
        local lb = (type(b) == "table" and b.locked == true) and 1 or 0
        if la ~= lb then
            return la > lb
        end
        local ra, rb = entryRarity(a), entryRarity(b)
        if ra ~= rb then
            return ra > rb
        end
        local sa, sb = Equipment.scoreEntry(a), Equipment.scoreEntry(b)
        if sa ~= sb then
            return sa > sb
        end
        local ia, ib = tostring(entryId(a) or ""), tostring(entryId(b) or "")
        if ia ~= ib then
            return ia < ib
        end
        local ua = type(a) == "table" and tostring(a.uid or "") or ""
        local ub = type(b) == "table" and tostring(b.uid or "") or ""
        return ua < ub
    end)
    EventBus.emit("ON_EQUIP_CHANGED", Bridge.Player.idOf(p), "sortBag", nil, nil)
    Bridge.Player.msg(p, Bridge.Util.colorText("38bdf8", "备用背包已按锁定/品阶/战力整理完毕。"), 3)
    return true
end

---原生装备升星（使用玩家个人强化石）
---@param p player
---@param slot1 integer|string
---@return boolean
function Equipment.starUpItem(p, slot1)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local item, entry, cfg = getNativeItemAt(p, slot1)
    if item == nil or type(entry) ~= "table" then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "该格没有可升星的装备。"), 4)
        return false
    end
    if entry.star >= EquipConfig.maxStar then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "该装备已达最高 5 星！"), 4)
        return false
    end
    local data = getData(p)
    local cost = EquipConfig.starCost[entry.star + 1]
    if (data.forgeStones or 0) < cost then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666",
            string.format("强化石不足（升星需要 %d，当前 %d）。", cost, data.forgeStones or 0)), 4)
        return false
    end
    data.forgeStones = data.forgeStones - cost
    entry.star = entry.star + 1
    Equipment.applyHeroStats(Bridge.Player.idOf(p))
    EventBus.emit("ON_EQUIP_CHANGED", Bridge.Player.idOf(p), "native", entry, entry)
    local hx, hy = Bridge.Unit.getXY(data.hero)
    Bridge.Effect.burst([[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]], hx, hy)
    Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
        string.format("升星成功：%s -> +%d星（基础属性 +%d%%）",
            cfg.name, entry.star, entry.star * EquipConfig.starBonusPerStar)), 4)
    return true
end

---原生装备洗炼（使用玩家个人洗炼石，委托统一对比保留洗炼入口）
---@param p player
---@param slot1 integer|string
---@param opts table|nil
---@return boolean
function Equipment.reforgeItem(p, slot1, opts)
    local s = math.floor(tonumber(slot1) or 0)
    return Equipment.reforge(p, "n:" .. tostring(s), opts)
end

---原生装备熔炼（尊重锁定；返还品阶强化石 + 50% 升星强化石）
---@param p player
---@param slot1 integer|string
---@return boolean
function Equipment.salvageItem(p, slot1)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local item, entry, cfg = getNativeItemAt(p, slot1)
    if item == nil or type(entry) ~= "table" then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "该格没有可熔炼的装备。"), 4)
        return false
    end
    if entry.locked then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "该装备已锁定，请先解锁再熔炼。"), 4)
        return false
    end
    local value = salvageValue(entry)
    local pid = Bridge.Player.idOf(p)
    local data = getData(p)
    clearPendingIfMatch(data, entry)
    removeItemFromHero(data.hero, item)
    data.forgeStones = (data.forgeStones or 0) + value
    _nativeSig[pid] = nil
    Equipment.applyHeroStats(pid)
    EventBus.emit("ON_EQUIP_CHANGED", pid, "native", nil, nil)
    Bridge.Player.msg(p, Bridge.Util.colorText("f5c451",
        string.format("熔炼 [%s] 获得 %d 强化石（当前 %d）。", cfg.name, value, data.forgeStones)), 4)
    return true
end

---装备词条价值（自动合成时优先保留词条更好的装备）
---@param entry table
---@return integer
local function entryAffixValue(entry)
    local total = 0
    if entry ~= nil and entry.affixes ~= nil then
        for i = 1, #entry.affixes do
            total = total + (entry.affixes[i].val or 0)
        end
    end
    return total
end

---统计材料多数部位类别（3 件中有 ≥2 件同部位时返回该部位及最大同部位件数）
---@param picked table[]
---@return string|nil, integer
local function majoritySlotOf(picked)
    local counts = {}
    local slotsOrder = {}
    for i = 1, #picked do
        local s = picked[i].cfg ~= nil and picked[i].cfg.slot or nil
        if s ~= nil then
            if counts[s] == nil then
                counts[s] = 0
                slotsOrder[#slotsOrder + 1] = s
            end
            counts[s] = counts[s] + 1
        end
    end
    local bestSlot, bestCnt = nil, 0
    for i = 1, #slotsOrder do
        local s = slotsOrder[i]
        if counts[s] > bestCnt then
            bestSlot = s
            bestCnt = counts[s]
        end
    end
    if bestCnt >= 2 then
        return bestSlot, bestCnt
    end
    return nil, bestCnt
end

---汇总玩家当前已持有与已吞噬的装备 ID（用于合成智能防重）
---@param p player
---@return table<string, boolean>
local function collectOwnedItemIds(p)
    local owned = {}
    local natives = Equipment.getNativeItems(p)
    for i = 1, #natives do
        if natives[i].cfg ~= nil then
            owned[natives[i].cfg.id] = true
        end
    end
    local bag = Equipment.getBagItems(p)
    for i = 1, #bag do
        local id = entryId(bag[i])
        if id ~= nil then
            owned[id] = true
        end
    end
    local col = Equipment.getCollection(p)
    for i = 1, #col do
        local id = entryId(col[i])
        if id ~= nil then
            owned[id] = true
        end
    end
    return owned
end

---为三合一选择产出装备：兼顾同部位定向与高阶单部位防重复死循环
---@param p player
---@param picked table[]
---@param chosenRarity integer
---@param outputRarity integer
---@return table|nil cfg, string|nil usedPreferSlot
local function pickSynthOutput(p, picked, chosenRarity, outputRarity)
    local preferSlot, slotCount = majoritySlotOf(picked)
    local allPool = EquipConfig.getItemsByRarity(outputRarity)
    if #allPool == 0 then
        return nil, nil
    end
    local matched = preferSlot ~= nil and EquipConfig.getItemsByRarity(outputRarity, preferSlot) or {}
    local owned = collectOwnedItemIds(p)

    local usePrefer = preferSlot
    local candPool = allPool
    if preferSlot ~= nil and #matched > 0 then
        -- 传说→暗金单部位池只有 1 件（如 c4 永恒守誓铠甲），或 2+1 混合且唯一目标已持有时，自动放宽全池破除循环
        if chosenRarity >= 5 and #matched <= 1 then
            usePrefer = nil
        elseif slotCount == 2 and #matched == 1 and owned[matched[1].id] then
            usePrefer = nil
        else
            candPool = matched
        end
    else
        usePrefer = nil
    end

    -- 同池有多种产出时，优先抽取尚未持有的装备，避免连续重复同件
    if #candPool > 1 then
        local unowned = {}
        for i = 1, #candPool do
            if not owned[candPool[i].id] then
                unowned[#unowned + 1] = candPool[i]
            end
        end
        if #unowned > 0 then
            candPool = unowned
        end
    end
    return candPool[math.random(#candPool)], usePrefer
end

---跨栏可合成预览（供面板按钮显示，如 "普通→优秀"；只计未锁定、非暗金装备）
---@param p player|nil
---@param scope string|nil "any"|"native"|"bag"
---@return integer|nil sourceRarity
---@return integer|nil outputRarity
function Equipment.getSynthPreview(p, scope)
    p = resolvePlayer(p)
    if p == nil then
        return nil, nil
    end
    scope = scope or "any"
    local counts = {}
    if scope == "any" or scope == "native" then
        local natives = Equipment.getNativeItems(p)
        for i = 1, #natives do
            local e = natives[i].entry
            local r = natives[i].cfg.rarity or 1
            if not e.locked and e.mythic == nil and r < 6 then
                counts[r] = (counts[r] or 0) + 1
            end
        end
    end
    if scope == "any" or scope == "bag" then
        local bag = Equipment.getBagItems(p)
        for i = 1, #bag do
            local e = bag[i]
            local cfg = EquipConfig.itemById[entryId(e)]
            if cfg ~= nil and not (type(e) == "table" and (e.locked or e.mythic ~= nil)) then
                local r = cfg.rarity or 1
                if r < 6 then
                    counts[r] = (counts[r] or 0) + 1
                end
            end
        end
    end
    for r = 1, 5 do
        if (counts[r] or 0) >= EquipConfig.synthNeed then
            return r, r >= 5 and 6 or (r + 1)
        end
    end
    return nil, nil
end

---跨栏一键合成（英雄原生 6 格 + 备用背包合并搜集）：
---  * 跳过已锁定装备与暗金装备
---  * 优先消耗备用背包材料，再消耗原生 6 格材料；同来源优先低星/低词条
---  * 完整继承 3 件材料中的最高星级
---  * 3 件中 ≥2 件同类别时优先产出高一阶同类别装备
---@param p player
---@param targetRarity integer|nil 可选指定品阶（默认最低可合成品阶）
---@return boolean
function Equipment.synthesizeAny(p, targetRarity)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local pid = Bridge.Player.idOf(p)
    local data = getData(p)
    local hero = data.hero
    if hero == nil or hero == 0 or not Bridge.Unit.isAlive(hero) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "英雄存活时才能合成装备。"), 4)
        return false
    end

    local groups = {}
    -- 1. 备用背包候选（优先消耗）
    for i = 1, #data.bag do
        local entry = data.bag[i]
        local cfg = EquipConfig.itemById[entryId(entry)]
        if cfg ~= nil and not (type(entry) == "table" and (entry.locked or entry.mythic ~= nil)) then
            local r = cfg.rarity or 1
            if r < 6 then
                groups[r] = groups[r] or {}
                groups[r][#groups[r] + 1] = {
                    src = "bag",
                    idx = i,
                    order = i,
                    entry = entry,
                    cfg = cfg,
                }
            end
        end
    end
    -- 2. 原生 6 格候选
    local natives = Equipment.getNativeItems(p)
    for i = 1, #natives do
        local hit = natives[i]
        local r = hit.cfg.rarity or 1
        if not hit.entry.locked and hit.entry.mythic == nil and r < 6 then
            groups[r] = groups[r] or {}
            groups[r][#groups[r] + 1] = {
                src = "native",
                slot = hit.slot,
                item = hit.item,
                order = 100 + hit.slot,
                entry = hit.entry,
                cfg = hit.cfg,
            }
        end
    end

    local chosenRarity = nil
    if targetRarity ~= nil then
        local tr = math.floor(tonumber(targetRarity) or 0)
        if groups[tr] ~= nil and #groups[tr] >= EquipConfig.synthNeed then
            chosenRarity = tr
        end
    else
        for r = 1, 5 do
            if groups[r] ~= nil and #groups[r] >= EquipConfig.synthNeed then
                chosenRarity = r
                break
            end
        end
    end
    if chosenRarity == nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933",
            "英雄装备栏与备用背包中合计不足 3 件同品阶未锁定装备。"), 4)
        return false
    end

    local group = groups[chosenRarity]
    table.sort(group, function(a, b)
        local pa = a.src == "bag" and 0 or 1
        local pb = b.src == "bag" and 0 or 1
        if pa ~= pb then
            return pa < pb
        end
        local sa, sb = a.entry.star or 0, b.entry.star or 0
        if sa ~= sb then
            return sa < sb
        end
        local va, vb = entryAffixValue(a.entry), entryAffixValue(b.entry)
        if va ~= vb then
            return va < vb
        end
        return a.order < b.order
    end)

    local picked = {}
    local maxStar = 0
    local usedNative = false
    local bagIndices = {}
    for i = 1, EquipConfig.synthNeed do
        local itemRec = group[i]
        picked[#picked + 1] = itemRec
        if (itemRec.entry.star or 0) > maxStar then
            maxStar = itemRec.entry.star or 0
        end
        if itemRec.src == "native" then
            usedNative = true
        else
            bagIndices[#bagIndices + 1] = itemRec.idx
        end
    end

    local outputRarity = math.min(5, chosenRarity + 1)
    local newCfg, preferSlot = pickSynthOutput(p, picked, chosenRarity, outputRarity)
    if newCfg == nil then
        return false
    end

    -- 先移除背包材料（倒序索引防漂移），再移除原生材料
    table.sort(bagIndices, function(a, b) return a > b end)
    for i = 1, #bagIndices do
        clearPendingIfMatch(data, data.bag[bagIndices[i]])
        table.remove(data.bag, bagIndices[i])
    end
    for i = 1, #picked do
        if picked[i].src == "native" then
            clearPendingIfMatch(data, picked[i].entry)
            removeItemFromHero(hero, picked[i].item)
        end
    end

    local hx, hy = Bridge.Unit.getXY(hero)
    local hasNativeFree = #Equipment.getNativeItems(p) < EquipConfig.nativeSlots
    local newEntry = Equipment.acquireNative(p, newCfg.id, hx, hy, {
        mythic = chosenRarity >= 5,
        star = maxStar,
        forceBag = (not usedNative) and (not hasNativeFree),
    })
    _nativeSig[pid] = nil
    Equipment.applyHeroStats(pid)
    EventBus.emit("ON_EQUIP_CHANGED", pid, "synthesizeAny", nil, newEntry)
    Bridge.Effect.timed(VFX_DROP, hx, hy, 0.9, 0.85)

    local starNote = maxStar > 0 and string.format("（继承 +%d 星）", maxStar) or ""
    local slotNote = preferSlot ~= nil and string.format("［定向·%s］", EquipConfig.slotNames[preferSlot] or preferSlot) or ""
    Bridge.Player.broadcast(Bridge.Util.colorText("66ff66",
        string.format("【合成】%s 将 3 件 %s 合成为 %s%s%s！",
            playerName(p),
            EquipConfig.rarities[chosenRarity] ~= nil and EquipConfig.rarities[chosenRarity].name or "装备",
            newCfg.name, starNote, slotNote)), 6)
    return newEntry ~= nil
end

---连续跨栏 3 合 1（直到材料不足 3 件，上限 30 次；UX9）
---@param p player
---@return integer synthesizedCount
function Equipment.synthesizeAll(p)
    if p == nil or Defense.state.isGameOver then
        return 0
    end
    local count = 0
    for _ = 1, 30 do
        if Equipment.synthesizeAny(p) then
            count = count + 1
        else
            break
        end
    end
    if count > 0 then
        Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
            string.format("连续合成完成，本次共合成 %d 次！", count)), 5)
    end
    return count
end

---三合一合成：支持指定原生槽位 "1,2,3" 或走跨栏智能合成（兼容旧入口）
---@param p player
---@param slotsCsv string|nil 可选 "1,2,3"（UI 槽位 1..6）
---@return boolean
function Equipment.synthesize(p, slotsCsv)
    if slotsCsv == nil or tostring(slotsCsv) == "" then
        return Equipment.synthesizeAny(p)
    end
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local pid = Bridge.Player.idOf(p)
    local data = getData(p)
    local hero = data.hero
    if hero == nil or hero == 0 or not Bridge.Unit.isAlive(hero) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "英雄存活时才能合成装备。"), 4)
        return false
    end

    local picked = {}
    for num in string.gmatch(tostring(slotsCsv), "%d+") do
        local slot1 = tonumber(num)
        local item, entry, cfg = getNativeItemAt(p, slot1)
        if item ~= nil and entry ~= nil and cfg ~= nil then
            if entry.locked then
                Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "所选装备包含已锁定条目，无法合成。"), 4)
                return false
            end
            if entry.mythic ~= nil then
                Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "暗金装备无法继续合成。"), 4)
                return false
            end
            picked[#picked + 1] = { item = item, entry = entry, cfg = cfg, slot = slot1 - 1 }
        end
    end
    if #picked ~= EquipConfig.synthNeed then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "请选择 3 件同品阶装备。"), 4)
        return false
    end
    local sourceRarity = picked[1].cfg.rarity
    local maxStar = picked[1].entry.star or 0
    for i = 2, #picked do
        if picked[i].cfg.rarity ~= sourceRarity then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "3 件装备必须是同一品阶。"), 4)
            return false
        end
        if (picked[i].entry.star or 0) > maxStar then
            maxStar = picked[i].entry.star or 0
        end
    end
    if sourceRarity >= 6 then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "暗金装备无法继续合成。"), 4)
        return false
    end
    local outputRarity = math.min(5, sourceRarity + 1)
    local newCfg = pickSynthOutput(p, picked, sourceRarity, outputRarity)
    if newCfg == nil then
        return false
    end
    for i = 1, #picked do
        removeItemFromHero(hero, picked[i].item)
    end
    local hx, hy = Bridge.Unit.getXY(hero)
    local newEntry = Equipment.acquireNative(p, newCfg.id, hx, hy, { mythic = sourceRarity >= 5, star = maxStar })
    _nativeSig[pid] = nil
    Equipment.applyHeroStats(pid)
    Bridge.Effect.timed(VFX_DROP, hx, hy, 0.9, 0.85)
    Bridge.Player.broadcast(Bridge.Util.colorText("66ff66",
        string.format("【合成】%s 将 3 件 %s 合成为 %s！",
            playerName(p), EquipConfig.rarities[sourceRarity] ~= nil and EquipConfig.rarities[sourceRarity].name or "装备",
            newCfg.name)), 6)
    return newEntry ~= nil
end

---备用背包一键合成（转发至跨栏合成，优先消耗备用背包材料、继承星级与定向类别）
---@param p player
---@return boolean
function Equipment.synthesizeBackup(p)
    return Equipment.synthesizeAny(p)
end

---吞噬装备：消耗 1 颗吞噬丹 + 1 件未锁定原生装备，永久获得其属性与技能
---@param p player
---@param slot1 integer|string
---@return boolean
function Equipment.devour(p, slot1)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local item, entry, cfg = getNativeItemAt(p, slot1)
    if item == nil or type(entry) ~= "table" then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "请选择一件要吞噬的装备。"), 4)
        return false
    end
    if entry.locked then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "该装备已锁定，请先解锁再吞噬。"), 4)
        return false
    end
    local data = getData(p)
    local hero = data.hero
    if Equipment.getPillCount(p) <= 0 then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "需要吞噬丹（装备商城购买）。"), 4)
        return false
    end

    -- 先移除装备，再消耗吞噬丹（兼容实体丹和虚拟计数）
    clearPendingIfMatch(data, entry)
    if not removeItemFromHero(hero, item) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "吞噬失败：装备已不在物品栏。"), 4)
        return false
    end
    consumePill(hero)

    local saved = copyEntry(entry)
    _devourSeq = _devourSeq + 1
    saved.devourSeq = _devourSeq
    data.collection = data.collection or {}
    data.collection[#data.collection + 1] = saved
    _nativeSig[Bridge.Player.idOf(p)] = nil
    Equipment.applyHeroStats(Bridge.Player.idOf(p))
    EventBus.emit("ON_EQUIP_CHANGED", Bridge.Player.idOf(p), "devour", saved, nil)

    local hx, hy = Bridge.Unit.getXY(hero)
    Bridge.Effect.burst([[Abilities\Spells\Undead\RaiseSkeletonWarrior\RaiseSkeletonWarrior.mdx]], hx, hy)
    Bridge.Player.broadcast(Bridge.Util.colorText("c084fc",
        string.format("【吞噬】%s 永久吞噬了 %s，属性与技能已收入图鉴！", playerName(p), cfg.name)), 6)
    return true
end

---吞噬备用背包中的装备：消耗 1 颗吞噬丹，永久获得其属性与技能
---@param p player
---@param bagIdx integer 1 基备用背包序号
---@return boolean
function Equipment.devourFromBag(p, bagIdx)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local data = getData(p)
    local hero = data.hero
    local idx = math.floor(tonumber(bagIdx) or 0)
    local entry = data.bag[idx]
    local cfg = entry ~= nil and EquipConfig.itemById[entryId(entry)] or nil
    if entry == nil or cfg == nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "请选择一件要吞噬的备用背包装备。"), 4)
        return false
    end
    if type(entry) == "table" and entry.locked then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "该装备已锁定，请先解锁再吞噬。"), 4)
        return false
    end
    if Equipment.getPillCount(p) <= 0 then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "需要吞噬丹（装备商城购买）。"), 4)
        return false
    end
    clearPendingIfMatch(data, entry)
    table.remove(data.bag, idx)
    consumePill(hero)

    local saved = copyEntry(entry)
    _devourSeq = _devourSeq + 1
    saved.devourSeq = _devourSeq
    data.collection = data.collection or {}
    data.collection[#data.collection + 1] = saved
    Equipment.applyHeroStats(Bridge.Player.idOf(p))
    EventBus.emit("ON_EQUIP_CHANGED", Bridge.Player.idOf(p), "devourBag", saved, nil)

    local hx, hy = Bridge.Unit.getXY(hero)
    Bridge.Effect.burst([[Abilities\Spells\Undead\RaiseSkeletonWarrior\RaiseSkeletonWarrior.mdx]], hx, hy)
    Bridge.Player.broadcast(Bridge.Util.colorText("c084fc",
        string.format("【吞噬】%s 永久吞噬了 %s，属性与技能已收入图鉴！", playerName(p), cfg.name)), 6)
    return true
end

---读取吞噬收藏（只读）
---@param p player
---@return table[]
function Equipment.getCollection(p)
    if p == nil then
        return {}
    end
    local data = _players[Bridge.Player.idOf(p)]
    return data ~= nil and (data.collection or {}) or {}
end

---读取吞噬收藏的累计属性
---@param p player
---@return table
function Equipment.getCollectionStats(p)
    local total = {}
    for i = 1, #STAT_KEYS do
        total[STAT_KEYS[i]] = 0
    end
    local list = Equipment.getCollection(p)
    for i = 1, #list do
        local cfg = EquipConfig.itemById[list[i].cfg]
        addEntryStats(total, cfg, list[i])
    end
    return total
end

---查询玩家当前购买吞噬丹的价格（3000 + 500 × (已吞噬数 + 已持有虚拟丹数)）
---@param p player|nil
---@return integer
function Equipment.getDevourPillPrice(p)
    local pillCfg = EquipConfig.devourPill or {}
    local base = pillCfg.price or 3000
    local step = pillCfg.priceStep or 500
    p = resolvePlayer(p)
    if p == nil then
        return base
    end
    local data = _players[Bridge.Player.idOf(p)]
    if data == nil then
        return base
    end
    local used = #(data.collection or {}) + (data.pills or 0)
    return base + used * step
end

---购买吞噬丹（纯虚拟计数，永不占用英雄原生 6 格装备栏）
---@param p player
---@return boolean
function Equipment.buyDevourPill(p)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local data = getData(p)
    local hero = data.hero
    if hero == nil or not Bridge.Unit.isAlive(hero) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "英雄存活时才能购买吞噬丹！"), 4)
        return false
    end
    local price = Equipment.getDevourPillPrice(p)
    if not Bridge.Player.spendGold(p, price) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666",
            string.format("金币不足（吞噬丹需要 %d 金币）。", price)), 4)
        return false
    end
    data.pills = (data.pills or 0) + 1
    local nextPrice = Equipment.getDevourPillPrice(p)
    EventBus.emit("ON_EQUIP_CHANGED", Bridge.Player.idOf(p), "buyPill", nil, nil)
    Bridge.Player.msg(p, Bridge.Util.colorText("c084fc",
        string.format("购买吞噬丹成功（-%d 金币，当前共 %d 颗，下颗 %d 金币）；按 F3 装备中心即可吞噬装备。",
            price, Equipment.getPillCount(p), nextPrice)), 5)
    return true
end

---同步上下文对账：补建原生物品实例，检测 6 格变化后重算属性
---@param pid integer
function Equipment.reconcileNative(pid)
    local data = _players[pid]
    if data == nil or data.hero == nil or data.hero == 0 then
        return
    end
    local hero = data.hero
    local parts = {}
    local size = Bridge.Item.inventorySize(hero)
    for pos = 0, size - 1 do
        local item = Bridge.Item.inSlot(hero, pos)
        local typeInt = item ~= nil and Bridge.Item.typeId(item) or 0
        local cfgId = item ~= nil and cfgIdOfItem(item) or nil
        if cfgId ~= nil then
            ensureEntry(item, cfgId)
        end
        parts[#parts + 1] = tostring(pos) .. ":" .. tostring(typeInt)
    end
    local sig = table.concat(parts, "|")
    if _nativeSig[pid] ~= sig then
        _nativeSig[pid] = sig
        Equipment.applyHeroStats(pid)
    end
end

---兜底对账全部玩家（0.5s 同步计时器，同时推进满 6 格走近自动拾取队列）
function Equipment.reconcileAll()
    if Defense.state.isGameOver then
        return false
    end
    _reconcileTick = _reconcileTick + 1
    local pids = {}
    for pid in Bridge.Util.safePairs(_players) do
        pids[#pids + 1] = pid
    end
    table.sort(pids)
    for i = 1, #pids do
        local pid = pids[i]
        Equipment.reconcileNative(pid)
        local pending = _pendingGroundPickup[pid]
        if pending ~= nil then
            local data = _players[pid]
            local hero = data ~= nil and data.hero or nil
            local it = pending.item
            if hero == nil or not Bridge.Unit.isAlive(hero)
                or it == nil or it == 0
                or (type(Bridge.Item.isAlive) == "function" and not Bridge.Item.isAlive(it))
                or (type(Bridge.Item.isOwned) == "function" and Bridge.Item.isOwned(it))
                or _reconcileTick > (pending.expireTick or 0) then
                _pendingGroundPickup[pid] = nil
            elseif type(Bridge.Item.getXY) == "function" then
                local hx, hy = Bridge.Unit.getXY(hero)
                local ix, iy = Bridge.Item.getXY(it)
                local dx, dy = ix - hx, iy - hy
                if dx * dx + dy * dy <= 320 * 320 then
                    _pendingGroundPickup[pid] = nil
                    Equipment.pickupGroundItem(data.player, it)
                end
            end
        end
    end
    return true
end

---获取装备宠物 NPC
---@return unit|nil
function Equipment.getPetUnit()
    return _petUnit
end

---判断单位是否为装备宠物
---@param u unit
---@return boolean
function Equipment.isPetUnit(u)
    return u ~= nil and u ~= 0 and _petUnit ~= nil and u == _petUnit
end

---出售备用背包指定格装备（尊重锁定；返还 40% 金币 + 50% 升星强化石）
---@param p player
---@param bagIdx integer
---@return boolean 是否成功
function Equipment.sellFromBag(p, bagIdx)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local data = getData(p)
    local idx = math.floor(tonumber(bagIdx) or 0)
    local entry = data.bag[idx]
    local itemId = entryId(entry)
    local cfg = itemId ~= nil and EquipConfig.itemById[itemId] or nil
    if cfg == nil then
        return false
    end
    if type(entry) == "table" and entry.locked then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "该装备已锁定，请先解锁再出售。"), 4)
        return false
    end
    clearPendingIfMatch(data, entry)
    table.remove(data.bag, idx)
    local gold = math.floor(cfg.price * EquipConfig.sellRatio)
    local refundStones = starRefundStones(entry)
    Bridge.Player.addGold(p, gold)
    if refundStones > 0 then
        data.forgeStones = (data.forgeStones or 0) + refundStones
    end
    EventBus.emit("ON_EQUIP_CHANGED", Bridge.Player.idOf(p), "sell", entry, nil)
    local extra = refundStones > 0 and string.format(" + 返还 %d 强化石", refundStones) or ""
    Bridge.Player.msg(p, Bridge.Util.colorText("ffdd44",
        string.format("出售 %s，获得 %d 金币%s。", cfg.name, gold, extra)), 4)
    return true
end

---商店购买装备（金币校验后入包）
---@param p player
---@param itemId string
---@return boolean
function Equipment.buyFromShop(p, itemId)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local cfg = EquipConfig.itemById[itemId]
    if cfg == nil then
        return false
    end
    if not Bridge.Player.spendGold(p, cfg.price) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", string.format("金币不足（需要 %d 金币）。", cfg.price)), 4)
        return false
    end
    local finalEntry = Equipment.acquireNative(p, itemId)
    if finalEntry == nil then
        Bridge.Player.addGold(p, cfg.price)
        return false
    end
    local hero = getData(p).hero
    if hero ~= nil and Bridge.Unit.isAlive(hero) then
        local hx, hy = Bridge.Unit.getXY(hero)
        Bridge.Effect.floatText("-" .. cfg.price .. "G", hx, hy, { r = 255, g = 200, b = 60 })
    end
    Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
        string.format("购买 %s 成功（装备栏满时自动放入备用背包）。", coloredName(cfg, true))), 4)
    return true
end

---按掉落类型 roll 装备ID列表
---概率判定全部使用整数形式 math.random(a, b)（无参浮点形式 math.random() 在部分引擎实现有偏差，
---曾导致掉落门槛 0.8% 被大量放行），语义在所有 Lua 实现下一致
---@param kind string normal/elite/boss/finalboss/enemyhero
---@return string[]|nil
local function rollDropIds(kind)
    local rule = EquipConfig.dropRules[kind]
    if rule == nil then
        return nil
    end
    local dropBonus = 0
    local okSc, EnemyScaling = pcall(require, "modules.enemy_scaling")
    if okSc and type(EnemyScaling) == "table" and type(EnemyScaling.getDifficultyConfig) == "function" then
        local dc = EnemyScaling.getDifficultyConfig()
        dropBonus = (dc ~= nil and dc.dropBonus) or 0
    end
    local effectiveChance = math.min(1.0, (rule.chance or 1) * (1 + dropBonus / 100))
    -- chance 以万分之一为粒度判定（0.005 → 50/10000）
    if math.random(1, 10000) > effectiveChance * 10000 then
        return nil
    end
    local ids = {}
    for _ = 1, (rule.rolls or 1) do
        local tiers = rule.tiers
        local weights = {}
        local totalWeight = 0
        for i = 1, #tiers do
            local rTier = tiers[i][1]
            local w = tiers[i][2]
            if dropBonus > 0 and rTier >= 4 then
                w = math.floor(w * (1 + dropBonus / 100) + 0.5)
            end
            weights[i] = w
            totalWeight = totalWeight + w
        end
        -- 品阶权重均为整数，直接整数判定
        local r = math.random(1, totalWeight)
        local acc = 0
        local rarity = tiers[#tiers][1]
        for i = 1, #tiers do
            acc = acc + weights[i]
            if r <= acc then
                rarity = tiers[i][1]
                break
            end
        end
        local pool = EquipConfig.getItemsByRarity(rarity)
        if #pool > 0 then
            ids[#ids + 1] = { id = pool[math.random(#pool)].id, rarity = rarity }
        end
    end
    return ids
end

---击杀掉落入口（waves/enemy_base/events 在单位死亡时调用）
---@param killerUnit unit|nil 击杀者（可为空，掉落随机分配给在线玩家）
---@param _dyingUnit unit|nil 死亡单位（用于特效定位）
---@param kind string normal/elite/boss/finalboss/enemyhero
function Equipment.dropFromKill(killerUnit, _dyingUnit, kind)
    if Defense.state.isGameOver then
        return
    end

    local p = nil
    if killerUnit ~= nil then
        local owner = Bridge.Player.owner(killerUnit)
        if owner ~= nil and Bridge.Player.isUser(owner) then
            p = owner
        end
    end
    if p == nil then
        -- 击杀者非玩家（箭塔/AI）时随机分配给一名在线玩家
        local users = Bridge.Player.activeUsers()
        if #users > 0 then
            p = users[math.random(#users)]
        end
    end
    if p == nil then
        return
    end

    local picks = rollDropIds(kind)
    if picks == nil then
        return
    end
    local dropX, dropY = nil, nil
    if _dyingUnit ~= nil then
        dropX, dropY = Bridge.Unit.getXY(_dyingUnit)
    end
    for i = 1, #picks do
        local pick = picks[i]
        local cfg = EquipConfig.itemById[pick.id]
        local finalEntry = Equipment.acquireNative(p, pick.id, dropX, dropY, {
            mythic = pick.rarity >= 6,
            fromDrop = true,
        })
        if finalEntry ~= nil then
            -- 暗金（rarity 6）：绑定随机暗金特效并全服播报
            if pick.rarity >= 6 and finalEntry.mythic ~= nil then
                local mythicDef = EquipConfig.mythicEffects[finalEntry.mythic]
                Bridge.Player.broadcast(Bridge.Util.colorText("ff4d4d",
                    string.format("【暗金降临】%s 获得 [暗金·%s]%s！%s",
                        playerName(p),
                        mythicDef ~= nil and mythicDef.name or "?",
                        cfg ~= nil and cfg.name or "?",
                        mythicDef ~= nil and mythicDef.desc or "")), 9)
            end
            if cfg ~= nil and cfg.rarity >= 4 then
                local dx, dy = dropX or 0, dropY or 0
                Bridge.Effect.timed(VFX_DROP, dx, dy, 2.6, 1.0, { core = true })
                Bridge.Player.broadcast(Bridge.Util.colorText("ffaa00",
                    string.format("【稀有掉落】%s 获得 %s！", playerName(p), coloredName(cfg, true))), 7)
            elseif cfg ~= nil and cfg.rarity == 3 then
                Bridge.Player.msg(p, Bridge.Util.colorText("66ccff",
                    string.format("获得 %s（按 F3 装备中心可升星/跨栏3合1）", coloredName(cfg, true))), 5)
            end
        end
    end
end

---构建装备属性描述（一行，用于商店列表）
---@param cfg table
---@return string
function Equipment.buildStatDesc(cfg)
    local s = cfg.stats or {}
    local parts = {}
    if s.dmg then parts[#parts + 1] = "攻击+" .. s.dmg end
    if s.hp then parts[#parts + 1] = "生命+" .. s.hp end
    if s.armor then parts[#parts + 1] = "护甲+" .. s.armor end
    if s.spd then parts[#parts + 1] = "移速+" .. s.spd end
    if s.str then parts[#parts + 1] = "力量+" .. s.str end
    if s.agi then parts[#parts + 1] = "敏捷+" .. s.agi end
    if s.int then parts[#parts + 1] = "智力+" .. s.int end
    if s.crit then parts[#parts + 1] = "物暴+" .. s.crit .. "%" end
    if s.critDmg then parts[#parts + 1] = "物暴伤+" .. s.critDmg .. "%" end
    if s.spellCrit then parts[#parts + 1] = "法暴+" .. s.spellCrit .. "%" end
    if s.spellCritDmg then parts[#parts + 1] = "法暴伤+" .. s.spellCritDmg .. "%" end
    if s.spellAmp then parts[#parts + 1] = "技能增伤+" .. s.spellAmp .. "%" end
    if s.cdr then parts[#parts + 1] = "冷却-" .. s.cdr .. "%" end
    if s.leech then parts[#parts + 1] = "吸血+" .. s.leech .. "%" end
    if s.thorn then parts[#parts + 1] = "反伤+" .. s.thorn end
    if s.cleave then parts[#parts + 1] = "顺劈+" .. s.cleave .. "%" end
    if (s.split or 0) > 0 then parts[#parts + 1] = "分裂箭+" .. s.split end
    if cfg.enchant then
        local elNames = { fire = "火", frost = "冰", water = "水", thunder = "雷", light = "光" }
        local elName = elNames[cfg.enchant] or cfg.enchant
        parts[#parts + 1] = "|cffff8844附魔:" .. elName .. "|r(攻击附加" .. elName .. "元素)"
    end
    if s.regen then parts[#parts + 1] = "回复+" .. s.regen .. "/秒" end
    if cfg.up then
        parts[#parts + 1] = "同品阶×3随机合成"
    end
    return table.concat(parts, "  ")
end

---构建装备悬浮提示（标题 + 多行正文；条目可为实例表或目录 ID）
---模板：星级/锁定标题 / 战力 / 基础属性 / 随机词条 / 套装共鸣 / 暗金特效 / 熔炼与出售价值
---@param item table|string 实例条目或装备目录 ID
---@param extraHint string|nil 附加操作提示
---@param ownerPlayer player|nil 可选所属玩家（用于展示套装实时激活件数）
---@return string title, string body
function Equipment.buildTooltip(item, extraHint, ownerPlayer)
    local itemId = entryId(item)
    local entry = type(item) == "table" and item or nil
    local cfg = EquipConfig.itemById[itemId]
    if cfg == nil then
        return "", ""
    end
    local rarity = entryRarity(item)
    local rarityDef = EquipConfig.rarities[rarity] or EquipConfig.rarities[1]
    local lockTag = (entry ~= nil and entry.locked) and "|cffffd166[锁]|r " or ""
    local starText = (entry ~= nil and (entry.star or 0) > 0)
        and ("[+" .. entry.star .. "星] ") or ""
    local itemScore = Equipment.scoreEntry(entry or itemId)
    local title = lockTag
        .. Bridge.Util.colorText(rarityDef.color, starText .. "[" .. rarityDef.name .. "] " .. cfg.name)
        .. "  |cffaaaaaa" .. (EquipConfig.slotNames[cfg.slot] or "")
        .. " · 战力 " .. itemScore .. "|r"

    local lines = { Equipment.buildStatDesc(cfg) }
    if entry ~= nil and (entry.star or 0) > 0 then
        lines[#lines + 1] = "|cff66ff66升星加成 +" .. (entry.star * (EquipConfig.starBonusPerStar or 12)) .. "%|r"
    end
    if entry ~= nil and entry.affixes ~= nil and #entry.affixes > 0 then
        local affParts = {}
        for ai = 1, #entry.affixes do
            local aff = entry.affixes[ai]
            local def = nil
            for pi = 1, #EquipConfig.affixPool do
                if EquipConfig.affixPool[pi].key == aff.key then
                    def = EquipConfig.affixPool[pi]
                    break
                end
            end
            if def ~= nil then
                affParts[#affParts + 1] = "· " .. def.name .. " +" .. aff.val .. (def.pct and "%" or "")
            end
        end
        if #affParts > 0 then
            lines[#lines + 1] = "|cff88ddff" .. table.concat(affParts, "|n") .. "|r"
        end
    end
    local setDef = EquipConfig.setByItemId ~= nil and EquipConfig.setByItemId[cfg.id] or nil
    if setDef ~= nil then
        local activeMap = Equipment.getActiveSets(ownerPlayer)
        local curCnt = (activeMap[setDef.id] and activeMap[setDef.id].count) or 0
        local b2 = setDef.bonuses[2]
        local b3 = setDef.bonuses[3]
        lines[#lines + 1] = string.format("|cff%s[套装·%s %d/%d]|r |cff%s(2)%s|r  |cff%s(3)%s|r",
            setDef.color or "ffd166", setDef.name, curCnt, #setDef.items,
            curCnt >= 2 and "4ade80" or "94a3b8", b2 and b2.desc or "",
            curCnt >= 3 and "4ade80" or "94a3b8", b3 and b3.desc or "")
    end
    if entry ~= nil and entry.mythic ~= nil then
        local mythicDef = EquipConfig.mythicEffects[entry.mythic]
        if mythicDef ~= nil then
            lines[#lines + 1] = "|cffff4d4d[暗金特效] " .. mythicDef.name .. "|n" .. mythicDef.desc .. "|r"
        end
    end
    local sellGold = math.floor((cfg.price or 0) * EquipConfig.sellRatio)
    local refund = starRefundStones(entry)
    local refundText = refund > 0 and ("（含升星返还+" .. refund .. "石）") or ""
    lines[#lines + 1] = "|cffaaaaaa出售 " .. sellGold .. "G｜熔炼 " .. salvageValue(entry or itemId) .. " 强化石" .. refundText .. "|r"
    if rarity < 6 then
        lines[#lines + 1] = "|cff66ff66跨栏 3 件同品阶可一键合成（继承最高星级 · 同类别定向）|r"
    end
    if extraHint ~= nil and extraHint ~= "" then
        lines[#lines + 1] = extraHint
    end
    return title, table.concat(lines, "|n")
end

---获取商店上架的装备条目（shop_upgrade.lua 拼接商品列表用）
---@return table[]
function Equipment.getShopItems()
    local list = {}
    local tags = EquipConfig.shopRoleTags or {}
    for i = 1, #EquipConfig.items do
        local cfg = EquipConfig.items[i]
        if cfg.shop then
            list[#list + 1] = {
                equipId = cfg.id,
                name = cfg.name,
                price = cfg.price,
                icon = cfg.icon,
                roleTag = tags[cfg.id] or (EquipConfig.slotNames[cfg.slot] or ""),
                desc = Equipment.buildStatDesc(cfg),
            }
        end
    end
    return list
end

---刷新最高战力缓存与多面板第 6 行（即使禁用原生多面板也更新 Defense.state 供自绘战局卡读取）
local function refreshBoardScore()
    local bestScore, bestName, bestPid = 0, "-", nil
    for pid, data in Bridge.Util.safePairs(_players) do
        local score = Equipment.getScore(data.player)
        if score > bestScore or (score == bestScore and bestPid ~= nil and pid < bestPid) then
            bestScore = score
            bestName = playerName(data.player)
            bestPid = pid
        end
    end
    Defense.state.bestPowerScore = bestScore
    Defense.state.bestPowerName = bestName
    local board = Defense.state.board
    if board ~= nil and bestScore > 0 then
        board:setCell(6, 2, string.format("%d (%s)", bestScore, bestName))
    end
end

---每秒结算装备回复
local function regenTick()
    if Defense.state.isGameOver then
        return false
    end
    for pid in Bridge.Util.safePairs(_players) do
        local data = _players[pid]
        if data.hero ~= nil and Bridge.Unit.isAlive(data.hero) then
            local s = buildStats(pid)
            if s.regen > 0 then
                Bridge.Unit.heal(data.hero, s.regen)
            end
        end
    end
end

---系统内部伤害守卫：技能/暴击/顺劈/反伤等系统伤害结算期间加深计数，
---避免这些伤害再次进入落地伤害事件被判定为普攻（防循环与法术混入物理暴击）
---（统一伤害框架 Damage.fire 内部也会开守卫，计数器保证嵌套安全）
---@type integer
local _guardDepth = 0

---供 skills.lua / damage.lua 在系统伤害结算期间开启/关闭守卫
---@param flag boolean
function Equipment.markSystemDamage(flag)
    CombatNative.markSystemDamage(flag)
end

---伤害事件结算：物理暴击与吸血在伤害真正落地时判定
---（攻击事件在出手瞬间即触发，S 键停止可取消挥砍却仍触发事件，会被无限刷取；
---  伤害事件只有挥砍真正命中才产生，从机制上杜绝该漏洞）
---引擎普攻无法进入 Damage.fire，此处复用框架的同一套子计算（rollPhysicalCrit/applyLifesteal）
---经 Bridge.onUnitDamaged 派发：fn(damage, source, triggeredUnit)
local function onUnitDamaged(amount, source, target)
    if Defense.state.isGameOver or CombatNative.isSystemDamage() then
        return
    end
    local pid = source ~= nil and _pidByHero[source] or nil
    if pid == nil then
        return
    end
    amount = amount or 0
    if amount <= 0
        or not Bridge.Unit.isAlive(source)
        or not Bridge.Unit.isAlive(target)
        or not Bridge.Unit.isEnemy(target, Bridge.Player.owner(source)) then
        return
    end
    local s = buildStats(pid)

    -- 原生普攻命中事件：供“每 N 次命中”类被动计数（派生伤害不再重复计入）
    EventBus.emit("ON_HERO_ATTACK_HIT", {
        source = source,
        target = target,
        amount = amount,
        isNativeHit = true,
    })

    -- 普攻伤害数字：白色，上半圆随机方向漂浮渐隐
    local ax, ay = Bridge.Unit.getXY(target)
    local drift0 = math.rad(math.random(35, 145))
    Bridge.Effect.floatText(tostring(math.floor(amount)), ax, ay, {
        r = 255, g = 255, b = 255, size = 0.019,
        lifespan = 1.5, fadepoint = 0.75,
        vx = math.cos(drift0) * 0.03, vy = math.sin(drift0) * 0.03,
    })

    -- 武器附魔（元素反应）：普攻命中附着元素；异属性附着可触发融化/灵息加伤
    local enchant = Equipment.getWeaponEnchant(source)
    if enchant ~= nil then
        local mult = Elements.beforeDamage(target, enchant, source)
        if mult > 1 then
            Damage.fire {
                source = source, target = target,
                amount = amount * (mult - 1),
                type = Damage.TYPE_PHYSICAL, silent = true, fromNativeAttack = true,
            }
        end
        Elements.afterDamage(target, enchant)
    end

    -- 风暴之刃（暗金）：普攻 15% 概率连锁闪电（3 目标 60% 伤害）
    if Equipment.hasMythic(source, "storm_edge") and math.random(100) <= 15 then
        local txs, tys = Bridge.Unit.getXY(target)
        local chains = Damage.pickNearestEnemies(txs, tys, 400, 3, Bridge.Player.owner(source), target)
        for ci = 1, #chains do
            Damage.fire {
                source = source, target = chains[ci],
                amount = amount * 0.6,
                type = Damage.TYPE_MAGIC, silent = true, isSecondary = true,
            }
        end
        if #chains > 0 then
            Bridge.Effect.timed(EquipConfig.mythicEffects.storm_edge.vfx, txs, tys, 0.6, 1.0, { core = true })
        end
    end

    -- 吸血：按实际落地伤害结算（框架共享计算）
    Damage.applyLifesteal(source, amount, s)

    -- 物理暴击：红色大字 + 物理加伤（框架共享判定，经 Damage.fire 守卫结算）
    local totalHit = amount
    local triggered, critMult = Damage.rollPhysicalCrit(s)
    if triggered then
        local bonus = computeAttackPower(source) * critMult
        totalHit = totalHit + bonus
        Damage.fire {
            source = source, target = target,
            amount = bonus,
            type = Damage.TYPE_PHYSICAL, silent = true, fromNativeAttack = true,
        }
        local sx0, sy0 = Bridge.Unit.getXY(source)
        local critDeg = Bridge.Util.angleBetween(sx0, sy0, ax, ay)
        Bridge.Effect.timed(VFX_CRIT_HIT, ax, ay, 0.40, { scale = 0.72, yawDeg = critDeg }, { core = true })
        -- 物理暴击数字：红色
        local drift = math.rad(math.random(35, 145))
        Bridge.Effect.floatText(tostring(math.floor(bonus)), ax, ay, {
            r = 255, g = 70, b = 70, size = 0.024,
            lifespan = 1.5, fadepoint = 0.75,
            vx = math.cos(drift) * 0.036, vy = math.sin(drift) * 0.036,
        })
    end

    -- 顺劈（AOE）：普攻落地时对目标周围敌人溅射该比例的本次实际总伤（含暴击加伤），
    -- 无论主目标是否已被暴击击杀均以落点 (ax, ay) 结算，并播放定向定时斩击特效。
    if (s.cleave or 0) > 0 then
        local splash = totalHit * s.cleave / 100
        if splash >= 1 then
            local sourceOwner = Bridge.Player.owner(source)
            local targets = Bridge.Unit.enumInRange(ax, ay, EquipConfig.cleaveRadius, function(u)
                return u ~= target
                    and Bridge.Unit.isAlive(u)
                    and not Bridge.Unit.isStructure(u)
                    and Bridge.Unit.isEnemy(u, sourceOwner)
            end)
            table.sort(targets, function(a, b)
                return Bridge.Unit.handleId(a) < Bridge.Unit.handleId(b)
            end)
            for i = 1, #targets do
                Damage.fire {
                    source = source, target = targets[i],
                    amount = splash,
                    type = Damage.TYPE_PHYSICAL, silent = true, fromNativeAttack = true,
                }
            end
            if #targets > 0 then
                local sx2, sy2 = Bridge.Unit.getXY(source)
                local swingDeg = Bridge.Util.angleBetween(sx2, sy2, ax, ay)
                Bridge.Effect.timed(VFX_CLEAVE_HIT, sx2, sy2, 0.45,
                    { scale = 1.15, yawDeg = swingDeg }, { core = true })
                Bridge.Effect.floatText(string.format("顺劈 %d x%d", math.floor(splash), #targets), ax, ay,
                    { r = 255, g = 175, b = 65, size = 0.022, lifespan = 1.2, fadepoint = 0.6 })
            end
        end
    end

    -- 分裂箭（AOE）：远程普攻向目标周围最近的敌人各射一支（经统一伤害框架，确定性选目标）
    if (s.split or 0) > 0 then
        local splitDmg = totalHit * EquipConfig.splitRatio
        if splitDmg >= 1 then
            local sourceOwner = Bridge.Player.owner(source)
            local targets = Damage.pickNearestEnemies(ax, ay, EquipConfig.splitRadius,
                s.split, sourceOwner, target)
            local sx, sy = Bridge.Unit.getXY(source)
            for i = 1, #targets do
                -- 分裂箭视觉：从射手指向分裂目标的方向性刃光
                local px, py = Bridge.Unit.getXY(targets[i])
                local deg = Bridge.Util.angleBetween(sx, sy, px, py)
                Bridge.Effect.timed(VFX_SPLIT_ARROW, px, py, 0.45,
                    { scale = 0.9, yawDeg = deg }, { core = true })
                Damage.fire {
                    source = source, target = targets[i],
                    amount = splitDmg,
                    type = Damage.TYPE_PHYSICAL, silent = true, fromNativeAttack = true,
                }
            end
            if #targets > 0 then
                Bridge.Effect.floatText(string.format("分裂 %d x%d", math.floor(splitDmg), #targets), ax, ay,
                    { r = 170, g = 220, b = 255, size = 0.022, lifespan = 1.2, fadepoint = 0.6 })
            end
        end
    end
end

---玩家英雄受击事件（敌方原生普攻路径：同步派发 ON_HERO_ATTACK_DAMAGED 给护盾/反伤/死战与暗金特效）
onHeroDamaged = function(amount, source, target)
    if Defense.state.isGameOver or CombatNative.isSystemDamage() then
        return
    end
    local pid = target ~= nil and _pidByHero[target] or nil
    if pid == nil then
        return
    end
    amount = amount or 0
    if amount <= 0 or not Bridge.Unit.isAlive(target) then
        return
    end
    local ctx = {
        target = target,
        source = source,
        amount = amount,
        absorbed = 0,
        preventLethal = false,
        isNativeHit = true,
    }
    -- 圣光壁垒（原生受击致命格挡）
    if Equipment.hasMythic(target, "holy_aegis")
        and BuffManager.get(target, "mythic_aegis_gate") == nil
        and amount >= Bridge.Unit.getHp(target) then
        BuffManager.apply(target, { key = "mythic_aegis_gate", duration = 20 })
        ctx.preventLethal = true
        ctx.absorbed = amount
        local tx2, ty2 = Bridge.Unit.getXY(target)
        Bridge.Effect.timed(EquipConfig.mythicEffects.holy_aegis.vfx, tx2, ty2, 1.0, 1.4, { core = true })
        Bridge.Effect.floatText("圣光壁垒!", tx2, ty2, { r = 255, g = 240, b = 150, size = 0.03 })
    end
    -- 炎狱守心护盾吸收（原生受击）
    if not ctx.preventLethal then
        local shield = BuffManager.get(target, "mythic_flame_shield")
        if shield ~= nil and shield.data.remain > 0 then
            local absorb = math.min(shield.data.remain, amount)
            shield.data.remain = shield.data.remain - absorb
            ctx.absorbed = ctx.absorbed + absorb
            if shield.data.remain <= 0 then
                BuffManager.remove(target, "mythic_flame_shield")
            end
        end
    end
    EventBus.emit("ON_HERO_ATTACK_DAMAGED", ctx)
    -- 补偿护盾/减伤/免死吸收量（规避受伤事件前扣血与满血钳制）
    CombatNative.applyDamageAbsorption(target, amount, ctx.absorbed or 0, ctx.preventLethal)
end

---攻击事件结算：仅处理英雄被攻击时的反伤（敌方 AI 不会取消攻击，无刷取风险）
local function onUnitAttacked(attackedUnit, attackerUnit)
    if Defense.state.isGameOver then
        return
    end

    local defPid = attackedUnit ~= nil and _pidByHero[attackedUnit] or nil
    if defPid ~= nil
        and Bridge.Unit.isAlive(attackedUnit)
        and Bridge.Unit.isAlive(attackerUnit)
        and Bridge.Unit.isEnemy(attackerUnit, Bridge.Player.owner(attackedUnit)) then
        local s = buildStats(defPid)
        if s.thorn > 0 then
            Damage.fire {
                source = attackedUnit, target = attackerUnit,
                amount = s.thorn,
                type = Damage.TYPE_MAGIC, silent = true,
            }
            local ax, ay = Bridge.Unit.getXY(attackerUnit)
            Bridge.Effect.floatText(string.format("反伤 %d", math.floor(s.thorn)), ax, ay,
                { r = 200, g = 120, b = 255, size = 0.019 })
        end
    end
end

---把敌方单位注册进伤害事件监听（物理暴击/吸血的落地结算依赖此事件）
---waves / enemy_base / events 在生成怪物后调用（Bridge 侧按单位挂载触发器）
---@param u unit
function Equipment.watchUnit(u)
    if u ~= nil and u ~= 0 then
        Bridge.onUnitDamaged(u, onUnitDamaged)
    end
end

---初始化装备系统（事件、同步通道与定时器）
function Equipment.init()
    if _inited then
        return
    end
    _inited = true

    -- 物品类型 rawcode -> 装备目录 ID（原生 6 格读取用）
    _cfgIdByItemTypeInt = {}
    for i = 1, #EquipConfig.items do
        local cfg = EquipConfig.items[i]
        if cfg.itemTypeId ~= nil then
            _cfgIdByItemTypeInt[Bridge.Util.s2id(cfg.itemTypeId)] = cfg.id
        end
    end

    -- 装备宠物 NPC（中立被动、无敌、原地不动；选中后由 PetUI 打开面板）
    local petCfg = EquipConfig.petNpc
    if petCfg ~= nil and _petUnit == nil then
        local pet = Bridge.Unit.create(Bridge.Player.get(15), petCfg.typeId,
            petCfg.x, petCfg.y, 270)
        if pet ~= nil then
            Bridge.Unit.setInvulnerable(pet, true)
            Bridge.Unit.setMoveSpeed(pet, 0)
            _petUnit = pet
            Bridge.Player.pingMinimap(petCfg.x, petCfg.y, 4, 120, 220, 255)
            Bridge.Log.info("[Equipment] 装备宠物已创建于", petCfg.x, petCfg.y)
        else
            Bridge.Log.warn("[Equipment] 装备宠物创建失败:", petCfg.typeId)
        end
    end

    -- 拾取/丢弃后同步原生装备实例并重算属性
    local function onCarryChanged(unit)
        local pid = unit ~= nil and _pidByHero[unit] or nil
        if pid ~= nil then
            Equipment.reconcileNative(pid)
            Equipment.applyHeroStats(pid)
        end
    end
    Bridge.Event.onPickupItem(function(unit)
        onCarryChanged(unit)
    end)
    Bridge.Event.onDropItem(function(unit)
        onCarryChanged(unit)
    end)

    -- 满 6 格右键拾取地面装备：直接拦截目标物品指令收入备用背包（450 码内即捡，超距走近至 320 码自动收进）
    if type(Bridge.Event.onTargetOrder) == "function" then
        Bridge.Event.onTargetOrder(function(unit, _orderId, _targetUnit, targetItem)
            local pid = unit ~= nil and _pidByHero[unit] or nil
            if pid == nil or Defense.state.isGameOver then
                return
            end
            if targetItem == nil or targetItem == 0 then
                _pendingGroundPickup[pid] = nil
                return
            end
            if cfgIdOfItem(targetItem) == nil or not isNativeInventoryFull(unit) then
                return
            end
            local data = _players[pid]
            if data == nil or data.player == nil then
                return
            end
            local hx, hy = Bridge.Unit.getXY(unit)
            local ix, iy = hx, hy
            if type(Bridge.Item.getXY) == "function" then
                ix, iy = Bridge.Item.getXY(targetItem)
            end
            local dx, dy = ix - hx, iy - hy
            if dx * dx + dy * dy <= 450 * 450 then
                _pendingGroundPickup[pid] = nil
                Equipment.pickupGroundItem(data.player, targetItem)
            else
                _pendingGroundPickup[pid] = { item = targetItem, expireTick = _reconcileTick + 24 }
                if type(Bridge.Unit.orderPoint) == "function" then
                    Bridge.Unit.orderPoint(unit, "move", ix, iy)
                end
            end
        end)
    end

    -- 向统一伤害框架注入属性查询通道（暴击/吸血/攻击力估算共用一套计算）
    Damage.configure({ baseCritDamage = EquipConfig.baseCritDamage })
    Damage.bind(buildStats, Equipment.getHeroPid, computeAttackPower, Equipment.markSystemDamage)

    -- 冷却缩减（CDR）移交 core.cdr_manager 统一实现（含 ON_SPELL_CAST 事件派发）
    CdrManager.configure({
        skillCooldowns = Config.skillCooldowns,
        maxCdr = EquipConfig.maxCooldownReduction,
    })
    CdrManager.bind(buildStats, Equipment.getHeroPid)

    -- 源追踪属性池：注册前置装备刷新 + 单向应用器（外部直接调 AttrManager.recalc 也能自动同步装备）
    AttrManager.addPreRecalcHook(function(target)
        if type(target) == "number" and _players[target] ~= nil then
            refreshAttrSources(target)
        end
    end)
    AttrManager.setApplier(applyTotalToHero)

    Bridge.Event.onUnitAttacked(onUnitAttacked)
    Bridge.Event.onHeroLevelUp(function(hero)
        local pid = _pidByHero[hero]
        if pid ~= nil then
            -- 增量法自动吸收升级带来的原生成长
            Equipment.applyHeroStats(pid)
        end
    end)
    -- 圣炎灵盾等临时护甲技能移除后，重新断言装备护甲
    Bridge.Event.on("eq_armor_restore", function(hero)
        local pid = _pidByHero[hero]
        if pid ~= nil and _players[pid] ~= nil then
            StatApplier.applyArmor(hero, buildStats(pid).armor, EquipConfig.maxArmorBonus)
        end
    end)

    -- 伤害事件监听：仅注册敌方单位（见 watchUnit），物理暴击/吸血落地结算
    -- （触发器由 Bridge.onUnitDamaged 按单位挂载，无需全局预建）

    -- 装备中心 / 备用背包通用同步通道（路线 A）
    UiSync.register("eqSell", function(p, payload)
        Equipment.sellFromBag(p, tonumber(payload))
    end)
    UiSync.register("eqStarUp", function(p, payload)
        Equipment.starUp(p, tostring(payload or ""))
    end)
    UiSync.register("eqReforge", function(p, payload)
        Equipment.reforge(p, tostring(payload or ""))
    end)
    UiSync.register("eqReforgeConfirm", function(p, payload)
        Equipment.confirmReforge(p, payload == "1" or payload == "true")
    end)
    UiSync.register("eqStarUpMax", function(p, payload)
        Equipment.starUpMax(p, tostring(payload or ""))
    end)
    UiSync.register("eqSynthAll", function(p)
        Equipment.synthesizeAll(p)
    end)
    UiSync.register("eqAutoLoot", function(p, payload)
        if payload == nil or payload == "" then
            Equipment.setAutoLoot(p, nil)
        else
            Equipment.setAutoLoot(p, payload == "1" or payload == "true")
        end
    end)
    UiSync.register("eqSalvage", function(p, payload)
        Equipment.salvage(p, tostring(payload or ""))
    end)
    UiSync.register("eqSalvageAll", function(p, payload)
        Equipment.salvageAll(p, tonumber(payload) or 2)
    end)
    UiSync.register("eqAutoSalvage", function(p, payload)
        Equipment.setAutoSalvage(p, tonumber(payload) or 0)
    end)
    UiSync.register("eqLock", function(p, payload)
        Equipment.toggleLock(p, tostring(payload or ""))
    end)
    UiSync.register("eqSynthAny", function(p, payload)
        local r = payload ~= nil and payload ~= "" and tonumber(payload) or nil
        Equipment.synthesizeAny(p, r)
    end)

    -- 英雄原生 6 格动作
    UiSync.register("petStarUp", function(p, payload)
        Equipment.starUpItem(p, payload)
    end)
    UiSync.register("petReforge", function(p, payload)
        Equipment.reforgeItem(p, payload)
    end)
    UiSync.register("petSalvage", function(p, payload)
        Equipment.salvageItem(p, payload)
    end)
    UiSync.register("petSell", function(p, payload)
        Equipment.sellNative(p, payload)
    end)
    UiSync.register("petStoreToBag", function(p, payload)
        Equipment.storeToBag(p, payload)
    end)
    UiSync.register("petDevour", function(p, payload)
        Equipment.devour(p, payload)
    end)
    UiSync.register("petSynthesize", function(p, payload)
        Equipment.synthesize(p, payload)
    end)

    -- 备用背包动作（穿戴/替换 / 整理 / 跨栏合成 / 吞噬）
    UiSync.register("bagTakeOut", function(p, payload)
        Equipment.takeOutFromBag(p, tonumber(payload))
    end)
    UiSync.register("bagSwap", function(p, payload)
        local bagIdx, slot1 = string.match(tostring(payload or ""), "^(%d+):(%d+)$")
        if bagIdx ~= nil then
            Equipment.swapBagWithNative(p, tonumber(bagIdx), tonumber(slot1))
        else
            Equipment.swapBagWithNative(p, tonumber(payload))
        end
    end)
    UiSync.register("bagSort", function(p)
        Equipment.sortBag(p)
    end)
    UiSync.register("bagLootGround", function(p)
        Equipment.lootNearbyGroundItems(p, 1200)
    end)
    UiSync.register("bagAutoEquip", function(p)
        Equipment.autoEquipBest(p)
    end)
    UiSync.register("bagGift", function(p, payload)
        local bagIdx, targetPid = string.match(tostring(payload or ""), "^(%d+):(%d+)$")
        if bagIdx ~= nil and targetPid ~= nil then
            Equipment.giftFromBag(p, tonumber(bagIdx), tonumber(targetPid))
        end
    end)
    UiSync.register("bagSynthesize", function(p)
        Equipment.synthesizeBackup(p)
    end)
    UiSync.register("bagDevour", function(p, payload)
        Equipment.devourFromBag(p, tonumber(payload))
    end)

    -- ===== 暗金特效钩子（6 种；经事件总线触发，判定与伤害均在同步上下文）=====
    local mythicProcs = {
        thunder_icdTick = 0, -- 由 BuffManager 计时（tick 确定性），此处仅读取
    }
    EventBus.on("ON_DAMAGE_POST", function(ctx)
        -- 雷怒之触：暴击时 25% 召唤雷柱（0.8s 内置冷却，tick 计数）
        if Equipment.hasMythic(ctx.source, "thunder_touch")
            and (ctx.physCrit or (ctx.spellCritMult or 1) > 1)
            and math.random(100) <= 25 then
            if BuffManager.get(ctx.source, "mythic_tt_icd") == nil and not ctx.isSecondary then
                BuffManager.apply(ctx.source, { key = "mythic_tt_icd", duration = 0.8 })
                local tx, ty = Bridge.Unit.getXY(ctx.target)
                Bridge.Effect.timed(EquipConfig.mythicEffects.thunder_touch.vfx, tx, ty, 0.8, 1.2, { core = true })
                Damage.fire {
                    source = ctx.source, target = ctx.target,
                    amount = (ctx.finalAmount or 0) * 0.8,
                    type = Damage.TYPE_MAGIC, element = "thunder",
                    silent = true, isSecondary = true,
                }
            end
        end
        -- 霜寒回响：法术命中 20% 概率冰爆减速
        if Equipment.hasMythic(ctx.source, "frost_echo") and not ctx.isSecondary
            and ctx.damageType == Damage.TYPE_MAGIC and math.random(100) <= 20 then
            local Skills = require "modules.skills"
            local fx, fy = Bridge.Unit.getXY(ctx.target)
            Bridge.Effect.timed(EquipConfig.mythicEffects.frost_echo.vfx, fx, fy, 0.8, 1.0)
            Skills.applySlow(ctx.target, 0.30, 2.0)
        end
    end)

    EventBus.on("ON_UNIT_KILL", function(ctx)
        -- 血契：击杀回复 5% 最大生命
        if ctx.killer ~= nil and Equipment.hasMythic(ctx.killer, "blood_pact") then
            local heal = Bridge.Unit.getMaxHp(ctx.killer) * 0.05
            if heal >= 1 then
                Bridge.Unit.heal(ctx.killer, heal)
                local kx, ky = Bridge.Unit.getXY(ctx.killer)
                Bridge.Effect.onUnit(EquipConfig.mythicEffects.blood_pact.vfx, ctx.killer, "origin", 0.9)
                Bridge.Effect.floatText("+" .. math.floor(heal) .. " 血契", kx, ky,
                    { r = 255, g = 90, b = 90, size = 0.02 })
            end
        end
    end)

    -- 风暴之刃：普攻 15% 连锁闪电（普攻落地旁路在 onUnitDamaged 中触发，见下方挂点）
    -- 炎狱守心：低血触发护盾 + 护盾吸收（1s 检查 + PRE 吸收）
    Bridge.Timer.every(1.0, function()
        for pid, data in Bridge.Util.safePairs(_players) do
            local hero = data.hero
            if hero ~= nil and Bridge.Unit.isAlive(hero) and Equipment.hasMythic(hero, "flame_guard") then
                local shield = BuffManager.get(hero, "mythic_flame_shield")
                local gate = BuffManager.get(hero, "mythic_fg_gate")
                if shield == nil and gate == nil
                    and Bridge.Unit.getHp(hero) < Bridge.Unit.getMaxHp(hero) * 0.35 then
                    BuffManager.apply(hero, { key = "mythic_fg_gate", duration = 60 })
                    local remain = Bridge.Unit.getMaxHp(hero) * 0.08
                    BuffManager.apply(hero, {
                        key = "mythic_flame_shield", duration = 10,
                        data = { remain = remain },
                        onAttach = function(h)
                            Bridge.Effect.onUnit(EquipConfig.mythicEffects.flame_guard.vfx, h.target, "origin", 1.2)
                        end,
                    })
                end
            end
        end
    end)

    EventBus.on("ON_DAMAGE_PRE", function(ctx)
        -- 圣光壁垒：致命打击格挡（保留 1 点生命，20 秒一次；必须在 PRE 拦截才会阻断扣血）
        if Equipment.hasMythic(ctx.target, "holy_aegis")
            and BuffManager.get(ctx.target, "mythic_aegis_gate") == nil
            and Bridge.Unit.isAlive(ctx.target)
            and not ctx.isSecondary
            and (ctx.amount or 0) >= Bridge.Unit.getHp(ctx.target) then
            BuffManager.apply(ctx.target, { key = "mythic_aegis_gate", duration = 20 })
            ctx.cancel = true
            ctx.amount = 0
            Bridge.Unit.setHp(ctx.target, 1)
            local tx2, ty2 = Bridge.Unit.getXY(ctx.target)
            Bridge.Effect.timed(EquipConfig.mythicEffects.holy_aegis.vfx, tx2, ty2, 1.0, 1.4, { core = true })
            Bridge.Effect.floatText("圣光壁垒!", tx2, ty2, { r = 255, g = 240, b = 150, size = 0.03 })
            return
        end
        -- 炎狱守心护盾吸收
        local shield = BuffManager.get(ctx.target, "mythic_flame_shield")
        if shield ~= nil and not ctx.isSecondary then
            local remain = shield.data.remain - ctx.amount
            if remain >= 0 then
                shield.data.remain = remain
                ctx.cancel = true
                ctx.amount = 0
            else
                shield.data.remain = 0
                ctx.amount = -remain
                BuffManager.remove(ctx.target, "mythic_flame_shield")
            end
        end
    end)

    mythicProcs.thunder_icdTick = mythicProcs.thunder_icdTick -- 保持形状（无操作）

    Bridge.Timer.every(1.0, regenTick)
    Bridge.Timer.every(0.5, Equipment.reconcileAll)
    Bridge.Timer.every(2.0, refreshBoardScore)
    Bridge.Timer.every(1.5, function()
        if Defense.state.isGameOver then
            return false
        end
        Bridge.Player.forEachUser(function(u, pid)
            local data = _players[pid]
            if data ~= nil and data.autoLoot == true and data.hero ~= nil and Bridge.Unit.isAlive(data.hero) then
                Equipment.lootNearbyGroundItems(u, 650, { silentEmpty = true })
            end
        end)
    end)

    -- 英雄死亡或对局结束时立即清理武器附魔特效句柄（复活后由 onHeroRevived 重挂）
    Bridge.Event.onUnitDeath(function(dyingUnit)
        local pid = dyingUnit ~= nil and _pidByHero[dyingUnit] or nil
        if pid ~= nil and _enchantFx[pid] ~= nil then
            if _enchantFx[pid].handle ~= nil then
                Bridge.Effect.destroy(_enchantFx[pid].handle)
            end
            _enchantFx[pid] = nil
        end
    end)
    Match.onFinish(function()
        local pids = {}
        for pid in Bridge.Util.safePairs(_enchantFx) do
            pids[#pids + 1] = pid
        end
        table.sort(pids)
        for i = 1, #pids do
            local rec = _enchantFx[pids[i]]
            if rec ~= nil and rec.handle ~= nil then
                Bridge.Effect.destroy(rec.handle)
            end
            _enchantFx[pids[i]] = nil
        end
    end)

    Bridge.Log.info("[Equipment] 装备系统初始化完成，目录装备数:", #EquipConfig.items)
end

return Equipment
