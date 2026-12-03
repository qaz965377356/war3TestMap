---一局只有一个终态。纯 Lua，同步调用；不依赖引擎、基地、波次或 UI。
local Match = {}
local result
local listeners = {}

function Match.isOver()
    return result ~= nil
end

function Match.getResult()
    return result
end

---只在首次结算时返回 true。先锁定结果，再通知模式（包括通知内重入的情况）。
---@param outcome string 模式自定；防守模式使用 victory / defeat
---@return boolean
function Match.finish(outcome)
    if result ~= nil then return false end
    assert(type(outcome) == "string" and outcome ~= "", "match result must be a nonempty string")
    result = outcome
    local pending = listeners
    listeners = nil
    for i = 1, #pending do pending[i](outcome) end
    return true
end

---注册同步终态通知；已结束时立即交付既有结果。
---@param fn fun(result:string)
function Match.onFinish(fn)
    if result ~= nil then fn(result) else listeners[#listeners + 1] = fn end
end

return Match
