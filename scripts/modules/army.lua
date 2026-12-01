---军团强化模块
---玩家花费金币强化我方部队（AI 队友守卫/后勤造兵/AI 英雄，全队共享等级）
---三条强化线：攻击 / 生命 / 护甲；购买后立即对在场部队生效，后续出生/复活的部队自动继承
---属性应用由 ai_team.refreshFighterStats 基于 rec.stats 确定性重放（升级/复活不会丢失或叠加）
---UI 点击仅发同步消息（armyUpgrade），扣费与生效全部在同步回调中执行

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local UiPool = require "ui.ui_pool"
local Config = require "config.init"
local Defense = require "modules.defense"
local AITeam = require "modules.ally_ai"
local UIStyle = require "ui.ui_style"

---@class GameArmy
local Army = {}

local VFX_UPGRADE = [[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]]

---@type table[] 本地界面句柄
local _frames = {}
local _modal = nil
local _goldText = nil
---@type table<string, { root:any, level:any, cost:any }>
local _rows = {}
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

---获取强化等级（ Defense.state 全队共享）
---@param key string atk/hp/armor
---@return integer
local function getLevel(key)
    return (Defense.state.armyLevels or {})[key] or 0
end

---获取下一级费用
---@param key string
---@return integer
local function getCost(key)
    local cfg = Config.armyUpgrades[key]
    return cfg.base + cfg.step * getLevel(key)
end

---执行一次强化（同步上下文）
---@param p player 付费玩家
---@param key string atk/hp/armor
---@return boolean 是否成功
function Army.upgrade(p, key)
    if p == nil or Defense.state.isGameOver then
        return false
    end
    local cfg = Config.armyUpgrades[key]
    if cfg == nil then
        return false
    end
    Defense.state.armyLevels = Defense.state.armyLevels or { atk = 0, hp = 0, armor = 0 }
    local level = getLevel(key)
    if level >= cfg.max then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", cfg.name .. "已达最高等级 Lv." .. cfg.max .. "！"), 4)
        return false
    end

    local cost = cfg.base + cfg.step * level
    if not Bridge.Player.spendGold(p, cost) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", string.format("金币不足（需要 %d 金币）。", cost)), 4)
        return false
    end

    Defense.state.armyLevels[key] = level + 1

    -- 对全部在场部队立即生效（出生/复活/后续造兵由 ai_team 统一继承）
    AITeam.refreshAllFighters()

    local hx, hy = Config.base.x, Config.base.y
    Bridge.Effect.burst(VFX_UPGRADE, hx, hy)
    Bridge.Player.broadcast(
        Bridge.Util.colorText("66ff66", string.format("【军团强化】%s 花费 %d 金币将 %s 提升至 Lv.%d！全体友军部队 %s +%d！",
            Bridge.Player.name(p) or "?", cost, cfg.name, level + 1, cfg.name, cfg.per)),
        6
    )
    return true
end

---构建军团强化弹窗（默认隐藏）
local function buildModal()
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[Army] 当前环境不支持 DzFrame，军团强化仅支持指令模式")
        return
    end
    local gameUI = Bridge.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        Bridge.Log.warn("[Army] DzGetGameUI 返回空，跳过军团强化面板")
        return
    end

    _modal = track(Bridge.UI.createBackdrop(
        "army_modal",
        gameUI,
        UIStyle.PANEL_TEX,
        0.400, 0.300
    ))
    Bridge.UI.setAbsPos(_modal, Bridge.UI.Anchor.CENTER, 0.40, UIStyle.PANEL_CENTER_Y)
    Bridge.UI.setAlpha(_modal, UIStyle.PANEL_ALPHA)

    local title = track(Bridge.UI.createText("army_title", _modal,
        Bridge.Util.colorText(UIStyle.COLOR_TITLE, "军团强化"),
        UIStyle.FONT_TITLE, Bridge.UI.Align.CENTER, 0.380, 0.020))
    Bridge.UI.setRelPos(title, Bridge.UI.Anchor.TOP, _modal, Bridge.UI.Anchor.TOP, 0, -0.007)
    Bridge.UI.setIgnoreTrackEvents(title, true)

    local subtitle = track(Bridge.UI.createText("army_subtitle", _modal,
        Bridge.Util.colorText(UIStyle.COLOR_DESC, "全队共享等级，强化 AI 部队与 AI 英雄"),
        UIStyle.FONT_DESC, Bridge.UI.Align.CENTER, 0.380, 0.014))
    Bridge.UI.setRelPos(subtitle, Bridge.UI.Anchor.TOP, _modal, Bridge.UI.Anchor.TOP, 0, -0.030)
    Bridge.UI.setIgnoreTrackEvents(subtitle, true)

    local divider = track(Bridge.UI.createBackdrop(
        "army_divider", _modal, UIStyle.DIVIDER_TEX, 0.372, 0.002))
    Bridge.UI.setRelPos(divider, Bridge.UI.Anchor.TOP, _modal, Bridge.UI.Anchor.TOP, 0, -0.046)
    Bridge.UI.setAlpha(divider, UIStyle.DIVIDER_ALPHA)
    Bridge.UI.setIgnoreTrackEvents(divider, true)

    _goldText = track(Bridge.UI.createText(
        "army_gold", _modal, "",
        UIStyle.FONT_SUB, Bridge.UI.Align.CENTER, 0.360, 0.016))
    Bridge.UI.setRelPos(_goldText, Bridge.UI.Anchor.TOP, _modal, Bridge.UI.Anchor.TOP, 0, -0.052)
    Bridge.UI.setIgnoreTrackEvents(_goldText, true)

    local keys = { "atk", "hp", "armor" }
    for i = 1, #keys do
        local key = keys[i]
        local cfg = Config.armyUpgrades[key]

        local rowBg = track(Bridge.UI.createBackdrop(
            "army_row_" .. key, _modal, UIStyle.ROW_TEX,
            UIStyle.ROW_W, UIStyle.ROW_H + 0.018))
        Bridge.UI.setRelPos(rowBg, Bridge.UI.Anchor.TOP_LEFT, _modal, Bridge.UI.Anchor.TOP_LEFT,
            0.020, -0.074 - (i - 1) * 0.058)
        Bridge.UI.setAlpha(rowBg, UIStyle.ROW_ALPHA)

        local icon = track(Bridge.UI.createBackdrop(
            "army_icon_" .. key, rowBg, cfg.icon, UIStyle.ICON_SIZE + 0.004, UIStyle.ICON_SIZE + 0.004))
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.LEFT, rowBg, Bridge.UI.Anchor.LEFT, 0.006, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)

        local name = track(Bridge.UI.createText("army_name_" .. key, rowBg,
            Bridge.Util.colorText(UIStyle.COLOR_TEXT, cfg.name), UIStyle.FONT_SUB, Bridge.UI.Align.LEFT, 0.130, 0.014))
        Bridge.UI.setRelPos(name, Bridge.UI.Anchor.TOP_LEFT, rowBg, Bridge.UI.Anchor.TOP_LEFT, 0.046, -0.004)
        Bridge.UI.setIgnoreTrackEvents(name, true)

        local level = track(Bridge.UI.createText("army_level_" .. key, rowBg, "", 0.0088,
            Bridge.UI.Align.LEFT, 0.240, 0.013))
        Bridge.UI.setRelPos(level, Bridge.UI.Anchor.BOTTOM_LEFT, rowBg, Bridge.UI.Anchor.BOTTOM_LEFT, 0.046, 0.002)
        Bridge.UI.setIgnoreTrackEvents(level, true)

        local cost = track(Bridge.UI.createText("army_cost_" .. key, rowBg, "", 0.0105,
            Bridge.UI.Align.RIGHT, 0.070, 0.016))
        Bridge.UI.setRelPos(cost, Bridge.UI.Anchor.RIGHT, rowBg, Bridge.UI.Anchor.RIGHT, -0.006, 0)
        Bridge.UI.setIgnoreTrackEvents(cost, true)

        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "army_btn_" .. key, rowBg, "", 0)
        if btn ~= nil and btn ~= 0 then
            track(btn)
            Bridge.japi.DzFrameSetSize(btn, 0.360, 0.052)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, rowBg)
            end
            Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
                UiSync.request("armyUpgrade", key)
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                Bridge.UI.setAlpha(rowBg, UIStyle.ROW_HOVER)
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                Bridge.UI.setAlpha(rowBg, UIStyle.ROW_ALPHA)
            end)
        end

        _rows[key] = { root = rowBg, level = level, cost = cost }
    end

    local closeBg = track(Bridge.UI.createBackdrop(
        "army_close_bg", _modal, UIStyle.ROW_TEX,
        UIStyle.CLOSE_W + 0.030, UIStyle.CLOSE_H))
    Bridge.UI.setRelPos(closeBg, Bridge.UI.Anchor.BOTTOM, _modal, Bridge.UI.Anchor.BOTTOM, 0, 0.009)
    Bridge.UI.setAlpha(closeBg, 235)

    local closeTxt = track(Bridge.UI.createText("army_close_txt", closeBg,
        Bridge.Util.colorText(UIStyle.COLOR_TITLE, "关闭"),
        UIStyle.FONT_SUB, Bridge.UI.Align.CENTER, UIStyle.CLOSE_W + 0.026, 0.024))
    Bridge.UI.setRelPos(closeTxt, Bridge.UI.Anchor.CENTER, closeBg, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(closeTxt, true)

    local closeBtn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "army_close_btn", closeBg, "", 0)
    if closeBtn ~= nil and closeBtn ~= 0 then
        track(closeBtn)
        Bridge.japi.DzFrameSetSize(closeBtn, UIStyle.CLOSE_W + 0.030, UIStyle.CLOSE_H)
        if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
            Bridge.japi.DzFrameSetAllPoints(closeBtn, closeBg)
        end
        Bridge.UI.onEvent(closeBtn, Bridge.UI.Event.CLICK, function()
            UiPool.close("army")
        end)
    end

    Bridge.UI.setVisible(_modal, false)
    UiPool.register("army", _modal, { layer = 2, group = "drawer", visible = false })

    -- 打开期间定时刷新等级/费用/金币显示
    Bridge.Timer.every(0.15, function()
        if not UiPool.isVisible("army") or _modal == nil or _modal == 0 then
            return
        end
        local lp = Bridge.Player.localPlayer()
        local gold = lp ~= nil and Bridge.Player.getGold(lp) or 0
        if _goldText ~= nil and _goldText ~= 0 then
            Bridge.japi.DzFrameSetText(_goldText, Bridge.Util.colorText("ffdd44", string.format("当前金币：%d", gold)))
        end
        for _, key in ipairs({ "atk", "hp", "armor" }) do -- 有序遍历（防异步铁律）
            local row = _rows[key]
            if row ~= nil then
                local cfg = Config.armyUpgrades[key]
                local level = getLevel(key)
                if row.level ~= nil and row.level ~= 0 then
                    if level >= cfg.max then
                        Bridge.japi.DzFrameSetText(row.level, Bridge.Util.colorText("ffaa33",
                            string.format("Lv.%d（MAX）| %s +%d", level, cfg.name, cfg.per * level)))
                    else
                        Bridge.japi.DzFrameSetText(row.level, Bridge.Util.colorText("aaaaaa",
                            string.format("Lv.%d → %s +%d | %s", level, cfg.name, cfg.per * (level + 1), cfg.desc or "")))
                    end
                end
                if row.cost ~= nil and row.cost ~= 0 then
                    if level >= cfg.max then
                        Bridge.japi.DzFrameSetText(row.cost, Bridge.Util.colorText("ffaa33", "MAX"))
                    else
                        Bridge.japi.DzFrameSetText(row.cost, Bridge.Util.colorText("ffdd44", (cfg.base + cfg.step * level) .. " G"))
                    end
                end
            end
        end
    end)
end

---本机打开/关闭军团强化面板
function Army.toggleModal()
    if _modal == nil or _modal == 0 then
        Bridge.Player.msg(Bridge.Player.localPlayer(),
            Bridge.Util.colorText("ffcc00", "当前环境无法打开军团强化面板。"), 4)
        return
    end
    UiPool.toggle("army")
end

---初始化
function Army.init()
    if _inited then
        return
    end
    _inited = true

    Defense.state.armyLevels = Defense.state.armyLevels or { atk = 0, hp = 0, armor = 0 }
    buildModal()

    UiSync.register("armyUpgrade", function(p, payload)
        Army.upgrade(p, tostring(payload or ""))
    end)
    Bridge.Event.onChat("-army", true, function(p)
        if Bridge.Player.isLocal(p) then
            Army.toggleModal()
        end
    end)

    Bridge.Log.info("[Army] 军团强化初始化完成（攻击/生命/护甲三条线）")
end

return Army
