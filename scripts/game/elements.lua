---元素附魔与反应模块（简化版原神式反应，五系完整矩阵）
---元素：火(fire) / 冰(frost) / 水(water) / 雷(thunder) / 光(light)
---技能/附魔武器为伤害附加元素；元素伤害命中敌人附着对应元素 buff（6 秒，重复命中刷新），
---异属性伤害触发两两反应（详见 REACTIONS 表：融化/蒸发/超载/感电/冻结/超导/燎原/极光/圣泉/天罚），
---无属性伤害命中任意附着元素 → 灵息 +15%。
---同一单位 6 秒内只能承受一次反应（反应内部冷却）；反应消耗已附着元素，新元素随后附着。
---无属性伤害不附着元素；同属性重复命中只刷新附着时长，不触发反应。

local Core = require "core.init"
local Defense = require "game.defense"

---@class GameElements
local Elements = {}

---buff 持续时间（秒，重复命中刷新）
local BUFF_DURATION = 6.0
---反应内部冷却（秒，每单位独立）
local REACTION_ICD = 6.0
---灵息倍率（元素 buff + 无属性伤害）
local NEUTRAL_MULT = 1.15

---元素定义（显示名 / 文字色 / 附着展示特效；特效均为项目已验证的 1.27a MPQ 路径）
local ELEMENTS = {
    fire = { name = "火", color = "ff6a3d", fx = [[Abilities\Spells\Human\FlameStrike\FlameStrikeEmbers.mdx]] },
    frost = { name = "冰", color = "7ad8ff", fx = [[Abilities\Spells\Other\FrostDamage\FrostDamage.mdx]] },
    water = { name = "水", color = "4fa8ff", fx = [[Abilities\Spells\Other\BreathOfFrost\BreathOfFrostMissile.mdx]] },
    thunder = { name = "雷", color = "ffe45c", fx = [[Abilities\Spells\Other\Monsoon\MonsoonBoltTarget.mdx]] },
    light = { name = "光", color = "fff3b0", fx = [[Abilities\Spells\Human\HolyBolt\HolyBoltSpecialArt.mdx]] },
}

---两两反应表：键为元素对（两元素名按字母序 "a+b"），值 = 名称/倍率/特效/文字色/冻结秒
---特效取自 skills.lua 已验证路径池
local REACTIONS = {
    ["fire+frost"] = { name = "融化", mult = 2.0, color = "ff88cc",
        fx = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget.mdx]] },
    ["fire+water"] = { name = "蒸发", mult = 1.8, color = "ffd9a0",
        fx = [[Abilities\Spells\Other\Incinerate\FireLordDeathExplode.mdx]] },
    ["fire+thunder"] = { name = "超载", mult = 1.7, color = "ffab4a",
        fx = [[Abilities\Spells\Human\FlameStrike\FlameStrike1.mdx]] },
    ["frost+water"] = { name = "冻结", mult = 1.5, color = "a8dcff", freeze = 0.7,
        fx = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget.mdx]] },
    ["frost+thunder"] = { name = "超导", mult = 1.6, color = "9adfff",
        fx = [[Abilities\Spells\Other\FrostDamage\FrostDamage.mdx]] },
    ["light+frost"] = { name = "极光", mult = 1.5, color = "c9f2ff",
        fx = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget.mdx]] },
    ["light+fire"] = { name = "燎原", mult = 1.6, color = "ffe08a",
        fx = [[Abilities\Spells\Human\FlameStrike\FlameStrikeTarget.mdx]] },
    ["light+thunder"] = { name = "天罚", mult = 1.8, color = "fff6c9",
        fx = [[Abilities\Spells\NightElf\Starfall\StarfallTarget.mdx]] },
    ["light+water"] = { name = "圣泉", mult = 1.5, color = "dff4ff",
        fx = [[Abilities\Spells\Human\HolyBolt\HolyBoltSpecialArt.mdx]] },
    ["thunder+water"] = { name = "感电", mult = 1.7, color = "cfe6ff",
        fx = [[Abilities\Spells\Other\Monsoon\MonsoonBoltTarget.mdx]] },
}

---反应特效（灵息专用）
local REACTION_NEUTRAL_FX = [[Abilities\Spells\Human\HolyBolt\HolyBoltSpecialArt.mdx]]

---@type table<unit, { element:string, expire:number, fxToken:integer }> 元素附着状态
local _buffs = {}
---@type table<unit, number> 反应内部冷却截止（os.clock 秒）
local _icd = {}
---@type table<unit, boolean> 处于冻结状态的单位（死亡清理用）
local _frozen = {}
---@type table<unit, boolean> 附着光环计时器运行标记
local _auraRunning = {}
local AURA_REFRESH = 1.4 -- 附着特效刷新间隔（秒）
local _fxTokenSeq = 0
local _inited = false

---元素定义与反应表对外只读暴露（供文案/UI/未来模块查询）
Elements.ELEMENTS = ELEMENTS

---查询两元素的反应定义（无反应返回 nil）
---@param a string 元素A
---@param b string 元素B
---@return table|nil
function Elements.getReaction(a, b)
    if a == nil or b == nil or a == b or a == "none" or b == "none" then
        return nil
    end
    local lo, hi = a, b
    if lo > hi then
        lo, hi = hi, lo
    end
    return REACTIONS[lo .. "+" .. hi]
end

---单位是否可承受元素反应（存活非建筑、游戏未结束）
---@param target unit
---@return boolean
local function canReact(target)
    return not Defense.state.isGameOver
        and Core.Unit.isAlive(target)
        and not Core.Unit.isStructure(target)
end

---消耗附着元素并设置反应冷却
---@param target unit
---@param buff table
local function consumeBuff(target, buff)
    _buffs[target] = nil
    _icd[target] = os.clock() + REACTION_ICD
end

---短暂冻结（水+冰反应附加；到期解冻，死亡清理兜底）
---@param target unit
---@param seconds number
local function applyFreeze(target, seconds)
    if _frozen[target] then
        return
    end
    _frozen[target] = true
    Core.jass.PauseUnit(target, true)
    Core.Timer.after(seconds, function()
        _frozen[target] = nil
        if target ~= nil and target ~= 0 then
            Core.jass.PauseUnit(target, false)
        end
    end)
end

---"rrggbb" 颜色码转 r/g/b 数值
---@param hex string
---@return integer r, integer g, integer b
local function startAuraTimer(target)
    if _auraRunning[target] then
        return
    end
    _auraRunning[target] = true
    Core.Timer.every(AURA_REFRESH, function()
        local buff = _buffs[target]
        if buff == nil or not Core.Unit.isAlive(target) or os.clock() >= buff.expire + 0.3 then
            _auraRunning[target] = nil
            return false
        end
        local def = ELEMENTS[buff.element]
        if def ~= nil and def.fx ~= nil then
            Core.Effect.onUnit(def.fx, target, "chest", AURA_REFRESH + 0.2)
        end
    end)
end

local function hexToRgb(hex)
    return tonumber(string.sub(hex, 1, 2), 16) or 255,
        tonumber(string.sub(hex, 3, 4), 16) or 200,
        tonumber(string.sub(hex, 5, 6), 16) or 80
end

---伤害入口：结算元素反应，返回该次伤害倍率（1 = 无反应）
---@param target unit 受击单位
---@param element string|nil 伤害元素（nil = 无属性，可触发灵息）
---@return number
function Elements.beforeDamage(target, element)
    if not canReact(target) then
        return 1
    end
    local el = element or "none"
    local buff = _buffs[target]
    if buff == nil or os.clock() >= buff.expire then
        return 1
    end

    local now = os.clock()
    if _icd[target] ~= nil and now < _icd[target] then
        return 1 -- 反应冷却中：异属性伤害暂不触发反应
    end

    local x, y = Core.Unit.getXY(target)
    if el == "none" then
        -- 无属性 + 任意元素附着 → 灵息
        consumeBuff(target, buff)
        Core.Effect.timed(REACTION_NEUTRAL_FX, x, y, 0.9, 1.2)
        Core.Effect.floatText("灵息 +15%!", x, y, { r = 255, g = 240, b = 150, size = 0.026, lifespan = 2.0 })
        return NEUTRAL_MULT
    end

    local reaction = Elements.getReaction(buff.element, el)
    if reaction == nil then
        return 1 -- 无反应定义的元素对：共存不触发
    end
    consumeBuff(target, buff)
    Core.Effect.timed(reaction.fx, x, y, 1.1, 1.4)
    local cr, cg, cb = hexToRgb(reaction.color)
    Core.Effect.floatText(
        string.format("%s x%.1f!", reaction.name, reaction.mult),
        x, y, { r = cr, g = cg, b = cb, size = 0.028, lifespan = 2.2 })
    if reaction.freeze ~= nil and reaction.freeze > 0 then
        applyFreeze(target, reaction.freeze)
    end
    return reaction.mult
end

---伤害出口：附着/刷新元素（无属性不附着；反应已消耗旧附着时新元素随后附着）
---@param target unit
---@param element string|nil
function Elements.afterDamage(target, element)
    if element == nil or element == "none" or ELEMENTS[element] == nil or not canReact(target) then
        return
    end
    _fxTokenSeq = _fxTokenSeq + 1
    _buffs[target] = { element = element, expire = os.clock() + BUFF_DURATION, fxToken = _fxTokenSeq }
    local fx = ELEMENTS[element].fx
    if fx ~= nil then
        Core.Effect.onUnit(fx, target, "chest", 1.6)
    end
    startAuraTimer(target)
end

---读取单位当前附着元素（调试/展示用）
---@param target unit
---@return string|nil
function Elements.getBuff(target)
    local buff = _buffs[target]
    if buff ~= nil and os.clock() < buff.expire then
        return buff.element
    end
    return nil
end

---初始化：死亡清理（附着/冷却/冻结兜底解冻）
function Elements.init()
    if _inited then
        return
    end
    _inited = true

    Core.Event.onUnitDeath(function(dyingUnit)
        _buffs[dyingUnit] = nil
        _icd[dyingUnit] = nil
        _auraRunning[dyingUnit] = nil
        if _frozen[dyingUnit] then
            _frozen[dyingUnit] = nil
            Core.jass.PauseUnit(dyingUnit, false)
        end
    end)

    Core.Log.info("[Elements] 元素反应已启用：火/冰/水/雷/光 五系附着，",
        "10 组两两反应 + 灵息+15%，反应间隔 6 秒")
end

return Elements
