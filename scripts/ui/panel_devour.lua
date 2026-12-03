---吞噬丹选择面板
---在英雄原生物品栏点击吞噬丹（或通过装备宠物 -pet 的「吞噬丹选择装备」按钮）打开：
---列出英雄 6 格装备与备用背包装备，点击任意一件即消耗 1 颗吞噬丹永久吞噬。
---渲染只读本机数据；实际吞噬通过 UiSync 同步回调在服务端校验并执行。

local Bridge = require "bridge.engine_bridge"
local UiPool = require "ui.ui_pool"
local UiKit = require "ui.ui_kit"
local UiSync = require "core.ui_sync"
local UiLayoutCfg = require "config.ui_layout_cfg"
local EquipConfig = require "config.items_cfg"
local Equipment = require "modules.equip_system"

---@class GameDevourUI
local DevourUI = {}

local PANEL_W = 0.400
local PANEL_H = 0.320
local COLS = 7
local ROWS = 4
local CELL = 0.032
local CELL_GAP = 0.005
local GRID_Y = -0.068
local DETAIL_Y = -0.216

local TEX_EMPTY_ICON = [[ReplaceableTextures\PassiveButtons\PASBTNEvasion.blp]]

local _panel = nil
local _modal = nil
local _headerText = nil
local _hintText = nil
local _cells = {}
local _detailTitle = nil
local _detailBody = nil
local _hoverIndex = nil
local _boundSlots = {}
local _inited = false

---收集所有可吞噬条目（原生 6 格 + 备用背包）
---@param lp player
---@return table[]
local function collectSources(lp)
    local list = {}
    local natives = Equipment.getNativeItems(lp)
    for i = 1, #natives do
        local hit = natives[i]
        list[#list + 1] = {
            kind = "native", slot1 = hit.slot + 1,
            entry = hit.entry, cfg = hit.cfg,
        }
    end
    local bag = Equipment.getBagItems(lp)
    for i = 1, #bag do
        local cfg = EquipConfig.itemById[Equipment.entryId(bag[i])]
        if cfg ~= nil then
            list[#list + 1] = {
                kind = "bag", idx = i,
                entry = bag[i], cfg = cfg,
            }
        end
    end
    return list
end

---更新右侧详情（悬停优先，否则显示第一条）
---@param list table[]
local function updateDetail(list)
    if _detailTitle == nil or _detailBody == nil then
        return
    end
    local pick = list[_hoverIndex or 1]
    if pick == nil then
        Bridge.UI.setText(_detailTitle, UiKit.Color("gold", "吞噬装备"))
        Bridge.UI.setText(_detailBody, UiKit.Color("textSub",
            "当前没有可吞噬的装备。|n获得装备后可在英雄 6 格物品栏或备用背包中吞噬。"))
        return
    end
    local source = pick.kind == "native" and "英雄装备栏" or "备用背包"
    local title, body = Equipment.buildTooltip(pick.entry, "")
    Bridge.UI.setText(_detailTitle, title)
    Bridge.UI.setText(_detailBody, UiKit.Color("textSub", "[" .. source .. "] ") .. body)
end

local function refresh()
    if _modal == nil or _modal == 0 or not UiPool.isVisible("devour") then
        return
    end
    local lp = Bridge.Player.localPlayer()
    local pill = Equipment.getPillCount(lp)
    local list = collectSources(lp)

    if _headerText ~= nil then
        Bridge.UI.setText(_headerText,
            UiKit.Color("purple", "吞噬丹 ×" .. pill)
            .. "  " .. UiKit.Color("textSub", string.format("可吞噬 %d 件", #list)))
    end

    local maxCells = COLS * ROWS
    for i = 1, maxCells do
        local cell = _cells[i]
        if cell ~= nil then
            local pick = list[i]
            if pick ~= nil then
                local rarity = pick.entry.mythic ~= nil and 6 or (pick.cfg.rarity or 1)
                local rTex = UiLayoutCfg.rarityTex[rarity] or UiLayoutCfg.tex.accentWhite
                cell.box.setVisible(true)
                cell.box.setBorderTex(_hoverIndex == i and UiLayoutCfg.tex.borderGoldBright or rTex)
                cell.box.setFillTex(_hoverIndex == i and UiLayoutCfg.tex.fillSlateHover or UiLayoutCfg.tex.fillSlate)
                Bridge.UI.setTexture(cell.icon, pick.cfg.icon or TEX_EMPTY_ICON)
                Bridge.UI.setAlpha(cell.icon, 255)
                Bridge.UI.setText(cell.star, (pick.entry.star or 0) > 0 and UiKit.Color("gold", "★" .. pick.entry.star) or "")
                Bridge.UI.setText(cell.tag, pick.kind == "native" and "装" or "包")
            else
                cell.box.setVisible(false)
            end
        end
    end

    if _hintText ~= nil then
        if pill <= 0 then
            Bridge.UI.setText(_hintText, UiKit.Color("danger",
                "没有吞噬丹：请在装备商城购买（4000 金币）。"))
        elseif #list == 0 then
            Bridge.UI.setText(_hintText, UiKit.Color("textSub", "没有可吞噬的装备。"))
        else
            Bridge.UI.setText(_hintText, UiKit.Color("textSub",
                "点击任意装备立即吞噬（消耗 1 颗吞噬丹）；悬停查看属性。"))
        end
    end

    updateDetail(list)
end

local function buildPanel()
    if _modal ~= nil and _modal ~= 0 then
        return
    end
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[DevourUI] 当前环境不支持 DzFrame，吞噬选择面板不可用")
        return
    end

    _panel = UiKit.CreatePanel({
        name = "devour_panel_root",
        w = PANEL_W,
        h = PANEL_H,
        title = "吞噬丹 · 选择装备",
        pos = { anchor = Bridge.UI.Anchor.CENTER, x = 0.40, y = 0.355 },
        closable = true,
    })
    _modal = _panel.root
    _panel.onClose(function()
        UiPool.close("devour")
    end)

    _headerText = Bridge.UI.createText("devour_header_text", _modal, "", 0.0100,
        Bridge.UI.Align.LEFT, 0.220, 0.014)
    Bridge.UI.setRelPos(_headerText, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.014, -0.038)
    Bridge.UI.setIgnoreTrackEvents(_headerText, true)

    _hintText = Bridge.UI.createText("devour_hint_text", _modal, "", 0.0092,
        Bridge.UI.Align.LEFT, PANEL_W - 0.028, 0.012)
    Bridge.UI.setRelPos(_hintText, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.014, -0.052)
    Bridge.UI.setIgnoreTrackEvents(_hintText, true)

    local gridW = COLS * CELL + (COLS - 1) * CELL_GAP
    local gridX = (PANEL_W - gridW) / 2
    for i = 1, COLS * ROWS do
        local col = (i - 1) % COLS
        local row = math.floor((i - 1) / COLS)
        local box = UiKit.CreateBox({
            name = "devour_cell_" .. i, parent = _modal,
            w = CELL, h = CELL,
            borderTex = UiLayoutCfg.tex.borderDim, fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0012,
        })
        Bridge.UI.setRelPos(box.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT,
            gridX + col * (CELL + CELL_GAP), GRID_Y - row * (CELL + CELL_GAP))
        local icon = Bridge.UI.createBackdrop("devour_icon_" .. i, box.root, TEX_EMPTY_ICON, 0.027, 0.027)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.CENTER, box.root, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)
        local tag = Bridge.UI.createText("devour_tag_" .. i, box.root, "", 0.0076,
            Bridge.UI.Align.LEFT, 0.010, 0.010)
        Bridge.UI.setRelPos(tag, Bridge.UI.Anchor.TOP_LEFT, box.root, Bridge.UI.Anchor.TOP_LEFT, 0.0015, -0.0005)
        Bridge.UI.setIgnoreTrackEvents(tag, true)
        local star = Bridge.UI.createText("devour_star_" .. i, box.root, "", 0.0086,
            Bridge.UI.Align.RIGHT, CELL - 0.004, 0.010)
        Bridge.UI.setRelPos(star, Bridge.UI.Anchor.BOTTOM_RIGHT, box.root, Bridge.UI.Anchor.BOTTOM_RIGHT, -0.001, 0.0005)
        Bridge.UI.setIgnoreTrackEvents(star, true)

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "devour_btn_" .. i, box.root, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, CELL, CELL)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, box.root)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                local lp = Bridge.Player.localPlayer()
                if Equipment.getPillCount(lp) <= 0 then
                    Bridge.Player.msg(lp, Bridge.Util.colorText("ff6666", "需要吞噬丹（装备商城购买）。"), 4)
                    return
                end
                local list = collectSources(lp)
                local pick = list[i]
                if pick == nil then
                    return
                end
                if pick.kind == "native" then
                    UiSync.request("petDevour", tostring(pick.slot1))
                else
                    UiSync.request("bagDevour", tostring(pick.idx))
                end
                UiPool.close("devour")
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                _hoverIndex = i
                refresh()
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                _hoverIndex = nil
                refresh()
            end)
        end
        _cells[i] = { box = box, icon = icon, tag = tag, star = star, btn = btn }
    end

    local detail = UiKit.CreateBox({
        name = "devour_detail", parent = _modal,
        w = PANEL_W - 0.024, h = 0.070,
        borderTex = UiLayoutCfg.tex.borderSlate, fillTex = UiLayoutCfg.tex.fillSlate,
        inset = 0.0012, ignoreTrack = true,
    })
    Bridge.UI.setRelPos(detail.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.012, DETAIL_Y)
    _detailTitle = Bridge.UI.createText("devour_detail_title", detail.root, "", 0.0098,
        Bridge.UI.Align.LEFT, PANEL_W - 0.036, 0.014)
    Bridge.UI.setRelPos(_detailTitle, Bridge.UI.Anchor.TOP_LEFT, detail.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.004)
    Bridge.UI.setIgnoreTrackEvents(_detailTitle, true)
    _detailBody = Bridge.UI.createText("devour_detail_body", detail.root, "", 0.0086,
        Bridge.UI.Align.LEFT_TOP, PANEL_W - 0.036, 0.046)
    Bridge.UI.setRelPos(_detailBody, Bridge.UI.Anchor.TOP_LEFT, detail.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.020)
    Bridge.UI.setIgnoreTrackEvents(_detailBody, true)

    _panel.setVisible(false)
    UiPool.register("devour", _modal, { layer = 3, visible = false })
end

---打开吞噬丹选择面板
function DevourUI.open()
    buildPanel()
    if _modal == nil or _modal == 0 then
        return
    end
    _hoverIndex = nil
    if UiPool.open("devour") then
        refresh()
    end
end

---探测物品栏按钮下标基准（0/1 基）
---@return integer
local function detectSlotBase()
    local bestBase, bestCount = 0, -1
    for _, base in ipairs({ 0, 1 }) do
        local count = 0
        for slot = 0, EquipConfig.nativeSlots - 1 do
            if Bridge.UI.getInventoryBarButton(base + slot) ~= nil then
                count = count + 1
            end
        end
        if count > bestCount then
            bestBase, bestCount = base, count
        end
        if count >= EquipConfig.nativeSlots then
            return base
        end
    end
    return bestBase
end

---绑定物品栏点击：点击吞噬丹所在格直接打开选择面板
local function bindPillClicks()
    local pillType = Bridge.Util.s2id(EquipConfig.devourPill.typeId)
    local base = detectSlotBase()
    for slot = 0, EquipConfig.nativeSlots - 1 do
        if not _boundSlots[slot] then
            local btn = Bridge.UI.getInventoryBarButton(base + slot)
            if btn ~= nil then
                _boundSlots[slot] = true
                Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                    local lp = Bridge.Player.localPlayer()
                    local data = Equipment.getPlayerData(lp)
                    local hero = data ~= nil and data.hero or nil
                    if hero == nil then
                        return
                    end
                    local item = Bridge.Item.inSlot(hero, slot)
                    if item ~= nil and Bridge.Item.typeId(item) == pillType then
                        DevourUI.open()
                    end
                end)
            end
        end
    end
    for slot = 0, EquipConfig.nativeSlots - 1 do
        if not _boundSlots[slot] then
            return false
        end
    end
    return true
end

function DevourUI.init()
    if _inited then
        return
    end
    _inited = true
    if not Bridge.UI.isAvailable() then
        return
    end

    buildPanel()

    local tries = 0
    local function tryBind()
        tries = tries + 1
        if bindPillClicks() then
            Bridge.Log.info("[DevourUI] 吞噬丹物品栏点击已绑定")
            return
        end
        if tries < 20 then
            Bridge.Timer.after(0.5, tryBind)
        else
            Bridge.Log.warn("[DevourUI] 未能绑定物品栏点击，可用 -pet 备用背包页打开吞噬选择")
        end
    end
    Bridge.Timer.after(1.0, tryBind)

    Bridge.Event.onChat("-devour", true, function(p)
        if Bridge.Player.isLocal(p) then
            DevourUI.open()
        end
    end)
    Bridge.Timer.every(0.25, refresh)
    Bridge.Log.info("[DevourUI] 吞噬丹选择面板初始化完成")
end

return DevourUI
