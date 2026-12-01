---[L1] 源追踪属性池
---禁止业务代码对英雄属性做裸加减：一切属性加成（装备 / 肉鸽天赋 / 属性强化 /
---Buff / 未来词缀）按唯一 sourceKey 挂载属性表，本模块统一汇总、做上限截断，
---再单向同步到原生单位面板（应用器由 equip_system 注入，走既有差量写入通道）。
---
---用法：
---   AttrManager.setSource(pid, "equip", equipAttrTable)
---   AttrManager.setSource(pid, "talent", talentAttrTable)
---   AttrManager.removeSource(pid, "talent")
---   AttrManager.markDirty(pid)              -- 原地修改已挂载属性表后标脏
---   AttrManager.recalc(pid)                 -- 重算 + 上限截断 + 触发应用器
---   local total = AttrManager.getTotal(pid)  -- 只读查询（懒重算，不触发应用器）
---
---联机确定性：来源与属性键均按有序数组/排序后累加，各端结果一致（防异步铁律）。

local Bridge = require "bridge.engine_bridge"
local ItemsConfig = require "config.items_cfg"

---@class AttrManager
local AttrManager = {}

---@type table<integer, { keys:string[], byKey:table<string, table>, dirty:boolean, total:table|nil }>
local _pools = {}

---@type fun(pid:integer, total:table)|nil 单向应用器（equip_system.init 注入）
local _applier = nil

---默认汇总表形状（与装备聚合字段一致；汇总表始终包含全部键，缺失按 0）
local DEFAULT_KEYS = {
    "str", "agi", "int",
    "hp", "dmg", "armor", "spd",
    "crit", "critDmg", "spellCrit", "spellCritDmg",
    "leech", "thorn", "regen", "cdr",
    "cleave", "split",
}

---百分比属性上限截断表（有序数组，防无序遍历）
local CAPS = {
    { key = "cdr", cap = ItemsConfig.maxCooldownReduction },
}

---确保 pid 的池存在
local function ensurePool(pid)
    local pool = _pools[pid]
    if pool == nil then
        pool = { keys = {}, byKey = {}, dirty = true, total = nil }
        _pools[pid] = pool
    end
    return pool
end

---挂载/替换属性来源（sourceKey 同名再挂载则替换属性表）
---@param pid integer 玩家索引
---@param sourceKey string 来源唯一标识（如 "equip" / "talent" / "upgrade"）
---@param attrTable table 属性表（引擎内引用保持；原地修改后调用 markDirty）
function AttrManager.setSource(pid, sourceKey, attrTable)
    if type(pid) ~= "number" or type(sourceKey) ~= "string" or type(attrTable) ~= "table" then
        return
    end
    local pool = ensurePool(pid)
    if pool.byKey[sourceKey] == nil then
        pool.keys[#pool.keys + 1] = sourceKey
    end
    pool.byKey[sourceKey] = attrTable
    pool.dirty = true
end

---移除属性来源
---@param pid integer
---@param sourceKey string
function AttrManager.removeSource(pid, sourceKey)
    local pool = _pools[pid]
    if pool == nil or pool.byKey[sourceKey] == nil then
        return
    end
    pool.byKey[sourceKey] = nil
    for i = 1, #pool.keys do
        if pool.keys[i] == sourceKey then
            table.remove(pool.keys, i)
            break
        end
    end
    pool.dirty = true
end

---标脏（原地修改已挂载属性表后调用；重算延迟到下次 recalc / getTotal）
---@param pid integer
function AttrManager.markDirty(pid)
    local pool = _pools[pid]
    if pool ~= nil then
        pool.dirty = true
    end
end

---汇总来源（有序遍历 + 属性键排序累加，不做截断不触发应用器）
---@param pool table
---@return table
local function sumSources(pool)
    local total = {}
    for i = 1, #DEFAULT_KEYS do
        total[DEFAULT_KEYS[i]] = 0
    end
    -- 来源数组有序：各端累加顺序一致（整数属性无浮点差异，兼顾规范）
    for i = 1, #pool.keys do
        local src = pool.byKey[pool.keys[i]]
        if src ~= nil then
            local sortedKeys = {}
            for key in pairs(src) do
                sortedKeys[#sortedKeys + 1] = key
            end
            table.sort(sortedKeys)
            for j = 1, #sortedKeys do
                local key = sortedKeys[j]
                local val = src[key]
                if type(val) == "number" then
                    total[key] = (total[key] or 0) + val
                end
            end
        end
    end
    return total
end

---截断上限（有序数组遍历）
---@param total table
local function applyCaps(total)
    for i = 1, #CAPS do
        local key = CAPS[i].key
        if total[key] ~= nil and total[key] > CAPS[i].cap then
            total[key] = CAPS[i].cap
        end
    end
end

---重算汇总（+ 上限截断），并触发单向应用器
---@param pid integer
---@return table total
function AttrManager.recalc(pid)
    local pool = ensurePool(pid)
    local total = sumSources(pool)
    applyCaps(total)
    pool.total = total
    pool.dirty = false
    if _applier ~= nil then
        _applier(pid, total)
    end
    return total
end

---读取截断后的汇总表（脏则重算；只读查询不触发应用器）
---@param pid integer
---@return table
function AttrManager.getTotal(pid)
    local pool = ensurePool(pid)
    if pool.dirty or pool.total == nil then
        local total = sumSources(pool)
        applyCaps(total)
        pool.total = total
        pool.dirty = false
    end
    return pool.total
end

---注入单向应用器（equip_system.init 调用；应用器收到截断后的 total）
---@param applier fun(pid:integer, total:table)
function AttrManager.setApplier(applier)
    _applier = applier
end

---读取来源数（审计/测试用）
---@param pid integer
---@return integer
function AttrManager.sourceCount(pid)
    local pool = _pools[pid]
    return pool ~= nil and #pool.keys or 0
end

Bridge.Log.info("[AttrManager] 源追踪属性池就绪")

return AttrManager
