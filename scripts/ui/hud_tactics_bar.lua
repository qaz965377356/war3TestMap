---左侧精简战术指令栏、底部 6 键系统快捷横条、悬浮提示框与玩法说明弹窗
---交互点击经 core.ui_sync 广播后同步执行；折叠、弹窗与刷新严格仅修改本机 UI 展示。
---任何弹窗打开期间，左侧战术栏与底部快捷横条自动隐退（UiPool.onModalStateChanged），杜绝重叠。

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local UiKit = require "ui.ui_kit"
local UiPool = require "ui.ui_pool"
local UiLayoutCfg = require "config.ui_layout_cfg"
local Config = require "config.init"
local Defense = require "modules.defense"
local Hero = require "modules.hero_system"
local Waves = require "modules.wave_director"
local Shop = require "modules.shop_upgrade"
local EquipUI = require "ui.panel_equip"

---@class GameUIPanel
local UIPanel = {}

local _buttonsById = {}
local _laneCountsText = nil
local _goldText = nil
local _challengeDot = nil
local _hoveredId = nil
local _isCollapsed = false

local _panelBox = nil
local _panelRoot = nil
local _headerBar = nil
local _headerLine = nil
local _contentBox = nil
local _collapseBtn = nil
local _ribbonBox = nil
local _ribbonRoot = nil
local _tipBox = nil
local _tipTitle = nil
local _tipBody = nil
local _helpPanel = nil

local _tooltipBuilders = {}

---构造本地帮助弹窗正文说明
---@return string
local function buildHelpContent()
    return table.concat({
        "|cffffd166【胜利目标】|r  保护基地城堡，抵御 10 波亡灵进攻；与 AI 队友协同推进，摧毁北方亡灵主城即可获胜。",
        "|n|n|cff38bdf8【核心热键与系统入口】|r  点击英雄状态栏上方的 |cffffd166快捷横条|r 可快速打开：装备 / 商城 / 补给 / 军团 / 挑战 / 说明。",
        "|n|n|cff4ade80【装备与养成】|r  击杀怪物掉落装备，商城购基础装；3 件同名自动合成进阶！装备面板支持穿戴、升星（强化石）、洗炼（洗炼石）与自动熔炼。",
        "|n|n|cffc084fc【升级三选一】|r  英雄升级、清波或击败首领获得天赋三选一（强化自己 / 强化军团 / 削弱敌人），可随时最小化并在顶部角标重开。",
        "|n|n|cfffb923c【元素反应】|r  火 / 冰 / 水 / 雷 / 光 五系元素附着 6 秒，异属性触发 10 种强力反应（融化×2 / 蒸发×1.8 / 天罚×1.8 / 冻结定身等）。",
        "|n|n|cffffd166【军团与亡灵进化】|r  「军团强化」提升全体 AI 部队与英雄；亡灵大军每 90 秒自动进化一档，请抓紧节奏推进！",
        "|n|n|cffc5d0e0【常用聊天指令】|r  -hg 回城 | -up 强属性 | -tower 建塔 | -repair 修基地 | -next 提前出怪 | -eq 装备 | -army 军团 | -talent 天赋",
    })
end

local function getBuiltTowerCount(p)
    if p == nil then
        return 0
    end
    local pid = Bridge.Player.idOf(p)
    return Defense.state.playerBuiltTowers[pid] or 0
end

local function getNextTowerCost(p)
    return Config.costs.towerBase + getBuiltTowerCount(p) * Config.costs.towerStep
end

---更新右侧悬浮提示内容
local function updateHoveredTooltip(lp)
    if _hoveredId == nil or _tipBox == nil then
        return
    end
    local builder = _tooltipBuilders[_hoveredId]
    if builder == nil then
        return
    end
    local title, body = builder(lp)
    Bridge.UI.setText(_tipTitle, title)
    Bridge.UI.setText(_tipBody, body)
end

---刷新左侧战术栏与快捷横条挑战红点（0.15s 节流，纯本地 UI）
local function refreshPanel()
    if _panelRoot == nil then
        return false
    end

    local lp = Bridge.Player.localPlayer()
    local gold = lp ~= nil and Bridge.Player.getGold(lp) or 0
    local hero = Hero.get(lp)
    local heroAlive = Bridge.Unit.isAlive(hero)
    local gameOver = Defense.state.isGameOver

    if _goldText ~= nil then
        Bridge.UI.setText(_goldText, Bridge.Util.colorText("ffd166", gold .. "G"))
    end

    -- 1. 回城
    local btnRecall = _buttonsById["recall"]
    if btnRecall ~= nil then
        local ok = (not gameOver) and heroAlive
        btnRecall.setSubText(ok and Bridge.Util.colorText("38bdf8", "免费 -hg") or Bridge.Util.colorText("94a3b8", "复活中"))
        btnRecall.setEnabledStyle(ok)
    end

    -- 2. 强属性
    local btnUp = _buttonsById["upgrade"]
    if btnUp ~= nil then
        local upCost = Hero.getUpgradeCost(lp)
        local upCnt = Hero.getUpgradeCount(lp)
        local ok = (not gameOver) and heroAlive and gold >= upCost
        local color = (not gameOver and heroAlive) and (gold >= upCost and "4ade80" or "f87171") or "94a3b8"
        btnUp.setSubText(Bridge.Util.colorText(color, string.format("%dG·Lv%d", upCost, upCnt)))
        btnUp.setEnabledStyle(ok)
    end

    -- 3. 建箭塔
    local btnTower = _buttonsById["tower"]
    if btnTower ~= nil then
        local tCnt = getBuiltTowerCount(lp)
        local tMax = Config.costs.maxTowersPerPlayer
        local tCost = getNextTowerCost(lp)
        if tCnt >= tMax then
            btnTower.setSubText(Bridge.Util.colorText("fb923c", string.format("已满 %d/%d", tCnt, tMax)))
            btnTower.setEnabledStyle(false)
        else
            local ok = (not gameOver) and heroAlive and gold >= tCost
            local color = (not gameOver and heroAlive) and (gold >= tCost and "4ade80" or "f87171") or "94a3b8"
            btnTower.setSubText(Bridge.Util.colorText(color, string.format("%dG·%d/%d", tCost, tCnt, tMax)))
            btnTower.setEnabledStyle(ok)
        end
    end

    -- 4. 修基地
    local btnRepair = _buttonsById["repair"]
    if btnRepair ~= nil then
        local base = Defense.state.baseUnit
        local rCost = Config.costs.repairBase
        if not Bridge.Unit.isAlive(base) then
            btnRepair.setSubText(Bridge.Util.colorText("94a3b8", "已摧毁"))
            btnRepair.setEnabledStyle(false)
        elseif Bridge.Unit.getHp(base) >= Bridge.Unit.getMaxHp(base) - 1 then
            btnRepair.setSubText(Bridge.Util.colorText("c5d0e0", "满血"))
            btnRepair.setEnabledStyle(false)
        else
            local ok = (not gameOver) and gold >= rCost
            local color = ok and "4ade80" or "f87171"
            btnRepair.setSubText(Bridge.Util.colorText(color, string.format("%dG +%d", rCost, Config.costs.repairAmount)))
            btnRepair.setEnabledStyle(ok)
        end
    end

    -- 5. 提前出怪
    local btnNext = _buttonsById["next"]
    if btnNext ~= nil then
        local counting = Waves.isCountingDown()
        if counting then
            btnNext.setSubText(Bridge.Util.colorText("38bdf8", string.format("立即提前 +%dG", Config.costs.skipWaveBonus)))
            btnNext.setEnabledStyle(true)
        else
            btnNext.setSubText(Bridge.Util.colorText("94a3b8", "战斗中"))
            btnNext.setEnabledStyle(false)
        end
    end

    -- 三路兵团兵力 + 战术指令冷却
    local AITeam = require "modules.ally_ai"
    if _laneCountsText ~= nil and _laneCountsText ~= 0 then
        local counts = AITeam.getLaneFighterCounts()
        Bridge.UI.setText(_laneCountsText,
            Bridge.Util.colorText("fb923c", "左 " .. (counts[1] or 0))
            .. Bridge.Util.colorText("475569", "  |  ")
            .. Bridge.Util.colorText("38bdf8", "中 " .. (counts[2] or 0))
            .. Bridge.Util.colorText("475569", "  |  ")
            .. Bridge.Util.colorText("c084fc", "右 " .. (counts[3] or 0)))
    end

    local ts = AITeam.getTacticState()
    local defs = {
        { id = "tacticHold",   key = "hold" },
        { id = "tacticPush",   key = "push_all" },
        { id = "tacticVolley", key = "volley" },
    }
    for i = 1, #defs do
        local btn = _buttonsById[defs[i].id]
        if btn ~= nil then
            local cd = ts.ready[defs[i].key] or 0
            local def = ts.defs[defs[i].key]
            local cost = def.cost or 0
            if cd > 0 then
                btn.setStatus(Bridge.Util.colorText("f87171", cd .. "s"))
                btn.setEnabled(false)
            elseif cost > 0 then
                local afford = (not gameOver) and gold >= cost
                btn.setStatus(Bridge.Util.colorText(afford and "ffd166" or "f87171", cost .. "G"))
                btn.setEnabled(afford)
            else
                btn.setStatus(Bridge.Util.colorText("4ade80", "免费"))
                btn.setEnabled(not gameOver)
            end
        end
    end

    -- 快捷横条「挑战」红点同步
    local Challenge = require "modules.challenge_system"
    local st = Challenge.getEntryStates()
    if _challengeDot ~= nil then
        local anyReady = (st.gear.ready and not st.busy)
            or (st.trial.ready and not st.busy and Defense.state.currentWave >= st.trial.wave)
            or (st.goblin.ready and not st.busy and Defense.state.currentWave >= st.goblin.wave)
        _challengeDot.setVisible(anyReady == true)
    end

    if _hoveredId ~= nil then
        updateHoveredTooltip(lp)
    end

    if gameOver then
        return false
    end
end

---构建居中玩法说明弹窗（使用 UiKit.CreatePanel，纳入 UiPool 互斥组）
local function createHelpModal(gameUI)
    _helpPanel = UiKit.CreatePanel({
        name = "def_help_modal",
        parent = gameUI,
        w = 0.520,
        h = 0.430,
        pos = { anchor = Bridge.UI.Anchor.CENTER, x = 0.40, y = 0.355 },
        title = "烈阳守望 · 玩法与系统说明",
        closable = true,
    })
    _helpPanel.onClose(function()
        UiPool.close("help")
    end)

    local bodyBox = UiKit.CreateBox({
        name = "def_help_body_box",
        parent = _helpPanel.root,
        w = 0.492,
        h = 0.340,
        borderTex = UiLayoutCfg.tex.borderSlate,
        fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0014,
        ignoreTrack = true,
    })
    Bridge.UI.setRelPos(bodyBox.root, Bridge.UI.Anchor.TOP, _helpPanel.root, Bridge.UI.Anchor.TOP, 0, -0.042)

    local helpBody = Bridge.UI.createText("def_help_body", bodyBox.root, buildHelpContent(),
        UiLayoutCfg.fonts.sub, Bridge.UI.Align.LEFT_TOP, 0.472, 0.324)
    Bridge.UI.setRelPos(helpBody, Bridge.UI.Anchor.TOP_LEFT, bodyBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.010, -0.008)
    Bridge.UI.setIgnoreTrackEvents(helpBody, true)

    local closeBtn = UiKit.CreateButton({
        name = "def_help_close_bottom",
        parent = _helpPanel.root,
        w = 0.120,
        h = 0.028,
        text = UiKit.Color("gold", "关闭说明"),
        fontSize = UiLayoutCfg.fonts.body,
        style = "slate",
        onClick = function()
            UiPool.close("help")
        end,
    })
    Bridge.UI.setRelPos(closeBtn.root, Bridge.UI.Anchor.BOTTOM, _helpPanel.root, Bridge.UI.Anchor.BOTTOM, 0, 0.010)

    _helpPanel.setVisible(false)
    UiPool.register("help", _helpPanel.root, { layer = 2, group = "drawer", visible = false })
end

---创建右侧悬浮提示窗（紧贴精简左侧栏右侧）
local function createTooltipWindow(gameUI, dockCfg)
    _tipBox = UiKit.CreateBox({
        name = "def_ui_tip",
        parent = gameUI,
        w = 0.214,
        h = 0.104,
        borderTex = UiLayoutCfg.tex.borderGold,
        fillTex = UiLayoutCfg.tex.fillObsidian,
        inset = 0.0016,
        ignoreTrack = true,
    })
    Bridge.UI.setAbsPos(_tipBox.root, Bridge.UI.Anchor.TOP_LEFT, dockCfg.left + dockCfg.w + 0.006, dockCfg.top)

    _tipTitle = Bridge.UI.createText("def_ui_tip_title", _tipBox.root, "", UiLayoutCfg.fonts.body,
        Bridge.UI.Align.LEFT, 0.198, 0.020)
    Bridge.UI.setRelPos(_tipTitle, Bridge.UI.Anchor.TOP_LEFT, _tipBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.008, -0.007)
    Bridge.UI.setIgnoreTrackEvents(_tipTitle, true)

    _tipBody = Bridge.UI.createText("def_ui_tip_body", _tipBox.root, "", UiLayoutCfg.fonts.sub,
        Bridge.UI.Align.LEFT_TOP, 0.198, 0.070)
    Bridge.UI.setRelPos(_tipBody, Bridge.UI.Anchor.TOP_LEFT, _tipBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.008, -0.028)
    Bridge.UI.setIgnoreTrackEvents(_tipBody, true)

    _tipBox.setVisible(false)
end

---注册各个按钮悬浮说明构造器
local function initTooltipBuilders()
    _tooltipBuilders = {
        recall = function()
            return "|cffffd166英雄回城 [-hg]|r",
                "免费将英雄立刻传送回基地前方并拉回镜头。|n基地告急或清线后可快速回防补给。"
        end,
        upgrade = function(lp)
            local cost = Hero.getUpgradeCost(lp)
            return "|cffffd166强化属性 [-up]|r",
                string.format("花费 %d 金币提升全属性 +%d，并立即恢复 %d 生命与 %d 魔法。|n智力会大幅强化法系技能威力！",
                    cost, Config.costs.upgradeAmount, Config.costs.upgradeHealHp, Config.costs.upgradeHealMp)
        end,
        tower = function(lp)
            local cost = getNextTowerCost(lp)
            local cnt = getBuiltTowerCount(lp)
            return "|cffffd166建造箭塔 [-tower]|r",
                string.format("花费 %d 金币在英雄身旁建造高伤防御塔（已建 %d/%d 座）。|n箭塔阵亡后会自动释放建造名额。",
                    cost, cnt, Config.costs.maxTowersPerPlayer)
        end,
        repair = function()
            return "|cffffd166修理基地 [-repair]|r",
                string.format("花费 %d 金币立即为基地城堡回复 %d 点生命值。|n基地满血时无需消耗。",
                    Config.costs.repairBase, Config.costs.repairAmount)
        end,
        next = function()
            return "|cffffd166提前出怪 [-next]|r",
                string.format("在波次准备倒计时期间点击可立即刷怪，|n全员立刻额外获得 +%d 金币勇敢奖励！",
                    Config.costs.skipWaveBonus)
        end,
        tacticHold = function()
            return "|cff38bdf8铁壁固守（免费 · 冷却 120s）|r",
                "全部友军部队回防主基地固守 25 秒。|n波次高压时保住基地与箭塔。"
        end,
        tacticPush = function()
            return "|cff4ade80全线反推（150G · 冷却 90s）|r",
                "守卫部队加入进攻，全线压制推进 20 秒。|n清完波次后反推进攻亡灵要塞。"
        end,
        tacticVolley = function()
            return "|cffc084fc元素齐射（200G · 冷却 60s）|r",
                "三路友军对防区内敌人打出五系元素齐射，|n英雄周围出现可见锁定特效圈。"
        end,
    }
end

---创建单行通栏战术按钮（左侧图标 + 标题 + 右侧状态胶囊）
local function createTacticRow(opts)
    local w = opts.w or 0.150
    local h = opts.h or 0.028
    local box = UiKit.CreateBox({
        name = opts.name,
        parent = opts.parent,
        w = w,
        h = h,
        borderTex = UiLayoutCfg.tex.borderSlate,
        fillTex = UiLayoutCfg.tex.fillSlate,
        inset = 0.0012,
    })

    local icon = Bridge.UI.createBackdrop(opts.name .. "_ico", box.root, opts.icon, 0.018, 0.018)
    Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.LEFT, box.root, Bridge.UI.Anchor.LEFT, 0.004, 0)
    Bridge.UI.setIgnoreTrackEvents(icon, true)

    local title = Bridge.UI.createText(opts.name .. "_title", box.root,
        UiKit.Color("textMain", opts.title), 0.0110, Bridge.UI.Align.LEFT, w - 0.068, 0.020)
    Bridge.UI.setRelPos(title, Bridge.UI.Anchor.LEFT, box.root, Bridge.UI.Anchor.LEFT, 0.025, 0)
    Bridge.UI.setIgnoreTrackEvents(title, true)

    local status = Bridge.UI.createText(opts.name .. "_st", box.root, "...", 0.0104,
        Bridge.UI.Align.RIGHT, 0.050, 0.018)
    Bridge.UI.setRelPos(status, Bridge.UI.Anchor.RIGHT, box.root, Bridge.UI.Anchor.RIGHT, -0.005, 0)
    Bridge.UI.setIgnoreTrackEvents(status, true)

    local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", opts.name .. "_btn", box.root, "", 0)
    if btn ~= nil and btn ~= 0 then
        Bridge.japi.DzFrameSetSize(btn, w, h)
        if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
            Bridge.japi.DzFrameSetAllPoints(btn, box.root)
        end
        Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, opts.onClick)
        Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
            box.setBorderTex(UiLayoutCfg.tex.borderGold)
            box.setFillTex(UiLayoutCfg.tex.fillSlateHover)
            if opts.onEnter ~= nil then
                opts.onEnter()
            end
        end)
        Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
            box.setBorderTex(UiLayoutCfg.tex.borderSlate)
            box.setFillTex(UiLayoutCfg.tex.fillSlate)
            if opts.onLeave ~= nil then
                opts.onLeave()
            end
        end)
    end

    return {
        root = box.root,
        box = box,
        setStatus = function(txt)
            Bridge.UI.setText(status, txt)
        end,
        setSubText = function(txt)
            Bridge.UI.setText(status, txt)
        end,
        setEnabled = function(en)
            box.setAlpha(en and 255 or 165, en and 255 or 165)
            Bridge.UI.setAlpha(icon, en and 255 or 150)
        end,
    }
end

---构建底部 6 键系统快捷横条（位于英雄状态栏正上方 x: 0.196~0.510, y: 0.148~0.174）
local function buildSysRibbon(gameUI)
    local rc = UiLayoutCfg.hud.sysRibbon
    local count = 6
    local gap = 0.002
    local btnW = (rc.w - (count - 1) * gap) / count

    _ribbonRoot = Bridge.japi.DzCreateFrameByTagName("FRAME", "hud_sys_ribbon", gameUI, "", 0)
    if _ribbonRoot ~= nil and _ribbonRoot ~= 0 then
        Bridge.japi.DzFrameSetSize(_ribbonRoot, rc.w, rc.h)
        Bridge.UI.setAbsPos(_ribbonRoot, Bridge.UI.Anchor.BOTTOM_LEFT, rc.left, rc.bottom)
    else
        _ribbonBox = UiKit.CreateBox({
            name = "hud_sys_ribbon_box", parent = gameUI, w = rc.w, h = rc.h,
            borderTex = UiLayoutCfg.tex.borderDim, fillTex = UiLayoutCfg.tex.fillInset,
            inset = 0.0008, fillAlpha = 0, borderAlpha = 0, ignoreTrack = true,
        })
        _ribbonRoot = _ribbonBox.root
        Bridge.UI.setAbsPos(_ribbonRoot, Bridge.UI.Anchor.BOTTOM_LEFT, rc.left, rc.bottom)
    end

    local entries = {
        { id = "equip",     label = "装备", icon = [[ReplaceableTextures\CommandButtons\BTNHelmutPurple.blp]],
          click = function() EquipUI.toggleModal() end },
        { id = "eqshop",    label = "商城", icon = [[ReplaceableTextures\CommandButtons\BTNClawsOfAttack.blp]],
          click = function() Shop.toggleEquipShop() end },
        { id = "shop",      label = "补给", icon = [[ReplaceableTextures\CommandButtons\BTNPotionGreenSmall.blp]],
          click = function() Shop.toggleModal() end },
        { id = "army",      label = "军团", icon = [[ReplaceableTextures\CommandButtons\BTNGauntletsOfOgrePower.blp]],
          click = function() require("modules.army").toggleModal() end },
        { id = "challenge", label = "挑战", icon = [[ReplaceableTextures\CommandButtons\BTNChestOfGold.blp]],
          click = function() require("ui.panel_challenge").toggleModal() end },
        { id = "help",      label = "说明", icon = [[ReplaceableTextures\CommandButtons\BTNTomeOfRetraining.blp]],
          click = function() UiPool.toggle("help") end },
    }

    for i = 1, #entries do
        local e = entries[i]
        local b = UiKit.CreateButton({
            name = "hud_sys_btn_" .. e.id,
            parent = _ribbonRoot,
            w = btnW,
            h = rc.h,
            text = UiKit.Color("textMain", e.label),
            fontSize = 0.0108,
            style = "slate",
            icon = e.icon,
            iconSize = 0.015,
            onClick = e.click,
        })
        Bridge.UI.setRelPos(b.root, Bridge.UI.Anchor.LEFT, _ribbonRoot, Bridge.UI.Anchor.LEFT,
            (i - 1) * (btnW + gap), 0)
        if e.id == "challenge" then
            _challengeDot = UiKit.CreateBox({
                name = "hud_sys_ch_dot",
                parent = b.root,
                w = 0.007,
                h = 0.007,
                borderTex = UiLayoutCfg.tex.borderGoldBright,
                fillTex = UiLayoutCfg.tex.accentRed,
                inset = 0.001,
                ignoreTrack = true,
            })
            Bridge.UI.setRelPos(_challengeDot.root, Bridge.UI.Anchor.TOP_RIGHT, b.root, Bridge.UI.Anchor.TOP_RIGHT, -0.002, -0.002)
            _challengeDot.setVisible(false)
        end
    end
end

---创建并初始化左侧精简战术栏、底部快捷横条与说明弹窗
function UIPanel.init()
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[UIPanel] 当前运行环境不支持 DzFrame UI，已降级为聊天指令模式")
        return
    end
    local gameUI = Bridge.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        return
    end

    initTooltipBuilders()

    local dc = UiLayoutCfg.hud.tacticsDock
    _panelBox = UiKit.CreateBox({
        name = "def_ui_panel",
        parent = gameUI,
        w = dc.w,
        h = dc.fullH,
        borderTex = UiLayoutCfg.tex.borderGold,
        fillTex = UiLayoutCfg.tex.fillObsidianHud,
        inset = 0.0015,
    })
    _panelRoot = _panelBox.root
    Bridge.UI.setAbsPos(_panelRoot, Bridge.UI.Anchor.TOP_LEFT, dc.left, dc.top)

    _headerBar = Bridge.UI.createBackdrop("def_ui_hbar", _panelRoot, UiLayoutCfg.tex.fillHeader, dc.w - 0.003, 0.024)
    Bridge.UI.setRelPos(_headerBar, Bridge.UI.Anchor.TOP, _panelRoot, Bridge.UI.Anchor.TOP, 0, -0.0015)
    Bridge.UI.setIgnoreTrackEvents(_headerBar, true)

    local headerTitle = Bridge.UI.createText("def_ui_header", _headerBar,
        UiKit.Color("gold", "战术指令"), 0.0118, Bridge.UI.Align.LEFT, 0.090, 0.018)
    Bridge.UI.setRelPos(headerTitle, Bridge.UI.Anchor.LEFT, _headerBar, Bridge.UI.Anchor.LEFT, 0.006, 0)
    Bridge.UI.setIgnoreTrackEvents(headerTitle, true)

    _collapseBtn = UiKit.CreateButton({
        name = "def_ui_collapse",
        parent = _headerBar,
        w = 0.036,
        h = 0.018,
        text = UiKit.Color("textSub", "收起"),
        fontSize = 0.0098,
        style = "slate",
        onClick = function()
            _isCollapsed = not _isCollapsed
            Bridge.UI.setVisible(_contentBox, not _isCollapsed)
            Bridge.UI.setVisible(_headerLine, not _isCollapsed)
            _panelBox.setSize(dc.w, _isCollapsed and dc.miniH or dc.fullH)
            _collapseBtn.setText(UiKit.Color("textSub", _isCollapsed and "展开" or "收起"))
            if _isCollapsed then
                _hoveredId = nil
                _tipBox.setVisible(false)
            end
        end,
    })
    Bridge.UI.setRelPos(_collapseBtn.root, Bridge.UI.Anchor.RIGHT, _headerBar, Bridge.UI.Anchor.RIGHT, -0.004, 0)

    _headerLine = Bridge.UI.createBackdrop("def_ui_hline", _panelRoot, UiLayoutCfg.tex.borderGold, dc.w - 0.004, 0.0015)
    Bridge.UI.setAlpha(_headerLine, 210)
    Bridge.UI.setRelPos(_headerLine, Bridge.UI.Anchor.TOP, _panelRoot, Bridge.UI.Anchor.TOP, 0, -0.026)
    Bridge.UI.setIgnoreTrackEvents(_headerLine, true)

    _contentBox = Bridge.japi.DzCreateFrameByTagName("FRAME", "def_ui_content", _panelRoot, "", 0)
    local cw = dc.w - 0.010
    local ch = dc.fullH - 0.032
    if _contentBox ~= nil and _contentBox ~= 0 then
        Bridge.japi.DzFrameSetSize(_contentBox, cw, ch)
        Bridge.UI.setRelPos(_contentBox, Bridge.UI.Anchor.TOP_LEFT, _panelRoot, Bridge.UI.Anchor.TOP_LEFT, 0.005, -0.029)
    end
    local parentBox = (_contentBox ~= nil and _contentBox ~= 0) and _contentBox or _panelRoot

    -- 战地快捷标签 + 金币摘要
    local sec1 = Bridge.UI.createText("def_ui_sec1", parentBox, UiKit.Color("textSub", "战地快捷"),
        0.0102, Bridge.UI.Align.LEFT, 0.080, 0.015)
    Bridge.UI.setRelPos(sec1, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT, 0.002, -0.002)
    Bridge.UI.setIgnoreTrackEvents(sec1, true)

    _goldText = Bridge.UI.createText("def_ui_gold", parentBox, "", 0.0102, Bridge.UI.Align.RIGHT, 0.068, 0.015)
    Bridge.UI.setRelPos(_goldText, Bridge.UI.Anchor.TOP_RIGHT, parentBox, Bridge.UI.Anchor.TOP_RIGHT, -0.002, -0.002)
    Bridge.UI.setIgnoreTrackEvents(_goldText, true)

    -- 2×2 快捷网格
    local gridItems = {
        { id = "recall",  title = "回城",   icon = [[ReplaceableTextures\CommandButtons\BTNScrollOfTownPortal.blp]], action = "recall" },
        { id = "upgrade", title = "强属性", icon = [[ReplaceableTextures\CommandButtons\BTNStatUp.blp]],             action = "upgrade" },
        { id = "tower",   title = "建箭塔", icon = [[ReplaceableTextures\CommandButtons\BTNGuardTower.blp]],         action = "tower" },
        { id = "repair",  title = "修基地", icon = [[ReplaceableTextures\CommandButtons\BTNRepairOn.blp]],           action = "repair" },
    }
    local btnW = (cw - 0.004) / 2
    local btnH = 0.034
    for idx = 1, #gridItems do
        local item = gridItems[idx]
        local col = (idx - 1) % 2
        local row = math.floor((idx - 1) / 2)
        local btn = Bridge.UI.createActionButton({
            name = "def_ui_act_" .. item.id,
            parent = parentBox,
            w = btnW,
            h = btnH,
            icon = item.icon,
            title = item.title,
            subTitle = "...",
            onClick = function()
                UiSync.request(item.action)
            end,
            onEnter = function()
                _hoveredId = item.id
                updateHoveredTooltip(Bridge.Player.localPlayer())
                _tipBox.setVisible(true)
            end,
            onLeave = function()
                if _hoveredId == item.id then
                    _hoveredId = nil
                    _tipBox.setVisible(false)
                end
            end,
        })
        Bridge.UI.setRelPos(btn.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT,
            col * (btnW + 0.004), -0.019 - row * (btnH + 0.004))
        _buttonsById[item.id] = btn
    end

    -- 提前出怪通栏按钮
    local nextBtn = createTacticRow({
        name = "def_ui_act_next",
        parent = parentBox,
        w = cw,
        h = 0.028,
        icon = [[ReplaceableTextures\CommandButtons\BTNHornOfFog.blp]],
        title = "提前出怪",
        onClick = function()
            UiSync.request("next")
        end,
        onEnter = function()
            _hoveredId = "next"
            updateHoveredTooltip(Bridge.Player.localPlayer())
            _tipBox.setVisible(true)
        end,
        onLeave = function()
            if _hoveredId == "next" then
                _hoveredId = nil
                _tipBox.setVisible(false)
            end
        end,
    })
    Bridge.UI.setRelPos(nextBtn.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT, 0, -0.095)
    _buttonsById["next"] = nextBtn

    -- 三路军团区
    local sec2 = Bridge.UI.createText("def_ui_sec2", parentBox, UiKit.Color("textSub", "三路军团"),
        0.0102, Bridge.UI.Align.LEFT, 0.080, 0.015)
    Bridge.UI.setRelPos(sec2, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT, 0.002, -0.129)
    Bridge.UI.setIgnoreTrackEvents(sec2, true)

    local sec2r = Bridge.UI.createText("def_ui_sec2r", parentBox, UiKit.Color("textSub", "兵力"),
        0.0102, Bridge.UI.Align.RIGHT, 0.050, 0.015)
    Bridge.UI.setRelPos(sec2r, Bridge.UI.Anchor.TOP_RIGHT, parentBox, Bridge.UI.Anchor.TOP_RIGHT, -0.002, -0.129)
    Bridge.UI.setIgnoreTrackEvents(sec2r, true)

    local laneBox = UiKit.CreateBox({
        name = "def_ui_lane_box",
        parent = parentBox,
        w = cw,
        h = 0.020,
        borderTex = UiLayoutCfg.tex.borderDim,
        fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0010,
        ignoreTrack = true,
    })
    Bridge.UI.setRelPos(laneBox.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT, 0, -0.146)

    _laneCountsText = Bridge.UI.createText("def_ui_lanes", laneBox.root, "", 0.0106,
        Bridge.UI.Align.CENTER, cw - 0.006, 0.016)
    Bridge.UI.setRelPos(_laneCountsText, Bridge.UI.Anchor.CENTER, laneBox.root, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(_laneCountsText, true)

    -- 3 行军团战术指令
    local tacticItems = {
        { id = "tacticHold",   title = "铁壁固守", icon = [[ReplaceableTextures\CommandButtons\BTNHumanArmorUpThree.blp]], action = "tacticHold" },
        { id = "tacticPush",   title = "全线反推", icon = [[ReplaceableTextures\CommandButtons\BTNClawsOfAttack.blp]],     action = "tacticPush" },
        { id = "tacticVolley", title = "元素齐射", icon = [[ReplaceableTextures\CommandButtons\BTNOrbOfLightning.blp]],   action = "tacticVolley" },
    }
    for i = 1, #tacticItems do
        local t = tacticItems[i]
        local rowBtn = createTacticRow({
            name = "def_ui_act_" .. t.id,
            parent = parentBox,
            w = cw,
            h = 0.028,
            icon = t.icon,
            title = t.title,
            onClick = function()
                UiSync.request(t.action)
            end,
            onEnter = function()
                _hoveredId = t.id
                updateHoveredTooltip(Bridge.Player.localPlayer())
                _tipBox.setVisible(true)
            end,
            onLeave = function()
                if _hoveredId == t.id then
                    _hoveredId = nil
                    _tipBox.setVisible(false)
                end
            end,
        })
        Bridge.UI.setRelPos(rowBtn.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT,
            0, -0.171 - (i - 1) * 0.032)
        _buttonsById[t.id] = rowBtn
    end

    buildSysRibbon(gameUI)
    createTooltipWindow(gameUI, dc)
    createHelpModal(gameUI)

    UiPool.onModalStateChanged(function(isOpen)
        Bridge.UI.setVisible(_panelRoot, not isOpen)
        if _ribbonRoot ~= nil then
            Bridge.UI.setVisible(_ribbonRoot, not isOpen)
        end
        if isOpen then
            _hoveredId = nil
            if _tipBox ~= nil then
                _tipBox.setVisible(false)
            end
        end
    end)

    refreshPanel()
    Bridge.Timer.every(0.15, refreshPanel)

    Bridge.Log.info("[UIPanel] 左侧精简战术栏与底部快捷功能横条就绪")
end

return UIPanel
