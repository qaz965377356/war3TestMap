---装备中心面板（路线 A：原生 6 格装备 + 备用背包 20 格 + 吞噬图鉴）
---与装备商城 / 战场挑战 / 军团强化共享顶部 4 页签；支持 F3 / -eq / -pet 或点击基地旁装备宠物打开。
---所有改属性/扣费/存取/合成/熔炼/出售动作严格经 UiSync 同步回调执行；渲染与二次确认纯本地。

local Bridge = require "bridge.engine_bridge"
local UiPool = require "ui.ui_pool"
local UiKit = require "ui.ui_kit"
local UiSync = require "core.ui_sync"
local UiLayoutCfg = require "config.ui_layout_cfg"
local EquipConfig = require "config.items_cfg"
local Equipment = require "modules.equip_system"

---@class GamePetUI
local PetUI = {}

local PANEL_W = 0.560
local PANEL_H = 0.398
local BOX_W = 0.536
local BOX_H = 0.318

local ROW_W = 0.252
local ROW_H = 0.033
local ROW_STEP = 0.036

local BOOK_COLS = 5
local BOOK_ROWS = 3
local BOOK_PAGE_SIZE = BOOK_COLS * BOOK_ROWS
local BOOK_CELL = 0.038
local BOOK_GAP = 0.006

local BAG_COLS = 5
local BAG_ROWS = 4
local BAG_CELL = 0.038
local BAG_GAP = 0.005

local TEX_EMPTY_ICON = [[ReplaceableTextures\PassiveButtons\PASBTNEvasion.blp]]

local _panel = nil
local _modal = nil
local _headerRes = nil
local _tab = 1
local _tabGrowBtn = nil
local _tabBagBtn = nil
local _tabBookBtn = nil
local _autoLootBtn = nil
local _growBox = nil
local _bagBox = nil
local _bookBox = nil

-- 子页 1：英雄原生 6 格
local _rows = {}
local _detailTitle = nil
local _detailBody = nil
local _setSummaryText = nil
local _starBtn = nil
local _starMaxBtn = nil
local _reforgeBtn = nil
local _lockBtn = nil
local _storeBtn = nil
local _devourBtn = nil
local _sellBtn = nil
local _salvageBtn = nil
local _synthBtn = nil
local _synthAllBtn = nil
local _selectedSlot = 0

-- 子页 2：备用背包 20 格
local _bagSummary = nil
local _bagSortBtn = nil
local _bagAutoEquipBtn = nil
local _bagSalv2Btn = nil
local _bagSalv3Btn = nil
local _bagAutoBtn = nil
local _bagCells = {}
local _bagSelected = nil
local _bagDetailTitle = nil
local _bagDetailBody = nil
local _bagSwapBtn = nil
local _bagStarBtn = nil
local _bagStarMaxBtn = nil
local _bagReforgeBtn = nil
local _bagLockBtn = nil
local _bagDevourBtn = nil
local _bagSellBtn = nil
local _bagSalvageBtn = nil
local _bagGiftBtn = nil
local _bagSynthBtn = nil
local _bagSynthAllBtn = nil

-- 子页 3：吞噬图鉴
local _bookSummary = nil
local _bookCells = {}
local _bookPrev = nil
local _bookNext = nil
local _bookPageText = nil
local _bookDetailTitle = nil
local _bookDetailBody = nil
local _bookPage = 1
local _bookHover = nil

-- 高价值装备（传说/暗金）熔炼与出售二次确认（纯本地 UI 防误触）
local _uiTick = 0
local _confirm = nil -- { key:string, expireTick:integer }
local _inited = false

local function rarityText(rarity, text)
    return UiKit.RarityColor(rarity or 1, text)
end

local function isConfirming(key)
    return _confirm ~= nil and _confirm.key == key and _uiTick <= _confirm.expireTick
end

local function clearConfirm()
    _confirm = nil
end

---需要二次确认的高价值条目（品阶 ≥ 5 或暗金）
---@param entry table|nil
---@param cfg table|nil
---@return boolean
local function needsConfirm(entry, cfg)
    if entry == nil then
        return false
    end
    if type(entry) == "table" and entry.mythic ~= nil then
        return true
    end
    return cfg ~= nil and (cfg.rarity or 1) >= 5
end

local function formatActiveSets(lp)
    local active = Equipment.getActiveSets(lp)
    local parts = {}
    local sets = EquipConfig.sets or {}
    for i = 1, #sets do
        local def = sets[i]
        local rec = active[def.id]
        if rec ~= nil and rec.count > 0 then
            local color = rec.count >= 2 and (def.color or "4ade80") or "94a3b8"
            parts[#parts + 1] = Bridge.Util.colorText(color, string.format("%s %d/%d", def.name, rec.count, #def.items))
        end
    end
    if #parts == 0 then
        return UiKit.Color("textSub", "套装共鸣：未激活（集齐 2/3 件斗神·秘法·铁壁·烈阳触发）")
    end
    return UiKit.Color("gold", "套装共鸣：") .. table.concat(parts, "  ")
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
    if (s.spellAmp or 0) > 0 then parts[#parts + 1] = "技伤+" .. s.spellAmp .. "%" end
    if (s.cdr or 0) > 0 then parts[#parts + 1] = "冷却-" .. s.cdr .. "%" end
    if (s.leech or 0) > 0 then parts[#parts + 1] = "吸血+" .. s.leech .. "%" end
    if (s.thorn or 0) > 0 then parts[#parts + 1] = "反伤+" .. s.thorn end
    if (s.regen or 0) > 0 then parts[#parts + 1] = "回复+" .. s.regen .. "/s" end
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

local function formatAffixList(affixes)
    if type(affixes) ~= "table" or #affixes == 0 then
        return "无"
    end
    local parts = {}
    for i = 1, #affixes do
        local a = affixes[i]
        local def = EquipConfig.affixByKey and EquipConfig.affixByKey[a.key] or nil
        if def ~= nil then
            parts[#parts + 1] = string.format("%s+%d%s", def.label, a.val, def.unit or "")
        end
    end
    return #parts > 0 and table.concat(parts, " | ") or "无"
end

local function firstTeammatePid(myPid)
    local found = nil
    Bridge.Player.forEachUser(function(_, uid)
        if uid ~= myPid and found == nil then
            found = uid
        end
    end)
    return found
end

local function synthButtonLabel(lp)
    local srcR, outR = Equipment.getSynthPreview(lp, "any")
    if srcR == nil then
        return false, UiKit.Color("textSub", "跨栏3合1")
    end
    local srcName = EquipConfig.rarities[srcR] and EquipConfig.rarities[srcR].name or "?"
    local outName = EquipConfig.rarities[outR] and EquipConfig.rarities[outR].name or "?"
    return true, UiKit.Color("gold", string.format("合成(%s->%s)", srcName, outName))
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
                local rarity = entry.mythic ~= nil and 6 or (cfg.rarity or 1)
                local rTex = UiLayoutCfg.rarityTex[rarity] or UiLayoutCfg.tex.accentWhite
                row.box.setBorderTex(_selectedSlot == (i - 1) and UiLayoutCfg.tex.borderGoldBright or rTex)
                row.box.setFillTex(_selectedSlot == (i - 1) and UiLayoutCfg.tex.fillSlateHover or UiLayoutCfg.tex.fillSlate)
                Bridge.UI.setTexture(row.icon, cfg.icon)
                Bridge.UI.setAlpha(row.icon, 255)
                local lockPrefix = entry.locked and UiKit.Color("gold", "[锁]") or ""
                local setDef = EquipConfig.setByItemId and EquipConfig.setByItemId[cfg.id] or nil
                local setTag = setDef ~= nil and (" " .. Bridge.Util.colorText(setDef.color or "ffd166", "·" .. string.sub(setDef.name, 1, 6))) or ""
                Bridge.UI.setText(row.name, lockPrefix .. rarityText(rarity, cfg.name) .. setTag)
                local sc = Equipment.scoreEntry(entry)
                local starStr = (entry.star or 0) > 0 and ("★" .. entry.star .. " ") or ""
                Bridge.UI.setText(row.star, UiKit.Color("gold", starStr) .. UiKit.Color("textSub", "战" .. sc))
            else
                row.box.setBorderTex(_selectedSlot == (i - 1) and UiLayoutCfg.tex.borderGold or UiLayoutCfg.tex.borderDim)
                row.box.setFillTex(UiLayoutCfg.tex.fillInset)
                Bridge.UI.setTexture(row.icon, TEX_EMPTY_ICON)
                Bridge.UI.setAlpha(row.icon, 45)
                Bridge.UI.setText(row.name, UiKit.Color("textSub", "第 " .. i .. " 格（空置）"))
                Bridge.UI.setText(row.star, "")
            end
        end
    end

    local hit = _selectedSlot ~= nil and findItemBySlot(items, _selectedSlot) or nil
    local pending = Equipment.getPendingReforge(lp)
    local pendingMatch = hit ~= nil and pending ~= nil and pending.entry == hit.entry
    if hit == nil then
        Bridge.UI.setText(_detailTitle, UiKit.Color("gold", "英雄原生 6 格装备"))
        Bridge.UI.setText(_detailBody, UiKit.Color("textSub",
            "点击左侧任意装备格进行养成、锁定、存入备用背包、出售、熔炼或吞噬。|n跨栏合成会自动合并 6 格与备用背包中未锁定的同阶装备，继承最高星级并优先保持多数部位！"))
    else
        local extra = ""
        if pendingMatch then
            extra = UiKit.Color("gold", "[待确认洗炼] ")
                .. UiKit.Color("textSub", "旧: " .. formatAffixList(pending.oldAffixes))
                .. "|n" .. UiKit.Color("ok", "新: " .. formatAffixList(pending.newAffixes))
        end
        local title, body = Equipment.buildTooltip(hit.entry, extra, lp)
        Bridge.UI.setText(_detailTitle, title)
        Bridge.UI.setText(_detailBody, body)
    end

    if _setSummaryText ~= nil then
        Bridge.UI.setText(_setSummaryText, formatActiveSets(lp))
    end

    local forge = Equipment.getForgeStones(lp)
    local reroll = Equipment.getRerollStones(lp)
    local pill = Equipment.getPillCount(lp)
    local locked = hit ~= nil and hit.entry.locked == true
    local starOk = hit ~= nil and (hit.entry.star or 0) < EquipConfig.maxStar
        and forge >= (EquipConfig.starCost[(hit.entry.star or 0) + 1] or 999999)
    local reforgeOk = hit ~= nil and EquipConfig.affixCountByRarity[hit.cfg.rarity] ~= nil
        and reroll >= EquipConfig.reforgeCost
    local canDispose = hit ~= nil and not locked

    _starBtn.setEnabledStyle(starOk)
    _starBtn.setText(UiKit.Color(starOk and "orange" or "textSub",
        hit ~= nil and ("升星(" .. (EquipConfig.starCost[(hit.entry.star or 0) + 1] or "满") .. "石)") or "升星"))

    if _starMaxBtn ~= nil then
        _starMaxBtn.setEnabledStyle(starOk)
        _starMaxBtn.setText(UiKit.Color(starOk and "gold" or "textSub", "满星"))
    end

    _reforgeBtn.setEnabledStyle(reforgeOk)
    _reforgeBtn.setText(UiKit.Color(reforgeOk and "cyan" or "textSub", "洗炼"))

    _lockBtn.setEnabledStyle(hit ~= nil)
    _lockBtn.setActive(locked)
    _lockBtn.setText(UiKit.Color(locked and "gold" or "textMain", locked and "已锁定" or "锁定"))

    _storeBtn.setEnabledStyle(hit ~= nil)
    _storeBtn.setText(UiKit.Color(hit ~= nil and "cyan" or "textSub", "存背包"))

    _devourBtn.setEnabledStyle(canDispose and pill > 0)
    _devourBtn.setText(UiKit.Color((canDispose and pill > 0) and "purple" or "textSub", "吞噬×" .. pill))

    local sellKey = "petSell:" .. tostring(_selectedSlot)
    local salvKey = "petSalvage:" .. tostring(_selectedSlot)
    if pendingMatch then
        _sellBtn.setEnabledStyle(true)
        _sellBtn.setText(UiKit.Color("ok", "应用新词条"))
        _salvageBtn.setEnabledStyle(true)
        _salvageBtn.setText(UiKit.Color("textMain", "保留旧词条"))
    else
        _sellBtn.setEnabledStyle(canDispose)
        _sellBtn.setText(isConfirming(sellKey)
            and UiKit.Color("danger", "确认出售?")
            or UiKit.Color(canDispose and "gold" or "textSub",
                hit ~= nil and ("出售+" .. math.floor((hit.cfg.price or 0) * EquipConfig.sellRatio) .. "G") or "出售"))

        _salvageBtn.setEnabledStyle(canDispose)
        _salvageBtn.setText(isConfirming(salvKey)
            and UiKit.Color("danger", "确认熔炼?")
            or UiKit.Color(canDispose and "orange" or "textSub",
                hit ~= nil and ("熔炼+" .. Equipment.salvageValueOf(hit.entry) .. "石") or "熔炼"))
    end

    local canSynth, synthTxt = synthButtonLabel(lp)
    _synthBtn.setEnabledStyle(canSynth)
    _synthBtn.setText(synthTxt)
    if _synthAllBtn ~= nil then
        _synthAllBtn.setEnabledStyle(canSynth)
        _synthAllBtn.setText(UiKit.Color(canSynth and "ok" or "textSub", "全部合成"))
    end
end

local function renderBag()
    local lp = Bridge.Player.localPlayer()
    local list = Equipment.getBagItems(lp)
    local capacity = EquipConfig.bagSize
    local autoR = Equipment.getAutoSalvage(lp)
    local autoLabels = { [0] = "自动熔:关", [1] = "自动熔:白", [2] = "自动熔:≤绿", [3] = "自动熔:≤蓝" }

    if _bagSummary ~= nil then
        Bridge.UI.setText(_bagSummary,
            UiKit.Color("gold", string.format("背包 %d/%d", #list, capacity)))
    end
    if _bagAutoBtn ~= nil then
        _bagAutoBtn.setActive(autoR > 0)
        _bagAutoBtn.setText(UiKit.Color(autoR > 0 and "gold" or "textSub", autoLabels[autoR] or "自动熔:关"))
    end

    if _bagSelected ~= nil and list[_bagSelected] == nil then
        _bagSelected = #list > 0 and math.min(_bagSelected, #list) or nil
    end

    for i = 1, BAG_COLS * BAG_ROWS do
        local cell = _bagCells[i]
        if cell ~= nil then
            local entry = list[i]
            if entry ~= nil then
                local cfg = EquipConfig.itemById[Equipment.entryId(entry)]
                local rarity = (type(entry) == "table" and entry.mythic ~= nil) and 6 or (cfg ~= nil and cfg.rarity or 1)
                local rTex = UiLayoutCfg.rarityTex[rarity] or UiLayoutCfg.tex.accentWhite
                cell.box.setVisible(true)
                cell.box.setBorderTex(_bagSelected == i and UiLayoutCfg.tex.borderGoldBright or rTex)
                cell.box.setFillTex(_bagSelected == i and UiLayoutCfg.tex.fillSlateHover or UiLayoutCfg.tex.fillSlate)
                Bridge.UI.setTexture(cell.icon, cfg ~= nil and cfg.icon or TEX_EMPTY_ICON)
                Bridge.UI.setAlpha(cell.icon, 255)
                Bridge.UI.setText(cell.star, (entry.star or 0) > 0 and UiKit.Color("gold", "★" .. entry.star) or "")
                Bridge.UI.setText(cell.lock, entry.locked and UiKit.Color("gold", "锁") or "")
                if cell.hint ~= nil then
                    local hint = Equipment.getBagItemHint(lp, i)
                    local badge = ""
                    if hint.isUpgrade and hint.setHint then
                        badge = UiKit.Color("ok", "↑") .. UiKit.Color("gold", "套")
                    elseif hint.isUpgrade then
                        badge = UiKit.Color("ok", "↑")
                    elseif hint.setHint then
                        badge = UiKit.Color("gold", "套")
                    end
                    Bridge.UI.setText(cell.hint, badge)
                end
            else
                cell.box.setVisible(false)
            end
        end
    end

    local entry = _bagSelected ~= nil and list[_bagSelected] or nil
    local cfg = entry ~= nil and EquipConfig.itemById[Equipment.entryId(entry)] or nil
    local pending = Equipment.getPendingReforge(lp)
    local pendingMatch = entry ~= nil and pending ~= nil and pending.entry == entry
    if entry ~= nil then
        local diff, weakSlot, weakCfg = Equipment.compareWithWeakestNative(lp, entry)
        local cmpLine
        if weakSlot == nil then
            cmpLine = UiKit.Color("ok", "▲ 英雄装备栏有空位，点击「穿戴/替换」直接装备")
        elseif diff > 0 then
            cmpLine = UiKit.Color("ok", string.format("▲ 战力 +%d（自动替换第 %d 格 [%s]）",
                diff, weakSlot, weakCfg and weakCfg.name or "装备"))
        elseif diff < 0 then
            cmpLine = UiKit.Color("danger", string.format("▼ 战力 %d（对比第 %d 格 [%s]）",
                diff, weakSlot, weakCfg and weakCfg.name or "装备"))
        else
            cmpLine = UiKit.Color("textSub", string.format("＝ 战力持平（对比第 %d 格 [%s]）",
                weakSlot, weakCfg and weakCfg.name or "装备"))
        end
        if pendingMatch then
            cmpLine = cmpLine .. "|n" .. UiKit.Color("gold", "[待确认洗炼] ")
                .. UiKit.Color("textSub", "旧: " .. formatAffixList(pending.oldAffixes))
                .. "|n" .. UiKit.Color("ok", "新: " .. formatAffixList(pending.newAffixes))
        end
        local title, body = Equipment.buildTooltip(entry, cmpLine, lp)
        Bridge.UI.setText(_bagDetailTitle, title)
        Bridge.UI.setText(_bagDetailBody, body)
    else
        Bridge.UI.setText(_bagDetailTitle, UiKit.Color("gold", "备用背包与批量清理"))
        Bridge.UI.setText(_bagDetailBody, UiKit.Color("textSub",
            "英雄 6 格满后，新装备自动存入这里。|n· 角标「↑」代表高于身上未锁定最弱格，「套」代表可凑套装|n· 点「智能换装」自动穿戴最优配装；多人局支持「赠队友」"))
    end

    local forge = Equipment.getForgeStones(lp)
    local reroll = Equipment.getRerollStones(lp)
    local pill = Equipment.getPillCount(lp)
    local locked = entry ~= nil and entry.locked == true
    local canDispose = entry ~= nil and not locked
    local starOk = entry ~= nil and (entry.star or 0) < EquipConfig.maxStar
        and forge >= (EquipConfig.starCost[(entry.star or 0) + 1] or 999999)
    local reforgeOk = cfg ~= nil and EquipConfig.affixCountByRarity[cfg.rarity] ~= nil
        and reroll >= EquipConfig.reforgeCost

    _bagSwapBtn.setEnabledStyle(entry ~= nil)
    _bagSwapBtn.setText(UiKit.Color(entry ~= nil and "ok" or "textSub", "穿戴/替换"))

    _bagStarBtn.setEnabledStyle(starOk)
    _bagStarBtn.setText(UiKit.Color(starOk and "orange" or "textSub",
        entry ~= nil and ("升星(" .. (EquipConfig.starCost[(entry.star or 0) + 1] or "满") .. "石)") or "升星"))

    if _bagStarMaxBtn ~= nil then
        _bagStarMaxBtn.setEnabledStyle(starOk)
        _bagStarMaxBtn.setText(UiKit.Color(starOk and "gold" or "textSub", "满星"))
    end

    _bagReforgeBtn.setEnabledStyle(reforgeOk)
    _bagReforgeBtn.setText(UiKit.Color(reforgeOk and "cyan" or "textSub", "洗炼"))

    _bagLockBtn.setEnabledStyle(entry ~= nil)
    _bagLockBtn.setActive(locked)
    _bagLockBtn.setText(UiKit.Color(locked and "gold" or "textMain", locked and "已锁定" or "锁定"))

    _bagDevourBtn.setEnabledStyle(canDispose and pill > 0)
    _bagDevourBtn.setText(UiKit.Color((canDispose and pill > 0) and "purple" or "textSub", "吞噬×" .. pill))

    local sellKey = "bagSell:" .. tostring(_bagSelected)
    local salvKey = "bagSalvage:" .. tostring(_bagSelected)
    if pendingMatch then
        _bagSellBtn.setEnabledStyle(true)
        _bagSellBtn.setText(UiKit.Color("ok", "应用新词条"))
        _bagSalvageBtn.setEnabledStyle(true)
        _bagSalvageBtn.setText(UiKit.Color("textMain", "保留旧词条"))
    else
        _bagSellBtn.setEnabledStyle(canDispose)
        _bagSellBtn.setText(isConfirming(sellKey)
            and UiKit.Color("danger", "确认出售?")
            or UiKit.Color(canDispose and "gold" or "textSub",
                cfg ~= nil and ("出售+" .. math.floor((cfg.price or 0) * EquipConfig.sellRatio) .. "G") or "出售"))

        _bagSalvageBtn.setEnabledStyle(canDispose)
        _bagSalvageBtn.setText(isConfirming(salvKey)
            and UiKit.Color("danger", "确认熔炼?")
            or UiKit.Color(canDispose and "orange" or "textSub",
                entry ~= nil and ("熔炼+" .. Equipment.salvageValueOf(entry) .. "石") or "熔炼"))
    end

    if _bagGiftBtn ~= nil then
        local myPid = lp ~= nil and Bridge.Player.idOf(lp) or -1
        local matePid = firstTeammatePid(myPid)
        local giftOk = canDispose and matePid ~= nil
        _bagGiftBtn.setEnabledStyle(giftOk)
        _bagGiftBtn.setText(UiKit.Color(giftOk and "cyan" or "textSub",
            matePid ~= nil and ("赠P" .. (matePid + 1)) or "赠队友"))
    end

    local canSynth, synthTxt = synthButtonLabel(lp)
    _bagSynthBtn.setEnabledStyle(canSynth)
    _bagSynthBtn.setText(synthTxt)
    if _bagSynthAllBtn ~= nil then
        _bagSynthAllBtn.setEnabledStyle(canSynth)
        _bagSynthAllBtn.setText(UiKit.Color(canSynth and "ok" or "textSub", "全部合成"))
    end
end

local function bookPageCount(total)
    return math.max(1, math.ceil(total / BOOK_PAGE_SIZE))
end

local function renderBook()
    local lp = Bridge.Player.localPlayer()
    local list = Equipment.getCollection(lp)
    local total = #list
    local pages = bookPageCount(total)
    if _bookPage > pages then _bookPage = pages end
    if _bookPage < 1 then _bookPage = 1 end

    local s = Equipment.getCollectionStats(lp)
    if _bookSummary ~= nil then
        Bridge.UI.setText(_bookSummary,
            UiKit.Color("purple", string.format("已永久吞噬 %d 件", total))
            .. "  " .. UiKit.Color("textSub", statSummary(s))
            .. "|n" .. formatActiveSets(lp))
    end

    local startIdx = (_bookPage - 1) * BOOK_PAGE_SIZE + 1
    for i = 1, BOOK_PAGE_SIZE do
        local cell = _bookCells[i]
        if cell ~= nil then
            local entry = list[startIdx + i - 1]
            if entry ~= nil then
                local cfg = EquipConfig.itemById[entry.cfg]
                local rarity = entry.mythic ~= nil and 6 or (cfg ~= nil and cfg.rarity or 1)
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

    Bridge.UI.setText(_bookPageText, UiKit.Color("textSub", string.format("%d / %d 页", _bookPage, pages)))
    _bookPrev.setEnabledStyle(_bookPage > 1)
    _bookNext.setEnabledStyle(_bookPage < pages)

    local entry = _bookHover or (total > 0 and list[startIdx] or nil)
    if entry ~= nil then
        local title, body = Equipment.buildTooltip(entry, "", lp)
        Bridge.UI.setText(_bookDetailTitle, title)
        Bridge.UI.setText(_bookDetailBody, body)
    else
        Bridge.UI.setText(_bookDetailTitle, UiKit.Color("gold", "吞噬图鉴（永久生效且参与套装共鸣）"))
        Bridge.UI.setText(_bookDetailBody, UiKit.Color("textSub",
            "在商城购买吞噬丹（纯虚拟计数不占格），选中英雄装备或备用背包装备点击「吞噬」，即可永久继承其属性、暗金特效与套装件数。"))
    end
end

local function refresh()
    if _modal == nil or _modal == 0 or not UiPool.isVisible("pet") then
        return
    end
    _uiTick = _uiTick + 1
    if _confirm ~= nil and _uiTick > _confirm.expireTick then
        _confirm = nil
    end

    local lp = Bridge.Player.localPlayer()
    local gold = lp ~= nil and Bridge.Player.getGold(lp) or 0
    if _headerRes ~= nil then
        Bridge.UI.setText(_headerRes,
            UiKit.Color("gold", gold .. "G")
            .. "  " .. UiKit.Color("orange", "强" .. Equipment.getForgeStones(lp))
            .. "  " .. UiKit.Color("cyan", "洗" .. Equipment.getRerollStones(lp))
            .. "  " .. UiKit.Color("purple", "丹" .. Equipment.getPillCount(lp)))
    end
    if _autoLootBtn ~= nil then
        local on = Equipment.getAutoLoot(lp)
        _autoLootBtn.setActive(on)
        _autoLootBtn.setText(UiKit.Color(on and "ok" or "textSub", on and "吸装:开" or "吸装:关"))
    end
    if _tab == 1 then
        renderGrow()
    elseif _tab == 2 then
        renderBag()
    else
        renderBook()
    end
end

local function setTab(tab)
    _tab = tab
    clearConfirm()
    if _growBox ~= nil then _growBox.setVisible(tab == 1) end
    if _bagBox ~= nil then _bagBox.setVisible(tab == 2) end
    if _bookBox ~= nil then _bookBox.setVisible(tab == 3) end
    if _tabGrowBtn ~= nil then _tabGrowBtn.setActive(tab == 1) end
    if _tabBagBtn ~= nil then _tabBagBtn.setActive(tab == 2) end
    if _tabBookBtn ~= nil then _tabBookBtn.setActive(tab == 3) end
    refresh()
end

local function buildPetPanel()
    if _modal ~= nil and _modal ~= 0 then
        return
    end
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[PetUI] 当前环境不支持 DzFrame，装备中心面板不可用（可用 -pet 查看提示）")
        return
    end

    _panel = UiKit.CreatePanel({
        name = "pet_panel_root",
        w = PANEL_W,
        h = PANEL_H,
        pos = { anchor = Bridge.UI.Anchor.CENTER, x = 0.40, y = 0.358 },
        drawerTab = "pet",
        closable = true,
    })
    _modal = _panel.root
    _panel.onClose(function()
        UiPool.close("pet")
    end)

    _headerRes = Bridge.UI.createText("pet_header_res", _panel.headerBar, "", 0.0102,
        Bridge.UI.Align.RIGHT, 0.220, 0.018)
    Bridge.UI.setRelPos(_headerRes, Bridge.UI.Anchor.RIGHT, _panel.headerBar, Bridge.UI.Anchor.RIGHT, -0.036, 0)
    Bridge.UI.setIgnoreTrackEvents(_headerRes, true)

    -- 三个子页签：英雄装备(6格) | 备用背包(20格) | 吞噬图鉴
    _tabGrowBtn = UiKit.CreateButton({
        name = "pet_tab_grow", parent = _modal, w = 0.118, h = 0.022,
        text = UiKit.Color("gold", "英雄装备 (6格)"), fontSize = 0.0104, style = "tab",
        active = true,
        onClick = function() setTab(1) end,
    })
    Bridge.UI.setRelPos(_tabGrowBtn.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.012, -0.041)

    _tabBagBtn = UiKit.CreateButton({
        name = "pet_tab_bag", parent = _modal, w = 0.118, h = 0.022,
        text = UiKit.Color("cyan", "备用背包 (20格)"), fontSize = 0.0104, style = "tab",
        onClick = function() setTab(2) end,
    })
    Bridge.UI.setRelPos(_tabBagBtn.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.135, -0.041)

    _tabBookBtn = UiKit.CreateButton({
        name = "pet_tab_book", parent = _modal, w = 0.100, h = 0.022,
        text = UiKit.Color("purple", "吞噬图鉴"), fontSize = 0.0104, style = "tab",
        onClick = function() setTab(3) end,
    })
    Bridge.UI.setRelPos(_tabBookBtn.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.258, -0.041)

    local lootBtn = UiKit.CreateButton({
        name = "pet_loot_ground", parent = _modal, w = 0.068, h = 0.022,
        text = UiKit.Color("ok", "拾取[G]"), fontSize = 0.0098, style = "green",
        onClick = function() UiSync.request("bagLootGround", "") end,
    })
    Bridge.UI.setRelPos(lootBtn.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.362, -0.041)

    _autoLootBtn = UiKit.CreateButton({
        name = "pet_auto_loot", parent = _modal, w = 0.068, h = 0.022,
        text = UiKit.Color("textSub", "吸装:关"), fontSize = 0.0096, style = "slate",
        onClick = function() UiSync.request("eqAutoLoot", "") end,
    })
    Bridge.UI.setRelPos(_autoLootBtn.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.434, -0.041)

    local hotkeyHint = Bridge.UI.createText("pet_hotkey_hint", _modal,
        UiKit.Color("textSub", "[F3]"), 0.0092, Bridge.UI.Align.RIGHT, 0.042, 0.018)
    Bridge.UI.setRelPos(hotkeyHint, Bridge.UI.Anchor.TOP_RIGHT, _modal, Bridge.UI.Anchor.TOP_RIGHT, -0.010, -0.043)
    Bridge.UI.setIgnoreTrackEvents(hotkeyHint, true)

    -- ===== 子页 1：英雄原生 6 格 =====
    _growBox = UiKit.CreateBox({
        name = "pet_grow_box", parent = _modal, w = BOX_W, h = BOX_H,
        borderTex = UiLayoutCfg.tex.borderDim, fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0008, fillAlpha = 0, borderAlpha = 0, ignoreTrack = true,
    })
    Bridge.UI.setRelPos(_growBox.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.012, -0.068)

    for i = 1, EquipConfig.nativeSlots do
        local box = UiKit.CreateBox({
            name = "pet_row_" .. i, parent = _growBox.root,
            w = ROW_W, h = ROW_H,
            borderTex = UiLayoutCfg.tex.borderDim, fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0012,
        })
        Bridge.UI.setRelPos(box.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT,
            0, -(i - 1) * ROW_STEP)

        local icon = Bridge.UI.createBackdrop("pet_row_icon_" .. i, box.root, TEX_EMPTY_ICON, 0.026, 0.026)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.LEFT, box.root, Bridge.UI.Anchor.LEFT, 0.004, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local name = Bridge.UI.createText("pet_row_name_" .. i, box.root, "", 0.0102,
            Bridge.UI.Align.LEFT, 0.156, 0.016)
        Bridge.UI.setRelPos(name, Bridge.UI.Anchor.LEFT, box.root, Bridge.UI.Anchor.LEFT, 0.034, 0)
        Bridge.UI.setIgnoreTrackEvents(name, true)

        local star = Bridge.UI.createText("pet_row_star_" .. i, box.root, "", 0.0094,
            Bridge.UI.Align.RIGHT, 0.062, 0.016)
        Bridge.UI.setRelPos(star, Bridge.UI.Anchor.RIGHT, box.root, Bridge.UI.Anchor.RIGHT, -0.005, 0)
        Bridge.UI.setIgnoreTrackEvents(star, true)

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "pet_row_btn_" .. i, box.root, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, ROW_W, ROW_H)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, box.root)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                _selectedSlot = i - 1
                clearConfirm()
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
        w = 0.274, h = 0.168,
        borderTex = UiLayoutCfg.tex.borderSlate, fillTex = UiLayoutCfg.tex.fillSlate,
        inset = 0.0012, ignoreTrack = true,
    })
    Bridge.UI.setRelPos(detailBox.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.260, 0)
    _detailTitle = Bridge.UI.createText("pet_detail_title", detailBox.root, "", 0.0104,
        Bridge.UI.Align.LEFT, 0.262, 0.018)
    Bridge.UI.setRelPos(_detailTitle, Bridge.UI.Anchor.TOP_LEFT, detailBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.005)
    Bridge.UI.setIgnoreTrackEvents(_detailTitle, true)
    _detailBody = Bridge.UI.createText("pet_detail_body", detailBox.root, "", 0.0094,
        Bridge.UI.Align.LEFT_TOP, 0.262, 0.138)
    Bridge.UI.setRelPos(_detailBody, Bridge.UI.Anchor.TOP_LEFT, detailBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.024)
    Bridge.UI.setIgnoreTrackEvents(_detailBody, true)

    local setBox = UiKit.CreateBox({
        name = "pet_set_box", parent = _growBox.root,
        w = 0.274, h = 0.040,
        borderTex = UiLayoutCfg.tex.borderDim, fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0010, ignoreTrack = true,
    })
    Bridge.UI.setRelPos(setBox.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.260, -0.173)
    _setSummaryText = Bridge.UI.createText("pet_set_txt", setBox.root, "", 0.0090,
        Bridge.UI.Align.LEFT_TOP, 0.262, 0.032)
    Bridge.UI.setRelPos(_setSummaryText, Bridge.UI.Anchor.TOP_LEFT, setBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.004)
    Bridge.UI.setIgnoreTrackEvents(_setSummaryText, true)

    -- 操作条第 1 行（6 按钮：升星 / 满星 / 洗炼 / 锁定 / 存背包 / 吞噬）
    local r1Y, r2Y = -0.226, -0.256
    local bw6 = 0.084
    local step6 = 0.090
    _starBtn = UiKit.CreateButton({
        name = "pet_star_btn", parent = _growBox.root, w = 0.096, h = 0.024,
        text = "升星", fontSize = 0.0098, style = "gold",
        onClick = function()
            if _selectedSlot ~= nil then UiSync.request("petStarUp", tostring(_selectedSlot + 1)) end
        end,
    })
    Bridge.UI.setRelPos(_starBtn.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT, 0, r1Y)

    _starMaxBtn = UiKit.CreateButton({
        name = "pet_star_max_btn", parent = _growBox.root, w = 0.056, h = 0.024,
        text = "满星", fontSize = 0.0098, style = "gold",
        onClick = function()
            if _selectedSlot ~= nil then UiSync.request("eqStarUpMax", "n:" .. tostring(_selectedSlot + 1)) end
        end,
    })
    Bridge.UI.setRelPos(_starMaxBtn.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.100, r1Y)

    _reforgeBtn = UiKit.CreateButton({
        name = "pet_reforge_btn", parent = _growBox.root, w = bw6, h = 0.024,
        text = "洗炼", fontSize = 0.0098, style = "slate",
        onClick = function()
            if _selectedSlot ~= nil then UiSync.request("petReforge", tostring(_selectedSlot + 1)) end
        end,
    })
    Bridge.UI.setRelPos(_reforgeBtn.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.160, r1Y)

    _lockBtn = UiKit.CreateButton({
        name = "pet_lock_btn", parent = _growBox.root, w = bw6, h = 0.024,
        text = "锁定", fontSize = 0.0098, style = "slate",
        onClick = function()
            if _selectedSlot ~= nil then UiSync.request("eqLock", "n:" .. tostring(_selectedSlot + 1)) end
        end,
    })
    Bridge.UI.setRelPos(_lockBtn.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.250, r1Y)

    _storeBtn = UiKit.CreateButton({
        name = "pet_store_btn", parent = _growBox.root, w = bw6, h = 0.024,
        text = "存背包", fontSize = 0.0098, style = "slate",
        onClick = function()
            if _selectedSlot ~= nil then UiSync.request("petStoreToBag", tostring(_selectedSlot + 1)) end
        end,
    })
    Bridge.UI.setRelPos(_storeBtn.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.340, r1Y)

    _devourBtn = UiKit.CreateButton({
        name = "pet_devour_btn", parent = _growBox.root, w = 0.104, h = 0.024,
        text = "吞噬", fontSize = 0.0098, style = "slate",
        onClick = function()
            if _selectedSlot ~= nil then UiSync.request("petDevour", tostring(_selectedSlot + 1)) end
        end,
    })
    Bridge.UI.setRelPos(_devourBtn.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.430, r1Y)

    -- 操作条第 2 行（出售 / 熔炼 [洗炼待确认时切为应用/保留] / 跨栏合成 / 全部合成）
    _sellBtn = UiKit.CreateButton({
        name = "pet_sell_btn", parent = _growBox.root, w = 0.122, h = 0.024,
        text = "出售", fontSize = 0.0098, style = "slate",
        onClick = function()
            if _selectedSlot == nil then return end
            local lp = Bridge.Player.localPlayer()
            local _, entry, cfg = Equipment.getNativeItemAtSlot(lp, _selectedSlot)
            local pending = Equipment.getPendingReforge(lp)
            if entry ~= nil and pending ~= nil and pending.entry == entry then
                UiSync.request("eqReforgeConfirm", "1")
                return
            end
            if entry == nil or entry.locked then return end
            local key = "petSell:" .. tostring(_selectedSlot)
            if needsConfirm(entry, cfg) and not isConfirming(key) then
                _confirm = { key = key, expireTick = _uiTick + 20 }
                Bridge.Player.msg(lp, Bridge.Util.colorText("ff6666", "高阶装备保护：3 秒内再次点击「确认出售」执行！"), 3)
                refresh()
                return
            end
            clearConfirm()
            UiSync.request("petSell", tostring(_selectedSlot + 1))
        end,
    })
    Bridge.UI.setRelPos(_sellBtn.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT, 0, r2Y)

    _salvageBtn = UiKit.CreateButton({
        name = "pet_salvage_btn", parent = _growBox.root, w = 0.122, h = 0.024,
        text = "熔炼", fontSize = 0.0098, style = "slate",
        onClick = function()
            if _selectedSlot == nil then return end
            local lp = Bridge.Player.localPlayer()
            local _, entry, cfg = Equipment.getNativeItemAtSlot(lp, _selectedSlot)
            local pending = Equipment.getPendingReforge(lp)
            if entry ~= nil and pending ~= nil and pending.entry == entry then
                UiSync.request("eqReforgeConfirm", "0")
                return
            end
            if entry == nil or entry.locked then return end
            local key = "petSalvage:" .. tostring(_selectedSlot)
            if needsConfirm(entry, cfg) and not isConfirming(key) then
                _confirm = { key = key, expireTick = _uiTick + 20 }
                Bridge.Player.msg(lp, Bridge.Util.colorText("ff6666", "高阶装备保护：3 秒内再次点击「确认熔炼」执行！"), 3)
                refresh()
                return
            end
            clearConfirm()
            UiSync.request("petSalvage", tostring(_selectedSlot + 1))
        end,
    })
    Bridge.UI.setRelPos(_salvageBtn.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.128, r2Y)

    _synthBtn = UiKit.CreateButton({
        name = "pet_synth_btn", parent = _growBox.root, w = 0.168, h = 0.024,
        text = "跨栏合成", fontSize = 0.0098, style = "green",
        onClick = function()
            UiSync.request("eqSynthAny", "")
        end,
    })
    Bridge.UI.setRelPos(_synthBtn.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.256, r2Y)

    _synthAllBtn = UiKit.CreateButton({
        name = "pet_synth_all_btn", parent = _growBox.root, w = 0.104, h = 0.024,
        text = "全部合成", fontSize = 0.0098, style = "green",
        onClick = function()
            UiSync.request("eqSynthAll", "")
        end,
    })
    Bridge.UI.setRelPos(_synthAllBtn.root, Bridge.UI.Anchor.TOP_LEFT, _growBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.430, r2Y)

    -- ===== 子页 2：备用背包（20 格）=====
    _bagBox = UiKit.CreateBox({
        name = "pet_bag_box", parent = _modal, w = BOX_W, h = BOX_H,
        borderTex = UiLayoutCfg.tex.borderDim, fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0008, fillAlpha = 0, borderAlpha = 0, ignoreTrack = true,
    })
    Bridge.UI.setRelPos(_bagBox.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.012, -0.068)
    _bagBox.setVisible(false)

    _bagSummary = Bridge.UI.createText("pet_bag_summary", _bagBox.root, "", 0.0096,
        Bridge.UI.Align.LEFT, 0.092, 0.020)
    Bridge.UI.setRelPos(_bagSummary, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0, -0.002)
    Bridge.UI.setIgnoreTrackEvents(_bagSummary, true)

    _bagSortBtn = UiKit.CreateButton({
        name = "pet_bag_sort", parent = _bagBox.root, w = 0.052, h = 0.021,
        text = UiKit.Color("cyan", "整理"), fontSize = 0.0090, style = "slate",
        onClick = function() UiSync.request("bagSort", "") end,
    })
    Bridge.UI.setRelPos(_bagSortBtn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.096, 0)

    _bagAutoEquipBtn = UiKit.CreateButton({
        name = "pet_bag_auto_equip", parent = _bagBox.root, w = 0.076, h = 0.021,
        text = UiKit.Color("ok", "智能换装"), fontSize = 0.0090, style = "green",
        onClick = function() UiSync.request("bagAutoEquip", "") end,
    })
    Bridge.UI.setRelPos(_bagAutoEquipBtn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.152, 0)

    _bagSalv2Btn = UiKit.CreateButton({
        name = "pet_bag_salv2", parent = _bagBox.root, w = 0.066, h = 0.021,
        text = UiKit.Color("ok", "熔<=绿"), fontSize = 0.0090, style = "slate",
        onClick = function() UiSync.request("eqSalvageAll", "2") end,
    })
    Bridge.UI.setRelPos(_bagSalv2Btn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.232, 0)

    _bagSalv3Btn = UiKit.CreateButton({
        name = "pet_bag_salv3", parent = _bagBox.root, w = 0.066, h = 0.021,
        text = UiKit.Color("cyan", "熔<=蓝"), fontSize = 0.0090, style = "slate",
        onClick = function() UiSync.request("eqSalvageAll", "3") end,
    })
    Bridge.UI.setRelPos(_bagSalv3Btn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.302, 0)

    _bagAutoBtn = UiKit.CreateButton({
        name = "pet_bag_auto", parent = _bagBox.root, w = 0.084, h = 0.021,
        text = UiKit.Color("textSub", "自动熔:关"), fontSize = 0.0088, style = "slate",
        onClick = function()
            local cur = Equipment.getAutoSalvage(Bridge.Player.localPlayer())
            local nextVal = (cur + 1) % 4 -- 0 -> 1(白) -> 2(≤绿) -> 3(≤蓝) -> 0
            UiSync.request("eqAutoSalvage", tostring(nextVal))
        end,
    })
    Bridge.UI.setRelPos(_bagAutoBtn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.372, 0)

    local usePillBtn = UiKit.CreateButton({
        name = "pet_bag_use_pill", parent = _bagBox.root, w = 0.074, h = 0.021,
        text = UiKit.Color("purple", "吞噬快选"), fontSize = 0.0090, style = "slate",
        onClick = function() require("ui.panel_devour").open() end,
    })
    Bridge.UI.setRelPos(usePillBtn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.460, 0)

    for i = 1, BAG_COLS * BAG_ROWS do
        local col = (i - 1) % BAG_COLS
        local row = math.floor((i - 1) / BAG_COLS)
        local box = UiKit.CreateBox({
            name = "pet_bag_cell_" .. i, parent = _bagBox.root,
            w = BAG_CELL, h = BAG_CELL,
            borderTex = UiLayoutCfg.tex.borderDim, fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0012,
        })
        Bridge.UI.setRelPos(box.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT,
            col * (BAG_CELL + BAG_GAP), -0.029 - row * (BAG_CELL + BAG_GAP))
        local icon = Bridge.UI.createBackdrop("pet_bag_icon_" .. i, box.root, TEX_EMPTY_ICON, 0.032, 0.032)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.CENTER, box.root, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)
        local lock = Bridge.UI.createText("pet_bag_lock_" .. i, box.root, "", 0.0080,
            Bridge.UI.Align.LEFT, 0.016, 0.010)
        Bridge.UI.setRelPos(lock, Bridge.UI.Anchor.TOP_LEFT, box.root, Bridge.UI.Anchor.TOP_LEFT, 0.002, -0.001)
        Bridge.UI.setIgnoreTrackEvents(lock, true)
        local star = Bridge.UI.createText("pet_bag_star_" .. i, box.root, "", 0.0086,
            Bridge.UI.Align.RIGHT, BAG_CELL - 0.004, 0.010)
        Bridge.UI.setRelPos(star, Bridge.UI.Anchor.BOTTOM_RIGHT, box.root, Bridge.UI.Anchor.BOTTOM_RIGHT, -0.001, 0.0005)
        Bridge.UI.setIgnoreTrackEvents(star, true)
        local hint = Bridge.UI.createText("pet_bag_hint_" .. i, box.root, "", 0.0082,
            Bridge.UI.Align.RIGHT, 0.020, 0.010)
        Bridge.UI.setRelPos(hint, Bridge.UI.Anchor.TOP_RIGHT, box.root, Bridge.UI.Anchor.TOP_RIGHT, -0.001, -0.001)
        Bridge.UI.setIgnoreTrackEvents(hint, true)

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "pet_bag_btn_" .. i, box.root, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, BAG_CELL, BAG_CELL)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, box.root)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                local list = Equipment.getBagItems(Bridge.Player.localPlayer())
                if list[i] ~= nil then
                    _bagSelected = i
                    clearConfirm()
                    refresh()
                end
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                if _bagSelected ~= i then box.setBorderTex(UiLayoutCfg.tex.borderGoldBright) end
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                refresh()
            end)
        end
        _bagCells[i] = { box = box, icon = icon, lock = lock, star = star, hint = hint, btn = btn }
    end

    local bagDetail = UiKit.CreateBox({
        name = "pet_bag_detail", parent = _bagBox.root,
        w = 0.314, h = 0.168,
        borderTex = UiLayoutCfg.tex.borderSlate, fillTex = UiLayoutCfg.tex.fillSlate,
        inset = 0.0012, ignoreTrack = true,
    })
    Bridge.UI.setRelPos(bagDetail.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.220, -0.029)
    _bagDetailTitle = Bridge.UI.createText("pet_bag_detail_title", bagDetail.root, "", 0.0104,
        Bridge.UI.Align.LEFT, 0.302, 0.018)
    Bridge.UI.setRelPos(_bagDetailTitle, Bridge.UI.Anchor.TOP_LEFT, bagDetail.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.005)
    Bridge.UI.setIgnoreTrackEvents(_bagDetailTitle, true)
    _bagDetailBody = Bridge.UI.createText("pet_bag_detail_body", bagDetail.root, "", 0.0094,
        Bridge.UI.Align.LEFT_TOP, 0.302, 0.138)
    Bridge.UI.setRelPos(_bagDetailBody, Bridge.UI.Anchor.TOP_LEFT, bagDetail.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.024)
    Bridge.UI.setIgnoreTrackEvents(_bagDetailBody, true)

    local br1Y, br2Y = -0.214, -0.244
    _bagSwapBtn = UiKit.CreateButton({
        name = "pet_bag_swap", parent = _bagBox.root, w = 0.088, h = 0.024,
        text = "穿戴/替换", fontSize = 0.0094, style = "green",
        onClick = function()
            if _bagSelected ~= nil then UiSync.request("bagSwap", tostring(_bagSelected)) end
        end,
    })
    Bridge.UI.setRelPos(_bagSwapBtn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0, br1Y)

    _bagStarBtn = UiKit.CreateButton({
        name = "pet_bag_star", parent = _bagBox.root, w = 0.092, h = 0.024,
        text = "升星", fontSize = 0.0094, style = "gold",
        onClick = function()
            if _bagSelected ~= nil then UiSync.request("eqStarUp", "b:" .. _bagSelected) end
        end,
    })
    Bridge.UI.setRelPos(_bagStarBtn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.092, br1Y)

    _bagStarMaxBtn = UiKit.CreateButton({
        name = "pet_bag_star_max", parent = _bagBox.root, w = 0.056, h = 0.024,
        text = "满星", fontSize = 0.0094, style = "gold",
        onClick = function()
            if _bagSelected ~= nil then UiSync.request("eqStarUpMax", "b:" .. _bagSelected) end
        end,
    })
    Bridge.UI.setRelPos(_bagStarMaxBtn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.188, br1Y)

    _bagReforgeBtn = UiKit.CreateButton({
        name = "pet_bag_reforge", parent = _bagBox.root, w = 0.082, h = 0.024,
        text = "洗炼", fontSize = 0.0094, style = "slate",
        onClick = function()
            if _bagSelected ~= nil then UiSync.request("eqReforge", "b:" .. _bagSelected) end
        end,
    })
    Bridge.UI.setRelPos(_bagReforgeBtn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.248, br1Y)

    _bagLockBtn = UiKit.CreateButton({
        name = "pet_bag_lock", parent = _bagBox.root, w = 0.082, h = 0.024,
        text = "锁定", fontSize = 0.0094, style = "slate",
        onClick = function()
            if _bagSelected ~= nil then UiSync.request("eqLock", "b:" .. _bagSelected) end
        end,
    })
    Bridge.UI.setRelPos(_bagLockBtn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.334, br1Y)

    _bagDevourBtn = UiKit.CreateButton({
        name = "pet_bag_devour", parent = _bagBox.root, w = 0.114, h = 0.024,
        text = "吞噬", fontSize = 0.0094, style = "slate",
        onClick = function()
            if _bagSelected ~= nil then UiSync.request("bagDevour", tostring(_bagSelected)) end
        end,
    })
    Bridge.UI.setRelPos(_bagDevourBtn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.420, br1Y)

    _bagSellBtn = UiKit.CreateButton({
        name = "pet_bag_sell", parent = _bagBox.root, w = 0.100, h = 0.024,
        text = "出售", fontSize = 0.0094, style = "slate",
        onClick = function()
            if _bagSelected == nil then return end
            local lp = Bridge.Player.localPlayer()
            local entry = Equipment.getBagItems(lp)[_bagSelected]
            local cfg = entry ~= nil and EquipConfig.itemById[Equipment.entryId(entry)] or nil
            local pending = Equipment.getPendingReforge(lp)
            if entry ~= nil and pending ~= nil and pending.entry == entry then
                UiSync.request("eqReforgeConfirm", "1")
                return
            end
            if entry == nil or entry.locked then return end
            local key = "bagSell:" .. tostring(_bagSelected)
            if needsConfirm(entry, cfg) and not isConfirming(key) then
                _confirm = { key = key, expireTick = _uiTick + 20 }
                Bridge.Player.msg(lp, Bridge.Util.colorText("ff6666", "高阶装备保护：3 秒内再次点击「确认出售」执行！"), 3)
                refresh()
                return
            end
            clearConfirm()
            UiSync.request("eqSell", tostring(_bagSelected))
        end,
    })
    Bridge.UI.setRelPos(_bagSellBtn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0, br2Y)

    _bagSalvageBtn = UiKit.CreateButton({
        name = "pet_bag_salvage", parent = _bagBox.root, w = 0.100, h = 0.024,
        text = "熔炼", fontSize = 0.0094, style = "slate",
        onClick = function()
            if _bagSelected == nil then return end
            local lp = Bridge.Player.localPlayer()
            local entry = Equipment.getBagItems(lp)[_bagSelected]
            local cfg = entry ~= nil and EquipConfig.itemById[Equipment.entryId(entry)] or nil
            local pending = Equipment.getPendingReforge(lp)
            if entry ~= nil and pending ~= nil and pending.entry == entry then
                UiSync.request("eqReforgeConfirm", "0")
                return
            end
            if entry == nil or entry.locked then return end
            local key = "bagSalvage:" .. tostring(_bagSelected)
            if needsConfirm(entry, cfg) and not isConfirming(key) then
                _confirm = { key = key, expireTick = _uiTick + 20 }
                Bridge.Player.msg(lp, Bridge.Util.colorText("ff6666", "高阶装备保护：3 秒内再次点击「确认熔炼」执行！"), 3)
                refresh()
                return
            end
            clearConfirm()
            UiSync.request("eqSalvage", "b:" .. tostring(_bagSelected))
        end,
    })
    Bridge.UI.setRelPos(_bagSalvageBtn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.105, br2Y)

    _bagGiftBtn = UiKit.CreateButton({
        name = "pet_bag_gift", parent = _bagBox.root, w = 0.088, h = 0.024,
        text = "赠队友", fontSize = 0.0094, style = "slate",
        onClick = function()
            if _bagSelected == nil then return end
            local lp = Bridge.Player.localPlayer()
            local myPid = lp ~= nil and Bridge.Player.idOf(lp) or -1
            local matePid = firstTeammatePid(myPid)
            if matePid ~= nil then
                UiSync.request("bagGift", tostring(_bagSelected) .. ":" .. tostring(matePid))
            end
        end,
    })
    Bridge.UI.setRelPos(_bagGiftBtn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.210, br2Y)

    _bagSynthBtn = UiKit.CreateButton({
        name = "pet_bag_synth", parent = _bagBox.root, w = 0.128, h = 0.024,
        text = "跨栏合成", fontSize = 0.0094, style = "green",
        onClick = function()
            UiSync.request("eqSynthAny", "")
        end,
    })
    Bridge.UI.setRelPos(_bagSynthBtn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.303, br2Y)

    _bagSynthAllBtn = UiKit.CreateButton({
        name = "pet_bag_synth_all", parent = _bagBox.root, w = 0.098, h = 0.024,
        text = "全部合成", fontSize = 0.0094, style = "green",
        onClick = function()
            UiSync.request("eqSynthAll", "")
        end,
    })
    Bridge.UI.setRelPos(_bagSynthAllBtn.root, Bridge.UI.Anchor.TOP_LEFT, _bagBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.436, br2Y)

    -- ===== 子页 3：吞噬图鉴 =====
    _bookBox = UiKit.CreateBox({
        name = "pet_book_box", parent = _modal, w = BOX_W, h = BOX_H,
        borderTex = UiLayoutCfg.tex.borderDim, fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0008, fillAlpha = 0, borderAlpha = 0, ignoreTrack = true,
    })
    Bridge.UI.setRelPos(_bookBox.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.012, -0.068)
    _bookBox.setVisible(false)

    _bookSummary = Bridge.UI.createText("pet_book_summary", _bookBox.root, "", 0.0096,
        Bridge.UI.Align.LEFT_TOP, BOX_W - 0.008, 0.036)
    Bridge.UI.setRelPos(_bookSummary, Bridge.UI.Anchor.TOP_LEFT, _bookBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.004, -0.002)
    Bridge.UI.setIgnoreTrackEvents(_bookSummary, true)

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
            0.004 + col * (BOOK_CELL + BOOK_GAP), -0.044 - row * (BOOK_CELL + BOOK_GAP))
        local icon = Bridge.UI.createBackdrop("pet_col_icon_" .. i, box.root, TEX_EMPTY_ICON, 0.032, 0.032)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.CENTER, box.root, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)
        local star = Bridge.UI.createText("pet_col_star_" .. i, box.root, "", 0.0086,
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

    local bookDetail = UiKit.CreateBox({
        name = "pet_book_detail", parent = _bookBox.root,
        w = 0.300, h = 0.168,
        borderTex = UiLayoutCfg.tex.borderSlate, fillTex = UiLayoutCfg.tex.fillSlate,
        inset = 0.0012, ignoreTrack = true,
    })
    Bridge.UI.setRelPos(bookDetail.root, Bridge.UI.Anchor.TOP_LEFT, _bookBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.232, -0.044)
    _bookDetailTitle = Bridge.UI.createText("pet_book_detail_title", bookDetail.root, "", 0.0102,
        Bridge.UI.Align.LEFT, 0.288, 0.018)
    Bridge.UI.setRelPos(_bookDetailTitle, Bridge.UI.Anchor.TOP_LEFT, bookDetail.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.005)
    Bridge.UI.setIgnoreTrackEvents(_bookDetailTitle, true)
    _bookDetailBody = Bridge.UI.createText("pet_book_detail_body", bookDetail.root, "", 0.0094,
        Bridge.UI.Align.LEFT_TOP, 0.288, 0.138)
    Bridge.UI.setRelPos(_bookDetailBody, Bridge.UI.Anchor.TOP_LEFT, bookDetail.root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.024)
    Bridge.UI.setIgnoreTrackEvents(_bookDetailBody, true)

    _bookPrev = UiKit.CreateButton({
        name = "pet_page_prev", parent = _bookBox.root, w = 0.064, h = 0.022,
        text = "上一页", fontSize = 0.0098, style = "slate",
        onClick = function()
            _bookPage = _bookPage - 1
            _bookHover = nil
            refresh()
        end,
    })
    Bridge.UI.setRelPos(_bookPrev.root, Bridge.UI.Anchor.TOP_LEFT, _bookBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.004, -0.184)

    _bookPageText = Bridge.UI.createText("pet_page_text", _bookBox.root, "", 0.0098,
        Bridge.UI.Align.CENTER, 0.088, 0.022)
    Bridge.UI.setRelPos(_bookPageText, Bridge.UI.Anchor.TOP_LEFT, _bookBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.070, -0.184)
    Bridge.UI.setIgnoreTrackEvents(_bookPageText, true)

    _bookNext = UiKit.CreateButton({
        name = "pet_page_next", parent = _bookBox.root, w = 0.064, h = 0.022,
        text = "下一页", fontSize = 0.0098, style = "slate",
        onClick = function()
            _bookPage = _bookPage + 1
            _bookHover = nil
            refresh()
        end,
    })
    Bridge.UI.setRelPos(_bookNext.root, Bridge.UI.Anchor.TOP_LEFT, _bookBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.160, -0.184)

    _panel.setVisible(false)
    UiPool.register("pet", _modal, { layer = 2, group = "drawer", visible = false })
    setTab(1)
end

---显式打开装备中心面板
function PetUI.openModal()
    buildPetPanel()
    if _modal == nil or _modal == 0 then
        return
    end
    if UiPool.open("pet") then
        refresh()
    end
end

---切换装备中心面板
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
    Bridge.Log.info("[PetUI] 装备中心抽屉（路线 A · 6格/备用背包/图鉴/套装/锁装）初始化完成")
end

return PetUI
