---开局英雄选择模块
---玩家在中央面板或聊天指令中选择英雄，最多 60 秒；全员选定或超时后统一创建英雄并通知当前模式
---UI 点击仅通过 Bridge.Sync 广播，真正的状态变更与英雄创建全部在同步回调中执行

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local HeroSelectConfig = require("config.heroes_cfg").heroSelect
local UIStyle = require "ui.ui_style"
local UiLayout = require "config.ui_layout_cfg"
local UiKit = require "ui.ui_kit"

---@class GameHeroSelect
local HeroSelect = {}

local SELECT_TIME = HeroSelectConfig.timeLimit or 60
local _onReady, _createHero

---@type table<integer, integer> 玩家索引 -> 英雄选项序号
local _picked = {}
local _randomBonus = {}
---@type table[] 本地创建的界面句柄，用于统一销毁
local _frames = {}
---@type table[] 本地英雄卡片控件
local _cards = {}
local _diffBtns = {}
local _previewIdx = 1
local _previewTitle = nil
local _previewDesc = nil
local _confirmBtn = nil
local _randomBtn = nil

local _started = false
local _finished = false
local _remain = SELECT_TIME

---@type CoreTimerHandle|nil
local _tickHandle = nil
---@type CoreCountdownHandle|nil
local _countdownHandle = nil

local _uiRoot = nil
local _uiTimer = nil
local _uiStatus = nil

local finishSelection
local checkAllPicked
local refreshLocalUI

---判断是否为在线人类玩家
---@param p player|nil
---@return boolean
local function isOnlineUser(p)
    if p == nil then
        return false
    end
    if Bridge.Player.slotState(p) ~= Bridge.CONST.PLAYER_SLOT_STATE_PLAYING then
        return false
    end
    return Bridge.Player.isUser(p)
end

---获取本地玩家索引（无法获取时返回 -1）
---@return integer
local function localPlayerId()
    local lp = Bridge.Player.localPlayer()
    if lp == nil then
        return -1
    end
    return Bridge.Player.idOf(lp)
end

---获取玩家显示名
---@param p player
---@return string
local function playerName(p)
    return tostring(Bridge.Player.name(p) or ("玩家" .. (Bridge.Player.idOf(p) + 1)))
end

---获取英雄候选列表
---@return table[]
local function getOptions()
    return HeroSelectConfig.options
end

---统计在线玩家选择进度
---@return integer 已选择人数, integer 在线人数
local function countSelected()
    local done, total = 0, 0
    Bridge.Player.forEachUser(function(_, pid)
        total = total + 1
        if _picked[pid] ~= nil then
            done = done + 1
        end
    end)
    return done, total
end

---登记界面句柄，便于统一销毁
---@param frame any
---@return any
local function track(frame)
    if frame ~= nil and frame ~= 0 then
        _frames[#_frames + 1] = frame
    end
    return frame
end

---创建单张英雄卡片
---@param parent any 父界面
---@param idx integer 选项序号
---@param option table 英雄配置
local function createCard(parent, idx, option)
    local cardW, cardH = 0.188, 0.080
    local box = UiKit.CreateBox({
        name = "hero_pick_card_" .. idx,
        parent = parent,
        w = cardW,
        h = cardH,
        borderTex = UiLayout.tex.borderSlate,
        fillTex = UiLayout.tex.fillSlate,
        inset = 0.0014,
    })
    track(box.root)
    track(box.fill)

    local iconBox = UiKit.CreateBox({
        name = "hero_pick_icon_box_" .. idx,
        parent = box.root,
        w = 0.046,
        h = 0.046,
        borderTex = UiLayout.tex.borderGold,
        fillTex = UiLayout.tex.fillInset,
        inset = 0.0012,
        ignoreTrack = true,
    })
    Bridge.UI.setRelPos(iconBox.root, Bridge.UI.Anchor.LEFT, box.root, Bridge.UI.Anchor.LEFT, 0.008, 0)
    track(iconBox.root)
    track(iconBox.fill)

    local icon = track(Bridge.UI.createBackdrop("hero_pick_icon_" .. idx, iconBox.root, option.icon, 0.042, 0.042))
    Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.CENTER, iconBox.root, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(icon, true)

    local name = track(Bridge.UI.createText(
        "hero_pick_name_" .. idx,
        box.root,
        Bridge.Util.colorText(UiLayout.colors.textMain, option.name),
        0.0124,
        Bridge.UI.Align.LEFT,
        0.088,
        0.017
    ))
    Bridge.UI.setRelPos(name, Bridge.UI.Anchor.TOP_LEFT, box.root, Bridge.UI.Anchor.TOP_LEFT, 0.060, -0.006)
    Bridge.UI.setIgnoreTrackEvents(name, true)

    local tag = track(Bridge.UI.createText(
        "hero_pick_tag_" .. idx,
        box.root,
        Bridge.Util.colorText(UiLayout.colors.gold, option.tag or ""),
        0.0106,
        Bridge.UI.Align.LEFT,
        0.120,
        0.014
    ))
    Bridge.UI.setRelPos(tag, Bridge.UI.Anchor.TOP_LEFT, box.root, Bridge.UI.Anchor.TOP_LEFT, 0.060, -0.024)
    Bridge.UI.setIgnoreTrackEvents(tag, true)

    local desc = track(Bridge.UI.createText(
        "hero_pick_desc_" .. idx,
        box.root,
        Bridge.Util.colorText("d8dfea", option.desc or ""),
        0.0102,
        Bridge.UI.Align.LEFT_TOP,
        0.120,
        0.034
    ))
    Bridge.UI.setRelPos(desc, Bridge.UI.Anchor.TOP_LEFT, box.root, Bridge.UI.Anchor.TOP_LEFT, 0.060, -0.040)
    Bridge.UI.setIgnoreTrackEvents(desc, true)

    local mark = track(Bridge.UI.createText(
        "hero_pick_mark_" .. idx,
        box.root,
        Bridge.Util.colorText(UiLayout.colors.ok, "已选择"),
        0.0104,
        Bridge.UI.Align.RIGHT,
        0.048,
        0.015
    ))
    Bridge.UI.setRelPos(mark, Bridge.UI.Anchor.TOP_RIGHT, box.root, Bridge.UI.Anchor.TOP_RIGHT, -0.007, -0.007)
    Bridge.UI.setVisible(mark, false)
    Bridge.UI.setIgnoreTrackEvents(mark, true)

    local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "hero_pick_btn_" .. idx, box.root, "", 0)
    if btn ~= nil and btn ~= 0 then
        track(btn)
        Bridge.UI.setSize(btn, cardW, cardH)
        if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
            Bridge.japi.DzFrameSetAllPoints(btn, box.root)
        else
            Bridge.UI.setRelPos(btn, Bridge.UI.Anchor.CENTER, box.root, Bridge.UI.Anchor.CENTER, 0, 0)
        end
        Bridge.UI.onEvent(btn, Bridge.UI.Event.CLICK, function()
            if _finished or _picked[localPlayerId()] ~= nil then
                return
            end
            if _previewIdx == idx then
                UiSync.request("heroPick", tostring(idx))
            else
                _previewIdx = idx
                refreshLocalUI()
            end
        end)
        Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
            if not _finished and _picked[localPlayerId()] == nil then
                box.setBorderTex(UiLayout.tex.borderGoldBright)
                box.setFillTex(UiLayout.tex.fillSlateHover)
            end
        end)
        Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
            if not _finished then
                refreshLocalUI()
            end
        end)
    end

    _cards[idx] = {
        bg = box.root,
        box = box,
        iconBox = iconBox,
        mark = mark,
    }
end

---构建本地选人面板
local function buildUI()
    if not Bridge.UI.isAvailable() then
        Bridge.Log.warn("[HeroSelect] 当前环境不支持 DzFrame，降级为 -pick 聊天选人")
        return
    end
    local gameUI = Bridge.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        Bridge.Log.warn("[HeroSelect] DzGetGameUI 返回空，跳过选人界面")
        return
    end

    local options = getOptions()
    -- 3+3+3 行布局（支持 9 英雄整齐排布，无需压缩单卡宽度）
    local ROW_COUNTS = { 3, 3, 3 }
    local rows = 0
    do
        local remaining = #options
        for ri = 1, #ROW_COUNTS do
            if remaining > 0 then
                rows = rows + 1
                remaining = remaining - ROW_COUNTS[ri]
            end
        end
        while remaining > 0 do
            rows = rows + 1
            remaining = remaining - 3
        end
    end
    local colStep = 0.198
    local rowStep = 0.088
    local headerH = 0.076
    local previewH = 0.088
    local panelW = 0.612
    local panelH = headerH + rows * rowStep + previewH + 0.030

    local rootBox = UiKit.CreateBox({
        name = "hero_pick_root",
        parent = gameUI,
        w = panelW,
        h = panelH,
        borderTex = UiLayout.tex.borderGold,
        fillTex = UiLayout.tex.fillObsidian,
        inset = 0.0018,
    })
    track(rootBox.root)
    track(rootBox.fill)
    _uiRoot = rootBox.root
    Bridge.UI.setAbsPos(_uiRoot, Bridge.UI.Anchor.CENTER, 0.40, UIStyle.PANEL_CENTER_Y)

    local headerBg = track(Bridge.UI.createBackdrop("hero_pick_header", _uiRoot, UiLayout.tex.fillHeader, panelW - 0.004, 0.070))
    Bridge.UI.setRelPos(headerBg, Bridge.UI.Anchor.TOP, _uiRoot, Bridge.UI.Anchor.TOP, 0, -0.002)
    Bridge.UI.setIgnoreTrackEvents(headerBg, true)

    local headerLine = track(Bridge.UI.createBackdrop("hero_pick_hline", _uiRoot, UiLayout.tex.borderGold, panelW - 0.004, 0.0014))
    Bridge.UI.setRelPos(headerLine, Bridge.UI.Anchor.TOP, _uiRoot, Bridge.UI.Anchor.TOP, 0, -0.072)
    Bridge.UI.setIgnoreTrackEvents(headerLine, true)

    local title = track(Bridge.UI.createText(
        "hero_pick_title",
        _uiRoot,
        Bridge.Util.colorText(UIStyle.COLOR_TITLE, "选择你的英雄"),
        0.0160,
        Bridge.UI.Align.CENTER,
        0.360,
        0.024
    ))
    Bridge.UI.setRelPos(title, Bridge.UI.Anchor.TOP, _uiRoot, Bridge.UI.Anchor.TOP, 0, -0.006)

    _uiTimer = track(Bridge.UI.createText("hero_pick_timer", _uiRoot, "", 0.0114, Bridge.UI.Align.CENTER, 0.360, 0.018))
    Bridge.UI.setRelPos(_uiTimer, Bridge.UI.Anchor.TOP, _uiRoot, Bridge.UI.Anchor.TOP, 0, -0.027)

    -- 难度阶梯条（N1 ~ N4）
    local diffNames = { "N1常规", "N2噩梦", "N3炼狱", "N4深渊" }
    local dBtnW = 0.084
    local dGap = 0.006
    local dStartX = (panelW - (#diffNames * dBtnW + (#diffNames - 1) * dGap)) / 2
    for lv = 1, #diffNames do
        local db = UiKit.CreateButton({
            name = "hero_pick_diff_" .. lv,
            parent = _uiRoot,
            w = dBtnW,
            h = 0.020,
            text = UiKit.Color("gold", diffNames[lv]),
            fontSize = 0.0094,
            style = "tab",
            active = (lv == 1),
            onClick = function()
                UiSync.request("setDifficulty", tostring(lv))
            end,
        })
        track(db.root)
        Bridge.UI.setRelPos(db.root, Bridge.UI.Anchor.TOP_LEFT, _uiRoot, Bridge.UI.Anchor.TOP_LEFT,
            dStartX + (lv - 1) * (dBtnW + dGap), -0.048)
        _diffBtns[lv] = db
    end

    do
        local idx = 1
        for row = 0, rows - 1 do
            local count = ROW_COUNTS[row + 1] or 3
            -- 本行居中：总宽 = count*0.198 - 0.010（首尾不含多余间隔）
            local totalW = count * colStep - 0.010
            local startX = (panelW - totalW) / 2
            for col = 0, count - 1 do
                if idx <= #options then
                    createCard(_uiRoot, idx, options[idx])
                    Bridge.UI.setRelPos(
                        _cards[idx].bg,
                        Bridge.UI.Anchor.TOP_LEFT,
                        _uiRoot,
                        Bridge.UI.Anchor.TOP_LEFT,
                        startX + col * colStep,
                        -(headerH + row * rowStep)
                    )
                    idx = idx + 1
                end
            end
        end
    end

    local previewY = -(headerH + rows * rowStep + 0.002)
    local previewBox = UiKit.CreateBox({
        name = "hero_pick_preview",
        parent = _uiRoot,
        w = panelW - 0.024,
        h = 0.072,
        borderTex = UiLayout.tex.borderDim,
        fillTex = UiLayout.tex.fillInset,
        inset = 0.0012,
        ignoreTrack = true,
    })
    track(previewBox.root)
    Bridge.UI.setRelPos(previewBox.root, Bridge.UI.Anchor.TOP_LEFT, _uiRoot, Bridge.UI.Anchor.TOP_LEFT, 0.012, previewY)

    _previewTitle = track(Bridge.UI.createText("hero_pick_p_title", previewBox.root, "", 0.0112,
        Bridge.UI.Align.LEFT, 0.360, 0.018))
    Bridge.UI.setRelPos(_previewTitle, Bridge.UI.Anchor.TOP_LEFT, previewBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.008, -0.006)
    Bridge.UI.setIgnoreTrackEvents(_previewTitle, true)

    _previewDesc = track(Bridge.UI.createText("hero_pick_p_desc", previewBox.root, "", 0.0098,
        Bridge.UI.Align.LEFT_TOP, 0.370, 0.042))
    Bridge.UI.setRelPos(_previewDesc, Bridge.UI.Anchor.TOP_LEFT, previewBox.root, Bridge.UI.Anchor.TOP_LEFT, 0.008, -0.025)
    Bridge.UI.setIgnoreTrackEvents(_previewDesc, true)

    _confirmBtn = UiKit.CreateButton({
        name = "hero_pick_confirm",
        parent = previewBox.root,
        w = 0.096,
        h = 0.026,
        text = UiKit.Color("ok", "确认出战"),
        fontSize = 0.0108,
        style = "green",
        onClick = function()
            if not _finished and _picked[localPlayerId()] == nil then
                UiSync.request("heroPick", tostring(_previewIdx or 1))
            end
        end,
    })
    track(_confirmBtn.root)
    Bridge.UI.setRelPos(_confirmBtn.root, Bridge.UI.Anchor.RIGHT, previewBox.root, Bridge.UI.Anchor.RIGHT, -0.106, 0)

    _randomBtn = UiKit.CreateButton({
        name = "hero_pick_random",
        parent = previewBox.root,
        w = 0.096,
        h = 0.026,
        text = UiKit.Color("gold", "随机(+150G)"),
        fontSize = 0.0098,
        style = "gold",
        onClick = function()
            if not _finished and _picked[localPlayerId()] == nil then
                UiSync.request("heroPick", "random")
            end
        end,
    })
    track(_randomBtn.root)
    Bridge.UI.setRelPos(_randomBtn.root, Bridge.UI.Anchor.RIGHT, previewBox.root, Bridge.UI.Anchor.RIGHT, -0.006, 0)

    _uiStatus = track(Bridge.UI.createText("hero_pick_status", _uiRoot, "", 0.0110, Bridge.UI.Align.CENTER, panelW - 0.020, 0.022))
    Bridge.UI.setRelPos(_uiStatus, Bridge.UI.Anchor.TOP, _uiRoot, Bridge.UI.Anchor.TOP, 0, previewY - 0.078)
end

---刷新本地选人界面（仅本机展示，不修改游戏状态）
refreshLocalUI = function()
    if _uiRoot == nil or _uiRoot == 0 then
        return
    end

    local myPid = localPlayerId()
    local myPick = _picked[myPid]
    local done, total = countSelected()
    local options = getOptions()

    if _uiTimer ~= nil and _uiTimer ~= 0 then
        Bridge.UI.setText(_uiTimer, Bridge.Util.colorText(UiLayout.colors.cyan, string.format("剩余 %d 秒", _remain)))
    end

    if _uiStatus ~= nil and _uiStatus ~= 0 then
        local text
        if myPick ~= nil and options[myPick] ~= nil then
            text = string.format("你已选择 %s，等待其他玩家 (%d/%d)", options[myPick].name, done, total)
        else
            text = string.format("请点击选择你的英雄 (%d/%d 已选择)", done, total)
        end
        local color = (myPick ~= nil) and UiLayout.colors.ok or UiLayout.colors.textMain
        Bridge.UI.setText(_uiStatus, Bridge.Util.colorText(color, text))
    end

    local okSc, EnemyScaling = pcall(require, "modules.enemy_scaling")
    local curDiff = (okSc and type(EnemyScaling) == "table" and type(EnemyScaling.getDifficulty) == "function")
        and EnemyScaling.getDifficulty() or 1
    for lv = 1, #_diffBtns do
        if type(_diffBtns[lv].setActive) == "function" then
            _diffBtns[lv].setActive(lv == curDiff)
        end
    end

    local pIdx = myPick or _previewIdx or 1
    local pOpt = options[pIdx]
    if pOpt ~= nil and _previewTitle ~= nil and _previewDesc ~= nil then
        local priNames = { str = "力量", agi = "敏捷", int = "智力" }
        local st = pOpt.stats or {}
        Bridge.UI.setText(_previewTitle,
            Bridge.Util.colorText(UiLayout.colors.gold, pOpt.name)
            .. "  " .. Bridge.Util.colorText(UiLayout.colors.cyan,
                string.format("[%s] 血%d 攻%d 甲%d",
                    priNames[pOpt.primary] or "全能", st.maxHp or 0, st.damage or 0, st.armor or 0)))
        Bridge.UI.setText(_previewDesc,
            Bridge.Util.colorText("e2e8f0",
                string.format("被动「%s」：%s|n提示：单击预览，双击卡片或点「确认出战」锁定",
                    pOpt.passiveName or "专属被动", pOpt.desc or "")))
    end
    if _confirmBtn ~= nil and type(_confirmBtn.setEnabledStyle) == "function" then
        _confirmBtn.setEnabledStyle(myPick == nil)
    end
    if _randomBtn ~= nil and type(_randomBtn.setEnabledStyle) == "function" then
        _randomBtn.setEnabledStyle(myPick == nil)
    end

    for idx = 1, #_cards do
        local card = _cards[idx]
        if card ~= nil then
            local selected = (myPick == idx)
            local previewed = (myPick == nil and _previewIdx == idx)
            card.box.setBorderTex(selected and UiLayout.tex.accentGreen
                or (previewed and UiLayout.tex.borderGoldBright or UiLayout.tex.borderSlate))
            card.box.setFillTex((selected or previewed) and UiLayout.tex.fillTabActive or UiLayout.tex.fillSlate)
            card.iconBox.setBorderTex(selected and UiLayout.tex.accentGreen or UiLayout.tex.borderGold)
            Bridge.UI.setVisible(card.mark, selected)
        end
    end
end

---处理一次英雄选择（同步上下文）
---@param p player
---@param idx integer|nil 英雄选项序号
local function handlePick(p, idx)
    if _finished or p == nil then
        return
    end
    if not isOnlineUser(p) then
        return
    end

    local options = getOptions()
    local isRandom = (tostring(idx) == "random")
    if isRandom then
        idx = math.random(#options)
    end
    if idx == nil or options[idx] == nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", string.format("无效的英雄编号，请输入 -pick 1 ~ %d", #options)), 4)
        return
    end

    local pid = Bridge.Player.idOf(p)
    if _picked[pid] ~= nil then
        Bridge.Player.msg(p, Bridge.Util.colorText("ffcc00", "你已经选择过英雄了！"), 4)
        return
    end

    _picked[pid] = idx
    if isRandom then
        _randomBonus[pid] = true
    end
    Bridge.Player.broadcast(
        Bridge.Util.colorText("66ccff", string.format("%s %s选择了 %s",
            playerName(p), isRandom and "随机" or "", options[idx].name)),
        4
    )
    refreshLocalUI()
    checkAllPicked()
end

---结束选人：统一创建英雄后，仅通知模式一次（无人时直接就绪）
---@param isTimeout boolean 是否为超时结束
finishSelection = function(isTimeout)
    if _finished then
        return
    end
    _finished = true

    if _countdownHandle ~= nil then
        _countdownHandle.cancel()
        _countdownHandle = nil
    end
    _tickHandle = nil

    for i = #_frames, 1, -1 do
        Bridge.UI.destroy(_frames[i])
    end
    _frames = {}
    _cards = {}
    _diffBtns = {}
    _uiRoot = nil
    _uiTimer = nil
    _uiStatus = nil
    _previewTitle = nil
    _previewDesc = nil
    _confirmBtn = nil
    _randomBtn = nil

    local options = getOptions()
    local autoCount, total = 0, 0
    Bridge.Player.forEachUser(function(p, pid)
        total = total + 1
        local idx = _picked[pid]
        if idx == nil then
            idx = (pid % #options) + 1
            _picked[pid] = idx
            autoCount = autoCount + 1
        end
        local option = options[idx]
        if option ~= nil then
            _createHero(p, option)
            if _randomBonus[pid] then
                Bridge.Player.addGold(p, 150)
                Bridge.Player.msg(p, Bridge.Util.colorText("ffd166", "随机英雄激励：开局额外获得 +150 金币！"), 5)
            end
        end
    end)

    if total == 0 then
        Bridge.Log.warn("[HeroSelect] 无在线玩家，直接开启战斗")
    elseif autoCount > 0 then
        Bridge.Player.broadcast(
            Bridge.Util.colorText("ffaa33", string.format("选人结束！已为 %d 名未选择玩家自动分配英雄。", autoCount)),
            8
        )
    else
        Bridge.Player.broadcast(Bridge.Util.colorText("66ff66", "所有在线玩家已完成英雄选择，战斗开始！"), 8)
    end

    _onReady()

    Bridge.Log.info("[HeroSelect] 选人结束, 超时=", isTimeout, "自动分配=", autoCount)
end

---检查在线玩家是否已全部选择
checkAllPicked = function()
    if _finished then
        return
    end
    local done, total = countSelected()
    if total > 0 and done >= total then
        finishSelection(false)
    end
end

---启动选人倒计时与每秒刷新
local function startTimers()
    _remain = SELECT_TIME

    _countdownHandle = Bridge.Timer.countdown(SELECT_TIME, "英雄选择倒计时", function()
        _countdownHandle = nil
        finishSelection(true)
    end)

    _tickHandle = Bridge.Timer.every(1.0, function()
        if _finished then
            _tickHandle = nil
            return false
        end

        _remain = math.max(0, _remain - 1)
        refreshLocalUI()
        checkAllPicked()
        if _finished then
            _tickHandle = nil
            return false
        end

        if _remain > 0 and _remain % 15 == 0 then
            Bridge.Player.broadcast(Bridge.Util.colorText("ffcc00", string.format("英雄选择剩余 %d 秒，请尽快选择！", _remain)), 3)
        end
    end)
end

---启动英雄选择流程（两个回调均在同步上下文执行）
---@param onReady fun() 英雄均已创建或没有在线玩家
---@param createHero fun(player:player, option:table) 模式的英雄创建入口
function HeroSelect.start(onReady, createHero)
    if _started then
        return
    end
    assert(type(onReady) == "function" and type(createHero) == "function", "HeroSelect requires onReady and createHero")
    _onReady, _createHero = onReady, createHero
    _started = true

    UiSync.register("heroPick", function(p, payload)
        if tostring(payload or "") == "random" then
            handlePick(p, "random")
        else
            handlePick(p, tonumber(payload))
        end
    end)
    UiSync.register("setDifficulty", function(p, payload)
        if _finished then
            return
        end
        local users = Bridge.Player.activeUsers()
        if #users > 0 and p ~= users[1] then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "仅房主（1号在线玩家）可调整开局难度。"), 4)
            return
        end
        local okSc, EnemyScaling = pcall(require, "modules.enemy_scaling")
        if okSc and type(EnemyScaling) == "table" and type(EnemyScaling.setDifficulty) == "function" then
            local lv = tonumber(payload) or 1
            if EnemyScaling.setDifficulty(lv) then
                local dc = EnemyScaling.getDifficultyConfig()
                Bridge.Player.broadcast(Bridge.Util.colorText("ffd166",
                    string.format("【难度设定】房主将本局难度调整为：%s（%s）", dc.name, dc.desc or "")), 5)
                refreshLocalUI()
            end
        end
    end)

    Bridge.Event.onChat("-pick", false, function(p, msg)
        local arg = string.match(msg, "%-pick%s+(%S+)")
        if arg == "random" then
            handlePick(p, "random")
        else
            handlePick(p, tonumber(arg))
        end
    end)
    Bridge.Event.onChat("-diff", false, function(p, msg)
        if _finished then
            return
        end
        local lv = tonumber(string.match(msg, "%-diff%s+(%d+)"))
        if lv ~= nil then
            local users = Bridge.Player.activeUsers()
            if #users > 0 and p ~= users[1] then
                Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "仅房主（1号在线玩家）可调整开局难度。"), 4)
                return
            end
            local okSc, EnemyScaling = pcall(require, "modules.enemy_scaling")
            if okSc and type(EnemyScaling) == "table" and type(EnemyScaling.setDifficulty) == "function"
                and EnemyScaling.setDifficulty(lv) then
                local dc = EnemyScaling.getDifficultyConfig()
                Bridge.Player.broadcast(Bridge.Util.colorText("ffd166",
                    string.format("【难度设定】本局难度已切换为：%s", dc.name)), 5)
                refreshLocalUI()
            end
        end
    end)

    Bridge.Event.onChat("-hero", true, function(p)
        local options = getOptions()
        Bridge.Player.msg(p, Bridge.Util.colorText("ffcc00", "=== 可选英雄列表 ==="), 10)
        for i = 1, #options do
            local o = options[i]
            Bridge.Player.msg(p, string.format("%d. %s（%s）：%s", i, o.name, o.tag, o.desc), 10)
        end
        Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "点击中央面板或输入 -pick 编号 进行选择。"), 10)
    end)

    local total = 0
    Bridge.Player.forEachUser(function()
        total = total + 1
    end)

    if total == 0 then
        finishSelection(false)
        return
    end

    buildUI()
    refreshLocalUI()

    local options = getOptions()
    Bridge.Player.broadcast(
        Bridge.Util.colorText("ffcc00", string.format("【选择英雄】请在 %d 秒内选择你的英雄，所有在线玩家选定后立即开战！", SELECT_TIME)),
        10
    )
    Bridge.Player.broadcast(
        Bridge.Util.colorText("cccccc", "也可输入 -pick 1~" .. #options .. " 选择英雄，输入 -hero 查看英雄列表。"),
        10
    )

    startTimers()
    Bridge.Log.info("[HeroSelect] 选人开始, 限时", SELECT_TIME, "秒, 在线玩家", total)
end

return HeroSelect
