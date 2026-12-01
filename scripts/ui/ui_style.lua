---共享 UI 样式规范
---全部弹窗面板（商店/装备/军团/天赋/选人/说明）引用同一套视觉参数：
---统一底板纹理与透明度、行尺寸与间距、悬停亮度、标题/价格/描述配色、关闭按钮规格。
---调整整体观感只需改本文件。

---@class GameUIStyle
local UIStyle = {}

-- 底板与行纹理
UIStyle.PANEL_TEX = [[UI\Widgets\EscMenu\Human\human-options-menu-background.blp]]
UIStyle.ROW_TEX = [[UI\Widgets\Console\Human\human-inventory-slotfiller.blp]]
UIStyle.DIVIDER_TEX = [[UI\Widgets\ToolTips\Human\human-tooltip-background.blp]]

-- 透明度（0-255，值越低越透明）
UIStyle.PANEL_ALPHA = 232   -- 面板底板：略降透明度提升可读性
UIStyle.ROW_ALPHA = 195     -- 行底：低于面板，形成层次
UIStyle.ROW_HOVER = 250     -- 行悬停高亮
UIStyle.DIVIDER_ALPHA = 130 -- 标题分隔线

-- 行尺寸（商店/军团等列表型面板共用）
UIStyle.ROW_W = 0.360
UIStyle.ROW_H = 0.034       -- 行高（较旧版 0.031 更宽松）
UIStyle.ROW_STEP = 0.038    -- 行距（含间隙，不再贴在一起）
UIStyle.ROW_START_Y = -0.048
UIStyle.ICON_SIZE = 0.030   -- 行图标（较旧版 0.026 更醒目）
UIStyle.HEADER_H = 0.056    -- 面板头区高（标题+副标题+分隔线）
UIStyle.FOOTER_H = 0.050    -- 面板底区高（关闭按钮）

-- 关闭按钮
UIStyle.CLOSE_W = 0.110
UIStyle.CLOSE_H = 0.030

-- 字号
UIStyle.FONT_TITLE = 0.0145   -- 面板标题
UIStyle.FONT_SUB = 0.0105     -- 副标题/行主文本
UIStyle.FONT_DESC = 0.0088    -- 行描述
UIStyle.FONT_PRICE = 0.0105   -- 价格

-- 配色（War3 颜色码）
UIStyle.COLOR_TITLE = "ffcc00"
UIStyle.COLOR_SUBTITLE = "66ccff"
UIStyle.COLOR_TEXT = "ffffff"
UIStyle.COLOR_DESC = "a8a8a8"
UIStyle.COLOR_GOLD = "ffdd44"
UIStyle.COLOR_OK = "66ff66"
UIStyle.COLOR_WARN = "ff9933"
UIStyle.COLOR_BAD = "ff6666"

---面板居中 Y 位置（War3 屏幕高 0.6，中心 0.3；统一微下移 0.02 视觉居中）
UIStyle.PANEL_CENTER_Y = 0.320

return UIStyle
