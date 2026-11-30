---玩家装备系统核心模块
---背包与穿戴位为纯 Lua 状态；属性通过绿字属性 / japi 扩展属性 / 原生物品护甲技能应用到英雄
---暴击、吸血、反伤在攻击事件中结算，回复按秒结算；击杀掉落与三合一合成自动完成
---注意：护甲加成采用原生物品护甲技能（AId1..AId8），与本环境实测结论一致（japi.SetUnitState 护甲不生效）

local Core = require "core.init"
local Config = require "game.config"
local EquipConfig = require "game.equip_config"
local Defense = require "game.defense"
local Elements = require "game.elements"
local Damage = require "game.damage"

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

-- japi EX 技能数据字段：冷却时间。
-- 字段ID在不同平台实现（旧 XM 文档 105 / KKWE yd_jass_api）可能不一致，
-- 故不做硬编码假设：首次使用时按候选字段「读回校验」自动锁定真实冷却字段
local EX_ABILITY_DATA_COOL = nil      -- 校准后的字段ID（nil = 尚未校准）
local EX_COOL_CALIBRATED = false      -- 校准是否已执行（含失败）
local _japiCdrUsable = nil            -- japi 冷却缩减是否可用（nil=未校准 true/false）
local CANDIDATE_COOL_FIELDS = { 105, 104, 106, 102, 103, 107, 108 }

---@type table<integer, { player:player, hero:unit, bag:string[], equipped:table<string,string|nil> }>
local _players = {}
---@type table<unit, integer> 英雄 -> 玩家索引
local _pidByHero = {}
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
        local heroId = Core.Util.id2s(Core.jass.GetUnitTypeId(hero))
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
    return Core.Util.colorText(rarity.color, text)
end

---获取玩家显示名
---@param p player
---@return string
local function playerName(p)
    return tostring(Core.jass.GetPlayerName(p) or "?")
end

---获取（或创建）玩家装备数据
---@param p player
---@return table
local function getData(p)
    local pid = Core.jass.GetPlayerId(p)
    local data = _players[pid]
    if data == nil then
        data = { player = p, hero = nil, bag = {}, equipped = {} }
        _players[pid] = data
    end
    return data
end

---聚合玩家全部已穿戴装备的属性
---@param pid integer
---@return table total
local function buildStats(pid)
    local total = {
        str = 0, agi = 0, int = 0,
        hp = 0, dmg = 0, armor = 0, spd = 0,
        crit = 0, critDmg = 0,
        spellCrit = 0, spellCritDmg = 0,
        leech = 0, thorn = 0, regen = 0, cdr = 0,
        cleave = 0, split = 0,
    }
    local data = _players[pid]
    if data == nil then
        return total
    end
    local enh = Defense.state.enhance ~= nil and Defense.state.enhance[pid] or nil
    for slotKey, itemId in Core.Util.safePairs(data.equipped) do
        local cfg = itemId ~= nil and EquipConfig.itemById[itemId] or nil
        if cfg ~= nil and cfg.stats ~= nil then
            -- 强化星级：该部位装备属性 ×(1 + 6%/星)
            local mult = 1 + 0.06 * ((enh ~= nil and enh[slotKey]) or 0)
            for k, v in pairs(cfg.stats) do
                total[k] = (total[k] or 0) + math.floor(v * mult + 0.5)
            end
        end
    end

    -- 肉鸽天赋加成（升级三选一积累，经统一属性通道生效）
    local talents = Defense.state.heroTalents ~= nil and Defense.state.heroTalents[pid] or nil
    if talents ~= nil then
        for k, v in Core.Util.safePairs(talents) do
            total[k] = (total[k] or 0) + v
        end
    end
    return total
end

---获取玩家指定部位的强化星级
---@param p player
---@param slotKey string
---@return integer
function Equipment.getEnhLevel(p, slotKey)
    if p == nil then
        return 0
    end
    local pid = Core.jass.GetPlayerId(p)
    local enh = Defense.state.enhance ~= nil and Defense.state.enhance[pid] or nil
    return enh ~= nil and enh[slotKey] or 0
end

---强化费用：当前星级 → 下一星
---@param stars integer
---@return integer
function Equipment.getEnhCost(stars)
    return 200 + 150 * stars
end

---强化指定部位装备（同步回调）：属性按星级放大
---@param p player
---@param slotKey string
---@return boolean
function Equipment.enhanceSlot(p, slotKey)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    if EquipConfig.slotNames[slotKey] == nil then
        return false
    end
    local pid = Core.jass.GetPlayerId(p)
    Defense.state.enhance = Defense.state.enhance or {}
    Defense.state.enhance[pid] = Defense.state.enhance[pid] or {}
    local stars = Defense.state.enhance[pid][slotKey] or 0
    if stars >= 10 then
        Core.Player.msg(p, Core.Util.colorText("ff9933", "该部位已达最高强化 10 星！"), 4)
        return false
    end

    local cost = Equipment.getEnhCost(stars)
    if not Core.Player.spendGold(p, cost) then
        Core.Player.msg(p, Core.Util.colorText("ff6666", string.format("金币不足（强化需要 %d 金币）。", cost)), 4)
        return false
    end

    Defense.state.enhance[pid][slotKey] = stars + 1
    Equipment.applyHeroStats(pid)

    local data = _players[pid]
    if data ~= nil and data.hero ~= nil and Core.Unit.isAlive(data.hero) then
        local hx, hy = Core.Unit.getXY(data.hero)
        Core.Effect.burst([[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]], hx, hy)
    end
    Core.Player.msg(p, Core.Util.colorText("66ff66", string.format("强化成功：[%s] 提升至 %d 星（全属性 +6%%）！",
        EquipConfig.slotNames[slotKey] or slotKey, stars + 1)), 4)
    return true
end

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
            Core.jass.UnitRemoveAbility(hero, Core.Util.s2id(current[i]))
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
            Core.jass.UnitAddAbility(hero, Core.Util.s2id(needed[j]))
            current[#current + 1] = needed[j]
        end
    end
end

---校准 japi 冷却字段：以 A001 的物编基准冷却为锚，在候选字段上读回比对，
---锁定本平台真实的 COOL 字段ID；结果缓存，整局只校准一次
---@param hero unit
---@return integer|nil 校准成功的字段ID（失败返回 nil）
local function calibrateCooldownField(hero)
    if EX_COOL_CALIBRATED then
        return EX_ABILITY_DATA_COOL
    end
    if type(Core.japi.EXGetAbilityDataReal) ~= "function"
        or type(Core.japi.EXGetUnitAbility) ~= "function" then
        Core.Log.warn("[Equipment] KKWE 缺少 EXGetAbilityDataReal/EXGetUnitAbility，japi 冷却缩减不可用")
        _japiCdrUsable = false
        return nil
    end
    local abil = Core.japi.EXGetUnitAbility(hero, Core.Util.s2id("A001"))
    if abil == nil or abil == 0 then
        -- 英雄尚未持有 Q 技能实例：不缓存失败，待下次装备变更时重试
        _japiCdrUsable = false
        return nil
    end
    local baseCd = (Config.skillCooldowns or {}).A001 or 6
    for _, field in ipairs(CANDIDATE_COOL_FIELDS) do
        local ok, readback = pcall(Core.japi.EXGetAbilityDataReal, abil, 1, field)
        if ok and type(readback) == "number" and math.abs(readback - baseCd) <= 0.05 then
            EX_ABILITY_DATA_COOL = field
            EX_COOL_CALIBRATED = true
            _japiCdrUsable = true
            Core.Log.info("[Equipment] 冷却字段校准成功：字段", field, "（A001 基准读回", readback, "）")
            return field
        end
    end
    Core.Log.warn("[Equipment] 冷却字段校准失败（候选字段读回均不符基准），japi 冷却缩减走施法重挂兜底")
    _japiCdrUsable = false
    return nil
end

---把冷却缩减写进英雄 Q/W/E/R 技能实例的冷却数据（japi EX 接口，写后读回验证）
---@param hero unit
---@param cdr number 冷却缩减百分比 0..maxCooldownReduction
local function applyAbilityCooldowns(hero, cdr)
    if Core.japi == nil
        or type(Core.japi.EXGetUnitAbility) ~= "function"
        or type(Core.japi.EXSetAbilityDataReal) ~= "function" then
        _japiCdrUsable = false
        return
    end
    local field = calibrateCooldownField(hero)
    if field == nil then
        return
    end
    local ratio = 1 - math.min(cdr, EquipConfig.maxCooldownReduction) / 100
    for abilId, baseCd in Core.Util.safePairs(Config.skillCooldowns or {}) do
        local abil = Core.japi.EXGetUnitAbility(hero, Core.Util.s2id(abilId))
        if abil ~= nil and abil ~= 0 then
            local target = baseCd * ratio
            local ok = pcall(Core.japi.EXSetAbilityDataReal, abil, 1, field, target)
            -- 写后读回验证：一次不符即告警并停用 japi 通道（后续走施法重挂兜底）
            if ok then
                local readOk, readback = pcall(Core.japi.EXGetAbilityDataReal, abil, 1, field)
                if not readOk or type(readback) ~= "number" or math.abs(readback - target) > 0.05 then
                    _japiCdrUsable = false
                    Core.Log.warn("[Equipment] japi 冷却写入读回不符（字段", field, "），停用 japi 通道改走兜底")
                    return
                end
            else
                _japiCdrUsable = false
                return
            end
        end
    end
    _japiCdrUsable = true
end

---把聚合后的装备属性应用到英雄身上（幂等，可重复刷新）
---@param pid integer
function Equipment.applyHeroStats(pid)
    local data = _players[pid]
    if data == nil or data.hero == nil then
        return
    end
    local hero = data.hero
    if not (hero ~= nil and hero ~= 0) then
        return
    end
    local s = buildStats(pid)

    -- 1. 三维属性：永久基础值 + 差量跟踪（与 -up 强化同一通道）
    --    注意：本引擎 SetHeroStr(h, v, false) 是“临时总值=v”语义而非加绿字，
    --    直接传装备值会把英雄本体属性抹掉，故必须走永久模式写差量
    local applied = _appliedAttrs[pid] or { str = 0, agi = 0, int = 0 }
    if s.str ~= applied.str then
        Core.jass.SetHeroStr(hero, (Core.jass.GetHeroStr(hero, false) or 0) + s.str - applied.str, true)
    end
    if s.agi ~= applied.agi then
        Core.jass.SetHeroAgi(hero, (Core.jass.GetHeroAgi(hero, false) or 0) + s.agi - applied.agi, true)
    end
    if s.int ~= applied.int then
        Core.jass.SetHeroInt(hero, (Core.jass.GetHeroInt(hero, false) or 0) + s.int - applied.int, true)
    end
    _appliedAttrs[pid] = { str = s.str, agi = s.agi, int = s.int }

    -- 2. 最大生命（增量法：兼容英雄升级/强化的原生成长，不会覆盖）
    local prevHp = _appliedHp[pid] or 0
    if s.hp ~= prevHp then
        local curMax = Core.Unit.getMaxHp(hero)
        local newMax = math.max(1, curMax - prevHp + s.hp)
        Core.Unit.setMaxHp(hero, newMax, false)
        if Core.Unit.getHp(hero) > newMax then
            Core.Unit.setHp(hero, newMax)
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
            primaryVal = Core.jass.GetHeroInt(hero, false) or 0
        elseif primary == "agi" then
            primaryVal = Core.jass.GetHeroAgi(hero, false) or 0
        else
            primaryVal = Core.jass.GetHeroStr(hero, false) or 0
        end
        Core.Unit.setBaseDamage(hero, baseline.dmg + s.dmg + primaryVal * 2)
    end

    -- 4. 护甲（原生物品护甲技能组合）
    applyArmorAbilities(hero, s.armor)

    -- 5. 移速（基线 + 装备加值，封顶引擎上限）
    if baseline ~= nil then
        Core.jass.SetUnitMoveSpeed(hero, math.min(EquipConfig.maxMoveSpeed, baseline.spd + s.spd))
    end

    -- 6. 冷却缩减（写回 Q/W/E/R 技能实例的冷却数据）
    applyAbilityCooldowns(hero, s.cdr)
end

---读取英雄总攻击力估算（0x12 基础攻击已含主属性显式加成，仅需补骰子均值），用于暴击/吸血结算
---@param hero unit
---@return number
local function computeAttackPower(hero)
    local base = Core.Unit.getState(hero, Core.jass.ConvertUnitState(0x12))
    return base + 2.5
end

---读取英雄当前武器附魔元素（weapon 部位装备的 enchant 字段；无附魔返回 nil）
---@param hero unit
---@return string|nil "fire"|"frost"|nil
function Equipment.getWeaponEnchant(hero)
    if hero == nil or hero == 0 then
        return nil
    end
    local pid = _pidByHero[hero]
    local data = pid ~= nil and _players[pid] or nil
    local weaponId = data ~= nil and data.equipped.weapon or nil
    local cfg = weaponId ~= nil and EquipConfig.itemById[weaponId] or nil
    return cfg ~= nil and cfg.enchant or nil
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
        x, y = Core.Unit.getXY(hero)
    end
    Core.Effect.floatText("法术暴击!", x, y, { r = 80, g = 170, b = 255, size = 0.036, lifespan = 2.0 })
    return mult
end

---玩家英雄注册（英雄创建成功后调用，记录属性基线并做首次应用）
---@param p player
---@param hero unit
function Equipment.registerHero(p, hero)
    if p == nil or hero == nil or hero == 0 then
        return
    end
    local pid = Core.jass.GetPlayerId(p)
    local data = getData(p)
    data.hero = hero
    _pidByHero[hero] = pid
    _heroBaseline[hero] = {
        spd = Core.jass.GetUnitMoveSpeed(hero) or 280,
        dmg = Core.Unit.getState(hero, Core.jass.ConvertUnitState(0x12)),
    }
    _appliedHp[pid] = nil
    _appliedAttrs[pid] = nil
    Equipment.applyHeroStats(pid)
    Core.Log.info("[Equipment] 玩家", pid, "英雄装备系统已挂接")
end

---英雄复活后刷新装备属性（防御性重放，确保死亡/复活不丢失加成）
---@param p player
function Equipment.onHeroRevived(p)
    if p == nil then
        return
    end
    local pid = Core.jass.GetPlayerId(p)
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
    return buildStats(Core.jass.GetPlayerId(p))
end

---读取玩家装备数据（背包/穿戴位，装备面板展示用；只读，请勿在异步回调中修改）
---@param p player
---@return table|nil
function Equipment.getPlayerData(p)
    if p == nil then
        return nil
    end
    return _players[Core.jass.GetPlayerId(p)]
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
    local pid = Core.jass.GetPlayerId(p)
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

---统计背包中某装备数量
local function countInBag(data, itemId)
    local cnt = 0
    for i = 1, #data.bag do
        if data.bag[i] == itemId then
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
            local id = data.bag[i]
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
        -- 从背包尾部移除 3 件同名装备
        local removed = 0
        for i = #data.bag, 1, -1 do
            if data.bag[i] == mergedId then
                table.remove(data.bag, i)
                removed = removed + 1
                if removed >= 3 then
                    break
                end
            end
        end
        data.bag[#data.bag + 1] = cfg.up

        local upCfg = EquipConfig.itemById[cfg.up]
        Core.Player.broadcast(
            Core.Util.colorText("66ff66", string.format(
                "【合成】%s 将 %s ×3 合成为 %s！", playerName(p), cfg.name, upCfg.name)),
            6
        )
        if data.hero ~= nil and Core.Unit.isAlive(data.hero) then
            local hx, hy = Core.Unit.getXY(data.hero)
            Core.Effect.burst(VFX_DROP, hx, hy)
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
        Core.Player.addGold(p, gold)
        Core.Player.msg(
            p,
            Core.Util.colorText("ff9933", string.format("背包已满，%s 自动折算为 %d 金币。", cfg.name, gold)),
            5
        )
        return nil
    end

    data.bag[#data.bag + 1] = itemId
    tryMergeChain(p, data)
    return data.bag[#data.bag] or itemId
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
    local itemId = data.bag[idx]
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
    local oldId = data.equipped[slotKey]
    if oldId ~= nil then
        data.bag[idx] = oldId
    else
        table.remove(data.bag, idx)
    end
    data.equipped[slotKey] = itemId
    -- 换下的装备可能凑齐三件合成
    tryMergeChain(p, data)
    Equipment.applyHeroStats(Core.jass.GetPlayerId(p))

    if data.hero ~= nil and Core.Unit.isAlive(data.hero) then
        local hx, hy = Core.Unit.getXY(data.hero)
        Core.Effect.burst(VFX_DROP, hx, hy)
    end
    Core.Player.msg(p, Core.Util.colorText("66ff66", string.format("已装备 %s 到 [%s]。",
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
    local itemId = data.equipped[slotKey]
    if itemId == nil then
        return false
    end
    if #data.bag >= EquipConfig.bagSize then
        Core.Player.msg(p, Core.Util.colorText("ff6666", "背包已满，无法卸下装备！"), 4)
        return false
    end
    data.equipped[slotKey] = nil
    data.bag[#data.bag + 1] = itemId
    -- 卸下的装备可能凑齐三件合成（如身上 1 件 + 背包 2 件）
    tryMergeChain(p, data)
    Equipment.applyHeroStats(Core.jass.GetPlayerId(p))
    local cfg = EquipConfig.itemById[itemId]
    Core.Player.msg(p, Core.Util.colorText("ffaa33", string.format("已卸下 %s。", cfg ~= nil and cfg.name or slotKey)), 4)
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
            local cfg = EquipConfig.itemById[data.bag[idx]]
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
        Core.Player.msg(p, Core.Util.colorText("66ff66", string.format("一键穿戴了 %d 件装备。", count)), 4)
    else
        Core.Player.msg(p, Core.Util.colorText("cccccc", "背包中没有可以穿戴到空部位的装备。"), 4)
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
    local itemId = data.bag[idx]
    local cfg = itemId ~= nil and EquipConfig.itemById[itemId] or nil
    if cfg == nil then
        return false
    end
    table.remove(data.bag, idx)
    local gold = math.floor(cfg.price * EquipConfig.sellRatio)
    Core.Player.addGold(p, gold)
    Core.Player.msg(p, Core.Util.colorText("ffdd44",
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
    if not Core.Player.spendGold(p, cfg.price) then
        Core.Player.msg(p, Core.Util.colorText("ff6666", string.format("金币不足（需要 %d 金币）。", cfg.price)), 4)
        return false
    end
    local finalId = Equipment.acquire(p, itemId)
    if finalId == nil then
        return true -- 折算金币成功
    end
    local hero = getData(p).hero
    if hero ~= nil and Core.Unit.isAlive(hero) then
        local hx, hy = Core.Unit.getXY(hero)
        Core.Effect.floatText("-" .. cfg.price .. "G", hx, hy, { r = 255, g = 200, b = 60 })
    end
    Core.Player.msg(p, Core.Util.colorText("66ff66", string.format("购买 %s 成功，已放入背包（-eq 打开装备面板穿戴）。",
        coloredName(cfg, true))), 4)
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
            ids[#ids + 1] = pool[math.random(#pool)].id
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
        local owner = Core.jass.GetOwningPlayer(killerUnit)
        if owner ~= nil and Core.jass.GetPlayerController(owner) == Core.jass.MAP_CONTROL_USER then
            p = owner
        end
    end
    if p == nil then
        -- 击杀者非玩家（箭塔/AI）时随机分配给一名在线玩家
        local users = Core.Player.activeUsers()
        if #users > 0 then
            p = users[math.random(#users)]
        end
    end
    if p == nil then
        return
    end

    local ids = rollDropIds(kind)
    if ids == nil then
        return
    end
    for i = 1, #ids do
        local cfg = EquipConfig.itemById[ids[i]]
        local finalId = Equipment.acquire(p, ids[i])
        if cfg ~= nil and cfg.rarity >= 4 then
            local dx, dy = 0, 0
            if _dyingUnit ~= nil then
                dx, dy = Core.Unit.getXY(_dyingUnit)
            end
            Core.Effect.burst(VFX_DROP, dx, dy)
            Core.Player.broadcast(Core.Util.colorText("ffaa00",
                string.format("【稀有掉落】%s 获得 %s！", playerName(p), coloredName(cfg, true))), 7)
        elseif cfg ~= nil and cfg.rarity == 3 then
            Core.Player.msg(p, Core.Util.colorText("66ccff",
                string.format("获得 %s（三合一可自动合成）", coloredName(cfg, true))), 5)
        end
        if finalId ~= nil and finalId ~= ids[i] then
            -- 触发了链式合成，额外提示
            local upCfg = EquipConfig.itemById[finalId]
            if upCfg ~= nil and upCfg.rarity >= 4 then
                Core.Player.broadcast(Core.Util.colorText("ffaa00",
                    string.format("【稀有装备】%s 合成出 %s！", playerName(p), coloredName(upCfg, true))), 7)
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
    if s.cdr then parts[#parts + 1] = "冷却-" .. s.cdr .. "%" end
    if s.leech then parts[#parts + 1] = "吸血+" .. s.leech .. "%" end
    if s.thorn then parts[#parts + 1] = "反伤+" .. s.thorn end
    if s.cleave then parts[#parts + 1] = "顺劈+" .. s.cleave .. "%" end
    if (s.split or 0) > 0 then parts[#parts + 1] = "分裂箭+" .. s.split end
    if cfg.enchant then
        local elName = cfg.enchant == "fire" and "火" or "冰"
        parts[#parts + 1] = "|cffff8844附魔:" .. elName .. "|r(攻击附加" .. elName .. "元素)"
    end
    if s.regen then parts[#parts + 1] = "回复+" .. s.regen .. "/秒" end
    if cfg.up then
        local upCfg = EquipConfig.itemById[cfg.up]
        parts[#parts + 1] = "×3合成:" .. (upCfg ~= nil and upCfg.name or "?")
    end
    return table.concat(parts, "  ")
end

---构建装备悬浮提示（标题 + 多行正文），供装备面板使用
---@param itemId string
---@param extraHint string|nil 附加操作提示
---@return string title, string body
function Equipment.buildTooltip(itemId, extraHint)
    local cfg = EquipConfig.itemById[itemId]
    if cfg == nil then
        return "", ""
    end
    local rarity = EquipConfig.rarities[cfg.rarity] or EquipConfig.rarities[1]
    local title = Core.Util.colorText(rarity.color, "[" .. rarity.name .. "] " .. cfg.name)
        .. "  |cffaaaaaa" .. (EquipConfig.slotNames[cfg.slot] or "") .. "|r"

    local lines = { Equipment.buildStatDesc(cfg), "|cffaaaaaa价值 " .. cfg.price .. " 金币|r" }
    if cfg.up then
        local upCfg = EquipConfig.itemById[cfg.up]
        lines[#lines + 1] = "|cff66ff66集齐 3 件自动合成 → " .. (upCfg ~= nil and upCfg.name or "?") .. "|r"
    end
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

---刷新多面板最高战力显示（由 defense 创建的第 7 行）
local function refreshBoardScore()
    local board = Defense.state.board
    if board == nil then
        return
    end
    local bestScore, bestName = 0, "-"
    for pid, data in Core.Util.safePairs(_players) do
        local score = Equipment.getScore(data.player)
        if score > bestScore then
            bestScore = score
            bestName = playerName(data.player)
        end
    end
    if bestScore > 0 then
        board:setCell(7, 2, string.format("%d (%s)", bestScore, bestName))
    end
end

---每秒结算装备回复
local function regenTick()
    if Defense.state.isGameOver then
        return false
    end
    for pid in Core.Util.safePairs(_players) do
        local data = _players[pid]
        if data.hero ~= nil and Core.Unit.isAlive(data.hero) then
            local s = buildStats(pid)
            if s.regen > 0 then
                Core.Unit.heal(data.hero, s.regen)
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
local function onUnitDamaged()
    if Defense.state.isGameOver or _guardDepth > 0 then
        return
    end
    local source = Core.jass.GetEventDamageSource()
    local pid = source ~= nil and _pidByHero[source] or nil
    if pid == nil then
        return
    end
    local target = Core.jass.GetTriggerUnit()
    local amount = Core.jass.GetEventDamage() or 0
    if amount <= 0
        or not Core.Unit.isAlive(source)
        or not Core.Unit.isAlive(target)
        or not Core.Unit.isEnemy(target, Core.jass.GetOwningPlayer(source)) then
        return
    end
    local s = buildStats(pid)

    -- 武器附魔（元素反应）：普攻命中附着元素；异属性附着可触发融化/灵息加伤
    local enchant = Equipment.getWeaponEnchant(source)
    if enchant ~= nil then
        local mult = Elements.beforeDamage(target, enchant)
        if mult > 1 then
            Damage.fire {
                source = source, target = target,
                amount = amount * (mult - 1),
                type = Damage.TYPE_PHYSICAL, silent = true,
            }
        end
        Elements.afterDamage(target, enchant)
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
            type = Damage.TYPE_PHYSICAL, silent = true,
        }
        local tx, ty = Core.Unit.getXY(target)
        Core.Effect.burst(VFX_CRIT_HIT, tx, ty)
        Core.Effect.floatText(string.format("物理暴击 %d!", math.floor(bonus)), tx, ty,
            { r = 255, g = 70, b = 70, size = 0.034, lifespan = 2.0 })
    end

    -- 顺劈（AOE）：普攻落地时对目标周围敌人溅射该比例的实际落地伤害（经框架统一出口）
    if (s.cleave or 0) > 0 then
        local splash = amount * s.cleave / 100
        if splash >= 1 then
            local tx2, ty2 = Core.Unit.getXY(target)
            local sourceOwner = Core.jass.GetOwningPlayer(source)
            local targets = Core.Unit.enumInRange(tx2, ty2, EquipConfig.cleaveRadius, function(u)
                return u ~= target
                    and Core.Unit.isAlive(u)
                    and not Core.Unit.isStructure(u)
                    and Core.Unit.isEnemy(u, sourceOwner)
            end)
            for i = 1, #targets do
                Damage.fire {
                    source = source, target = targets[i],
                    amount = splash,
                    type = Damage.TYPE_PHYSICAL, silent = true,
                }
            end
            if #targets > 0 then
                Core.Effect.burst(VFX_CLEAVE_HIT, tx2, ty2)
                Core.Effect.floatText(string.format("顺劈 %d", math.floor(splash)), tx2, ty2,
                    { r = 255, g = 170, b = 60, size = 0.018 })
            end
        end
    end

    -- 分裂箭（AOE）：远程普攻向目标周围最近的敌人各射一支（经统一伤害框架，确定性选目标）
    if (s.split or 0) > 0 then
        local splitDmg = amount * EquipConfig.splitRatio
        if splitDmg >= 1 then
            local tx3, ty3 = Core.Unit.getXY(target)
            local sourceOwner = Core.jass.GetOwningPlayer(source)
            local targets = Damage.pickNearestEnemies(tx3, ty3, EquipConfig.splitRadius,
                s.split, sourceOwner, target)
            local sx, sy = Core.Unit.getXY(source)
            for i = 1, #targets do
                -- 分裂箭视觉：从射手指向分裂目标的方向性刃光
                local px, py = Core.Unit.getXY(targets[i])
                local deg = Core.Util.angleBetween(sx, sy, px, py)
                Core.Effect.timed(VFX_SPLIT_ARROW, px, py, 0.45,
                    { scale = 0.8, yawDeg = deg })
                Damage.fire {
                    source = source, target = targets[i],
                    amount = splitDmg,
                    type = Damage.TYPE_PHYSICAL, silent = true,
                }
            end
            if #targets > 0 then
                Core.Effect.floatText(string.format("分裂 x%d", #targets), tx3, ty3,
                    { r = 170, g = 220, b = 255, size = 0.018 })
            end
        end
    end
end

---攻击事件结算：仅处理英雄被攻击时的反伤（敌方 AI 不会取消攻击，无刷取风险）
local function onUnitAttacked(attackedUnit, attackerUnit)
    if Defense.state.isGameOver then
        return
    end

    local defPid = attackedUnit ~= nil and _pidByHero[attackedUnit] or nil
    if defPid ~= nil
        and Core.Unit.isAlive(attackedUnit)
        and Core.Unit.isAlive(attackerUnit)
        and Core.Unit.isEnemy(attackerUnit, Core.jass.GetOwningPlayer(attackedUnit)) then
        local s = buildStats(defPid)
        if s.thorn > 0 then
            Damage.fire {
                source = attackedUnit, target = attackerUnit,
                amount = s.thorn,
                type = Damage.TYPE_MAGIC, silent = true,
            }
            local ax, ay = Core.Unit.getXY(attackerUnit)
            Core.Effect.floatText(string.format("反伤 %d", math.floor(s.thorn)), ax, ay,
                { r = 200, g = 120, b = 255, size = 0.019 })
        end
    end
end

---@type trigger|nil 伤害事件触发器（怪物生成时经 watchUnit 注册）
local _damageTrig = nil

---把敌方单位注册进伤害事件监听（物理暴击/吸血的落地结算依赖此事件）
---waves / enemy_base / events 在生成怪物后调用
---@param u unit
function Equipment.watchUnit(u)
    if u ~= nil and u ~= 0 and _damageTrig ~= nil
        and type(Core.jass.TriggerRegisterUnitEvent) == "function"
        and Core.jass.EVENT_UNIT_DAMAGED ~= nil then
        pcall(Core.jass.TriggerRegisterUnitEvent, _damageTrig, u, Core.jass.EVENT_UNIT_DAMAGED)
    end
end

---初始化装备系统（事件、同步通道与定时器）
function Equipment.init()
    if _inited then
        return
    end
    _inited = true

    -- 向统一伤害框架注入属性查询通道（暴击/吸血/攻击力估算共用一套计算）
    Damage.bind(buildStats, Equipment.getHeroPid, computeAttackPower)

    -- 冷却缩减兜底：japi 写技能实例冷却在部分环境不生效/提示不刷新，
    -- 施法成功后按缩减比例提前「移除+重挂」技能清除冷却（数值确定生效）
    -- 例：8s 技能 + 25% CDR → 6s 时重挂，实际冷却 6s；重复施法取消旧计划、按最后一次施法计时
    ---@type table<unit, table<string, CoreTimerHandle>>
    local cdRefreshPlans = {}
    Core.Event.onSpellEffect(nil, function(caster, abilId)
        -- japi 冷却通道可用时不做兜底（英雄注册时已完成字段校准）
        if _japiCdrUsable ~= false then
            return
        end
        local pid = _pidByHero[caster]
        if pid == nil then
            return
        end
        local idStr = Core.Util.id2s(abilId)
        local baseCd = Config.skillCooldowns ~= nil and Config.skillCooldowns[idStr] or nil
        if baseCd == nil then
            return
        end
        local s = buildStats(pid)
        local cdr = math.min(s.cdr or 0, EquipConfig.maxCooldownReduction)
        if cdr <= 0 then
            return
        end
        local plans = cdRefreshPlans[caster]
        if plans == nil then
            plans = {}
            cdRefreshPlans[caster] = plans
        end
        local prev = plans[idStr]
        if prev ~= nil and prev.cancel ~= nil then
            prev.cancel()
        end
        plans[idStr] = Core.Timer.after(baseCd * (1 - cdr / 100), function()
            plans[idStr] = nil
            if Defense.state.isGameOver or not Core.Unit.isAlive(caster) then
                return
            end
            Core.jass.UnitRemoveAbility(caster, abilId)
            Core.jass.UnitAddAbility(caster, abilId)
        end)
    end)
    Core.Event.onUnitDeath(function(dyingUnit)
        cdRefreshPlans[dyingUnit] = nil
    end)

    Core.Event.onUnitAttacked(onUnitAttacked)
    Core.Event.onHeroLevelUp(function(hero)
        local pid = _pidByHero[hero]
        if pid ~= nil then
            -- 增量法自动吸收升级带来的原生成长
            Equipment.applyHeroStats(pid)
        end
    end)
    -- 圣炎灵盾等临时护甲技能移除后，重新断言装备护甲
    Core.Event.on("eq_armor_restore", function(hero)
        local pid = _pidByHero[hero]
        if pid ~= nil and _players[pid] ~= nil then
            applyArmorAbilities(hero, buildStats(pid).armor)
        end
    end)

    -- 伤害事件触发器：仅注册敌方单位（见 watchUnit），物理暴击/吸血落地结算
    if type(Core.jass.CreateTrigger) == "function"
        and type(Core.jass.TriggerRegisterUnitEvent) == "function"
        and Core.jass.EVENT_UNIT_DAMAGED ~= nil then
        _damageTrig = Core.jass.CreateTrigger()
        Core.jass.TriggerAddAction(_damageTrig, onUnitDamaged)
    end

    Core.Sync.on("eqWear", function(p, payload)
        Equipment.wearFromBag(p, tonumber(payload))
    end)
    Core.Sync.on("eqWearAll", function(p)
        Equipment.wearAll(p)
    end)
    Core.Sync.on("eqUnwear", function(p, payload)
        Equipment.unwear(p, tostring(payload))
    end)
    Core.Sync.on("eqSell", function(p, payload)
        Equipment.sellFromBag(p, tonumber(payload))
    end)
    Core.Sync.on("eqEnhance", function(p, payload)
        Equipment.enhanceSlot(p, tostring(payload or ""))
    end)

    Core.Timer.every(1.0, regenTick)
    Core.Timer.every(2.0, refreshBoardScore)

    Core.Log.info("[Equipment] 装备系统初始化完成，目录装备数:", #EquipConfig.items)
end

return Equipment
