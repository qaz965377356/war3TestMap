---装备商店模块
---在基地旁创建商店建筑，并提供本地商店面板与同步金币购买逻辑
---商品 = 原生物品（药水） + 装备系统上架装备（购买后进入背包，经装备面板穿戴）
---UI 点击只发送 Sync 指令，扣金币与发装备全部在同步回调中执行

local Core = require "core.init"
local Config = require "game.config"
local Defense = require "game.defense"
local Hero = require "game.hero"
local Equipment = require "game.equipment"
local UIStyle = require "game.ui_style"

---@class GameShop
local Shop = {}

-- 行尺寸/透明度/配色统一引用 ui_style.lua 样式规范

---@type table[] 本地商店界面句柄
local _frames = {}
local _modal = nil
local _goldText = nil
local _isOpen = false
local _eqShopOpen = false
---@type any|nil 装备网格商城面板句柄
local _eqShopModal = nil
local _inited = false

---获取商店商品列表（仅原生物品药水；装备在独立的「装备商城」网格面板购买）
---@return table[]
local function getItems()
    local list = {}
    for i = 1, #Config.shop.items do
        list[#list + 1] = Config.shop.items[i]
    end
    return list
end

---按物品ID查找商品配置
---@param itemId string
---@return table|nil
local function findItem(itemId)
    local items = getItems()
    for i = 1, #items do
        if items[i].id == itemId then
            return items[i]
        end
    end
    return nil
end

---登记本地面板句柄
---@param frame any
---@return any
local function track(frame)
    if frame ~= nil and frame ~= 0 then
        _frames[#_frames + 1] = frame
    end
    return frame
end

---创建基地旁的商店建筑
local function createShopBuilding()
    local owner = Core.Player.get(0)
    local shop = Core.Unit.create(owner, Config.shop.typeId, Config.shop.x, Config.shop.y, 270)
    if shop == nil then
        Core.Log.warn("[Shop] 商店建筑创建失败:", Config.shop.typeId)
        return
    end
    Core.jass.SetUnitInvulnerable(shop, true)
    Core.Log.info("[Shop] 商店建筑已创建于", Config.shop.x, Config.shop.y)
end

---刷新商店面板金币显示（仅本机 UI）
function Shop.refreshGold()
    if not _isOpen or _goldText == nil or _goldText == 0 then
        return
    end
    local lp = Core.jass.GetLocalPlayer()
    local gold = 0
    if lp ~= nil then
        gold = Core.Player.getGold(lp)
    end
    Core.japi.DzFrameSetText(_goldText, Core.Util.colorText("ffdd44", string.format("当前金币：%d", gold)))
end

---构建本地商店面板（默认隐藏；高度按商品行数动态计算）
local function buildModal()
    if not Core.UI.isAvailable() then
        Core.Log.warn("[Shop] 当前环境不支持 DzFrame，商店仅支持 -buy 聊天购买")
        return
    end
    local gameUI = Core.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        Core.Log.warn("[Shop] DzGetGameUI 返回空，跳过商店面板")
        return
    end

    local items = getItems() -- 药水
    local modalH = UIStyle.HEADER_H + #items * UIStyle.ROW_STEP + UIStyle.FOOTER_H

    _modal = track(Core.UI.createBackdrop(
        "def_shop_modal",
        gameUI,
        UIStyle.PANEL_TEX,
        0.400,
        modalH
    ))
    Core.UI.setAbsPos(_modal, Core.UI.Anchor.CENTER, 0.40, UIStyle.PANEL_CENTER_Y)
    Core.UI.setAlpha(_modal, UIStyle.PANEL_ALPHA)

    local title = track(Core.UI.createText(
        "def_shop_title",
        _modal,
        Core.Util.colorText(UIStyle.COLOR_TITLE, "补给商店（药水）"),
        UIStyle.FONT_TITLE,
        Core.UI.Align.CENTER,
        0.380,
        0.020
    ))
    Core.UI.setRelPos(title, Core.UI.Anchor.TOP, _modal, Core.UI.Anchor.TOP, 0, -0.007)

    -- 标题分隔线
    local divider = track(Core.UI.createBackdrop(
        "def_shop_divider", _modal, UIStyle.DIVIDER_TEX, 0.372, 0.002))
    Core.UI.setRelPos(divider, Core.UI.Anchor.TOP, _modal, Core.UI.Anchor.TOP, 0, -0.031)
    Core.UI.setAlpha(divider, UIStyle.DIVIDER_ALPHA)

    _goldText = track(Core.UI.createText(
        "def_shop_gold", _modal, "",
        UIStyle.FONT_SUB, Core.UI.Align.CENTER, 0.360, 0.016))
    Core.UI.setRelPos(_goldText, Core.UI.Anchor.TOP, _modal, Core.UI.Anchor.TOP, 0, -0.036)

    for i = 1, #items do
        local item = items[i]
        local rowBg = track(Core.UI.createBackdrop(
            "def_shop_row_" .. i, _modal, UIStyle.ROW_TEX,
            UIStyle.ROW_W, UIStyle.ROW_H))
        Core.UI.setRelPos(rowBg, Core.UI.Anchor.TOP_LEFT, _modal, Core.UI.Anchor.TOP_LEFT,
            0.020, UIStyle.ROW_START_Y - (i - 1) * UIStyle.ROW_STEP)
        Core.UI.setAlpha(rowBg, UIStyle.ROW_ALPHA)

        local icon = track(Core.UI.createBackdrop(
            "def_shop_icon_" .. i, rowBg, item.icon,
            UIStyle.ICON_SIZE, UIStyle.ICON_SIZE))
        Core.UI.setRelPos(icon, Core.UI.Anchor.LEFT, rowBg, Core.UI.Anchor.LEFT, 0.005, 0)

        local name = track(Core.UI.createText(
            "def_shop_name_" .. i,
            rowBg,
            Core.Util.colorText(UIStyle.COLOR_TEXT, item.name),
            UIStyle.FONT_SUB,
            Core.UI.Align.LEFT,
            0.120,
            0.014
        ))
        Core.UI.setRelPos(name, Core.UI.Anchor.TOP_LEFT, rowBg, Core.UI.Anchor.TOP_LEFT, 0.034, -0.002)

        local desc = track(Core.UI.createText(
            "def_shop_desc_" .. i,
            rowBg,
            Core.Util.colorText(UIStyle.COLOR_DESC, item.desc),
            UIStyle.FONT_DESC,
            Core.UI.Align.LEFT,
            0.220,
            0.013
        ))
        Core.UI.setRelPos(desc, Core.UI.Anchor.BOTTOM_LEFT, rowBg, Core.UI.Anchor.BOTTOM_LEFT, 0.034, 0.002)

        local price = track(Core.UI.createText(
            "def_shop_price_" .. i,
            rowBg,
            Core.Util.colorText(UIStyle.COLOR_GOLD, string.format("%d G", item.price)),
            UIStyle.FONT_PRICE,
            Core.UI.Align.RIGHT,
            0.052,
            0.016
        ))
        Core.UI.setRelPos(price, Core.UI.Anchor.RIGHT, rowBg, Core.UI.Anchor.RIGHT, -0.006, 0)

        local btn = Core.japi.DzCreateFrameByTagName("BUTTON", "def_shop_btn_" .. i, rowBg, "", 0)
        if btn ~= nil and btn ~= 0 then
            track(btn)
            Core.japi.DzFrameSetSize(btn, ROW_W, ROW_H)
            if type(Core.japi.DzFrameSetAllPoints) == "function" then
                Core.japi.DzFrameSetAllPoints(btn, rowBg)
            else
                Core.UI.setRelPos(btn, Core.UI.Anchor.CENTER, rowBg, Core.UI.Anchor.CENTER, 0, 0)
            end
            Core.UI.onEvent(btn, Core.UI.Event.CLICK, function()
                Core.Sync.send("buyItem", item.id)
            end)
            Core.UI.onEvent(btn, Core.UI.Event.ENTER, function()
                Core.UI.setAlpha(rowBg, UIStyle.ROW_HOVER)
            end)
            Core.UI.onEvent(btn, Core.UI.Event.LEAVE, function()
                Core.UI.setAlpha(rowBg, UIStyle.ROW_ALPHA)
            end)
        end
    end

    -- 底部关闭按钮（统一规格）
    local closeBg = track(Core.UI.createBackdrop(
        "def_shop_close_bg", _modal, UIStyle.ROW_TEX,
        UIStyle.CLOSE_W + 0.030, UIStyle.CLOSE_H))
    Core.UI.setRelPos(closeBg, Core.UI.Anchor.BOTTOM, _modal, Core.UI.Anchor.BOTTOM, 0, 0.009)
    Core.UI.setAlpha(closeBg, 235)

    local closeTxt = track(Core.UI.createText(
        "def_shop_close_txt",
        closeBg,
        Core.Util.colorText(UIStyle.COLOR_TITLE, "关闭商店"),
        UIStyle.FONT_SUB,
        Core.UI.Align.CENTER,
        UIStyle.CLOSE_W + 0.026,
        0.024
    ))
    Core.UI.setRelPos(closeTxt, Core.UI.Anchor.CENTER, closeBg, Core.UI.Anchor.CENTER, 0, 0)

    local closeBtn = Core.japi.DzCreateFrameByTagName("BUTTON", "def_shop_close_btn", closeBg, "", 0)
    if closeBtn ~= nil and closeBtn ~= 0 then
        track(closeBtn)
        Core.japi.DzFrameSetSize(closeBtn, UIStyle.CLOSE_W + 0.030, UIStyle.CLOSE_H)
        if type(Core.japi.DzFrameSetAllPoints) == "function" then
            Core.japi.DzFrameSetAllPoints(closeBtn, closeBg)
        else
            Core.UI.setRelPos(closeBtn, Core.UI.Anchor.CENTER, closeBg, Core.UI.Anchor.CENTER, 0, 0)
        end
        Core.UI.onEvent(closeBtn, Core.UI.Event.CLICK, function()
            _isOpen = false
            Core.UI.setVisible(_modal, false)
        end)
    end

    Core.UI.setVisible(_modal, false)
end

---本机打开/关闭商店面板
function Shop.toggleModal()
    if _modal == nil or _modal == 0 then
        Core.Player.msg(Core.jass.GetLocalPlayer(), Core.Util.colorText("ffcc00", "当前环境无法打开商店面板，请输入 -shop 查看商品。"), 4)
        return
    end
    _isOpen = not _isOpen
    Core.UI.setVisible(_modal, _isOpen)
    if _isOpen then
        Shop.refreshGold()
    end
end

---同步购买处理：装备走装备系统入包，原生物品照常发放
---@param p player
---@param itemId string
local function handleBuy(p, itemId)
    if p == nil or Defense.state.isGameOver then
        return
    end
    itemId = tostring(itemId or "")

    -- 装备类商品（eq: 前缀）
    if string.sub(itemId, 1, 3) == "eq:" then
        Equipment.buyFromShop(p, string.sub(itemId, 4))
        return
    end

    local itemCfg = findItem(itemId)
    if itemCfg == nil then
        return
    end

    local hero = Hero.get(p)
    if not Core.Unit.isAlive(hero) then
        Core.Player.msg(p, Core.Util.colorText("ff6666", "英雄存活时才能购买物品！"), 4)
        return
    end

    if not Core.Player.spendGold(p, itemCfg.price) then
        Core.Player.msg(p, Core.Util.colorText("ff6666", string.format("金币不足（需要 %d 金币）。", itemCfg.price)), 4)
        return
    end

    local item = Core.jass.UnitAddItemById(hero, Core.Util.s2id(itemCfg.id))
    if item == nil then
        Core.Player.addGold(p, itemCfg.price)
        Core.Player.msg(p, Core.Util.colorText("ff6666", "购买失败，已退还金币。"), 4)
        return
    end

    local hx, hy = Core.Unit.getXY(hero)
    Core.Effect.floatText("-" .. itemCfg.price .. "G", hx, hy, { r = 255, g = 200, b = 60 })
    Core.Player.msg(
        p,
        Core.Util.colorText("66ff66", string.format("购买 %s 成功（-%d 金币），物品已发放（背包满时掉在英雄脚下）。", itemCfg.name, itemCfg.price)),
        4
    )
end

---输出商店商品列表到聊天区
---@param p player
local function sendShopList(p)
    if p == nil then
        return
    end
    local items = getItems()
    Core.Player.msg(p, Core.Util.colorText("ffcc00", "=== 补给商店（药水）==="), 12)
    for i = 1, #items do
        local item = items[i]
        Core.Player.msg(p, string.format("%d. %s（%d 金币）- %s", i, item.name, item.price, item.desc), 12)
    end
    Core.Player.msg(p, Core.Util.colorText("cccccc", "输入 -buy 编号 购买，或点左侧「补给商店」；装备请在左侧「装备商城」购买（-eq 穿戴）。"), 12)
end

---构建装备网格商城（独立面板：4 列卡片，点卡片购买，不与药水商店混排）
local function buildEquipShopModal()
    if not Core.UI.isAvailable() then
        Core.Log.warn("[Shop] 当前环境不支持 DzFrame，装备商城不可用（可用 -eq 系指令）")
        return
    end
    local gameUI = Core.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        Core.Log.warn("[Shop] DzGetGameUI 返回空，跳过装备商城")
        return
    end

    local items = Equipment.getShopItems()
    local cols = 4
    local rows = math.ceil(#items / cols)
    local cardW, cardH = 0.098, 0.104
    local gapX, gapY = 0.008, 0.010
    local gridW = cols * cardW + (cols - 1) * gapX
    local modalW = gridW + 0.032
    local modalH = UIStyle.HEADER_H + rows * (cardH + gapY) + UIStyle.FOOTER_H - 0.014

    _eqShopModal = track(Core.UI.createBackdrop(
        "def_eqshop_modal", gameUI, UIStyle.PANEL_TEX, modalW, modalH))
    Core.UI.setAbsPos(_eqShopModal, Core.UI.Anchor.CENTER, 0.40, UIStyle.PANEL_CENTER_Y)
    Core.UI.setAlpha(_eqShopModal, UIStyle.PANEL_ALPHA)

    local title = track(Core.UI.createText(
        "def_eqshop_title", _eqShopModal,
        Core.Util.colorText(UIStyle.COLOR_TITLE, "装备商城"),
        UIStyle.FONT_TITLE, Core.UI.Align.CENTER, modalW - 0.02, 0.020))
    Core.UI.setRelPos(title, Core.UI.Anchor.TOP, _eqShopModal, Core.UI.Anchor.TOP, 0, -0.007)

    local divider = track(Core.UI.createBackdrop(
        "def_eqshop_divider", _eqShopModal, UIStyle.DIVIDER_TEX, modalW - 0.028, 0.002))
    Core.UI.setRelPos(divider, Core.UI.Anchor.TOP, _eqShopModal, Core.UI.Anchor.TOP, 0, -0.031)
    Core.UI.setAlpha(divider, UIStyle.DIVIDER_ALPHA)

    local hint = track(Core.UI.createText(
        "def_eqshop_hint", _eqShopModal,
        Core.Util.colorText(UIStyle.COLOR_DESC, "点击卡片购买（入背包后经 -eq 穿戴）"),
        UIStyle.FONT_DESC, Core.UI.Align.CENTER, modalW - 0.02, 0.014))
    Core.UI.setRelPos(hint, Core.UI.Anchor.TOP, _eqShopModal, Core.UI.Anchor.TOP, 0, -0.038)

    for i = 1, #items do
        local item = items[i]
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)
        local ox = 0.016 + col * (cardW + gapX)
        local oy = -UIStyle.HEADER_H - row * (cardH + gapY)

        local card = track(Core.UI.createBackdrop(
            "def_eqshop_card_" .. i, _eqShopModal, UIStyle.ROW_TEX, cardW, cardH))
        Core.UI.setRelPos(card, Core.UI.Anchor.TOP_LEFT, _eqShopModal, Core.UI.Anchor.TOP_LEFT, ox, oy)
        Core.UI.setAlpha(card, UIStyle.ROW_ALPHA)

        local icon = track(Core.UI.createBackdrop(
            "def_eqshop_icon_" .. i, card, item.icon, 0.056, 0.056))
        Core.UI.setRelPos(icon, Core.UI.Anchor.TOP, card, Core.UI.Anchor.TOP, 0, -0.006)

        local name = track(Core.UI.createText(
            "def_eqshop_name_" .. i, card,
            Core.Util.colorText(UIStyle.COLOR_TEXT, item.name),
            0.0080, Core.UI.Align.CENTER, cardW - 0.004, 0.013))
        Core.UI.setRelPos(name, Core.UI.Anchor.BOTTOM, card, Core.UI.Anchor.BOTTOM, 0, 0.022)

        local price = track(Core.UI.createText(
            "def_eqshop_price_" .. i, card,
            Core.Util.colorText(UIStyle.COLOR_GOLD, tostring(item.price) .. " G"),
            0.0088, Core.UI.Align.CENTER, cardW - 0.004, 0.014))
        Core.UI.setRelPos(price, Core.UI.Anchor.BOTTOM, card, Core.UI.Anchor.BOTTOM, 0, 0.006)

        local btn = Core.japi.DzCreateFrameByTagName("BUTTON", "def_eqshop_btn_" .. i, card, "", 0)
        if btn ~= nil and btn ~= 0 then
            track(btn)
            Core.japi.DzFrameSetSize(btn, cardW, cardH)
            if type(Core.japi.DzFrameSetAllPoints) == "function" then
                Core.japi.DzFrameSetAllPoints(btn, card)
            end
            Core.UI.onEvent(btn, Core.UI.Event.CLICK, function()
                Core.Sync.send("buyItem", "eq:" .. item.equipId)
            end)
            Core.UI.onEvent(btn, Core.UI.Event.ENTER, function()
                Core.UI.setAlpha(card, UIStyle.ROW_HOVER)
            end)
            Core.UI.onEvent(btn, Core.UI.Event.LEAVE, function()
                Core.UI.setAlpha(card, UIStyle.ROW_ALPHA)
            end)
        end
    end

    local closeBg = track(Core.UI.createBackdrop(
        "def_eqshop_close_bg", _eqShopModal, UIStyle.ROW_TEX,
        UIStyle.CLOSE_W + 0.030, UIStyle.CLOSE_H))
    Core.UI.setRelPos(closeBg, Core.UI.Anchor.BOTTOM, _eqShopModal, Core.UI.Anchor.BOTTOM, 0, 0.008)
    Core.UI.setAlpha(closeBg, 235)

    local closeTxt = track(Core.UI.createText(
        "def_eqshop_close_txt", closeBg,
        Core.Util.colorText(UIStyle.COLOR_TITLE, "关闭商城"),
        UIStyle.FONT_SUB, Core.UI.Align.CENTER, UIStyle.CLOSE_W + 0.026, 0.024))
    Core.UI.setRelPos(closeTxt, Core.UI.Anchor.CENTER, closeBg, Core.UI.Anchor.CENTER, 0, 0)

    local closeBtn = Core.japi.DzCreateFrameByTagName("BUTTON", "def_eqshop_close_btn", closeBg, "", 0)
    if closeBtn ~= nil and closeBtn ~= 0 then
        track(closeBtn)
        Core.japi.DzFrameSetSize(closeBtn, UIStyle.CLOSE_W + 0.030, UIStyle.CLOSE_H)
        if type(Core.japi.DzFrameSetAllPoints) == "function" then
            Core.japi.DzFrameSetAllPoints(closeBtn, closeBg)
        end
        Core.UI.onEvent(closeBtn, Core.UI.Event.CLICK, function()
            _eqShopOpen = false
            Core.UI.setVisible(_eqShopModal, false)
        end)
    end

    Core.UI.setVisible(_eqShopModal, false)
end

---本机打开/关闭装备商城
function Shop.toggleEquipShop()
    if _eqShopModal == nil or _eqShopModal == 0 then
        Core.Player.msg(Core.jass.GetLocalPlayer(),
            Core.Util.colorText("ffcc00", "当前环境无法打开装备商城（可用 -eq 系指令）。"), 4)
        return
    end
    _eqShopOpen = not _eqShopOpen
    Core.UI.setVisible(_eqShopModal, _eqShopOpen)
    if _eqShopOpen then
        Shop.refreshGold()
    end
end

---初始化商店：建筑、同步处理器、聊天指令与本地面板
function Shop.init()
    if _inited then
        return
    end
    _inited = true

    createShopBuilding()
    buildModal()
    buildEquipShopModal()

    Core.Sync.on("buyItem", function(p, payload)
        handleBuy(p, payload)
    end)

    Core.Event.onChat("-shop", true, sendShopList)
    Core.Event.onChat("-eqshop", true, function(p)
        Shop.toggleEquipShop()
    end)
    Core.Event.onChat("-buy", false, function(p, msg)
        local num = tonumber(string.match(msg, "%-buy%s+(%d+)"))
        local items = getItems()
        if num == nil or items[num] == nil then
            Core.Player.msg(p, Core.Util.colorText("ff6666", "请输入 -buy 1 ~ " .. #items), 4)
            return
        end
        handleBuy(p, items[num].id)
    end)

    Core.Timer.every(0.15, Shop.refreshGold)
    Core.Log.info("[Shop] 装备商店初始化完成，商品数:", #getItems())
end

return Shop
