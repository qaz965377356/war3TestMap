---[L3] 自绘英雄状态栏（原位替换魔兽原生单位信息面板；选中任意英雄时显示）
---  * 自己的英雄：头像位（图标 + 等级 + 血/蓝条）+ 右侧三维/攻击/护甲/移速 + 上方扩展条
---    （英雄专属状态 / 扩展属性 / 增益图标带）
---  * 其他英雄（AI 友军 / 敌方）：只读版（基础属性 + 身上可见的增益/减益），不显示扩展属性
---  * 任意弹窗打开期间整体隐藏（原生状态栏恢复），避免与装备/挑战等面板重叠
---原生框架：以 DzFrameGetPortrait 为锚点定位；显示期间按名称隐藏 hideNames 列出的原生控件（0.15s 幂等重申），
---其余原生内容（头像/血蓝条/攻防三维文字）被不透明面板盖住；原生背包格与技能栏保持不动。
---异步安全：选中事件与 IsUnitSelected 均为本地只读；刷新循环只读本机状态、只改本机 Frame。

local Bridge = require "bridge.engine_bridge"
local UiKit = require "ui.ui_kit"
local UiPool = require "ui.ui_pool"
local BuffManager = require "core.buff_manager"
local AttrManager = require "core.attr_manager"
local Equipment = require "modules.equip_system"
local Defense = require "modules.defense"

---@class PanelHeroStatus
local Panel = {}

local REFRESH_INTERVAL = 0.15
local DETAIL_NATIVE_NAME = "SimpleInfoPanelUnitDetail"

local TEX_PANEL = [[UI\Widgets\EscMenu\Human\human-options-menu-background.blp]]
local TEX_DARK = [[ReplaceableTextures\CameraMasks\Black_Mask.blp]]
local TEX_SLOT = [[UI\Widgets\Console\Human\human-inventory-slotfiller.blp]]
local TEX_TIP = [[UI\Widgets\ToolTips\Human\human-tooltip-background.blp]]

local ICON_VELA = {
    fire = [[ReplaceableTextures\CommandButtons\BTNFire.blp]],
    frost = [[ReplaceableTextures\CommandButtons\BTNFrostBolt.blp]],
    thunder = [[ReplaceableTextures\CommandButtons\BTNChainLightning.blp]],
}
local NAME_VELA = {
    fire = "烈焰形态",
    frost = "冰霜形态",
    thunder = "雷霆形态",
}
local ICON_HAWKE_IDLE = [[ReplaceableTextures\PassiveButtons\PASBTNDevotion.blp]]
local ICON_HAWKE_RALLY = [[ReplaceableTextures\CommandButtons\BTNInnerFire.blp]]
local ICON_PRISM = [[ReplaceableTextures\CommandButtons\BTNStarWand.blp]]
local ICON_DEFAULT = [[ReplaceableTextures\PassiveButtons\PASBTNEvasion.blp]]

-- 非玩家英雄（AI 友军 / 敌方）类型图标
local ICON_BY_TYPE = {
    Hmkg = [[ReplaceableTextures\CommandButtons\BTNHeroMountainKing.blp]],
    Hpal = [[ReplaceableTextures\CommandButtons\BTNHeroPaladin.blp]],
    Hamg = [[ReplaceableTextures\CommandButtons\BTNHeroArchMage.blp]],
    Udea = [[ReplaceableTextures\CommandButtons\BTNHeroDeathKnight.blp]],
    Ulic = [[ReplaceableTextures\CommandButtons\BTNHeroLich.blp]],
    Udre = [[ReplaceableTextures\CommandButtons\BTNHeroDreadLord.blp]],
    Ucrl = [[ReplaceableTextures\CommandButtons\BTNHeroCryptLord.blp]],
}

local _inited = false
local _root = nil        -- 主面板（头像位 + 属性区），盖住原生头像与属性文字
local _ext = nil         -- 头像正上方扩展条
local _tip = nil         -- 增益悬停提示
local _iconBg = nil
local _iconTex = nil
local _levelText = nil
local _hpBar = nil
local _mpBar = nil
local _hpText = nil
local _mpText = nil
local _nameText = nil
local _statText = nil
local _specIcon = nil
local _specTitle = nil
local _specBar = nil
local _specDetail = nil
local _extText = nil
local _tipTitle = nil
local _tipBody = nil
local _prismPips = {}
---@type table[] 增益图标槽 { root, icon, btn, buff }
local _buffSlots = {}

---@type unit|nil 本机当前选中的英雄（本地 UI 状态，由异步选中事件维护）
local _selected = nil
---@type table[] 当前已隐藏的原生框架（显示期间持续重申，隐藏时全部恢复）
local _hiddenFrames = {}
---@type table[]|nil 按名称解析到的原生框架缓存
local _nativeHidden = nil
local _panelVisible = false
local _statW = 0.14
local _hoveredSlot = nil

---读取布局配置（每次 require：-reload 后新布局立即生效）
---@return table
local function cfg()
    return require("config.ui_layout_cfg").hud.heroStatus
end

local function setText(frame, text)
    if frame ~= nil and frame ~= 0 then
        Bridge.japi.DzFrameSetText(frame, text or "")
    end
end

local function setShow(frame, show)
    if frame ~= nil and frame ~= 0 then
        Bridge.UI.setVisible(frame, show == true)
    end
end

---单位图标（自己的英雄取选人配置图标；其他英雄按类型表；未知用默认被动图标）
local function iconFor(unit, option)
    if option ~= nil and option.icon ~= nil then
        return option.icon
    end
    local typeId = Bridge.Util.id2s(Bridge.Unit.typeId(unit) or 0)
    return ICON_BY_TYPE[typeId] or ICON_DEFAULT
end

---按名称解析需要隐藏的原生框架（UI 未就绪时返回已找到的部分，下次刷新继续解析）
local function resolveNativeHidden()
    if _nativeHidden ~= nil then
        return _nativeHidden
    end
    local list = cfg().hideNames or {}
    local found, missing = {}, false
    for i = 1, #list do
        local f = Bridge.UI.findSimpleFrame(list[i], 0)
        if f ~= nil then
            found[#found + 1] = f
        else
            missing = true
        end
    end
    if not missing then
        _nativeHidden = found
    end
    return found
end

---读取头像尺寸（宽，高）；读不到时退回配置兜底值
local function portraitSize(portrait)
    local fb = cfg().fallback
    local rect = portrait ~= nil and Bridge.UI.getFrameRect(portrait) or nil
    if rect ~= nil and rect.w > 0.02 and rect.h > 0.02 and rect.w < 0.3 and rect.h < 0.3 then
        return rect.w, rect.h
    end
    return fb.w, fb.h
end

---探测头像右侧的背包格并收窄属性区（避免盖住原生背包）
local function detectStatW(portrait)
    local c = cfg()
    local statW = c.statW
    if portrait == nil then
        return statW
    end
    local rectP = Bridge.UI.getFrameRect(portrait)
    if rectP == nil then
        return statW
    end
    local detail = Bridge.UI.getFrameParent(portrait)
        or Bridge.UI.findSimpleFrame(DETAIL_NATIVE_NAME, 0)
    if detail == nil then
        return statW
    end
    local minLeft = nil
    local patterns = c.keepPatterns or {}
    for i = 1, #patterns do
        local found = Bridge.UI.findChildrenByPattern(detail, patterns[i])
        for j = 1, #found do
            local r = Bridge.UI.getFrameRect(found[j])
            if r ~= nil and r.left > rectP.right and (minLeft == nil or r.left < minLeft) then
                minLeft = r.left
            end
        end
    end
    if minLeft ~= nil then
        statW = math.max(c.statMinW, math.min(statW, minLeft - rectP.right - c.statGap))
    end
    return statW
end

---布局：以原生头像为锚点（读不到时退回固定矩形）；锚点与配置均未变化时跳过
local _layoutKey = nil      -- 上次布局参数指纹（头像句柄 + 尺寸 + 配置数值）
local _detectPortrait = nil -- 已做过背包探测的头像句柄
local _detectDone = false
local _detectedStatW = nil
local function layout()
    local c = cfg()
    local portrait = Bridge.UI.getPortrait()
    local pw, ph = portraitSize(portrait)
    -- 背包格探测需要遍历原生子框架，按头像句柄只做一次
    if portrait == nil then
        _detectedStatW = c.statW
    elseif not (_detectDone and _detectPortrait == portrait) then
        _detectedStatW = detectStatW(portrait)
        _detectPortrait = portrait
        _detectDone = true
    end
    local statW = _detectedStatW or c.statW
    local fb = c.fallback
    local key = string.format("%s|%.4f|%.4f|%.4f|%.4f|%.4f|%.4f|%.4f|%.4f|%.4f",
        tostring(portrait), pw, ph, statW, c.extW, c.extH, c.extGap, fb.left, fb.bottom, fb.w, fb.h)
    if key == _layoutKey then
        return
    end
    _layoutKey = key
    _statW = statW

    -- 主面板：覆盖头像 + 属性区
    local barW = pw - 0.008
    Bridge.japi.DzFrameSetSize(_root, pw + statW, ph)
    Bridge.japi.DzFrameSetSize(_iconBg, pw, ph)
    Bridge.japi.DzFrameSetSize(_iconTex, barW, ph - 0.026)
    Bridge.japi.DzFrameSetSize(_levelText, barW, 0.013)
    _hpBar.resize(barW)
    _mpBar.resize(barW)
    Bridge.japi.DzFrameSetSize(_hpText, barW, 0.010)
    Bridge.japi.DzFrameSetSize(_mpText, barW, 0.008)
    local textX = pw + 0.004
    local textW = math.max(0.04, statW - 0.007)
    Bridge.UI.setRelPos(_nameText, Bridge.UI.Anchor.TOP_LEFT, _root, Bridge.UI.Anchor.TOP_LEFT, textX, -0.003)
    Bridge.japi.DzFrameSetSize(_nameText, textW, 0.014)
    Bridge.UI.setRelPos(_statText, Bridge.UI.Anchor.TOP_LEFT, _root, Bridge.UI.Anchor.TOP_LEFT, textX, -0.018)
    Bridge.japi.DzFrameSetSize(_statText, textW, math.max(0.03, ph - 0.021))

    -- 扩展条：底部对齐头像顶部
    Bridge.japi.DzFrameSetSize(_ext, c.extW, c.extH)
    if portrait ~= nil then
        Bridge.UI.setRelPos(_root, Bridge.UI.Anchor.BOTTOM_LEFT, portrait, Bridge.UI.Anchor.BOTTOM_LEFT, 0, 0)
        Bridge.UI.setRelPos(_ext, Bridge.UI.Anchor.BOTTOM_LEFT, portrait, Bridge.UI.Anchor.TOP_LEFT, 0, c.extGap)
    else
        Bridge.UI.setAbsPos(_root, Bridge.UI.Anchor.BOTTOM_LEFT, fb.left, fb.bottom)
        Bridge.UI.setAbsPos(_ext, Bridge.UI.Anchor.BOTTOM_LEFT, fb.left, fb.bottom + ph + c.extGap)
    end
    -- 悬停提示：扩展条正上方
    Bridge.UI.setRelPos(_tip, Bridge.UI.Anchor.BOTTOM_LEFT, _ext, Bridge.UI.Anchor.TOP_LEFT, 0, 0.003)
end

---自建可改宽度的进度条（UiKit.CreateProgressBar 的宽度在创建时固定，这里补 resize）
local function createResizableBar(name, parent, w, h, ox, oy)
    local bar = UiKit.CreateProgressBar({
        name = name, parent = parent, w = w, h = h,
        relFrame = parent, anchor = Bridge.UI.Anchor.BOTTOM_LEFT,
        relAnchor = Bridge.UI.Anchor.BOTTOM_LEFT, ox = ox, oy = oy,
    })
    local ratio, curW = 0, w
    local function applyFill()
        Bridge.japi.DzFrameSetSize(bar.fill, math.max(0.001, curW * ratio), h)
    end
    bar.resize = function(newW)
        curW = newW
        Bridge.japi.DzFrameSetSize(bar.root, newW, h)
        applyFill()
    end
    bar.setRatio = function(r)
        ratio = math.max(0, math.min(1, r or 0))
        applyFill()
    end
    return bar
end

---显示/隐藏自绘面板，并同步隐藏/恢复原生控件
local function setPanelVisible(show)
    show = show == true
    if not show then
        if _panelVisible then
            setShow(_root, false)
            setShow(_ext, false)
            setShow(_tip, false)
            _panelVisible = false
        end
        for i = 1, #_hiddenFrames do
            Bridge.UI.setSimpleFrameVisible(_hiddenFrames[i], true)
        end
        _hiddenFrames = {}
        _hoveredSlot = nil
        return
    end
    setShow(_root, true)
    setShow(_ext, true)
    _panelVisible = true
    -- 原生每次切换选中都会重新显示这些控件：每次刷新幂等重申隐藏
    local frames = resolveNativeHidden()
    for i = 1, #frames do
        Bridge.UI.setSimpleFrameVisible(frames[i], false)
        _hiddenFrames[i] = frames[i]
    end
end

---收集选中英雄的展示数据（纯读）
---@return table
local function collect(unit)
    local pid = Equipment.getHeroPid(unit)
    local owner = Bridge.Player.owner(unit)
    local lp = Bridge.Player.localPlayer()
    local friendly = owner ~= nil and lp ~= nil and not Bridge.Unit.isEnemy(unit, lp)
    local option = pid ~= nil and Defense.state.heroOptionByPid ~= nil and Defense.state.heroOptionByPid[pid] or nil
    local maxHp = Bridge.Unit.getMaxHp(unit) or 0
    return {
        unit = unit,
        pid = pid,
        own = pid ~= nil,
        friendly = friendly,
        name = option ~= nil and option.name or Bridge.Unit.name(unit),
        icon = iconFor(unit, option),
        level = math.max(1, Bridge.Hero.getLevel(unit) or 1),
        hp = math.max(0, Bridge.Unit.getHp(unit) or 0),
        maxHp = maxHp,
        mp = math.max(0, Bridge.Unit.getState(unit, Bridge.CONST.UNIT_STATE_MANA) or 0),
        maxMp = Bridge.Unit.getState(unit, Bridge.CONST.UNIT_STATE_MAX_MANA) or 0,
        str = Bridge.Hero.getStr(unit, true) or 0,
        agi = Bridge.Hero.getAgi(unit, true) or 0,
        int = Bridge.Hero.getInt(unit, true) or 0,
        dmg = math.floor((Bridge.Unit.getBaseDamage(unit) or 0) + 0.5),
        armor = math.floor((Bridge.Unit.getArmor(unit) or 0) + 0.5),
        spd = math.floor((Bridge.Unit.getMoveSpeed(unit) or 0) + 0.5),
        total = pid ~= nil and AttrManager.getTotal(pid) or nil,
        buffs = BuffManager.listVisual(unit),
    }
end

---渲染英雄专属状态行（图标 + 标题 + 进度条 + 明细）
local function renderSpec(d)
    local colorText = Bridge.Util.colorText
    local fmt = UiKit.FormatNumber
    local function setPips(show, count)
        for i = 1, #_prismPips do
            setShow(_prismPips[i], show)
            if show then
                Bridge.UI.setAlpha(_prismPips[i], (count or 0) >= i and 255 or 60)
            end
        end
    end

    if not d.own then
        -- 只读英雄：标题显示阵营，进度条显示生命比例，明细列出身上状态
        Bridge.UI.setTexture(_specIcon, d.icon)
        _specBar.setRatio(d.maxHp > 0 and d.hp / d.maxHp or 0)
        setText(_specTitle, d.friendly and colorText("7fdcff", "友军英雄") or colorText("ff7a6a", "敌方英雄"))
        local parts = {}
        for i = 1, #d.buffs do
            local b = d.buffs[i]
            parts[#parts + 1] = colorText(b.kind == "debuff" and "ff7a6a" or "f5c451", b.name)
        end
        setText(_specDetail, colorText("a7b0c0", "身上状态：")
            .. (#parts > 0 and table.concat(parts, "  ") or colorText("6b7280", "无")))
        setText(_extText, "")
        setPips(false, 0)
        return
    end

    local spec = Defense.state.heroSpec ~= nil and Defense.state.heroSpec[d.pid] or nil
    local widgetType = Defense.state.heroSpecWidget ~= nil and Defense.state.heroSpecWidget[d.pid] or nil
    local passiveSpec = spec ~= nil and spec.passive or nil
    Bridge.UI.setTexture(_specIcon, d.icon)

    if widgetType == "vela" then
        local st = spec ~= nil and spec.vela or {}
        local element = st.element or "fire"
        local elemHex = string.lower(require("config.ui_layout_cfg").elementColors[element] or "ffffff")
        local res = st.resonance or 0
        local prism = math.max(0, math.min(2, st.prism or 0))
        Bridge.UI.setTexture(_specIcon, ICON_VELA[element] or ICON_VELA.fire)
        _specBar.setRatio(res / 10)
        setText(_specTitle,
            colorText(elemHex, NAME_VELA[element] or element)
                .. "  " .. colorText("a7b0c0", "共鸣")
                .. " " .. colorText("f5c451", res .. "/10")
                .. "  " .. colorText("b86bff", "棱镜 " .. prism .. "/2"))
        setText(_specDetail,
            colorText("5ce1e6", string.format("减冷却 +%.0f%%  法爆 +%.0f%%", res * 1.2, res * 1.8))
                .. "  " .. colorText("a7b0c0", "E/R 触发额外棱镜"))
        setPips(true, prism)
    elseif widgetType == "hawke" then
        local st = spec ~= nil and spec.hawke or {}
        local remain = st.shieldRemain or 0
        local maxV = st.shieldMax or 0
        local rally = st.rallyRemain or 0
        Bridge.UI.setTexture(_specIcon, rally > 0 and ICON_HAWKE_RALLY or ICON_HAWKE_IDLE)
        _specBar.setRatio(maxV > 0 and (remain / maxV) or 0)
        local rallyTag = rally > 0 and ("  " .. colorText("ff4d4d", "[总攻 " .. rally .. "s]")) or ""
        setText(_specTitle,
            colorText("f5c451", "圣盾 ")
                .. colorText("f2ede4", fmt(remain) .. " / " .. fmt(maxV))
                .. rallyTag)
        setText(_specDetail,
            colorText("5ce1e6", string.format("阵线 %d人 (+%d甲/+%d攻)", st.allyCount or 0, st.armorBonus or 0, st.dmgBonus or 0))
                .. "  " .. colorText("a7b0c0", "反伤 " .. fmt(st.thornsEst or 0)))
        setPips(false, 0)
    else
        _specBar.setRatio(passiveSpec ~= nil and passiveSpec.ratio or 1.0)
        if passiveSpec ~= nil and passiveSpec.icon ~= nil then
            Bridge.UI.setTexture(_specIcon, passiveSpec.icon)
        end
        setText(_specTitle,
            colorText("f5c451", "[被动] ") .. colorText("f2ede4", passiveSpec ~= nil and passiveSpec.title or ""))
        setText(_specDetail, colorText("a7b0c0", passiveSpec ~= nil and passiveSpec.text or ""))
        setPips(false, 0)
    end
end

---渲染增益图标带（减益优先，其余保持挂载顺序）+ 扩展信息行
local function renderBuffs(d)
    local buffs, debuffs = {}, {}
    for i = 1, #d.buffs do
        local b = d.buffs[i]
        if b.kind == "debuff" then
            debuffs[#debuffs + 1] = b
        else
            buffs[#buffs + 1] = b
        end
    end
    for i = 1, #debuffs do
        buffs[#buffs + 1] = debuffs[i]
    end
    for i = 1, #_buffSlots do
        local slot = _buffSlots[i]
        local b = i <= #buffs and buffs[i] or nil
        slot.buff = b
        if b ~= nil then
            Bridge.UI.setTexture(slot.icon, b.icon or ICON_DEFAULT)
            setShow(slot.icon, true)
        else
            setShow(slot.icon, false)
        end
    end

    -- 扩展信息（仅自己的英雄）：源追踪属性池截断后的汇总值
    local t = d.own and d.total or nil
    if t == nil then
        setText(_extText, "")
        return
    end
    local parts = {}
    local function pct(label, v)
        if v ~= nil and v > 0 then
            parts[#parts + 1] = string.format("%s %d%%", label, math.floor(v + 0.5))
        end
    end
    local function num(label, v)
        if v ~= nil and v > 0 then
            parts[#parts + 1] = label .. " " .. math.floor(v + 0.5)
        end
    end
    pct("物暴", t.crit)
    pct("暴伤", t.critDmg)
    pct("法爆", t.spellCrit)
    pct("法暴伤", t.spellCritDmg)
    pct("吸血", t.leech)
    pct("冷却缩减", t.cdr)
    num("反伤", t.thorn)
    num("回复", t.regen)
    pct("顺劈", t.cleave)
    num("分裂箭", t.split)
    setText(_extText, #parts > 0
        and Bridge.Util.colorText("a7b0c0", table.concat(parts, "  "))
        or Bridge.Util.colorText("6b7280", "无扩展属性（装备/天赋可提供暴击、吸血、冷却缩减等）"))
end

---渲染主体
local function render(d)
    local colorText = Bridge.Util.colorText
    local hpRatio = d.maxHp > 0 and d.hp / d.maxHp or 0
    local mpRatio = d.maxMp > 0 and d.mp / d.maxMp or 0

    Bridge.UI.setTexture(_iconTex, d.icon)
    setText(_levelText, colorText("f5c451", "Lv." .. d.level))
    _hpBar.setRatio(hpRatio)
    _mpBar.setRatio(mpRatio)
    local hpHex = hpRatio > 0.5 and "f2ede4" or (hpRatio > 0.25 and "ffb347" or "ff5a5a")
    setText(_hpText, colorText(hpHex, math.floor(d.hp) .. " / " .. math.floor(d.maxHp)))
    setText(_mpText, colorText("7fb8ff", math.floor(d.mp) .. " / " .. math.floor(d.maxMp)))

    if d.own then
        setText(_nameText, colorText("f2ede4", d.name))
    elseif d.friendly then
        setText(_nameText, colorText("7fdcff", d.name))
    else
        setText(_nameText, colorText("ff7a6a", "[敌] " .. d.name))
    end

    -- 属性区：宽列双栏，窄列单栏
    local lines
    if _statW >= 0.125 then
        lines = {
            string.format("力量 %d   攻击 %d", d.str, d.dmg),
            string.format("敏捷 %d   护甲 %d", d.agi, d.armor),
            string.format("智力 %d   移速 %d", d.int, d.spd),
        }
    else
        lines = {
            "力量 " .. d.str, "敏捷 " .. d.agi, "智力 " .. d.int,
            "攻击 " .. d.dmg, "护甲 " .. d.armor, "移速 " .. d.spd,
        }
    end
    setText(_statText, colorText("f2ede4", table.concat(lines, "|n")))

    renderSpec(d)
    renderBuffs(d)
end

---刷新（0.15s 节流；纯本地视觉，读取同步状态）
local function refresh()
    if not _inited then
        return
    end
    local lp = Bridge.Player.localPlayer()
    if lp == nil then
        _selected = nil
        setPanelVisible(false)
        return
    end
    -- 自己的英雄：轮询兜底（选中事件不可用时仍能工作）
    local ownHero = require("modules.hero_system").get(lp)
    local okSel, isSel = pcall(Bridge.Unit.isSelected, ownHero, lp)
    if okSel and isSel == true then
        _selected = ownHero
    elseif _selected == ownHero then
        _selected = nil
    end
    if _selected ~= nil then
        local okHero, heroFlag = pcall(Bridge.Unit.isHero, _selected)
        if not okHero or heroFlag ~= true then
            _selected = nil
        end
    end
    local modalOpen = UiPool.topModal() ~= nil
    if _selected == nil or modalOpen then
        setPanelVisible(false)
        return
    end
    local okCollect, d = pcall(collect, _selected)
    if not okCollect or d == nil then
        setPanelVisible(false)
        return
    end
    layout()
    render(d)
    setPanelVisible(true)

    -- 悬停中的增益：提示内容随倒计时刷新
    local slot = _hoveredSlot
    if slot ~= nil and slot.buff ~= nil then
        local b = slot.buff
        local parts = {}
        if b.tip ~= nil then
            parts[#parts + 1] = b.tip
        end
        if (b.stacks or 1) > 1 then
            parts[#parts + 1] = "层数 " .. b.stacks
        end
        if not b.hideRemain then
            parts[#parts + 1] = string.format("剩余 %.0f 秒", b.remain)
        end
        setText(_tipTitle, Bridge.Util.colorText(b.kind == "debuff" and "ff7a6a" or "f5c451", b.name))
        setText(_tipBody, Bridge.Util.colorText("f2ede4", table.concat(parts, "  ")))
        setShow(_tip, true)
    else
        setShow(_tip, false)
    end
end

---构建（幂等）：全部 Frame 预创建，运行期只切显隐与刷文本
local function build()
    if _inited or not Bridge.UI.isAvailable() then
        return
    end
    local gameUI = Bridge.UI.getGameUI()
    if gameUI == nil or gameUI == 0 then
        return
    end
    _inited = true
    local c = cfg()
    local fb = c.fallback

    -- ===== 主面板：头像位 + 属性区 =====
    _root = Bridge.UI.createBackdrop("hero_status_root", gameUI, TEX_PANEL, fb.w + c.statW, fb.h)
    Bridge.UI.setAlpha(_root, 252)
    Bridge.UI.setIgnoreTrackEvents(_root, true)

    _iconBg = Bridge.UI.createBackdrop("hero_status_icon_bg", _root, TEX_SLOT, fb.w, fb.h)
    Bridge.UI.setAlpha(_iconBg, 255)
    Bridge.UI.setRelPos(_iconBg, Bridge.UI.Anchor.LEFT, _root, Bridge.UI.Anchor.LEFT, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(_iconBg, true)

    _iconTex = Bridge.UI.createBackdrop("hero_status_icon", _iconBg, ICON_DEFAULT, fb.w - 0.008, fb.h - 0.026)
    Bridge.UI.setRelPos(_iconTex, Bridge.UI.Anchor.TOP, _iconBg, Bridge.UI.Anchor.TOP, 0, -0.002)
    Bridge.UI.setIgnoreTrackEvents(_iconTex, true)

    _levelText = Bridge.UI.createText("hero_status_level", _iconBg, "", 0.0102,
        Bridge.UI.Align.LEFT, fb.w - 0.008, 0.013)
    Bridge.UI.setRelPos(_levelText, Bridge.UI.Anchor.TOP_LEFT, _iconBg, Bridge.UI.Anchor.TOP_LEFT, 0.003, -0.001)
    Bridge.UI.setIgnoreTrackEvents(_levelText, true)

    _hpBar = createResizableBar("hero_status_hp", _iconBg, fb.w - 0.008, 0.009, 0.004, 0.003)
    _mpBar = createResizableBar("hero_status_mp", _iconBg, fb.w - 0.008, 0.006, 0.004, 0.014)

    _hpText = Bridge.UI.createText("hero_status_hp_text", _iconBg, "", 0.0092,
        Bridge.UI.Align.CENTER, fb.w - 0.008, 0.010)
    Bridge.UI.setRelPos(_hpText, Bridge.UI.Anchor.BOTTOM_LEFT, _iconBg, Bridge.UI.Anchor.BOTTOM_LEFT, 0.004, 0.0215)
    Bridge.UI.setIgnoreTrackEvents(_hpText, true)

    _mpText = Bridge.UI.createText("hero_status_mp_text", _iconBg, "", 0.0078,
        Bridge.UI.Align.CENTER, fb.w - 0.008, 0.008)
    Bridge.UI.setRelPos(_mpText, Bridge.UI.Anchor.BOTTOM_LEFT, _iconBg, Bridge.UI.Anchor.BOTTOM_LEFT, 0.004, 0.0125)
    Bridge.UI.setIgnoreTrackEvents(_mpText, true)

    _nameText = Bridge.UI.createText("hero_status_name", _root, "", 0.0105,
        Bridge.UI.Align.LEFT, 0.10, 0.014)
    Bridge.UI.setIgnoreTrackEvents(_nameText, true)

    _statText = Bridge.UI.createText("hero_status_stats", _root, "", 0.0095,
        Bridge.UI.Align.LEFT_TOP, 0.10, 0.06)
    Bridge.UI.setIgnoreTrackEvents(_statText, true)

    -- ===== 扩展条：专属状态（左）+ 增益图标带（右上）+ 扩展信息（底行）=====
    _ext = Bridge.UI.createBackdrop("hero_status_ext", gameUI, TEX_PANEL, c.extW, c.extH)
    Bridge.UI.setAlpha(_ext, 245)
    Bridge.UI.setIgnoreTrackEvents(_ext, true)
    local extDark = Bridge.UI.createBackdrop("hero_status_ext_dark", _ext, TEX_DARK, c.extW - 0.006, c.extH - 0.006)
    Bridge.UI.setAlpha(extDark, 200)
    Bridge.UI.setRelPos(extDark, Bridge.UI.Anchor.CENTER, _ext, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(extDark, true)

    local buffCols = c.buffCols or 4
    local buffRows = c.buffRows or 2
    local buffSize = c.buffSize or 0.020
    local buffGap = c.buffGap or 0.004
    local buffX0 = c.extW - (buffCols * (buffSize + buffGap) - buffGap) - 0.006
    local specX = 0.030
    local specW = math.max(0.08, buffX0 - specX - 0.006)

    local specIconBg = Bridge.UI.createBackdrop("hero_status_spec_bg", _ext, TEX_SLOT, 0.022, 0.022)
    Bridge.UI.setAlpha(specIconBg, 235)
    Bridge.UI.setRelPos(specIconBg, Bridge.UI.Anchor.TOP_LEFT, _ext, Bridge.UI.Anchor.TOP_LEFT, 0.004, -0.003)
    Bridge.UI.setIgnoreTrackEvents(specIconBg, true)

    _specIcon = Bridge.UI.createBackdrop("hero_status_spec_icon", specIconBg, ICON_DEFAULT, 0.018, 0.018)
    Bridge.UI.setRelPos(_specIcon, Bridge.UI.Anchor.CENTER, specIconBg, Bridge.UI.Anchor.CENTER, 0, 0)
    Bridge.UI.setIgnoreTrackEvents(_specIcon, true)

    _specTitle = Bridge.UI.createText("hero_status_spec_title", _ext, "", 0.0102,
        Bridge.UI.Align.LEFT, specW, 0.014)
    Bridge.UI.setRelPos(_specTitle, Bridge.UI.Anchor.TOP_LEFT, _ext, Bridge.UI.Anchor.TOP_LEFT, specX, -0.003)
    Bridge.UI.setIgnoreTrackEvents(_specTitle, true)

    _specBar = UiKit.CreateProgressBar({
        name = "hero_status_spec_bar", parent = _ext,
        w = specW - 0.032, h = 0.009,
        relFrame = _ext, anchor = Bridge.UI.Anchor.TOP_LEFT,
        relAnchor = Bridge.UI.Anchor.TOP_LEFT, ox = specX, oy = -0.020,
    })

    for i = 1, 2 do
        local pip = Bridge.UI.createBackdrop("hero_status_prism_" .. i, _ext, ICON_PRISM, 0.011, 0.011)
        Bridge.UI.setRelPos(pip, Bridge.UI.Anchor.TOP_LEFT, _ext, Bridge.UI.Anchor.TOP_LEFT,
            specX + specW - 0.028 + (i - 1) * 0.014, -0.019)
        Bridge.UI.setIgnoreTrackEvents(pip, true)
        Bridge.UI.setVisible(pip, false)
        _prismPips[i] = pip
    end

    _specDetail = Bridge.UI.createText("hero_status_spec_detail", _ext, "", 0.0088,
        Bridge.UI.Align.LEFT, buffX0 - 0.008, 0.012)
    Bridge.UI.setRelPos(_specDetail, Bridge.UI.Anchor.TOP_LEFT, _ext, Bridge.UI.Anchor.TOP_LEFT, 0.004, -0.030)
    Bridge.UI.setIgnoreTrackEvents(_specDetail, true)

    _extText = Bridge.UI.createText("hero_status_ext_text", _ext, "", 0.0080,
        Bridge.UI.Align.LEFT, c.extW - 0.008, 0.012)
    Bridge.UI.setRelPos(_extText, Bridge.UI.Anchor.TOP_LEFT, _ext, Bridge.UI.Anchor.TOP_LEFT, 0.004, -0.042)
    Bridge.UI.setIgnoreTrackEvents(_extText, true)

    -- 增益图标槽（右上：buffCols × buffRows）
    local slotCount = buffCols * buffRows
    for i = 1, slotCount do
        local col = (i - 1) % buffCols
        local row = math.floor((i - 1) / buffCols)
        local slotRoot = Bridge.UI.createBackdrop("hero_status_buff_bg_" .. i, _ext, TEX_SLOT, buffSize, buffSize)
        Bridge.UI.setAlpha(slotRoot, 150)
        Bridge.UI.setRelPos(slotRoot, Bridge.UI.Anchor.TOP_LEFT, _ext, Bridge.UI.Anchor.TOP_LEFT,
            buffX0 + col * (buffSize + buffGap), -0.003 - row * (buffSize + buffGap))
        Bridge.UI.setIgnoreTrackEvents(slotRoot, true)
        local icon = Bridge.UI.createBackdrop("hero_status_buff_" .. i, slotRoot, ICON_DEFAULT,
            buffSize - 0.003, buffSize - 0.003)
        Bridge.UI.setRelPos(icon, Bridge.UI.Anchor.CENTER, slotRoot, Bridge.UI.Anchor.CENTER, 0, 0)
        Bridge.UI.setIgnoreTrackEvents(icon, true)
        Bridge.UI.setVisible(icon, false)

        local slot = { root = slotRoot, icon = icon, btn = nil, buff = nil }
        local btn = Bridge.japi.DzCreateFrameByTagName("BUTTON", "hero_status_buff_btn_" .. i, slotRoot, "", 0)
        if btn ~= nil and btn ~= 0 then
            Bridge.japi.DzFrameSetSize(btn, buffSize, buffSize)
            if type(Bridge.japi.DzFrameSetAllPoints) == "function" then
                Bridge.japi.DzFrameSetAllPoints(btn, slotRoot)
            end
            slot.btn = btn
            Bridge.UI.onEvent(btn, Bridge.UI.Event.ENTER, function()
                _hoveredSlot = slot
            end)
            Bridge.UI.onEvent(btn, Bridge.UI.Event.LEAVE, function()
                if _hoveredSlot == slot then
                    _hoveredSlot = nil
                end
                setShow(_tip, false)
            end)
        end
        _buffSlots[i] = slot
    end

    -- 悬停提示（扩展条正上方；纯本机 UI）
    _tip = Bridge.UI.createBackdrop("hero_status_tip", _ext, TEX_TIP, 0.22, 0.056)
    Bridge.UI.setAlpha(_tip, 250)
    Bridge.UI.setIgnoreTrackEvents(_tip, true)
    _tipTitle = Bridge.UI.createText("hero_status_tip_title", _tip, "", 0.0105,
        Bridge.UI.Align.LEFT, 0.21, 0.015)
    Bridge.UI.setRelPos(_tipTitle, Bridge.UI.Anchor.TOP_LEFT, _tip, Bridge.UI.Anchor.TOP_LEFT, 0.005, -0.004)
    Bridge.UI.setIgnoreTrackEvents(_tipTitle, true)
    _tipBody = Bridge.UI.createText("hero_status_tip_body", _tip, "", 0.0090,
        Bridge.UI.Align.LEFT, 0.21, 0.040)
    Bridge.UI.setRelPos(_tipBody, Bridge.UI.Anchor.TOP_LEFT, _tip, Bridge.UI.Anchor.TOP_LEFT, 0.005, -0.020)
    Bridge.UI.setIgnoreTrackEvents(_tipBody, true)
    Bridge.UI.setVisible(_tip, false)

    setShow(_root, false)
    setShow(_ext, false)
    layout()

    -- 选中事件（本地异步）：回调内只记录本机选中的英雄
    local function isHeroUnit(u)
        local ok, res = pcall(Bridge.Unit.isHero, u)
        return ok and res == true
    end
    Bridge.onUnitSelected(function(u)
        if isHeroUnit(u) then
            _selected = u
        end
    end)
    Bridge.onUnitDeselected(function(u)
        if _selected == u then
            _selected = nil
        end
    end)

    Bridge.Timer.every(REFRESH_INTERVAL, refresh)
    Bridge.Log.info("[HeroStatus] 自绘英雄状态栏就绪（选中英雄时替换原生信息面板）")
end

---初始化（选人结束后调用）
function Panel.init()
    build()
end

---面板当前是否显示（测试/审计用）
---@return boolean
function Panel.isVisible()
    return _panelVisible
end

---强制立即刷新一次（测试用；纯本地视觉）
function Panel.refreshNow()
    refresh()
end

---当前记录的本机选中英雄（测试用）
---@return unit|nil
function Panel.getSelected()
    return _selected
end

return Panel
