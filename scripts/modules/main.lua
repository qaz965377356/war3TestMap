---简单防守图游戏主入口

local Bridge = require "bridge.engine_bridge"
local Defense = require "modules.defense"
local Hero = require "modules.hero_system"
local Skills = require "modules.skills"
local HeroVela = require "modules.skills.hero_vela"
local HeroHawke = require "modules.skills.hero_hawke"
local HeroPassives = require "modules.skills.hero_passives"
local Commands = require "modules.commands"
local HeroSelect = require "modules.hero_select"
local Shop = require "modules.shop_upgrade"
local Terrain = require "modules.terrain"
local AITeam = require "modules.ally_ai"
local AllyBase = require "modules.ally_base"
local EnemyBase = require "modules.enemy_base"
local Equipment = require "modules.equip_system"
local PetUI = require "ui.panel_pet"
local ItemTip = require "ui.native_item_tip"
local Army = require "modules.army"
local EnemyScaling = require "modules.enemy_scaling"
local BuffManager = require "core.buff_manager"
local Elements = require "core.element_system"
local UnitMarker = require "core.unit_marker"
local CdrManager = require "core.cdr_manager"
local HotReload = require "core.hot_reload"
local Talent = require "modules.talent_system"
local AiShop = require "modules.ai_shop"
local Challenge = require "modules.challenge_system"
local Quest = require "modules.quest"

---@class GameMain
local Game = {}

local _started = false

---带容错的模块初始化：单个模块出错只记日志并继续，避免拖垮后续模块导致开局卡死
---@param name string 模块名（用于日志）
---@param module table 玩法模块
---@param method string 初始化方法名
local function safeInit(name, module, method)
    local ok, err = xpcall(function()
        module[method](module)
    end, function(e)
        return debug.traceback(e)
    end)
    if not ok then
        Bridge.Log.error("[Main] 模块 " .. name .. "." .. method .. " 初始化失败: " .. tostring(err))
    end
end

---启动简单防守图全部玩法模块
function Game.start()
    if _started then
        return
    end
    _started = true

    -- 开发期开关：本地单人调试环境启用 DEBUG_MODE（联机/发布保持关闭）
    Bridge.DEBUG_MODE = #Bridge.Player.activeUsers() <= 1

    safeInit("UnitMarker", UnitMarker, "init")
    safeInit("Defense", Defense, "init")
    safeInit("Terrain", Terrain, "init")
    safeInit("AITeam", AITeam, "init")
    safeInit("AllyBase", AllyBase, "init")
    safeInit("EnemyBase", EnemyBase, "init")
    safeInit("Equipment", Equipment, "init")
    safeInit("Shop", Shop, "init")
    safeInit("Hero", Hero, "init")
    safeInit("Skills", Skills, "init")
    safeInit("HeroVela", HeroVela, "init")
    safeInit("HeroHawke", HeroHawke, "init")
    safeInit("HeroPassives", HeroPassives, "init")
    safeInit("Commands", Commands, "init")
    safeInit("PetUI", PetUI, "init")
    safeInit("ItemTip", ItemTip, "init")
    safeInit("Army", Army, "init")
    safeInit("EnemyScaling", EnemyScaling, "init")
    safeInit("BuffManager", BuffManager, "init")
    safeInit("Elements", Elements, "init")
    safeInit("CdrManager", CdrManager, "init")
    safeInit("HotReload", HotReload, "init")
    safeInit("Talent", Talent, "init")
    safeInit("AiShop", AiShop, "init")
    safeInit("Challenge", Challenge, "init")
    safeInit("Quest", Quest, "init")
    HeroSelect.start()

    Bridge.Player.broadcast(
        Bridge.Util.colorText("ffcc00", "【烈阳守望】欢迎进入防守反攻图！基地位于地图中央，请先选择英雄，与 AI 队友抵御三路 10 波亡灵进攻，最终摧毁北方亡灵主城。"),
        10
    )
    Bridge.Player.broadcast(
        Bridge.Util.colorText("66ccff", "英雄自带 Q/W/E/R 四个自定义技能；左侧「战术指令」可回城/强化/建塔；装备直接进英雄 6 格物品栏，选中基地旁「装备宠物」可升星/合成/吞噬（-eq 打开）；基地西侧魔法宝库可购买挑战令（-chal 查看详情）。"),
        10
    )
    Bridge.Log.info("[Defense] 简单防守图启动完成")
end

return Game
