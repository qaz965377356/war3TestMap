---[L1] 统一伤害管线（单一入口 + 防递归锁 + 事件钩子）
---所有玩法系统造成的伤害统一经 Damage.fire 走同一管线：
---  构造 DamageContext → ON_DAMAGE_PRE（护盾吸收/增减伤）→ 元素反应（融化x2 / 灵息+15%）
---  → 暴击加成 → 引擎结算 → 元素附着 → 漂浮伤害数字 → ON_DAMAGE_POST（暗金特效/统计）
---护甲减免由引擎按攻击/伤害类型执行（physical=英雄攻击/magic=魔法/true=无视护甲），
---本框架负责护甲之前的全部乘区，保证全图只有一套伤害计算逻辑。
---
---防递归铁律：管线深度上限 2 层（主伤害 → 派生伤害）。剧变反应、暗金特效等
---「伤害结算过程中派生的二次伤害」必须携带 isSecondary = true；超过深度上限直接丢弃，
---杜绝二次反应伤害引发死循环。
---英雄普攻为引擎自动攻击，无法被 Lua 拦截：其物理暴击/吸血/附魔/顺劈仍在
---落地伤害事件（equip_system.onUnitDamaged）结算，但复用本框架的同一套子计算与伤害出口。

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local Match = require "core.match_state"
local Elements = require "core.element_system"

---@class GameDamage
local Damage = {}

---@type fun(on:boolean)|nil 可选的普攻落地守卫；只由实际安装了监听的系统注入
local _systemGuard

---伤害类型
Damage.TYPE_PHYSICAL = "physical" -- 物理英雄攻击（引擎护甲减免）
Damage.TYPE_MAGIC = "magic"       -- 法术伤害（引擎护甲减免）
Damage.TYPE_TRUE = "true"         -- 真实伤害（DAMAGE_TYPE_UNIVERSAL，无视护甲）

---递归深度上限：主伤害(1) + 派生伤害(2)，第 3 层直接丢弃
local MAX_PIPELINE_DEPTH = 2

---@type fun(pid:integer):table|nil 属性聚合器（equip_system.init 注入 buildStats）
local _getStats = nil
---@type fun(hero:unit):integer|nil 英雄->玩家索引（equip_system 注入）
local _getHeroPid = nil
---@type fun(hero:unit):number 攻击力估算（equip_system 注入）
local _getAttackPower = nil

---由 equip_system.init 注入属性查询通道（避免模块循环引用）
---@param getStats fun(pid:integer):table
---@param getHeroPid fun(hero:unit):integer|nil
---@param getAttackPower fun(hero:unit):number
---@param markSystemDamage fun(on:boolean)|nil 原生普攻落地守卫（未安装装备时可省略）
function Damage.bind(getStats, getHeroPid, getAttackPower, markSystemDamage)
    _getStats = getStats
    _getHeroPid = getHeroPid
    _getAttackPower = getAttackPower
    _systemGuard = markSystemDamage
end

-- 只包住引擎扣血：同步落地回调不应把系统伤害当成普攻；异常也必须释放同一层守卫。
local function guardedHit(hit, ...)
    local guard = _systemGuard
    if guard == nil then return hit(...) end
    guard(true)
    local ok, err = pcall(hit, ...)
    guard(false)
    if not ok then error(err, 0) end
end

---物理暴击 roll（普攻落地事件与框架路径共用同一判定）
---@param stats table 聚合装备属性
---@return boolean triggered 是否触发
---@return number bonus 加伤倍率（未触发为 0；调用方负责实际结算）
function Damage.rollPhysicalCrit(stats)
    if (stats.crit or 0) <= 0 or math.random(10000) > stats.crit * 100 then
        return false, 0
    end
    local ItemsConfig = require "config.items_cfg"
    local mult = (ItemsConfig.baseCritDamage + (stats.critDmg or 0)) / 100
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
        Bridge.Unit.heal(source, heal)
        if heal >= 25 then
            local hx, hy = Bridge.Unit.getXY(source)
            Bridge.Effect.floatText(string.format("+%d 吸血", math.floor(heal)), hx, hy,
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
    local candidates = Bridge.Unit.enumInRange(x, y, radius, function(u)
        return u ~= excludeUnit
            and Bridge.Unit.isAlive(u)
            and not Bridge.Unit.isStructure(u)
            and Bridge.Unit.isEnemy(u, owner)
    end)
    table.sort(candidates, function(a, b)
        local ax, ay = Bridge.Unit.getXY(a)
        local bx, by = Bridge.Unit.getXY(b)
        local da = (ax - x) * (ax - x) + (ay - y) * (ay - y)
        local db = (bx - x) * (bx - x) + (by - y) * (by - y)
        if da ~= db then
            return da < db
        end
        -- 句柄ID为全网同步数值，作并列距离的稳定排序键（句柄本体是 userdata 不可比较）
        return Bridge.Unit.handleId(a) < Bridge.Unit.handleId(b)
    end)
    if #candidates > count then
        for i = #candidates, count + 1, -1 do
            candidates[i] = nil
        end
    end
    return candidates
end

---@type integer 当前递归深度
local _depth = 0

---当前管线递归深度（测试/审计用）
---@return integer
function Damage.currentDepth()
    return _depth
end

---管线主体（fire 的内部实现，pcall 保护确保深度计数必然回退）
---@param ctx table DamageContext
---@return number|nil 实际结算伤害（引擎护甲减免前）；nil 表示钩子已结束对局，本次未落地
local function runPipeline(ctx)
    -- 1) ON_DAMAGE_PRE：护盾吸收 / 增减伤 / 元素转化（订阅方可修改 ctx.amount / ctx.element / ctx.cancel）
    EventBus.emit("ON_DAMAGE_PRE", ctx)
    if Match.isOver() then return nil end
    if ctx.cancel then
        return 0
    end
    local amount = ctx.amount

    -- 2) 元素反应：融化 x2 / 灵息 +15%（无附着时倍率为 1；反应触发时内部派发 ON_ELEMENT_REACT）
    local mult = Elements.beforeDamage(ctx.target, ctx.element, ctx.source)
    ctx.mult = mult
    amount = amount * mult

    -- 3) 暴击加成
    local physCrit = false
    if ctx.spellCritMult ~= nil and ctx.spellCritMult ~= 1 then
        amount = amount * ctx.spellCritMult -- 法术暴击：调用方整次施法 roll 一次
    elseif ctx.damageType == Damage.TYPE_PHYSICAL and _getStats ~= nil and _getHeroPid ~= nil then
        local pid = _getHeroPid(ctx.source)
        if pid ~= nil then
            local triggered, critMult = Damage.rollPhysicalCrit(_getStats(pid))
            if triggered then
                physCrit = true
                amount = amount * critMult
            end
        end
    end
    ctx.physCrit = physCrit
    ctx.finalAmount = amount

    -- 4) 引擎结算（护甲按攻击/伤害类型由引擎减免；守卫期内不触发普攻落地判定）
    -- 元素反应回调也可能结束对局；此时尚未扣血，不派发伤后钩子。
    if Match.isOver() then return nil end
    if ctx.damageType == Damage.TYPE_TRUE then
        guardedHit(Bridge.Unit.damageTrue, ctx.source, ctx.target, amount)
    else
        guardedHit(Bridge.Unit.damage, ctx.source, ctx.target, amount, ctx.damageType ~= Damage.TYPE_PHYSICAL)
    end

    -- 5) 元素附着（反应已消耗旧附着时，本次元素仍会附着）
    Elements.afterDamage(ctx.target, ctx.element)

    return amount
end

---统一伤害出口（伤害计算唯一入口）
---opts: {
---   source unit, target unit, amount number,
---   type string|nil "physical"|"magic"|"true"（默认 magic）,
---   element string|nil 元素（fire/frost/water/thunder/light，参与元素反应）,
---   spellCritMult number|nil 法术暴击倍率（调用方整次施法已 roll 时传入）,
---   silent boolean|nil 不展示伤害文字（反应提示不受影响）,
---   isSecondary boolean|nil 派生伤害（反应/暗金特效等二次伤害，受深度上限保护）,
---   fromNativeAttack boolean|nil 普攻落地派生的伤害（暴击/顺劈/分裂等，不计入命中类被动）
--- }
---@return number 实际结算伤害（引擎护甲减免前；被守卫/校验/深度上限拦截时为 0）
function Damage.fire(opts)
    local source = opts.source
    local target = opts.target
    local amount = opts.amount or 0
    if amount <= 0 or source == nil or source == 0 or target == nil or target == 0 then
        return 0
    end
    if Match.isOver()
        or not Bridge.Unit.isAlive(source)
        or not Bridge.Unit.isAlive(target)
        or not Bridge.Unit.isEnemy(target, Bridge.Player.owner(source)) then
        return 0
    end

    -- 防递归锁：超过深度上限直接丢弃（主伤害 1 层 + 派生伤害 1 层）
    if _depth >= MAX_PIPELINE_DEPTH then
        return 0
    end

    ---@class DamageContext
    local ctx = {
        source = source,
        target = target,
        amount = amount,
        damageType = opts.type or Damage.TYPE_MAGIC,
        element = opts.element,
        spellCritMult = opts.spellCritMult,
        silent = opts.silent,
        isSecondary = opts.isSecondary == true,
        fromNativeAttack = opts.fromNativeAttack == true,
        cancel = false,
    }

    _depth = _depth + 1
    local ok, settled = pcall(runPipeline, ctx)
    _depth = _depth - 1
    if not ok then
        Bridge.Log.error("[Damage] 管线执行异常: " .. tostring(settled))
        return 0
    end
    if settled == nil then return 0 end

    -- 6) 伤害数字：白=普通 蓝=法术暴击 红=物理暴击；上半圆随机方向漂浮，1.5s 渐隐
    if not ctx.silent and settled >= 1 then
        local tx, ty = Bridge.Unit.getXY(target)
        local nr, ng, nb = 255, 255, 255
        if ctx.physCrit then
            nr, ng, nb = 255, 70, 70
        elseif ctx.spellCritMult ~= nil and ctx.spellCritMult > 1 then
            nr, ng, nb = 90, 170, 255
        end
        local drift = math.rad(math.random(35, 145)) -- 上半圆随机方向
        local speed = 0.032
        Bridge.Effect.floatText(tostring(math.floor(settled)), tx, ty, {
            r = nr, g = ng, b = nb, size = 0.020,
            lifespan = 1.5, fadepoint = 0.75,
            vx = math.cos(drift) * speed, vy = math.sin(drift) * speed,
        })
    end

    -- 7) ON_DAMAGE_POST：暗金特效 / 伤害统计 / 亡语钩子（订阅方只读 ctx）
    EventBus.emit("ON_DAMAGE_POST", ctx)

    return settled
end

return Damage
