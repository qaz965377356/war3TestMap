---全局配置聚合入口（L2 纯数据层）
---将 8 张纯数据配置表聚合为与旧版 game.config 相同形状的 Config 表，
---业务代码统一 require "config.init"；各子表也可单独 require 便于热重载。
---注意：本目录全部为无状态纯数据，任何运行期可变状态一律放 Defense.state。

local HeroesCfg = require "config.heroes_cfg"
local SkillsCfg = require "config.skills_cfg"
local UpgradesCfg = require "config.upgrades_cfg"
local WavesCfg = require "config.waves_cfg"
local TalentsCfg = require "config.talents_cfg"
local ChallengesCfg = require "config.challenges_cfg"
local ItemsConfig = require "config.items_cfg"
local BalanceCfg = require "config.balance_cfg"
local BuffVfxCfg = require "config.buff_vfx_cfg"

---@class GameConfig
local Config = {
    -- 敌方玩家索引 (Player 11 = 玩家12 电脑)
    enemyPlayerIndex = WavesCfg.enemyPlayerIndex,
    -- 开局初始金币
    initialGold = WavesCfg.initialGold,
    -- 敌方亡灵要塞中心与纵深防御配置
    enemyBase = WavesCfg.enemyBase,
    enemyFortress = WavesCfg.enemyFortress,
    -- 波次时间与刷怪节奏（秒）
    prepareFirstWave = WavesCfg.prepareFirstWave,
    prepareNextWave = WavesCfg.prepareNextWave,
    spawnInterval = WavesCfg.spawnInterval,
    reissueInterval = WavesCfg.reissueInterval,
    heroReviveDelay = WavesCfg.heroReviveDelay,
    -- 基地 / 箭塔 / 泉水 / 商店建筑
    base = WavesCfg.base,
    towers = WavesCfg.towers,
    initialTowerStats = WavesCfg.initialTowerStats,
    builtTowerStats = WavesCfg.builtTowerStats,
    towerScaling = WavesCfg.towerScaling,
    playerScaling = WavesCfg.playerScaling,
    aiCountByUsers = WavesCfg.aiCountByUsers,
    fountain = WavesCfg.fountain,
    shop = WavesCfg.shop,
    -- 三路刷怪点
    spawnPoints = WavesCfg.spawnPoints,
    -- 英雄与技能
    hero = HeroesCfg.hero,
    heroSelect = HeroesCfg.heroSelect,
    skills = SkillsCfg.skills,
    skillCooldowns = SkillsCfg.skillCooldowns,
    skillElements = SkillsCfg.skillElements,
    -- 升级与军团强化
    costs = UpgradesCfg.costs,
    armyUpgrades = UpgradesCfg.armyUpgrades,
    -- 敌方成长
    enemyScaling = WavesCfg.enemyScaling,
    -- 敌方英雄专属技能（按单位 rawcode 查表）
    enemyHeroSkills = WavesCfg.enemyHeroSkills,
    -- BOSS 技能默认参数
    bossSkill = WavesCfg.bossSkill,
    -- 10 波怪物表
    waves = WavesCfg.waves,
    -- 开局难度阶梯与自建塔战术模组
    difficulties = WavesCfg.difficulties,
    towerModes = WavesCfg.towerModes,
    -- 精英词缀与随机事件
    affixes = WavesCfg.affixes,
    affixStartWave = WavesCfg.affixStartWave,
    affixMultiStartWave = WavesCfg.affixMultiStartWave,
    affixMultiChance = WavesCfg.affixMultiChance,
    waveEvents = WavesCfg.events,
}

-- 子配置模块直通（新代码可直接引用具体表）
Config.talents = TalentsCfg
Config.challenges = ChallengesCfg
Config.items = ItemsConfig
-- 平衡数值 / 增益表现登记：业务代码请在调用时 require("config.xxx") 读取，保证 -reload 后立即生效
Config.balance = BalanceCfg
Config.buffVfx = BuffVfxCfg

return Config
