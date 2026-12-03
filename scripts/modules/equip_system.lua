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

---@class GameEquipment
local Equipment = {}

local VFX_CRIT_HIT = [[Abilities\Spells\Other\Incinerate\FireLordDeathExplode.mdx]]
local VFX_CLEAVE_HIT = [[Abilities\Spells\Orc\WarStomp\WarStompCaster.mdx]]
local VFX_SPLIT_ARROW = [[Abilities\Spells\Orc\Shockwave\ShockwaveMissile.mdx]]
local VFX_DROP = [[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]]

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
---@type table<integer, string> 物品类型整数 ID -> 装备目录 ID
local _cfgIdByItemTypeInt = {}
---@type table<integer, string> pid -> 原生 6 格签名（变化时重算属性）
local _nativeSig = {}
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
        data = { player = p, hero = nil, bag = {}, equipped = {}, collection = {} }
        _players[pid] = data
    end
    return data
end

-- ===== 装备实例（星级 / 随机词条 / 暗金特效）=====
-- 背包与穿戴位条目升级为实例表 { uid, cfg, star, affixes, mythic }；旧版字符串由 entryId 兼容读取
local _uidSeq = 0

---创建装备实例
---@param cfgId string 装备目录 ID
---@return table
local function newInstance(cfgId)
    _uidSeq = _uidSeq + 1
    return { uid = "eq_" .. _uidSeq, cfg = cfgId, star = 0, affixes = nil, mythic = nil }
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
    local affixes = {}
    for i = 1, math.min(count, #bag) do
        local def = bag[i]
        local val = def.min + math.random(0, math.floor(def.max - def.min))
        affixes[i] = { key = def.key, val = val }
    end
    return affixes
end

---熔炼价值：品阶 → 强化石
---@param entry table|string
---@return integer
local function salvageValue(entry)
    local rarity = entryRarity(entry)
    return EquipConfig.salvageValueByRarity[rarity] or 1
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

---读取条目熔炼价值（面板展示用）
---@param entry table|string
---@return integer
function Equipment.salvageValueOf(entry)
    return salvageValue(entry)
end

---读取玩家货币（强化石/洗炼石）
function Equipment.getForgeStones()
    return Defense.state.forgeStones or 0
end

function Equipment.getRerollStones()
    return Defense.state.rerollStones or 0
end

function Equipment.addForgeStones(n)
    Defense.state.forgeStones = (Defense.state.forgeStones or 0) + n
end

function Equipment.addRerollStones(n)
    Defense.state.rerollStones = (Defense.state.rerollStones or 0) + n
end

---读取引用条目（"w:武器部位" 或 "b:背包序号"）
---@param pid integer
---@param ref string
---@return table|nil entry
---@return string|nil slotKey
---@return integer|nil bagIdx
local function resolveRef(pid, ref)
    local data = _players[pid]
    if data == nil or type(ref) ~= "string" or #ref < 3 then
        return nil, nil, nil
    end
    local kind = string.sub(ref, 1, 2)
    local arg = string.sub(ref, 3)
    if kind == "w:" then
        return data.equipped[arg], arg, nil
    end
    local idx = tonumber(arg)
    if kind == "b:" and idx ~= nil and data.bag[idx] ~= nil then
        return data.bag[idx], nil, idx
    end
    return nil, nil, nil
end

---升星（同步回调；强化石消耗，每星该装备基础属性 +12%）
---@param p player
---@param ref string "w:slot" 或 "b:idx"
---@return boolean
function Equipment.starUp(p, ref)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local pid = Bridge.Player.idOf(p)
    local entry, slotKey = resolveRef(pid, ref)
    if entry == nil or type(entry) ~= "table" then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "目标不是可升星的装备实例。"), 4)
        return false
    end
    if entry.star >= EquipConfig.maxStar then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "该装备已达最高 5 星！"), 4)
        return false
    end
    local cost = EquipConfig.starCost[entry.star + 1]
    if (Defense.state.forgeStones or 0) < cost then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666",
            string.format("强化石不足（升星需要 %d，当前 %d）。熔炼多余装备可获得强化石。", cost, Defense.state.forgeStones or 0)), 4)
        return false
    end
    Defense.state.forgeStones = Defense.state.forgeStones - cost
    entry.star = entry.star + 1
    Equipment.applyHeroStats(pid)
    EventBus.emit("ON_EQUIP_CHANGED", pid, slotKey or "bag", entry, entry)
    local data = _players[pid]
    if data ~= nil and data.hero ~= nil and Bridge.Unit.isAlive(data.hero) then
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
---@param ref string
---@return boolean
function Equipment.reforge(p, ref)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local pid = Bridge.Player.idOf(p)
    local entry, slotKey = resolveRef(pid, ref)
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
    if (Defense.state.rerollStones or 0) < EquipConfig.reforgeCost then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666",
            string.format("洗炼石不足（需要 %d）。击杀贪婪秘境哥布林可获得洗炼石。", EquipConfig.reforgeCost)), 4)
        return false
    end
    Defense.state.rerollStones = Defense.state.rerollStones - EquipConfig.reforgeCost
    entry.affixes = rollAffixes(rarity)
    Equipment.applyHeroStats(pid)
    EventBus.emit("ON_EQUIP_CHANGED", pid, "reforge", entry, entry)
    Bridge.Player.msg(p, Bridge.Util.colorText("66ff66", "洗炼完成，词条已重随！悬浮查看新词条。"), 4)
    return true
end

---熔炼单件（同步回调；获得强化石）
---@param p player
---@param ref string
---@return boolean
function Equipment.salvage(p, ref)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local pid = Bridge.Player.idOf(p)
    local entry, slotKey, bagIdx = resolveRef(pid, ref)
    if entry == nil or bagIdx == nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "只能熔炼背包中的装备。"), 4)
        return false
    end
    local value = salvageValue(entry)
    table.remove(_players[pid].bag, bagIdx)
    Defense.state.forgeStones = (Defense.state.forgeStones or 0) + value
    EventBus.emit("ON_EQUIP_CHANGED", pid, "salvage", entry, nil)
    local cfg = EquipConfig.itemById[entryId(entry)]
    Bridge.Player.msg(p, Bridge.Util.colorText("f5c451",
        string.format("熔炼 [%s] 获得 %d 强化石（当前 %d）。",
            cfg ~= nil and cfg.name or "?", value, Defense.state.forgeStones)), 4)
    return true
end

---一键熔炼背包中品阶 ≤ maxRarity 的全部装备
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
    local data = _players[pid]
    if data == nil then
        return false, 0, 0
    end
    maxRarity = math.max(1, math.min(6, math.floor(tonumber(maxRarity) or 0)))
    local total = 0
    local count = 0
    for i = #data.bag, 1, -1 do
        local entry = data.bag[i]
        if entryRarity(entry) <= maxRarity then
            total = total + salvageValue(entry)
            count = count + 1
            table.remove(data.bag, i)
        end
    end
    if count > 0 then
        Defense.state.forgeStones = (Defense.state.forgeStones or 0) + total
        EventBus.emit("ON_EQUIP_CHANGED", pid, "salvageAll", nil, nil)
        Bridge.Player.msg(p, Bridge.Util.colorText("f5c451",
            string.format("一键熔炼 %d 件装备，获得 %d 强化石（当前 %d）。", count, total, Defense.state.forgeStones)), 5)
    else
        Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "背包中没有可熔炼的装备。"), 4)
    end
    return true, count, total
end

---切换自动熔炼阈值（0 = 关闭；2 = 自动熔炼蓝装及以下）
---@param p player
---@param threshold integer
function Equipment.setAutoSalvage(p, threshold)
    threshold = math.floor(tonumber(threshold) or 0)
    if threshold ~= 0 then
        threshold = math.max(1, math.min(3, threshold))
    end
    Defense.state.autoSalvageRarity = threshold
    if p ~= nil then
        local text = threshold == 0 and "自动熔炼已关闭" or string.format("自动熔炼≤%d 品装备已开启", threshold)
        Bridge.Player.msg(p, Bridge.Util.colorText("f5c451", text), 4)
    end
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
    "crit", "critDmg", "spellCrit", "spellCritDmg",
    "leech", "thorn", "regen", "cdr", "cleave", "split",
}

---@type table<integer, table> equip 来源属性表（挂载到源追踪属性池，原地重填避免反复建表）
local _equipSource = {}

---把当前生效装备（原生 6 格 + 吞噬收藏 + 旧 equipped 测试数据）重填进属性池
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

    -- 3. 旧 equipped（仅 smoke/测试数据；游戏运行时不使用）
    for si = 1, #EquipConfig.slots do
        local slotKey = EquipConfig.slots[si]
        local entry = data.equipped[slotKey]
        local itemId = entryId(entry)
        local cfg = itemId ~= nil and EquipConfig.itemById[itemId] or nil
        if cfg ~= nil then
            addEntryStats(src, cfg, entry)
            if type(entry) == "table" and entry.mythic ~= nil then
                data.mythicSet[entry.mythic] = true
            end
            if cfg.slot == "weapon" and cfg.enchant ~= nil and data.weaponEnchant == nil then
                data.weaponEnchant = cfg.enchant
            end
        end
    end

    AttrManager.setSource(pid, "equip", src)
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


---单向应用器：把源追踪池截断后的汇总属性写到英雄（幂等，可重复刷新）
---由 AttrManager.recalc 触发；业务代码一律调 Equipment.applyHeroStats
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

    -- 1. 三维属性：永久基础值 + 差量跟踪（与 -up 强化同一通道）
    --    注意：本引擎 SetHeroStr(h, v, false) 是“临时总值=v”语义而非加绿字，
    --    直接传装备值会把英雄本体属性抹掉，故必须走永久模式写差量
    local applied = _appliedAttrs[pid] or { str = 0, agi = 0, int = 0 }
    if s.str ~= applied.str then
        Bridge.Hero.setStr(hero, (Bridge.Hero.getStr(hero, false) or 0) + s.str - applied.str, true)
    end
    if s.agi ~= applied.agi then
        Bridge.Hero.setAgi(hero, (Bridge.Hero.getAgi(hero, false) or 0) + s.agi - applied.agi, true)
    end
    if s.int ~= applied.int then
        Bridge.Hero.setInt(hero, (Bridge.Hero.getInt(hero, false) or 0) + s.int - applied.int, true)
    end
    _appliedAttrs[pid] = { str = s.str, agi = s.agi, int = s.int }

    -- 2. 最大生命（增量法：兼容英雄升级/强化的原生成长，不会覆盖）
    local prevHp = _appliedHp[pid] or 0
    if s.hp ~= prevHp then
        local curMax = Bridge.Unit.getMaxHp(hero)
        local newMax = math.max(1, curMax - prevHp + s.hp)
        Bridge.Unit.setMaxHp(hero, newMax, false)
        if Bridge.Unit.getHp(hero) > newMax then
            Bridge.Unit.setHp(hero, newMax)
        end
        _appliedHp[pid] = s.hp
    end

    -- 3. 基础攻击（基线 + 装备加值 + 主属性×2 显式加成，幂等覆盖。
    --    主属性成长直接转化为攻击力：法师堆智力、战士堆力量都会显著提升攻击）
    local baseline = _heroBaseline[hero]
    if baseline ~= nil then
        local primary = getHeroPrimary(hero)
        local primaryVal
        if primary == "int" then
            primaryVal = Bridge.Hero.getInt(hero, false) or 0
        elseif primary == "agi" then
            primaryVal = Bridge.Hero.getAgi(hero, false) or 0
        else
            primaryVal = Bridge.Hero.getStr(hero, false) or 0
        end
        Bridge.Unit.setBaseDamage(hero, baseline.dmg + s.dmg + primaryVal * 2)
    end

    -- 4. 护甲（原生物品护甲技能组合）
    applyArmorAbilities(hero, s.armor)

    -- 5. 移速（基线 + 装备加值，封顶引擎上限）
    if baseline ~= nil then
        Bridge.Unit.setMoveSpeed(hero, math.min(EquipConfig.maxMoveSpeed, baseline.spd + s.spd))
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
    local s = buildStats(pid)
    if (s.spellCrit or 0) <= 0 or math.random(10000) > s.spellCrit * 100 then
        return 1
    end
    local mult = (EquipConfig.baseCritDamage + (s.spellCritDmg or 0)) / 100
    local x, y = fx, fy
    if x == nil then
        x, y = Bridge.Unit.getXY(hero)
    end
    Bridge.Effect.floatText("法术暴击!", x, y, { r = 80, g = 170, b = 255, size = 0.036, lifespan = 2.0 })
    return mult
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
    _heroBaseline[hero] = {
        spd = Bridge.Unit.getMoveSpeed(hero) or 280,
        dmg = Bridge.Unit.getState(hero, Bridge.Unit.baseDamageState()),
    }
    _appliedHp[pid] = nil
    _appliedAttrs[pid] = nil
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
        -- 复活后最大生命可能被引擎重算，重置增量记录后全量重放
        -- （三维走永久基础值，死亡/复活不会丢失，无需重置 _appliedAttrs）
        _appliedHp[pid] = nil
        Equipment.applyHeroStats(pid)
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
    local score = s.dmg * 2
        + s.armor * 6
        + s.hp * 0.12
        + (s.str + s.agi + s.int) * 3
        + s.crit * 2
        + s.critDmg * 0.4
        + s.spellCrit * 2
        + s.spellCritDmg * 0.4
        + s.cdr * 4
        + s.leech * 3
        + s.thorn * 1.2
        + s.regen * 2.5
        + s.cleave * 2
        + s.split * 8
        + s.spd * 0.8
    return math.floor(score + 0.5)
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

---统计吞噬丹数量
---@param p player
---@return integer
function Equipment.getPillCount(p)
    if p == nil then
        return 0
    end
    local data = _players[Bridge.Player.idOf(p)]
    local hero = data ~= nil and data.hero or nil
    if hero == nil or hero == 0 then
        return 0
    end
    local pillType = Bridge.Util.s2id(EquipConfig.devourPill.typeId)
    local count = 0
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

---物品是否在英雄原生物品栏中
---@param hero unit
---@param target item
---@return boolean
local function isItemInInventory(hero, target)
    local size = Bridge.Item.inventorySize(hero)
    for pos = 0, size - 1 do
        if Bridge.Item.inSlot(hero, pos) == target then
            return true
        end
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

---向英雄发放原生装备（满格时落在地面）
---@param p player
---@param cfgId string
---@param dropX number|nil
---@param dropY number|nil
---@param opts table|nil { mythic:boolean|nil }
---@return table|nil entry
---@return item|nil item
function Equipment.acquireNative(p, cfgId, dropX, dropY, opts)
    if p == nil or Defense.state.isGameOver then
        return nil, nil
    end
    local cfg = EquipConfig.itemById[cfgId]
    local data = _players[Bridge.Player.idOf(p)]
    local hero = data ~= nil and data.hero or nil
    if cfg == nil or cfg.itemTypeId == nil or hero == nil or hero == 0 then
        return nil, nil
    end
    local typeInt = Bridge.Util.s2id(cfg.itemTypeId)
    local item = Bridge.Item.addById(hero, typeInt)
    local wasDropped = false
    if item == nil then
        local hx, hy = Bridge.Unit.getXY(hero)
        item = Bridge.Item.createAt(typeInt, dropX or hx, dropY or hy)
        if item ~= nil then
            wasDropped = true
            Bridge.Player.msg(p, Bridge.Util.colorText("ff9933",
                string.format("装备栏已满，%s 掉落在英雄脚下。", cfg.name)), 5)
        end
    end
    if item == nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "装备发放失败（物品栏已满）。"), 4)
        return nil, nil
    end

    local entry = newInstance(cfgId)
    if cfg.rarity ~= nil and EquipConfig.affixCountByRarity[cfg.rarity] ~= nil then
        entry.affixes = rollAffixes(cfg.rarity)
    end
    if opts ~= nil and opts.mythic == true then
        entry.mythic = rollMythicId()
    end
    _entryByItem[item] = entry
    _nativeSig[Bridge.Player.idOf(p)] = nil
    Equipment.applyHeroStats(Bridge.Player.idOf(p))
    if not wasDropped and not isItemInInventory(hero, item) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933",
            string.format("装备栏已满，%s 掉落在附近。", cfg.name)), 5)
    end
    return entry, item
end

---原生装备升星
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
    local cost = EquipConfig.starCost[entry.star + 1]
    if (Defense.state.forgeStones or 0) < cost then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666",
            string.format("强化石不足（升星需要 %d，当前 %d）。", cost, Defense.state.forgeStones or 0)), 4)
        return false
    end
    Defense.state.forgeStones = Defense.state.forgeStones - cost
    entry.star = entry.star + 1
    Equipment.applyHeroStats(Bridge.Player.idOf(p))
    EventBus.emit("ON_EQUIP_CHANGED", Bridge.Player.idOf(p), "native", entry, entry)
    local hx, hy = Bridge.Unit.getXY(getData(p).hero)
    Bridge.Effect.burst([[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]], hx, hy)
    Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
        string.format("升星成功：%s -> +%d星（基础属性 +%d%%）",
            cfg.name, entry.star, entry.star * EquipConfig.starBonusPerStar)), 4)
    return true
end

---原生装备洗炼
---@param p player
---@param slot1 integer|string
---@return boolean
function Equipment.reforgeItem(p, slot1)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local item, entry, cfg = getNativeItemAt(p, slot1)
    if item == nil or type(entry) ~= "table" then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "该格没有可洗炼的装备。"), 4)
        return false
    end
    if EquipConfig.affixCountByRarity[cfg.rarity] == nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "该品阶装备没有词条可洗炼（精良及以上才有词条）。"), 4)
        return false
    end
    if (Defense.state.rerollStones or 0) < EquipConfig.reforgeCost then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666",
            string.format("洗炼石不足（需要 %d）。击杀贪婪秘境哥布林可获得洗炼石。", EquipConfig.reforgeCost)), 4)
        return false
    end
    Defense.state.rerollStones = Defense.state.rerollStones - EquipConfig.reforgeCost
    entry.affixes = rollAffixes(cfg.rarity)
    Equipment.applyHeroStats(Bridge.Player.idOf(p))
    EventBus.emit("ON_EQUIP_CHANGED", Bridge.Player.idOf(p), "native", entry, entry)
    Bridge.Player.msg(p, Bridge.Util.colorText("66ff66", "洗炼完成，词条已重随！"), 4)
    return true
end

---原生装备熔炼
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
    local value = salvageValue(entry)
    local pid = Bridge.Player.idOf(p)
    removeItemFromHero(getData(p).hero, item)
    Defense.state.forgeStones = (Defense.state.forgeStones or 0) + value
    _nativeSig[pid] = nil
    Equipment.applyHeroStats(pid)
    EventBus.emit("ON_EQUIP_CHANGED", pid, "native", nil, nil)
    Bridge.Player.msg(p, Bridge.Util.colorText("f5c451",
        string.format("熔炼 [%s] 获得 %d 强化石（当前 %d）。", cfg.name, value, Defense.state.forgeStones)), 4)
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

---三合一合成：3 件同品阶 -> 1 件高一阶随机装备
---@param p player
---@param slotsCsv string|nil 可选 "1,2,3"（UI 槽位 1..6）
---@return boolean
function Equipment.synthesize(p, slotsCsv)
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
    if slotsCsv ~= nil and tostring(slotsCsv) ~= "" then
        for num in string.gmatch(tostring(slotsCsv), "%d+") do
            local slot1 = tonumber(num)
            local item, entry, cfg = getNativeItemAt(p, slot1)
            if item ~= nil and entry ~= nil and cfg ~= nil then
                picked[#picked + 1] = { item = item, entry = entry, cfg = cfg, slot = slot1 - 1 }
            end
        end
        if #picked ~= EquipConfig.synthNeed then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "请选择 3 件同品阶装备。"), 4)
            return false
        end
        local rarity = picked[1].cfg.rarity
        for i = 2, #picked do
            if picked[i].cfg.rarity ~= rarity then
                Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "3 件装备必须是同一品阶。"), 4)
                return false
            end
        end
    else
        -- 自动选择：优先最低品阶，保留星级/词条价值更高的装备
        local list = Equipment.getNativeItems(p)
        local groups = {}
        for i = 1, #list do
            local cfg = list[i].cfg
            local rarity = cfg.rarity or 1
            groups[rarity] = groups[rarity] or {}
            groups[rarity][#groups[rarity] + 1] = list[i]
        end
        local chosenRarity = nil
        for rarity = 1, 5 do
            if groups[rarity] ~= nil and #groups[rarity] >= EquipConfig.synthNeed then
                chosenRarity = rarity
                break
            end
        end
        if chosenRarity == nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff9933",
                "没有 3 件同品阶的可合成装备。"), 4)
            return false
        end
        local group = groups[chosenRarity]
        table.sort(group, function(a, b)
            local sa, sb = a.entry.star or 0, b.entry.star or 0
            if sa ~= sb then
                return sa < sb
            end
            local va, vb = entryAffixValue(a.entry), entryAffixValue(b.entry)
            if va ~= vb then
                return va < vb
            end
            return a.slot < b.slot
        end)
        for i = 1, EquipConfig.synthNeed do
            picked[#picked + 1] = group[i]
        end
    end

    local sourceRarity = picked[1].cfg.rarity
    if sourceRarity >= 6 then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "暗金装备无法继续合成。"), 4)
        return false
    end
    local outputRarity = math.min(5, sourceRarity + 1)
    local pool = EquipConfig.getItemsByRarity(outputRarity)
    if #pool == 0 then
        return false
    end
    local newCfg = pool[math.random(#pool)]

    for i = 1, #picked do
        removeItemFromHero(hero, picked[i].item)
    end
    local hx, hy = Bridge.Unit.getXY(hero)
    local newEntry = Equipment.acquireNative(p, newCfg.id, hx, hy, { mythic = sourceRarity >= 5 })
    _nativeSig[pid] = nil
    Equipment.applyHeroStats(pid)
    Bridge.Effect.burst(VFX_DROP, hx, hy)
    Bridge.Player.broadcast(Bridge.Util.colorText("66ff66",
        string.format("【合成】%s 将 3 件 %s 合成为 %s！",
            playerName(p), EquipConfig.rarities[sourceRarity] ~= nil and EquipConfig.rarities[sourceRarity].name or "装备",
            newCfg.name)), 6)
    return newEntry ~= nil
end

---吞噬装备：消耗 1 颗吞噬丹 + 1 件装备，永久获得其属性与技能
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
    local data = getData(p)
    local hero = data.hero
    if findPillSlot(hero) == nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "需要吞噬丹（装备商城购买）。"), 4)
        return false
    end

    -- 先移除装备，再找吞噬丹：移除装备可能导致格子前移
    if not removeItemFromHero(hero, item) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "吞噬失败：装备已不在物品栏。"), 4)
        return false
    end
    local pillSlot = findPillSlot(hero)
    if pillSlot ~= nil then
        local pill = Bridge.Item.removeFromSlot(hero, pillSlot)
        if pill ~= nil then
            Bridge.Item.destroy(pill)
        end
    end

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

---购买吞噬丹
---@param p player
---@return boolean
function Equipment.buyDevourPill(p)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local pillCfg = EquipConfig.devourPill
    local data = getData(p)
    local hero = data.hero
    if hero == nil or not Bridge.Unit.isAlive(hero) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "英雄存活时才能购买吞噬丹！"), 4)
        return false
    end
    if not Bridge.Player.spendGold(p, pillCfg.price) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666",
            string.format("金币不足（吞噬丹需要 %d 金币）。", pillCfg.price)), 4)
        return false
    end
    local typeInt = Bridge.Util.s2id(pillCfg.typeId)
    local item = Bridge.Item.addById(hero, typeInt)
    if item == nil then
        local hx, hy = Bridge.Unit.getXY(hero)
        item = Bridge.Item.createAt(typeInt, hx, hy)
        if item ~= nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "装备栏已满，吞噬丹掉落在英雄脚下。"), 5)
        end
    end
    if item == nil then
        Bridge.Player.addGold(p, pillCfg.price)
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "购买失败，已退还金币。"), 4)
        return false
    end
    _nativeSig[Bridge.Player.idOf(p)] = nil
    Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
        string.format("购买吞噬丹成功（-%d 金币），在装备宠物处选中装备吞噬。", pillCfg.price)), 5)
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

---兜底对账全部玩家（0.5s 同步计时器）
function Equipment.reconcileAll()
    if Defense.state.isGameOver then
        return false
    end
    for pid in Bridge.Util.safePairs(_players) do
        Equipment.reconcileNative(pid)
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

---统计背包中某装备数量
local function countInBag(data, itemId)
    local cnt = 0
    for i = 1, #data.bag do
        if entryId(data.bag[i]) == itemId then
            cnt = cnt + 1
        end
    end
    return cnt
end

---三合一链式合成检查（3 件同名装备自动合成下一阶）
---@param p player
---@param data table
local function tryMergeChain(p, data)
    for _ = 1, 4 do
        local mergedId = nil
        local counted = {}
        for i = 1, #data.bag do
            local id = entryId(data.bag[i])
            counted[id] = (counted[id] or 0) + 1
            if counted[id] >= 3 and mergedId == nil then
                local cfg = EquipConfig.itemById[id]
                if cfg ~= nil and cfg.up ~= nil then
                    mergedId = id
                end
            end
        end

        if mergedId == nil then
            return
        end

        local cfg = EquipConfig.itemById[mergedId]
        -- 从背包尾部移除 3 件同名装备，并取其中最高星级继承
        local removed = 0
        local maxStar = 0
        for i = #data.bag, 1, -1 do
            local bagEntry = data.bag[i]
            if entryId(bagEntry) == mergedId then
                if type(bagEntry) == "table" and (bagEntry.star or 0) > maxStar then
                    maxStar = bagEntry.star or 0
                end
                table.remove(data.bag, i)
                removed = removed + 1
                if removed >= 3 then
                    break
                end
            end
        end
        local upEntry = newInstance(cfg.up)
        upEntry.star = maxStar -- 合成继承最高星级
        local upCfg = EquipConfig.itemById[cfg.up]
        if upCfg ~= nil and upCfg.rarity ~= nil and EquipConfig.affixCountByRarity[upCfg.rarity] ~= nil then
            upEntry.affixes = rollAffixes(upCfg.rarity)
        end
        data.bag[#data.bag + 1] = upEntry

        Bridge.Player.broadcast(
            Bridge.Util.colorText("66ff66", string.format(
                "【合成】%s 将 %s ×3 合成为 %s！", playerName(p), cfg.name, upCfg.name)),
            6
        )
        if data.hero ~= nil and Bridge.Unit.isAlive(data.hero) then
            local hx, hy = Bridge.Unit.getXY(data.hero)
            Bridge.Effect.burst(VFX_DROP, hx, hy)
        end
    end
end

---将装备放入玩家背包（自动合成；背包满时折算金币，但能凑齐三件合成时不折算）
---@param p player
---@param itemId string
---@return string|nil 最终落入背包的装备ID（折算金币时返回 nil）
function Equipment.acquire(p, itemId)
    if p == nil then
        return nil
    end
    local cfg = EquipConfig.itemById[itemId]
    if cfg == nil then
        return nil
    end
    local data = getData(p)

    -- 背包满时：若这件装备正好能凑齐 3 件合成（净空格子），仍允许入包合成
    local completesMerge = cfg.up ~= nil and countInBag(data, itemId) >= 2
    if #data.bag >= EquipConfig.bagSize and not completesMerge then
        local gold = math.floor(cfg.price * EquipConfig.sellRatio)
        Bridge.Player.addGold(p, gold)
        Bridge.Player.msg(
            p,
            Bridge.Util.colorText("ff9933", string.format("背包已满，%s 自动折算为 %d 金币。", cfg.name, gold)),
            5
        )
        return nil
    end

    local entry = newInstance(itemId)
    data.bag[#data.bag + 1] = entry

    -- 随机词条：获取即 roll（品阶精良及以上；商店购入亦可洗炼重随）
    if cfg.rarity ~= nil and EquipConfig.affixCountByRarity[cfg.rarity] ~= nil then
        entry.affixes = rollAffixes(cfg.rarity)
    end

    -- 自动熔炼：开启阈值时，品阶达标直接折算强化石（能凑三合一的除外）
    local autoR = Defense.state.autoSalvageRarity or 0
    if autoR > 0 and cfg.rarity <= autoR and not completesMerge then
        local value = salvageValue(entry)
        table.remove(data.bag, #data.bag)
        Defense.state.forgeStones = (Defense.state.forgeStones or 0) + value
        tryMergeChain(p, data)
        return nil
    end

    tryMergeChain(p, data)
    EventBus.emit("ON_EQUIP_CHANGED", Bridge.Player.idOf(p), "acquire", nil, data.bag[#data.bag])
    return data.bag[#data.bag]
end

---从背包指定格穿戴装备（戒指自动落入空位，原槽位装备换回背包）
---@param p player
---@param bagIdx integer 背包格序号 (1..bagSize)
---@return boolean 是否成功
function Equipment.wearFromBag(p, bagIdx)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local data = getData(p)
    local idx = math.floor(tonumber(bagIdx) or 0)
    local entry = data.bag[idx]
    local itemId = entryId(entry)
    if itemId == nil then
        return false
    end
    local cfg = EquipConfig.itemById[itemId]
    if cfg == nil then
        return false
    end

    -- 装备类别即 cfg.slot（ring 类别由两枚戒指槽位承接）
    local group = cfg.slot
    local slotKey
    if group == "ring" then
        if data.equipped.ring1 == nil then
            slotKey = "ring1"
        elseif data.equipped.ring2 == nil then
            slotKey = "ring2"
        else
            slotKey = "ring1"
        end
    else
        slotKey = group
    end

    -- 换下的装备占住原背包格；原部位为空时直接移除该背包格，避免数组空洞
    local oldEntry = data.equipped[slotKey]
    if oldEntry ~= nil then
        data.bag[idx] = oldEntry
    else
        table.remove(data.bag, idx)
    end
    data.equipped[slotKey] = entry
    -- 换下的装备可能凑齐三件合成
    tryMergeChain(p, data)
    local pid = Bridge.Player.idOf(p)
    Equipment.applyHeroStats(pid)
    EventBus.emit("ON_EQUIP_CHANGED", pid, slotKey, oldEntry, entry)

    if data.hero ~= nil and Bridge.Unit.isAlive(data.hero) then
        local hx, hy = Bridge.Unit.getXY(data.hero)
        Bridge.Effect.burst(VFX_DROP, hx, hy)
    end
    Bridge.Player.msg(p, Bridge.Util.colorText("66ff66", string.format("已装备 %s 到 [%s]。",
        coloredName(cfg, true), EquipConfig.slotNames[slotKey] or slotKey)), 4)
    return true
end

---卸下指定部位的装备到背包
---@param p player
---@param slotKey string 部位键名
---@return boolean 是否成功
function Equipment.unwear(p, slotKey)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local data = getData(p)
    local entry = data.equipped[slotKey]
    local itemId = entryId(entry)
    if itemId == nil then
        return false
    end
    if #data.bag >= EquipConfig.bagSize then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "背包已满，无法卸下装备！"), 4)
        return false
    end
    data.equipped[slotKey] = nil
    data.bag[#data.bag + 1] = entry
    -- 卸下的装备可能凑齐三件合成（如身上 1 件 + 背包 2 件）
    tryMergeChain(p, data)
    local pid = Bridge.Player.idOf(p)
    Equipment.applyHeroStats(pid)
    EventBus.emit("ON_EQUIP_CHANGED", pid, slotKey, entry, nil)
    local cfg = EquipConfig.itemById[itemId]
    Bridge.Player.msg(p, Bridge.Util.colorText("ffaa33", string.format("已卸下 %s。", cfg ~= nil and cfg.name or slotKey)), 4)
    return true
end

---一键穿戴：把背包中能落到空部位的装备全部穿上（戒指优先空位）
---@param p player
---@return integer 实际穿戴件数
function Equipment.wearAll(p)
    if p == nil or Defense.state.isGameOver then
        return 0
    end
    local data = getData(p)
    local count = 0
    for _ = 1, EquipConfig.bagSize do
        local targetIdx = nil
        for idx = 1, #data.bag do
            local cfg = EquipConfig.itemById[entryId(data.bag[idx])]
            if cfg ~= nil then
                if cfg.slot == "ring" then
                    if data.equipped.ring1 == nil or data.equipped.ring2 == nil then
                        targetIdx = idx
                        break
                    end
                elseif data.equipped[cfg.slot] == nil then
                    targetIdx = idx
                    break
                end
            end
        end
        if targetIdx == nil then
            break
        end
        if Equipment.wearFromBag(p, targetIdx) then
            count = count + 1
        end
    end
    if count > 0 then
        Bridge.Player.msg(p, Bridge.Util.colorText("66ff66", string.format("一键穿戴了 %d 件装备。", count)), 4)
    else
        Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "背包中没有可以穿戴到空部位的装备。"), 4)
    end
    return count
end

---出售背包指定格装备（返还一定比例金币）
---@param p player
---@param bagIdx integer
---@return boolean 是否成功
function Equipment.sellFromBag(p, bagIdx)    if p == nil or Defense.state.isGameOver then
        return false
    end
    local data = getData(p)
    local idx = math.floor(tonumber(bagIdx) or 0)
    local itemId = entryId(data.bag[idx])
    local cfg = itemId ~= nil and EquipConfig.itemById[itemId] or nil
    if cfg == nil then
        return false
    end
    table.remove(data.bag, idx)
    local gold = math.floor(cfg.price * EquipConfig.sellRatio)
    Bridge.Player.addGold(p, gold)
    EventBus.emit("ON_EQUIP_CHANGED", Bridge.Player.idOf(p), "sell", nil, nil)
    Bridge.Player.msg(p, Bridge.Util.colorText("ffdd44",
        string.format("出售 %s，获得 %d 金币。", cfg.name, gold)), 4)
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
        string.format("购买 %s 成功，物品已发放（满格时掉落在英雄脚下）。", coloredName(cfg, true))), 4)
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
    -- chance 以万分之一为粒度判定（0.005 → 50/10000）
    if math.random(1, 10000) > (rule.chance or 1) * 10000 then
        return nil
    end
    local ids = {}
    for _ = 1, (rule.rolls or 1) do
        local tiers = rule.tiers
        local totalWeight = 0
        for i = 1, #tiers do
            totalWeight = totalWeight + tiers[i][2]
        end
        -- 品阶权重均为整数，直接整数判定
        local r = math.random(1, totalWeight)
        local acc = 0
        local rarity = tiers[#tiers][1]
        for i = 1, #tiers do
            acc = acc + tiers[i][2]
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
        })
        if finalEntry == nil then
            return
        end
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
            Bridge.Effect.burst(VFX_DROP, dx, dy)
            Bridge.Player.broadcast(Bridge.Util.colorText("ffaa00",
                string.format("【稀有掉落】%s 获得 %s！", playerName(p), coloredName(cfg, true))), 7)
        elseif cfg ~= nil and cfg.rarity == 3 then
            Bridge.Player.msg(p, Bridge.Util.colorText("66ccff",
                string.format("获得 %s（宠物处 3 件同阶可随机合成）", coloredName(cfg, true))), 5)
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
---模板：星级标题 / 品阶副标题 / 基础属性 / 随机词条 / 暗金特效 / 熔炼价值
---@param item table|string 实例条目或装备目录 ID
---@param extraHint string|nil 附加操作提示
---@return string title, string body
function Equipment.buildTooltip(item, extraHint)
    local itemId = entryId(item)
    local entry = type(item) == "table" and item or nil
    local cfg = EquipConfig.itemById[itemId]
    if cfg == nil then
        return "", ""
    end
    local rarity = entryRarity(item)
    local rarityDef = EquipConfig.rarities[rarity] or EquipConfig.rarities[1]
    local starText = (entry ~= nil and entry.star > 0)
        and ("[+" .. entry.star .. "星] ") or ""
    local title = Bridge.Util.colorText(rarityDef.color, starText .. "[" .. rarityDef.name .. "] " .. cfg.name)
        .. "  |cffaaaaaa" .. (EquipConfig.slotNames[cfg.slot] or "") .. "|r"

    local lines = { Equipment.buildStatDesc(cfg) }
    if entry ~= nil and entry.star > 0 then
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
    if entry ~= nil and entry.mythic ~= nil then
        local mythicDef = EquipConfig.mythicEffects[entry.mythic]
        if mythicDef ~= nil then
            lines[#lines + 1] = "|cffff4d4d[暗金特效] " .. mythicDef.name .. "|n" .. mythicDef.desc .. "|r"
        end
    end
    lines[#lines + 1] = "|cffaaaaaa价值 " .. cfg.price
        .. " 金币｜熔炼 " .. salvageValue(entry or itemId) .. " 强化石|r"
    if cfg.up then
        lines[#lines + 1] = "|cff66ff66同品阶 3 件在装备宠物处随机合成高一阶装备|r"
    end
    lines[#lines + 1] = "|cffaaaaaa装备宠物：升星 / 洗炼 / 熔炼 / 合成 / 吞噬|r"
    if extraHint ~= nil and extraHint ~= "" then
        lines[#lines + 1] = extraHint
    end
    return title, table.concat(lines, "|n")
end

---获取商店上架的装备条目（shop.lua 拼接商品列表用）
---@return table[]
function Equipment.getShopItems()
    local list = {}
    for i = 1, #EquipConfig.items do
        local cfg = EquipConfig.items[i]
        if cfg.shop then
            list[#list + 1] = {
                equipId = cfg.id,
                name = cfg.name,
                price = cfg.price,
                icon = cfg.icon,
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
    if flag == true then
        _guardDepth = _guardDepth + 1
    elseif _guardDepth > 0 then
        _guardDepth = _guardDepth - 1
    end
end

---伤害事件结算：物理暴击与吸血在伤害真正落地时判定
---（攻击事件在出手瞬间即触发，S 键停止可取消挥砍却仍触发事件，会被无限刷取；
---  伤害事件只有挥砍真正命中才产生，从机制上杜绝该漏洞）
---引擎普攻无法进入 Damage.fire，此处复用框架的同一套子计算（rollPhysicalCrit/applyLifesteal）
---经 Bridge.onUnitDamaged 派发：fn(damage, source, triggeredUnit)
local function onUnitDamaged(amount, source, target)
    if Defense.state.isGameOver or _guardDepth > 0 then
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
    local triggered, critMult = Damage.rollPhysicalCrit(s)
    if triggered then
        local bonus = computeAttackPower(source) * critMult
        Damage.fire {
            source = source, target = target,
            amount = bonus,
            type = Damage.TYPE_PHYSICAL, silent = true, fromNativeAttack = true,
        }
        local tx, ty = Bridge.Unit.getXY(target)
        Bridge.Effect.burst(VFX_CRIT_HIT, tx, ty)
        -- 物理暴击数字：红色
        local drift = math.rad(math.random(35, 145))
        Bridge.Effect.floatText(tostring(math.floor(bonus)), tx, ty, {
            r = 255, g = 70, b = 70, size = 0.024,
            lifespan = 1.5, fadepoint = 0.75,
            vx = math.cos(drift) * 0.036, vy = math.sin(drift) * 0.036,
        })
    end

    -- 顺劈（AOE）：普攻落地时对目标周围敌人溅射该比例的实际落地伤害（经框架统一出口）
    if (s.cleave or 0) > 0 then
        local splash = amount * s.cleave / 100
        if splash >= 1 then
            local tx2, ty2 = Bridge.Unit.getXY(target)
            local sourceOwner = Bridge.Player.owner(source)
            local targets = Bridge.Unit.enumInRange(tx2, ty2, EquipConfig.cleaveRadius, function(u)
                return u ~= target
                    and Bridge.Unit.isAlive(u)
                    and not Bridge.Unit.isStructure(u)
                    and Bridge.Unit.isEnemy(u, sourceOwner)
            end)
            for i = 1, #targets do
                Damage.fire {
                    source = source, target = targets[i],
                    amount = splash,
                    type = Damage.TYPE_PHYSICAL, silent = true, fromNativeAttack = true,
                }
            end
            if #targets > 0 then
                Bridge.Effect.burst(VFX_CLEAVE_HIT, tx2, ty2)
                Bridge.Effect.floatText(string.format("顺劈 %d", math.floor(splash)), tx2, ty2,
                    { r = 255, g = 170, b = 60, size = 0.018 })
            end
        end
    end

    -- 分裂箭（AOE）：远程普攻向目标周围最近的敌人各射一支（经统一伤害框架，确定性选目标）
    if (s.split or 0) > 0 then
        local splitDmg = amount * EquipConfig.splitRatio
        if splitDmg >= 1 then
            local tx3, ty3 = Bridge.Unit.getXY(target)
            local sourceOwner = Bridge.Player.owner(source)
            local targets = Damage.pickNearestEnemies(tx3, ty3, EquipConfig.splitRadius,
                s.split, sourceOwner, target)
            local sx, sy = Bridge.Unit.getXY(source)
            for i = 1, #targets do
                -- 分裂箭视觉：从射手指向分裂目标的方向性刃光
                local px, py = Bridge.Unit.getXY(targets[i])
                local deg = Bridge.Util.angleBetween(sx, sy, px, py)
                Bridge.Effect.timed(VFX_SPLIT_ARROW, px, py, 0.45,
                    { scale = 0.8, yawDeg = deg })
                Damage.fire {
                    source = source, target = targets[i],
                    amount = splitDmg,
                    type = Damage.TYPE_PHYSICAL, silent = true, fromNativeAttack = true,
                }
            end
            if #targets > 0 then
                Bridge.Effect.floatText(string.format("分裂 x%d", #targets), tx3, ty3,
                    { r = 170, g = 220, b = 255, size = 0.018 })
            end
        end
    end
end

---玩家英雄受击事件（敌方原生普攻路径：同步派发 ON_HERO_ATTACK_DAMAGED 给护盾/反伤/死战与暗金特效）
onHeroDamaged = function(amount, source, target)
    if Defense.state.isGameOver or _guardDepth > 0 then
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
    local absorbed = math.min(amount, math.max(0, ctx.absorbed or 0))
    if absorbed <= 0 and not ctx.preventLethal then
        return
    end
    local curHp = Bridge.Unit.getHp(target)
    local maxHp = Bridge.Unit.getMaxHp(target)
    local effective = amount - absorbed
    if ctx.preventLethal or curHp - effective <= 0.5 then
        local targetHp = ctx.preventLethal and 1 or math.min(maxHp, math.max(1, curHp - effective))
        local oldMax = maxHp
        local raised = false
        if amount + 2 > maxHp then
            raised = true
            Bridge.Unit.setMaxHp(target, amount + 10, true)
        else
            Bridge.Unit.setHp(target, math.min(maxHp, amount + 2))
        end
        Bridge.Timer.after(0, function()
            if Bridge.Unit.isAlive(target) then
                if raised then
                    Bridge.Unit.setMaxHp(target, oldMax, false)
                end
                Bridge.Unit.setHp(target, targetHp)
            end
        end)
    elseif curHp + absorbed <= maxHp then
        Bridge.Unit.heal(target, absorbed)
    else
        Bridge.Timer.after(0, function()
            if Bridge.Unit.isAlive(target) then
                Bridge.Unit.heal(target, absorbed)
            end
        end)
    end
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

    -- 向统一伤害框架注入属性查询通道（暴击/吸血/攻击力估算共用一套计算）
    Damage.bind(buildStats, Equipment.getHeroPid, computeAttackPower, Equipment.markSystemDamage)

    -- 冷却缩减（CDR）移交 core.cdr_manager 统一实现（含 ON_SPELL_CAST 事件派发）
    CdrManager.bind(buildStats, Equipment.getHeroPid)

    -- 源追踪属性池：注入单向应用器（所有属性加成经 AttrManager 汇总后写入英雄）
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
            applyArmorAbilities(hero, buildStats(pid).armor)
        end
    end)

    -- 伤害事件监听：仅注册敌方单位（见 watchUnit），物理暴击/吸血落地结算
    -- （触发器由 Bridge.onUnitDamaged 按单位挂载，无需全局预建）

    UiSync.register("eqWear", function(p, payload)
        Equipment.wearFromBag(p, tonumber(payload))
    end)
    UiSync.register("eqWearAll", function(p)
        Equipment.wearAll(p)
    end)
    UiSync.register("eqUnwear", function(p, payload)
        Equipment.unwear(p, tostring(payload))
    end)
    UiSync.register("eqSell", function(p, payload)
        Equipment.sellFromBag(p, tonumber(payload))
    end)
    UiSync.register("eqStarUp", function(p, payload)
        Equipment.starUp(p, tostring(payload or ""))
    end)
    UiSync.register("eqReforge", function(p, payload)
        Equipment.reforge(p, tostring(payload or ""))
    end)
    UiSync.register("eqSalvage", function(p, payload)
        Equipment.salvage(p, tostring(payload or ""))
    end)
    UiSync.register("eqSalvageAll", function(p, payload)
        Equipment.salvageAll(p, tonumber(payload) or 3)
    end)
    UiSync.register("eqAutoSalvage", function(p, payload)
        Equipment.setAutoSalvage(p, tonumber(payload) or 0)
    end)

    -- 装备宠物面板动作（原生 6 格）
    UiSync.register("petStarUp", function(p, payload)
        Equipment.starUpItem(p, payload)
    end)
    UiSync.register("petReforge", function(p, payload)
        Equipment.reforgeItem(p, payload)
    end)
    UiSync.register("petSalvage", function(p, payload)
        Equipment.salvageItem(p, payload)
    end)
    UiSync.register("petDevour", function(p, payload)
        Equipment.devour(p, payload)
    end)
    UiSync.register("petSynthesize", function(p, payload)
        Equipment.synthesize(p, payload)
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

    Bridge.Log.info("[Equipment] 装备系统初始化完成，目录装备数:", #EquipConfig.items)
end

return Equipment
