---装备面板 UI 模块（传奇/WoW 式纸娃娃面板）
---左侧展示英雄头像与装备聚合属性，右侧为 8 个部位穿戴槽，下方为 20 格背包（2×10）
---所有点击/悬停均为本机 UI 行为：穿戴/卸下/出售/一键穿戴通过 Bridge.Sync 广播后在同步回调中执行

local Bridge = require "bridge.engine_bridge"
local UiPool = require "ui.ui_pool"
local UiKit = require "ui.ui_kit"
local UiSync = require "core.ui_sync"
local Config = require "config.init"
local EquipConfig = require "config.items_cfg"
local Equipment = require "modules.equip_system"
local Defense = require "modules.defense"

---@class GameEquipUI
local EquipUI = {}

local MODAL_W = 0.440
local MODAL_H = 0.430
local SLOT_W = 0.126
local SLOT_H = 0.050
local SLOT_STEP_X = 0.130
local SLOT_STEP_Y = 0.054
local BAG_COLS = 10
local BAG_ICON = 0.032
local BAG_STEP = 0.036
local BAG_ROW_STEP = 0.035

local TEX_SLOT = [[UI\Widgets\Console\Human\human-inventory-slotfiller.blp]]
local TEX_PANEL = [[UI\Widgets\EscMenu\Human\human-options-menu-background.blp]]
local TEX_BTN = [[UI\Widgets\Console\Human\human-inventory-slotfiller.blp]]

---@type table[] 本地界面句柄
local _frames = {}
local _modal = nil
local _goldText = nil
local _portrait = nil
local _heroName = nil
local _statsText = nil
local _tipTitle = nil
local _tipBody = nil
local _enhBtnText = nil
local _reforgeBtnText = nil
local _sellBtnText = nil

---@type table<string, { root:any, icon:any, label:any, name:any, slotKey:string }>
local _slotCells = {}
---@type table<integer, { root:any, icon:any }>
local _bagCells = {}

---@type any|nil 强化石/洗炼石货币文本
local _stonesText = nil
---@type any|nil 自动熔炼按钮文本
local _autoBtnText = nil
local _autoSalvageOn = false
---@type table[] 已选天赋图标带槽位
local _talentBand = {}
local renderTalentBand -- 前向声明（0.15s 循环在其定义前引用）
local syncModeButtons
local _sellMode = false
local _enhMode = false
local _reforgeMode = false
---@type table|nil 本机悬停状态 { kind="slot"|"bag"|"talent", key/idx } 仅用于本机提示
local _hovered = nil
local _inited = false

---登记本地面板句柄
---@param frame any
---@return any
local function track(frame)
    if frame ~= nil and frame ~= 0 then
        _frames[#_frames + 1] = frame
    end
    return frame
end

---英雄类型ID -> 选人配置（头像与名字）
---@type table<string, table>|nil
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

---按品阶取颜色文本
---@param cfg table
---@param text string
---@return string
local function rarityText(cfg, text)
    local rarity = EquipConfig.rarities[cfg.rarity] or EquipConfig.rarities[1]
    return Bridge.Util.colorText(rarity.color, text)
end

---计算背包物品的穿戴去向描述（仅本机提示）
---@param data table 玩家装备数据
---@param cfg table 装备配置
---@return string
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

---更新底部提示框内容（仅本机）
local function updateTooltip()
    if _tipTitle == nil or _tipBody == nil then
        return
    end
    local lp = Bridge.Player.localPlayer()
    local data = Equipment.getPlayerData(lp)
    local title, body

    if _hovered == nil or data == nil then
        title, body = Bridge.Util.colorText("ffcc00", "装备提示"),
            "悬停装备或左侧天赋图标查看详情。|n点击背包穿戴，点击已穿部位卸下；可切换升星/洗炼/出售模式。"
    elseif _hovered.kind == "talent" then
        local tslot = _talentBand[_hovered.idx]
        if tslot ~= nil and tslot.def ~= nil then
            title = Bridge.Util.colorText("f5c451", "[天赋] " .. tslot.def.name .. " x" .. tostring(tslot.countVal or 1))
            body = Bridge.Util.colorText("f2ede4", tslot.def.desc or "")
        else
            title = Bridge.Util.colorText("aaaaaa", "已选天赋槽")
            body = "升级三选一或试炼获得的天赋会展示在此处。"
        end
    elseif _hovered.kind == "slot" then
        local slotKey = _hovered.key
        local itemId = data.equipped[slotKey]
        local slotName = EquipConfig.slotNames[slotKey] or slotKey
        local entry = itemId
        if _enhMode then
            if entry == nil or type(entry) ~= "table" then
                title = Bridge.Util.colorText("ffaa44", "[" .. slotName .. "] 升星")
                body = "升星模式：该部位暂无可升星装备。"
            elseif entry.star >= EquipConfig.maxStar then
                title = Bridge.Util.colorText("ffaa44", "[" .. slotName .. "] 已满星 [+" .. entry.star .. "星]")
                body = "该装备已达最高 5 星。"
            else
                local cost = EquipConfig.starCost[entry.star + 1]
                title = Bridge.Util.colorText("ffaa44", "[" .. slotName .. "] 升星 [+" .. entry.star .. "星 -> +" .. (entry.star + 1) .. "星]")
                body = string.format("升星模式：点击该部位消耗 %d 强化石|n该装备基础属性 +%d%%（当前 %d 强化石）。|n熔炼多余装备可获得强化石。",
                    cost, (entry.star + 1) * (EquipConfig.starBonusPerStar or 12), Equipment.getForgeStones())
            end
        elseif _reforgeMode then
            if entry == nil or type(entry) ~= "table" then
                title = Bridge.Util.colorText("66ddff", "[" .. slotName .. "] 洗炼")
                body = "洗炼模式：该部位暂无可洗炼装备。"
            else
                local cfg = EquipConfig.itemById[Equipment.entryId(entry)]
                local rarity = cfg ~= nil and cfg.rarity or 1
                if EquipConfig.affixCountByRarity[rarity] == nil then
                    title = Bridge.Util.colorText("66ddff", "[" .. slotName .. "] 不可洗炼")
                    body = "精良（2星品阶）及以上的装备才有随机词条可洗炼。"
                else
                    title, body = Equipment.buildTooltip(itemId,
                        Bridge.Util.colorText("66ddff", string.format("洗炼模式：点击重随词条（消耗 %d 洗炼石，当前 %d）",
                            EquipConfig.reforgeCost, Equipment.getRerollStones())))
                end
            end
        elseif itemId ~= nil then
            title, body = Equipment.buildTooltip(itemId, "|cff66ddff点击卸下到背包（升星/洗炼模式可强化或重随词条）|r")
        else
            title, body = Bridge.Util.colorText("aaaaaa", slotName),
                "空置部位。|n点击下方背包中的对应装备即可穿戴。"
        end
    else -- bag
        local itemId = data.bag[_hovered.idx]
        if itemId ~= nil then
            if _enhMode then
                if type(itemId) == "table" and itemId.star >= EquipConfig.maxStar then
                    title, body = Equipment.buildTooltip(itemId, Bridge.Util.colorText("ffaa44", "升星模式：已满 5 星"))
                elseif type(itemId) == "table" then
                    local cost = EquipConfig.starCost[itemId.star + 1]
                    title, body = Equipment.buildTooltip(itemId,
                        Bridge.Util.colorText("ffaa44", string.format("升星模式：点击消耗 %d 强化石（当前 %d）", cost, Equipment.getForgeStones())))
                end
            elseif _reforgeMode then
                local cfg = EquipConfig.itemById[Equipment.entryId(itemId)]
                local rarity = cfg ~= nil and cfg.rarity or 1
                if EquipConfig.affixCountByRarity[rarity] == nil then
                    title, body = Equipment.buildTooltip(itemId, Bridge.Util.colorText("aaaaaa", "洗炼模式：白装无随机词条"))
                else
                    title, body = Equipment.buildTooltip(itemId,
                        Bridge.Util.colorText("66ddff", string.format("洗炼模式：点击消耗 %d 洗炼石（当前 %d）",
                            EquipConfig.reforgeCost, Equipment.getRerollStones())))
                end
            elseif _sellMode then
                local cfg = EquipConfig.itemById[Equipment.entryId(itemId)]
                local gold = cfg ~= nil and math.floor(cfg.price * EquipConfig.sellRatio) or 0
                title, body = Equipment.buildTooltip(itemId, "|cffff6666出售模式：点击出售 +" .. gold .. " 金币|熔炼 +" .. Equipment.salvageValueOf(itemId) .. " 强化石|r")
            else
                local cfg = EquipConfig.itemById[Equipment.entryId(itemId)]
                local target = cfg ~= nil and bagTargetText(data, cfg) or ""
                title, body = Equipment.buildTooltip(itemId, "|cff66ddff点击穿戴到 [" .. target .. "]|r")
            end
        else
            title, body = Bridge.Util.colorText("aaaaaa", "空背包格"), "通过商店购买或击杀怪物掉落获得装备。"
        end
    end

    Bridge.japi.DzFrameSetText(_tipTitle, title)
    Bridge.japi.DzFrameSetText(_tipBody, body)
end

---刷新面板顶部资源行与左侧属性区（仅本机 UI）
local function refreshPanel()
    if _modal == nil or _modal == 0 or not UiPool.isVisible("equip") then
        return
    end
    local lp = Bridge.Player.localPlayer()
    local data = Equipment.getPlayerData(lp)

    local gold = lp ~= nil and Bridge.Player.getGold(lp) or 0
    local score = Equipment.getScore(lp)
    local bagCount = data ~= nil and #data.bag or 0
    if _goldText ~= nil and _goldText ~= 0 then
        Bridge.japi.DzFrameSetText(_goldText, Bridge.Util.colorText("ffdd44", string.format(
            "金币 %d    背包 %d/%d    战力 %d", gold, bagCount, EquipConfig.bagSize, score)))
    end

    -- 英雄头像与名字
    local hero = lp ~= nil and data ~= nil and data.hero or nil
    local heroId = hero ~= nil and Bridge.Util.id2s(Bridge.Unit.typeId(hero)) or nil
    local option = heroId ~= nil and getHeroOptionById(heroId) or nil
    if _portrait ~= nil and _portrait ~= 0 then
        Bridge.UI.setTexture(_portrait, option ~= nil and option.icon or TEX_SLOT)
    end
    if _heroName ~= nil and _heroName ~= 0 then
        Bridge.japi.DzFrameSetText(_heroName, option ~= nil and option.name or "未选择英雄")
    end

    -- 装备聚合属性
    if _statsText ~= nil and _statsText ~= 0 then
        local s = Equipment.getStats(lp)
        local text = table.concat({
            Bridge.Util.colorText("ffaa44", string.format("战力 %d", score)),
            string.format("攻击 +%d | 护甲 +%d", s.dmg, s.armor),
            string.format("生命 +%d | 移速 +%d", s.hp, s.spd),
            string.format("力量 +%d | 敏捷 +%d | 智力 +%d", s.str, s.agi, s.int),
            Bridge.Util.colorText("ff8866", string.format("物暴 %d%%(+%d%%)", s.crit, s.critDmg)),
            Bridge.Util.colorText("66ccff", string.format("法暴 %d%%(+%d%%)", s.spellCrit, s.spellCritDmg)),
            string.format("冷却缩减 %d%%", s.cdr),
            string.format("吸血 %d%% | 反伤 %d", s.leech, s.thorn),
            string.format("回复 %d/秒", s.regen),
        }, "|n")
        Bridge.japi.DzFrameSetText(_statsText, text)
    end

    updateTooltip()
end

---渲染 8 个穿戴槽（仅本机 UI）
local function renderSlots()
    local lp = Bridge.Player.localPlayer()
    local data = Equipment.getPlayerData(lp)
    for i = 1, #EquipConfig.slots do
        local slotKey = EquipConfig.slots[i]
        local cell = _slotCells[slotKey]
        if cell ~= nil then
            local itemId = data ~= nil and data.equipped[slotKey] or nil
            local cfg = itemId ~= nil and EquipConfig.itemById[Equipment.entryId(itemId)] or nil
            if cell.icon ~= nil and cell.icon ~= 0 then
                Bridge.UI.setTexture(cell.icon, cfg ~= nil and cfg.icon or TEX_SLOT)
                Bridge.UI.setAlpha(cell.icon, cfg ~= nil and 255 or 90)
            end
            if cell.name ~= nil and cell.name ~= 0 then
                local star = type(itemId) == "table" and itemId.star or 0
                local base = cfg ~= nil and rarityText(cfg, cfg.name) or Bridge.Util.colorText("888888", "空")
                if star > 0 then
                    base = base .. Bridge.Util.colorText("ffaa44", " [+" .. star .. "星]")
                end
                Bridge.japi.DzFrameSetText(cell.name, base)
            end
        end
    end
end

---渲染背包格（仅本机 UI）
local function renderBag()
    local lp = Bridge.Player.localPlayer()
    local data = Equipment.getPlayerData(lp)
    for i = 1, EquipConfig.bagSize do
        local cell = _bagCells[i]
        if cell ~= nil and cell.icon ~= nil and cell.icon ~= 0 then
            local itemId = data ~= nil and data.bag[i] or nil
            local cfg = itemId ~= nil and EquipConfig.itemById[Equipment.entryId(itemId)] or nil
            Bridge.UI.setTexture(cell.icon, cfg ~= nil and cfg.icon or TEX_SLOT)
            Bridge.UI.setAlpha(cell.icon, cfg ~= nil and 255 or 70)
        end
    end
end

---全量刷新本机面板展示
local function renderAll()
    renderSlots()
    renderBag()
    refreshPanel()
end

---同步底部三种模式按钮文字与互斥状态
syncModeButtons = function()
    if _enhBtnText ~= nil and _enhBtnText ~= 0 then
        Bridge.japi.DzFrameSetText(_enhBtnText, _enhMode
            and Bridge.Util.colorText("ffaa44", "升星:开")
            or Bridge.Util.colorText("ffaa44", "升星:关"))
    end
    if _reforgeBtnText ~= nil and _reforgeBtnText ~= 0 then
        Bridge.japi.DzFrameSetText(_reforgeBtnText, _reforgeMode
            and Bridge.Util.colorText("66ddff", "洗炼:开")
            or Bridge.Util.colorText("66ddff", "洗炼:关"))
    end
    if _sellBtnText ~= nil and _sellBtnText ~= 0 then
        Bridge.japi.DzFrameSetText(_sellBtnText, _sellMode
            and Bridge.Util.colorText("ff4444", "出售:开")
            or Bridge.Util.colorText("ff8866", "出售:关"))
    end
end

---创建一个小型文字按钮
---@param name string 控件名前缀
---@param text string 初始文本
---@param parent any 父控件
---@param ox number 相对偏移X
---@param oy number 相对偏移Y
---@param onClick fun() 点击回调
---@param w number|nil 宽度
---@param h number|nil 高度
---@return any 文本句柄
local function createSmallButton(name, text, parent, ox, oy, onClick, w, h)
    w = w or 0.066
    h = h or 0.022
    local bg = track(Bridge.UI.createBackdrop(name .. "_bg", parent, TEX_BTN, w, h))
    Bridge.UI.setRelPos(bg, Bridge.UI.Anchor.TOP_LEFT, parent, Bridge.UI.Anchor.TOP_LEFT, ox, oy)
    Bridge.UI.setAlpha(bg, 225)
    local txt = track(Bridge.UI.createText(name .. "_txt", bg, text, 0.0086, Bridge.UI.Align.CENTER, w - 0.004, h - 0.004))
    Bridge.UI.setRelPos(txt, Bridge.UI.Anchor.CENTER, bg, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(txt, true)
    local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", name .. "_btn", bg, "", 0)
    if btn ~= nil and btn ~= 0 then
        track(btn)
        Bridge.japi.DzFrameSetSize(btn, w, h)
        if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
            Bridge.japi.DzFrameSetAllPoints(btn, bg)
        else
            Bridge.UI.setRelPos(btn, Bridge.UI.Anchor.CENTER, bg, Bridge.UI.Anchor.CENTER, 0, 0)
        end
        Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, onClick)
        Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
            Bridge.UI.setAlpha(bg, 255)
        end)
        Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
            Bridge.UI.setAlpha(bg, 225)
        end)
    end
    return txt, bg
end

---构建本机装备面板（默认隐藏）
local function buildModal()
    if _modal ~= nil and _modal ~= 0 then
        return
    end
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[EquipUI] 当前环境不支持 DzFrame，装备面板不可用（可使用 -eqw/-equ/-sell 指令）")
        return
    end
    local gameUI = Bridge.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        Bridge.Log.warn("[EquipUI] DzGetGameUI 返回空，跳过装备面板")
        return
    end

    _modal = track(Bridge.UI.createBackdrop("eq_panel_root", gameUI, TEX_PANEL, MODAL_W, MODAL_H))
    Bridge.UI.setAbsPos(_modal, Bridge.UI.Anchor.CENTER, 0.40, 0.365)
    Bridge.UI.setAlpha(_modal, 248)

    local title = track(Bridge.UI.createText("eq_panel_title", _modal,
        Bridge.Util.colorText("ffcc00", "英 雄 装 备"), 0.0145, Bridge.UI.Align.CENTER, 0.320, 0.022))
    Bridge.UI.setRelPos(title, Bridge.UI.Anchor.TOP, _modal, Bridge.UI.Anchor.TOP, 0, -0.008)
    Bridge.UI.setIgnoreTrackEvents(title, true)

    -- 顶部右上角关闭按钮
    do
        local closeBg = track(Bridge.UI.createBackdrop("eq_close_btn_bg", _modal, TEX_BTN, 0.056, 0.020))
        Bridge.UI.setRelPos(closeBg, Bridge.UI.Anchor.TOP_RIGHT, _modal, Bridge.UI.Anchor.TOP_RIGHT, -0.008, -0.006)
        Bridge.UI.setAlpha(closeBg, 225)
        local closeTxt = track(Bridge.UI.createText("eq_close_btn_txt", closeBg,
            Bridge.Util.colorText("ffcc00", "[X] 关闭"), 0.0086, Bridge.UI.Align.CENTER, 0.054, 0.016))
        Bridge.UI.setRelPos(closeTxt, Bridge.UI.Anchor.CENTER, closeBg, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(closeTxt, true)
        local closeBtn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "eq_close_btn_btn", closeBg, "", 0)
        if closeBtn ~= nil and closeBtn ~= 0 then
            track(closeBtn)
            Bridge.japi.DzFrameSetSize(closeBtn, 0.056, 0.020)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(closeBtn, closeBg)
            else
                Bridge.UI.setRelPos(closeBtn, Bridge.UI.Anchor.CENTER, closeBg, Bridge.UI.Anchor.CENTER, 0, 0)
            end
            Bridge.UI.onEvent(closeBtn, Bridge.UI.Event.CLICK, function()
                UiPool.close("equip")
            end)
            Bridge.UI.onEvent(closeBtn, Bridge.UI.Event.ENTER, function()
                Bridge.UI.setAlpha(closeBg, 255)
            end)
            Bridge.UI.onEvent(closeBtn, Bridge.UI.Event.LEAVE, function()
                Bridge.UI.setAlpha(closeBg, 225)
            end)
        end
    end

    _goldText = track(Bridge.UI.createText("eq_panel_gold", _modal, "", 0.0102, Bridge.UI.Align.CENTER, 0.410, 0.016))
    Bridge.UI.setRelPos(_goldText, Bridge.UI.Anchor.TOP, _modal, Bridge.UI.Anchor.TOP, 0, -0.030)
    Bridge.UI.setIgnoreTrackEvents(_goldText, true)

    -- ===== 左侧：英雄头像 + 装备属性 =====
    _portrait = track(Bridge.UI.createBackdrop("eq_panel_portrait", _modal, TEX_SLOT, 0.044, 0.044))
    Bridge.UI.setRelPos(_portrait, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.014, -0.048)
    Bridge.UI.setIgnoreTrackEvents(_portrait, true)

    _heroName = track(Bridge.UI.createText("eq_panel_heroname", _modal, "未选择英雄", 0.0105,
        Bridge.UI.Align.LEFT, 0.095, 0.016))
    Bridge.UI.setRelPos(_heroName, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.064, -0.056)
    Bridge.UI.setIgnoreTrackEvents(_heroName, true)

    _statsText = track(Bridge.UI.createText("eq_panel_stats", _modal, "", 0.0078,
        Bridge.UI.Align.LEFT_TOP, 0.140, 0.150))
    Bridge.UI.setRelPos(_statsText, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.014, -0.096)
    Bridge.UI.setIgnoreTrackEvents(_statsText, true)

    -- ===== 右侧：8 个部位穿戴槽（2 列 × 4 行）=====
    for i = 1, #EquipConfig.slots do
        local slotKey = EquipConfig.slots[i]
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)

        local cell = track(Bridge.UI.createBackdrop("eq_slot_bg_" .. slotKey, _modal, TEX_SLOT, SLOT_W, SLOT_H))
        Bridge.UI.setRelPos(cell, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT,
            0.164 + col * SLOT_STEP_X, -0.050 - row * SLOT_STEP_Y)
        Bridge.UI.setAlpha(cell, 200)

        local icon = track(Bridge.UI.createBackdrop("eq_slot_icon_" .. slotKey, cell, TEX_SLOT, 0.036, 0.036))
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.LEFT, cell, Bridge.UI.Anchor.LEFT, 0.006, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local label = track(Bridge.UI.createText("eq_slot_label_" .. slotKey,
            cell, Bridge.Util.colorText("999999", EquipConfig.slotNames[slotKey]), 0.0070,
            Bridge.UI.Align.LEFT, 0.080, 0.013))
        Bridge.UI.setRelPos(label, Bridge.UI.Anchor.TOP_LEFT, cell, Bridge.UI.Anchor.TOP_LEFT, 0.043, -0.004)
        Bridge.UI.setIgnoreTrackEvents(label, true)

        local nameText = track(Bridge.UI.createText("eq_slot_name_" .. slotKey, cell,
            Bridge.Util.colorText("888888", "空"), 0.0086, Bridge.UI.Align.LEFT, 0.080, 0.015))
        Bridge.UI.setRelPos(nameText, Bridge.UI.Anchor.BOTTOM_LEFT, cell, Bridge.UI.Anchor.BOTTOM_LEFT, 0.043, 0.003)
        Bridge.UI.setIgnoreTrackEvents(nameText, true)

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "eq_slot_btn_" .. slotKey, cell, "", 0)
        if btn ~= nil and btn ~= 0 then
            track(btn)
            Bridge.japi.DzFrameSetSize(btn, SLOT_W, SLOT_H)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, cell)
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
                Bridge.UI.setAlpha(cell, 255)
                updateTooltip()
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                _hovered = nil
                Bridge.UI.setAlpha(cell, 200)
                updateTooltip()
            end)
        end

        _slotCells[slotKey] = { root = cell, icon = icon, label = label, name = nameText, slotKey = slotKey }
    end

    -- ===== 背包区（2 行 × 10 格 = 20 格）=====
    local bagLabel = track(Bridge.UI.createText("eq_bag_label", _modal,
        Bridge.Util.colorText("ffcc00", "背包"), 0.0096, Bridge.UI.Align.LEFT, 0.038, 0.014))
    Bridge.UI.setRelPos(bagLabel, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.014, -0.248)
    Bridge.UI.setIgnoreTrackEvents(bagLabel, true)

    for i = 1, EquipConfig.bagSize do
        local col = (i - 1) % BAG_COLS
        local row = math.floor((i - 1) / BAG_COLS)

        local cell = track(Bridge.UI.createBackdrop("eq_bag_bg_" .. i, _modal, TEX_SLOT, BAG_ICON, BAG_ICON))
        Bridge.UI.setRelPos(cell, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT,
            0.042 + col * BAG_STEP, -0.264 - row * BAG_ROW_STEP)
        Bridge.UI.setAlpha(cell, 190)

        local icon = track(Bridge.UI.createBackdrop("eq_bag_icon_" .. i, cell, TEX_SLOT, BAG_ICON - 0.005, BAG_ICON - 0.005))
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.CENTER, cell, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "eq_bag_btn_" .. i, cell, "", 0)
        if btn ~= nil and btn ~= 0 then
            track(btn)
            Bridge.japi.DzFrameSetSize(btn, BAG_ICON, BAG_ICON)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, cell)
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
                Bridge.UI.setAlpha(cell, 255)
                updateTooltip()
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                _hovered = nil
                Bridge.UI.setAlpha(cell, 190)
                updateTooltip()
            end)
        end

        _bagCells[i] = { root = cell, icon = icon }
    end

    -- ===== 底部：货币栏 + 提示框（左） + 6 个紧凑功能按钮（2×3 右）=====
    _stonesText = track(Bridge.UI.createText("eq_stones", _modal, "", 0.0086,
        Bridge.UI.Align.LEFT, 0.412, 0.014))
    Bridge.UI.setRelPos(_stonesText, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.014, -0.334)
    Bridge.UI.setIgnoreTrackEvents(_stonesText, true)

    local tipBg = track(Bridge.UI.createBackdrop("eq_tip_bg", _modal, TEX_SLOT, 0.270, 0.072))
    Bridge.UI.setRelPos(tipBg, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.014, -0.350)
    Bridge.UI.setAlpha(tipBg, 170)
    Bridge.UI.setIgnoreTrackEvents(tipBg, true)

    _tipTitle = track(Bridge.UI.createText("eq_tip_title", tipBg, "", 0.0090, Bridge.UI.Align.LEFT, 0.260, 0.015))
    Bridge.UI.setRelPos(_tipTitle, Bridge.UI.Anchor.TOP_LEFT, tipBg, Bridge.UI.Anchor.TOP_LEFT, 0.005, -0.004)
    Bridge.UI.setIgnoreTrackEvents(_tipTitle, true)

    _tipBody = track(Bridge.UI.createText("eq_tip_body", tipBg, "", 0.0076, Bridge.UI.Align.LEFT_TOP, 0.260, 0.048))
    Bridge.UI.setRelPos(_tipBody, Bridge.UI.Anchor.TOP_LEFT, tipBg, Bridge.UI.Anchor.TOP_LEFT, 0.005, -0.019)
    Bridge.UI.setIgnoreTrackEvents(_tipBody, true)

    -- 2×3 按钮区（均落在 MODAL_W=0.440 × MODAL_H=0.430 内）
    createSmallButton("eq_wearall_btn", Bridge.Util.colorText("66ff66", "一键穿戴"), _modal, 0.292, -0.350, function()
        UiSync.request("eqWearAll")
    end, 0.066, 0.022)

    _enhBtnText = createSmallButton("eq_enh_btn", Bridge.Util.colorText("ffaa44", "升星:关"), _modal, 0.362, -0.350, function()
        _enhMode = not _enhMode
        if _enhMode then
            _reforgeMode = false
            _sellMode = false
        end
        syncModeButtons()
        updateTooltip()
    end, 0.066, 0.022)

    _reforgeBtnText = createSmallButton("eq_reforge_btn", Bridge.Util.colorText("66ddff", "洗炼:关"), _modal, 0.292, -0.376, function()
        _reforgeMode = not _reforgeMode
        if _reforgeMode then
            _enhMode = false
            _sellMode = false
        end
        syncModeButtons()
        updateTooltip()
    end, 0.066, 0.022)

    _sellBtnText = createSmallButton("eq_sell_btn", Bridge.Util.colorText("ff8866", "出售:关"), _modal, 0.362, -0.376, function()
        _sellMode = not _sellMode
        if _sellMode then
            _enhMode = false
            _reforgeMode = false
        end
        syncModeButtons()
        updateTooltip()
    end, 0.066, 0.022)

    createSmallButton("eq_salvage_btn", Bridge.Util.colorText("f5c451", "熔炼<=蓝"), _modal, 0.292, -0.402, function()
        UiSync.request("eqSalvageAll", "2")
    end, 0.066, 0.022)

    _autoBtnText = createSmallButton("eq_auto_btn", Bridge.Util.colorText("cccccc", "自动熔:关"), _modal, 0.362, -0.402, function()
        _autoSalvageOn = not _autoSalvageOn
        UiSync.request("eqAutoSalvage", _autoSalvageOn and "2" or "0")
        if _autoBtnText ~= nil and _autoBtnText ~= 0 then
            Bridge.japi.DzFrameSetText(_autoBtnText, _autoSalvageOn
                and Bridge.Util.colorText("f5c451", "自动熔:开")
                or Bridge.Util.colorText("cccccc", "自动熔:关"))
        end
    end, 0.066, 0.022)

    -- 已选天赋图标带（左外竖排 2 列；最多 8 个，含等级角标与悬浮提示）
    for ti = 1, 8 do
        local col = (ti - 1) % 2
        local row = math.floor((ti - 1) / 2)
        local icon = track(Bridge.UI.createBackdrop("eq_talent_" .. ti, _modal,
            [[UI\Widgets\Console\Human\human-inventory-slotfiller.blp]], 0.024, 0.024))
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.TOP_RIGHT, _modal, Bridge.UI.Anchor.TOP_LEFT, -(0.004 + col * 0.026), -(0.030 + row * 0.027))
        local tcount = track(Bridge.UI.createText("eq_talent_n_" .. ti, icon, "", 0.0072,
            Bridge.UI.Align.RIGHT, 0.024, 0.010))
        Bridge.UI.setRelPos(tcount, Bridge.UI.Anchor.BOTTOM_RIGHT, icon, Bridge.UI.Anchor.BOTTOM_RIGHT, -0.001, 0.0005)
        Bridge.UI.setIgnoreTrackEvents(tcount, true)
        local tbtn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "eq_talent_btn_" .. ti, icon, "", 0)
        if tbtn ~= nil and tbtn ~= 0 then
            track(tbtn)
            Bridge.japi.DzFrameSetSize(tbtn, 0.024, 0.024)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(tbtn, icon)
            end
            Bridge.UI.onEvent(tbtn, Bridge.UI.Event.ENTER, function()
                _hovered = { kind = "talent", idx = ti }
                updateTooltip()
            end)
            Bridge.UI.onEvent(tbtn, Bridge.UI.Event.LEAVE, function()
                if _hovered ~= nil and _hovered.kind == "talent" and _hovered.idx == ti then
                    _hovered = nil
                    updateTooltip()
                end
            end)
        end
        _talentBand[ti] = { icon = icon, count = tcount, def = nil, countVal = 0 }
    end

    Bridge.UI.setVisible(_modal, false)
    UiPool.register("equip", _modal, { layer = 2, group = "drawer", visible = false })
    renderAll()

    -- 定时刷新金币/属性（打开期间）
    Bridge.Timer.every(0.15, function()
        if UiPool.isVisible("equip") then
            refreshPanel()
            renderSlots()
            renderBag()
            -- 货币 + 自动熔炼状态
            if _stonesText ~= nil and _stonesText ~= 0 then
                Bridge.japi.DzFrameSetText(_stonesText,
                    UiKit.Color("gold", "强化石 " .. UiKit.FormatNumber(Equipment.getForgeStones()))
                    .. "  " .. UiKit.Color("textSub", "洗炼石 " .. Equipment.getRerollStones())
                    .. "  " .. UiKit.Color("textSub", "（熔炼得强化石 / 哥布林掉洗炼石）"))
            end
            local autoR = require("modules.defense").state.autoSalvageRarity or 0
            local shown = autoR > 0
            _autoSalvageOn = shown
            if _autoBtnText ~= nil and _autoBtnText ~= 0 then
                Bridge.japi.DzFrameSetText(_autoBtnText, shown
                    and Bridge.Util.colorText("f5c451", "自动熔:开")
                    or Bridge.Util.colorText("cccccc", "自动熔:关"))
            end
            renderTalentBand()
        end
    end)
end

---渲染已选天赋图标带（本机；数据 Defense.state.heroTalentList[pid] = { {id, count}... }）
renderTalentBand = function()
    local lp = Bridge.Player.localPlayer()
    local pid = lp ~= nil and Bridge.Player.idOf(lp) or -1
    local Defense = require "modules.defense"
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
                    Bridge.japi.DzFrameSetText(slot.count, Bridge.Util.colorText("f5c451", tostring(slot.countVal)))
                end
                Bridge.UI.setVisible(slot.icon, true)
            end
        end
    end
    for i = shown + 1, 8 do
        if _talentBand[i] ~= nil then
            _talentBand[i].def = nil
            _talentBand[i].countVal = 0
            Bridge.UI.setVisible(_talentBand[i].icon, false)
        end
    end
end

---本机打开/关闭装备面板
function EquipUI.toggleModal()
    buildModal()
    if _modal == nil or _modal == 0 then
        return
    end
    if UiPool.toggle("equip") then
        refreshPanel()
        renderAll()
        renderTalentBand()
    end
end

---初始化装备面板
function EquipUI.init()
    if _inited then
        return
    end
    _inited = true
    buildModal()
    Bridge.Log.info("[EquipUI] 装备面板初始化完成")
end

return EquipUI
