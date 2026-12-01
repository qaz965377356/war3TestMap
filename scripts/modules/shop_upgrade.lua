---装备商店模块
---在基地旁创建商店建筑，并提供本地商店面板与同步金币购买逻辑
---商品 = 原生物品（药水） + 装备系统上架装备（购买后进入背包，经装备面板穿戴）
---UI 点击只发送 Sync 指令，扣金币与发装备全部在同步回调中执行

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local UiPool = require "ui.ui_pool"
local Config = require "config.init"
local Defense = require "modules.defense"
local Hero = require "modules.hero_system"
local Equipment = require "modules.equip_system"
local UIStyle = require "ui.ui_style"

---@class GameShop
local Shop = {}

-- 行尺寸/透明度/配色统一引用 ui_style.lua 样式规范

---@type table[] 本地商店界面句柄
local _frames = {}
local _modal = nil
local _goldText = nil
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
    local owner = Bridge.Player.get(0)
    local shop = Bridge.Unit.create(owner, Config.shop.typeId, Config.shop.x, Config.shop.y, 270)
    if shop == nil then
        Bridge.Log.warn("[Shop] 商店建筑创建失败:", Config.shop.typeId)
        return
    end
    Bridge.Unit.setInvulnerable(shop, true)
    Bridge.Log.info("[Shop] 商店建筑已创建于", Config.shop.x, Config.shop.y)
end

---刷新商店面板金币显示（仅本机 UI）
function Shop.refreshGold()
    if not UiPool.isVisible("shop") or _goldText == nil or _goldText == 0 then
        return
    end
    local lp = Bridge.Player.localPlayer()
    local gold = 0
    if lp ~= nil then
        gold = Bridge.Player.getGold(lp)
    end
    Bridge.japi.DzFrameSetText(_goldText, Bridge.Util.colorText("ffdd44", string.format("当前金币：%d", gold)))
end

---构建本地商店面板（默认隐藏；高度按商品行数动态计算）
local function buildModal()
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[Shop] 当前环境不支持 DzFrame，商店仅支持 -buy 聊天购买")
        return
    end
    local gameUI = Bridge.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        Bridge.Log.warn("[Shop] DzGetGameUI 返回空，跳过商店面板")
        return
    end

    local items = getItems() -- 药水
    local modalH = UIStyle.HEADER_H + #items * UIStyle.ROW_STEP + UIStyle.FOOTER_H

    _modal = track(Bridge.UI.createBackdrop(
        "def_shop_modal",
        gameUI,
        UIStyle.PANEL_TEX,
        0.400,
        modalH
    ))
    Bridge.UI.setAbsPos(_modal, Bridge.UI.Anchor.CENTER, 0.40, UIStyle.PANEL_CENTER_Y)
    Bridge.UI.setAlpha(_modal, UIStyle.PANEL_ALPHA)

    local title = track(Bridge.UI.createText(
        "def_shop_title",
        _modal,
        Bridge.Util.colorText(UIStyle.COLOR_TITLE, "补给商店（药水）"),
        UIStyle.FONT_TITLE,
        Bridge.UI.Align.CENTER,
        0.380,
        0.020
    ))
    Bridge.UI.setRelPos(title, Bridge.UI.Anchor.TOP, _modal, Bridge.UI.Anchor.TOP, 0, -0.007)
    Bridge.UI.setIgnoreTrackEvents(title, true)

    -- 标题分隔线
    local divider = track(Bridge.UI.createBackdrop(
        "def_shop_divider", _modal, UIStyle.DIVIDER_TEX, 0.372, 0.002))
    Bridge.UI.setRelPos(divider, Bridge.UI.Anchor.TOP, _modal, Bridge.UI.Anchor.TOP, 0, -0.031)
    Bridge.UI.setAlpha(divider, UIStyle.DIVIDER_ALPHA)
    Bridge.UI.setIgnoreTrackEvents(divider, true)

    _goldText = track(Bridge.UI.createText(
        "def_shop_gold", _modal, "",
        UIStyle.FONT_SUB, Bridge.UI.Align.CENTER, 0.360, 0.016))
    Bridge.UI.setRelPos(_goldText, Bridge.UI.Anchor.TOP, _modal, Bridge.UI.Anchor.TOP, 0, -0.036)
    Bridge.UI.setIgnoreTrackEvents(_goldText, true)

    for i = 1, #items do
        local item = items[i]
        local rowBg = track(Bridge.UI.createBackdrop(
            "def_shop_row_" .. i, _modal, UIStyle.ROW_TEX,
            UIStyle.ROW_W, UIStyle.ROW_H))
        Bridge.UI.setRelPos(rowBg, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT,
            0.020, UIStyle.ROW_START_Y - (i - 1) * UIStyle.ROW_STEP)
        Bridge.UI.setAlpha(rowBg, UIStyle.ROW_ALPHA)

        local icon = track(Bridge.UI.createBackdrop(
            "def_shop_icon_" .. i, rowBg, item.icon,
            UIStyle.ICON_SIZE, UIStyle.ICON_SIZE))
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.LEFT, rowBg, Bridge.UI.Anchor.LEFT, 0.005, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local name = track(Bridge.UI.createText(
            "def_shop_name_" .. i,
            rowBg,
            Bridge.Util.colorText(UIStyle.COLOR_TEXT, item.name),
            UIStyle.FONT_SUB,
            Bridge.UI.Align.LEFT,
            0.120,
            0.014
        ))
        Bridge.UI.setRelPos(name, Bridge.UI.Anchor.TOP_LEFT, rowBg, Bridge.UI.Anchor.TOP_LEFT, 0.034, -0.002)
        Bridge.UI.setIgnoreTrackEvents(name, true)

        local desc = track(Bridge.UI.createText(
            "def_shop_desc_" .. i,
            rowBg,
            Bridge.Util.colorText(UIStyle.COLOR_DESC, item.desc),
            UIStyle.FONT_DESC,
            Bridge.UI.Align.LEFT,
            0.220,
            0.013
        ))
        Bridge.UI.setRelPos(desc, Bridge.UI.Anchor.BOTTOM_LEFT, rowBg, Bridge.UI.Anchor.BOTTOM_LEFT, 0.034, 0.002)
        Bridge.UI.setIgnoreTrackEvents(desc, true)

        local price = track(Bridge.UI.createText(
            "def_shop_price_" .. i,
            rowBg,
            Bridge.Util.colorText(UIStyle.COLOR_GOLD, string.format("%d G", item.price)),
            UIStyle.FONT_PRICE,
            Bridge.UI.Align.RIGHT,
            0.052,
            0.016
        ))
        Bridge.UI.setRelPos(price, Bridge.UI.Anchor.RIGHT, rowBg, Bridge.UI.Anchor.RIGHT, -0.006, 0)
        Bridge.UI.setIgnoreTrackEvents(price, true)

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "def_shop_btn_" .. i, rowBg, "", 0)
        if btn ~= nil and btn ~= 0 then
            track(btn)
            Bridge.japi.DzFrameSetSize(btn, UIStyle.ROW_W, UIStyle.ROW_H)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, rowBg)
            else
                Bridge.UI.setRelPos(btn, Bridge.UI.Anchor.CENTER, rowBg, Bridge.UI.Anchor.CENTER, 0, 0)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                UiSync.request("buyItem", item.id)
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                Bridge.UI.setAlpha(rowBg, UIStyle.ROW_HOVER)
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                Bridge.UI.setAlpha(rowBg, UIStyle.ROW_ALPHA)
            end)
        end
    end

    -- 底部关闭按钮（统一规格）
    local closeBg = track(Bridge.UI.createBackdrop(
        "def_shop_close_bg", _modal, UIStyle.ROW_TEX,
        UIStyle.CLOSE_W + 0.030, UIStyle.CLOSE_H))
    Bridge.UI.setRelPos(closeBg, Bridge.UI.Anchor.BOTTOM, _modal, Bridge.UI.Anchor.BOTTOM, 0, 0.009)
    Bridge.UI.setAlpha(closeBg, 235)

    local closeTxt = track(Bridge.UI.createText(
        "def_shop_close_txt",
        closeBg,
        Bridge.Util.colorText(UIStyle.COLOR_TITLE, "关闭商店"),
        UIStyle.FONT_SUB,
        Bridge.UI.Align.CENTER,
        UIStyle.CLOSE_W + 0.026,
        0.024
    ))
    Bridge.UI.setRelPos(closeTxt, Bridge.UI.Anchor.CENTER, closeBg, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(closeTxt, true)

    local closeBtn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "def_shop_close_btn", closeBg, "", 0)
    if closeBtn ~= nil and closeBtn ~= 0 then
        track(closeBtn)
        Bridge.japi.DzFrameSetSize(closeBtn, UIStyle.CLOSE_W + 0.030, UIStyle.CLOSE_H)
        if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
            Bridge.japi.DzFrameSetAllPoints(closeBtn, closeBg)
        else
            Bridge.UI.setRelPos(closeBtn, Bridge.UI.Anchor.CENTER, closeBg, Bridge.UI.Anchor.CENTER, 0, 0)
        end
        Bridge.UI.onEvent(closeBtn, Bridge.UI.Event.CLICK, function()
            UiPool.close("shop")
        end)
    end

    Bridge.UI.setVisible(_modal, false)
    UiPool.register("shop", _modal, { layer = 2, group = "drawer", visible = false })
end

---本机打开/关闭商店面板
function Shop.toggleModal()
    if _modal == nil or _modal == 0 then
        Bridge.Player.msg(Bridge.Player.localPlayer(), Bridge.Util.colorText("ffcc00", "当前环境无法打开商店面板，请输入 -shop 查看商品。"), 4)
        return
    end
    if UiPool.toggle("shop") then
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
    if not Bridge.Unit.isAlive(hero) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "英雄存活时才能购买物品！"), 4)
        return
    end

    if not Bridge.Player.spendGold(p, itemCfg.price) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", string.format("金币不足（需要 %d 金币）。", itemCfg.price)), 4)
        return
    end

    local item = Bridge.Item.addById(hero, Bridge.Util.s2id(itemCfg.id))
    if item == nil then
        Bridge.Player.addGold(p, itemCfg.price)
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "购买失败，已退还金币。"), 4)
        return
    end

    local hx, hy = Bridge.Unit.getXY(hero)
    Bridge.Effect.floatText("-" .. itemCfg.price .. "G", hx, hy, { r = 255, g = 200, b = 60 })
    Bridge.Player.msg(
        p,
        Bridge.Util.colorText("66ff66", string.format("购买 %s 成功（-%d 金币），物品已发放（背包满时掉在英雄脚下）。", itemCfg.name, itemCfg.price)),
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
    Bridge.Player.msg(p, Bridge.Util.colorText("ffcc00", "=== 补给商店（药水）==="), 12)
    for i = 1, #items do
        local item = items[i]
        Bridge.Player.msg(p, string.format("%d. %s（%d 金币）- %s", i, item.name, item.price, item.desc), 12)
    end
    Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "输入 -buy 编号 购买，或点左侧「补给商店」；装备请在左侧「装备商城」购买（-eq 穿戴）。"), 12)
end

---构建装备网格商城（独立面板：4 列卡片，点卡片购买，不与药水商店混排）
local function buildEquipShopModal()
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[Shop] 当前环境不支持 DzFrame，装备商城不可用（可用 -eq 系指令）")
        return
    end
    local gameUI = Bridge.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        Bridge.Log.warn("[Shop] DzGetGameUI 返回空，跳过装备商城")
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

    _eqShopModal = track(Bridge.UI.createBackdrop(
        "def_eqshop_modal", gameUI, UIStyle.PANEL_TEX, modalW, modalH))
    Bridge.UI.setAbsPos(_eqShopModal, Bridge.UI.Anchor.CENTER, 0.40, UIStyle.PANEL_CENTER_Y)
    Bridge.UI.setAlpha(_eqShopModal, UIStyle.PANEL_ALPHA)

    local title = track(Bridge.UI.createText(
        "def_eqshop_title", _eqShopModal,
        Bridge.Util.colorText(UIStyle.COLOR_TITLE, "装备商城"),
        UIStyle.FONT_TITLE, Bridge.UI.Align.CENTER, modalW - 0.02, 0.020))
    Bridge.UI.setRelPos(title, Bridge.UI.Anchor.TOP, _eqShopModal, Bridge.UI.Anchor.TOP, 0, -0.007)
    Bridge.UI.setIgnoreTrackEvents(title, true)

    local divider = track(Bridge.UI.createBackdrop(
        "def_eqshop_divider", _eqShopModal, UIStyle.DIVIDER_TEX, modalW - 0.028, 0.002))
    Bridge.UI.setRelPos(divider, Bridge.UI.Anchor.TOP, _eqShopModal, Bridge.UI.Anchor.TOP, 0, -0.031)
    Bridge.UI.setAlpha(divider, UIStyle.DIVIDER_ALPHA)
    Bridge.UI.setIgnoreTrackEvents(divider, true)

    local hint = track(Bridge.UI.createText(
        "def_eqshop_hint", _eqShopModal,
        Bridge.Util.colorText(UIStyle.COLOR_DESC, "点击卡片购买（入背包后经 -eq 穿戴）"),
        UIStyle.FONT_DESC, Bridge.UI.Align.CENTER, modalW - 0.02, 0.014))
    Bridge.UI.setRelPos(hint, Bridge.UI.Anchor.TOP, _eqShopModal, Bridge.UI.Anchor.TOP, 0, -0.038)
    Bridge.UI.setIgnoreTrackEvents(hint, true)

    for i = 1, #items do
        local item = items[i]
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)
        local ox = 0.016 + col * (cardW + gapX)
        local oy = -UIStyle.HEADER_H - row * (cardH + gapY)

        local card = track(Bridge.UI.createBackdrop(
            "def_eqshop_card_" .. i, _eqShopModal, UIStyle.ROW_TEX, cardW, cardH))
        Bridge.UI.setRelPos(card, Bridge.UI.Anchor.TOP_LEFT, _eqShopModal, Bridge.UI.Anchor.TOP_LEFT, ox, oy)
        Bridge.UI.setAlpha(card, UIStyle.ROW_ALPHA)

        local icon = track(Bridge.UI.createBackdrop(
            "def_eqshop_icon_" .. i, card, item.icon, 0.056, 0.056))
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.TOP, card, Bridge.UI.Anchor.TOP, 0, -0.006)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local name = track(Bridge.UI.createText(
            "def_eqshop_name_" .. i, card,
            Bridge.Util.colorText(UIStyle.COLOR_TEXT, item.name),
            0.0080, Bridge.UI.Align.CENTER, cardW - 0.004, 0.013))
        Bridge.UI.setRelPos(name, Bridge.UI.Anchor.BOTTOM, card, Bridge.UI.Anchor.BOTTOM, 0, 0.022)
        Bridge.UI.setIgnoreTrackEvents(name, true)

        local price = track(Bridge.UI.createText(
            "def_eqshop_price_" .. i, card,
            Bridge.Util.colorText(UIStyle.COLOR_GOLD, tostring(item.price) .. " G"),
            0.0088, Bridge.UI.Align.CENTER, cardW - 0.004, 0.014))
        Bridge.UI.setRelPos(price, Bridge.UI.Anchor.BOTTOM, card, Bridge.UI.Anchor.BOTTOM, 0, 0.006)
        Bridge.UI.setIgnoreTrackEvents(price, true)

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "def_eqshop_btn_" .. i, card, "", 0)
        if btn ~= nil and btn ~= 0 then
            track(btn)
            Bridge.japi.DzFrameSetSize(btn, cardW, cardH)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, card)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                UiSync.request("buyItem", "eq:" .. item.equipId)
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                Bridge.UI.setAlpha(card, UIStyle.ROW_HOVER)
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                Bridge.UI.setAlpha(card, UIStyle.ROW_ALPHA)
            end)
        end
    end

    local closeBg = track(Bridge.UI.createBackdrop(
        "def_eqshop_close_bg", _eqShopModal, UIStyle.ROW_TEX,
        UIStyle.CLOSE_W + 0.030, UIStyle.CLOSE_H))
    Bridge.UI.setRelPos(closeBg, Bridge.UI.Anchor.BOTTOM, _eqShopModal, Bridge.UI.Anchor.BOTTOM, 0, 0.008)
    Bridge.UI.setAlpha(closeBg, 235)

    local closeTxt = track(Bridge.UI.createText(
        "def_eqshop_close_txt", closeBg,
        Bridge.Util.colorText(UIStyle.COLOR_TITLE, "关闭商城"),
        UIStyle.FONT_SUB, Bridge.UI.Align.CENTER, UIStyle.CLOSE_W + 0.026, 0.024))
    Bridge.UI.setRelPos(closeTxt, Bridge.UI.Anchor.CENTER, closeBg, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(closeTxt, true)

    local closeBtn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "def_eqshop_close_btn", closeBg, "", 0)
    if closeBtn ~= nil and closeBtn ~= 0 then
        track(closeBtn)
        Bridge.japi.DzFrameSetSize(closeBtn, UIStyle.CLOSE_W + 0.030, UIStyle.CLOSE_H)
        if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
            Bridge.japi.DzFrameSetAllPoints(closeBtn, closeBg)
        end
        Bridge.UI.onEvent(closeBtn, Bridge.UI.Event.CLICK, function()
            UiPool.close("eqshop")
        end)
    end

    Bridge.UI.setVisible(_eqShopModal, false)
    UiPool.register("eqshop", _eqShopModal, { layer = 2, group = "drawer", visible = false })
end

---本机打开/关闭装备商城
function Shop.toggleEquipShop()
    if _eqShopModal == nil or _eqShopModal == 0 then
        Bridge.Player.msg(Bridge.Player.localPlayer(),
            Bridge.Util.colorText("ffcc00", "当前环境无法打开装备商城（可用 -eq 系指令）。"), 4)
        return
    end
    if UiPool.toggle("eqshop") then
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

    UiSync.register("buyItem", function(p, payload)
        handleBuy(p, payload)
    end)

    Bridge.Event.onChat("-shop", true, sendShopList)
    Bridge.Event.onChat("-eqshop", true, function(p)
        if Bridge.Player.isLocal(p) then
            Shop.toggleEquipShop()
        end
    end)
    Bridge.Event.onChat("-buy", false, function(p, msg)
        local num = tonumber(string.match(msg, "%-buy%s+(%d+)"))
        local items = getItems()
        if num == nil or items[num] == nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "请输入 -buy 1 ~ " .. #items), 4)
            return
        end
        handleBuy(p, items[num].id)
    end)

    Bridge.Timer.every(0.15, Shop.refreshGold)
    Bridge.Log.info("[Shop] 装备商店初始化完成，商品数:", #getItems())
end

return Shop
