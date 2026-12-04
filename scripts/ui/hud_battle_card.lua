---[L3] 右上角自绘战局情报卡（原位替代原生多面板）
---彻底消除原生多面板文字过小与「最高战力 200 (」截断问题；
---内置基地生命进度条、2×2 关键战况指标、悬赏任务进度条及折叠按钮，弹窗打开期间自动隐退。

local Bridge = require "bridge.engine_bridge"
local UiKit = require "ui.ui_kit"
local UiPool = require "ui.ui_pool"
local UiLayoutCfg = require "config.ui_layout_cfg"
local Commands = require "modules.commands"
local Defense = require "modules.defense"

---@class HudBattleCard
local BattleCard = {}

local _inited = false
local _isCollapsed = false
local _box = nil
local _root = nil
local _headerBar = nil
local _headerLine = nil
local _content = nil
local _waveText = nil
local _phaseBox = nil
local _phaseText = nil
local _collapseBtn = nil
local _baseBar = nil
local _enemyBar = nil
local _enemyProdText = nil
local _monstersVal = nil
local _killsVal = nil
local _towersVal = nil
local _powerVal = nil
local _questName = nil
local _questReward = nil
local _questCount = nil
local _questBar = nil

---创建 2×2 指标格子（左侧灰蓝标签 + 右侧亮色数值）
local function createMetricCell(name, parent, w, h, labelText)
    local cell = UiKit.CreateBox({
        name = name,
        parent = parent,
        w = w,
        h = h,
        borderTex = UiLayoutCfg.tex.borderDim,
        fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0010,
        ignoreTrack = true,
    })
    local lbl = Bridge.UI.createText(name .. "_lbl", cell.root, UiKit.Color("textSub", labelText),
        0.0102, Bridge.UI.Align.LEFT, w * 0.56, h - 0.004)
    Bridge.UI.setRelPos(lbl, Bridge.UI.Anchor.LEFT, cell.root, Bridge.UI.Anchor.LEFT, 0.004, 0)
    Bridge.UI.setIgnoreTrackEvents(lbl, true)

    local val = Bridge.UI.createText(name .. "_val", cell.root, "0",
        0.0110, Bridge.UI.Align.RIGHT, w * 0.44, h - 0.004)
    Bridge.UI.setRelPos(val, Bridge.UI.Anchor.RIGHT, cell.root, Bridge.UI.Anchor.RIGHT, -0.004, 0)
    Bridge.UI.setIgnoreTrackEvents(val, true)
    return cell, val
end

---刷新战局情报（0.25s 节流，纯本地 UI 渲染）
local function refresh()
    if not _inited or _root == nil then
        return false
    end
    local st = Defense.state
    local ct = Bridge.Util.colorText

    Bridge.UI.setText(_waveText, ct("ffd166", string.format("第 %d / %d 波", st.currentWave or 0, st.totalWaves or 10)))

    local phase = tostring(st.wavePhase or "准备中")
    local phaseHex = "38bdf8"
    local phaseBorder = UiLayoutCfg.tex.accentBlue
    if string.find(phase, "进攻", 1, true) or string.find(phase, "激战", 1, true) or string.find(phase, "BOSS", 1, true) then
        phaseHex = "f87171"
        phaseBorder = UiLayoutCfg.tex.accentRed
    elseif string.find(phase, "胜利", 1, true) then
        phaseHex = "4ade80"
        phaseBorder = UiLayoutCfg.tex.accentGreen
    elseif string.find(phase, "失败", 1, true) then
        phaseHex = "f87171"
        phaseBorder = UiLayoutCfg.tex.accentRed
    end
    _phaseBox.setBorderTex(phaseBorder)
    Bridge.UI.setText(_phaseText, ct(phaseHex, phase))

    -- 基地生命进度条
    if Bridge.Unit.isAlive(st.baseUnit) then
        local hp = math.floor((Bridge.Unit.getHp(st.baseUnit) or 0) + 0.5)
        local maxHp = math.max(1, math.floor((Bridge.Unit.getMaxHp(st.baseUnit) or 1) + 0.5))
        local ratio = hp / maxHp
        local fillTex = ratio > 0.5 and UiLayoutCfg.tex.barHp
            or (ratio > 0.25 and UiLayoutCfg.tex.barGold or UiLayoutCfg.tex.accentRed)
        _baseBar.setFillTex(fillTex)
        _baseBar.setRatio(ratio)
        _baseBar.setText(ct("ffffff", string.format("基地 %d / %d", hp, maxHp)))
    else
        _baseBar.setFillTex(UiLayoutCfg.tex.accentRed)
        _baseBar.setRatio(0)
        _baseBar.setText(ct("f87171", "基地已摧毁"))
    end

    -- 北境要塞进度条
    if _enemyBar ~= nil then
        local okEb, EnemyBase = pcall(require, "modules.enemy_base")
        if okEb and type(EnemyBase) == "table" and type(EnemyBase.getFortressStatus) == "function" then
            local fs = EnemyBase.getFortressStatus()
            if fs.necropolisAlive then
                local ratio = fs.necropolisHp / math.max(1, fs.necropolisMaxHp)
                if fs.shieldState == "locked" then
                    _enemyBar.setFillTex(UiLayoutCfg.tex.barGold)
                    _enemyBar.setRatio(ratio)
                    _enemyBar.setText(ct("ffd166", "魔神护盾·击杀魔王破盾"))
                else
                    _enemyBar.setFillTex(UiLayoutCfg.tex.accentRed)
                    _enemyBar.setRatio(ratio)
                    _enemyBar.setText(ct("ffffff", string.format("敌主城 %d/%d", fs.necropolisHp, fs.necropolisMaxHp)))
                end
            else
                _enemyBar.setFillTex(UiLayoutCfg.tex.barHp)
                _enemyBar.setRatio(0)
                _enemyBar.setText(ct("4ade80", "亡灵主城已摧毁"))
            end
            if _enemyProdText ~= nil then
                _enemyProdText.setText(ct(fs.aliveProduction > 0 and "fb923c" or "4ade80",
                    string.format("产线 %d/%d", fs.aliveProduction, fs.totalProduction)))
            end
        end
    end

    Bridge.UI.setText(_monstersVal, ct("f87171", tostring(st.aliveMonsters or 0)))
    Bridge.UI.setText(_killsVal, ct("f5f2eb", tostring(st.totalKills or 0)))
    Bridge.UI.setText(_towersVal, ct("ffd166", tostring(Commands.getLiveTowerCount())))
    Bridge.UI.setText(_powerVal, ct("c084fc", UiKit.FormatNumber(st.bestPowerScore or 0)))

    -- 悬赏进度
    local Quest = require "modules.quest"
    local q = Quest.getState()
    if q ~= nil then
        Bridge.UI.setText(_questName, ct("ffd166", "悬赏 · " .. tostring(q.name or "")))
        Bridge.UI.setText(_questReward, ct("4ade80", "+" .. tostring(q.reward or 0) .. "G"))
        Bridge.UI.setText(_questCount, ct("c5d0e0", string.format("进度 %d / %d", q.got or 0, q.need or 0)))
        local qRatio = (q.need or 0) > 0 and ((q.got or 0) / q.need) or 0
        _questBar.setRatio(qRatio)
    else
        Bridge.UI.setText(_questName, ct("ffd166", "悬赏任务"))
        Bridge.UI.setText(_questReward, ct("c5d0e0", "待开启"))
        Bridge.UI.setText(_questCount, ct("c5d0e0", "第 1 波开启后自动接取"))
        _questBar.setRatio(0)
    end

    if st.isGameOver then
        return false
    end
end

---初始化右上角战局情报卡（幂等）
function BattleCard.init()
    if _inited or not Bridge.UI.isAvailable() then
        return
    end
    local gameUI = Bridge.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        return
    end
    _inited = true

    local bc = UiLayoutCfg.hud.battleCard
    _box = UiKit.CreateBox({
        name = "hud_battle_card",
        parent = gameUI,
        w = bc.w,
        h = bc.fullH,
        borderTex = UiLayoutCfg.tex.borderGold,
        fillTex = UiLayoutCfg.tex.fillObsidianHud,
        inset = 0.0015,
    })
    _root = _box.root
    Bridge.UI.setAbsPos(_root, Bridge.UI.Anchor.TOP_RIGHT, bc.right, bc.top)

    _headerBar = Bridge.UI.createBackdrop("hud_bc_hbar", _root, UiLayoutCfg.tex.fillHeader, bc.w - 0.003, 0.024)
    Bridge.UI.setRelPos(_headerBar, Bridge.UI.Anchor.TOP, _root, Bridge.UI.Anchor.TOP, 0, -0.0015)
    Bridge.UI.setIgnoreTrackEvents(_headerBar, true)

    _waveText = Bridge.UI.createText("hud_bc_wave", _headerBar, "", 0.0114,
        Bridge.UI.Align.LEFT, 0.098, 0.018)
    Bridge.UI.setRelPos(_waveText, Bridge.UI.Anchor.LEFT, _headerBar, Bridge.UI.Anchor.LEFT, 0.005, 0)
    Bridge.UI.setIgnoreTrackEvents(_waveText, true)

    _phaseBox = UiKit.CreateBox({
        name = "hud_bc_phase_box",
        parent = _headerBar,
        w = 0.048,
        h = 0.017,
        borderTex = UiLayoutCfg.tex.accentBlue,
        fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0010,
        ignoreTrack = true,
    })
    Bridge.UI.setRelPos(_phaseBox.root, Bridge.UI.Anchor.RIGHT, _headerBar, Bridge.UI.Anchor.RIGHT, -0.025, 0)

    _phaseText = Bridge.UI.createText("hud_bc_phase_txt", _phaseBox.root, "", 0.0094,
        Bridge.UI.Align.CENTER, 0.046, 0.015)
    Bridge.UI.setRelPos(_phaseText, Bridge.UI.Anchor.CENTER, _phaseBox.root, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(_phaseText, true)

    _collapseBtn = UiKit.CreateButton({
        name = "hud_bc_collapse",
        parent = _headerBar,
        w = 0.018,
        h = 0.018,
        text = UiKit.Color("textSub", "-"),
        fontSize = 0.0110,
        style = "slate",
        onClick = function()
            _isCollapsed = not _isCollapsed
            Bridge.UI.setVisible(_content, not _isCollapsed)
            Bridge.UI.setVisible(_headerLine, not _isCollapsed)
            _box.setSize(bc.w, _isCollapsed and bc.miniH or bc.fullH)
            _collapseBtn.setText(UiKit.Color("textSub", _isCollapsed and "+" or "-"))
        end,
    })
    Bridge.UI.setRelPos(_collapseBtn.root, Bridge.UI.Anchor.RIGHT, _headerBar, Bridge.UI.Anchor.RIGHT, -0.004, 0)

    _headerLine = Bridge.UI.createBackdrop("hud_bc_hline", _root, UiLayoutCfg.tex.borderGold, bc.w - 0.004, 0.0015)
    Bridge.UI.setAlpha(_headerLine, 210)
    Bridge.UI.setRelPos(_headerLine, Bridge.UI.Anchor.TOP, _root, Bridge.UI.Anchor.TOP, 0, -0.026)
    Bridge.UI.setIgnoreTrackEvents(_headerLine, true)

    local cw = bc.w - 0.012
    local ch = bc.fullH - 0.032
    _content = Bridge.japi.DzCreateFrameByTagName("FRAME", "hud_bc_content", _root, "", 0)
    if _content ~= nil and _content ~= 0 then
        Bridge.japi.DzFrameSetSize(_content, cw, ch)
        Bridge.UI.setRelPos(_content, Bridge.UI.Anchor.TOP_LEFT, _root, Bridge.UI.Anchor.TOP_LEFT, 0.006, -0.029)
    end
    local parentBox = (_content ~= nil and _content ~= 0) and _content or _root

    -- 基地生命进度条（点击定位己方基地）
    _baseBar = UiKit.CreateProgressBar({
        name = "hud_bc_base_bar",
        parent = parentBox,
        w = cw,
        h = 0.020,
        fillTex = UiLayoutCfg.tex.barHp,
        text = "基地 3000 / 3000",
        fontSize = 0.0104,
    })
    Bridge.UI.setRelPos(_baseBar.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT, 0, -0.002)
    local baseClickBtn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "hud_bc_base_btn", _baseBar.root, "", 0)
    if baseClickBtn ~= nil and baseClickBtn ~= 0 then
        Bridge.japi.DzFrameSetSize(baseClickBtn, cw, 0.020)
        if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
            Bridge.japi.DzFrameSetAllPoints(baseClickBtn, _baseBar.root)
        end
        Bridge.UI.onEvent(baseClickBtn, Bridge.UI.Event.CLICK, function()
            local lp = Bridge.Player.localPlayer()
            local cfgBase = require("config.init").base
            if lp ~= nil and cfgBase ~= nil then
                Bridge.Player.panCamera(lp, cfgBase.x, cfgBase.y, 0.35)
            end
        end)
    end

    -- 2×2 关键战况指标
    local cellW = (cw - 0.004) / 2
    local cellH = 0.024
    local c1, v1 = createMetricCell("hud_bc_m1", parentBox, cellW, cellH, "场上怪")
    Bridge.UI.setRelPos(c1.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT, 0, -0.026)
    _monstersVal = v1

    local c2, v2 = createMetricCell("hud_bc_m2", parentBox, cellW, cellH, "总击杀")
    Bridge.UI.setRelPos(c2.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT, cellW + 0.004, -0.026)
    _killsVal = v2

    local c3, v3 = createMetricCell("hud_bc_m3", parentBox, cellW, cellH, "存活塔")
    Bridge.UI.setRelPos(c3.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT, 0, -0.053)
    _towersVal = v3

    local c4, v4 = createMetricCell("hud_bc_m4", parentBox, cellW, cellH, "战力")
    Bridge.UI.setRelPos(c4.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT, cellW + 0.004, -0.053)
    _powerVal = v4

    -- 北境要塞进度条 + 残余产线计数（点击定位敌方主城）
    local enemyW = cw - 0.056
    _enemyBar = UiKit.CreateProgressBar({
        name = "hud_bc_enemy_bar",
        parent = parentBox,
        w = enemyW,
        h = 0.018,
        fillTex = UiLayoutCfg.tex.accentRed,
        text = "敌主城",
        fontSize = 0.0094,
    })
    Bridge.UI.setRelPos(_enemyBar.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT, 0, -0.082)
    local enemyClickBtn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "hud_bc_enemy_btn", _enemyBar.root, "", 0)
    if enemyClickBtn ~= nil and enemyClickBtn ~= 0 then
        Bridge.japi.DzFrameSetSize(enemyClickBtn, enemyW, 0.018)
        if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
            Bridge.japi.DzFrameSetAllPoints(enemyClickBtn, _enemyBar.root)
        end
        Bridge.UI.onEvent(enemyClickBtn, Bridge.UI.Event.CLICK, function()
            local lp = Bridge.Player.localPlayer()
            local cfgEnemy = require("config.init").enemyBase
            if lp ~= nil and cfgEnemy ~= nil then
                Bridge.Player.panCamera(lp, cfgEnemy.x, cfgEnemy.y + 220, 0.35)
            end
        end)
    end
    local prodCell = UiKit.CreateBox({
        name = "hud_bc_prod_box",
        parent = parentBox,
        w = 0.052,
        h = 0.018,
        borderTex = UiLayoutCfg.tex.borderDim,
        fillTex = UiLayoutCfg.tex.fillInset,
        inset = 0.0010,
        ignoreTrack = true,
    })
    Bridge.UI.setRelPos(prodCell.root, Bridge.UI.Anchor.TOP_RIGHT, parentBox, Bridge.UI.Anchor.TOP_RIGHT, 0, -0.082)
    local prodTxt = Bridge.UI.createText("hud_bc_prod_txt", prodCell.root, "产线 8/8", 0.0088,
        Bridge.UI.Align.CENTER, 0.050, 0.016)
    Bridge.UI.setRelPos(prodTxt, Bridge.UI.Anchor.CENTER, prodCell.root, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(prodTxt, true)
    _enemyProdText = {
        setText = function(t) Bridge.UI.setText(prodTxt, t) end,
    }

    -- 悬赏任务卡片
    local questBox = UiKit.CreateBox({
        name = "hud_bc_quest",
        parent = parentBox,
        w = cw,
        h = 0.054,
        borderTex = UiLayoutCfg.tex.borderGold,
        fillTex = UiLayoutCfg.tex.fillTabActive,
        inset = 0.0012,
        ignoreTrack = true,
    })
    Bridge.UI.setRelPos(questBox.root, Bridge.UI.Anchor.TOP_LEFT, parentBox, Bridge.UI.Anchor.TOP_LEFT, 0, -0.105)

    _questName = Bridge.UI.createText("hud_bc_qname", questBox.root, "", 0.0104,
        Bridge.UI.Align.LEFT, cw - 0.054, 0.016)
    Bridge.UI.setRelPos(_questName, Bridge.UI.Anchor.TOP_LEFT, questBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.005, -0.004)
    Bridge.UI.setIgnoreTrackEvents(_questName, true)

    _questReward = Bridge.UI.createText("hud_bc_qrew", questBox.root, "", 0.0104,
        Bridge.UI.Align.RIGHT, 0.048, 0.016)
    Bridge.UI.setRelPos(_questReward, Bridge.UI.Anchor.TOP_RIGHT, questBox.root, Bridge.UI.Anchor.TOP_RIGHT, -0.005, -0.004)
    Bridge.UI.setIgnoreTrackEvents(_questReward, true)

    _questCount = Bridge.UI.createText("hud_bc_qcnt", questBox.root, "", 0.0100,
        Bridge.UI.Align.LEFT, cw - 0.010, 0.014)
    Bridge.UI.setRelPos(_questCount, Bridge.UI.Anchor.TOP_LEFT, questBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.005, -0.022)
    Bridge.UI.setIgnoreTrackEvents(_questCount, true)

    _questBar = UiKit.CreateProgressBar({
        name = "hud_bc_qbar",
        parent = questBox.root,
        w = cw - 0.010,
        h = 0.007,
        fillTex = UiLayoutCfg.tex.barGold,
    })
    Bridge.UI.setRelPos(_questBar.root, Bridge.UI.Anchor.BOTTOM, questBox.root, Bridge.UI.Anchor.BOTTOM, 0, 0.005)

    -- L2 抽屉（装备中心/商城/挑战/军团）开启期间保持右上角战局卡可见，方便随时监控基地血量与波次；
    -- 仅在 L3 全屏强遮挡弹窗（如天赋三选一/吞噬选择）期间隐退
    UiPool.onModalStateChanged(function(isOpen, _, topLayer)
        local hide = isOpen and (topLayer or 0) >= 3
        Bridge.UI.setVisible(_root, not hide)
    end)

    refresh()
    Bridge.Timer.every(UiLayoutCfg.refresh.board or 0.25, refresh)
    Bridge.Log.info("[BattleCard] 右上角自绘战局情报卡就绪")
end

return BattleCard
