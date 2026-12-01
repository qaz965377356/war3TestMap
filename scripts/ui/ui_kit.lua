---[L3] 组件化 UI 积木（严格对齐《防守图自定义 UI 规格书 V1》Design Tokens）
---5 大高频复用组件：CreatePanel / CreateCard / CreateCooldownBtn / CreateProgressBar / Tooltip。
---铁律：
---  * 全部组件在各自面板初始化时预创建一次，运行期仅 Show/Hide + 刷文本贴图（禁止高频建帧）。
---  * Tooltip 全局唯一实例、鼠标穿透（TEXT 不拦截点击）、自动换行、大数字格式化。
---  * KKWE 无 ESC 键盘事件 API（kkapi 无 DzTriggerRegisterKeyEvent）：顶层关闭统一走关闭按钮，
---    由 ui_pool 维护弹窗栈（L3 优先于 L2）。

local Bridge = require "bridge.engine_bridge"
local UiLayoutCfg = require "config.ui_layout_cfg"

---@class UiKit
local UiKit = {}

UiKit.cfg = UiLayoutCfg

------------------------------------------------------------------
-- 基础工具
------------------------------------------------------------------

---大数字格式化（>10000 → 1.45万；>1000 → 1.2K 可选）
---@param n number
---@return string
function UiKit.FormatNumber(n)
    n = math.floor(n or 0)
    if n >= 100000000 then
        return string.format("%.2f亿", n / 100000000)
    elseif n >= 10000 then
        return string.format("%.2f万", n / 10000)
    end
    return tostring(n)
end

---按 Design Tokens 着色
---@param colorKey string colors 表键
---@param text string
---@return string
function UiKit.Color(colorKey, text)
    local hex = UiLayoutCfg.colors[colorKey]
    if hex == nil then
        return text
    end
    return Bridge.Util.colorText(string.lower(hex), text)
end

---品质色着色
---@param rarity integer 品阶 1~6
---@param text string
---@return string
function UiKit.RarityColor(rarity, text)
    local hex = UiLayoutCfg.rarityColors[rarity] or UiLayoutCfg.rarityColors[1]
    return Bridge.Util.colorText(string.lower(hex), text)
end

---元素色着色
---@param element string
---@param text string
---@return string
function UiKit.ElementColor(element, text)
    local hex = UiLayoutCfg.elementColors[element]
    if hex == nil then
        return text
    end
    return Bridge.Util.colorText(string.lower(hex), text)
end

------------------------------------------------------------------
-- CreatePanel：黑底 + 暗金描边 + 标题 + 关闭按钮的面板容器
---opts = { name, w, h, pos={anchor,x,y}, parent, alpha, title, closable }
------------------------------------------------------------------
function UiKit.CreatePanel(opts)
    local parent = opts.parent or Bridge.UI.getGameUI()
    local root = Bridge.UI.createBackdrop(opts.name or "kit_panel", parent, UiLayoutCfg.tex.panelTex, opts.w, opts.h)
    Bridge.UI.setAlpha(root, opts.alpha or 240)
    local pos = opts.pos or { anchor = Bridge.UI.Anchor.CENTER, x = 0.40, y = 0.32 }
    Bridge.UI.setAbsPos(root, pos.anchor, pos.x, pos.y)

    -- 内嵌暗色底（四周缩进 0.005 露出外框暗金镶边，达到 #14161D 观感）
    local dark = Bridge.UI.createBackdrop(opts.name .. "_dark", root, UiLayoutCfg.tex.darkBg, opts.w - 0.010, opts.h - 0.010)
    Bridge.UI.setAlpha(dark, 210)
    Bridge.UI.setRelPos(dark, Bridge.UI.Anchor.CENTER, root, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(dark, true)

    -- 暗金标题栏 + 金线分隔
    local titleH = 0.026
    local titleBar = Bridge.UI.createBackdrop(opts.name .. "_tbar", root, UiLayoutCfg.tex.darkBg, opts.w - 0.012, titleH)
    Bridge.UI.setAlpha(titleBar, 225)
    Bridge.UI.setRelPos(titleBar, Bridge.UI.Anchor.TOP, root, Bridge.UI.Anchor.TOP, 0, -0.004)
    Bridge.UI.setIgnoreTrackEvents(titleBar, true)

    local goldBar = Bridge.UI.createBackdrop(opts.name .. "_gbar", root, UiLayoutCfg.tex.goldBar, opts.w - 0.012, 0.002)
    Bridge.UI.setAlpha(goldBar, 210)
    Bridge.UI.setRelPos(goldBar, Bridge.UI.Anchor.TOP, root, Bridge.UI.Anchor.TOP, 0, -(0.004 + titleH))
    Bridge.UI.setIgnoreTrackEvents(goldBar, true)

    local title = Bridge.UI.createText(opts.name .. "_title", root,
        UiKit.Color("gold", opts.title or ""), 0.0125, Bridge.UI.Align.CENTER, opts.w - 0.06, titleH)
    Bridge.UI.setRelPos(title, Bridge.UI.Anchor.TOP, root, Bridge.UI.Anchor.TOP, 0, -0.004)
    Bridge.UI.setIgnoreTrackEvents(title, true)

    local closeBtn = nil
    if opts.closable ~= false then
        closeBtn = Bridge.japi.DzCreateFrameByTagName("BUTTON", opts.name .. "_close", root, "", 0)
        if closeBtn ~= nil and closeBtn ~= 0 then
            Bridge.japi.DzFrameSetSize(closeBtn, 0.032, 0.020)
            Bridge.UI.setRelPos(closeBtn, Bridge.UI.Anchor.TOP_RIGHT, root, Bridge.UI.Anchor.TOP_RIGHT, -0.006, -0.004)
            local closeBg = Bridge.UI.createBackdrop(opts.name .. "_cbg", closeBtn, UiLayoutCfg.tex.cardTex, 0.032, 0.020)
            Bridge.UI.setAlpha(closeBg, 220)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(closeBg, closeBtn)
            end
            Bridge.UI.setIgnoreTrackEvents(closeBg, true)
            local closeTxt = Bridge.UI.createText(opts.name .. "_ctxt", closeBtn,
                UiKit.Color("danger", "[X]"), 0.0095, Bridge.UI.Align.CENTER, 0.032, 0.016)
            Bridge.UI.setRelPos(closeTxt, Bridge.UI.Anchor.CENTER, closeBtn, Bridge.UI.Anchor.CENTER, 0, 0)
            Bridge.UI.setIgnoreTrackEvents(closeTxt, true)
        end
    end

    ---@class KitPanel
    local panel = {
        root = root,
        dark = dark,
        titleBar = titleBar,
        goldBar = goldBar,
        title = title,
        closeBtn = closeBtn,
        w = opts.w,
        h = opts.h,
        ---设置标题文本
        setTitle = function(text)
            Bridge.japi.DzFrameSetText(title, UiKit.Color("gold", text))
        end,
        setVisible = function(show)
            Bridge.UI.setVisible(root, show)
        end,
        ---关闭按钮回调绑定（ui_pool 使用）
        onClose = function(fn)
            if closeBtn ~= nil and closeBtn ~= 0 then
                Bridge.UI.onEvent(closeBtn, Bridge.UI.Event.CLICK, fn)
            end
        end,
    }
    return panel
end

------------------------------------------------------------------
-- CreateCard：品质光带卡（图标 + 标题 + 描述 + 点击按钮）
---opts = { name, parent, w, h, onClick, onEnter, onLeave }
------------------------------------------------------------------
function UiKit.CreateCard(opts)
    local w = opts.w or 0.150
    local h = opts.h or 0.190
    local card = Bridge.UI.createBackdrop(opts.name, opts.parent, UiLayoutCfg.tex.cardTex, w, h)
    Bridge.UI.setAlpha(card, 220)

    -- 品质光带（3px 顶条，随品质换色）
    local band = Bridge.UI.createBackdrop(opts.name .. "_band", card, UiLayoutCfg.tex.goldBar, w, 0.004)
    Bridge.UI.setRelPos(band, Bridge.UI.Anchor.TOP, card, Bridge.UI.Anchor.TOP, 0, -0.002)
    Bridge.UI.setIgnoreTrackEvents(band, true)

    local icon = Bridge.UI.createBackdrop(opts.name .. "_icon", card, UiLayoutCfg.tex.cardTex, 0.045, 0.045)
    Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.TOP, card, Bridge.UI.Anchor.TOP, 0, -0.014)
    Bridge.UI.setIgnoreTrackEvents(icon, true)

    local title = Bridge.UI.createText(opts.name .. "_title", card, "", 0.0105, Bridge.UI.Align.CENTER, w - 0.01, 0.016)
    Bridge.UI.setRelPos(title, Bridge.UI.Anchor.TOP, card, Bridge.UI.Anchor.TOP, 0, -0.064)
    Bridge.UI.setIgnoreTrackEvents(title, true)

    local desc = Bridge.UI.createText(opts.name .. "_desc", card, "", 0.0085, Bridge.UI.Align.CENTER, w - 0.014, h - 0.090)
    Bridge.UI.setRelPos(desc, Bridge.UI.Anchor.TOP, card, Bridge.UI.Anchor.TOP, 0, -0.082)
    Bridge.UI.setIgnoreTrackEvents(desc, true)

    -- 整卡点击按钮（透明 BUTTON 覆盖）
    local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", opts.name .. "_btn", card, "", 0)
    if btn ~= nil and btn ~= 0 then
        Bridge.japi.DzFrameSetSize(btn, w, h)
        if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
            Bridge.japi.DzFrameSetAllPoints(btn, card)
        end
        if opts.onClick ~= nil then
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, opts.onClick)
        end
        if opts.onEnter ~= nil then
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, opts.onEnter)
        end
        if opts.onLeave ~= nil then
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, opts.onLeave)
        end
    end

    ---@class KitCard
    local out = {
        root = card,
        band = band,
        icon = icon,
        title = title,
        desc = desc,
        btn = btn,
        ---设置品质（1~6：光带贴图区分；标题着色由 setTexts 配合 RarityColor 使用）
        setQuality = function(rarity)
            if rarity ~= nil and rarity >= 4 then
                Bridge.UI.setTexture(band, UiLayoutCfg.tex.goldBar)
                Bridge.UI.setAlpha(band, 255)
            else
                Bridge.UI.setTexture(band, UiLayoutCfg.tex.darkBg)
                Bridge.UI.setAlpha(band, 180)
            end
        end,
        ---设置图标贴图
        setIcon = function(tex)
            Bridge.UI.setTexture(icon, tex)
        end,
        ---设置标题/描述文本
        setTexts = function(titleText, descText)
            Bridge.japi.DzFrameSetText(title, titleText)
            Bridge.japi.DzFrameSetText(desc, descText)
        end,
        setVisible = function(show)
            Bridge.UI.setVisible(card, show)
        end,
    }
    return out
end

------------------------------------------------------------------
-- CreateCooldownBtn：冷却指令按钮（图标 + 标题 + 动态副文本 + 冷却遮罩文本）
------------------------------------------------------------------
function UiKit.CreateCooldownBtn(opts)
    local action = Bridge.UI.createActionButton({
        name = opts.name,
        parent = opts.parent,
        w = opts.w or 0.104,
        h = opts.h or 0.030,
        icon = opts.icon,
        title = opts.title or "",
        subTitle = opts.subTitle or "",
        onClick = opts.onClick,
        onEnter = opts.onEnter,
        onLeave = opts.onLeave,
    })
    ---@class KitCooldownBtn
    local out = {
        root = action.root,
        handle = action,
        setTitle = action.setTitle,
        setSubText = action.setSubText,
        setVisible = action.setVisible,
        ---设置冷却读数（nil = 就绪）
        setCooldown = function(seconds)
            if seconds ~= nil and seconds > 0 then
                action.setSubText(Bridge.Util.colorText("e5484d", seconds .. "s"))
                action.setEnabledStyle(false)
            else
                action.setEnabledStyle(true)
            end
        end,
        setEnabledStyle = action.setEnabledStyle,
    }
    return out
end

------------------------------------------------------------------
-- CreateProgressBar：双帧进度条（底 + 金色填充，宽度按比例伸缩）
------------------------------------------------------------------
function UiKit.CreateProgressBar(opts)
    local w = opts.w or 0.20
    local h = opts.h or 0.010
    local bg = Bridge.UI.createBackdrop(opts.name .. "_bg", opts.parent, UiLayoutCfg.tex.darkBg, w, h)
    Bridge.UI.setAlpha(bg, 240)
    Bridge.UI.setIgnoreTrackEvents(bg, true)
    if opts.relFrame ~= nil then
        Bridge.UI.setRelPos(bg, opts.anchor or Bridge.UI.Anchor.BOTTOM, opts.relFrame,
            opts.relAnchor or opts.anchor or Bridge.UI.Anchor.BOTTOM, opts.ox or 0, opts.oy or 0.006)
    end
    local fill = Bridge.UI.createBackdrop(opts.name .. "_fill", bg, UiLayoutCfg.tex.goldBar, w, h)
    Bridge.UI.setAlpha(fill, 255)
    Bridge.UI.setRelPos(fill, Bridge.UI.Anchor.LEFT, bg, Bridge.UI.Anchor.LEFT, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(fill, true)

    ---@class KitProgressBar
    local bar = {
        root = bg,
        fill = fill,
        w = w,
        ---设置进度 0~1
        setRatio = function(ratio)
            ratio = math.max(0, math.min(1, ratio or 0))
            Bridge.japi.DzFrameSetSize(fill, math.max(0.001, w * ratio), h)
        end,
        setVisible = function(show)
            Bridge.UI.setVisible(bg, show)
        end,
    }
    return bar
end

------------------------------------------------------------------
-- Tooltip：全局唯一悬浮提示（鼠标穿透 + 自动换行 + 大数字格式化）
------------------------------------------------------------------
local _tip = nil

---初始化全局 Tooltip（各面板 init 时调用一次；重复调用安全）
---@param parent any|nil 挂载父帧（默认 GameUI）
function UiKit.InitTooltip(parent)
    if _tip ~= nil then
        return _tip
    end
    parent = parent or Bridge.UI.getGameUI()
    local root = Bridge.UI.createBackdrop("kit_tooltip", parent, UiLayoutCfg.tex.tipTex, 0.20, 0.075)
    Bridge.UI.setAlpha(root, 250)
    Bridge.UI.setIgnoreTrackEvents(root, true)
    local title = Bridge.UI.createText("kit_tooltip_title", root, "", 0.0105, Bridge.UI.Align.LEFT, 0.19, 0.016)
    Bridge.UI.setRelPos(title, Bridge.UI.Anchor.TOP_LEFT, root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.004)
    Bridge.UI.setIgnoreTrackEvents(title, true)
    local body = Bridge.UI.createText("kit_tooltip_body", root, "", 0.0088, Bridge.UI.Align.LEFT, 0.19, 0.052)
    Bridge.UI.setRelPos(body, Bridge.UI.Anchor.TOP_LEFT, root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.022)
    Bridge.UI.setIgnoreTrackEvents(body, true)
    _tip = { root = root, title = title, body = body }
    Bridge.UI.setVisible(root, false)
    return _tip
end

---显示 Tooltip（固定锚点定位；TEXT 帧天然鼠标穿透）
---@param titleText string
---@param bodyText string
---@param x number
---@param y number
---@param w number|nil 宽度
function UiKit.ShowTooltip(titleText, bodyText, x, y, w)
    if _tip == nil then
        return
    end
    Bridge.japi.DzFrameSetText(_tip.title, titleText)
    Bridge.japi.DzFrameSetText(_tip.body, bodyText)
    Bridge.japi.DzFrameSetSize(_tip.root, w or 0.20, 0.075)
    Bridge.UI.setAbsPos(_tip.root, Bridge.UI.Anchor.TOP_LEFT, x, y)
    Bridge.UI.setVisible(_tip.root, true)
end

---隐藏 Tooltip
function UiKit.HideTooltip()
    if _tip ~= nil then
        Bridge.UI.setVisible(_tip.root, false)
    end
end

Bridge.Log.info("[UiKit] 组件化 UI 积木就绪（面板/卡片/冷却按钮/进度条/Tooltip）")

return UiKit
