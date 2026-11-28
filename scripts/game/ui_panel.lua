---左侧战术指令 UI 面板、悬浮提示框与玩法说明弹窗模块
---交互点击通过 Core.Sync.send 广播后同步执行；折叠、弹窗与刷新严格仅修改本机 UI 展示

local Core = require "core.init"
local Config = require "game.config"
local Defense = require "game.defense"
local Hero = require "game.hero"
local Waves = require "game.waves"

---@class GameUIPanel
local UIPanel = {}

local PANEL_W = 0.128
local PANEL_FULL_H = 0.242
local PANEL_MINI_H = 0.028

---@type CoreActionButton[]
local _buttons = {}
---@type string|nil 仅本机 UI 悬停态，禁止被同步游戏逻辑读取
local _hoveredId = nil
local _isCollapsed = false
local _isHelpOpen = false

local _panelBg = nil
local _contentBox = nil
local _collapseBtn = nil
local _collapseText = nil
local _tipBg = nil
local _tipTitle = nil
local _tipBody = nil
local _helpBg = nil

local _tooltipBuilders = {}

---构造本地帮助弹窗的正文说明
---@return string
local function buildHelpContent()
    return table.concat({
        "|cffffcc00【胜利目标】|r|n保护基地城堡（3000 生命），抵御三路 5 波亡灵并击败第 5 波恐惧魔王 BOSS。",
        "|n|n|cff66ccff【英雄自定义技能 · 烈阳星术师】|r",
        "|n|cffff9933[Q] 炽焰陨星|r：天火坠落爆裂 + 4 圈螺旋烈焰 + 3 跳焦土灼烧（冷却 6s / 耗蓝 45）",
        "|n|cff66ddff[W] 极寒星阵|r：六芒冰阵 + 4 波暴雪 40% 减速 + 终结冰晶碎裂（冷却 8s / 耗蓝 55）",
        "|n|cff66ff88[E] 圣炎灵盾|r：立即回血 +6护甲 +20%移速，4 颗凤凰火球环绕灼烧 5s（冷却 11s / 耗蓝 50）",
        "|n|cffffdd44[R] 星辰天罚|r：2.6 秒星陨天雷火柱轰击 + 终焉超新星大爆裂（冷却 22s / 耗蓝 100）",
        "|n|n|cffcccccc【快捷键备用指令】|r|n-hg 回城  |  -up 强化属性  |  -tower 建塔  |  -repair 修基地  |  -next 立即出怪",
    })
end

---仅获取指定玩家当前已建箭塔数量（与 Commands.getTowerCount 一致，避免模块循环依赖）
---@param p player|nil
---@return integer
local function getBuiltTowerCount(p)
    if p == nil then
        return 0
    end
    local pid = Core.jass.GetPlayerId(p)
    return Defense.state.playerBuiltTowers[pid] or 0
end

---获取下一座箭塔费用
---@param p player|nil
---@return integer
local function getNextTowerCost(p)
    return Config.costs.towerBase + getBuiltTowerCount(p) * Config.costs.towerStep
end

---更新右侧悬浮提示内容
---@param lp player|nil 本地玩家
local function updateHoveredTooltip(lp)
    if _hoveredId == nil or _tipBg == nil then
        return
    end
    local builder = _tooltipBuilders[_hoveredId]
    if builder == nil then
        return
    end
    local title, body = builder(lp)
    Core.japi.DzFrameSetText(_tipTitle, title)
    Core.japi.DzFrameSetText(_tipBody, body)
end

---根据当前状态刷新左侧面板各按钮动态文本与颜色（仅操作本地 UI）
---@return boolean|nil
local function refreshPanel()
    if _panelBg == nil then
        return false
    end

    local lp = Core.jass.GetLocalPlayer()
    local gold = lp ~= nil and Core.Player.getGold(lp) or 0
    local hero = Hero.get(lp)
    local heroAlive = Core.Unit.isAlive(hero)
    local gameOver = Defense.state.isGameOver

    -- 1. 回城
    local btnRecall = _buttons[1]
    if btnRecall ~= nil then
        local ok = (not gameOver) and heroAlive
        btnRecall.setSubText(ok and "|cff66ccff传送回基地 (-hg)|r" or "|cff999999英雄复活中...|r")
        btnRecall.setEnabledStyle(ok)
    end

    -- 2. 强化属性
    local btnUp = _buttons[2]
    if btnUp ~= nil then
        local upCost = Hero.getUpgradeCost(lp)
        local upCnt = Hero.getUpgradeCount(lp)
        local ok = (not gameOver) and heroAlive and gold >= upCost
        local color = (not gameOver and heroAlive) and (gold >= upCost and "66ff66" or "ff6666") or "999999"
        btnUp.setSubText(Core.Util.colorText(color, string.format("%dG | 第%d层 (+%d)", upCost, upCnt, Config.costs.upgradeAmount)))
        btnUp.setEnabledStyle(ok)
    end

    -- 3. 建造箭塔
    local btnTower = _buttons[3]
    if btnTower ~= nil then
        local tCnt = getBuiltTowerCount(lp)
        local tMax = Config.costs.maxTowersPerPlayer
        local tCost = getNextTowerCost(lp)
        if tCnt >= tMax then
            btnTower.setSubText(Core.Util.colorText("ffaa33", string.format("已满 %d/%d 座", tCnt, tMax)))
            btnTower.setEnabledStyle(false)
        else
            local ok = (not gameOver) and heroAlive and gold >= tCost
            local color = (not gameOver and heroAlive) and (gold >= tCost and "66ff66" or "ff6666") or "999999"
            btnTower.setSubText(Core.Util.colorText(color, string.format("%dG | %d/%d 座", tCost, tCnt, tMax)))
            btnTower.setEnabledStyle(ok)
        end
    end

    -- 4. 修理基地
    local btnRepair = _buttons[4]
    if btnRepair ~= nil then
        local base = Defense.state.baseUnit
        local rCost = Config.costs.repairBase
        if not Core.Unit.isAlive(base) then
            btnRepair.setSubText(Core.Util.colorText("999999", "基地已摧毁"))
            btnRepair.setEnabledStyle(false)
        elseif Core.Unit.getHp(base) >= Core.Unit.getMaxHp(base) - 1 then
            btnRepair.setSubText(Core.Util.colorText("aaaaaa", string.format("%dG | 已满血", rCost)))
            btnRepair.setEnabledStyle(false)
        else
            local ok = (not gameOver) and gold >= rCost
            local color = ok and "66ff66" or "ff6666"
            btnRepair.setSubText(Core.Util.colorText(color, string.format("%dG | +%d HP", rCost, Config.costs.repairAmount)))
            btnRepair.setEnabledStyle(ok)
        end
    end

    -- 5. 提前出怪
    local btnNext = _buttons[5]
    if btnNext ~= nil then
        local counting = Waves.isCountingDown()
        if counting then
            btnNext.setSubText(Core.Util.colorText("66ddff", string.format("点击提前开波 +%dG", Config.costs.skipWaveBonus)))
            btnNext.setEnabledStyle(true)
        else
            btnNext.setSubText(Core.Util.colorText("999999", "战斗进行中"))
            btnNext.setEnabledStyle(false)
        end
    end

    -- 6. 玩法说明
    local btnHelp = _buttons[6]
    if btnHelp ~= nil then
        btnHelp.setSubText(_isHelpOpen and "|cffffcc00点击关闭详情|r" or "|cffcccccc技能/数值/指令|r")
        btnHelp.setEnabledStyle(true)
    end

    if _hoveredId ~= nil then
        updateHoveredTooltip(lp)
    end

    if gameOver then
        return false
    end
end

---构建居中玩法说明弹窗
---@param gameUI any
local function createHelpModal(gameUI)
    local modalTex = [[UI\Widgets\EscMenu\Human\human-options-menu-background.blp]]
    local btnTex = [[UI\Widgets\Console\Human\human-inventory-slotfiller.blp]]

    _helpBg = Core.UI.createBackdrop("def_help_modal", gameUI, modalTex, 0.34, 0.27)
    Core.UI.setAbsPos(_helpBg, Core.UI.Anchor.CENTER, 0.40, 0.34)
    Core.UI.setAlpha(_helpBg, 245)

    local helpTitle = Core.UI.createText(
        "def_help_title",
        _helpBg,
        "|cffffcc00烈阳守望 · 玩法与技能说明|r",
        0.013,
        Core.UI.Align.CENTER,
        0.31,
        0.022
    )
    Core.UI.setRelPos(helpTitle, Core.UI.Anchor.TOP, _helpBg, Core.UI.Anchor.TOP, 0, -0.012)

    local helpBody = Core.UI.createText(
        "def_help_body",
        _helpBg,
        buildHelpContent(),
        0.0098,
        Core.UI.Align.LEFT_TOP,
        0.308,
        0.195
    )
    Core.UI.setRelPos(helpBody, Core.UI.Anchor.TOP_LEFT, _helpBg, Core.UI.Anchor.TOP_LEFT, 0.016, -0.038)

    local closeBg = Core.UI.createBackdrop("def_help_close_bg", _helpBg, btnTex, 0.085, 0.024)
    Core.UI.setRelPos(closeBg, Core.UI.Anchor.BOTTOM, _helpBg, Core.UI.Anchor.BOTTOM, 0, 0.012)
    Core.UI.setAlpha(closeBg, 235)

    local closeTxt = Core.UI.createText("def_help_close_txt", closeBg, "|cffffcc00关闭窗口|r", 0.011, Core.UI.Align.CENTER, 0.08, 0.02)
    Core.UI.setRelPos(closeTxt, Core.UI.Anchor.CENTER, closeBg, Core.UI.Anchor.CENTER, 0, 0)

    local closeBtn = Core.japi.DzCreateFrameByTagName("BUTTON", "def_help_close_btn", closeBg, "", 0)
    if closeBtn ~= nil and closeBtn ~= 0 then
        Core.japi.DzFrameSetSize(closeBtn, 0.085, 0.024)
        if type(Core.japi.DzFrameSetAllPoints) == "function" then
            Core.japi.DzFrameSetAllPoints(closeBtn, closeBg)
        else
            Core.UI.setRelPos(closeBtn, Core.UI.Anchor.CENTER, closeBg, Core.UI.Anchor.CENTER, 0, 0)
        end
        Core.UI.onEvent(closeBtn, Core.UI.Event.CLICK, function()
            _isHelpOpen = false
            Core.UI.setVisible(_helpBg, false)
        end)
    end

    Core.UI.setVisible(_helpBg, false)
end

---构建右侧悬浮提示窗
---@param gameUI any
local function createTooltipWindow(gameUI)
    local tipTex = [[UI\Widgets\ToolTips\Human\human-tooltip-background.blp]]
    _tipBg = Core.UI.createBackdrop("def_ui_tip", gameUI, tipTex, 0.18, 0.092)
    Core.UI.setAbsPos(_tipBg, Core.UI.Anchor.TOP_LEFT, 0.138, 0.445)
    Core.UI.setAlpha(_tipBg, 240)

    _tipTitle = Core.UI.createText("def_ui_tip_title", _tipBg, "", 0.0115, Core.UI.Align.LEFT, 0.164, 0.018)
    Core.UI.setRelPos(_tipTitle, Core.UI.Anchor.TOP_LEFT, _tipBg, Core.UI.Anchor.TOP_LEFT, 0.008, -0.008)

    _tipBody = Core.UI.createText("def_ui_tip_body", _tipBg, "", 0.0096, Core.UI.Align.LEFT_TOP, 0.164, 0.058)
    Core.UI.setRelPos(_tipBody, Core.UI.Anchor.TOP_LEFT, _tipBg, Core.UI.Anchor.TOP_LEFT, 0.008, -0.028)

    Core.UI.setVisible(_tipBg, false)
end

---注册各个按钮对应的悬浮说明文本构造器
local function initTooltipBuilders()
    _tooltipBuilders = {
        recall = function()
            return "|cffffcc00英雄回城 [-hg]|r",
                "免费将你的英雄立刻传送回基地前方并拉回镜头。|n基地告急或清线后可快速回防补给。"
        end,
        upgrade = function(lp)
            local cost = Hero.getUpgradeCost(lp)
            return "|cffffcc00强化属性 [-up]|r",
                string.format(
                    "花费 %d 金币提升全属性 +%d，并立即恢复 %d 生命与 %d 魔法。|n智力会直接大幅强化 Q/W/E/R 技能威力！",
                    cost, Config.costs.upgradeAmount, Config.costs.upgradeHealHp, Config.costs.upgradeHealMp
                )
        end,
        tower = function(lp)
            local cost = getNextTowerCost(lp)
            local cnt = getBuiltTowerCount(lp)
            return "|cffffcc00建造箭塔 [-tower]|r",
                string.format(
                    "花费 %d 金币在英雄身旁建造高伤防御塔（已建 %d/%d 座）。|n箭塔阵亡后会自动释放建造名额。",
                    cost, cnt, Config.costs.maxTowersPerPlayer
                )
        end,
        repair = function()
            return "|cffffcc00修理基地 [-repair]|r",
                string.format(
                    "花费 %d 金币立即为基地城堡回复 %d 点生命值。|n基地满血时无需消耗。",
                    Config.costs.repairBase, Config.costs.repairAmount
                )
        end,
        next = function()
            return "|cffffcc00提前出怪 [-next]|r",
                string.format(
                    "在波次准备倒计时期间点击可立即刷怪，|n全员立刻额外获得 +%d 金币勇敢奖励！",
                    Config.costs.skipWaveBonus
                )
        end,
        help = function()
            return "|cffffcc00玩法说明 [-help]|r",
                "展开或收起中央详细说明窗，|n查看过关目标、Q/W/E/R 四大自定义技能数值与指令。"
        end,
    }
end

---创建并初始化左侧战术指令 UI 面板
function UIPanel.init()
    if not Core.UI.isAvailable() then
        Core.Log.warn("[UIPanel] 当前运行环境不支持 DzFrame UI，已降级为聊天指令模式")
        return
    end

    local gameUI = Core.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        Core.Log.warn("[UIPanel] DzGetGameUI 返回空，跳过 UI 创建")
        return
    end

    initTooltipBuilders()

    local panelTex = [[UI\Widgets\ToolTips\Human\human-tooltip-background.blp]]
    local miniBtnTex = [[UI\Widgets\Console\Human\human-inventory-slotfiller.blp]]

    _panelBg = Core.UI.createBackdrop("def_ui_panel", gameUI, panelTex, PANEL_W, PANEL_FULL_H)
    Core.UI.setAbsPos(_panelBg, Core.UI.Anchor.TOP_LEFT, 0.006, 0.445)
    Core.UI.setAlpha(_panelBg, 230)

    local headerTitle = Core.UI.createText("def_ui_header", _panelBg, "|cffffcc00战术指令|r", 0.0118, Core.UI.Align.LEFT, 0.072, 0.018)
    Core.UI.setRelPos(headerTitle, Core.UI.Anchor.TOP_LEFT, _panelBg, Core.UI.Anchor.TOP_LEFT, 0.008, -0.006)

    -- 顶部折叠/展开按钮
    local collapseBg = Core.UI.createBackdrop("def_ui_collapse_bg", _panelBg, miniBtnTex, 0.036, 0.018)
    Core.UI.setRelPos(collapseBg, Core.UI.Anchor.TOP_RIGHT, _panelBg, Core.UI.Anchor.TOP_RIGHT, -0.006, -0.005)
    Core.UI.setAlpha(collapseBg, 210)

    _collapseText = Core.UI.createText("def_ui_collapse_txt", collapseBg, "收起", 0.0095, Core.UI.Align.CENTER, 0.034, 0.016)
    Core.UI.setRelPos(_collapseText, Core.UI.Anchor.CENTER, collapseBg, Core.UI.Anchor.CENTER, 0, 0)

    _collapseBtn = Core.japi.DzCreateFrameByTagName("BUTTON", "def_ui_collapse_btn", collapseBg, "", 0)
    if _collapseBtn ~= nil and _collapseBtn ~= 0 then
        Core.japi.DzFrameSetSize(_collapseBtn, 0.036, 0.018)
        if type(Core.japi.DzFrameSetAllPoints) == "function" then
            Core.japi.DzFrameSetAllPoints(_collapseBtn, collapseBg)
        else
            Core.UI.setRelPos(_collapseBtn, Core.UI.Anchor.CENTER, collapseBg, Core.UI.Anchor.CENTER, 0, 0)
        end
        Core.UI.onEvent(_collapseBtn, Core.UI.Event.CLICK, function()
            _isCollapsed = not _isCollapsed
            Core.UI.setVisible(_contentBox, not _isCollapsed)
            Core.japi.DzFrameSetSize(_panelBg, PANEL_W, _isCollapsed and PANEL_MINI_H or PANEL_FULL_H)
            Core.japi.DzFrameSetText(_collapseText, _isCollapsed and "展开" or "收起")
            if _isCollapsed then
                _hoveredId = nil
                Core.UI.setVisible(_tipBg, false)
            end
        end)
    end

    -- 按钮列表容器
    _contentBox = Core.japi.DzCreateFrameByTagName("FRAME", "def_ui_content", _panelBg, "", 0)
    if _contentBox ~= nil and _contentBox ~= 0 then
        Core.japi.DzFrameSetSize(_contentBox, PANEL_W - 0.008, 0.210)
        Core.UI.setRelPos(_contentBox, Core.UI.Anchor.TOP_LEFT, _panelBg, Core.UI.Anchor.TOP_LEFT, 0.004, -0.027)
    end

    local items = {
        {
            id = "recall",
            title = "英雄回城",
            icon = [[ReplaceableTextures\CommandButtons\BTNScrollOfTownPortal.blp]],
            syncAction = "recall",
        },
        {
            id = "upgrade",
            title = "强化属性",
            icon = [[ReplaceableTextures\CommandButtons\BTNStatUp.blp]],
            syncAction = "upgrade",
        },
        {
            id = "tower",
            title = "建造箭塔",
            icon = [[ReplaceableTextures\CommandButtons\BTNGuardTower.blp]],
            syncAction = "tower",
        },
        {
            id = "repair",
            title = "修理基地",
            icon = [[ReplaceableTextures\CommandButtons\BTNRepairOn.blp]],
            syncAction = "repair",
        },
        {
            id = "next",
            title = "提前出怪",
            icon = [[ReplaceableTextures\CommandButtons\BTNHornOfFog.blp]],
            syncAction = "next",
        },
        {
            id = "help",
            title = "玩法说明",
            icon = [[ReplaceableTextures\CommandButtons\BTNTomeOfRetraining.blp]],
            isLocalModal = true,
        },
    }

    local parentBox = (_contentBox ~= nil and _contentBox ~= 0) and _contentBox or _panelBg
    for idx = 1, #items do
        local item = items[idx]
        local btn = Core.UI.createActionButton({
            name = "def_ui_act_" .. item.id,
            parent = parentBox,
            w = PANEL_W - 0.010,
            h = 0.031,
            icon = item.icon,
            title = item.title,
            subTitle = "...",
            onClick = function()
                if item.isLocalModal then
                    _isHelpOpen = not _isHelpOpen
                    Core.UI.setVisible(_helpBg, _isHelpOpen)
                else
                    Core.Sync.send(item.syncAction)
                end
            end,
            onEnter = function()
                _hoveredId = item.id
                updateHoveredTooltip(Core.jass.GetLocalPlayer())
                Core.UI.setVisible(_tipBg, true)
            end,
            onLeave = function()
                if _hoveredId == item.id then
                    _hoveredId = nil
                    Core.UI.setVisible(_tipBg, false)
                end
            end,
        })
        Core.UI.setRelPos(btn.root, Core.UI.Anchor.TOP_LEFT, parentBox, Core.UI.Anchor.TOP_LEFT, 0.001, -(idx - 1) * 0.0345)
        _buttons[idx] = btn
    end

    createTooltipWindow(gameUI)
    createHelpModal(gameUI)

    refreshPanel()
    Core.Timer.every(0.5, refreshPanel)
    Core.Log.info("[UIPanel] 左侧战术指令 UI 面板初始化完成")
end

return UIPanel
