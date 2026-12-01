---[L1] 元素附着与反应系统（类原神式反应，五系完整矩阵）
---元素：火(fire) / 冰(frost) / 水(water) / 雷(thunder) / 光(light)
---技能/附魔武器为伤害附加元素；元素伤害命中敌人附着对应元素 buff（6 秒，重复命中刷新），
---异属性伤害触发两两反应（详见 REACTIONS 表：融化/蒸发/超载/感电/冻结/超导/燎原/极光/圣泉/天罚），
---无属性伤害命中任意附着元素 → 灵息 +15%。
---同一单位 6 秒内只能承受一次反应（反应内部冷却）；反应消耗已附着元素，新元素随后附着。
---无属性伤害不附着元素；同属性重复命中只刷新附着时长，不触发反应。
---附着/冻结/反应冷却全部承载于 core.buff_manager（中心 tick 计时，联机确定性），
---反应触发时派发 ON_ELEMENT_REACT（维拉共鸣叠层 / 试炼碑计数 / 反应天赋的统一挂点）。

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local BuffManager = require "core.buff_manager"
local Defense = require "modules.defense"

---@class GameElements
local Elements = {}

---buff 持续时间（秒，重复命中刷新）
local BUFF_DURATION = 6.0
---反应内部冷却（秒，每单位独立）
local REACTION_ICD = 6.0
---灵息倍率（元素 buff + 无属性伤害）
local NEUTRAL_MULT = 1.15
---附着特效刷新间隔（秒）
local AURA_REFRESH = 1.4

---Buff key 常量（元素附着 / 反应冷却 / 冻结）
local KEY_ATTACH = "element_attach"
local KEY_ICD = "element_react_icd"
local KEY_FROZEN = "element_frozen"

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

---元素定义与反应表对外只读暴露（供文案/UI/未来模块查询）
Elements.ELEMENTS = ELEMENTS
Elements.REACTIONS = REACTIONS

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
        and Bridge.Unit.isAlive(target)
        and not Bridge.Unit.isStructure(target)
end

---读取单位当前附着的元素（nil = 无附着）
---@param target unit
---@return string|nil
local function getAttached(target)
    local handle = BuffManager.get(target, KEY_ATTACH)
    if handle ~= nil then
        return handle.data.element
    end
    return nil
end

---消耗附着元素并设置反应冷却（Buff 计时，联机确定性）
local function consumeBuff(target)
    BuffManager.remove(target, KEY_ATTACH)
    BuffManager.apply(target, { key = KEY_ICD, duration = REACTION_ICD })
end

---短暂冻结（水+冰反应附加；到期/死亡自动解冻，onDetach 兜底恢复）
---@param target unit
---@param seconds number
local function applyFreeze(target, seconds)
    if BuffManager.get(target, KEY_FROZEN) ~= nil then
        return
    end
    BuffManager.apply(target, {
        key = KEY_FROZEN,
        duration = seconds,
        onAttach = function(handle)
            Bridge.Unit.setPaused(handle.target, true)
        end,
        onDetach = function(handle)
            if Bridge.Unit.isAlive(handle.target) then
                Bridge.Unit.setPaused(handle.target, false)
            end
        end,
    })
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
    local attached = getAttached(target)
    if attached == nil then
        return 1
    end

    if BuffManager.get(target, KEY_ICD) ~= nil then
        return 1 -- 反应冷却中：异属性伤害暂不触发反应
    end

    local x, y = Bridge.Unit.getXY(target)
    if el == "none" then
        -- 无属性 + 任意元素附着 → 灵息
        consumeBuff(target)
        Bridge.Effect.timed(REACTION_NEUTRAL_FX, x, y, 0.9, 1.2)
        Bridge.Effect.floatText("灵息 +15%!", x, y, { r = 255, g = 240, b = 150, size = 0.026, lifespan = 2.0 })
        EventBus.emit("ON_ELEMENT_REACT", {
            target = target, triggerElement = "none", attachElement = attached,
            reaction = "灵息", mult = NEUTRAL_MULT, x = x, y = y,
        })
        return NEUTRAL_MULT
    end

    local reaction = Elements.getReaction(attached, el)
    if reaction == nil then
        return 1 -- 无反应定义的元素对：共存不触发
    end
    consumeBuff(target)
    Bridge.Effect.timed(reaction.fx, x, y, 1.1, 1.4)
    local cr, cg, cb = hexToRgb(reaction.color)
    Bridge.Effect.floatText(
        string.format("%s x%.1f!", reaction.name, reaction.mult),
        x, y, { r = cr, g = cg, b = cb, size = 0.028, lifespan = 2.2 })
    if reaction.freeze ~= nil and reaction.freeze > 0 then
        applyFreeze(target, reaction.freeze)
    end
    EventBus.emit("ON_ELEMENT_REACT", {
        target = target, triggerElement = el, attachElement = attached,
        reaction = reaction.name, mult = reaction.mult, freeze = reaction.freeze,
        x = x, y = y,
    })
    return reaction.mult
end

---伤害出口：附着/刷新元素（无属性不附着；反应已消耗旧附着时新元素随后附着）
---附着承载于统一 Buff 引擎：onAttach 首次特效，onTick 按 AURA_REFRESH 周期刷新光环
---@param target unit
---@param element string|nil
function Elements.afterDamage(target, element)
    if element == nil or element == "none" or ELEMENTS[element] == nil or not canReact(target) then
        return
    end
    local def = ELEMENTS[element]
    BuffManager.apply(target, {
        key = KEY_ATTACH,
        duration = BUFF_DURATION,
        interval = AURA_REFRESH,
        data = { element = element, fx = def.fx },
        onAttach = function(handle)
            if handle.data.fx ~= nil then
                Bridge.Effect.onUnit(handle.data.fx, handle.target, "chest", 1.6)
            end
        end,
        onTick = function(handle)
            if handle.data.fx ~= nil then
                Bridge.Effect.onUnit(handle.data.fx, handle.target, "chest", AURA_REFRESH + 0.2)
            end
        end,
    })
end

---读取单位当前附着元素（调试/展示用）
---@param target unit
---@return string|nil
function Elements.getBuff(target)
    return getAttached(target)
end

---初始化（附着/冷却/冻结生命周期与死亡回收均由 buff_manager 承载）
function Elements.init()
    BuffManager.init()
    Bridge.Log.info("[Elements] 元素反应已启用：火/冰/水/雷/光 五系附着，",
        "10 组两两反应 + 灵息+15%，反应间隔 6 秒（Buff 引擎承载）")
end

return Elements
