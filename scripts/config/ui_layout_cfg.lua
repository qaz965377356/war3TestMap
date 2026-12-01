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
    darkBg   = "ReplaceableTextures\\CameraMasks\\Black_Mask",      -- 半透明黑（主底色叠加层）
    cardTex  = "UI\\Widgets\\Console\\Human\\human-inventory-slotfiller",
    panelTex = "UI\\Widgets\\EscMenu\\Human\\human-options-menu-background",
    tipTex   = "UI\\Widgets\\Console\\Human\\human-tooltip-background",
    goldBar  = "ReplaceableTextures\\TeamGlow\\TeamGlow01",         -- 金色高亮条（进度/光带）
}

-- ===== HUD 安全区坐标（规格书 §2.2；避开原生小地图/技能栏/资源条/装备面板）=====
UiLayoutCfg.hud = {
    -- 顶部波次词缀条（倒计时下方）
    affixBar = { anchor = "TOP", x = 0.40, y = 0.545, w = 0.26, h = 0.032 },
    -- 随机事件横幅（词缀条下方，仅事件期间显示）
    eventBanner = { anchor = "TOP", x = 0.40, y = 0.505, w = 0.30, h = 0.036 },
    -- 待选天赋角标（最小化入口）
    talentBadge = { anchor = "TOP", x = 0.40, y = 0.468, w = 0.11, h = 0.026 },
    -- 英雄专属微件（原生血条正上方）
    heroWidget = { anchor = "BOTTOM", x = 0.40, y = 0.165, w = 0.18, h = 0.032 },
    -- 居中挑战弹窗
    challengePanel = { anchor = "CENTER", x = 0.40, y = 0.34, w = 0.48, h = 0.32 },
}

-- ===== 刷新纪律（规格书 §4）=====
UiLayoutCfg.refresh = {
    throttle = 0.15,  -- 冷却/状态节流刷新（秒）
    board = 0.5,      -- 多面板刷新
}

return UiLayoutCfg
