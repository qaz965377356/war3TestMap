---装备商店与补给商店模块（「曜金黑曜」L2 双抽屉：补给商店 + 5列装备商城）
---所有购买点击经 UiSync.request 发送，扣金币与发装备全部在同步回调中执行。

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local UiPool = require "ui.ui_pool"
local UiKit = require "ui.ui_kit"
local UiLayoutCfg = require "config.ui_layout_cfg"
local Config = require "config.init"
local EquipConfig = require "config.items_cfg"
local Defense = require "modules.defense"
local Hero = require "modules.hero_system"
local Equipment = require "modules.equip_system"

---@class GameShop
local Shop = {}

local _panel = nil
local _modal = nil
local _goldText = nil
local _eqShopPanel = nil
local _eqShopModal = nil
local _eqGoldText = nil
local _eqHintText = nil
local _inited = false

local function getItems()
    local list = {}
    for i = 1, #Config.shop.items do
        list[#list + 1] = Config.shop.items[i]
    end
    return list
end

local function findItem(itemId)
    local items = getItems()
    for i = 1, #items do
        if items[i].id == itemId then
            return items[i]
        end
    end
    return nil
end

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

---刷新补给商店与装备商城金币显示（纯本机 UI）
function Shop.refreshGold()
    local lp = Bridge.Player.localPlayer()
    local gold = lp ~= nil and Bridge.Player.getGold(lp) or 0
    local txt = UiKit.Color("gold", "金币 " .. gold .. " G")
    if UiPool.isVisible("shop") and _goldText ~= nil then
        Bridge.UI.setText(_goldText, txt)
    end
    if UiPool.isVisible("eqshop") and _eqGoldText ~= nil then
        Bridge.UI.setText(_eqGoldText, txt)
    end
end

---构建补给商店（药水）抽屉
local function buildModal()
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[Shop] 当前环境不支持 DzFrame，商店仅支持 -buy 聊天购买")
        return
    end

    local items = getItems()
    local rowH = 0.052
    local rowStep = 0.058
    local modalW = 0.540
    local modalH = 0.074 + #items * rowStep + 0.014

    _panel = UiKit.CreatePanel({
        name = "def_shop_modal",
        w = modalW,
        h = modalH,
        pos = { anchor = Bridge.UI.Anchor.CENTER, x = 0.40, y = 0.355 },
        drawerTab = "shop",
        closable = true,
    })
    _modal = _panel.root
    _panel.onClose(function()
        UiPool.close("shop")
    end)

    _goldText = Bridge.UI.createText("def_shop_gold", _panel.headerBar, "", 0.0108,
        Bridge.UI.Align.RIGHT, 0.120, 0.020)
    Bridge.UI.setRelPos(_goldText, Bridge.UI.Anchor.RIGHT, _panel.headerBar, Bridge.UI.Anchor.RIGHT, -0.036, 0)
    Bridge.UI.setIgnoreTrackEvents(_goldText, true)

    local subHint = Bridge.UI.createText("def_shop_hint", _modal,
        UiKit.Color("textSub", "点击药水立即购买（背包满时自动掉在英雄脚下）"), 0.0108,
        Bridge.UI.Align.LEFT, modalW - 0.028, 0.016)
    Bridge.UI.setRelPos(subHint, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.014, -0.041)
    Bridge.UI.setIgnoreTrackEvents(subHint, true)

    for i = 1, #items do
        local item = items[i]
        local rowBox = UiKit.CreateBox({
            name = "def_shop_row_" .. i,
            parent = _modal,
            w = modalW - 0.028,
            h = rowH,
            borderTex = UiLayoutCfg.tex.borderSlate,
            fillTex = UiLayoutCfg.tex.fillSlate,
            inset = 0.0014,
        })
        Bridge.UI.setRelPos(rowBox.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT,
            0.014, -0.064 - (i - 1) * rowStep)

        local iconBox = UiKit.CreateBox({
            name = "def_shop_ibox_" .. i,
            parent = rowBox.root,
            w = 0.038,
            h = 0.038,
            borderTex = UiLayoutCfg.tex.borderGold,
            fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0013,
            ignoreTrack = true,
        })
        Bridge.UI.setRelPos(iconBox.root, Bridge.UI.Anchor.LEFT, rowBox.root, Bridge.UI.Anchor.LEFT, 0.008, 0)

        local icon = Bridge.UI.createBackdrop("def_shop_icon_" .. i, iconBox.root, item.icon, 0.034, 0.034)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.CENTER, iconBox.root, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local name = Bridge.UI.createText("def_shop_name_" .. i, rowBox.root,
            UiKit.Color("textMain", item.name), 0.0124, Bridge.UI.Align.LEFT, 0.240, 0.018)
        Bridge.UI.setRelPos(name, Bridge.UI.Anchor.TOP_LEFT, rowBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.054, -0.006)
        Bridge.UI.setIgnoreTrackEvents(name, true)

        local desc = Bridge.UI.createText("def_shop_desc_" .. i, rowBox.root,
            UiKit.Color("textSub", item.desc), 0.0106, Bridge.UI.Align.LEFT, 0.340, 0.016)
        Bridge.UI.setRelPos(desc, Bridge.UI.Anchor.BOTTOM_LEFT, rowBox.root, Bridge.UI.Anchor.BOTTOM_LEFT, 0.054, 0.006)
        Bridge.UI.setIgnoreTrackEvents(desc, true)

        local price = Bridge.UI.createText("def_shop_price_" .. i, rowBox.root,
            UiKit.Color("gold", string.format("%d G", item.price)), 0.0124, Bridge.UI.Align.RIGHT, 0.088, 0.020)
        Bridge.UI.setRelPos(price, Bridge.UI.Anchor.RIGHT, rowBox.root, Bridge.UI.Anchor.RIGHT, -0.012, 0)
        Bridge.UI.setIgnoreTrackEvents(price, true)

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "def_shop_btn_" .. i, rowBox.root, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, modalW - 0.028, rowH)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, rowBox.root)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                UiSync.request("buyItem", item.id)
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                rowBox.setBorderTex(UiLayoutCfg.tex.borderGoldBright)
                rowBox.setFillTex(UiLayoutCfg.tex.fillSlateHover)
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                rowBox.setBorderTex(UiLayoutCfg.tex.borderSlate)
                rowBox.setFillTex(UiLayoutCfg.tex.fillSlate)
            end)
        end
    end

    _panel.setVisible(false)
    UiPool.register("shop", _modal, { layer = 2, group = "drawer", visible = false })
end

---构建 5 列装备网格商城抽屉（13 件 5×3 排版 + 底部实时属性预览）
local function buildEquipShopModal()
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[Shop] 当前环境不支持 DzFrame，装备商城不可用（可用 -eq 系指令）")
        return
    end

    local items = Equipment.getShopItems()
    local cols = 5
    local rows = math.max(1, math.ceil(#items / cols))
    local cardW, cardH = 0.102, 0.088
    local gapX, gapY = 0.006, 0.007
    local gridW = cols * cardW + (cols - 1) * gapX -- 0.534
    local modalW = 0.560
    local modalH = 0.068 + rows * (cardH + gapY) + 0.032 -- 3行约 0.385

    _eqShopPanel = UiKit.CreatePanel({
        name = "def_eqshop_modal",
        w = modalW,
        h = modalH,
        pos = { anchor = Bridge.UI.Anchor.CENTER, x = 0.40, y = 0.355 },
        drawerTab = "eqshop",
        closable = true,
    })
    _eqShopModal = _eqShopPanel.root
    _eqShopPanel.onClose(function()
        UiPool.close("eqshop")
    end)

    _eqGoldText = Bridge.UI.createText("def_eqshop_gold", _eqShopPanel.headerBar, "", 0.0108,
        Bridge.UI.Align.RIGHT, 0.120, 0.020)
    Bridge.UI.setRelPos(_eqGoldText, Bridge.UI.Anchor.RIGHT, _eqShopPanel.headerBar, Bridge.UI.Anchor.RIGHT, -0.036, 0)
    Bridge.UI.setIgnoreTrackEvents(_eqGoldText, true)

    local hint = Bridge.UI.createText("def_eqshop_hint", _eqShopModal,
        UiKit.Color("textSub", "点击卡片购买存入背包（集齐 3 件同名自动合成为高阶装备）"), 0.0106,
        Bridge.UI.Align.LEFT, modalW - 0.026, 0.016)
    Bridge.UI.setRelPos(hint, Bridge.UI.Anchor.TOP_LEFT, _eqShopModal, Bridge.UI.Anchor.TOP_LEFT, 0.013, -0.041)
    Bridge.UI.setIgnoreTrackEvents(hint, true)

    local startX = (modalW - gridW) / 2
    for i = 1, #items do
        local item = items[i]
        local cfg = EquipConfig.itemById[item.equipId]
        local rarity = cfg ~= nil and cfg.rarity or 1
        local rTex = UiLayoutCfg.rarityTex[rarity] or UiLayoutCfg.tex.accentWhite
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)
        local ox = startX + col * (cardW + gapX)
        local oy = -0.064 - row * (cardH + gapY)

        local cardBox = UiKit.CreateBox({
            name = "def_eqshop_card_" .. i,
            parent = _eqShopModal,
            w = cardW,
            h = cardH,
            borderTex = UiLayoutCfg.tex.borderSlate,
            fillTex = UiLayoutCfg.tex.fillSlate,
            inset = 0.0014,
        })
        Bridge.UI.setRelPos(cardBox.root, Bridge.UI.Anchor.TOP_LEFT, _eqShopModal, Bridge.UI.Anchor.TOP_LEFT, ox, oy)

        local band = Bridge.UI.createBackdrop("def_eqshop_band_" .. i, cardBox.root, rTex, cardW - 0.004, 0.003)
        Bridge.UI.setRelPos(band, Bridge.UI.Anchor.TOP, cardBox.root, Bridge.UI.Anchor.TOP, 0, -0.002)
        Bridge.UI.setIgnoreTrackEvents(band, true)

        local iconBox = UiKit.CreateBox({
            name = "def_eqshop_ibox_" .. i,
            parent = cardBox.root,
            w = 0.040,
            h = 0.040,
            borderTex = rTex,
            fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0014,
            ignoreTrack = true,
        })
        Bridge.UI.setRelPos(iconBox.root, Bridge.UI.Anchor.TOP, cardBox.root, Bridge.UI.Anchor.TOP, 0, -0.009)

        local icon = Bridge.UI.createBackdrop("def_eqshop_icon_" .. i, iconBox.root, item.icon, 0.035, 0.035)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.CENTER, iconBox.root, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local name = Bridge.UI.createText("def_eqshop_name_" .. i, cardBox.root,
            UiKit.RarityColor(rarity, item.name), 0.0106, Bridge.UI.Align.CENTER, cardW - 0.006, 0.015)
        Bridge.UI.setRelPos(name, Bridge.UI.Anchor.TOP, cardBox.root, Bridge.UI.Anchor.TOP, 0, -0.052)
        Bridge.UI.setIgnoreTrackEvents(name, true)

        local price = Bridge.UI.createText("def_eqshop_price_" .. i, cardBox.root,
            UiKit.Color("gold", tostring(item.price) .. " G"), 0.0110, Bridge.UI.Align.CENTER, cardW - 0.006, 0.015)
        Bridge.UI.setRelPos(price, Bridge.UI.Anchor.BOTTOM, cardBox.root, Bridge.UI.Anchor.BOTTOM, 0, 0.004)
        Bridge.UI.setIgnoreTrackEvents(price, true)

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "def_eqshop_btn_" .. i, cardBox.root, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, cardW, cardH)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, cardBox.root)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                UiSync.request("buyItem", "eq:" .. item.equipId)
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                cardBox.setBorderTex(UiLayoutCfg.tex.borderGoldBright)
                cardBox.setFillTex(UiLayoutCfg.tex.fillSlateHover)
                if _eqHintText ~= nil then
                    Bridge.UI.setText(_eqHintText,
                        UiKit.RarityColor(rarity, item.name)
                        .. "  " .. UiKit.Color("gold", item.price .. "G")
                        .. "  " .. UiKit.Color("textMain", item.desc or ""))
                end
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                cardBox.setBorderTex(UiLayoutCfg.tex.borderSlate)
                cardBox.setFillTex(UiLayoutCfg.tex.fillSlate)
            end)
        end
    end

    local previewBox = UiKit.CreateBox({
        name = "def_eqshop_preview",
        parent = _eqShopModal,
        w = gridW,
        h = 0.024,
        borderTex = UiLayoutCfg.tex.borderDim,
        fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0012,
        ignoreTrack = true,
    })
    Bridge.UI.setRelPos(previewBox.root, Bridge.UI.Anchor.BOTTOM, _eqShopModal, Bridge.UI.Anchor.BOTTOM, 0, 0.008)

    _eqHintText = Bridge.UI.createText("def_eqshop_preview_txt", previewBox.root,
        UiKit.Color("textSub", "悬停任意装备卡片查看详细属性加成"), 0.0106,
        Bridge.UI.Align.CENTER, gridW - 0.012, 0.018)
    Bridge.UI.setRelPos(_eqHintText, Bridge.UI.Anchor.CENTER, previewBox.root, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(_eqHintText, true)

    _eqShopPanel.setVisible(false)
    UiPool.register("eqshop", _eqShopModal, { layer = 2, group = "drawer", visible = false })
end

function Shop.openModal()
    if _modal == nil or _modal == 0 then
        Bridge.Player.msg(Bridge.Player.localPlayer(), Bridge.Util.colorText("ffcc00", "当前环境无法打开商店面板，请输入 -shop 查看商品。"), 4)
        return
    end
    if UiPool.open("shop") then
        Shop.refreshGold()
    end
end

function Shop.toggleModal()
    if _modal == nil or _modal == 0 then
        Bridge.Player.msg(Bridge.Player.localPlayer(), Bridge.Util.colorText("ffcc00", "当前环境无法打开商店面板，请输入 -shop 查看商品。"), 4)
        return
    end
    if UiPool.toggle("shop") then
        Shop.refreshGold()
    end
end

function Shop.openEquipShop()
    if _eqShopModal == nil or _eqShopModal == 0 then
        Bridge.Player.msg(Bridge.Player.localPlayer(),
            Bridge.Util.colorText("ffcc00", "当前环境无法打开装备商城（可用 -eq 系指令）。"), 4)
        return
    end
    if UiPool.open("eqshop") then
        Shop.refreshGold()
    end
end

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

local function handleBuy(p, itemId)
    if p == nil or Defense.state.isGameOver then
        return
    end
    itemId = tostring(itemId or "")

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
    Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "输入 -buy 编号 购买，或点底部「补给」；装备请在「商城」购买（-eq 穿戴）。"), 12)
end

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
    Bridge.Log.info("[Shop] 补给商店与装备商城（曜金黑曜抽屉）初始化完成")
end

return Shop
