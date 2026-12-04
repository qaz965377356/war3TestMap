---装备商城模块（「曜金黑曜」L2 抽屉：装备卡片 + 吞噬丹）
---所有购买点击经 UiSync.request 发送，扣金币与发放原生物品全部在同步回调中执行。
---药水商店已下线；补给入口移除。

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local UiPool = require "ui.ui_pool"
local UiKit = require "ui.ui_kit"
local UiLayoutCfg = require "config.ui_layout_cfg"
local Config = require "config.init"
local EquipConfig = require "config.items_cfg"
local Defense = require "modules.defense"
local Equipment = require "modules.equip_system"

---@class GameShop
local Shop = {}

local _eqShopPanel = nil
local _eqShopModal = nil
local _eqGoldText = nil
local _eqHintText = nil
local _pillPriceText = nil
local _shopUnit = nil
local _inited = false

---创建装备商店建筑（选中建筑时直接打开装备商城抽屉）
local function createShopBuilding()
    local owner = Bridge.Player.get(0)
    local shop = Bridge.Unit.create(owner, Config.shop.typeId, Config.shop.x, Config.shop.y, 270)
    if shop == nil then
        Bridge.Log.warn("[Shop] 商店建筑创建失败:", Config.shop.typeId)
        return
    end
    Bridge.Unit.setInvulnerable(shop, true)
    _shopUnit = shop
    Bridge.Log.info("[Shop] 装备商店建筑已创建于", Config.shop.x, Config.shop.y)
end

---商城条目：装备 + 吞噬丹
---@return table[]
local function getShopEntries()
    local list = Equipment.getShopItems()
    local pill = EquipConfig.devourPill
    list[#list + 1] = {
        kind = "pill",
        name = pill.name,
        price = pill.price,
        icon = pill.icon,
        roleTag = "不占格·吞噬",
        desc = pill.desc,
    }
    return list
end

---刷新装备商城金币与吞噬丹实时价格（纯本机 UI）
function Shop.refreshGold()
    local lp = Bridge.Player.localPlayer()
    local gold = lp ~= nil and Bridge.Player.getGold(lp) or 0
    local txt = UiKit.Color("gold", "金币 " .. gold .. " G")
    if UiPool.isVisible("eqshop") and _eqGoldText ~= nil then
        Bridge.UI.setText(_eqGoldText, txt)
    end
    if _pillPriceText ~= nil and type(Equipment.getDevourPillPrice) == "function" then
        local pillPrice = Equipment.getDevourPillPrice(lp)
        Bridge.UI.setText(_pillPriceText, UiKit.Color("gold", tostring(pillPrice) .. " G"))
    end
end

---构建装备商城抽屉（装备卡片 + 吞噬丹）
local function buildEquipShopModal()
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[Shop] 当前环境不支持 DzFrame，装备商城不可用（请使用 -eqshop 指令）")
        return
    end

    local items = getShopEntries()
    local cols = 5
    local rows = math.max(1, math.ceil(#items / cols))
    local cardW, cardH = 0.102, 0.088
    local gapX, gapY = 0.006, 0.007
    local gridW = cols * cardW + (cols - 1) * gapX
    local modalW = 0.560
    local modalH = 0.068 + rows * (cardH + gapY) + 0.032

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
        UiKit.Color("textSub", "点击购买入 6 格（满格入备用背包）；吞噬丹为虚拟计数不占格；顶部页签可一键切装备中心 [F3]"), 0.0102,
        Bridge.UI.Align.LEFT, modalW - 0.026, 0.016)
    Bridge.UI.setRelPos(hint, Bridge.UI.Anchor.TOP_LEFT, _eqShopModal, Bridge.UI.Anchor.TOP_LEFT, 0.013, -0.041)
    Bridge.UI.setIgnoreTrackEvents(hint, true)

    local startX = (modalW - gridW) / 2
    for i = 1, #items do
        local item = items[i]
        local cfg = item.equipId ~= nil and EquipConfig.itemById[item.equipId] or nil
        local rarity = item.kind == "pill" and 6 or (cfg ~= nil and cfg.rarity or 1)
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
            UiKit.RarityColor(rarity, item.name), 0.0102, Bridge.UI.Align.CENTER, cardW - 0.006, 0.014)
        Bridge.UI.setRelPos(name, Bridge.UI.Anchor.TOP, cardBox.root, Bridge.UI.Anchor.TOP, 0, -0.049)
        Bridge.UI.setIgnoreTrackEvents(name, true)

        local roleTxt = Bridge.UI.createText("def_eqshop_role_" .. i, cardBox.root,
            UiKit.Color("textSub", item.roleTag or ""), 0.0086, Bridge.UI.Align.CENTER, cardW - 0.006, 0.012)
        Bridge.UI.setRelPos(roleTxt, Bridge.UI.Anchor.TOP, cardBox.root, Bridge.UI.Anchor.TOP, 0, -0.062)
        Bridge.UI.setIgnoreTrackEvents(roleTxt, true)

        local price = Bridge.UI.createText("def_eqshop_price_" .. i, cardBox.root,
            UiKit.Color("gold", tostring(item.price) .. " G"), 0.0104, Bridge.UI.Align.CENTER, cardW - 0.006, 0.014)
        Bridge.UI.setRelPos(price, Bridge.UI.Anchor.BOTTOM, cardBox.root, Bridge.UI.Anchor.BOTTOM, 0, 0.002)
        Bridge.UI.setIgnoreTrackEvents(price, true)
        if item.kind == "pill" then
            _pillPriceText = price
        end

        local descText = item.desc
        if descText == nil and cfg ~= nil then
            descText = Equipment.buildStatDesc(cfg)
        end

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "def_eqshop_btn_" .. i, cardBox.root, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, cardW, cardH)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, cardBox.root)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                if item.kind == "pill" then
                    UiSync.request("buyItem", "pill")
                else
                    UiSync.request("buyItem", "eq:" .. tostring(item.equipId))
                end
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                cardBox.setBorderTex(UiLayoutCfg.tex.borderGoldBright)
                cardBox.setFillTex(UiLayoutCfg.tex.fillSlateHover)
                if _eqHintText ~= nil then
                    local shownPrice = item.price
                    if item.kind == "pill" and type(Equipment.getDevourPillPrice) == "function" then
                        shownPrice = Equipment.getDevourPillPrice(Bridge.Player.localPlayer())
                    end
                    Bridge.UI.setText(_eqHintText,
                        UiKit.RarityColor(rarity, item.name)
                        .. "  " .. UiKit.Color("gold", shownPrice .. "G")
                        .. "  " .. UiKit.Color("textMain", descText or ""))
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
        UiKit.Color("textSub", "悬停任意商品查看详细属性；吞噬丹可永久吞噬一件装备"), 0.0106,
        Bridge.UI.Align.CENTER, gridW - 0.012, 0.018)
    Bridge.UI.setRelPos(_eqHintText, Bridge.UI.Anchor.CENTER, previewBox.root, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(_eqHintText, true)

    _eqShopPanel.setVisible(false)
    UiPool.register("eqshop", _eqShopModal, { layer = 2, group = "drawer", visible = false })
end

---打开装备商城（保留旧 openModal/toggleModal 名称作为别名）
function Shop.openEquipShop()
    if _eqShopModal == nil or _eqShopModal == 0 then
        Bridge.Player.msg(Bridge.Player.localPlayer(),
            Bridge.Util.colorText("ffcc00", "当前环境无法打开装备商城（可使用 -eqshop）。"), 4)
        return
    end
    if UiPool.open("eqshop") then
        Shop.refreshGold()
    end
end

function Shop.toggleEquipShop()
    if _eqShopModal == nil or _eqShopModal == 0 then
        Bridge.Player.msg(Bridge.Player.localPlayer(),
            Bridge.Util.colorText("ffcc00", "当前环境无法打开装备商城（可使用 -eqshop）。"), 4)
        return
    end
    if UiPool.toggle("eqshop") then
        Shop.refreshGold()
    end
end

---兼容旧入口：原药水商店点击现在打开装备商城
function Shop.openModal()
    Shop.openEquipShop()
end

function Shop.toggleModal()
    Shop.toggleEquipShop()
end

---购买同步回调：装备 / 吞噬丹
---@param p player
---@param payload string
local function handleBuy(p, payload)
    if p == nil or Defense.state.isGameOver then
        return
    end
    payload = tostring(payload or "")
    if payload == "pill" then
        Equipment.buyDevourPill(p)
        return
    end
    if string.sub(payload, 1, 3) == "eq:" then
        Equipment.buyFromShop(p, string.sub(payload, 4))
    end
end

function Shop.init()
    if _inited then
        return
    end
    _inited = true

    createShopBuilding()
    buildEquipShopModal()

    UiSync.register("buyItem", function(p, payload)
        handleBuy(p, payload)
    end)

    Bridge.onUnitSelected(function(unit, player)
        if player ~= nil and Bridge.Player.isLocal(player) and _shopUnit ~= nil and unit == _shopUnit then
            Shop.openEquipShop()
        end
    end)

    Bridge.Event.onChat("-eqshop", true, function(p)
        if Bridge.Player.isLocal(p) then
            Shop.toggleEquipShop()
        end
    end)
    Bridge.Event.onChat("-shop", true, function(p)
        if Bridge.Player.isLocal(p) then
            Shop.toggleEquipShop()
        end
    end)

    Bridge.Timer.every(0.15, Shop.refreshGold)
    Bridge.Log.info("[Shop] 装备商城（曜金黑曜抽屉 + 吞噬丹）初始化完成")
end

return Shop
