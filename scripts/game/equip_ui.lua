---装备面板 UI 模块（传奇/WoW 式纸娃娃面板）
---左侧展示英雄头像与装备聚合属性，右侧为 8 个部位穿戴槽，下方为 20 格背包（2×10）
---所有点击/悬停均为本机 UI 行为：穿戴/卸下/出售/一键穿戴通过 Core.Sync 广播后在同步回调中执行

local Core = require "core.init"
local Config = require "game.config"
local EquipConfig = require "game.equip_config"
local Equipment = require "game.equipment"
local Defense = require "game.defense"

---@class GameEquipUI
local EquipUI = {}

local MODAL_W = 0.430
local MODAL_H = 0.420
local SLOT_W = 0.126
local SLOT_H = 0.052
local SLOT_STEP_X = 0.130
local SLOT_STEP_Y = 0.056
local BAG_COLS = 10
local BAG_ICON = 0.032
local BAG_STEP = 0.036
local BAG_ROW_STEP = 0.036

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
local _sellBtnText = nil

---@type table<string, { root:any, icon:any, label:any, name:any, slotKey:string }>
local _slotCells = {}
---@type table<integer, { root:any, icon:any }>
local _bagCells = {}

local _isOpen = false
local _sellMode = false
local _enhMode = false
---@type table|nil 本机悬停状态 { kind="slot"|"bag", key/idx } 仅用于本机提示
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
    return Core.Util.colorText(rarity.color, text)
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
    local lp = Core.jass.GetLocalPlayer()
    local data = Equipment.getPlayerData(lp)
    local title, body

    if _hovered == nil or data == nil then
        title, body = Core.Util.colorText("ffcc00", "装备提示"),
            "悬停装备图标查看属性详情。|n点击背包装备穿戴（一键穿戴可全部穿上），点击已穿戴部位卸下。"
    elseif _hovered.kind == "slot" then
        local slotKey = _hovered.key
        local itemId = data.equipped[slotKey]
        local slotName = EquipConfig.slotNames[slotKey] or slotKey
        if _enhMode then
            local enh = Equipment.getEnhLevel(lp, slotKey)
            local cost = Equipment.getEnhCost(enh)
            title = Core.Util.colorText("ffaa44", "[" .. slotName .. "] 强化 " .. enh .. " → " .. (enh + 1) .. " 星")
            body = "强化模式：点击该部位花费 " .. cost .. " 金币强化|n该部位当前装备全属性 +6%。"
        elseif itemId ~= nil then
            title, body = Equipment.buildTooltip(itemId, "|cff66ddff点击卸下到背包（强化模式可强化）|r")
        else
            title, body = Core.Util.colorText("aaaaaa", slotName),
                "空置部位。|n点击下方背包中的对应装备即可穿戴。"
        end
    else -- bag
        local itemId = data.bag[_hovered.idx]
        if itemId ~= nil then
            if _sellMode then
                local cfg = EquipConfig.itemById[itemId]
                local gold = cfg ~= nil and math.floor(cfg.price * EquipConfig.sellRatio) or 0
                title, body = Equipment.buildTooltip(itemId, "|cffff6666出售模式：点击出售 +" .. gold .. " 金币|r")
            else
                local cfg = EquipConfig.itemById[itemId]
                local target = cfg ~= nil and bagTargetText(data, cfg) or ""
                title, body = Equipment.buildTooltip(itemId, "|cff66ddff点击穿戴到 [" .. target .. "]|r")
            end
        else
            title, body = Core.Util.colorText("aaaaaa", "空背包格"), "通过商店购买或击杀怪物掉落获得装备。"
        end
    end

    Core.japi.DzFrameSetText(_tipTitle, title)
    Core.japi.DzFrameSetText(_tipBody, body)
end

---刷新面板顶部资源行与左侧属性区（仅本机 UI）
local function refreshPanel()
    if _modal == nil or _modal == 0 or not _isOpen then
        return
    end
    local lp = Core.jass.GetLocalPlayer()
    local data = Equipment.getPlayerData(lp)

    local gold = lp ~= nil and Core.Player.getGold(lp) or 0
    local score = Equipment.getScore(lp)
    local bagCount = data ~= nil and #data.bag or 0
    if _goldText ~= nil and _goldText ~= 0 then
        Core.japi.DzFrameSetText(_goldText, Core.Util.colorText("ffdd44", string.format(
            "金币 %d    背包 %d/%d    战力 %d", gold, bagCount, EquipConfig.bagSize, score)))
    end

    -- 英雄头像与名字
    local hero = lp ~= nil and data ~= nil and data.hero or nil
    local heroId = hero ~= nil and Core.Util.id2s(Core.jass.GetUnitTypeId(hero)) or nil
    local option = heroId ~= nil and getHeroOptionById(heroId) or nil
    if _portrait ~= nil and _portrait ~= 0 then
        Core.UI.setTexture(_portrait, option ~= nil and option.icon or TEX_SLOT)
    end
    if _heroName ~= nil and _heroName ~= 0 then
        Core.japi.DzFrameSetText(_heroName, option ~= nil and option.name or "未选择英雄")
    end

    -- 装备聚合属性
    if _statsText ~= nil and _statsText ~= 0 then
        local s = Equipment.getStats(lp)
        local text = table.concat({
            Core.Util.colorText("ffaa44", string.format("战力 %d", score)),
            string.format("攻击 +%d | 护甲 +%d", s.dmg, s.armor),
            string.format("生命 +%d | 移速 +%d", s.hp, s.spd),
            string.format("力量 +%d | 敏捷 +%d | 智力 +%d", s.str, s.agi, s.int),
            Core.Util.colorText("ff8866", string.format("物暴 %d%%(+%d%%)", s.crit, s.critDmg)),
            Core.Util.colorText("66ccff", string.format("法暴 %d%%(+%d%%)", s.spellCrit, s.spellCritDmg)),
            string.format("冷却缩减 %d%%", s.cdr),
            string.format("吸血 %d%% | 反伤 %d", s.leech, s.thorn),
            string.format("回复 %d/秒", s.regen),
        }, "|n")
        Core.japi.DzFrameSetText(_statsText, text)
    end

    updateTooltip()
end

---渲染 8 个穿戴槽（仅本机 UI）
local function renderSlots()
    local lp = Core.jass.GetLocalPlayer()
    local data = Equipment.getPlayerData(lp)
    for i = 1, #EquipConfig.slots do
        local slotKey = EquipConfig.slots[i]
        local cell = _slotCells[slotKey]
        if cell ~= nil then
            local itemId = data ~= nil and data.equipped[slotKey] or nil
            local cfg = itemId ~= nil and EquipConfig.itemById[itemId] or nil
            if cell.icon ~= nil and cell.icon ~= 0 then
                Core.UI.setTexture(cell.icon, cfg ~= nil and cfg.icon or TEX_SLOT)
                Core.UI.setAlpha(cell.icon, cfg ~= nil and 255 or 90)
            end
            if cell.name ~= nil and cell.name ~= 0 then
                local enh = lp ~= nil and Equipment.getEnhLevel(lp, slotKey) or 0
                local base = cfg ~= nil and rarityText(cfg, cfg.name) or Core.Util.colorText("888888", "空")
                if enh > 0 then
                    base = base .. Core.Util.colorText("ffaa44", "+" .. enh .. "星")
                end
                Core.japi.DzFrameSetText(cell.name, base)
            end
        end
    end
end

---渲染背包格（仅本机 UI）
local function renderBag()
    local lp = Core.jass.GetLocalPlayer()
    local data = Equipment.getPlayerData(lp)
    for i = 1, EquipConfig.bagSize do
        local cell = _bagCells[i]
        if cell ~= nil and cell.icon ~= nil and cell.icon ~= 0 then
            local itemId = data ~= nil and data.bag[i] or nil
            local cfg = itemId ~= nil and EquipConfig.itemById[itemId] or nil
            Core.UI.setTexture(cell.icon, cfg ~= nil and cfg.icon or TEX_SLOT)
            Core.UI.setAlpha(cell.icon, cfg ~= nil and 255 or 70)
        end
    end
end

---全量刷新本机面板展示
local function renderAll()
    renderSlots()
    renderBag()
    refreshPanel()
end

---创建一个小型文字按钮
---@param name string 控件名前缀
---@param text string 初始文本
---@param parent any 父控件
---@param ox number 相对偏移X
---@param oy number 相对偏移Y
---@param onClick fun() 点击回调
---@return any 文本句柄
local function createSmallButton(name, text, parent, ox, oy, onClick)
    local bg = track(Core.UI.createBackdrop(name .. "_bg", parent, TEX_BTN, 0.104, 0.024))
    Core.UI.setRelPos(bg, Core.UI.Anchor.TOP_LEFT, parent, Core.UI.Anchor.TOP_LEFT, ox, oy)
    Core.UI.setAlpha(bg, 225)
    local txt = track(Core.UI.createText(name .. "_txt", bg, text, 0.0092, Core.UI.Align.CENTER, 0.100, 0.020))
    Core.UI.setRelPos(txt, Core.UI.Anchor.CENTER, bg, Core.UI.Anchor.CENTER, 0, 0)
    local btn = Core.japi.DzCreateFrameByTagName("BUTTON", name .. "_btn", bg, "", 0)
    if btn ~= nil and btn ~= 0 then
        track(btn)
        Core.japi.DzFrameSetSize(btn, 0.104, 0.024)
        if type(Core.japi.DzFrameSetAllPoints) == "function" then
            Core.japi.DzFrameSetAllPoints(btn, bg)
        end
        Core.UI.onEvent(btn, Core.UI.Event.CLICK, onClick)
    end
    return txt
end

---构建本机装备面板（默认隐藏）
local function buildModal()
    if not Core.UI.isAvailable() then
        Core.Log.warn("[EquipUI] 当前环境不支持 DzFrame，装备面板不可用（可使用 -eqw/-equ/-sell 指令）")
        return
    end
    local gameUI = Core.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        Core.Log.warn("[EquipUI] DzGetGameUI 返回空，跳过装备面板")
        return
    end

    _modal = track(Core.UI.createBackdrop("eq_panel_root", gameUI, TEX_PANEL, MODAL_W, MODAL_H))
    Core.UI.setAbsPos(_modal, Core.UI.Anchor.CENTER, 0.40, 0.315)
    Core.UI.setAlpha(_modal, 248)

    local title = track(Core.UI.createText("eq_panel_title", _modal,
        Core.Util.colorText("ffcc00", "英 雄 装 备"), 0.0145, Core.UI.Align.CENTER, 0.360, 0.022))
    Core.UI.setRelPos(title, Core.UI.Anchor.TOP, _modal, Core.UI.Anchor.TOP, 0, -0.008)

    _goldText = track(Core.UI.createText("eq_panel_gold", _modal, "", 0.0105, Core.UI.Align.CENTER, 0.400, 0.016))
    Core.UI.setRelPos(_goldText, Core.UI.Anchor.TOP, _modal, Core.UI.Anchor.TOP, 0, -0.030)

    -- ===== 左侧：英雄头像 + 装备属性 =====
    _portrait = track(Core.UI.createBackdrop("eq_panel_portrait", _modal, TEX_SLOT, 0.044, 0.044))
    Core.UI.setRelPos(_portrait, Core.UI.Anchor.TOP_LEFT, _modal, Core.UI.Anchor.TOP_LEFT, 0.014, -0.048)

    _heroName = track(Core.UI.createText("eq_panel_heroname", _modal, "未选择英雄", 0.0105,
        Core.UI.Align.LEFT, 0.105, 0.016))
    Core.UI.setRelPos(_heroName, Core.UI.Anchor.TOP_LEFT, _modal, Core.UI.Anchor.TOP_LEFT, 0.064, -0.056)

    _statsText = track(Core.UI.createText("eq_panel_stats", _modal, "", 0.0078,
        Core.UI.Align.LEFT_TOP, 0.140, 0.190))
    Core.UI.setRelPos(_statsText, Core.UI.Anchor.TOP_LEFT, _modal, Core.UI.Anchor.TOP_LEFT, 0.014, -0.098)

    -- ===== 右侧：8 个部位穿戴槽（2 列 × 4 行）=====
    for i = 1, #EquipConfig.slots do
        local slotKey = EquipConfig.slots[i]
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)

        local cell = track(Core.UI.createBackdrop("eq_slot_bg_" .. slotKey, _modal, TEX_SLOT, SLOT_W, SLOT_H))
        Core.UI.setRelPos(cell, Core.UI.Anchor.TOP_LEFT, _modal, Core.UI.Anchor.TOP_LEFT,
            0.162 + col * SLOT_STEP_X, -0.050 - row * SLOT_STEP_Y)
        Core.UI.setAlpha(cell, 200)

        local icon = track(Core.UI.createBackdrop("eq_slot_icon_" .. slotKey, cell, TEX_SLOT, 0.036, 0.036))
        Core.UI.setRelPos(icon, Core.UI.Anchor.LEFT, cell, Core.UI.Anchor.LEFT, 0.006, 0)

        local label = track(Core.UI.createText("eq_slot_label_" .. slotKey,
            cell, Core.Util.colorText("999999", EquipConfig.slotNames[slotKey]), 0.0070,
            Core.UI.Align.LEFT, 0.082, 0.013))
        Core.UI.setRelPos(label, Core.UI.Anchor.TOP_LEFT, cell, Core.UI.Anchor.TOP_LEFT, 0.043, -0.004)

        local nameText = track(Core.UI.createText("eq_slot_name_" .. slotKey, cell,
            Core.Util.colorText("888888", "空"), 0.0086, Core.UI.Align.LEFT, 0.082, 0.015))
        Core.UI.setRelPos(nameText, Core.UI.Anchor.BOTTOM_LEFT, cell, Core.UI.Anchor.BOTTOM_LEFT, 0.043, 0.003)

        local btn = Core.japi.DzCreateFrameByTagName("BUTTON", "eq_slot_btn_" .. slotKey, cell, "", 0)
        if btn ~= nil and btn ~= 0 then
            track(btn)
            Core.japi.DzFrameSetSize(btn, SLOT_W, SLOT_H)
            if type(Core.japi.DzFrameSetAllPoints) == "function" then
                Core.japi.DzFrameSetAllPoints(btn, cell)
            end
            Core.UI.onEvent(btn, Core.UI.Event.CLICK, function()
                if _enhMode then
                    Core.Sync.send("eqEnhance", slotKey)
                else
                    Core.Sync.send("eqUnwear", slotKey)
                end
            end)
            Core.UI.onEvent(btn, Core.UI.Event.ENTER, function()
                _hovered = { kind = "slot", key = slotKey }
                Core.UI.setAlpha(cell, 255)
                updateTooltip()
            end)
            Core.UI.onEvent(btn, Core.UI.Event.LEAVE, function()
                _hovered = nil
                Core.UI.setAlpha(cell, 200)
                updateTooltip()
            end)
        end

        _slotCells[slotKey] = { root = cell, icon = icon, label = label, name = nameText, slotKey = slotKey }
    end

    -- ===== 背包区（2 行 × 10 格 = 20 格）=====
    local bagLabel = track(Core.UI.createText("eq_bag_label", _modal,
        Core.Util.colorText("ffcc00", "背包"), 0.0098, Core.UI.Align.LEFT, 0.038, 0.014))
    Core.UI.setRelPos(bagLabel, Core.UI.Anchor.TOP_LEFT, _modal, Core.UI.Anchor.TOP_LEFT, 0.014, -0.276)

    for i = 1, EquipConfig.bagSize do
        local col = (i - 1) % BAG_COLS
        local row = math.floor((i - 1) / BAG_COLS)

        local cell = track(Core.UI.createBackdrop("eq_bag_bg_" .. i, _modal, TEX_SLOT, BAG_ICON, BAG_ICON))
        Core.UI.setRelPos(cell, Core.UI.Anchor.TOP_LEFT, _modal, Core.UI.Anchor.TOP_LEFT,
            0.020 + col * BAG_STEP, -0.270 - row * BAG_ROW_STEP)
        Core.UI.setAlpha(cell, 190)

        local icon = track(Core.UI.createBackdrop("eq_bag_icon_" .. i, cell, TEX_SLOT, BAG_ICON - 0.005, BAG_ICON - 0.005))
        Core.UI.setRelPos(icon, Core.UI.Anchor.CENTER, cell, Core.UI.Anchor.CENTER, 0, 0)

        local btn = Core.japi.DzCreateFrameByTagName("BUTTON", "eq_bag_btn_" .. i, cell, "", 0)
        if btn ~= nil and btn ~= 0 then
            track(btn)
            Core.japi.DzFrameSetSize(btn, BAG_ICON, BAG_ICON)
            if type(Core.japi.DzFrameSetAllPoints) == "function" then
                Core.japi.DzFrameSetAllPoints(btn, cell)
            end
            Core.UI.onEvent(btn, Core.UI.Event.CLICK, function()
                if _sellMode then
                    Core.Sync.send("eqSell", tostring(i))
                else
                    Core.Sync.send("eqWear", tostring(i))
                end
            end)
            Core.UI.onEvent(btn, Core.UI.Event.ENTER, function()
                _hovered = { kind = "bag", idx = i }
                Core.UI.setAlpha(cell, 255)
                updateTooltip()
            end)
            Core.UI.onEvent(btn, Core.UI.Event.LEAVE, function()
                _hovered = nil
                Core.UI.setAlpha(cell, 190)
                updateTooltip()
            end)
        end

        _bagCells[i] = { root = cell, icon = icon }
    end

    -- ===== 底部：提示框 + 一键穿戴/出售/关闭按钮 =====
    local tipBg = track(Core.UI.createBackdrop("eq_tip_bg", _modal, TEX_SLOT, 0.282, 0.070))
    Core.UI.setRelPos(tipBg, Core.UI.Anchor.TOP_LEFT, _modal, Core.UI.Anchor.TOP_LEFT, 0.014, -0.352)
    Core.UI.setAlpha(tipBg, 170)

    _tipTitle = track(Core.UI.createText("eq_tip_title", tipBg, "", 0.0090, Core.UI.Align.LEFT, 0.272, 0.015))
    Core.UI.setRelPos(_tipTitle, Core.UI.Anchor.TOP_LEFT, tipBg, Core.UI.Anchor.TOP_LEFT, 0.005, -0.004)

    _tipBody = track(Core.UI.createText("eq_tip_body", tipBg, "", 0.0076, Core.UI.Align.LEFT_TOP, 0.272, 0.046))
    Core.UI.setRelPos(_tipBody, Core.UI.Anchor.TOP_LEFT, tipBg, Core.UI.Anchor.TOP_LEFT, 0.005, -0.019)

    createSmallButton("eq_wearall_btn", Core.Util.colorText("66ff66", "一键穿戴"), _modal, 0.302, -0.352, function()
        Core.Sync.send("eqWearAll")
    end)

    local enhBtnText = createSmallButton("eq_enh_btn", Core.Util.colorText("ffaa44", "强化模式：关"), _modal, 0.302, -0.379, function()
        _enhMode = not _enhMode
        if enhBtnText ~= nil and enhBtnText ~= 0 then
            Core.japi.DzFrameSetText(enhBtnText, _enhMode
                and Core.Util.colorText("ffaa44", "强化模式：开")
                or Core.Util.colorText("ffaa44", "强化模式：关"))
        end
        updateTooltip()
    end)

    _sellBtnText = createSmallButton("eq_sell_btn", Core.Util.colorText("ff8866", "出售模式：关"), _modal, 0.302, -0.406, function()
        _sellMode = not _sellMode
        if _sellBtnText ~= nil and _sellBtnText ~= 0 then
            Core.japi.DzFrameSetText(_sellBtnText, _sellMode
                and Core.Util.colorText("ff4444", "出售模式：开")
                or Core.Util.colorText("ff8866", "出售模式：关"))
        end
        updateTooltip()
    end)

    createSmallButton("eq_close_btn", Core.Util.colorText("ffcc00", "关闭装备 [EQ]"), _modal, 0.302, -0.433, function()
        _isOpen = false
        Core.UI.setVisible(_modal, false)
    end)

    Core.UI.setVisible(_modal, false)
    renderAll()

    -- 定时刷新金币/属性（打开期间）
    Core.Timer.every(0.15, function()
        if _isOpen then
            refreshPanel()
            renderSlots()
            renderBag()
        end
    end)
end

---本机打开/关闭装备面板
function EquipUI.toggleModal()
    if _modal == nil or _modal == 0 then
        Core.Player.msg(Core.jass.GetLocalPlayer(),
            Core.Util.colorText("ffcc00", "当前环境无法打开装备面板，请使用指令：-eqw 背包号 穿戴 / -equ 部位 卸下。"), 5)
        return
    end
    _isOpen = not _isOpen
    Core.UI.setVisible(_modal, _isOpen)
    if _isOpen then
        _sellMode = false
        _enhMode = false
        if _sellBtnText ~= nil and _sellBtnText ~= 0 then
            Core.japi.DzFrameSetText(_sellBtnText, Core.Util.colorText("ff8866", "出售模式：关"))
        end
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
    Core.Log.info("[EquipUI] 装备面板初始化完成")
end

return EquipUI
