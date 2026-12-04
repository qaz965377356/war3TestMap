---左侧精简战术指令栏、底部 6 键系统快捷横条、悬浮提示框与玩法说明弹窗
---交互点击经 core.ui_sync 广播后同步执行；折叠、弹窗与刷新严格仅修改本机 UI 展示。
---任何弹窗打开期间，左侧战术栏与底部快捷横条自动隐退（UiPool.onModalStateChanged），杜绝重叠。

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local UiKit = require "ui.ui_kit"
local UiPool = require "ui.ui_pool"
local UiLayoutCfg = require "config.ui_layout_cfg"
local Config = require "config.init"
local FrontlineCfg = require "config.frontline_cfg"
local Commands = require "modules.commands"
local Defense = require "modules.defense"
local Hero = require "modules.hero_system"
local Waves = require "modules.wave_director"
local Shop = require "modules.shop_upgrade"

---@class GameUIPanel
local UIPanel = {}

local _buttonsById = {}
local _laneCountsText = nil
local _goldText = nil
local _challengeDot = nil
local _camBtn = nil
local _camIdx = 1
local CAM_DISTANCES = { 1650, 2150, 2650 }
local CAM_LABELS = { "标准", "战术", "广角" }
local _towerModeBtns = {}
local _focusLaneBtns = {}
local _repairFullBtn = nil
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
        "|n|n|cff38bdf8【全局热键（绝不冲突 QWER / F6 / Alt+F4）】|r  |cffffd166F2|r 立即回城 | |cffffd166G|r 一键捡地装 | |cffffd166F3|r 装备中心 | |cffffd166F5|r 装备商城 | |cffffd166F7|r 战场挑战 | |cffffd166F8|r 局外成长 | |cffffd166V|r 军团强化 | |cffffd166T|r 天赋三选一 | |cffffd166ESC|r 关窗。",
        "|n|n|cff4ade80【路线 A · 装备中心】|r  洗炼支持新旧词条对比保留；支持一键满星、全部合成、智能换装、自动吸装开关与多人赠队友；备用背包角标提示「↑可提升 / 套可凑套装」。",
        "|n|n|cffc084fc【开局难度与专属天赋】|r  选人阶段可设 N1~N4 难度；金卡三选一优先提供英雄专属金卡；通关解锁永久属性与里程碑特权。",
        "|n|n|cfffb923c【防御塔模组与 AI 分路】|r  自建箭塔支持切换「寒霜多重 / 破甲狙击 / 元素增幅」；AI 军团支持「均衡 / 左 / 中 / 右」分路集火；第10波后可开启无尽试炼！",
        "|n|n|cffffd166【聊天指令】|r  -hg 回城 | -up/-up5 强属性 | -repairfull 修满 | -cam 视距 | -autoloot 吸装 | -towermode 塔模组 | -lane 0..3 | -endless 无尽 | -meta 成长",
    })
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
        btnRecall.setSubText(ok and Bridge.Util.colorText("38bdf8", "免费 [F2]") or Bridge.Util.colorText("94a3b8", "复活中"))
        btnRecall.setEnabledStyle(ok)
    end

    -- 2. 强属性 & 批量×5
    local btnUp = _buttonsById["upgrade"]
    local upCost = Hero.getUpgradeCost(lp)
    local upOk = (not gameOver) and heroAlive and gold >= upCost
    if btnUp ~= nil then
        local upCnt = Hero.getUpgradeCount(lp)
        local color = (not gameOver and heroAlive) and (gold >= upCost and "4ade80" or "f87171") or "94a3b8"
        btnUp.setSubText(Bridge.Util.colorText(color, string.format("%dG·Lv%d", upCost, upCnt)))
        btnUp.setEnabledStyle(upOk)
    end
    local btnUp5 = _buttonsById["upgrade5"]
    if btnUp5 ~= nil and type(btnUp5.setEnabledStyle) == "function" then
        btnUp5.setEnabledStyle(upOk)
    end

    -- 3. 建箭塔
    local btnTower = _buttonsById["tower"]
    if btnTower ~= nil then
        local tCnt, tMax = Commands.getTowerCount(lp), Config.costs.maxTowersPerPlayer
        local affordable = gold >= Commands.getTowerCost(lp)
        local ok = not gameOver and heroAlive and tCnt < tMax and affordable
        local color = (gameOver or not heroAlive) and "94a3b8" or (tCnt >= tMax and "fb923c"
            or (affordable and "4ade80" or "f87171"))
        btnTower.setSubText(Bridge.Util.colorText(color, string.format("我 %d/%d", tCnt, tMax)))
        btnTower.setEnabledStyle(ok)
    end

    -- 4. 修基地 + 修满（残血 <40% 高亮）
    local btnRepair = _buttonsById["repair"]
    local repairOk = false
    if btnRepair ~= nil then
        local base = Defense.state.baseUnit
        local rCost = Config.costs.repairBase
        if not Bridge.Unit.isAlive(base) then
            btnRepair.setSubText(Bridge.Util.colorText("94a3b8", "已摧毁"))
            btnRepair.setEnabledStyle(false)
        else
            local hp = Bridge.Unit.getHp(base) or 0
            local maxHp = math.max(1, Bridge.Unit.getMaxHp(base) or 1)
            if hp >= maxHp - 1 then
                btnRepair.setSubText(Bridge.Util.colorText("c5d0e0", "满血"))
                btnRepair.setEnabledStyle(false)
            else
                local ok = (not gameOver) and gold >= rCost
                repairOk = ok
                local lowHp = (hp / maxHp) < 0.40
                local color = not ok and "f87171" or (lowHp and "ffd166" or "4ade80")
                local label = lowHp and string.format("!危险 %dG", rCost) or string.format("%dG +%d", rCost, Config.costs.repairAmount)
                btnRepair.setSubText(Bridge.Util.colorText(color, label))
                btnRepair.setEnabledStyle(ok)
            end
        end
    end
    if _repairFullBtn ~= nil and type(_repairFullBtn.setEnabledStyle) == "function" then
        _repairFullBtn.setEnabledStyle(repairOk)
    end

    -- 5. 提前出怪 / 第10波后开启无尽
    local btnNext = _buttonsById["next"]
    if btnNext ~= nil then
        local counting = Waves.isCountingDown()
        if Defense.state.canStartEndless and not Defense.state.endlessMode and not gameOver then
            btnNext.setSubText(Bridge.Util.colorText("c084fc", "开启无尽"))
            btnNext.setEnabledStyle(true)
        elseif counting then
            btnNext.setSubText(Bridge.Util.colorText("38bdf8", string.format("提前+%dG", Config.costs.skipWaveBonus)))
            btnNext.setEnabledStyle(true)
        else
            btnNext.setSubText(Bridge.Util.colorText("94a3b8", "战斗中"))
            btnNext.setEnabledStyle(false)
        end
    end

    -- 6. 防御塔模组 & AI 分路集火高亮同步
    local curTowerMode = Commands.getTowerMode(lp)
    for mKey, b in pairs(_towerModeBtns) do
        if type(b.setActive) == "function" then
            b.setActive(mKey == curTowerMode)
        end
    end

    -- 三路兵团兵力 + 战术指令冷却
    local AITeam = require "modules.ally_ai"
    if _laneCountsText ~= nil and _laneCountsText ~= 0 then
        local counts = AITeam.getLaneFighterCounts()
        Bridge.UI.setText(_laneCountsText,
            Bridge.Util.colorText("fb923c", "左 " .. (counts[1] or 0))
            .. Bridge.Util.colorText("475569", "  /  ")
            .. Bridge.Util.colorText("38bdf8", "中 " .. (counts[2] or 0))
            .. Bridge.Util.colorText("475569", "  /  ")
            .. Bridge.Util.colorText("c084fc", "右 " .. (counts[3] or 0)))
    end

    local ts = AITeam.getTacticState()
    local curFocus = ts.focusLane or 0
    for laneIdx, b in pairs(_focusLaneBtns) do
        if type(b.setActive) == "function" then
            b.setActive(laneIdx == curFocus)
        end
    end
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

    -- 快捷横条「挑战」红点同步（全部 6 项任意可打且已解锁即亮红点）
    local Challenge = require "modules.challenge_system"
    local st = Challenge.getEntryStates()
    if _challengeDot ~= nil then
        local wave = Defense.state.currentWave or 0
        local anyReady = (not st.busy) and (
            (st.gold ~= nil and st.gold.ready and wave >= st.gold.wave)
            or (st.xp ~= nil and st.xp.ready and wave >= st.xp.wave)
            or (st.gear.ready and wave >= st.gear.wave)
            or (st.talent ~= nil and st.talent.ready and wave >= st.talent.wave)
            or (st.trial.ready and wave >= st.trial.wave)
            or (st.goblin.ready and wave >= st.goblin.wave)
        )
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
                string.format("免费回到基地前方。|n靠近标记建筑 %g 范围即断破阵；|n驻守可阻止再读条，无需施法。", FrontlineCfg.guardRadius)
        end,
        upgrade = function(lp)
            local cost = Hero.getUpgradeCost(lp)
            return "|cffffd166强化属性 [-up]|r",
                string.format("花费 %d 金币提升全属性 +%d，并立即恢复 %d 生命与 %d 魔法。|n智力会大幅强化法系技能威力！",
                    cost, Config.costs.upgradeAmount, Config.costs.upgradeHealHp, Config.costs.upgradeHealMp)
        end,
        tower = function(lp)
            local cost = Commands.getTowerCost(lp)
            local cnt = Commands.getTowerCount(lp)
            return "|cffffd166建造箭塔 [-tower]|r",
                string.format("个人自建 %d/%d；赠塔不占名额。|n%d 金币：在英雄身旁建塔（享波次+军团强化，自带寒霜减速与 3 目标齐射）。|n自建塔阵亡后返还名额。",
                    cnt, Config.costs.maxTowersPerPlayer, cost)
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
    local icSize = opts.iconSize or 0.018
    local icPad = opts.iconPad or 0.004
    local statusW = opts.statusW or 0.048
    local statusPad = opts.statusPad or 0.004
    local titleLeft = icPad + icSize + 0.003
    local titleW = math.max(0.024, w - titleLeft - statusW - statusPad - 0.002)
    local box = UiKit.CreateBox({
        name = opts.name,
        parent = opts.parent,
        w = w,
        h = h,
        borderTex = UiLayoutCfg.tex.borderSlate,
        fillTex = UiLayoutCfg.tex.fillSlate,
        inset = 0.0012,
    })

    local icon = Bridge.UI.createBackdrop(opts.name .. "_ico", box.root, opts.icon, icSize, icSize)
    Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.LEFT, box.root, Bridge.UI.Anchor.LEFT, icPad, 0)
    Bridge.UI.setIgnoreTrackEvents(icon, true)

    local title = Bridge.UI.createText(opts.name .. "_title", box.root,
        UiKit.Color("textMain", opts.title), opts.titleFontSize or 0.0110, Bridge.UI.Align.LEFT, titleW, 0.020)
    Bridge.UI.setRelPos(title, Bridge.UI.Anchor.LEFT, box.root, Bridge.UI.Anchor.LEFT, titleLeft, 0)
    Bridge.UI.setIgnoreTrackEvents(title, true)

    local status = Bridge.UI.createText(opts.name .. "_st", box.root, "...", opts.statusFontSize or 0.0104,
        Bridge.UI.Align.RIGHT, statusW, 0.018)
    Bridge.UI.setRelPos(status, Bridge.UI.Anchor.RIGHT, box.root, Bridge.UI.Anchor.RIGHT, -statusPad, 0)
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
        setEnabledStyle = function(en)
            box.setAlpha(en and 255 or 165, en and 255 or 165)
            Bridge.UI.setAlpha(icon, en and 255 or 150)
        end,
    }
end

---构建底部系统快捷横条（位于英雄状态栏正上方 x: 0.196~0.510, y: 0.148~0.174；标注 F3/F5/F7/V 热键）
local function buildSysRibbon(gameUI)
    local rc = UiLayoutCfg.hud.sysRibbon
    local entries = {
        { id = "pet",       label = "装备F3", icon = [[ReplaceableTextures\CommandButtons\BTNSheep.blp]],
          click = function() require("ui.panel_pet").toggleModal() end },
        { id = "eqshop",    label = "商城F5", icon = [[ReplaceableTextures\CommandButtons\BTNClawsOfAttack.blp]],
          click = function() Shop.toggleEquipShop() end },
        { id = "challenge", label = "挑战F7", icon = [[ReplaceableTextures\CommandButtons\BTNChestOfGold.blp]],
          click = function() require("ui.panel_challenge").toggleModal() end },
        { id = "army",      label = "军团V",  icon = [[ReplaceableTextures\CommandButtons\BTNGauntletsOfOgrePower.blp]],
          click = function() require("modules.army").toggleModal() end },
        { id = "meta",      label = "成长F8", icon = [[ReplaceableTextures\CommandButtons\BTNTome.blp]],
          click = function() require("ui.panel_meta").toggle() end },
        { id = "help",      label = "说明",   icon = [[ReplaceableTextures\CommandButtons\BTNTomeOfRetraining.blp]],
          click = function() UiPool.toggle("help") end },
    }
    local count = #entries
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

    for i = 1, #entries do
        local e = entries[i]
        local b = UiKit.CreateButton({
            name = "hud_sys_btn_" .. e.id,
            parent = _ribbonRoot,
            w = btnW,
            h = rc.h,
            text = UiKit.Color("textMain", e.label),
            fontSize = 0.0094,
            style = "slate",
            icon = e.icon,
            iconSize = 0.013,
            iconPad = 0.0025,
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
        UiKit.Color("gold", "战术指令"), 0.0114, Bridge.UI.Align.LEFT, 0.062, 0.018)
    Bridge.UI.setRelPos(headerTitle, Bridge.UI.Anchor.LEFT, _headerBar, Bridge.UI.Anchor.LEFT, 0.005, 0)
    Bridge.UI.setIgnoreTrackEvents(headerTitle, true)

    _camBtn = UiKit.CreateButton({
        name = "def_ui_cam",
        parent = _headerBar,
        w = 0.044,
        h = 0.018,
        text = UiKit.Color("cyan", "视:标准"),
        fontSize = 0.0090,
        style = "slate",
        onClick = function()
            _camIdx = (_camIdx % #CAM_DISTANCES) + 1
            local lp = Bridge.Player.localPlayer()
            if lp ~= nil and type(Bridge.Player.setCameraDistance) == "function" then
                Bridge.Player.setCameraDistance(lp, CAM_DISTANCES[_camIdx], 0.25)
            end
            if type(_camBtn.setText) == "function" then
                _camBtn.setText(UiKit.Color("cyan", "视:" .. CAM_LABELS[_camIdx]))
            end
        end,
    })
    Bridge.UI.setRelPos(_camBtn.root, Bridge.UI.Anchor.RIGHT, _headerBar, Bridge.UI.Anchor.RIGHT, -0.044, 0)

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

    -- 提前出怪/无尽 + 强属性×5 + 修满基地 三栏快捷行
    local up5W = 0.027
    local repFullW = 0.027
    local nextBtn = createTacticRow({
        name = "def_ui_act_next",
        parent = parentBox,
        w = cw - up5W - repFullW - 0.004,
        h = 0.026,
        icon = [[ReplaceableTextures\CommandButtons\BTNHornOfFog.blp]],
        iconSize = 0.014,
        iconPad = 0.003,
        title = "出怪",
        titleFontSize = 0.0096,
        statusFontSize = 0.0090,
        statusW = 0.046,
        statusPad = 0.003,
        onClick = function()
            if Defense.state.canStartEndless and not Defense.state.endlessMode then
                UiSync.request("startEndless")
            else
                UiSync.request("next")
            end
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

    local up5Btn = UiKit.CreateButton({
        name = "def_ui_act_up5",
        parent = parentBox,
        w = up5W,
        h = 0.026,
        text = UiKit.Color("gold", "强5"),
        fontSize = 0.0094,
        style = "gold",
        onClick = function()
            UiSync.request("upgrade", "5")
        end,
        onEnter = function()
            _hoveredId = "upgrade"
            updateHoveredTooltip(Bridge.Player.localPlayer())
            _tipBox.setVisible(true)
        end,
        onLeave = function()
            if _hoveredId == "upgrade" then
                _hoveredId = nil
                _tipBox.setVisible(false)
            end
        end,
    })
    Bridge.UI.setRelPos(up5Btn.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT, cw - up5W - repFullW - 0.002, -0.095)
    _buttonsById["upgrade5"] = up5Btn

    _repairFullBtn = UiKit.CreateButton({
        name = "def_ui_act_repfull",
        parent = parentBox,
        w = repFullW,
        h = 0.026,
        text = UiKit.Color("ok", "修满"),
        fontSize = 0.0094,
        style = "green",
        onClick = function()
            UiSync.request("repairFull")
        end,
        onEnter = function()
            _hoveredId = "repair"
            updateHoveredTooltip(Bridge.Player.localPlayer())
            _tipBox.setVisible(true)
        end,
        onLeave = function()
            if _hoveredId == "repair" then
                _hoveredId = nil
                _tipBox.setVisible(false)
            end
        end,
    })
    Bridge.UI.setRelPos(_repairFullBtn.root, Bridge.UI.Anchor.TOP_RIGHT, parentBox, Bridge.UI.Anchor.TOP_RIGHT, 0, -0.095)

    -- 自建塔模组切换行（霜 / 狙 / 元）
    local tmDefs = {
        { key = "frost",   label = "塔:霜" },
        { key = "sniper",  label = "塔:狙" },
        { key = "element", label = "塔:元" },
    }
    local tmW = (cw - 0.006) / 3
    for i = 1, #tmDefs do
        local td = tmDefs[i]
        local b = UiKit.CreateButton({
            name = "def_ui_tm_" .. td.key,
            parent = parentBox,
            w = tmW,
            h = 0.020,
            text = UiKit.Color("cyan", td.label),
            fontSize = 0.0090,
            style = "tab",
            active = (td.key == "frost"),
            onClick = function()
                UiSync.request("towerMode", td.key)
            end,
        })
        Bridge.UI.setRelPos(b.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT,
            (i - 1) * (tmW + 0.003), -0.125)
        _towerModeBtns[td.key] = b
    end

    -- 三路军团区
    local sec2 = Bridge.UI.createText("def_ui_sec2", parentBox, UiKit.Color("textSub", "三路军团"),
        0.0102, Bridge.UI.Align.LEFT, 0.080, 0.015)
    Bridge.UI.setRelPos(sec2, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT, 0.002, -0.150)
    Bridge.UI.setIgnoreTrackEvents(sec2, true)

    local sec2r = Bridge.UI.createText("def_ui_sec2r", parentBox, UiKit.Color("textSub", "兵力"),
        0.0102, Bridge.UI.Align.RIGHT, 0.050, 0.015)
    Bridge.UI.setRelPos(sec2r, Bridge.UI.Anchor.TOP_RIGHT, parentBox, Bridge.UI.Anchor.TOP_RIGHT, -0.002, -0.150)
    Bridge.UI.setIgnoreTrackEvents(sec2r, true)

    local laneBox = UiKit.CreateBox({
        name = "def_ui_lane_box",
        parent = parentBox,
        w = cw,
        h = 0.019,
        borderTex = UiLayoutCfg.tex.borderDim,
        fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0010,
        ignoreTrack = true,
    })
    Bridge.UI.setRelPos(laneBox.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT, 0, -0.167)

    _laneCountsText = Bridge.UI.createText("def_ui_lanes", laneBox.root, "", 0.0104,
        Bridge.UI.Align.CENTER, cw - 0.006, 0.016)
    Bridge.UI.setRelPos(_laneCountsText, Bridge.UI.Anchor.CENTER, laneBox.root, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(_laneCountsText, true)

    -- AI 集火分路按钮行（均衡 / 左 / 中 / 右）
    local laneDefs = {
        { idx = 0, label = "全路" },
        { idx = 1, label = "集左" },
        { idx = 2, label = "集中" },
        { idx = 3, label = "集右" },
    }
    local lnW = (cw - 0.006) / 4
    for i = 1, #laneDefs do
        local ld = laneDefs[i]
        local b = UiKit.CreateButton({
            name = "def_ui_lane_focus_" .. ld.idx,
            parent = parentBox,
            w = lnW,
            h = 0.020,
            text = UiKit.Color("textMain", ld.label),
            fontSize = 0.0088,
            style = "tab",
            active = (ld.idx == 0),
            onClick = function()
                UiSync.request("tacticLane", tostring(ld.idx))
            end,
        })
        Bridge.UI.setRelPos(b.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT,
            (i - 1) * (lnW + 0.002), -0.190)
        _focusLaneBtns[ld.idx] = b
    end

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
            h = 0.027,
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
            0, -0.214 - (i - 1) * 0.031)
        _buttonsById[t.id] = rowBtn
    end

    buildSysRibbon(gameUI)
    createTooltipWindow(gameUI, dc)
    createHelpModal(gameUI)
    require("ui.panel_meta").init()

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

    -- 绑定全局安全无冲突热键（彻底避开 Alt+F4 与 F6 快速保存；经 Bridge.Event.onKeyDown 过滤修饰键与聊天框）
    if Bridge.Event ~= nil and type(Bridge.Event.onKeyDown) == "function" then
        Bridge.Event.onKeyDown(0x71, function() UiSync.request("recall") end)                          -- F2 回城
        Bridge.Event.onKeyDown(0x47, function() UiSync.request("bagLootGround", "") end)               -- G  一键捡地装
        Bridge.Event.onKeyDown(0x72, function() require("ui.panel_pet").toggleModal() end)             -- F3 装备中心
        Bridge.Event.onKeyDown(0x74, function() Shop.toggleEquipShop() end)                            -- F5 装备商城
        Bridge.Event.onKeyDown(0x76, function() require("ui.panel_challenge").toggleModal() end)       -- F7 战场挑战
        Bridge.Event.onKeyDown(0x77, function() require("ui.panel_meta").toggle() end)                 -- F8 局外成长
        Bridge.Event.onKeyDown(0x56, function() require("modules.army").toggleModal() end)             -- V  军团强化
        Bridge.Event.onKeyDown(0x54, function()                                                        -- T  天赋三选一
            local Talent = require "modules.talent_system"
            if Talent.isPanelVisible() then
                Talent.hidePanel()
            elseif Talent.getPendingCount(Bridge.Player.localPlayer()) > 0 then
                Talent.showPanel()
            end
        end)
    end
    if Bridge.Event ~= nil and type(Bridge.Event.onEsc) == "function" then
        Bridge.Event.onEsc(function(p)
            if Bridge.Player.isLocal(p) then
                _hoveredId = nil
                if _tipBox ~= nil then
                    _tipBox.setVisible(false)
                end
            end
        end)
    end

    Bridge.Log.info("[UIPanel] 左侧精简战术栏、底部快捷横条与安全热键（F2/G/F3/F5/F7/F8/V/T/ESC）就绪")
end

return UIPanel
