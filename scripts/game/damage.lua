---统一伤害结算框架
---所有玩法系统造成的伤害统一经 Damage.fire 走同一管线：
---  校验 → 元素反应（融化x2 / 灵息+15%）→ 暴击加成 → 引擎结算 → 元素附着
---护甲减免由引擎按攻击/伤害类型执行（physical=英雄攻击/magic=魔法/true=无视护甲），
---本框架负责护甲之前的全部乘区，保证全图只有一套伤害计算逻辑。
---英雄普攻为引擎自动攻击，无法被 Lua 拦截：其物理暴击/吸血/附魔/顺劈仍在
---落地伤害事件（equipment.onUnitDamaged）结算，但复用本框架的同一套子计算与伤害出口。

local Core = require "core.init"
local Defense = require "game.defense"
local Elements = require "game.elements"

---@class GameDamage
local Damage = {}

---系统伤害守卫（延迟 require equipment，避免模块循环加载）
---@param on boolean
local function systemGuard(on)
    local Equipment = require "game.equipment"
    Equipment.markSystemDamage(on)
end

---伤害类型
Damage.TYPE_PHYSICAL = "physical" -- 物理英雄攻击（引擎护甲减免）
Damage.TYPE_MAGIC = "magic"       -- 法术伤害（引擎护甲减免）
Damage.TYPE_TRUE = "true"         -- 真实伤害（DAMAGE_TYPE_UNIVERSAL，无视护甲）

---@type fun(pid:integer):table|nil 属性聚合器（equipment.init 注入 buildStats）
local _getStats = nil
---@type fun(hero:unit):integer|nil 英雄->玩家索引（equipment 注入）
local _getHeroPid = nil
---@type fun(hero:unit):number 攻击力估算（equipment 注入）
local _getAttackPower = nil

---由 equipment.init 注入属性查询通道（避免模块循环引用）
---@param getStats fun(pid:integer):table
---@param getHeroPid fun(hero:unit):integer|nil
---@param getAttackPower fun(hero:unit):number
function Damage.bind(getStats, getHeroPid, getAttackPower)
    _getStats = getStats
    _getHeroPid = getHeroPid
    _getAttackPower = getAttackPower
end

---物理暴击 roll（普攻落地事件与框架路径共用同一判定）
---@param stats table 聚合装备属性
---@return boolean triggered 是否触发
---@return number bonus 加伤数值（未触发为 0；调用方负责实际结算）
function Damage.rollPhysicalCrit(stats)
    if (stats.crit or 0) <= 0 or math.random(10000) > stats.crit * 100 then
        return false, 0
    end
    local EquipConfig = require "game.equip_config"
    local mult = (EquipConfig.baseCritDamage + (stats.critDmg or 0)) / 100
    return true, mult
end

---吸血结算（按实际伤害比例回复）
---@param source unit
---@param amount number 实际落地伤害
---@param stats table
function Damage.applyLifesteal(source, amount, stats)
    if (stats.leech or 0) <= 0 or amount <= 0 then
        return
    end
    local heal = amount * stats.leech / 100
    if heal >= 1 then
        Core.Unit.heal(source, heal)
        if heal >= 25 then
            local hx, hy = Core.Unit.getXY(source)
            Core.Effect.floatText(string.format("+%d 吸血", math.floor(heal)), hx, hy,
                { r = 100, g = 255, b = 120, size = 0.019 })
        end
    end
end

---确定性选取范围内最近的敌人（分裂箭/连锁闪电等多目标选取共用）
---按 (距离, 句柄ID) 排序保证所有客户端选取结果一致，避免不同步
---注意：真实环境中单位句柄是 userdata，不能直接比较大小，必须经 GetHandleId 取同步数值
---@param x number 中心X
---@param y number 中心Y
---@param radius number 搜索半径
---@param count number 最多返回数量
---@param owner player 伤害来源方（用于敌对过滤）
---@param excludeUnit unit|nil 排除的单位（如主目标）
---@return unit[] 距离升序的敌对存活单位列表
function Damage.pickNearestEnemies(x, y, radius, count, owner, excludeUnit)
    local candidates = Core.Unit.enumInRange(x, y, radius, function(u)
        return u ~= excludeUnit
            and Core.Unit.isAlive(u)
            and not Core.Unit.isStructure(u)
            and Core.Unit.isEnemy(u, owner)
    end)
    table.sort(candidates, function(a, b)
        local ax, ay = Core.Unit.getXY(a)
        local bx, by = Core.Unit.getXY(b)
        local da = (ax - x) * (ax - x) + (ay - y) * (ay - y)
        local db = (bx - x) * (bx - x) + (by - y) * (by - y)
        if da ~= db then
            return da < db
        end
        -- 句柄ID为全网同步数值，作并列距离的稳定排序键（句柄本体是 userdata 不可比较）
        return Core.jass.GetHandleId(a) < Core.jass.GetHandleId(b)
    end)
    if #candidates > count then
        for i = #candidates, count + 1, -1 do
            candidates[i] = nil
        end
    end
    return candidates
end

---统一伤害出口（伤害计算唯一入口）
---opts: {
---   source unit, target unit, amount number,
---   type string|nil "physical"|"magic"|"true"（默认 magic）,
---   element string|nil 元素（fire/frost/nil=无属性，参与元素反应）,
---   spellCritMult number|nil 法术暴击倍率（调用方整次施法已 roll 时传入）,
---   silent boolean|nil 不展示伤害文字（反应提示不受影响）
--- }
---@return number 实际结算伤害（引擎护甲减免前；被守卫/校验拦截时为 0）
function Damage.fire(opts)
    local source = opts.source
    local target = opts.target
    local amount = opts.amount or 0
    if amount <= 0 or source == nil or source == 0 or target == nil or target == 0 then
        return 0
    end
    if Defense.state.isGameOver
        or not Core.Unit.isAlive(source)
        or not Core.Unit.isAlive(target)
        or not Core.Unit.isEnemy(target, Core.jass.GetOwningPlayer(source)) then
        return 0
    end
    local dtype = opts.type or Damage.TYPE_MAGIC

    -- 1) 元素反应：融化 x2 / 灵息 +15%（无附着时倍率为 1）
    local mult = Elements.beforeDamage(target, opts.element)
    amount = amount * mult

    -- 2) 暴击加成
    local physCrit = false
    if opts.spellCritMult ~= nil and opts.spellCritMult ~= 1 then
        amount = amount * opts.spellCritMult -- 法术暴击：调用方整次施法 roll 一次
    elseif dtype == Damage.TYPE_PHYSICAL and _getStats ~= nil and _getHeroPid ~= nil then
        local pid = _getHeroPid(source)
        if pid ~= nil then
            local triggered, critMult = Damage.rollPhysicalCrit(_getStats(pid))
            if triggered then
                physCrit = true
                amount = amount * critMult
            end
        end
    end

    -- 3) 引擎结算（护甲按攻击/伤害类型由引擎减免；守卫期内不触发普攻落地判定）
    systemGuard(true)
    if dtype == Damage.TYPE_TRUE then
        Core.jass.UnitDamageTarget(source, target, amount, true, false,
            Core.jass.ATTACK_TYPE_NORMAL, Core.jass.DAMAGE_TYPE_UNIVERSAL, Core.jass.WEAPON_TYPE_WHOKNOWS)
    else
        Core.Unit.damage(source, target, amount, dtype ~= Damage.TYPE_PHYSICAL)
    end
    systemGuard(false)

    -- 4) 元素附着（反应已消耗旧附着时，本次元素仍会附着）
    Elements.afterDamage(target, opts.element)

    -- 5) 伤害数字：白=普通 蓝=法术暴击 红=物理暴击；上半圆随机方向漂浮，1.5s 渐隐
    if not opts.silent and amount >= 1 then
        local tx, ty = Core.Unit.getXY(target)
        local nr, ng, nb = 255, 255, 255
        if physCrit then
            nr, ng, nb = 255, 70, 70
        elseif opts.spellCritMult ~= nil and opts.spellCritMult > 1 then
            nr, ng, nb = 90, 170, 255
        end
        local drift = math.rad(math.random(35, 145)) -- 上半圆随机方向
        local speed = 0.032
        Core.Effect.floatText(tostring(math.floor(amount)), tx, ty, {
            r = nr, g = ng, b = nb, size = 0.020,
            lifespan = 1.5, fadepoint = 0.75,
            vx = math.cos(drift) * speed, vy = math.sin(drift) * speed,
        })
    end

    return amount
end

return Damage
