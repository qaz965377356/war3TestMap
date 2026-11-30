---军团强化模块
---玩家花费金币强化我方部队（AI 队友守卫/后勤造兵/AI 英雄，全队共享等级）
---三条强化线：攻击 / 生命 / 护甲；购买后立即对在场部队生效，后续出生/复活的部队自动继承
---属性应用由 ai_team.refreshFighterStats 基于 rec.stats 确定性重放（升级/复活不会丢失或叠加）
---UI 点击仅发同步消息（armyUpgrade），扣费与生效全部在同步回调中执行

local Core = require "core.init"
local Config = require "game.config"
local Defense = require "game.defense"
local AITeam = require "game.ai_team"
local UIStyle = require "game.ui_style"

---@class GameArmy
local Army = {}

local VFX_UPGRADE = [[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]]

---@type table[] 本地界面句柄
local _frames = {}
local _modal = nil
local _goldText = nil
---@type table<string, { root:any, level:any, cost:any }>
local _rows = {}
local _isOpen = false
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
        Core.Player.msg(p, Core.Util.colorText("ff9933", cfg.name .. "已达最高等级 Lv." .. cfg.max .. "！"), 4)
        return false
    end

    local cost = cfg.base + cfg.step * level
    if not Core.Player.spendGold(p, cost) then
        Core.Player.msg(p, Core.Util.colorText("ff6666", string.format("金币不足（需要 %d 金币）。", cost)), 4)
        return false
    end

    Defense.state.armyLevels[key] = level + 1

    -- 对全部在场部队立即生效（出生/复活/后续造兵由 ai_team 统一继承）
    AITeam.refreshAllFighters()

    local hx, hy = Config.base.x, Config.base.y
    Core.Effect.burst(VFX_UPGRADE, hx, hy)
    Core.Player.broadcast(
        Core.Util.colorText("66ff66", string.format("【军团强化】%s 花费 %d 金币将 %s 提升至 Lv.%d！全体友军部队 %s +%d！",
            Core.jass.GetPlayerName(p) or "?", cost, cfg.name, level + 1, cfg.name, cfg.per)),
        6
    )
    return true
end

---构建军团强化弹窗（默认隐藏）
local function buildModal()
    if not Core.UI.isAvailable() then
        Core.Log.warn("[Army] 当前环境不支持 DzFrame，军团强化仅支持指令模式")
        return
    end
    local gameUI = Core.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        Core.Log.warn("[Army] DzGetGameUI 返回空，跳过军团强化面板")
        return
    end

    _modal = track(Core.UI.createBackdrop(
        "army_modal",
        gameUI,
        UIStyle.PANEL_TEX,
        0.400, 0.300
    ))
    Core.UI.setAbsPos(_modal, Core.UI.Anchor.CENTER, 0.40, UIStyle.PANEL_CENTER_Y)
    Core.UI.setAlpha(_modal, UIStyle.PANEL_ALPHA)

    local title = track(Core.UI.createText("army_title", _modal,
        Core.Util.colorText(UIStyle.COLOR_TITLE, "军团强化"),
        UIStyle.FONT_TITLE, Core.UI.Align.CENTER, 0.380, 0.020))
    Core.UI.setRelPos(title, Core.UI.Anchor.TOP, _modal, Core.UI.Anchor.TOP, 0, -0.007)

    local subtitle = track(Core.UI.createText("army_subtitle", _modal,
        Core.Util.colorText(UIStyle.COLOR_DESC, "全队共享等级，强化 AI 部队与 AI 英雄"),
        UIStyle.FONT_DESC, Core.UI.Align.CENTER, 0.380, 0.014))
    Core.UI.setRelPos(subtitle, Core.UI.Anchor.TOP, _modal, Core.UI.Anchor.TOP, 0, -0.030)

    local divider = track(Core.UI.createBackdrop(
        "army_divider", _modal, UIStyle.DIVIDER_TEX, 0.372, 0.002))
    Core.UI.setRelPos(divider, Core.UI.Anchor.TOP, _modal, Core.UI.Anchor.TOP, 0, -0.046)
    Core.UI.setAlpha(divider, UIStyle.DIVIDER_ALPHA)

    _goldText = track(Core.UI.createText(
        "army_gold", _modal, "",
        UIStyle.FONT_SUB, Core.UI.Align.CENTER, 0.360, 0.016))
    Core.UI.setRelPos(_goldText, Core.UI.Anchor.TOP, _modal, Core.UI.Anchor.TOP, 0, -0.052)

    local keys = { "atk", "hp", "armor" }
    for i = 1, #keys do
        local key = keys[i]
        local cfg = Config.armyUpgrades[key]

        local rowBg = track(Core.UI.createBackdrop(
            "army_row_" .. key, _modal, UIStyle.ROW_TEX,
            UIStyle.ROW_W, UIStyle.ROW_H + 0.018))
        Core.UI.setRelPos(rowBg, Core.UI.Anchor.TOP_LEFT, _modal, Core.UI.Anchor.TOP_LEFT,
            0.020, -0.074 - (i - 1) * 0.058)
        Core.UI.setAlpha(rowBg, UIStyle.ROW_ALPHA)

        local icon = track(Core.UI.createBackdrop(
            "army_icon_" .. key, rowBg, cfg.icon, UIStyle.ICON_SIZE + 0.004, UIStyle.ICON_SIZE + 0.004))
        Core.UI.setRelPos(icon, Core.UI.Anchor.LEFT, rowBg, Core.UI.Anchor.LEFT, 0.006, 0)

        local name = track(Core.UI.createText("army_name_" .. key, rowBg,
            Core.Util.colorText(UIStyle.COLOR_TEXT, cfg.name), UIStyle.FONT_SUB, Core.UI.Align.LEFT, 0.130, 0.014))
        Core.UI.setRelPos(name, Core.UI.Anchor.TOP_LEFT, rowBg, Core.UI.Anchor.TOP_LEFT, 0.046, -0.004)

        local level = track(Core.UI.createText("army_level_" .. key, rowBg, "", 0.0088,
            Core.UI.Align.LEFT, 0.240, 0.013))
        Core.UI.setRelPos(level, Core.UI.Anchor.BOTTOM_LEFT, rowBg, Core.UI.Anchor.BOTTOM_LEFT, 0.046, 0.002)

        local cost = track(Core.UI.createText("army_cost_" .. key, rowBg, "", 0.0105,
            Core.UI.Align.RIGHT, 0.070, 0.016))
        Core.UI.setRelPos(cost, Core.UI.Anchor.RIGHT, rowBg, Core.UI.Anchor.RIGHT, -0.006, 0)

        local btn = Core.japi.DzCreateFrameByTagName("BUTTON", "army_btn_" .. key, rowBg, "", 0)
        if btn ~= nil and btn ~= 0 then
            track(btn)
            Core.japi.DzFrameSetSize(btn, 0.360, 0.052)
            if type(Core.japi.DzFrameSetAllPoints) == "function" then
                Core.japi.DzFrameSetAllPoints(btn, rowBg)
            end
            Core.UI.onEvent(btn, Core.UI.Event.CLICK, function()
                Core.Sync.send("armyUpgrade", key)
            end)
            Core.UI.onEvent(btn, Core.UI.Event.ENTER, function()
                Core.UI.setAlpha(rowBg, UIStyle.ROW_HOVER)
            end)
            Core.UI.onEvent(btn, Core.UI.Event.LEAVE, function()
                Core.UI.setAlpha(rowBg, UIStyle.ROW_ALPHA)
            end)
        end

        _rows[key] = { root = rowBg, level = level, cost = cost }
    end

    local closeBg = track(Core.UI.createBackdrop(
        "army_close_bg", _modal, UIStyle.ROW_TEX,
        UIStyle.CLOSE_W + 0.030, UIStyle.CLOSE_H))
    Core.UI.setRelPos(closeBg, Core.UI.Anchor.BOTTOM, _modal, Core.UI.Anchor.BOTTOM, 0, 0.009)
    Core.UI.setAlpha(closeBg, 235)

    local closeTxt = track(Core.UI.createText("army_close_txt", closeBg,
        Core.Util.colorText(UIStyle.COLOR_TITLE, "关闭"),
        UIStyle.FONT_SUB, Core.UI.Align.CENTER, UIStyle.CLOSE_W + 0.026, 0.024))
    Core.UI.setRelPos(closeTxt, Core.UI.Anchor.CENTER, closeBg, Core.UI.Anchor.CENTER, 0, 0)

    local closeBtn = Core.japi.DzCreateFrameByTagName("BUTTON", "army_close_btn", closeBg, "", 0)
    if closeBtn ~= nil and closeBtn ~= 0 then
        track(closeBtn)
        Core.japi.DzFrameSetSize(closeBtn, UIStyle.CLOSE_W + 0.030, UIStyle.CLOSE_H)
        if type(Core.japi.DzFrameSetAllPoints) == "function" then
            Core.japi.DzFrameSetAllPoints(closeBtn, closeBg)
        end
        Core.UI.onEvent(closeBtn, Core.UI.Event.CLICK, function()
            _isOpen = false
            Core.UI.setVisible(_modal, false)
        end)
    end

    Core.UI.setVisible(_modal, false)

    -- 打开期间定时刷新等级/费用/金币显示
    Core.Timer.every(0.15, function()
        if not _isOpen or _modal == nil or _modal == 0 then
            return
        end
        local lp = Core.jass.GetLocalPlayer()
        local gold = lp ~= nil and Core.Player.getGold(lp) or 0
        if _goldText ~= nil and _goldText ~= 0 then
            Core.japi.DzFrameSetText(_goldText, Core.Util.colorText("ffdd44", string.format("当前金币：%d", gold)))
        end
        for key in pairs(Config.armyUpgrades) do
            local row = _rows[key]
            if row ~= nil then
                local cfg = Config.armyUpgrades[key]
                local level = getLevel(key)
                if row.level ~= nil and row.level ~= 0 then
                    if level >= cfg.max then
                        Core.japi.DzFrameSetText(row.level, Core.Util.colorText("ffaa33",
                            string.format("Lv.%d（MAX）| %s +%d", level, cfg.name, cfg.per * level)))
                    else
                        Core.japi.DzFrameSetText(row.level, Core.Util.colorText("aaaaaa",
                            string.format("Lv.%d → %s +%d | %s", level, cfg.name, cfg.per * (level + 1), cfg.desc or "")))
                    end
                end
                if row.cost ~= nil and row.cost ~= 0 then
                    if level >= cfg.max then
                        Core.japi.DzFrameSetText(row.cost, Core.Util.colorText("ffaa33", "MAX"))
                    else
                        Core.japi.DzFrameSetText(row.cost, Core.Util.colorText("ffdd44", (cfg.base + cfg.step * level) .. " G"))
                    end
                end
            end
        end
    end)
end

---本机打开/关闭军团强化面板
function Army.toggleModal()
    if _modal == nil or _modal == 0 then
        Core.Player.msg(Core.jass.GetLocalPlayer(),
            Core.Util.colorText("ffcc00", "当前环境无法打开军团强化面板。"), 4)
        return
    end
    _isOpen = not _isOpen
    Core.UI.setVisible(_modal, _isOpen)
end

---初始化
function Army.init()
    if _inited then
        return
    end
    _inited = true

    Defense.state.armyLevels = Defense.state.armyLevels or { atk = 0, hp = 0, armor = 0 }
    buildModal()

    Core.Sync.on("armyUpgrade", function(p, payload)
        Army.upgrade(p, tostring(payload or ""))
    end)
    Core.Event.onChat("-army", true, function(p)
        Army.toggleModal()
    end)

    Core.Log.info("[Army] 军团强化初始化完成（攻击/生命/护甲三条线）")
end

return Army
