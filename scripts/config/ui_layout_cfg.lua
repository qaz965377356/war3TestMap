---UI 布局与视觉规格（对应《防守图自定义 UI 设计与布局规格书 V1.0》§1/§2）
---纯数据表：Design Tokens（暗黑奇幻黑金）、品质/元素色、HUD 安全区坐标。
---坐标系：魔兽原生 UI（宽 0.80 × 高 0.60，左下角为原点）。

local UiLayoutCfg = {}

-- ===== Design Tokens（黑曜石底 + 暗金描边）=====
UiLayoutCfg.colors = {
    panelBg   = "14161D", -- 主面板底色
    cardBg    = "1E222D", -- 次级卡片底色
    hoverBg   = "2A3040", -- 悬浮高亮
    borderGold = "9C7A3C", -- 主边框（暗金）
    divider   = "363D4D", -- 次级分隔线
    textMain  = "F2EDE4", -- 主文本（象牙白）
    textSub   = "A7B0C0", -- 次级文本（灰银）
    danger    = "E5484D", -- 警示红
    gold      = "F5C451", -- 增益金
}

-- 品质色（全局强一致：白/蓝/紫/橙/猩红金）
UiLayoutCfg.rarityColors = {
    [1] = "FFFFFF",
    [2] = "4DA6FF",
    [3] = "B86BFF",
    [4] = "FFA93A",
    [5] = "FFA93A",
    [6] = "FF4D4D", -- 暗金（猩红金）
}

-- 元素色（火/冰/雷/水/光）
UiLayoutCfg.elementColors = {
    fire = "FF5A36",
    frost = "5CE1E6",
    thunder = "B86BFF",
    water = "3B82F6",
    light = "FFF3B0",
}

-- ===== 贴图资源（KKWE 可用的原生 BLP；暗色底用 Black_Mask 叠加方案）=====
UiLayoutCfg.tex = {
    darkBg   = "ReplaceableTextures\\CameraMasks\\Black_Mask.blp",          -- 半透明黑（主底色叠加层）
    cardTex  = "UI\\Widgets\\Console\\Human\\human-inventory-slotfiller.blp",
    panelTex = "UI\\Widgets\\EscMenu\\Human\\human-options-menu-background.blp",
    tipTex   = "UI\\Widgets\\ToolTips\\Human\\human-tooltip-background.blp",
    goldBar  = "UI\\Widgets\\EscMenu\\Human\\human-options-button-highlight.blp", -- 金色高亮条（进度/光带）
}

-- ===== HUD 安全区坐标（规格书 §2.2；避开原生小地图/技能栏/资源条/装备面板）=====
UiLayoutCfg.hud = {
    -- 顶部波次词缀条（倒计时下方）
    affixBar = { anchor = "TOP", x = 0.40, y = 0.548, w = 0.32, h = 0.034 },
    -- 随机事件横幅（词缀条下方，仅事件期间显示）
    eventBanner = { anchor = "TOP", x = 0.40, y = 0.506, w = 0.36, h = 0.040 },
    -- 待选天赋角标（最小化入口）
    talentBadge = { anchor = "TOP", x = 0.40, y = 0.462, w = 0.145, h = 0.030 },
    -- 自绘英雄状态栏（原位替换原生单位信息面板：选中任意英雄时显示，见 ui/panel_hero_status.lua）
    -- 运行期以原生头像（DzFrameGetPortrait）为锚点定位；读不到头像时退回 fallback 固定矩形
    heroStatus = {
        fallback = { left = 0.178, bottom = 0.003, w = 0.080, h = 0.080 }, -- 头像兜底矩形（4:3 默认皮肤估算）
        statW = 0.140,        -- 头像右侧属性区宽度（默认覆盖原生攻防/三维文字区；检测到背包格时会自动收窄）
        statMinW = 0.060,     -- 属性区最小宽度
        statGap = 0.003,      -- 属性区与背包格的间距
        extW = 0.300,         -- 头像正上方扩展条宽度（专属状态 + 扩展信息 + 增益图标带）
        extH = 0.054,         -- 扩展条高度
        extGap = 0.003,       -- 扩展条与头像顶部的间距
        buffCols = 4,         -- 增益图标带列数（2 行 × buffCols）
        buffRows = 2,
        buffSize = 0.020,     -- 单个增益图标尺寸
        buffGap = 0.004,
        coverPortrait = true, -- 用不透明面板盖住原生头像（原生 3D 头像/血蓝条在自绘面板之下）
        -- 显示自绘栏时按名称隐藏的原生框架（Game.dll 内写死的 SimpleFrame 名；仅隐藏纯信息控件，
        -- 面板隐藏时全部恢复）。其余原生文字/头像由不透明面板盖住，无需逐一隐藏。
        hideNames = {
            "SimpleNameValue", "SimpleClassValue",
            "SimpleInfoPanelIconDamage", "SimpleInfoPanelIconArmor",
            "SimpleInfoPanelIconHero", "SimpleInfoPanelIconRank", "SimpleInfoPanelIconAlly",
        },
        -- 头像右侧子框架里视为「背包格」的名称模式（这些永远不隐藏，并据此收窄属性区）
        keepPatterns = { "Inventory", "ItemSlot", "ItemBar", "ItemButton" },
    },
    -- 居中挑战弹窗
    challengePanel = { anchor = "CENTER", x = 0.40, y = 0.34, w = 0.48, h = 0.32 },
}

-- ===== 刷新纪律（规格书 §4）=====
UiLayoutCfg.refresh = {
    throttle = 0.15,  -- 冷却/状态节流刷新（秒）
    board = 0.5,      -- 多面板刷新
}

return UiLayoutCfg
