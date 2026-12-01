---[L1] 冷却缩减管理（CDR 单一实现点）
---监听施法事件（ON_SPELL_CAST 派发点），按英雄属性池汇总的 cdr 缩放 Q/W/E/R 冷却。
---KKWE 实测 japi 写技能实例冷却不可靠，采用兜底方案：施法成功后按缩减比例
---提前「移除+重挂」技能清除冷却（数值确定生效）。
---例：8s 技能 + 25% CDR → 6s 时重挂，实际冷却 6s；重复施法取消旧计划、按最后一次施法计时。

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local Defense = require "modules.defense"
local Config = require "config.init"
local ItemsConfig = require "config.items_cfg"

---@class CdrManager
local CdrManager = {}

---@type fun(pid:integer):table|nil 属性聚合器（equip_system.init 注入 buildStats）
local _getStats = nil
---@type fun(hero:unit):integer|nil 英雄->玩家索引（equip_system 注入）
local _getHeroPid = nil

---由 equip_system.init 注入属性查询通道
---@param getStats fun(pid:integer):table
---@param getHeroPid fun(hero:unit):integer|nil
function CdrManager.bind(getStats, getHeroPid)
    _getStats = getStats
    _getHeroPid = getHeroPid
end

---@type table<unit, table<string, thread-handle>> 施法者 -> 技能ID -> 重挂计划
local _plans = {}

---读取英雄当前 CDR 百分比（含上限截断）
---@param pid integer
---@return number cdr 0~maxCooldownReduction
function CdrManager.getHeroCdr(pid)
    if _getStats == nil or pid == nil then
        return 0
    end
    local s = _getStats(pid)
    return math.min(s.cdr or 0, ItemsConfig.maxCooldownReduction)
end

---初始化：施法监听 + CDR 重挂计划 + 施法事件派发
function CdrManager.init()
    Bridge.Event.onSpellEffect(nil, function(caster, abilId)
        local idStr = Bridge.Util.id2s(abilId)
        local baseCd = Config.skillCooldowns ~= nil and Config.skillCooldowns[idStr] or nil
        local pid = _getHeroPid ~= nil and _getHeroPid(caster) or nil

        -- 派发 ON_SPELL_CAST（施法联动天赋 / 白板技能派发 / 统计的统一挂点）
        EventBus.emit("ON_SPELL_CAST", {
            caster = caster,
            abilityId = abilId,
            abilityIdStr = idStr,
            pid = pid,
            baseCd = baseCd,
        })

        -- CDR 兜底：仅对已知基础冷却的自定义技能生效
        if pid == nil or baseCd == nil or Defense.state.isGameOver then
            return
        end
        local cdr = CdrManager.getHeroCdr(pid)
        if cdr <= 0 then
            return
        end
        -- 减少的 CD 量：浅蓝色在施法英雄身上飘过（例：8s + 25% = CD -2.0s）
        if baseCd > 0 then
            local hx, hy = Bridge.Unit.getXY(caster)
            local drift = math.rad(math.random(60, 120))
            Bridge.Effect.floatText(string.format("CD -%.1fs", baseCd * cdr / 100), hx, hy, {
                r = 135, g = 206, b = 250, size = 0.019,
                lifespan = 1.5, fadepoint = 0.75,
                vx = math.cos(drift) * 0.026, vy = math.sin(drift) * 0.026,
            })
        end
        local plans = _plans[caster]
        if plans == nil then
            plans = {}
            _plans[caster] = plans
        end
        local prev = plans[idStr]
        if prev ~= nil and prev.cancel ~= nil then
            prev.cancel()
        end
        plans[idStr] = Bridge.Timer.after(baseCd * (1 - cdr / 100), function()
            plans[idStr] = nil
            if Defense.state.isGameOver or not Bridge.Unit.isAlive(caster) then
                return
            end
            Bridge.Unit.removeAbility(caster, abilId)
            Bridge.Unit.addAbility(caster, abilId)
        end)
    end)

    -- 施法者死亡时清理重挂计划，防句柄悬挂
    Bridge.Event.onUnitDeath(function(dyingUnit)
        _plans[dyingUnit] = nil
    end)

    Bridge.Log.info("[CdrManager] 冷却缩减管理初始化完成")
end

return CdrManager
