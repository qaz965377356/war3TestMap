---简单防守图游戏主入口

local Core = require "core.init"
local Defense = require "game.defense"
local Hero = require "game.hero"
local Skills = require "game.skills"
local Commands = require "game.commands"
local HeroSelect = require "game.hero_select"
local Shop = require "game.shop"
local Terrain = require "game.terrain"
local AITeam = require "game.ai_team"
local AllyBase = require "game.ally_base"
local EnemyBase = require "game.enemy_base"
local Equipment = require "game.equipment"
local EquipUI = require "game.equip_ui"
local Events = require "game.events"
local Army = require "game.army"
local EnemyScaling = require "game.enemy_scaling"
local Elements = require "game.elements"
local Talent = require "game.talent"
local AiShop = require "game.ai_shop"
local Challenge = require "game.challenge"
local Quest = require "game.quest"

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
        Core.Log.error("[Main] 模块 " .. name .. "." .. method .. " 初始化失败: " .. tostring(err))
    end
end

---启动简单防守图全部玩法模块
function Game.start()
    if _started then
        return
    end
    _started = true

    safeInit("Defense", Defense, "init")
    safeInit("Terrain", Terrain, "init")
    safeInit("AITeam", AITeam, "init")
    safeInit("AllyBase", AllyBase, "init")
    safeInit("EnemyBase", EnemyBase, "init")
    safeInit("Equipment", Equipment, "init")
    safeInit("Shop", Shop, "init")
    safeInit("Hero", Hero, "init")
    safeInit("Skills", Skills, "init")
    safeInit("Commands", Commands, "init")
    safeInit("EquipUI", EquipUI, "init")
    safeInit("Events", Events, "init")
    safeInit("Army", Army, "init")
    safeInit("EnemyScaling", EnemyScaling, "init")
    safeInit("Elements", Elements, "init")
    safeInit("Talent", Talent, "init")
    safeInit("AiShop", AiShop, "init")
    safeInit("Challenge", Challenge, "init")
    safeInit("Quest", Quest, "init")
    HeroSelect.start()

    Core.Player.broadcast(
        Core.Util.colorText("ffcc00", "【烈阳守望】欢迎进入防守反攻图！基地位于地图中央，请先选择英雄，与 AI 队友抵御三路 10 波亡灵进攻，最终摧毁北方亡灵主城。"),
        10
    )
    Core.Player.broadcast(
        Core.Util.colorText("66ccff", "英雄自带 Q/W/E/R 四个自定义技能；左侧「战术指令」可回城/强化/建塔，「装备商店」购买药水与装备（-eq 穿戴）；基地西侧魔法宝库可购买挑战令（-chal 查看详情）。"),
        10
    )
    Core.Log.info("[Defense] 简单防守图启动完成")
end

return Game
