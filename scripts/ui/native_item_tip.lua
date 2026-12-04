---原生物品栏装备悬浮提示
---鼠标移到英雄原生 6 格装备上时，在格子上方显示与装备中心一致的完整属性排版。
---视觉沿用「曜金黑曜」面板规范：金描边 + 黑曜底 + 顶栏 + 金色分隔线。
---多层防粘滞机制（UX8）：LEAVE / CLICK / 切选单位 / 打开弹窗 / ESC / 0.10s 焦点与选中看门狗，
---杜绝鼠标快速划出原生物品格后提示窗不消失的问题。
---纯本地 UI 行为：只读本机物品栏与装备实例，不修改同步状态。

local Bridge = require "bridge.engine_bridge"
local UiKit = require "ui.ui_kit"
local UiPool = require "ui.ui_pool"
local UiLayoutCfg = require "config.ui_layout_cfg"
local EquipConfig = require "config.items_cfg"
local Equipment = require "modules.equip_system"
local Hero = require "modules.hero_system"

---@class GameNativeItemTip
local ItemTip = {}

local BOX_W = 0.300
local HEADER_H = 0.024
local BODY_W = 0.284
local SIDE_PAD = 0.008
local LINE_H = 0.0118
local BODY_MIN_H = 0.096
local BODY_MAX_H = 0.240
-- 原生物品提示也在格子上方，这里再抬高一点避免两层文字叠在一起
local TOOLTIP_GAP = 0.058
-- 底层不支持精确鼠标帧焦点时的安全最长停留（0.10s × 55 = 5.5 秒），彻底防止永久粘滞
local FALLBACK_MAX_TICKS = 55

local _box = nil
local _headerBg = nil
local _divider = nil
local _title = nil
local _body = nil
local _inited = false
local _visible = false
local _activeSlot = nil
local _activeBtn = nil
local _activeItem = nil
local _enterFocus = nil
local _shownTicks = 0

---按换行符估算文本实际占用的行数（中文按 1 字宽、英文按 0.55 字宽，宽度约 24 字/行）
---@param text string|nil
---@return integer
local function estimateLines(text)
    if text == nil or text == "" then
        return 1
    end
    local total = 0
    local src = text .. "|n"
    for line in src:gmatch("(.-)|n") do
        local plain = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        local bytes = #plain
        local _, cjk = plain:gsub("[\228-\233]", "")
        local units = cjk + (bytes - cjk * 3) * 0.55
        total = total + math.max(1, math.ceil(units / 24))
    end
    return math.max(1, total)
end

local function ensureFrame()
    if _box ~= nil and _box ~= 0 then
        return
    end
    if not Bridge.UI.isAvailable() then
        return
    end
    local gameUI = Bridge.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        return
    end
    _box = UiKit.CreateBox({
        name = "native_item_tip",
        parent = gameUI,
        w = BOX_W,
        h = 0.160,
        borderTex = UiLayoutCfg.tex.borderGold,
        fillTex = UiLayoutCfg.tex.fillObsidian,
        inset = 0.0016,
        ignoreTrack = true,
    })
    Bridge.UI.setAbsPos(_box.root, Bridge.UI.Anchor.BOTTOM_LEFT, 0.492, 0.200)

    -- 顶栏底色（与装备中心等面板一致）
    _headerBg = Bridge.UI.createBackdrop("native_item_tip_header", _box.root,
        UiLayoutCfg.tex.fillHeader, BOX_W - 0.004, HEADER_H)
    Bridge.UI.setAlpha(_headerBg, 255)
    Bridge.UI.setRelPos(_headerBg, Bridge.UI.Anchor.TOP, _box.root, Bridge.UI.Anchor.TOP, 0, -0.002)
    Bridge.UI.setIgnoreTrackEvents(_headerBg, true)

    -- 金色分隔线
    _divider = Bridge.UI.createBackdrop("native_item_tip_divider", _box.root,
        UiLayoutCfg.tex.borderGold, BOX_W - 0.004, 0.0014)
    Bridge.UI.setAlpha(_divider, 230)
    Bridge.UI.setRelPos(_divider, Bridge.UI.Anchor.TOP, _box.root, Bridge.UI.Anchor.TOP, 0, -(0.002 + HEADER_H))
    Bridge.UI.setIgnoreTrackEvents(_divider, true)

    _title = Bridge.UI.createText("native_item_tip_title", _headerBg, "", 0.0106,
        Bridge.UI.Align.LEFT, BODY_W, HEADER_H - 0.004)
    Bridge.UI.setRelPos(_title, Bridge.UI.Anchor.LEFT, _headerBg, Bridge.UI.Anchor.LEFT, SIDE_PAD, 0)
    Bridge.UI.setIgnoreTrackEvents(_title, true)

    _body = Bridge.UI.createText("native_item_tip_body", _box.root, "", 0.0096,
        Bridge.UI.Align.LEFT_TOP, BODY_W, BODY_MIN_H)
    Bridge.UI.setRelPos(_body, Bridge.UI.Anchor.TOP_LEFT, _box.root, Bridge.UI.Anchor.TOP_LEFT,
        SIDE_PAD, -(HEADER_H + 0.007))
    Bridge.UI.setIgnoreTrackEvents(_body, true)

    _box.setVisible(false)
end

local function hide()
    _visible = false
    _activeSlot = nil
    _activeBtn = nil
    _activeItem = nil
    _enterFocus = nil
    _shownTicks = 0
    if _box ~= nil then
        _box.setVisible(false)
    end
end

---供本地 UI 主动关闭原生装备悬浮提示
function ItemTip.hide()
    hide()
end

---当前是否处于可见状态（只读）
---@return boolean
function ItemTip.isVisible()
    return _visible == true
end

local _barRect = nil
local _barLogged = false

---矩形是否可能是物品栏元素（排除全屏父帧与异常坐标）
---@param r table|nil
---@return boolean
local function plausibleInventoryRect(r)
    return r ~= nil
        and r.w >= 0.010 and r.w <= 0.200
        and r.h >= 0.010 and r.h <= 0.200
        and r.bottom >= 0.0 and r.top <= 0.40
        and r.left >= 0.25
end

---探测原生物品栏在屏幕上的区域
---物品栏是 SimpleInfoPanelUnitDetail 的子帧，按钮自身矩形不可靠，用子帧包围盒兜底
---@return table|nil { left, right, bottom, top, w, h }
local function detectBarRect()
    if _barRect ~= nil then
        return _barRect
    end
    local detail = type(Bridge.UI.findSimpleFrame) == "function"
        and Bridge.UI.findSimpleFrame("SimpleInfoPanelUnitDetail", 0) or nil
    if detail == nil and type(Bridge.UI.getPortrait) == "function" then
        local portrait = Bridge.UI.getPortrait()
        if portrait ~= nil and type(Bridge.UI.getFrameParent) == "function" then
            detail = Bridge.UI.getFrameParent(portrait)
        end
    end
    if detail == nil or type(Bridge.UI.findChildrenByPattern) ~= "function" then
        return nil
    end
    local patterns = { "InventoryButton", "ItemSlot", "ItemButton", "InventoryBar", "ItemBar", "Inventory" }
    local union = nil
    for i = 1, #patterns do
        local found = Bridge.UI.findChildrenByPattern(detail, patterns[i])
        for j = 1, #found do
            local r = Bridge.UI.getFrameRect(found[j])
            if plausibleInventoryRect(r) then
                if union == nil then
                    union = { left = r.left, right = r.right, bottom = r.bottom, top = r.top }
                else
                    union.left = math.min(union.left, r.left)
                    union.right = math.max(union.right, r.right)
                    union.bottom = math.min(union.bottom, r.bottom)
                    union.top = math.max(union.top, r.top)
                end
            end
        end
    end
    if union == nil then
        return nil
    end
    union.w = union.right - union.left
    union.h = union.top - union.bottom
    if union.w > 0.24 or union.h > 0.24 then
        return nil
    end
    _barRect = union
    if not _barLogged then
        _barLogged = true
        Bridge.Log.info(string.format("[ItemTip] 原生物品栏区域 x %.3f~%.3f y %.3f~%.3f",
            union.left, union.right, union.bottom, union.top))
    end
    return union
end

---@param slot0 integer
---@param btn any|nil 该格的原生按钮（用于定位）
local function show(slot0, btn)
    if type(UiPool.topModal) == "function" and UiPool.topModal() ~= nil then
        hide()
        return
    end
    local lp = Bridge.Player.localPlayer()
    if lp == nil then
        return
    end
    local hero = Hero.get(lp)
    if hero ~= nil and type(Bridge.Unit.isSelected) == "function" and not Bridge.Unit.isSelected(hero, lp) then
        hide()
        return
    end
    local item, entry, _, cfgId = Equipment.getNativeItemAtSlot(lp, slot0)
    if item == nil or cfgId == nil then
        hide()
        return
    end
    ensureFrame()
    if _box == nil then
        return
    end
    local title, body = Equipment.buildTooltip(entry or cfgId, "", lp)
    Bridge.UI.setText(_title, title)
    Bridge.UI.setText(_body, body)

    -- 按正文行数自适应高度，确保长词条 / 暗金特效不被截断
    local bodyH = math.max(BODY_MIN_H, math.min(BODY_MAX_H, estimateLines(body) * LINE_H))
    local boxH = HEADER_H + bodyH + 0.010
    _box.setSize(BOX_W, boxH)
    Bridge.UI.setSize(_body, BODY_W, bodyH)

    -- 统一采用安全绝对定位（避免把自定义 CFrame 相对锚定到原生 CSimpleButton 导致按 F10 重排控制台时闪退）
    local left, bottom = 0.492, 0.195
    local bar = detectBarRect()
    if bar ~= nil then
        left = math.min(0.792, bar.right) - BOX_W
        bottom = bar.top + TOOLTIP_GAP
    end
    left = math.max(0.006, math.min(0.796 - BOX_W, left))
    bottom = math.max(0.010, math.min(0.590 - boxH, bottom))
    Bridge.UI.setAbsPos(_box.root, Bridge.UI.Anchor.BOTTOM_LEFT, left, bottom)

    _visible = true
    _activeSlot = slot0
    _activeBtn = btn
    _activeItem = item
    _shownTicks = 0
    _enterFocus = nil
    if type(Bridge.UI.getMouseFocusFrame) == "function" then
        local focus, supported = Bridge.UI.getMouseFocusFrame()
        if supported then
            _enterFocus = focus
        end
    end

    _box.setVisible(true)
end

---0.10s 本地看门狗：只要鼠标焦点离格、窗口失焦、打开弹窗、切换选中或槽位物品变化，立即隐藏
local function watchdogTick()
    if not _visible then
        return
    end
    _shownTicks = _shownTicks + 1

    if type(UiPool.topModal) == "function" and UiPool.topModal() ~= nil then
        hide()
        return
    end
    if type(Bridge.UI.isWindowActive) == "function" and not Bridge.UI.isWindowActive() then
        hide()
        return
    end

    local lp = Bridge.Player.localPlayer()
    if lp == nil then
        hide()
        return
    end
    local hero = Hero.get(lp)
    if hero == nil or (type(Bridge.Unit.isSelected) == "function" and not Bridge.Unit.isSelected(hero, lp)) then
        hide()
        return
    end

    local item, _, _, cfgId = Equipment.getNativeItemAtSlot(lp, _activeSlot)
    if item == nil or cfgId == nil or item ~= _activeItem then
        hide()
        return
    end

    if type(Bridge.UI.getMouseFocusFrame) == "function" then
        local focus, supported = Bridge.UI.getMouseFocusFrame()
        if supported then
            if _enterFocus ~= nil then
                -- 引擎可准确返回当前原生按钮焦点：只要鼠标离开该帧（变为 nil/0 或其他帧），立刻隐藏
                if focus ~= _enterFocus then
                    hide()
                    return
                end
            else
                -- 某些 KKWE 版本原生 SimpleButton 返回 0：移入任何其他 UI 帧即隐 + 安全超时兜底
                if focus ~= nil or _shownTicks >= FALLBACK_MAX_TICKS then
                    hide()
                    return
                end
            end
            return
        end
    end

    if _shownTicks >= FALLBACK_MAX_TICKS then
        hide()
    end
end

---探测原生物品栏按钮下标基准（优先校验 KKWE 1 基 1..6，再兼容 0 基 0..5）
---按去重后的真实独立按钮数判定：若 1..6 存在 6 个互异按钮（含第 6 格），则必为 1 基，
---避免 0 号位返回非零父/占位句柄时误判为 0 基导致整体错位且右下角第 6 格漏绑。
---@return integer
local function detectSlotBase()
    local function countDistinct(base)
        local seen = {}
        local count = 0
        for slot = 0, EquipConfig.nativeSlots - 1 do
            local b = Bridge.UI.getInventoryBarButton(base + slot)
            if b ~= nil and not seen[b] then
                seen[b] = true
                count = count + 1
            end
        end
        return count
    end
    local count1 = countDistinct(1)
    if count1 >= EquipConfig.nativeSlots then
        return 1
    end
    local count0 = countDistinct(0)
    if count0 >= EquipConfig.nativeSlots then
        return 0
    end
    return count1 >= count0 and 1 or 0
end

---绑定原生物品栏 6 格鼠标悬停（含 CLICK 立即收起；跳过原生按钮 Enable 切换防 F10 异常）
---@return integer 成功绑定格数
local function bindInventoryButtons()
    local base = detectSlotBase()
    local bound = 0
    local nativeOpts = { skipEnableToggle = true }
    for slot = 0, EquipConfig.nativeSlots - 1 do
        local btn = Bridge.UI.getInventoryBarButton(base + slot)
        if btn ~= nil then
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                show(slot, btn)
            end, nativeOpts)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                hide()
            end, nativeOpts)
            if Bridge.UI.Event.CLICK ~= nil then
                Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                    hide()
                end, nativeOpts)
            end
            bound = bound + 1
        end
    end
    if bound > 0 then
        Bridge.Log.info("[ItemTip] 原生物品栏下标基准 base=", base, " 绑定=", bound)
    end
    return bound
end

function ItemTip.init()
    if _inited then
        return
    end
    _inited = true

    ensureFrame()

    if type(UiPool.onModalStateChanged) == "function" then
        UiPool.onModalStateChanged(function(isOpen)
            if isOpen then
                hide()
            end
        end)
    end
    if type(Bridge.onUnitSelected) == "function" then
        Bridge.onUnitSelected(function(_, p)
            if Bridge.Player.isLocal(p) then
                hide()
            end
        end)
    end
    if type(Bridge.onUnitDeselected) == "function" then
        Bridge.onUnitDeselected(function(_, p)
            if Bridge.Player.isLocal(p) then
                hide()
            end
        end)
    end
    if Bridge.Event ~= nil and type(Bridge.Event.onEsc) == "function" then
        Bridge.Event.onEsc(function(p)
            if Bridge.Player.isLocal(p) then
                hide()
            end
        end)
    end
    Bridge.Timer.every(0.10, watchdogTick)

    local tries = 0
    local function tryBind()
        tries = tries + 1
        local bound = bindInventoryButtons()
        if bound >= EquipConfig.nativeSlots then
            Bridge.Log.info("[ItemTip] 原生物品栏装备悬浮提示已绑定", bound, "格（含防粘滞看门狗）")
            local first = Bridge.UI.getInventoryBarButton(detectSlotBase())
            local r = first ~= nil and Bridge.UI.getFrameRect(first) or nil
            if r ~= nil then
                Bridge.Log.info(string.format("[ItemTip] 首格矩形 x %.3f~%.3f y %.3f~%.3f",
                    r.left, r.right, r.bottom, r.top))
            end
            return
        end
        if tries < 20 then
            Bridge.Timer.after(0.5, tryBind)
        elseif bound > 0 then
            Bridge.Log.info("[ItemTip] 原生物品栏装备悬浮提示已绑定", bound, "格（部分，含防粘滞看门狗）")
        else
            Bridge.Log.warn("[ItemTip] 未能绑定原生物品栏按钮，装备悬浮提示不可用")
        end
    end
    Bridge.Timer.after(1.0, tryBind)
end

return ItemTip
