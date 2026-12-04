---[L3/UI] 局终战报结算面板（「曜金黑曜」L3 弹窗）
---对局结束时只读渲染各玩家伤害、击杀、反应、拆毁建筑、战力与 MVP，ESC 或关闭按钮收起。

local Bridge = require "bridge.engine_bridge"
local UiKit = require "ui.ui_kit"
local UiPool = require "ui.ui_pool"
local UiLayoutCfg = require "config.ui_layout_cfg"

---@class PanelMatchReport
local PanelReport = {}

local MODAL_NAME = "match_report"
local _panel = nil
local _summaryText = nil
local _rowTexts = {}

local function formatTime(sec)
    sec = math.max(0, math.floor(tonumber(sec) or 0))
    return string.format("%02d:%02d", math.floor(sec / 60), sec % 60)
end

local function ensurePanel()
    if _panel ~= nil or not Bridge.UI.isAvailable() then
        return _panel ~= nil
    end
    local gameUI = Bridge.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        return false
    end

    local w, h = 0.560, 0.340
    _panel = UiKit.CreatePanel({
        name = "match_report_panel",
        parent = gameUI,
        w = w,
        h = h,
        pos = { anchor = Bridge.UI.Anchor.CENTER, x = 0.40, y = 0.355 },
        title = UiKit.Color("gold", "烈阳守望 · 局终战报"),
        closable = true,
    })
    _panel.onClose(function()
        UiPool.close(MODAL_NAME)
    end)

    _summaryText = Bridge.UI.createText("match_report_summary", _panel.root, "", 0.0112,
        Bridge.UI.Align.CENTER, w - 0.024, 0.036)
    Bridge.UI.setRelPos(_summaryText, Bridge.UI.Anchor.TOP, _panel.root, Bridge.UI.Anchor.TOP, 0, -0.042)
    Bridge.UI.setIgnoreTrackEvents(_summaryText, true)

    local box = UiKit.CreateBox({
        name = "match_report_box",
        parent = _panel.root,
        w = w - 0.028,
        h = 0.212,
        borderTex = UiLayoutCfg.tex.borderSlate,
        fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0012,
        ignoreTrack = true,
    })
    Bridge.UI.setRelPos(box.root, Bridge.UI.Anchor.TOP, _panel.root, Bridge.UI.Anchor.TOP, 0, -0.084)

    for i = 1, 4 do
        local rowBox = UiKit.CreateBox({
            name = "match_report_row_" .. i,
            parent = box.root,
            w = w - 0.040,
            h = 0.046,
            borderTex = UiLayoutCfg.tex.borderDim,
            fillTex = UiLayoutCfg.tex.fillSlate,
            inset = 0.0010,
            ignoreTrack = true,
        })
        Bridge.UI.setRelPos(rowBox.root, Bridge.UI.Anchor.TOP, box.root, Bridge.UI.Anchor.TOP,
            0, -0.006 - (i - 1) * 0.050)
        local txt = Bridge.UI.createText("match_report_rtxt_" .. i, rowBox.root, "", 0.0102,
            Bridge.UI.Align.LEFT_TOP, w - 0.054, 0.038)
        Bridge.UI.setRelPos(txt, Bridge.UI.Anchor.TOP_LEFT, rowBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.004)
        Bridge.UI.setIgnoreTrackEvents(txt, true)
        _rowTexts[i] = { box = rowBox, txt = txt }
    end

    local closeBtn = UiKit.CreateButton({
        name = "match_report_close_btn",
        parent = _panel.root,
        w = 0.140,
        h = 0.028,
        text = UiKit.Color("gold", "关闭战报 [ESC]"),
        fontSize = 0.0106,
        style = "gold",
        onClick = function()
            UiPool.close(MODAL_NAME)
        end,
    })
    Bridge.UI.setRelPos(closeBtn.root, Bridge.UI.Anchor.BOTTOM, _panel.root, Bridge.UI.Anchor.BOTTOM, 0, 0.010)

    _panel.setVisible(false)
    UiPool.register(MODAL_NAME, _panel.root, { layer = 3, group = "modal", visible = false })
    return true
end

---展示局终战报面板
---@param snapshot table|nil
function PanelReport.show(snapshot)
    if not ensurePanel() then
        return
    end
    snapshot = snapshot or require("modules.match_report").getSnapshot()
    local isWin = snapshot.result == "victory"
    _panel.setTitle(isWin and UiKit.Color("ok", "战斗胜利 · 烈阳永耀") or UiKit.Color("danger", "防守结束 · 战报结算"))

    local okMeta, Meta = pcall(require, "systems.meta_progression")
    local metaNote = ""
    if isWin and okMeta and type(Meta) == "table" then
        local lp = Bridge.Player.localPlayer()
        if lp ~= nil then
            metaNote = "  |  " .. Meta.getSummaryText(Bridge.Player.idOf(lp))
        end
    end
    Bridge.UI.setText(_summaryText,
        UiKit.Color("gold", string.format("难度：%s  |  波次：第 %d 波%s  |  用时：%s",
            snapshot.diffName or "N1", snapshot.wave or 0,
            snapshot.endless and "（无尽）" or "", formatTime(snapshot.elapsedSeconds)))
        .. UiKit.Color("cyan", metaNote))

    local rows = snapshot.rows or {}
    for i = 1, 4 do
        local r = _rowTexts[i]
        local d = rows[i]
        if d ~= nil then
            r.box.setVisible(true)
            r.box.setBorderTex(d.isMvp and UiLayoutCfg.tex.borderGoldBright or UiLayoutCfg.tex.borderDim)
            local mvpTag = d.isMvp and UiKit.Color("gold", "[MVP] ") or ""
            local line = mvpTag
                .. UiKit.Color("textMain", d.playerName .. " · " .. d.heroName)
                .. "   " .. UiKit.Color("purple", "战力 " .. UiKit.FormatNumber(d.power or 0))
                .. "|n" .. UiKit.Color("textSub",
                    string.format("输出 %s  |  击杀 %d（Boss %d） |  元素反应 %d  |  拆毁建筑 %d",
                        UiKit.FormatNumber(d.damage or 0), d.kills or 0, d.bossKills or 0,
                        d.reactions or 0, d.buildings or 0))
            Bridge.UI.setText(r.txt, line)
        else
            r.box.setVisible(false)
        end
    end

    UiPool.open(MODAL_NAME)
end

return PanelReport
