---元素附魔与反应模块（简化版原神式反应）
---技能/附魔武器为伤害附加火/冰元素；元素伤害命中敌人附着对应元素 buff（6 秒，重复命中刷新），
---异属性伤害触发反应：
---  火 buff + 冰伤害（或反向）→ 融化：该次伤害 ×2.0
---  任意元素 buff + 无属性伤害 → 灵息：该次伤害 ×1.15
---同一单位 6 秒内只能承受一次反应（反应内部冷却）；反应消耗已附着元素
---无属性伤害不附着元素；同属性重复命中只刷新附着时长，不触发反应

local Core = require "core.init"
local Defense = require "game.defense"

---@class GameElements
local Elements = {}

---buff 持续时间（秒，重复命中刷新）
local BUFF_DURATION = 6.0
---反应内部冷却（秒，每单位独立）
local REACTION_ICD = 6.0
---融化倍率（火↔冰互触）
local MELT_MULT = 2.0
---灵息倍率（元素 buff + 无属性伤害）
local NEUTRAL_MULT = 1.15

---元素 buff 显示特效（附着时短暂播放）
Elements.buffFx = {
    fire = [[Abilities\Spells\Human\FlameStrike\FlameStrikeEmbers.mdx]],
    frost = [[Abilities\Spells\Other\FrostDamage\FrostDamage.mdx]],
}

---反应特效（触发瞬间爆裂）
local REACTION_FX = {
    melt = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget.mdx]],
    neutral = [[Abilities\Spells\Human\HolyBolt\HolyBoltSpecialArt.mdx]],
}

---@type table<unit, { element:string, expire:number, fxToken:integer }> 元素附着状态
local _buffs = {}
---@type table<unit, number> 反应内部冷却截止（os.clock 秒）
local _icd = {}
local _fxTokenSeq = 0
local _inited = false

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
        -- 无属性 + 元素附着 → 灵息
        consumeBuff(target, buff)
        Core.Effect.timed(REACTION_FX.neutral, x, y, 0.9, 1.2)
        Core.Effect.floatText("灵息 +15%!", x, y, { r = 255, g = 240, b = 150, size = 0.026, lifespan = 2.0 })
        return NEUTRAL_MULT
    elseif el ~= buff.element then
        -- 火↔冰 → 融化
        consumeBuff(target, buff)
        Core.Effect.timed(REACTION_FX.melt, x, y, 1.1, 1.5)
        Core.Effect.floatText("融化 x2!", x, y, { r = 255, g = 120, b = 60, size = 0.030, lifespan = 2.2 })
        return MELT_MULT
    end
    return 1 -- 同属性：只刷新附着
end

---伤害出口：附着/刷新元素（无属性不附着；反应已消耗附着时仍会附着新元素）
---@param target unit
---@param element string|nil
function Elements.afterDamage(target, element)
    if element == nil or element == "none" or not canReact(target) then
        return
    end
    local now = os.clock()
    _fxTokenSeq = _fxTokenSeq + 1
    _buffs[target] = { element = element, expire = now + BUFF_DURATION, fxToken = _fxTokenSeq }
    local token = _fxTokenSeq
    local fx = Elements.buffFx[element]
    if fx ~= nil then
        Core.Effect.onUnit(fx, target, "chest", 1.6)
    end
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

---初始化：死亡清理
function Elements.init()
    if _inited then
        return
    end
    _inited = true

    Core.Event.onUnitDeath(function(dyingUnit)
        _buffs[dyingUnit] = nil
        _icd[dyingUnit] = nil
    end)

    Core.Log.info("[Elements] 元素反应已启用：火/冰附着，融化x2 / 灵息+15%，反应间隔 6 秒")
end

return Elements
