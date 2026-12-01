---左侧战术指令 UI 面板、悬浮提示框与玩法说明弹窗模块
---交互点击经 core.ui_sync 网关广播后同步执行；折叠、弹窗与刷新严格仅修改本机 UI 展示

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local UiLayoutCfg = require "config.ui_layout_cfg"
local Config = require "config.init"
local Defense = require "modules.defense"
local Hero = require "modules.hero_system"
local Waves = require "modules.wave_director"
local Shop = require "modules.shop_upgrade"
local EquipUI = require "ui.panel_equip"
local Army = require "modules.army"

---@class GameUIPanel
local UIPanel = {}

local PANEL_W = 0.214
local PANEL_FULL_H = 0.276
local PANEL_MINI_H = 0.026

---@type CoreActionButton[]
local _buttons = {}
---@type table<string, any> 按钮 id -> 按钮对象（新增战术/挑战按钮按 id 刷新）
local _buttonsById = {}
---@type any|nil 三路兵团兵力显示文本
local _laneCountsText = nil
---@type any|nil 挑战就绪小红点
local _challengeDot = nil
---@type string|nil 仅本机 UI 悬停态，禁止被同步游戏逻辑读取
local _hoveredId = nil
local _isCollapsed = false
local _isHelpOpen = false

local _panelBg = nil
local _panelDark = nil
local _headerLine = nil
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
        "|cffffcc00【胜利目标】|r|n保护基地城堡，抵御 10 波亡灵进攻；与 AI 队友一起推进，摧毁地图上方亡灵主城即可获胜。",
        "|n|n|cff66ccff【英雄自定义技能 · 烈阳星术师】|r",
        "|n|cffff9933[Q] 炽焰陨星|r：天火坠落爆裂 + 4 圈螺旋烈焰 + 3 跳焦土灼烧（冷却 6s / 耗蓝 45）",
        "|n|cff66ddff[W] 极寒星阵|r：六芒冰阵 + 4 波暴雪 40% 减速 + 终结冰晶碎裂（冷却 8s / 耗蓝 55）",
        "|n|cff66ff88[E] 圣炎灵盾|r：立即回血 +6护甲 +20%移速，4 颗凤凰火球环绕灼烧 5s（冷却 11s / 耗蓝 50）",
        "|n|cffffdd44[R] 星辰天罚|r：2.6 秒星陨天雷火柱轰击 + 终焉超新星大爆裂（冷却 22s / 耗蓝 100）",
        "|n|n|cffff88cc【装备系统】|r|n击杀怪物概率掉落装备：普通怪 0.8%、精英 35%、BOSS 必掉；「装备商店」出售基础装备（三合一可合成二阶）。点击左侧「装备面板」打开纸娃娃界面：点背包中的装备穿戴到对应部位，点已穿戴部位卸下；集齐 3 件同名装备（身上+背包合计）自动合成进阶；一键穿戴可快速换装。",
        "|n|n|cff66ffcc【战斗加成】|r|n装备提供 攻击/护甲/生命/三围/物理暴击/法术暴击/吸血/反伤/回复/移速/冷却缩减。|n|cffff5555红色大字=物理暴击|r，|cff5599ff蓝色大字=法术暴击|r（放大整次 Q/W/E/R 伤害），绿色=吸血，紫色=反伤；冷却缩减直接降低技能冷却（上限 40%）。",
        "|n|n|cff66ffcc【升级三选一】|r|n英雄每次升级随机抽 3 项天赋：强化自己/强化军团/削弱敌人，点击即生效（-talent 可重开面板）。",
        "|n|n|cff66ffcc【挑战与悬赏】|r|n基地西侧「魔法宝库」售卖黄金/经验/装备/天赋四类挑战令：选中单位右键宝库购买，立即召唤首领，击杀领奖（-chal 查看详情）；多面板悬赏任务完成给全员金币；装备面板可强化已穿装备（每星 +6%）。",
        "|n|n|cffff6633【元素反应】|r|n火/冰/水/雷/光五系元素（属性技能+附魔武器命中附着 6 秒，商店有售火/冰附魔，水/雷/光附魔靠掉落）：|n融化 火+冰 ×2｜蒸发 火+水 ×1.8｜超载 火+雷 ×1.7｜感电 雷+水 ×1.7｜超导 冰+雷 ×1.6｜燎原 光+火 ×1.6｜冻结 水+冰 ×1.5(短暂冻结)｜极光 光+冰 ×1.5｜圣泉 光+水 ×1.5｜天罚 光+雷 ×1.8｜灵息 无属性 ×1.15|n同一敌人 6 秒内只承受一次反应，同属性命中只刷新附着。",
        "|n|n|cff66ffcc【军团强化与亡灵进化】|r|n「强化部队」花钱提升 AI 部队与 AI 英雄；亡灵大军每 90 秒进化一档，越拖越难，尽早推进！",
        "|n|n|cff66ffcc【后勤与敌方要塞】|r|nAI 队友在基地后方持续造兵并在第 3/6/9 波遭遇敌方英雄；波次间隙可能触发黄金雨/突袭/祝福。",
        "|n|n|cffcccccc【快捷指令】|r|n-hg 回城 | -up 强化 | -tower 建塔 | -repair 修基地 | -next 提前出怪|n-eq 装备面板 | -eqw N 穿戴背包N | -equ 部位 卸下 | -sell N 出售 | -eqshop 装备商城",
    })
end

---仅获取指定玩家当前已建箭塔数量（与 Commands.getTowerCount 一致，避免模块循环依赖）
---@param p player|nil
---@return integer
local function getBuiltTowerCount(p)
    if p == nil then
        return 0
    end
    local pid = Bridge.Player.idOf(p)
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
    Bridge.japi.DzFrameSetText(_tipTitle, title)
    Bridge.japi.DzFrameSetText(_tipBody, body)
end

---根据当前状态刷新左侧面板各按钮动态文本与颜色（仅操作本地 UI）
---@return boolean|nil
local function refreshPanel()
    if _panelBg == nil then
        return false
    end

    local lp = Bridge.Player.localPlayer()
    local gold = lp ~= nil and Bridge.Player.getGold(lp) or 0
    local hero = Hero.get(lp)
    local heroAlive = Bridge.Unit.isAlive(hero)
    local gameOver = Defense.state.isGameOver

    -- 1. 回城
    local btnRecall = _buttons[1]
    if btnRecall ~= nil then
        local ok = (not gameOver) and heroAlive
        btnRecall.setSubText(ok and "|cff66ccff回城 (-hg)|r" or "|cff999999复活中...|r")
        btnRecall.setEnabledStyle(ok)
    end

    -- 2. 强化属性
    local btnUp = _buttons[2]
    if btnUp ~= nil then
        local upCost = Hero.getUpgradeCost(lp)
        local upCnt = Hero.getUpgradeCount(lp)
        local ok = (not gameOver) and heroAlive and gold >= upCost
        local color = (not gameOver and heroAlive) and (gold >= upCost and "66ff66" or "ff6666") or "999999"
        btnUp.setSubText(Bridge.Util.colorText(color, string.format("%dG|Lv%d(+%d)", upCost, upCnt, Config.costs.upgradeAmount)))
        btnUp.setEnabledStyle(ok)
    end

    -- 3. 建造箭塔
    local btnTower = _buttons[3]
    if btnTower ~= nil then
        local tCnt = getBuiltTowerCount(lp)
        local tMax = Config.costs.maxTowersPerPlayer
        local tCost = getNextTowerCost(lp)
        if tCnt >= tMax then
            btnTower.setSubText(Bridge.Util.colorText("ffaa33", string.format("已满 %d/%d", tCnt, tMax)))
            btnTower.setEnabledStyle(false)
        else
            local ok = (not gameOver) and heroAlive and gold >= tCost
            local color = (not gameOver and heroAlive) and (gold >= tCost and "66ff66" or "ff6666") or "999999"
            btnTower.setSubText(Bridge.Util.colorText(color, string.format("%dG | %d/%d", tCost, tCnt, tMax)))
            btnTower.setEnabledStyle(ok)
        end
    end

    -- 4. 修理基地
    local btnRepair = _buttons[4]
    if btnRepair ~= nil then
        local base = Defense.state.baseUnit
        local rCost = Config.costs.repairBase
        if not Bridge.Unit.isAlive(base) then
            btnRepair.setSubText(Bridge.Util.colorText("999999", "基地被毁"))
            btnRepair.setEnabledStyle(false)
        elseif Bridge.Unit.getHp(base) >= Bridge.Unit.getMaxHp(base) - 1 then
            btnRepair.setSubText(Bridge.Util.colorText("aaaaaa", string.format("%dG|满血", rCost)))
            btnRepair.setEnabledStyle(false)
        else
            local ok = (not gameOver) and gold >= rCost
            local color = ok and "66ff66" or "ff6666"
            btnRepair.setSubText(Bridge.Util.colorText(color, string.format("%dG|+%d", rCost, Config.costs.repairAmount)))
            btnRepair.setEnabledStyle(ok)
        end
    end

    -- 5. 提前出怪
    local btnNext = _buttons[5]
    if btnNext ~= nil then
        local counting = Waves.isCountingDown()
        if counting then
            btnNext.setSubText(Bridge.Util.colorText("66ddff", string.format("提前 +%dG", Config.costs.skipWaveBonus)))
            btnNext.setEnabledStyle(true)
        else
            btnNext.setSubText(Bridge.Util.colorText("999999", "战斗中"))
            btnNext.setEnabledStyle(false)
        end
    end

    -- 6. 装备面板
    local btnEquip = _buttons[6]
    if btnEquip ~= nil then
        btnEquip.setSubText(Bridge.Util.colorText("cc88ff", "穿戴 / -eq"))
        btnEquip.setEnabledStyle(not gameOver)
    end

    -- 7. 军团强化
    local btnArmy = _buttons[7]
    if btnArmy ~= nil then
        btnArmy.setSubText(Bridge.Util.colorText("66ddff", "强化 / -army"))
        btnArmy.setEnabledStyle(not gameOver)
    end

    -- 8. 补给商店
    local btnSupply = _buttons[8]
    if btnSupply ~= nil then
        btnSupply.setSubText(Bridge.Util.colorText("66ff66", "药水"))
        btnSupply.setEnabledStyle(not gameOver)
    end

    -- 9. 装备商城
    local btnShop = _buttons[9]
    if btnShop ~= nil then
        btnShop.setSubText(Bridge.Util.colorText("ffaa44", "购买 / 附魔"))
        btnShop.setEnabledStyle(not gameOver)
    end

    -- 10. 玩法说明
    local btnHelp = _buttons[10]
    if btnHelp ~= nil then
        btnHelp.setSubText(_isHelpOpen and "|cffffcc00点击关闭|r" or "|cffcccccc查看说明|r")
        btnHelp.setEnabledStyle(true)
    end

    if _hoveredId ~= nil then
        updateHoveredTooltip(lp)
    end

    -- 三路兵团兵力 + 战术按钮冷却 + 挑战红点（附加区；数据源均为同步状态）
    if _laneCountsText ~= nil and _laneCountsText ~= 0 then
        local AITeam = require "modules.ally_ai"
        local counts = AITeam.getLaneFighterCounts()
        Bridge.japi.DzFrameSetText(_laneCountsText, Bridge.Util.colorText("a7b0c0",
            string.format("三路兵团 |cffff6a3d%d|r |cff5ce1e6%d|r |cffb86bff%d|r",
                counts[1] or 0, counts[2] or 0, counts[3] or 0)))
    end
    do
        local AITeam = require "modules.ally_ai"
        local ts = AITeam.getTacticState()
        local defs = { { id = "tacticHold", key = "hold" }, { id = "tacticPush", key = "push_all" }, { id = "tacticVolley", key = "volley" } }
        for i = 1, #defs do
            local btn = _buttonsById[defs[i].id]
            if btn ~= nil and btn.setSubText ~= nil then
                local cd = ts.ready[defs[i].key] or 0
                local def = ts.defs[defs[i].key]
                if cd > 0 then
                    btn.setSubText(Bridge.Util.colorText("e5484d", "冷却 " .. cd .. "s"))
                elseif (def.cost or 0) > 0 then
                    btn.setSubText(Bridge.Util.colorText("f5c451", def.cost .. "G"))
                else
                    btn.setSubText(Bridge.Util.colorText("66ff66", "免费"))
                end
            end
        end
        local Challenge = require "modules.challenge_system"
        local st = Challenge.getEntryStates()
        if _challengeDot ~= nil and _challengeDot ~= 0 then
            local anyReady = (st.gear.ready and not st.busy)
                or (st.trial.ready and not st.busy and Defense.state.currentWave >= st.trial.wave)
                or (st.goblin.ready and not st.busy and Defense.state.currentWave >= st.goblin.wave)
            Bridge.UI.setVisible(_challengeDot, anyReady == true)
        end
        local chBtn = _buttonsById["challenge"]
        if chBtn ~= nil and chBtn.setSubText ~= nil then
            chBtn.setSubText(st.busy and Bridge.Util.colorText("e5484d", "占用中")
                or Bridge.Util.colorText("a7b0c0", "T" .. st.gear.tier .. " 就绪"))
        end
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

    -- 帮助弹窗：内容较多，加高加大并降低底板透明度提升可读性（样式参数见 ui_style.lua）
    _helpBg = Bridge.UI.createBackdrop("def_help_modal", gameUI, modalTex, 0.40, 0.47)
    Bridge.UI.setAbsPos(_helpBg, Bridge.UI.Anchor.CENTER, 0.40, 0.315)
    Bridge.UI.setAlpha(_helpBg, 236)

    local helpTitle = Bridge.UI.createText(
        "def_help_title",
        _helpBg,
        "|cffffcc00烈阳守望 · 玩法与技能说明|r",
        0.013,
        Bridge.UI.Align.CENTER,
        0.33,
        0.022
    )
    Bridge.UI.setRelPos(helpTitle, Bridge.UI.Anchor.TOP, _helpBg, Bridge.UI.Anchor.TOP, 0, -0.010)
    Bridge.UI.setIgnoreTrackEvents(helpTitle, true)

    local helpBody = Bridge.UI.createText(
        "def_help_body",
        _helpBg,
        buildHelpContent(),
        0.0092,
        Bridge.UI.Align.LEFT_TOP,
        0.368,
        0.375
    )
    Bridge.UI.setRelPos(helpBody, Bridge.UI.Anchor.TOP_LEFT, _helpBg, Bridge.UI.Anchor.TOP_LEFT, 0.016, -0.036)
    Bridge.UI.setIgnoreTrackEvents(helpBody, true)

    local closeBg = Bridge.UI.createBackdrop("def_help_close_bg", _helpBg, btnTex, 0.085, 0.024)
    Bridge.UI.setRelPos(closeBg, Bridge.UI.Anchor.BOTTOM, _helpBg, Bridge.UI.Anchor.BOTTOM, 0, 0.012)
    Bridge.UI.setAlpha(closeBg, 235)

    local closeTxt = Bridge.UI.createText("def_help_close_txt", closeBg, "|cffffcc00关闭窗口|r", 0.011, Bridge.UI.Align.CENTER, 0.08, 0.02)
    Bridge.UI.setRelPos(closeTxt, Bridge.UI.Anchor.CENTER, closeBg, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(closeTxt, true)

    local closeBtn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "def_help_close_btn", closeBg, "", 0)
    if closeBtn ~= nil and closeBtn ~= 0 then
        Bridge.japi.DzFrameSetSize(closeBtn, 0.085, 0.024)
        if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
            Bridge.japi.DzFrameSetAllPoints(closeBtn, closeBg)
        else
            Bridge.UI.setRelPos(closeBtn, Bridge.UI.Anchor.CENTER, closeBg, Bridge.UI.Anchor.CENTER, 0, 0)
        end
        Bridge.UI.onEvent(closeBtn, Bridge.UI.Event.CLICK, function()
            _isHelpOpen = false
            Bridge.UI.setVisible(_helpBg, false)
        end)
    end

    Bridge.UI.setVisible(_helpBg, false)
end

---构建右侧悬浮提示窗
---@param gameUI any
local function createTooltipWindow(gameUI)
    local tipTex = [[UI\Widgets\ToolTips\Human\human-tooltip-background.blp]]
    _tipBg = Bridge.UI.createBackdrop("def_ui_tip", gameUI, tipTex, 0.18, 0.092)
    Bridge.UI.setAbsPos(_tipBg, Bridge.UI.Anchor.TOP_LEFT, 0.224, 0.475)
    Bridge.UI.setAlpha(_tipBg, 240)
    Bridge.UI.setIgnoreTrackEvents(_tipBg, true)

    _tipTitle = Bridge.UI.createText("def_ui_tip_title", _tipBg, "", 0.0115, Bridge.UI.Align.LEFT, 0.164, 0.018)
    Bridge.UI.setRelPos(_tipTitle, Bridge.UI.Anchor.TOP_LEFT, _tipBg, Bridge.UI.Anchor.TOP_LEFT, 0.008, -0.008)
    Bridge.UI.setIgnoreTrackEvents(_tipTitle, true)

    _tipBody = Bridge.UI.createText("def_ui_tip_body", _tipBg, "", 0.0096, Bridge.UI.Align.LEFT_TOP, 0.164, 0.058)
    Bridge.UI.setRelPos(_tipBody, Bridge.UI.Anchor.TOP_LEFT, _tipBg, Bridge.UI.Anchor.TOP_LEFT, 0.008, -0.028)
    Bridge.UI.setIgnoreTrackEvents(_tipBody, true)

    Bridge.UI.setVisible(_tipBg, false)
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
        equip = function()
            return "|cffffcc00装备面板 [-eq]|r",
                "打开纸娃娃装备面板：背包点击穿戴到部位，|n已穿部位点击卸下，支持出售模式。|n集齐 3 件同名装备自动合成进阶。"
        end,
        army = function()
            return "|cffffcc00军团强化 [-army]|r",
                "花费金币强化 AI 队友部队与 AI 英雄：|n攻击/生命/护甲三条线，全队共享等级。|n注意：亡灵大军也会随时间不断进化！"
        end,
        help = function()
            return "|cffffcc00玩法说明 [-help]|r",
                "展开或收起中央详细说明窗，|n查看过关目标、Q/W/E/R 技能、装备系统与指令。"
        end,
        shop = function()
            return "|cffffcc00补给商店 [-shop]|r",
                "打开补给面板，花费金币购买治疗/魔法药水。"
        end,
        eqshop = function()
            return "|cffffcc00装备商城 [-eqshop]|r",
                "网格商城购买基础与附魔装备（含顺劈/分裂/元素附魔流派）。|n装备入背包后经装备面板穿戴生效。"
        end,
        tacticHold = function()
            return "|cff5ce1e6铁壁固守（免费，冷却 120s）|r",
                "全部友军部队回防主基地固守 25 秒。|n波次高压时保住基地与箭塔。"
        end,
        tacticPush = function()
            return "|cff66ff66全线反推（150G，冷却 90s）|r",
                "守卫部队也加入进攻，全线压制推进 20 秒。|n清完波次后反推进攻亡灵要塞。"
        end,
        tacticVolley = function()
            return "|cffb86bff元素齐射（200G，冷却 60s）|r",
                "三路友军对防区内敌人打出五系元素齐射，|n英雄周围出现可见锁定特效圈。"
        end,
        challenge = function()
            return "|cfff5c451战场挑战|r",
                "打开挑战面板：传奇装备 Boss（T1~T5 阶位）、|n元素试炼碑、贪婪秘境哥布林。|n开启挑战不会暂停波次倒计时！"
        end,
    }
end

---创建并初始化左侧战术指令 UI 面板
function UIPanel.init()
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[UIPanel] 当前运行环境不支持 DzFrame UI，已降级为聊天指令模式")
        return
    end

    local gameUI = Bridge.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        Bridge.Log.warn("[UIPanel] DzGetGameUI 返回空，跳过 UI 创建")
        return
    end

    initTooltipBuilders()

    local panelTex = UiLayoutCfg.tex.panelTex
    local miniBtnTex = UiLayoutCfg.tex.cardTex

    _panelBg = Bridge.UI.createBackdrop("def_ui_panel", gameUI, panelTex, PANEL_W, PANEL_FULL_H)
    Bridge.UI.setAbsPos(_panelBg, Bridge.UI.Anchor.TOP_LEFT, 0.006, 0.475)
    Bridge.UI.setAlpha(_panelBg, 245)

    _panelDark = Bridge.UI.createBackdrop("def_ui_panel_dark", _panelBg, UiLayoutCfg.tex.darkBg, PANEL_W - 0.010, PANEL_FULL_H - 0.010)
    Bridge.UI.setAlpha(_panelDark, 215)
    Bridge.UI.setRelPos(_panelDark, Bridge.UI.Anchor.CENTER, _panelBg, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(_panelDark, true)

    local headerTitle = Bridge.UI.createText("def_ui_header", _panelBg, "|cffffcc00战术指令|r", 0.0112, Bridge.UI.Align.LEFT, 0.090, 0.016)
    Bridge.UI.setRelPos(headerTitle, Bridge.UI.Anchor.TOP_LEFT, _panelBg, Bridge.UI.Anchor.TOP_LEFT, 0.008, -0.005)
    Bridge.UI.setIgnoreTrackEvents(headerTitle, true)

    -- 顶部折叠/展开按钮
    local collapseBg = Bridge.UI.createBackdrop("def_ui_collapse_bg", _panelBg, miniBtnTex, 0.036, 0.018)
    Bridge.UI.setRelPos(collapseBg, Bridge.UI.Anchor.TOP_RIGHT, _panelBg, Bridge.UI.Anchor.TOP_RIGHT, -0.006, -0.004)
    Bridge.UI.setAlpha(collapseBg, 210)

    _collapseText = Bridge.UI.createText("def_ui_collapse_txt", collapseBg, "收起", 0.0095, Bridge.UI.Align.CENTER, 0.034, 0.016)
    Bridge.UI.setRelPos(_collapseText, Bridge.UI.Anchor.CENTER, collapseBg, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(_collapseText, true)

    -- 三路协防兵团兵力显示（Row 2；0.15s 节流刷新）
    _laneCountsText = Bridge.UI.createText("def_ui_lanes", _panelBg,
        "", 0.0088, Bridge.UI.Align.LEFT, PANEL_W - 0.016, 0.014)
    Bridge.UI.setRelPos(_laneCountsText, Bridge.UI.Anchor.TOP_LEFT, _panelBg, Bridge.UI.Anchor.TOP_LEFT, 0.008, -0.024)
    Bridge.UI.setIgnoreTrackEvents(_laneCountsText, true)

    _headerLine = Bridge.UI.createBackdrop("def_ui_hline", _panelBg, UiLayoutCfg.tex.goldBar, PANEL_W - 0.012, 0.002)
    Bridge.UI.setAlpha(_headerLine, 200)
    Bridge.UI.setRelPos(_headerLine, Bridge.UI.Anchor.TOP, _panelBg, Bridge.UI.Anchor.TOP, 0, -0.039)
    Bridge.UI.setIgnoreTrackEvents(_headerLine, true)

    _collapseBtn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "def_ui_collapse_btn", collapseBg, "", 0)
    if _collapseBtn ~= nil and _collapseBtn ~= 0 then
        Bridge.japi.DzFrameSetSize(_collapseBtn, 0.036, 0.018)
        if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
            Bridge.japi.DzFrameSetAllPoints(_collapseBtn, collapseBg)
        else
            Bridge.UI.setRelPos(_collapseBtn, Bridge.UI.Anchor.CENTER, collapseBg, Bridge.UI.Anchor.CENTER, 0, 0)
        end
        Bridge.UI.onEvent(_collapseBtn, Bridge.UI.Event.CLICK, function()
            _isCollapsed = not _isCollapsed
            Bridge.UI.setVisible(_contentBox, not _isCollapsed)
            Bridge.UI.setVisible(_laneCountsText, not _isCollapsed)
            Bridge.UI.setVisible(_headerLine, not _isCollapsed)
            local panelH = _isCollapsed and PANEL_MINI_H or PANEL_FULL_H
            Bridge.japi.DzFrameSetSize(_panelBg, PANEL_W, panelH)
            Bridge.japi.DzFrameSetSize(_panelDark, PANEL_W - 0.010, panelH - 0.008)
            Bridge.japi.DzFrameSetText(_collapseText, _isCollapsed and "展开" or "收起")
            if _isCollapsed then
                _hoveredId = nil
                Bridge.UI.setVisible(_tipBg, false)
            end
        end)
    end

    -- 按钮列表容器（2列×7行）
    _contentBox = Bridge.japi.DzCreateFrameByTagName("FRAME", "def_ui_content", _panelBg, "", 0)
    if _contentBox ~= nil and _contentBox ~= 0 then
        Bridge.japi.DzFrameSetSize(_contentBox, PANEL_W - 0.008, 0.228)
        Bridge.UI.setRelPos(_contentBox, Bridge.UI.Anchor.TOP_LEFT, _panelBg, Bridge.UI.Anchor.TOP_LEFT, 0.004, -0.042)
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
            id = "equip",
            title = "装备面板",
            icon = [[ReplaceableTextures\CommandButtons\BTNHelmutPurple.blp]],
            localAction = "equip",
        },
        {
            id = "army",
            title = "强化部队",
            icon = [[ReplaceableTextures\CommandButtons\BTNGauntletsOfOgrePower.blp]],
            localAction = "army",
        },
        {
            id = "shop",
            title = "补给商店",
            icon = [[ReplaceableTextures\CommandButtons\BTNPotionGreenSmall.blp]],
            localAction = "shop",
        },
        {
            id = "eqshop",
            title = "装备商城",
            icon = [[ReplaceableTextures\CommandButtons\BTNClawsOfAttack.blp]],
            localAction = "eqshop",
        },
        {
            id = "help",
            title = "玩法说明",
            icon = [[ReplaceableTextures\CommandButtons\BTNTomeOfRetraining.blp]],
            isLocalModal = true,
        },
        {
            id = "tacticHold",
            title = "铁壁固守",
            icon = [[ReplaceableTextures\CommandButtons\BTNHumanArmorUpThree.blp]],
            syncAction = "tacticHold",
        },
        {
            id = "tacticPush",
            title = "全线反推",
            icon = [[ReplaceableTextures\CommandButtons\BTNClawsOfAttack.blp]],
            syncAction = "tacticPush",
        },
        {
            id = "tacticVolley",
            title = "元素齐射",
            icon = [[ReplaceableTextures\CommandButtons\BTNOrbOfLightning.blp]],
            syncAction = "tacticVolley",
        },
        {
            id = "challenge",
            title = "战场挑战",
            icon = [[ReplaceableTextures\CommandButtons\BTNChestOfGold.blp]],
            localAction = "challenge",
        },
    }

    local parentBox = (_contentBox ~= nil and _contentBox ~= 0) and _contentBox or _panelBg
    for idx = 1, #items do
        local item = items[idx]
        local col = (idx - 1) % 2
        local row = math.floor((idx - 1) / 2)
        local btn = Bridge.UI.createActionButton({
            name = "def_ui_act_" .. item.id,
            parent = parentBox,
            w = 0.100,
            h = 0.029,
            icon = item.icon,
            title = item.title,
            subTitle = "...",
            onClick = function()
                if item.localAction == "shop" then
                    Shop.toggleModal()
                elseif item.localAction == "eqshop" then
                    Shop.toggleEquipShop()
                elseif item.localAction == "equip" then
                    EquipUI.toggleModal()
                elseif item.localAction == "army" then
                    Army.toggleModal()
                elseif item.localAction == "challenge" then
                    local ChallengeUI = require "ui.panel_challenge"
                    ChallengeUI.toggleModal()
                elseif item.isLocalModal then
                    _isHelpOpen = not _isHelpOpen
                    Bridge.UI.setVisible(_helpBg, _isHelpOpen)
                else
                    UiSync.request(item.syncAction)
                end
            end,
            onEnter = function()
                _hoveredId = item.id
                updateHoveredTooltip(Bridge.Player.localPlayer())
                Bridge.UI.setVisible(_tipBg, true)
            end,
            onLeave = function()
                if _hoveredId == item.id then
                    _hoveredId = nil
                    Bridge.UI.setVisible(_tipBg, false)
                end
            end,
        })
        Bridge.UI.setRelPos(btn.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT,
            0.002 + col * 0.104, -row * 0.032)
        _buttons[idx] = btn
        _buttonsById[item.id] = btn
    end

    -- 战场挑战就绪徽标（挑战按钮右上角）
    local chBtn = _buttonsById["challenge"]
    if chBtn ~= nil and chBtn.root ~= nil and chBtn.root ~= 0 then
        _challengeDot = Bridge.UI.createBackdrop("def_ui_ch_dot", chBtn.root,
            [[ReplaceableTextures\CommandButtons\BTNStarWand.blp]], 0.010, 0.010)
        Bridge.UI.setRelPos(_challengeDot, Bridge.UI.Anchor.TOP_RIGHT, chBtn.root, Bridge.UI.Anchor.TOP_RIGHT, -0.004, -0.002)
        Bridge.UI.setIgnoreTrackEvents(_challengeDot, true)
    end

    createTooltipWindow(gameUI)
    createHelpModal(gameUI)

    refreshPanel()
    Bridge.Timer.every(0.15, refreshPanel)

    Bridge.Log.info("[UIPanel] 左侧战术指令 UI 面板初始化完成")
end

return UIPanel
