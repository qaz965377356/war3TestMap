---军团强化模块（「曜金黑曜」L2 抽屉 + 10 格可视化等级进度条）
---玩家花费金币强化我方部队（AI 队友守卫/后勤造兵/AI 英雄，全队共享等级）
---UI 点击仅发同步消息（armyUpgrade），扣费与生效全部在同步回调中执行

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local UiPool = require "ui.ui_pool"
local UiKit = require "ui.ui_kit"
local UiLayoutCfg = require "config.ui_layout_cfg"
local Config = require "config.init"
local Defense = require "modules.defense"
local AITeam = require "modules.ally_ai"

---@class GameArmy
local Army = {}

local VFX_UPGRADE = [[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]]

local _panel = nil
local _modal = nil
local _headerGoldText = nil
local _subGoldText = nil
local _rows = {}
local _inited = false

local function getLevel(key)
    return (Defense.state.armyLevels or {})[key] or 0
end

local function refreshModal()
    if not UiPool.isVisible("army") or _modal == nil or _modal == 0 then
        return
    end
    local lp = Bridge.Player.localPlayer()
    local gold = lp ~= nil and Bridge.Player.getGold(lp) or 0
    if _headerGoldText ~= nil then
        Bridge.UI.setText(_headerGoldText, UiKit.Color("gold", "金币 " .. gold .. " G"))
    end
    if _subGoldText ~= nil then
        Bridge.UI.setText(_subGoldText, UiKit.Color("gold", "当前金币 " .. gold .. " G"))
    end

    local keys = { "atk", "hp", "armor" }
    for idx = 1, #keys do
        local key = keys[idx]
        local row = _rows[key]
        if row ~= nil then
            local cfg = Config.armyUpgrades[key]
            local level = getLevel(key)
            local isMax = level >= cfg.max
            Bridge.UI.setText(row.lvLabel, UiKit.Color(isMax and "gold" or "cyan",
                string.format("Lv.%d / %d", level, cfg.max)))

            for p = 1, 10 do
                local pip = row.pips[p]
                if pip ~= nil then
                    Bridge.UI.setTexture(pip, p <= level and UiLayoutCfg.tex.barGold or UiLayoutCfg.tex.barTrack)
                end
            end

            if isMax then
                Bridge.UI.setText(row.desc,
                    UiKit.Color("ok", string.format("已满级 · 累计 %s +%d", cfg.name, cfg.per * level)))
                row.buyBtn.setText(UiKit.Color("gold", "已满级"))
                row.buyBtn.setEnabledStyle(false)
                if row.buy5Btn ~= nil then
                    row.buy5Btn.setText(UiKit.Color("textSub", "MAX"))
                    row.buy5Btn.setEnabledStyle(false)
                end
            else
                local cost = cfg.base + cfg.step * level
                local afford = gold >= cost
                Bridge.UI.setText(row.desc,
                    UiKit.Color("textSub", string.format("当前 +%d -> 下级 ", cfg.per * level))
                    .. UiKit.Color("ok", "+" .. cfg.per * (level + 1))
                    .. UiKit.Color("textSub", " · " .. (cfg.desc or "")))
                row.buyBtn.setText(afford
                    and Bridge.Util.colorText("fffdf5", "+1 · " .. cost .. "G")
                    or UiKit.Color("danger", "缺钱 " .. cost .. "G"))
                row.buyBtn.setEnabledStyle(afford)
                if row.buy5Btn ~= nil then
                    local remain = cfg.max - level
                    local batchN = math.min(5, remain)
                    row.buy5Btn.setText(UiKit.Color(afford and "gold" or "textSub", "×" .. batchN))
                    row.buy5Btn.setEnabledStyle(afford)
                end
            end
        end
    end
end

---批量执行强化（同步上下文，最多 maxTimes 级，直到金币不足或达满级）
---@param p player
---@param key string
---@param maxTimes integer|nil
---@return integer 实际升级次数
function Army.upgradeBatch(p, key, maxTimes)
    if p == nil or Defense.state.isGameOver then
        return 0
    end
    local cfg = Config.armyUpgrades[key]
    if cfg == nil then
        return 0
    end
    Defense.state.armyLevels = Defense.state.armyLevels or { atk = 0, hp = 0, armor = 0 }
    local limit = math.max(1, math.min(cfg.max, math.floor(tonumber(maxTimes) or 1)))
    local done = 0
    local totalCost = 0

    for _ = 1, limit do
        local level = getLevel(key)
        if level >= cfg.max then
            if done == 0 then
                Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", cfg.name .. "已达最高等级 Lv." .. cfg.max .. "！"), 4)
            end
            break
        end
        local cost = cfg.base + cfg.step * level
        if not Bridge.Player.spendGold(p, cost) then
            if done == 0 then
                Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", string.format("金币不足（需要 %d 金币）。", cost)), 4)
            end
            break
        end
        Defense.state.armyLevels[key] = level + 1
        totalCost = totalCost + cost
        done = done + 1
    end

    if done <= 0 then
        return 0
    end

    AITeam.refreshAllFighters()
    local okCmd, Commands = pcall(require, "modules.commands")
    if okCmd and type(Commands) == "table" and type(Commands.refreshAllTowers) == "function" then
        Commands.refreshAllTowers(false)
    end
    local newLevel = getLevel(key)
    local hx, hy = Config.base.x, Config.base.y
    Bridge.Effect.burst(VFX_UPGRADE, hx, hy)
    Bridge.Player.broadcast(
        Bridge.Util.colorText("66ff66", string.format("【军团强化】%s 花费 %d 金币连升 %d 级将 %s 提升至 Lv.%d！全体友军部队与防御塔 %s +%d！",
            Bridge.Player.name(p) or "?", totalCost, done, cfg.name, newLevel, cfg.name, cfg.per * done)),
        6
    )
    return done
end

---执行一次强化（同步上下文，兼容既有调用）
function Army.upgrade(p, key)
    return Army.upgradeBatch(p, key, 1) > 0
end

---构建军团强化抽屉（默认隐藏）
local function buildModal()
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[Army] 当前环境不支持 DzFrame，军团强化仅支持指令模式")
        return
    end

    _panel = UiKit.CreatePanel({
        name = "army_modal",
        w = 0.540,
        h = 0.335,
        pos = { anchor = Bridge.UI.Anchor.CENTER, x = 0.40, y = 0.358 },
        drawerTab = "army",
        closable = true,
    })
    _modal = _panel.root
    _panel.onClose(function()
        UiPool.close("army")
    end)

    _headerGoldText = Bridge.UI.createText("army_header_gold", _panel.headerBar, "", 0.0108,
        Bridge.UI.Align.RIGHT, 0.120, 0.020)
    Bridge.UI.setRelPos(_headerGoldText, Bridge.UI.Anchor.RIGHT, _panel.headerBar, Bridge.UI.Anchor.RIGHT, -0.036, 0)
    Bridge.UI.setIgnoreTrackEvents(_headerGoldText, true)

    local subtitle = Bridge.UI.createText("army_subtitle", _modal,
        UiKit.Color("textSub", "全队共享等级 · 立即生效于全部 AI 部队、AI 英雄与防御箭塔"),
        0.0108, Bridge.UI.Align.LEFT, 0.360, 0.016)
    Bridge.UI.setRelPos(subtitle, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT, 0.014, -0.041)
    Bridge.UI.setIgnoreTrackEvents(subtitle, true)

    _subGoldText = Bridge.UI.createText("army_sub_gold", _modal, "", 0.0110,
        Bridge.UI.Align.RIGHT, 0.140, 0.016)
    Bridge.UI.setRelPos(_subGoldText, Bridge.UI.Anchor.TOP_RIGHT, _modal, Bridge.UI.Anchor.TOP_RIGHT, -0.014, -0.041)
    Bridge.UI.setIgnoreTrackEvents(_subGoldText, true)

    local keys = { "atk", "hp", "armor" }
    for i = 1, #keys do
        local key = keys[i]
        local cfg = Config.armyUpgrades[key]

        local rowBox = UiKit.CreateBox({
            name = "army_row_" .. key,
            parent = _modal,
            w = 0.512,
            h = 0.078,
            borderTex = UiLayoutCfg.tex.borderSlate,
            fillTex = UiLayoutCfg.tex.fillSlate,
            inset = 0.0014,
        })
        Bridge.UI.setRelPos(rowBox.root, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT,
            0.014, -0.064 - (i - 1) * 0.086)

        local iconBox = UiKit.CreateBox({
            name = "army_ibox_" .. key,
            parent = rowBox.root,
            w = 0.046,
            h = 0.046,
            borderTex = UiLayoutCfg.tex.borderGold,
            fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0015,
            ignoreTrack = true,
        })
        Bridge.UI.setRelPos(iconBox.root, Bridge.UI.Anchor.LEFT, rowBox.root, Bridge.UI.Anchor.LEFT, 0.010, 0)

        local icon = Bridge.UI.createBackdrop("army_icon_" .. key, iconBox.root, cfg.icon, 0.040, 0.040)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.CENTER, iconBox.root, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local name = Bridge.UI.createText("army_name_" .. key, rowBox.root,
            UiKit.Color("textMain", cfg.name), 0.0130, Bridge.UI.Align.LEFT, 0.180, 0.018)
        Bridge.UI.setRelPos(name, Bridge.UI.Anchor.TOP_LEFT, rowBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.066, -0.009)
        Bridge.UI.setIgnoreTrackEvents(name, true)

        local lvLabel = Bridge.UI.createText("army_lv_" .. key, rowBox.root, "Lv.0 / 10", 0.0112,
            Bridge.UI.Align.RIGHT, 0.120, 0.016)
        Bridge.UI.setRelPos(lvLabel, Bridge.UI.Anchor.TOP_LEFT, rowBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.262, -0.010)
        Bridge.UI.setIgnoreTrackEvents(lvLabel, true)

        -- 10 格等级进度条
        local pips = {}
        local pipW, pipGap = 0.028, 0.004
        for p = 1, 10 do
            local pip = Bridge.UI.createBackdrop("army_pip_" .. key .. "_" .. p, rowBox.root,
                UiLayoutCfg.tex.barTrack, pipW, 0.007)
            Bridge.UI.setRelPos(pip, Bridge.UI.Anchor.TOP_LEFT, rowBox.root, Bridge.UI.Anchor.TOP_LEFT,
                0.066 + (p - 1) * (pipW + pipGap), -0.033)
            Bridge.UI.setIgnoreTrackEvents(pip, true)
            pips[p] = pip
        end

        local desc = Bridge.UI.createText("army_level_" .. key, rowBox.root, "", 0.0108,
            Bridge.UI.Align.LEFT, 0.320, 0.018)
        Bridge.UI.setRelPos(desc, Bridge.UI.Anchor.BOTTOM_LEFT, rowBox.root, Bridge.UI.Anchor.BOTTOM_LEFT, 0.066, 0.010)
        Bridge.UI.setIgnoreTrackEvents(desc, true)

        local buyBtn = UiKit.CreateButton({
            name = "army_btn_" .. key,
            parent = rowBox.root,
            w = 0.088,
            h = 0.036,
            text = "升级",
            fontSize = 0.0106,
            style = "gold",
            onClick = function()
                UiSync.request("armyUpgrade", key .. ":1")
            end,
        })
        Bridge.UI.setRelPos(buyBtn.root, Bridge.UI.Anchor.RIGHT, rowBox.root, Bridge.UI.Anchor.RIGHT, -0.048, 0)

        local buy5Btn = UiKit.CreateButton({
            name = "army_btn5_" .. key,
            parent = rowBox.root,
            w = 0.036,
            h = 0.036,
            text = "×5",
            fontSize = 0.0104,
            style = "slate",
            onClick = function()
                UiSync.request("armyUpgrade", key .. ":5")
            end,
        })
        Bridge.UI.setRelPos(buy5Btn.root, Bridge.UI.Anchor.RIGHT, rowBox.root, Bridge.UI.Anchor.RIGHT, -0.008, 0)

        _rows[key] = { root = rowBox.root, lvLabel = lvLabel, pips = pips, desc = desc, buyBtn = buyBtn, buy5Btn = buy5Btn }
    end

    _panel.setVisible(false)
    UiPool.register("army", _modal, { layer = 2, group = "drawer", visible = false })

    Bridge.Timer.every(0.15, refreshModal)
end

---显式打开军团强化（抽屉页签切换用）
function Army.openModal()
    if _modal == nil or _modal == 0 then
        Bridge.Player.msg(Bridge.Player.localPlayer(), Bridge.Util.colorText("ffcc00", "当前环境无法打开军团面板，请输入 -army atk/hp/armor。"), 4)
        return
    end
    if UiPool.open("army") then
        refreshModal()
    end
end

function Army.toggleModal()
    if _modal == nil or _modal == 0 then
        Bridge.Player.msg(Bridge.Player.localPlayer(), Bridge.Util.colorText("ffcc00", "当前环境无法打开军团面板，请输入 -army atk/hp/armor。"), 4)
        return
    end
    if UiPool.toggle("army") then
        refreshModal()
    end
end

function Army.init()
    if _inited then
        return
    end
    _inited = true

    buildModal()

    UiSync.register("armyUpgrade", function(p, payload)
        local raw = tostring(payload or "")
        local key, cnt = string.match(raw, "^(%a+):(%d+)$")
        if key ~= nil then
            Army.upgradeBatch(p, key, tonumber(cnt) or 1)
        else
            Army.upgrade(p, raw)
        end
    end)

    Bridge.Event.onChat("-army", false, function(p, msg)
        local key = string.match(msg, "%-army%s+(%a+)")
        if key == "atk" or key == "hp" or key == "armor" then
            Army.upgrade(p, key)
            return
        end
        if Bridge.Player.isLocal(p) then
            Army.toggleModal()
        end
    end)

    Bridge.Log.info("[Army] 军团强化（曜金黑曜抽屉）初始化完成")
end

return Army
