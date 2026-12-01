---[L3] 弹窗复用池与互斥管理器（规格书 §4：L2 抽屉互斥 / 弹窗栈 / Frame 复用铁律）
---所有弹窗在注册时预创建一次（由各面板模块持有），本模块只维护：
---  * 打开/关闭/切换（setVisible 切换，零建帧）
---  * L2 抽屉互斥（装备面板 ↔ 挑战面板，打开其一自动收起另一）
---  * 顶层弹窗栈（L3 弹窗覆盖 L2 抽屉；关闭顺序 L3 优先）
---  * KKWE 无 ESC 键盘事件 API：顶层关闭统一走各面板关闭按钮（UiKit.CreatePanel closable），
---    关闭按钮回调统一走 UiPool.close 还原互斥状态。

local Bridge = require "bridge.engine_bridge"

---@class UiPool
local UiPool = {}

---@type table<string, { root:any, layer:integer, group:string|nil, visible:boolean }> 注册表
local _registry = {}
---@type string[] 弹窗栈（打开顺序，栈顶最后打开）
local _stack = {}

---注册弹窗（面板 init 时调用一次；root 为已预创建的帧句柄）
---@param name string
---@param root any
---@param opts { layer:integer|nil, group:string|nil, visible:boolean|nil } layer: 2=抽屉 3=弹窗
function UiPool.register(name, root, opts)
    opts = opts or {}
    _registry[name] = {
        root = root,
        layer = opts.layer or 3,
        group = opts.group,
        visible = opts.visible == true,
    }
end

---互斥组：同组弹窗打开其一自动关闭其它（底部功能抽屉面板互斥）
local MUTEX_GROUPS = {
    drawer = { "equip", "challenge", "shop", "eqshop", "army" },
}

---关闭同组其它弹窗
local function closeGroupMembers(group, except)
    if group == nil then
        return
    end
    local members = MUTEX_GROUPS[group]
    if members == nil then
        return
    end
    for i = 1, #members do
        local other = members[i]
        if other ~= except and _registry[other] ~= nil and _registry[other].visible then
            UiPool.close(other)
        end
    end
end

---打开弹窗（处理互斥 + 入栈）
---@param name string
---@return boolean
function UiPool.open(name)
    local rec = _registry[name]
    if rec == nil or rec.root == nil or rec.root == 0 then
        return false
    end
    closeGroupMembers(rec.group, name)
    Bridge.UI.setVisible(rec.root, true)
    rec.visible = true
    -- 入栈（防重复）
    for i = 1, #_stack do
        if _stack[i] == name then
            table.remove(_stack, i)
            break
        end
    end
    _stack[#_stack + 1] = name
    return true
end

---关闭弹窗
---@param name string
---@return boolean
function UiPool.close(name)
    local rec = _registry[name]
    if rec == nil or not rec.visible then
        return false
    end
    Bridge.UI.setVisible(rec.root, false)
    rec.visible = false
    for i = #_stack, 1, -1 do
        if _stack[i] == name then
            table.remove(_stack, i)
            break
        end
    end
    return true
end

---切换弹窗开合（面板切换按钮/聊天指令入口）
---@param name string
---@return boolean 当前可见性
function UiPool.toggle(name)
    local rec = _registry[name]
    if rec == nil then
        return false
    end
    if rec.visible then
        UiPool.close(name)
    else
        UiPool.open(name)
    end
    return rec.visible
end

---查询弹窗可见性
---@param name string
---@return boolean
function UiPool.isVisible(name)
    local rec = _registry[name]
    return rec ~= nil and rec.visible or false
end

---关闭栈顶弹窗（L3 优先于 L2；ESC 的降级入口——本环境由各面板关闭按钮触发）
---@return string|nil 关闭的弹窗名
function UiPool.closeTop()
    for i = #_stack, 1, -1 do
        local name = _stack[i]
        local rec = _registry[name]
        if rec ~= nil and rec.visible then
            UiPool.close(name)
            return name
        end
    end
    return nil
end

---读取当前栈顶弹窗名（测试/审计用）
---@return string|nil
function UiPool.topModal()
    for i = #_stack, 1, -1 do
        local rec = _registry[_stack[i]]
        if rec ~= nil and rec.visible then
            return _stack[i]
        end
    end
    return nil
end

Bridge.Log.info("[UiPool] 弹窗复用池与互斥管理器就绪")

return UiPool
