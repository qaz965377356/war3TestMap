---地图组合根：先选模式，再加载该模式的业务。
local Game = {}
local started = false

function Game.start()
    if started then return end
    local mode = require("modes." .. require("config.mode_cfg").active)
    local HeroSelect = require "modules.hero_select"
    started = true
    mode.init()
    HeroSelect.start(mode.onReady, mode.createHero)
end

return Game
