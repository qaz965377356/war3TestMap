---装备宠物面板（原生 6 格装备 + 升星/洗炼/熔炼/合成 + 吞噬图鉴）
---选中基地旁的装备宠物或输入 -pet 打开；所有改属性/扣费动作经 UiSync 同步回调执行。
---渲染严格只读本机数据、只改本机 Frame。

local Bridge = require "bridge.engine_bridge"
local UiPool = require "ui.ui_pool"
local UiKit = require "ui.ui_kit"
local UiSync = require "core.ui_sync"
local UiLayoutCfg = require "config.ui_layout_cfg"
local EquipConfig = require "config.items_cfg"
local Equipment = require "modules.equip_system"
local Defense = require "modules.defense"

---@class GamePetUI
local PetUI = {}

local PANEL_W = 0.460
local PANEL_H = 0.320
local ROW_W = 0.250
local ROW_H = 0.029
local ROW_STEP = 0.031
local ROW_X = 0.012
local ROW_Y = -0.004
local BOOK_COLS = 5
local BOOK_ROWS = 3
local BOOK_PAGE_SIZE = BOOK_COLS * BOOK_ROWS
local BOOK_CELL = 0.032
local BOOK_GAP = 0.006

local TEX_EMPTY_ICON = [[ReplaceableTextures\PassiveButtons\PASBTNEvasion.blp]]

local _panel = nil
local _modal = nil
local _headerRes = nil
local _tab = 1
local _tabGrowBtn = nil
local _tabBookBtn = nil
local _growBox = nil
local _bookBox = nil
local _rows = {}
local _detailTitle = nil
local _detailBody = nil
local _starBtn = nil
local _reforgeBtn = nil
local _salvageBtn = nil
local _devourBtn = nil
local _synthBtn = nil
local _selectedSlot = nil
local _bookSummary = nil
local _bookCells = {}
local _bookPrev = nil
local _bookNext = nil
local _bookPageText = nil
local _bookDetailTitle = nil
local _bookDetailBody = nil
local _bookPage = 1
local _bookHover = nil
local _inited = false

local function rarityText(rarity, text)
    return UiKit.RarityColor(rarity or 1, text)
end

local function statSummary(s)
    local parts = {}
    if (s.dmg or 0) > 0 then parts[#parts + 1] = "攻击+" .. s.dmg end
    if (s.hp or 0) > 0 then parts[#parts + 1] = "生命+" .. s.hp end
    if (s.armor or 0) > 0 then parts[#parts + 1] = "护甲+" .. s.armor end
    if (s.spd or 0) > 0 then parts[#parts + 1] = "移速+" .. s.spd end
    if (s.str or 0) > 0 then parts[#parts + 1] = "力+" .. s.str end
    if (s.agi or 0) > 0 then parts[#parts + 1] = "敏+" .. s.agi end
    if (s.int or 0) > 0 then parts[#parts + 1] = "智+" .. s.int end
    if (s.crit or 0) > 0 then parts[#parts + 1] = "物暴+" .. s.crit .. "%" end
    if (s.critDmg or 0) > 0 then parts[#parts + 1] = "物暴伤+" .. s.critDmg .. "%" end
    if (s.spellCrit or 0) > 0 then parts[#parts + 1] = "法暴+" .. s.spellCrit .. "%" end
    if (s.spellCritDmg or 0) > 0 then parts[#parts + 1] = "法暴伤+" .. s.spellCritDmg .. "%" end
    if (s.cdr or 0) > 0 then parts[#parts + 1] = "冷却-" .. s.cdr .. "%" end
    if (s.leech or 0) > 0 then parts[#parts + 1] = "吸血+" .. s.leech .. "%" end
    if (s.thorn or 0) > 0 then parts[#parts + 1] = "反伤+" .. s.thorn end
    if (s.regen or 0) > 0 then parts[#parts + 1] = "回复+" .. s.regen .. "/秒" end
    if #parts == 0 then
        return "暂无属性"
    end
    return table.concat(parts, "  ")
end

local function findItemBySlot(items, slot)
    for i = 1, #items do
        if items[i].slot == slot then
            return items[i]
        end
    end
    return nil
end

local function updateDetail(lp)
    if _detailTitle == nil or _detailBody == nil then
        return
    end
    local items = Equipment.getNativeItems(lp)
    local hit = _selectedSlot ~= nil and findItemBySlot(items, _selectedSlot) or nil
    if hit == nil then
        Bridge.UI.setText(_detailTitle, UiKit.Color("gold", "装备详情"))
        Bridge.UI.setText(_detailBody, UiKit.Color("textSub",
            "点击左侧 6 格中的装备查看详情。|n原生 6 格即装备栏，获得装备后自动生效。"))
        return
    end
    local title, body = Equipment.buildTooltip(hit.entry, "")
    Bridge.UI.setText(_detailTitle, title)
    Bridge.UI.setText(_detailBody, body)
end

local function updateButtons(lp, items)
    local hit = _selectedSlot ~= nil and findItemBySlot(items, _selectedSlot) or nil
    local starOk, reforgeOk, salvageOk, devourOk = false, false, false, false
    local pill = Equipment.getPillCount(lp)
    if hit ~= nil then
        local cfg = hit.cfg
        local entry = hit.entry
        starOk = entry.star < EquipConfig.maxStar
            and (Defense.state.forgeStones or 0) >= (EquipConfig.starCost[entry.star + 1] or 999999)
        reforgeOk = EquipConfig.affixCountByRarity[cfg.rarity] ~= nil
            and (Defense.state.rerollStones or 0) >= EquipConfig.reforgeCost
        salvageOk = true
        devourOk = pill > 0
    end
    if _starBtn ~= nil then
        _starBtn.setEnabledStyle(starOk)
        _starBtn.setText(UiKit.Color(starOk and "orange" or "textSub",
            hit ~= nil and ("升星 " .. (EquipConfig.starCost[hit.entry.star + 1] or "-") .. "石") or "升星"))
    end
    if _reforgeBtn ~= nil then
        _reforgeBtn.setEnabledStyle(reforgeOk)
        _reforgeBtn.setText(UiKit.Color(reforgeOk and "cyan" or "textSub", "洗炼"))
    end
    if _salvageBtn ~= nil then
        _salvageBtn.setEnabledStyle(salvageOk)
        _salvageBtn.setText(UiKit.Color(salvageOk and "gold" or "textSub", "熔炼"))
    end
    if _devourBtn ~= nil then
        _devourBtn.setEnabledStyle(devourOk)
        _devourBtn.setText(UiKit.Color(devourOk and "purple" or "textSub", "吞噬×" .. pill))
    end
    if _synthBtn ~= nil then
        local groups = {}
        for i = 1, #items do
            local r = items[i].cfg.rarity or 1
            groups[r] = (groups[r] or 0) + 1
        end
        local can = false
        for r = 1, 5 do
            if (groups[r] or 0) >= EquipConfig.synthNeed then
                can = true
                break
            end
        end
        _synthBtn.setEnabledStyle(can)
        _synthBtn.setText(UiKit.Color(can and "gold" or "textSub", "一键合成（3 件同品阶）"))
    end
end

local function renderGrow()
    local lp = Bridge.Player.localPlayer()
    local items = Equipment.getNativeItems(lp)
    for i = 1, EquipConfig.nativeSlots do
        local row = _rows[i]
        if row ~= nil then
            local hit = findItemBySlot(items, i - 1)
            if hit ~= nil then
                local cfg = hit.cfg
                local entry = hit.entry
                local rarity = cfg.rarity or 1
                local rTex = UiLayoutCfg.rarityTex[rarity] or UiLayoutCfg.tex.accentWhite
                row.box.setBorderTex(rTex)
                row.box.setFillTex(_selectedSlot == (i - 1) and UiLayoutCfg.tex.fillSlateHover or UiLayoutCfg.tex.fillSlate)
                Bridge.UI.setTexture(row.icon, cfg.icon)
                Bridge.UI.setAlpha(row.icon, 255)
                Bridge.UI.setText(row.name, rarityText(rarity, cfg.name))
                Bridge.UI.setText(row.star, entry.star > 0 and UiKit.Color("gold", "★" .. entry.star) or "")
            else
                row.box.setBorderTex(UiLayoutCfg.tex.borderDim)
                row.box.setFillTex(UiLayoutCfg.tex.fillInset)
                Bridge.UI.setTexture(row.icon, TEX_EMPTY_ICON)
                Bridge.UI.setAlpha(row.icon, 45)
                Bridge.UI.setText(row.name, UiKit.Color("textSub", "空装备格"))
                Bridge.UI.setText(row.star, "")
            end
        end
    end
    updateDetail(lp)
    updateButtons(lp, items)
end

local function bookPageCount(total)
    return math.max(1, math.ceil(total / BOOK_PAGE_SIZE))
end

local function renderBook()
    local lp = Bridge.Player.localPlayer()
    local list = Equipment.getCollection(lp)
    local total = #list
    local pages = bookPageCount(total)
    if _bookPage > pages then
        _bookPage = pages
    end
    if _bookPage < 1 then
        _bookPage = 1
    end
    local s = Equipment.getCollectionStats(lp)
    if _bookSummary ~= nil then
        Bridge.UI.setText(_bookSummary,
            UiKit.Color("purple", string.format("已吞噬 %d 件", total))
            .. "  " .. UiKit.Color("textSub", statSummary(s)))
    end

    local startIdx = (_bookPage - 1) * BOOK_PAGE_SIZE + 1
    for i = 1, BOOK_PAGE_SIZE do
        local cell = _bookCells[i]
        if cell ~= nil then
            local entry = list[startIdx + i - 1]
            if entry ~= nil then
                local cfg = EquipConfig.itemById[entry.cfg]
                local rarity = cfg ~= nil and cfg.rarity or 1
                local rTex = UiLayoutCfg.rarityTex[rarity] or UiLayoutCfg.tex.accentWhite
                cell.box.setVisible(true)
                cell.box.setBorderTex(rTex)
                cell.box.setFillTex(UiLayoutCfg.tex.fillSlate)
                Bridge.UI.setTexture(cell.icon, cfg ~= nil and cfg.icon or TEX_EMPTY_ICON)
                Bridge.UI.setAlpha(cell.icon, 255)
                Bridge.UI.setText(cell.star, (entry.star or 0) > 0 and UiKit.Color("gold", "★" .. entry.star) or "")
            else
                cell.box.setVisible(false)
            end
        end
    end

    if _bookPageText ~= nil then
        Bridge.UI.setText(_bookPageText, UiKit.Color("textSub",
            string.format("%d / %d 页", _bookPage, pages)))
    end
    if _bookPrev ~= nil then
        _bookPrev.setEnabledStyle(_bookPage > 1)
    end
    if _bookNext ~= nil then
        _bookNext.setEnabledStyle(_bookPage < pages)
    end

    if _bookDetailTitle ~= nil and _bookDetailBody ~= nil then
        local entry = _bookHover
        if entry == nil and total > 0 then
            entry = list[startIdx]
        end
        if entry ~= nil then
            local title, body = Equipment.buildTooltip(entry, "")
            Bridge.UI.setText(_bookDetailTitle, title)
            Bridge.UI.setText(_bookDetailBody, body)
        else
            Bridge.UI.setText(_bookDetailTitle, UiKit.Color("gold", "吞噬图鉴"))
            Bridge.UI.setText(_bookDetailBody, UiKit.Color("textSub",
                "在养成页选中装备并消耗吞噬丹，即可永久获得其属性与技能。"))
        end
    end
end

local function refresh()
    if _modal == nil or _modal == 0 or not UiPool.isVisible("pet") then
        return
    end
    local lp = Bridge.Player.localPlayer()
    local gold = lp ~= nil and Bridge.Player.getGold(lp) or 0
    if _headerRes ~= nil then
        Bridge.UI.setText(_headerRes,
            UiKit.Color("gold", "金币 " .. gold)
            .. "  " .. UiKit.Color("purple", "强" .. (Defense.state.forgeStones or 0))
            .. "  " .. UiKit.Color("cyan", "洗" .. (Defense.state.rerollStones or 0))
            .. "  " .. UiKit.Color("purple", "丹" .. Equipment.getPillCount(lp)))
    end
    if _tab == 1 then
        renderGrow()
    else
        renderBook()
    end
end

local function setTab(tab)
    _tab = tab
    if _growBox ~= nil then
        _growBox.setVisible(tab == 1)
    end
    if _bookBox ~= nil then
        _bookBox.setVisible(tab == 2)
    end
    if _tabGrowBtn ~= nil then
        _tabGrowBtn.setActive(tab == 1)
    end
    if _tabBookBtn ~= nil then
        _tabBookBtn.setActive(tab == 2)
    end
    refresh()
end

local function buildPetPanel()
    if _modal ~= nil and _modal ~= 0 then
        return
    end
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[PetUI] 当前环境不支持 DzFrame，装备宠物面板不可用（可用 -pet 查看提示）")
        return
    end

    _panel = UiKit.CreatePanel({
        name = "pet_panel_root",
        w = PANEL_W,
        h = PANEL_H,
        pos = { anchor = Bridge.UI.Anchor.CENTER, x = 0.56, y = 0.34 },
        closable = true,
    })
    _modal = _panel.root
    _panel.onClose(function()
        UiPool.close("pet")
    end)

    local titleText = Bridge.UI.createText("pet_header_title", _panel.headerBar,
        UiKit.Color("gold", "装备宠物"), 0.0118, Bridge.UI.Align.LEFT, 0.120, 0.018)
    Bridge.UI.setRelPos(titleText, Bridge.UI.Anchor.LEFT, _panel.headerBar, Bridge.UI.Anchor.LEFT, 0.010, 0)
    Bridge.UI.setIgnoreTrackEvents(titleText, true)

    _headerRes = Bridge.UI.createText("pet_header_res", _panel.headerBar, "", 0.0102,
        Bridge.UI.Align.RIGHT, 0.230, 0.018)
    Bridge.UI.setRelPos(_headerRes, Bridge.UI.Anchor.RIGHT, _panel.headerBar, Bridge.UI.Anchor.RIGHT, -0.036, 0)
    Bridge.UI.setIgnoreTrackEvents(_headerRes, true)

    _tabGrowBtn = UiKit.CreateButton({
        name = "pet_tab_grow", parent = _modal, w = 0.104, h = 0.022,
        text = UiKit.Color("gold", "装备养成"), fontSize = 0.0106, style = "tab",
        active = true,
        onClick = function() setTab(1) end,
    })
    Bridge.UI.setRelPos(_tabGrowBtn.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.012, -0.038)

    _tabBookBtn = UiKit.CreateButton({
        name = "pet_tab_book", parent = _modal, w = 0.104, h = 0.022,
        text = UiKit.Color("purple", "吞噬图鉴"), fontSize = 0.0106, style = "tab",
        onClick = function() setTab(2) end,
    })
    Bridge.UI.setRelPos(_tabBookBtn.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.120, -0.038)

    -- ===== 养成页 =====
    _growBox = UiKit.CreateBox({
        name = "pet_grow_box", parent = _modal, w = PANEL_W - 0.020, h = 0.252,
        borderTex = UiLayoutCfg.tex.borderDim, fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0008, fillAlpha = 0, borderAlpha = 0, ignoreTrack = true,
    })
    Bridge.UI.setRelPos(_growBox.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.010, -0.062)

    for i = 1, EquipConfig.nativeSlots do
        local box = UiKit.CreateBox({
            name = "pet_row_" .. i, parent = _growBox.root,
            w = ROW_W, h = ROW_H,
            borderTex = UiLayoutCfg.tex.borderDim, fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0012,
        })
        Bridge.UI.setRelPos(box.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT,
            ROW_X, ROW_Y - (i - 1) * ROW_STEP)

        local icon = Bridge.UI.createBackdrop("pet_row_icon_" .. i, box.root, TEX_EMPTY_ICON, 0.023, 0.023)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.LEFT, box.root, Bridge.UI.Anchor.LEFT, 0.004, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local name = Bridge.UI.createText("pet_row_name_" .. i, box.root, "", 0.0104,
            Bridge.UI.Align.LEFT, 0.160, 0.014)
        Bridge.UI.setRelPos(name, Bridge.UI.Anchor.TOP_LEFT, box.root, Bridge.UI.Anchor.TOP_LEFT, 0.030, -0.003)
        Bridge.UI.setIgnoreTrackEvents(name, true)

        local star = Bridge.UI.createText("pet_row_star_" .. i, box.root, "", 0.0098,
            Bridge.UI.Align.RIGHT, 0.058, 0.014)
        Bridge.UI.setRelPos(star, Bridge.UI.Anchor.TOP_RIGHT, box.root, Bridge.UI.Anchor.TOP_RIGHT, -0.004, -0.003)
        Bridge.UI.setIgnoreTrackEvents(star, true)

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "pet_row_btn_" .. i, box.root, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, ROW_W, ROW_H)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, box.root)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                _selectedSlot = i - 1
                refresh()
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                box.setBorderTex(UiLayoutCfg.tex.borderGoldBright)
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                refresh()
            end)
        end
        _rows[i] = { box = box, icon = icon, name = name, star = star, btn = btn }
    end

    local detailBox = UiKit.CreateBox({
        name = "pet_detail_box", parent = _growBox.root,
        w = 0.178, h = 0.148,
        borderTex = UiLayoutCfg.tex.borderSlate, fillTex = UiLayoutCfg.tex.fillSlate,
        inset = 0.0012, ignoreTrack = true,
    })
    Bridge.UI.setRelPos(detailBox.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.270, ROW_Y)
    _detailTitle = Bridge.UI.createText("pet_detail_title", detailBox.root, "", 0.0106,
        Bridge.UI.Align.LEFT, 0.166, 0.016)
    Bridge.UI.setRelPos(_detailTitle, Bridge.UI.Anchor.TOP_LEFT, detailBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.005)
    Bridge.UI.setIgnoreTrackEvents(_detailTitle, true)
    _detailBody = Bridge.UI.createText("pet_detail_body", detailBox.root, "", 0.0096,
        Bridge.UI.Align.LEFT_TOP, 0.166, 0.124)
    Bridge.UI.setRelPos(_detailBody, Bridge.UI.Anchor.TOP_LEFT, detailBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.022)
    Bridge.UI.setIgnoreTrackEvents(_detailBody, true)

    local btnY = -0.200
    local bw = 0.068
    local step = 0.072
    _starBtn = UiKit.CreateButton({
        name = "pet_star_btn", parent = _growBox.root, w = bw, h = 0.022,
        text = "升星", fontSize = 0.0102, style = "gold",
        onClick = function()
            if _selectedSlot ~= nil then
                UiSync.request("petStarUp", tostring(_selectedSlot + 1))
            end
        end,
    })
    Bridge.UI.setRelPos(_starBtn.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT, ROW_X, btnY)

    _reforgeBtn = UiKit.CreateButton({
        name = "pet_reforge_btn", parent = _growBox.root, w = bw, h = 0.022,
        text = "洗炼", fontSize = 0.0102, style = "slate",
        onClick = function()
            if _selectedSlot ~= nil then
                UiSync.request("petReforge", tostring(_selectedSlot + 1))
            end
        end,
    })
    Bridge.UI.setRelPos(_reforgeBtn.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT,
        ROW_X + step, btnY)

    _salvageBtn = UiKit.CreateButton({
        name = "pet_salvage_btn", parent = _growBox.root, w = bw, h = 0.022,
        text = "熔炼", fontSize = 0.0102, style = "slate",
        onClick = function()
            if _selectedSlot ~= nil then
                UiSync.request("petSalvage", tostring(_selectedSlot + 1))
            end
        end,
    })
    Bridge.UI.setRelPos(_salvageBtn.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT,
        ROW_X + step * 2, btnY)

    _devourBtn = UiKit.CreateButton({
        name = "pet_devour_btn", parent = _growBox.root, w = bw, h = 0.022,
        text = "吞噬", fontSize = 0.0102, style = "slate",
        onClick = function()
            if _selectedSlot ~= nil then
                UiSync.request("petDevour", tostring(_selectedSlot + 1))
            end
        end,
    })
    Bridge.UI.setRelPos(_devourBtn.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT,
        ROW_X + step * 3, btnY)

    _synthBtn = UiKit.CreateButton({
        name = "pet_synth_btn", parent = _growBox.root, w = 0.124, h = 0.022,
        text = "一键合成", fontSize = 0.0100, style = "green",
        onClick = function()
            UiSync.request("petSynthesize")
        end,
    })
    Bridge.UI.setRelPos(_synthBtn.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT,
        ROW_X + step * 4 + 0.004, btnY)

    -- ===== 吞噬图鉴页 =====
    _bookBox = UiKit.CreateBox({
        name = "pet_book_box", parent = _modal, w = PANEL_W - 0.020, h = 0.252,
        borderTex = UiLayoutCfg.tex.borderDim, fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0008, fillAlpha = 0, borderAlpha = 0, ignoreTrack = true,
    })
    Bridge.UI.setRelPos(_bookBox.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.010, -0.062)
    _bookBox.setVisible(false)

    _bookSummary = Bridge.UI.createText("pet_book_summary", _bookBox.root, "", 0.0098,
        Bridge.UI.Align.LEFT, 0.420, 0.028)
    Bridge.UI.setRelPos(_bookSummary, Bridge.UI.Anchor.TOP_LEFT, _bookBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.004, -0.002)
    Bridge.UI.setIgnoreTrackEvents(_bookSummary, true)

    local gridW = BOOK_COLS * BOOK_CELL + (BOOK_COLS - 1) * BOOK_GAP
    local gridX = (0.420 - gridW) / 2
    for i = 1, BOOK_PAGE_SIZE do
        local col = (i - 1) % BOOK_COLS
        local row = math.floor((i - 1) / BOOK_COLS)
        local box = UiKit.CreateBox({
            name = "pet_col_" .. i, parent = _bookBox.root,
            w = BOOK_CELL, h = BOOK_CELL,
            borderTex = UiLayoutCfg.tex.borderDim, fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0012,
        })
        Bridge.UI.setRelPos(box.root, Bridge.UI.Anchor.TOP_LEFT, _bookBox.root, Bridge.UI.Anchor.TOP_LEFT,
            gridX + col * (BOOK_CELL + BOOK_GAP), -0.032 - row * (BOOK_CELL + BOOK_GAP))
        local icon = Bridge.UI.createBackdrop("pet_col_icon_" .. i, box.root, TEX_EMPTY_ICON, 0.027, 0.027)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.CENTER, box.root, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)
        local star = Bridge.UI.createText("pet_col_star_" .. i, box.root, "", 0.0088,
            Bridge.UI.Align.RIGHT, BOOK_CELL - 0.004, 0.010)
        Bridge.UI.setRelPos(star, Bridge.UI.Anchor.BOTTOM_RIGHT, box.root, Bridge.UI.Anchor.BOTTOM_RIGHT, -0.001, 0.0005)
        Bridge.UI.setIgnoreTrackEvents(star, true)
        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "pet_col_btn_" .. i, box.root, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, BOOK_CELL, BOOK_CELL)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, box.root)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                local list = Equipment.getCollection(Bridge.Player.localPlayer())
                _bookHover = list[(_bookPage - 1) * BOOK_PAGE_SIZE + i]
                box.setBorderTex(UiLayoutCfg.tex.borderGoldBright)
                renderBook()
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                _bookHover = nil
                renderBook()
            end)
        end
        _bookCells[i] = { box = box, icon = icon, star = star, btn = btn }
    end

    _bookPrev = UiKit.CreateButton({
        name = "pet_page_prev", parent = _bookBox.root, w = 0.060, h = 0.020,
        text = "上一页", fontSize = 0.0098, style = "slate",
        onClick = function()
            _bookPage = _bookPage - 1
            _bookHover = nil
            refresh()
        end,
    })
    Bridge.UI.setRelPos(_bookPrev.root, Bridge.UI.Anchor.TOP_LEFT, _bookBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.004, -0.150)

    _bookPageText = Bridge.UI.createText("pet_page_text", _bookBox.root, "", 0.0098,
        Bridge.UI.Align.CENTER, 0.100, 0.020)
    Bridge.UI.setRelPos(_bookPageText, Bridge.UI.Anchor.TOP_LEFT, _bookBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.066, -0.150)
    Bridge.UI.setIgnoreTrackEvents(_bookPageText, true)

    _bookNext = UiKit.CreateButton({
        name = "pet_page_next", parent = _bookBox.root, w = 0.060, h = 0.020,
        text = "下一页", fontSize = 0.0098, style = "slate",
        onClick = function()
            _bookPage = _bookPage + 1
            _bookHover = nil
            refresh()
        end,
    })
    Bridge.UI.setRelPos(_bookNext.root, Bridge.UI.Anchor.TOP_LEFT, _bookBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.168, -0.150)

    local bookDetail = UiKit.CreateBox({
        name = "pet_book_detail", parent = _bookBox.root,
        w = 0.420, h = 0.070,
        borderTex = UiLayoutCfg.tex.borderSlate, fillTex = UiLayoutCfg.tex.fillSlate,
        inset = 0.0012, ignoreTrack = true,
    })
    Bridge.UI.setRelPos(bookDetail.root, Bridge.UI.Anchor.TOP_LEFT, _bookBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.004, -0.174)
    _bookDetailTitle = Bridge.UI.createText("pet_book_detail_title", bookDetail.root, "", 0.0102,
        Bridge.UI.Align.LEFT, 0.408, 0.016)
    Bridge.UI.setRelPos(_bookDetailTitle, Bridge.UI.Anchor.TOP_LEFT, bookDetail.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.004)
    Bridge.UI.setIgnoreTrackEvents(_bookDetailTitle, true)
    _bookDetailBody = Bridge.UI.createText("pet_book_detail_body", bookDetail.root, "", 0.0094,
        Bridge.UI.Align.LEFT_TOP, 0.408, 0.046)
    Bridge.UI.setRelPos(_bookDetailBody, Bridge.UI.Anchor.TOP_LEFT, bookDetail.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.021)
    Bridge.UI.setIgnoreTrackEvents(_bookDetailBody, true)

    _panel.setVisible(false)
    UiPool.register("pet", _modal, { layer = 2, group = "drawer", visible = false })
    setTab(1)
end

---显式打开装备宠物面板
function PetUI.openModal()
    buildPetPanel()
    if _modal == nil or _modal == 0 then
        return
    end
    if UiPool.open("pet") then
        refresh()
    end
end

---切换装备宠物面板
function PetUI.toggleModal()
    buildPetPanel()
    if _modal == nil or _modal == 0 then
        return
    end
    if UiPool.toggle("pet") then
        refresh()
    end
end

function PetUI.isVisible()
    return UiPool.isVisible("pet")
end

function PetUI.init()
    if _inited then
        return
    end
    _inited = true

    buildPetPanel()

    Bridge.onUnitSelected(function(unit, player)
        if player ~= nil and Bridge.Player.isLocal(player) and Equipment.isPetUnit(unit) then
            PetUI.openModal()
        end
    end)

    Bridge.Timer.every(0.15, refresh)
    Bridge.Log.info("[PetUI] 装备宠物面板初始化完成")
end

return PetUI
