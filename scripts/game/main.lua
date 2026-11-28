---简单防守图游戏主入口

local Core = require "core.init"
local Defense = require "game.defense"
local Hero = require "game.hero"
local Skills = require "game.skills"
local Commands = require "game.commands"
local UIPanel = require "game.ui_panel"
local Waves = require "game.waves"

---@class GameMain
local Game = {}

local _started = false

---启动简单防守图全部玩法模块
function Game.start()
    if _started then
        return
    end
    _started = true

    Defense.init()
    Hero.init()
    Skills.init()
    Commands.init()
    UIPanel.init()
    Waves.start()

    Core.Player.broadcast(
        Core.Util.colorText("ffcc00", "【烈阳守望】欢迎进入简单防守图！守住基地，抵御 5 波不死族进攻。"),
        10
    )
    Core.Player.broadcast(
        Core.Util.colorText("66ccff", "英雄自带 Q/W/E/R 四个自定义技能；可点击左侧「战术指令」UI 面板或输入 -help 查看指令。"),
        10
    )
    Core.Log.info("[Defense] 简单防守图启动完成")
end

return Game
