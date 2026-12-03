---防守反攻图的组合清单；其他模式不会加载这里的基地、装备、HUD 或波次。
local Bridge = require "bridge.engine_bridge"
local Mode = {}

-- 保留旧图初始化顺序：基地先于敌我建筑，装备先于英雄，宠物面板在选人前就绪。
local modules = {
    "core.unit_marker", "modules.defense", "modules.terrain", "modules.ally_ai",
    "modules.ally_base", "modules.enemy_base", "modules.equip_system", "modules.shop_upgrade",
    "modules.hero_system", "modules.skills", "modules.skills.hero_vela", "modules.skills.hero_hawke",
    "modules.skills.hero_passives", "modules.commands", "ui.panel_pet", "ui.panel_devour", "ui.native_item_tip",
    "modules.army", "modules.enemy_scaling", "core.buff_manager", "core.element_system",
    "core.cdr_manager", "core.hot_reload", "modules.talent_system", "modules.ai_shop",
    "modules.challenge_system", "modules.quest",
}

function Mode.init()
    Bridge.DEBUG_MODE = #Bridge.Player.activeUsers() <= 1
    require("modules.defense").bindLiveTowerCount(require("modules.commands").getLiveTowerCount)
    for i = 1, #modules do
        local name = modules[i]
        local module = require(name)
        local ok, err = xpcall(module.init, debug.traceback, module)
        if not ok then
            Bridge.Log.error("[Main] 模块 " .. name .. ".init 初始化失败: " .. tostring(err))
        end
    end

    Bridge.Player.broadcast(
        Bridge.Util.colorText("ffcc00", "【烈阳守望】欢迎进入防守反攻图！基地位于地图中央，请先选择英雄，与 AI 队友抵御三路 10 波亡灵进攻，最终摧毁北方亡灵主城。"), 10)
    Bridge.Player.broadcast(
        Bridge.Util.colorText("66ccff", "热键：F2回城 / F3装备中心 / F5商城 / F7挑战 / V军团 / T天赋 / ESC关窗；满 6 格可直接右键捡地装进备用背包，自建箭塔随波次与军团成长并自带寒霜多重齐射！"), 10)
    Bridge.Log.info("[Defense] 简单防守图启动完成")
end

function Mode.createHero(player, option)
    return require("modules.hero_system").createForPlayer(player, option)
end

function Mode.onReady()
    require("ui.hud_tactics_bar").init()
    require("ui.hud_top_bar").init()
    require("ui.hud_battle_card").init()
    require("ui.panel_hero_status").init()
    local ChallengeUI = require "ui.panel_challenge"
    ChallengeUI.open()
    ChallengeUI.close() -- 预创建进复用池
    require("modules.wave_director").start()
end

return Mode
