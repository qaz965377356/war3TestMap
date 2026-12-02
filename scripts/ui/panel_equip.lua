---装备面板 UI 模块（「曜金黑曜」双栏纸娃娃抽屉 + 内嵌已获天赋槽）
---左侧展示英雄头像、装备聚合属性与 8 格已获天赋带（完全内嵌不再越界）；
---右侧为 8 个部位穿戴槽（左侧 3px 品质光带 + 星级角标）；下方为 20 格背包（2×10）；
---底部左侧为高对比度悬浮详情窗，右侧为 2×3 模式按钮。所有变更严格经 UiSync 同步。

local Bridge = require "bridge.engine_bridge"
local UiPool = require "ui.ui_pool"
local UiKit = require "ui.ui_kit"
local UiSync = require "core.ui_sync"
local UiLayoutCfg = require "config.ui_layout_cfg"
local Config = require "config.init"
local EquipConfig = require "config.items_cfg"
local Equipment = require "modules.equip_system"
local Defense = require "modules.defense"

---@class GameEquipUI
local EquipUI = {}

local MODAL_W = 0.560
local MODAL_H = 0.398
local SLOT_W = 0.174
local SLOT_H = 0.045
local SLOT_STEP_X = 0.180
local SLOT_STEP_Y = 0.049
local BAG_COLS = 10
local BAG_W = 0.049
local BAG_H = 0.032
local BAG_STEP_X = 0.054
local BAG_STEP_Y = 0.036

local TEX_EMPTY_ICON = [[ReplaceableTextures\PassiveButtons\PASBTNEvasion.blp]]

local _panel = nil
local _modal = nil
local _headerResText = nil
local _portrait = nil
local _heroName = nil
local _powerText = nil
local _statsText = nil
local _bagCountText = nil
local _stonesText = nil
local _tipTitle = nil
local _tipBody = nil

local _wearAllBtn = nil
local _enhBtn = nil
local _reforgeBtn = nil
local _sellBtn = nil
local _salvageBtn = nil
local _autoBtn = nil

---@type table<string, { box:any, band:any, iconBox:any, icon:any, label:any, star:any, name:any, slotKey:string, normalBorder:string }>
local _slotCells = {}
---@type table<integer, { box:any, icon:any, star:any, normalBorder:string }>
local _bagCells = {}
---@type table[]
local _talentBand = {}

local _autoSalvageOn = false
local _sellMode = false
local _enhMode = false
local _reforgeMode = false
local _hovered = nil
local _inited = false
local renderTalentBand

local _heroOptionById = nil
local function getHeroOptionById(heroId)
    if _heroOptionById == nil then
        _heroOptionById = {}
        for i = 1, #Config.heroSelect.options do
            local opt = Config.heroSelect.options[i]
            _heroOptionById[opt.id] = opt
        end
    end
    return _heroOptionById[heroId]
end

local function rarityText(cfg, text)
    local rarity = EquipConfig.rarities[cfg.rarity] or EquipConfig.rarities[1]
    return Bridge.Util.colorText(rarity.color, text)
end

local function bagTargetText(data, cfg)
    if cfg.slot == "ring" then
        if data.equipped.ring1 == nil or data.equipped.ring2 == nil then
            return EquipConfig.slotNames.ring .. "（空位）"
        end
        return EquipConfig.slotNames.ring1 .. "（替换）"
    end
    local slotName = EquipConfig.slotNames[cfg.slot] or cfg.slot
    if data.equipped[cfg.slot] ~= nil then
        return slotName .. "（替换）"
    end
    return slotName .. "（空位）"
end

---更新底部提示框内容（纯本机）
local function updateTooltip()
    if _tipTitle == nil or _tipBody == nil then
        return
    end
    local lp = Bridge.Player.localPlayer()
    local data = Equipment.getPlayerData(lp)
    local title, body

    if _hovered == nil or data == nil then
        title = UiKit.Color("gold", "装备详情与养成")
        body = UiKit.Color("textSub", "悬停装备或左侧天赋图标查看详情。点击背包穿戴，点击已穿部位卸下；可切换升星 / 洗炼 / 出售模式。")
    elseif _hovered.kind == "talent" then
        local tslot = _talentBand[_hovered.idx]
        if tslot ~= nil and tslot.def ~= nil then
            title = UiKit.Color("gold", "[天赋] " .. tslot.def.name .. " x" .. tostring(tslot.countVal or 1))
            body = UiKit.Color("textMain", tslot.def.desc or "")
        else
            title = UiKit.Color("textSub", "已获天赋槽")
            body = UiKit.Color("textSub", "升级三选一或试炼获得的天赋会展示在此处。")
        end
    elseif _hovered.kind == "slot" then
        local slotKey = _hovered.key
        local itemId = data.equipped[slotKey]
        local slotName = EquipConfig.slotNames[slotKey] or slotKey
        local entry = itemId
        if _enhMode then
            if entry == nil or type(entry) ~= "table" then
                title = UiKit.Color("orange", "[" .. slotName .. "] 升星")
                body = UiKit.Color("textSub", "升星模式：该部位暂无可升星装备。")
            elseif entry.star >= EquipConfig.maxStar then
                title = UiKit.Color("orange", "[" .. slotName .. "] 已满星 [+" .. entry.star .. "星]")
                body = UiKit.Color("textSub", "该装备已达最高 5 星。")
            else
                local cost = EquipConfig.starCost[entry.star + 1]
                title = UiKit.Color("orange", "[" .. slotName .. "] 升星 [+" .. entry.star .. "星 -> +" .. (entry.star + 1) .. "星]")
                body = UiKit.Color("textMain", string.format("点击消耗 %d 强化石，该装备基础属性 +%d%%（当前 %d 强化石）。",
                    cost, (entry.star + 1) * (EquipConfig.starBonusPerStar or 12), Equipment.getForgeStones()))
            end
        elseif _reforgeMode then
            if entry == nil or type(entry) ~= "table" then
                title = UiKit.Color("cyan", "[" .. slotName .. "] 洗炼")
                body = UiKit.Color("textSub", "洗炼模式：该部位暂无可洗炼装备。")
            else
                local cfg = EquipConfig.itemById[Equipment.entryId(entry)]
                local rarity = cfg ~= nil and cfg.rarity or 1
                if EquipConfig.affixCountByRarity[rarity] == nil then
                    title = UiKit.Color("cyan", "[" .. slotName .. "] 不可洗炼")
                    body = UiKit.Color("textSub", "精良（蓝装）及以上的装备才有随机词条可洗炼。")
                else
                    title, body = Equipment.buildTooltip(itemId,
                        UiKit.Color("cyan", string.format("洗炼模式：点击重随词条（消耗 %d 洗炼石，当前 %d）",
                            EquipConfig.reforgeCost, Equipment.getRerollStones())))
                end
            end
        elseif itemId ~= nil then
            title, body = Equipment.buildTooltip(itemId, UiKit.Color("cyan", "点击卸下到背包（升星/洗炼模式可强化或重随词条）"))
        else
            title = UiKit.Color("textSub", slotName .. "（空置）")
            body = UiKit.Color("textSub", "点击下方背包中的对应装备即可穿戴。")
        end
    else
        local itemId = data.bag[_hovered.idx]
        if itemId ~= nil then
            if _enhMode then
                if type(itemId) == "table" and itemId.star >= EquipConfig.maxStar then
                    title, body = Equipment.buildTooltip(itemId, UiKit.Color("orange", "升星模式：已满 5 星"))
                elseif type(itemId) == "table" then
                    local cost = EquipConfig.starCost[itemId.star + 1]
                    title, body = Equipment.buildTooltip(itemId,
                        UiKit.Color("orange", string.format("升星模式：点击消耗 %d 强化石（当前 %d）", cost, Equipment.getForgeStones())))
                end
            elseif _reforgeMode then
                local cfg = EquipConfig.itemById[Equipment.entryId(itemId)]
                local rarity = cfg ~= nil and cfg.rarity or 1
                if EquipConfig.affixCountByRarity[rarity] == nil then
                    title, body = Equipment.buildTooltip(itemId, UiKit.Color("textSub", "洗炼模式：白/绿装无随机词条"))
                else
                    title, body = Equipment.buildTooltip(itemId,
                        UiKit.Color("cyan", string.format("洗炼模式：点击消耗 %d 洗炼石（当前 %d）",
                            EquipConfig.reforgeCost, Equipment.getRerollStones())))
                end
            elseif _sellMode then
                local cfg = EquipConfig.itemById[Equipment.entryId(itemId)]
                local gold = cfg ~= nil and math.floor(cfg.price * EquipConfig.sellRatio) or 0
                title, body = Equipment.buildTooltip(itemId,
                    UiKit.Color("danger", "出售模式：点击出售 +" .. gold .. " 金币 | 熔炼 +" .. Equipment.salvageValueOf(itemId) .. " 强化石"))
            else
                local cfg = EquipConfig.itemById[Equipment.entryId(itemId)]
                local target = cfg ~= nil and bagTargetText(data, cfg) or ""
                title, body = Equipment.buildTooltip(itemId, UiKit.Color("cyan", "点击穿戴到 [" .. target .. "]"))
            end
        else
            title = UiKit.Color("textSub", "空背包格")
            body = UiKit.Color("textSub", "通过装备商城购买或击杀怪物掉落获得装备。")
        end
    end

    Bridge.UI.setText(_tipTitle, title)
    Bridge.UI.setText(_tipBody, body)
end

---刷新顶部货币、左侧英雄属性与背包计数
local function refreshPanel()
    if _modal == nil or _modal == 0 or not UiPool.isVisible("equip") then
        return
    end
    local lp = Bridge.Player.localPlayer()
    local data = Equipment.getPlayerData(lp)

    local gold = lp ~= nil and Bridge.Player.getGold(lp) or 0
    local score = Equipment.getScore(lp)
    local bagCount = data ~= nil and #data.bag or 0
    local forge = Equipment.getForgeStones()
    local reroll = Equipment.getRerollStones()

    if _headerResText ~= nil then
        Bridge.UI.setText(_headerResText,
            UiKit.Color("gold", "金币 " .. gold)
            .. "  " .. UiKit.Color("purple", "强" .. UiKit.FormatNumber(forge))
            .. "  " .. UiKit.Color("cyan", "洗" .. reroll))
    end
    if _bagCountText ~= nil then
        Bridge.UI.setText(_bagCountText, UiKit.Color("gold", string.format("%d / %d", bagCount, EquipConfig.bagSize)))
    end
    if _stonesText ~= nil then
        Bridge.UI.setText(_stonesText,
            UiKit.Color("gold", "强化石 " .. UiKit.FormatNumber(forge))
            .. "  " .. UiKit.Color("cyan", "洗炼石 " .. reroll)
            .. "  " .. UiKit.Color("textSub", "(熔炼得强化石/哥布林掉洗炼石)"))
    end

    local hero = lp ~= nil and data ~= nil and data.hero or nil
    local heroId = hero ~= nil and Bridge.Util.id2s(Bridge.Unit.typeId(hero)) or nil
    local option = heroId ~= nil and getHeroOptionById(heroId) or nil
    if _portrait ~= nil and _portrait ~= 0 then
        Bridge.UI.setTexture(_portrait, option ~= nil and option.icon or TEX_EMPTY_ICON)
    end
    if _heroName ~= nil then
        Bridge.UI.setText(_heroName, UiKit.Color("textMain", option ~= nil and option.name or "未选择英雄"))
    end
    if _powerText ~= nil then
        Bridge.UI.setText(_powerText, UiKit.Color("gold", "战力 " .. score))
    end

    if _statsText ~= nil then
        local s = Equipment.getStats(lp)
        local ct = Bridge.Util.colorText
        local text = table.concat({
            ct("f5f2eb", string.format("攻击 +%d   护甲 +%d", s.dmg, s.armor)),
            ct("f5f2eb", string.format("生命 +%d   移速 +%d", s.hp, s.spd)),
            ct("c5d0e0", string.format("力+%d  敏+%d  智+%d", s.str, s.agi, s.int)),
            ct("fb923c", string.format("物暴 %d%% (+%d%%)", s.crit, s.critDmg)),
            ct("38bdf8", string.format("法暴 %d%% (+%d%%)", s.spellCrit, s.spellCritDmg)),
            ct("4ade80", string.format("吸血 %d%%  回复 %d/s", s.leech, s.regen)),
            ct("c084fc", string.format("减CD %d%%  反伤 %d", s.cdr, s.thorn)),
        }, "|n")
        Bridge.UI.setText(_statsText, text)
    end

    updateTooltip()
end

---渲染 8 个穿戴槽
local function renderSlots()
    local lp = Bridge.Player.localPlayer()
    local data = Equipment.getPlayerData(lp)
    for i = 1, #EquipConfig.slots do
        local slotKey = EquipConfig.slots[i]
        local cell = _slotCells[slotKey]
        if cell ~= nil then
            local itemId = data ~= nil and data.equipped[slotKey] or nil
            local cfg = itemId ~= nil and EquipConfig.itemById[Equipment.entryId(itemId)] or nil
            if cfg ~= nil then
                local rTex = UiLayoutCfg.rarityTex[cfg.rarity] or UiLayoutCfg.tex.accentWhite
                Bridge.UI.setTexture(cell.band, rTex)
                cell.iconBox.setBorderTex(rTex)
                Bridge.UI.setTexture(cell.icon, cfg.icon)
                Bridge.UI.setAlpha(cell.icon, 255)
                cell.normalBorder = UiLayoutCfg.tex.borderSlate
                cell.box.setBorderTex(cell.normalBorder)
                cell.box.setFillTex(UiLayoutCfg.tex.fillSlate)

                local star = type(itemId) == "table" and itemId.star or 0
                Bridge.UI.setText(cell.star, star > 0 and UiKit.Color("gold", "★" .. star) or "")
                Bridge.UI.setText(cell.name, rarityText(cfg, cfg.name))
            else
                Bridge.UI.setTexture(cell.band, UiLayoutCfg.tex.borderDim)
                cell.iconBox.setBorderTex(UiLayoutCfg.tex.borderDim)
                Bridge.UI.setTexture(cell.icon, TEX_EMPTY_ICON)
                Bridge.UI.setAlpha(cell.icon, 70)
                cell.normalBorder = UiLayoutCfg.tex.borderDim
                cell.box.setBorderTex(cell.normalBorder)
                cell.box.setFillTex(UiLayoutCfg.tex.fillInset)
                Bridge.UI.setText(cell.star, "")
                Bridge.UI.setText(cell.name, Bridge.Util.colorText("64748b", "空置部位"))
            end
        end
    end
end

---渲染 20 格背包
local function renderBag()
    local lp = Bridge.Player.localPlayer()
    local data = Equipment.getPlayerData(lp)
    for i = 1, EquipConfig.bagSize do
        local cell = _bagCells[i]
        if cell ~= nil then
            local itemId = data ~= nil and data.bag[i] or nil
            local cfg = itemId ~= nil and EquipConfig.itemById[Equipment.entryId(itemId)] or nil
            if cfg ~= nil then
                local rTex = UiLayoutCfg.rarityTex[cfg.rarity] or UiLayoutCfg.tex.accentWhite
                cell.normalBorder = rTex
                cell.box.setBorderTex(rTex)
                cell.box.setFillTex(UiLayoutCfg.tex.fillSlate)
                Bridge.UI.setTexture(cell.icon, cfg.icon)
                Bridge.UI.setAlpha(cell.icon, 255)
                local star = type(itemId) == "table" and itemId.star or 0
                Bridge.UI.setText(cell.star, star > 0 and UiKit.Color("gold", "★" .. star) or "")
            else
                cell.normalBorder = UiLayoutCfg.tex.borderDim
                cell.box.setBorderTex(UiLayoutCfg.tex.borderDim)
                cell.box.setFillTex(UiLayoutCfg.tex.fillInset)
                Bridge.UI.setTexture(cell.icon, TEX_EMPTY_ICON)
                Bridge.UI.setAlpha(cell.icon, 45)
                Bridge.UI.setText(cell.star, "")
            end
        end
    end
end

---渲染内嵌已选天赋图标带
renderTalentBand = function()
    local lp = Bridge.Player.localPlayer()
    local pid = lp ~= nil and Bridge.Player.idOf(lp) or -1
    local list = Defense.state.heroTalentList ~= nil and Defense.state.heroTalentList[pid] or nil
    local TalentsCfg = require "config.talents_cfg"
    local shown = 0
    if list ~= nil then
        for i = 1, #list do
            local item = list[i]
            if shown < 8 then
                shown = shown + 1
                local slot = _talentBand[shown]
                local def = TalentsCfg.poolById[item.id]
                slot.def = def
                slot.countVal = item.count or 1
                if def ~= nil then
                    Bridge.UI.setTexture(slot.icon, def.icon)
                    Bridge.UI.setText(slot.count, UiKit.Color("gold", tostring(slot.countVal)))
                end
                slot.box.setVisible(true)
            end
        end
    end
    for i = shown + 1, 8 do
        if _talentBand[i] ~= nil then
            _talentBand[i].def = nil
            _talentBand[i].countVal = 0
            _talentBand[i].box.setVisible(false)
        end
    end
end

local function renderAll()
    renderSlots()
    renderBag()
    refreshPanel()
    renderTalentBand()
end

local function syncModeButtons()
    if _enhBtn ~= nil then
        _enhBtn.setActive(_enhMode)
        _enhBtn.setText(_enhMode and UiKit.Color("gold", "升星:开") or UiKit.Color("orange", "升星:关"))
    end
    if _reforgeBtn ~= nil then
        _reforgeBtn.setActive(_reforgeMode)
        _reforgeBtn.setText(_reforgeMode and UiKit.Color("gold", "洗炼:开") or UiKit.Color("cyan", "洗炼:关"))
    end
    if _sellBtn ~= nil then
        _sellBtn.setActive(_sellMode)
        _sellBtn.setText(_sellMode and UiKit.Color("gold", "出售:开") or UiKit.Color("danger", "出售:关"))
    end
end

---构建装备面板（幂等，默认隐藏）
local function buildModal()
    if _modal ~= nil and _modal ~= 0 then
        return
    end
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[EquipUI] 当前环境不支持 DzFrame，装备面板不可用（可使用 -eqw/-equ/-sell 指令）")
        return
    end

    _panel = UiKit.CreatePanel({
        name = "eq_panel_root",
        w = MODAL_W,
        h = MODAL_H,
        pos = { anchor = Bridge.UI.Anchor.CENTER, x = 0.40, y = 0.358 },
        drawerTab = "equip",
        closable = true,
    })
    _modal = _panel.root
    _panel.onClose(function()
        UiPool.close("equip")
    end)

    -- 顶栏右侧货币摘要
    _headerResText = Bridge.UI.createText("eq_header_res", _panel.headerBar, "", 0.0106,
        Bridge.UI.Align.RIGHT, 0.148, 0.020)
    Bridge.UI.setRelPos(_headerResText, Bridge.UI.Anchor.RIGHT, _panel.headerBar, Bridge.UI.Anchor.RIGHT, -0.036, 0)
    Bridge.UI.setIgnoreTrackEvents(_headerResText, true)

    -- ===== 左侧：英雄卡片（头像 + 属性 + 内嵌已获天赋槽）=====
    local leftCard = UiKit.CreateBox({
        name = "eq_left_card",
        parent = _modal,
        w = 0.178,
        h = 0.194,
        borderTex = UiLayoutCfg.tex.borderSlate,
        fillTex = UiLayoutCfg.tex.fillSlate,
        inset = 0.0014,
        ignoreTrack = true,
    })
    Bridge.UI.setRelPos(leftCard.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.010, -0.039)

    local pBox = UiKit.CreateBox({
        name = "eq_portrait_box",
        parent = leftCard.root,
        w = 0.038,
        h = 0.038,
        borderTex = UiLayoutCfg.tex.borderGold,
        fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0014,
        ignoreTrack = true,
    })
    Bridge.UI.setRelPos(pBox.root, Bridge.UI.Anchor.TOP_LEFT, leftCard.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.006)

    _portrait = Bridge.UI.createBackdrop("eq_panel_portrait", pBox.root, TEX_EMPTY_ICON, 0.034, 0.034)
    Bridge.UI.setRelPos(_portrait, Bridge.UI.Anchor.CENTER, pBox.root, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(_portrait, true)

    _heroName = Bridge.UI.createText("eq_panel_heroname", leftCard.root, "未选择英雄", 0.0118,
        Bridge.UI.Align.LEFT, 0.122, 0.018)
    Bridge.UI.setRelPos(_heroName, Bridge.UI.Anchor.TOP_LEFT, leftCard.root, Bridge.UI.Anchor.TOP_LEFT, 0.049, -0.007)
    Bridge.UI.setIgnoreTrackEvents(_heroName, true)

    _powerText = Bridge.UI.createText("eq_panel_power", leftCard.root, "", 0.0104,
        Bridge.UI.Align.LEFT, 0.122, 0.016)
    Bridge.UI.setRelPos(_powerText, Bridge.UI.Anchor.TOP_LEFT, leftCard.root, Bridge.UI.Anchor.TOP_LEFT, 0.049, -0.026)
    Bridge.UI.setIgnoreTrackEvents(_powerText, true)

    local statsBox = UiKit.CreateBox({
        name = "eq_stats_box",
        parent = leftCard.root,
        w = 0.166,
        h = 0.094,
        borderTex = UiLayoutCfg.tex.borderDim,
        fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0010,
        ignoreTrack = true,
    })
    Bridge.UI.setRelPos(statsBox.root, Bridge.UI.Anchor.TOP_LEFT, leftCard.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.048)

    _statsText = Bridge.UI.createText("eq_panel_stats", statsBox.root, "", 0.0102,
        Bridge.UI.Align.LEFT_TOP, 0.156, 0.086)
    Bridge.UI.setRelPos(_statsText, Bridge.UI.Anchor.TOP_LEFT, statsBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.005, -0.004)
    Bridge.UI.setIgnoreTrackEvents(_statsText, true)

    local talentLbl = Bridge.UI.createText("eq_talent_lbl", leftCard.root,
        UiKit.Color("textSub", "已获天赋（悬停查看）"), 0.0100, Bridge.UI.Align.LEFT, 0.166, 0.014)
    Bridge.UI.setRelPos(talentLbl, Bridge.UI.Anchor.TOP_LEFT, leftCard.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.146)
    Bridge.UI.setIgnoreTrackEvents(talentLbl, true)

    for ti = 1, 8 do
        local tbox = UiKit.CreateBox({
            name = "eq_talent_box_" .. ti,
            parent = leftCard.root,
            w = 0.019,
            h = 0.019,
            borderTex = UiLayoutCfg.tex.borderGold,
            fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0012,
        })
        Bridge.UI.setRelPos(tbox.root, Bridge.UI.Anchor.TOP_LEFT, leftCard.root, Bridge.UI.Anchor.TOP_LEFT,
            0.006 + (ti - 1) * 0.021, -0.165)

        local icon = Bridge.UI.createBackdrop("eq_talent_ico_" .. ti, tbox.root, TEX_EMPTY_ICON, 0.016, 0.016)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.CENTER, tbox.root, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local tcount = Bridge.UI.createText("eq_talent_n_" .. ti, tbox.root, "", 0.0092,
            Bridge.UI.Align.RIGHT, 0.017, 0.011)
        Bridge.UI.setRelPos(tcount, Bridge.UI.Anchor.BOTTOM_RIGHT, tbox.root, Bridge.UI.Anchor.BOTTOM_RIGHT, -0.001, 0.0005)
        Bridge.UI.setIgnoreTrackEvents(tcount, true)

        local tbtn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "eq_talent_btn_" .. ti, tbox.root, "", 0)
        if tbtn ~= nil and tbtn ~= 0 then
            Bridge.japi.DzFrameSetSize(tbtn, 0.019, 0.019)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(tbtn, tbox.root)
            end
            Bridge.UI.onEvent(tbtn, Bridge.UI.Event.ENTER, function()
                _hovered = { kind = "talent", idx = ti }
                tbox.setBorderTex(UiLayoutCfg.tex.borderGoldBright)
                updateTooltip()
            end)
            Bridge.UI.onEvent(tbtn, Bridge.UI.Event.LEAVE, function()
                tbox.setBorderTex(UiLayoutCfg.tex.borderGold)
                if _hovered ~= nil and _hovered.kind == "talent" and _hovered.idx == ti then
                    _hovered = nil
                    updateTooltip()
                end
            end)
        end
        tbox.setVisible(false)
        _talentBand[ti] = { box = tbox, icon = icon, count = tcount, def = nil, countVal = 0 }
    end

    -- ===== 右侧：8 个部位穿戴槽（2 列 × 4 行，带左侧品质光带）=====
    for i = 1, #EquipConfig.slots do
        local slotKey = EquipConfig.slots[i]
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)

        local box = UiKit.CreateBox({
            name = "eq_slot_bg_" .. slotKey,
            parent = _modal,
            w = SLOT_W,
            h = SLOT_H,
            borderTex = UiLayoutCfg.tex.borderDim,
            fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0013,
        })
        Bridge.UI.setRelPos(box.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT,
            0.196 + col * SLOT_STEP_X, -0.039 - row * SLOT_STEP_Y)

        local band = Bridge.UI.createBackdrop("eq_slot_band_" .. slotKey, box.root,
            UiLayoutCfg.tex.borderDim, 0.0032, SLOT_H - 0.004)
        Bridge.UI.setRelPos(band, Bridge.UI.Anchor.LEFT, box.root, Bridge.UI.Anchor.LEFT, 0.0015, 0)
        Bridge.UI.setIgnoreTrackEvents(band, true)

        local iconBox = UiKit.CreateBox({
            name = "eq_slot_ibox_" .. slotKey,
            parent = box.root,
            w = 0.032,
            h = 0.032,
            borderTex = UiLayoutCfg.tex.borderDim,
            fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0013,
            ignoreTrack = true,
        })
        Bridge.UI.setRelPos(iconBox.root, Bridge.UI.Anchor.LEFT, box.root, Bridge.UI.Anchor.LEFT, 0.008, 0)

        local icon = Bridge.UI.createBackdrop("eq_slot_icon_" .. slotKey, iconBox.root, TEX_EMPTY_ICON, 0.028, 0.028)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.CENTER, iconBox.root, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local label = Bridge.UI.createText("eq_slot_label_" .. slotKey, box.root,
            UiKit.Color("textSub", EquipConfig.slotNames[slotKey]), 0.0100, Bridge.UI.Align.LEFT, 0.072, 0.014)
        Bridge.UI.setRelPos(label, Bridge.UI.Anchor.TOP_LEFT, box.root, Bridge.UI.Anchor.TOP_LEFT, 0.044, -0.004)
        Bridge.UI.setIgnoreTrackEvents(label, true)

        local starText = Bridge.UI.createText("eq_slot_star_" .. slotKey, box.root, "", 0.0100,
            Bridge.UI.Align.RIGHT, 0.046, 0.014)
        Bridge.UI.setRelPos(starText, Bridge.UI.Anchor.TOP_RIGHT, box.root, Bridge.UI.Anchor.TOP_RIGHT, -0.005, -0.004)
        Bridge.UI.setIgnoreTrackEvents(starText, true)

        local nameText = Bridge.UI.createText("eq_slot_name_" .. slotKey, box.root, "", 0.0112,
            Bridge.UI.Align.LEFT, 0.124, 0.018)
        Bridge.UI.setRelPos(nameText, Bridge.UI.Anchor.BOTTOM_LEFT, box.root, Bridge.UI.Anchor.BOTTOM_LEFT, 0.044, 0.004)
        Bridge.UI.setIgnoreTrackEvents(nameText, true)

        local cellObj = {
            box = box, band = band, iconBox = iconBox, icon = icon,
            label = label, star = starText, name = nameText,
            slotKey = slotKey, normalBorder = UiLayoutCfg.tex.borderDim,
        }

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "eq_slot_btn_" .. slotKey, box.root, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, SLOT_W, SLOT_H)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, box.root)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                if _enhMode then
                    UiSync.request("eqStarUp", "w:" .. slotKey)
                elseif _reforgeMode then
                    UiSync.request("eqReforge", "w:" .. slotKey)
                else
                    UiSync.request("eqUnwear", slotKey)
                end
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                _hovered = { kind = "slot", key = slotKey }
                box.setBorderTex(UiLayoutCfg.tex.borderGoldBright)
                box.setFillTex(UiLayoutCfg.tex.fillSlateHover)
                updateTooltip()
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                _hovered = nil
                box.setBorderTex(cellObj.normalBorder)
                box.setFillTex(cellObj.normalBorder == UiLayoutCfg.tex.borderDim and UiLayoutCfg.tex.fillInset or UiLayoutCfg.tex.fillSlate)
                updateTooltip()
            end)
        end

        _slotCells[slotKey] = cellObj
    end

    -- ===== 中部：背包区（2 行 × 10 格 = 20 格）=====
    local bagLabel = Bridge.UI.createText("eq_bag_label", _modal,
        UiKit.Color("textSub", "装备背包（点击穿戴 · 3 件同名自动升阶）"), 0.0106,
        Bridge.UI.Align.LEFT, 0.360, 0.016)
    Bridge.UI.setRelPos(bagLabel, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.012, -0.238)
    Bridge.UI.setIgnoreTrackEvents(bagLabel, true)

    _bagCountText = Bridge.UI.createText("eq_bag_cnt", _modal, "0 / 20", 0.0106,
        Bridge.UI.Align.RIGHT, 0.080, 0.016)
    Bridge.UI.setRelPos(_bagCountText, Bridge.UI.Anchor.TOP_RIGHT, _modal, Bridge.UI.Anchor.TOP_RIGHT, -0.012, -0.238)
    Bridge.UI.setIgnoreTrackEvents(_bagCountText, true)

    for i = 1, EquipConfig.bagSize do
        local col = (i - 1) % BAG_COLS
        local row = math.floor((i - 1) / BAG_COLS)

        local box = UiKit.CreateBox({
            name = "eq_bag_bg_" .. i,
            parent = _modal,
            w = BAG_W,
            h = BAG_H,
            borderTex = UiLayoutCfg.tex.borderDim,
            fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0014,
        })
        Bridge.UI.setRelPos(box.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT,
            0.012 + col * BAG_STEP_X, -0.256 - row * BAG_STEP_Y)

        local icon = Bridge.UI.createBackdrop("eq_bag_icon_" .. i, box.root, TEX_EMPTY_ICON,
            BAG_H - 0.006, BAG_H - 0.006)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.CENTER, box.root, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local star = Bridge.UI.createText("eq_bag_star_" .. i, box.root, "", 0.0092,
            Bridge.UI.Align.RIGHT, BAG_W - 0.004, 0.011)
        Bridge.UI.setRelPos(star, Bridge.UI.Anchor.TOP_RIGHT, box.root, Bridge.UI.Anchor.TOP_RIGHT, -0.002, -0.001)
        Bridge.UI.setIgnoreTrackEvents(star, true)

        local cellObj = { box = box, icon = icon, star = star, normalBorder = UiLayoutCfg.tex.borderDim }
        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "eq_bag_btn_" .. i, box.root, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, BAG_W, BAG_H)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, box.root)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                if _enhMode then
                    UiSync.request("eqStarUp", "b:" .. tostring(i))
                elseif _reforgeMode then
                    UiSync.request("eqReforge", "b:" .. tostring(i))
                elseif _sellMode then
                    UiSync.request("eqSell", tostring(i))
                else
                    UiSync.request("eqWear", tostring(i))
                end
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                _hovered = { kind = "bag", idx = i }
                box.setBorderTex(UiLayoutCfg.tex.borderGoldBright)
                updateTooltip()
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                _hovered = nil
                box.setBorderTex(cellObj.normalBorder)
                updateTooltip()
            end)
        end

        _bagCells[i] = cellObj
    end

    -- ===== 底部：货币提示条 + 悬浮详情框（左） + 2×3 模式按钮（右）=====
    _stonesText = Bridge.UI.createText("eq_stones", _modal, "", 0.0100,
        Bridge.UI.Align.LEFT, 0.312, 0.014)
    Bridge.UI.setRelPos(_stonesText, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.012, -0.326)
    Bridge.UI.setIgnoreTrackEvents(_stonesText, true)

    local tipBox = UiKit.CreateBox({
        name = "eq_tip_bg",
        parent = _modal,
        w = 0.310,
        h = 0.050,
        borderTex = UiLayoutCfg.tex.borderSlate,
        fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0014,
        ignoreTrack = true,
    })
    Bridge.UI.setRelPos(tipBox.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.012, -0.341)

    _tipTitle = Bridge.UI.createText("eq_tip_title", tipBox.root, "", 0.0112, Bridge.UI.Align.LEFT, 0.296, 0.016)
    Bridge.UI.setRelPos(_tipTitle, Bridge.UI.Anchor.TOP_LEFT, tipBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.007, -0.004)
    Bridge.UI.setIgnoreTrackEvents(_tipTitle, true)

    _tipBody = Bridge.UI.createText("eq_tip_body", tipBox.root, "", 0.0102, Bridge.UI.Align.LEFT_TOP, 0.296, 0.028)
    Bridge.UI.setRelPos(_tipBody, Bridge.UI.Anchor.TOP_LEFT, tipBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.007, -0.020)
    Bridge.UI.setIgnoreTrackEvents(_tipBody, true)

    local abW, abH = 0.108, 0.019
    local ax0, ay0 = 0.328, -0.329
    local agx, agy = 0.006, 0.021

    _wearAllBtn = UiKit.CreateButton({
        name = "eq_wearall_btn", parent = _modal, w = abW, h = abH,
        text = UiKit.Color("ok", "一键穿戴"), fontSize = 0.0106, style = "green",
        onClick = function() UiSync.request("eqWearAll") end,
    })
    Bridge.UI.setRelPos(_wearAllBtn.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, ax0, ay0)

    _enhBtn = UiKit.CreateButton({
        name = "eq_enh_btn", parent = _modal, w = abW, h = abH,
        text = UiKit.Color("orange", "升星:关"), fontSize = 0.0106, style = "slate",
        onClick = function()
            _enhMode = not _enhMode
            if _enhMode then
                _reforgeMode = false
                _sellMode = false
            end
            syncModeButtons()
            updateTooltip()
        end,
    })
    Bridge.UI.setRelPos(_enhBtn.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, ax0 + abW + agx, ay0)

    _reforgeBtn = UiKit.CreateButton({
        name = "eq_reforge_btn", parent = _modal, w = abW, h = abH,
        text = UiKit.Color("cyan", "洗炼:关"), fontSize = 0.0106, style = "slate",
        onClick = function()
            _reforgeMode = not _reforgeMode
            if _reforgeMode then
                _enhMode = false
                _sellMode = false
            end
            syncModeButtons()
            updateTooltip()
        end,
    })
    Bridge.UI.setRelPos(_reforgeBtn.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, ax0, ay0 - agy)

    _sellBtn = UiKit.CreateButton({
        name = "eq_sell_btn", parent = _modal, w = abW, h = abH,
        text = UiKit.Color("danger", "出售:关"), fontSize = 0.0106, style = "slate",
        onClick = function()
            _sellMode = not _sellMode
            if _sellMode then
                _enhMode = false
                _reforgeMode = false
            end
            syncModeButtons()
            updateTooltip()
        end,
    })
    Bridge.UI.setRelPos(_sellBtn.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, ax0 + abW + agx, ay0 - agy)

    _salvageBtn = UiKit.CreateButton({
        name = "eq_salvage_btn", parent = _modal, w = abW, h = abH,
        text = UiKit.Color("gold", "熔炼<=蓝"), fontSize = 0.0106, style = "slate",
        onClick = function() UiSync.request("eqSalvageAll", "2") end,
    })
    Bridge.UI.setRelPos(_salvageBtn.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, ax0, ay0 - agy * 2)

    _autoBtn = UiKit.CreateButton({
        name = "eq_auto_btn", parent = _modal, w = abW, h = abH,
        text = UiKit.Color("textSub", "自动熔:关"), fontSize = 0.0106, style = "slate",
        onClick = function()
            _autoSalvageOn = not _autoSalvageOn
            UiSync.request("eqAutoSalvage", _autoSalvageOn and "2" or "0")
            _autoBtn.setActive(_autoSalvageOn)
            _autoBtn.setText(_autoSalvageOn and UiKit.Color("gold", "自动熔:开") or UiKit.Color("textSub", "自动熔:关"))
        end,
    })
    Bridge.UI.setRelPos(_autoBtn.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, ax0 + abW + agx, ay0 - agy * 2)

    _panel.setVisible(false)
    UiPool.register("equip", _modal, { layer = 2, group = "drawer", visible = false })
    renderAll()

    Bridge.Timer.every(0.15, function()
        if UiPool.isVisible("equip") then
            renderAll()
            local autoR = Defense.state.autoSalvageRarity or 0
            local shown = autoR > 0
            _autoSalvageOn = shown
            if _autoBtn ~= nil then
                _autoBtn.setActive(shown)
                _autoBtn.setText(shown and UiKit.Color("gold", "自动熔:开") or UiKit.Color("textSub", "自动熔:关"))
            end
        end
    end)
end

---显式打开装备面板（抽屉页签切换用）
function EquipUI.openModal()
    buildModal()
    if _modal == nil or _modal == 0 then
        return
    end
    if UiPool.open("equip") then
        renderAll()
    end
end

---本机打开/关闭装备面板
function EquipUI.toggleModal()
    buildModal()
    if _modal == nil or _modal == 0 then
        return
    end
    if UiPool.toggle("equip") then
        renderAll()
    end
end

---初始化装备面板
function EquipUI.init()
    if _inited then
        return
    end
    _inited = true
    buildModal()
    Bridge.Log.info("[EquipUI] 曜金黑曜装备面板初始化完成")
end

return EquipUI
