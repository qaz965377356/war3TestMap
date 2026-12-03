---防守反攻图的组合清单；其他模式不会加载这里的基地、装备、HUD 或波次。
local Bridge = require "bridge.engine_bridge"
local Mode = {}

-- 保留旧图初始化顺序：基地先于敌我建筑，装备先于英雄，宠物面板在选人前就绪。
local modules = {
    "core.unit_marker", "modules.defense", "modules.terrain", "modules.ally_ai",
    "modules.ally_base", "modules.enemy_base", "modules.equip_system", "modules.shop_upgrade",
    "modules.hero_system", "modules.skills", "modules.skills.hero_vela", "modules.skills.hero_hawke",
    "modules.skills.hero_passives", "modules.commands", "ui.panel_pet", "ui.native_item_tip",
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
        Bridge.Util.colorText("66ccff", "英雄自带 Q/W/E/R 四个自定义技能；左侧「战术指令」可回城/强化/建塔；装备直接进英雄 6 格物品栏，选中基地旁「装备宠物」可升星/合成/吞噬（-eq 打开）；基地西侧魔法宝库可购买挑战令（-chal 查看详情）。"), 10)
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
