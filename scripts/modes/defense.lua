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
    "modules.challenge_system", "modules.quest", "modules.match_report",
}

local function configureFrameworkBindings()
    local Entity = require "core.entity"
    if type(Entity.init) == "function" then
        Entity.init()
    end

    local BuffManager = require "core.buff_manager"
    if type(BuffManager.setVfxProvider) == "function" then
        BuffManager.setVfxProvider(function()
            return require("config.buff_vfx_cfg")
        end)
    end

    local okCfg, EquipCfg = pcall(require, "config.items_cfg")
    local maxCdr = (okCfg and type(EquipCfg) == "table" and EquipCfg.maxCooldownReduction) or 40
    local Damage = require "core.damage_pipeline"
    Damage.configure({
        baseCritDamage = (okCfg and type(EquipCfg) == "table" and EquipCfg.baseCritDamage) or 180,
        skillScaling = {
            enabled = true,
            apBaseline = 120,
            apDivisor = 300,
            lvPivot = 6,
            lvPer = 0.08,
        },
    })
    local AttrManager = require "core.attr_manager"
    if type(AttrManager.setCaps) == "function" then
        AttrManager.setCaps({
            { key = "cdr", cap = maxCdr },
            { key = "crit", cap = 100 },
            { key = "spellCrit", cap = 100 },
        })
    end

    local okPool, UiPool = pcall(require, "ui_core.ui_pool")
    if okPool and type(UiPool.registerGroup) == "function" then
        UiPool.registerGroup("drawer", { "pet", "challenge", "eqshop", "army", "meta", "help" })
        UiPool.registerGroup("modal", { "talent", "devour", "match_report" })
    end

    local okKit, UiKit = pcall(require, "ui_core.ui_kit")
    if okKit and type(UiKit.setDrawerTabs) == "function" then
        UiKit.setDrawerTabs({
            { key = "pet",       label = "装备中心", onClick = function() require("ui.panel_pet").openModal() end },
            { key = "eqshop",    label = "装备商城", onClick = function() require("modules.shop_upgrade").openEquipShop() end },
            { key = "challenge", label = "战场挑战", onClick = function() require("ui.panel_challenge").open() end },
            { key = "army",      label = "军团强化", onClick = function() require("modules.army").openModal() end },
        })
    end

    local HotReload = require "core.hot_reload"
    if type(HotReload.registerList) == "function" then
        HotReload.registerList({
            "config.ui_layout_cfg",
            "config.items_cfg",
            "config.waves_cfg",
            "config.skills_cfg",
            "config.heroes_cfg",
        })
    end

    local ElementPlugin = require "systems.element_plugin"
    if type(ElementPlugin.enable) == "function" then
        ElementPlugin.enable()
    end

    local okMetaUi, PanelMeta = pcall(require, "ui_core.panel_meta")
    if okMetaUi and type(PanelMeta.configure) == "function" then
        PanelMeta.configure({
            title = "烈阳守望 · 局外成长",
            ruleText = "每通关获胜 1 局，自动永久累计全属性 +2（上限 50 次 / +100 全属性）；开局出生与复活自动生效，战败不增加次数。|n聊天输入 -meta 可随时查看当前进度。",
        })
    end

    local PanelHeroStatus = require "ui.panel_hero_status"
    if type(PanelHeroStatus.configure) == "function" then
        PanelHeroStatus.configure({
            getMetaSummary = function(pid)
                return require("systems.meta_progression").getSummaryText(pid)
            end,
            getHero = function(p)
                return require("modules.hero_system").get(p)
            end,
        })
    end
end

function Mode.init()
    Bridge.DEBUG_MODE = #Bridge.Player.activeUsers() <= 1
    require("modules.defense").bindLiveTowerCount(require("modules.commands").getLiveTowerCount)
    configureFrameworkBindings()

    for i = 1, #modules do
        local name = modules[i]
        local module = require(name)
        local ok, err = xpcall(module.init, debug.traceback, module)
        if not ok then
            Bridge.Log.error("[Main] 模块 " .. name .. ".init 初始化失败: " .. tostring(err))
        end
    end

    local MetaProgression = require "systems.meta_progression"
    local okMeta, errMeta = xpcall(function()
        MetaProgression.init(require("config.meta_cfg"))
    end, debug.traceback)
    if not okMeta then
        Bridge.Log.error("[Main] 模块 systems.meta_progression.init 初始化失败: " .. tostring(errMeta))
    end

    local Match = require "core.match_state"
    Match.onFinish(function(result)
        if result ~= "victory" then
            return
        end
        local Defense = require "modules.defense"
        local HeroesCfg = require "config.heroes_cfg"
        local opts = HeroesCfg.heroSelect and HeroesCfg.heroSelect.options or {}
        local okSc, EnemyScaling = pcall(require, "modules.enemy_scaling")
        local diffLv = (okSc and type(EnemyScaling) == "table" and type(EnemyScaling.getDifficulty) == "function")
            and EnemyScaling.getDifficulty() or 1
        Bridge.Player.forEachUser(function(_, pid)
            if type(MetaProgression.recordMaxField) == "function" then
                MetaProgression.recordMaxField(pid, "highestDiff", diffLv)
            end
            local opt = Defense.state.heroOptionByPid and Defense.state.heroOptionByPid[pid] or nil
            if opt ~= nil and type(MetaProgression.recordFlagBit) == "function" then
                for i = 1, #opts do
                    if opts[i].id == opt.id then
                        MetaProgression.recordFlagBit(pid, "heroMask", i - 1)
                        break
                    end
                end
            end
        end)
    end)

    Bridge.Player.broadcast(
        Bridge.Util.colorText("ffcc00", "【烈阳守望】欢迎进入防守反攻图！基地位于地图中央，请先选择英雄，与 AI 队友抵御三路 10 波亡灵进攻，最终摧毁北方亡灵主城。"), 10)
    Bridge.Player.broadcast(
        Bridge.Util.colorText("66ccff", "热键：F2回城 / F3装备中心 / F5商城 / F7挑战 / F8局外成长 / V军团 / T天赋 / ESC关窗；满 6 格可直接右键捡地装进备用背包，自建箭塔随波次与军团成长并自带寒霜多重齐射！"), 10)
    Bridge.Log.info("[Defense] 简单防守图启动完成")
end

function Mode.createHero(player, option)
    local hero = require("modules.hero_system").createForPlayer(player, option)
    if hero ~= nil and player ~= nil then
        local pid = Bridge.Player.idOf(player)
        local okMeta, MetaProgression = pcall(require, "systems.meta_progression")
        if okMeta and type(MetaProgression) == "table" and type(MetaProgression.getMilestones) == "function" then
            local ms = MetaProgression.getMilestones(pid)
            local merged = ms ~= nil and ms.merged or nil
            if merged ~= nil then
                local Equipment = require "modules.equip_system"
                local Defense = require "modules.defense"
                if (merged.startRerollStones or 0) > 0 and type(Equipment.addRerollStones) == "function" then
                    Equipment.addRerollStones(player, merged.startRerollStones)
                end
                if (merged.startGold or 0) > 0 then
                    Bridge.Player.addGold(player, merged.startGold)
                end
                if (merged.freeTalentRerolls or 0) > 0 then
                    Defense.state.freeTalentRerolls = Defense.state.freeTalentRerolls or {}
                    Defense.state.freeTalentRerolls[pid] = merged.freeTalentRerolls
                end
                if merged.autoLoot == true and type(Equipment.setAutoLoot) == "function" then
                    Equipment.setAutoLoot(player, true)
                end
            end
        end
    end
    return hero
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
