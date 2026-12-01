---[L3] 英雄专属微件（规格书 组件 F·2；原生血条正上方，高度极薄）
---维拉：[ 当前元素胶囊 ] | 共鸣进度条 + 层数 | 棱镜 ◆◆
---霍克：[ 护盾吸收条 ] | 全军总攻倒计时（战意高光）
---仅选择了对应英雄的玩家本机显示；数据源 Defense.state.heroSpec[pid]（同步状态），
---0.15s 节流刷新，全部预创建复用。

local Bridge = require "bridge.engine_bridge"
local UiKit = require "ui.ui_kit"
local UiLayoutCfg = require "config.ui_layout_cfg"

---@class WidgetHeroSpec
local Widget = {}

local _inited = false
local _root = nil
-- 维拉部件
local _velaElement = nil
local _velaResonance = nil -- 进度条
local _velaText = nil
local _velaPrism = nil
-- 霍克部件
local _hawkeShield = nil -- 进度条
local _hawkeText = nil

---读取本机英雄的专属微件类型（"vela" / "hawke" / nil）
local function localWidgetType()
    local lp = Bridge.Player.localPlayer()
    local pid = lp ~= nil and Bridge.Player.idOf(lp) or -1
    local Defense = require "modules.defense"
    return Defense.state.heroSpecWidget ~= nil and Defense.state.heroSpecWidget[pid] or nil
end

---构建（幂等）
local function build()
    if _inited or not Bridge.UI.isAvailable() then
        return
    end
    local gameUI = Bridge.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        return
    end
    _inited = true

    local cfg = UiLayoutCfg.hud.heroWidget
    _root = Bridge.UI.createBackdrop("spec_widget", gameUI, UiLayoutCfg.tex.darkBg, cfg.w, cfg.h)
    Bridge.UI.setAlpha(_root, 200)
    Bridge.UI.setAbsPos(_root, Bridge.UI.Anchor.BOTTOM, cfg.x, cfg.y)

    -- 维拉：元素胶囊 + 共鸣条 + 棱镜
    _velaElement = Bridge.UI.createBackdrop("spec_vela_elem", _root, UiLayoutCfg.tex.cardTex, 0.050, 0.022)
    Bridge.UI.setRelPos(_velaElement, Bridge.UI.Anchor.LEFT, _root, Bridge.UI.Anchor.LEFT, 0.004, 0)
    local velaElemText = Bridge.UI.createText("spec_vela_elem_txt", _velaElement, "", 0.0088,
        Bridge.UI.Align.CENTER, 0.050, 0.016)
    Bridge.UI.setRelPos(velaElemText, Bridge.UI.Anchor.CENTER, _velaElement, Bridge.UI.Anchor.CENTER, 0, 0)
    Widget._velaElemText = velaElemText

    _velaResonance = UiKit.CreateProgressBar({
        name = "spec_vela_bar", parent = _root, w = 0.080, h = 0.008,
        relFrame = _root, anchor = Bridge.UI.Anchor.LEFT,
        relAnchor = Bridge.UI.Anchor.LEFT, ox = 0.060, oy = 0,
    })
    _velaText = Bridge.UI.createText("spec_vela_txt", _root, "", 0.0085,
        Bridge.UI.Align.LEFT, 0.100, 0.014)
    Bridge.UI.setRelPos(_velaText, Bridge.UI.Anchor.LEFT, _root, Bridge.UI.Anchor.LEFT, 0.060, 0.004)
    _velaPrism = Bridge.UI.createText("spec_vela_prism", _root, "", 0.0095,
        Bridge.UI.Align.LEFT, 0.040, 0.014)
    Bridge.UI.setRelPos(_velaPrism, Bridge.UI.Anchor.RIGHT, _root, Bridge.UI.Anchor.RIGHT, -0.006, 0)

    -- 霍克：护盾条 + 文本
    _hawkeShield = UiKit.CreateProgressBar({
        name = "spec_hawke_bar", parent = _root, w = 0.085, h = 0.008,
        relFrame = _root, anchor = Bridge.UI.Anchor.LEFT,
        relAnchor = Bridge.UI.Anchor.LEFT, ox = 0.006, oy = 0,
    })
    _hawkeText = Bridge.UI.createText("spec_hawke_txt", _root, "", 0.0085,
        Bridge.UI.Align.LEFT, 0.160, 0.014)
    Bridge.UI.setRelPos(_hawkeText, Bridge.UI.Anchor.LEFT, _root, Bridge.UI.Anchor.LEFT, 0.006, 0.004)

    Bridge.Timer.every(0.15, refresh)
    Bridge.Log.info("[Widget] 英雄专属微件就绪（维拉元素轮/霍克护盾条）")
end

---刷新（0.15s 节流）
local refresh
refresh = function()
    local widgetType = localWidgetType()
    if widgetType == nil then
        if _root ~= nil and _root ~= 0 then
            Bridge.UI.setVisible(_root, false)
        end
        return
    end
    local lp = Bridge.Player.localPlayer()
    local pid = Bridge.Player.idOf(lp)
    local Defense = require "modules.defense"
    local spec = Defense.state.heroSpec ~= nil and Defense.state.heroSpec[pid] or nil
    Bridge.UI.setVisible(_root, true)

    if widgetType == "vela" then
        local st = spec ~= nil and spec.vela or nil
        local element = st ~= nil and st.element or "fire"
        local elemNames = { fire = "🔥火", frost = "❄冰", thunder = "⚡雷" }
        local elemHex = string.lower(UiLayoutCfg.elementColors[element] or "FFFFFF")
        Bridge.japi.DzFrameSetText(Widget._velaElemText,
            Bridge.Util.colorText(elemHex, elemNames[element] or element))
        local res = st ~= nil and st.resonance or 0
        _velaResonance.setRatio(res / 10)
        Bridge.japi.DzFrameSetText(_velaText,
            Bridge.Util.colorText("a7b0c0", "共鸣 ")
                .. Bridge.Util.colorText("f5c451", res .. "/10")
                .. Bridge.Util.colorText("a7b0c0", string.format("  (+%.1f%%CDR +%.1f%%法爆)", res * 1.2, res * 1.8)))
        local prism = st ~= nil and st.prism or 0
        local prismStr = prism >= 2 and "◆◆" or (prism >= 1 and "◆◇" or "◇◇")
        Bridge.japi.DzFrameSetText(_velaPrism,
            Bridge.Util.colorText("b86bff", "棱镜 " .. prismStr))
        Bridge.UI.setVisible(_velaElement, true)
        Bridge.UI.setVisible(_velaResonance.root, true)
        Bridge.UI.setVisible(_velaText, true)
        Bridge.UI.setVisible(_velaPrism, true)
        Bridge.UI.setVisible(_hawkeShield.root, false)
        Bridge.UI.setVisible(_hawkeText, false)
    else -- hawke
        local st = spec ~= nil and spec.hawke or nil
        local remain = st ~= nil and st.shieldRemain or 0
        local maxV = st ~= nil and st.shieldMax or 0
        _hawkeShield.setRatio(maxV > 0 and (remain / maxV) or 0)
        local rally = st ~= nil and st.rallyRemain or 0
        local rallyText = rally > 0
            and Bridge.Util.colorText("ff4d4d", "  ⚔ 全军总攻 " .. rally .. "s")
            or ""
        Bridge.japi.DzFrameSetText(_hawkeText,
            Bridge.Util.colorText("a7b0c0", "🛡 护盾 ")
                .. Bridge.Util.colorText("f5c451", UiKit.FormatNumber(remain))
                .. rallyText)
        Bridge.UI.setVisible(_velaElement, false)
        Bridge.UI.setVisible(_velaResonance.root, false)
        Bridge.UI.setVisible(_velaText, false)
        Bridge.UI.setVisible(_velaPrism, false)
        Bridge.UI.setVisible(_hawkeShield.root, true)
        Bridge.UI.setVisible(_hawkeText, true)
    end
end

---初始化（选人结束后调用）
function Widget.init()
    build()
end

return Widget
