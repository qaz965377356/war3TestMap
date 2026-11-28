---简单防守图全局配置
---所有单位/技能/特效/界面贴图均采用 War3 1.27a 原生资产，无需 XM 插件

---@class GameConfig
local Config = {}

-- 敌方玩家索引 (Player 11 = 玩家12 电脑)
Config.enemyPlayerIndex = 11

-- 开局初始金币
Config.initialGold = 220

-- 波次时间与刷怪节奏（秒）
Config.prepareFirstWave = 12
Config.prepareNextWave = 12
Config.spawnInterval = 0.75
Config.reissueInterval = 5.0
Config.heroReviveDelay = 8.0

-- 基地配置（位于地图中南部可行走区）
Config.base = {
    typeId = "hcas", -- 城堡
    x = 0,
    y = -700,
    maxHp = 3000,
    armor = 6,
    alertCooldown = 8.0,
}

-- 开局赠送箭塔位置与属性
Config.towers = {
    { typeId = "hgtw", x = -320, y = -520 },
    { typeId = "hgtw", x = 320, y = -520 },
}

Config.initialTowerStats = {
    maxHp = 650,
    damage = 20,
    armor = 5,
}

Config.builtTowerStats = {
    maxHp = 750,
    damage = 26,
    armor = 6,
}

-- 生命之泉配置
Config.fountain = {
    typeId = "nfoh",
    x = -450,
    y = -850,
}

-- 英雄与自定义技能配置（H000 + A001~A004 均定义在 物编.xlsx）
Config.hero = {
    typeId = "H000", -- 烈阳星术师（基于 Hblm）
    spawnX = 0,
    spawnY = -350,
    levelupModel = [[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]],
    reviveModel = [[Abilities\Spells\Human\ReviveHuman\ReviveHuman.mdl]],
}

Config.skills = {
    q = "A001", -- 炽焰陨星
    w = "A002", -- 极寒星阵
    e = "A003", -- 圣炎灵盾
    r = "A004", -- 星辰天罚
}

-- 三路刷怪点（均位于可行走区域 X:-3328..3200, Y:-3584..2944 内）
Config.spawnPoints = {
    { name = "左路", x = -1600, y = 1400 },
    { name = "中路", x = 0,     y = 1700 },
    { name = "右路", x = 1600,  y = 1400 },
}

-- 指令消费与平衡配置
Config.costs = {
    upgradeBase = 100,
    upgradeStep = 35,
    upgradeAmount = 6,
    upgradeHealHp = 250,
    upgradeHealMp = 100,
    towerBase = 140,
    towerStep = 40,
    maxTowersPerPlayer = 6,
    repairBase = 100,
    repairAmount = 600,
    skipWaveBonus = 25,
    testGold = 500,
}

-- 第 5 波 BOSS 恐惧魔王周期范围技能配置
Config.bossSkill = {
    interval = 7.0,
    radius = 280,
    damage = 90,
}

-- 5 波怪物配置（结合英雄 4 自定义技能与箭塔火力曲线重平衡）
Config.waves = {
    {
        name = "第1波: 食尸鬼先遣队",
        clearBonus = 110,
        groups = {
            { typeId = "ugho", count = 12, hp = 260, damage = 14, armor = 1, bounty = 16, scale = 1.0 },
        },
    },
    {
        name = "第2波: 亡灵骷髅阵",
        clearBonus = 150,
        groups = {
            { typeId = "uske", count = 12, hp = 380, damage = 19, armor = 2, bounty = 18, scale = 1.0 },
            { typeId = "ugho", count = 4,  hp = 460, damage = 22, armor = 2, bounty = 22, scale = 1.05 },
        },
    },
    {
        name = "第3波: 暗影魔蛛群",
        clearBonus = 200,
        groups = {
            { typeId = "uske", count = 6, hp = 520, damage = 23, armor = 3, bounty = 22, scale = 1.0 },
            { typeId = "ucry", count = 8, hp = 620, damage = 26, armor = 3, bounty = 30, scale = 1.05 },
        },
    },
    {
        name = "第4波: 憎恶重装团",
        clearBonus = 280,
        groups = {
            { typeId = "uabo", count = 7, hp = 1150, damage = 38, armor = 5, bounty = 48, scale = 1.1 },
            { typeId = "ucry", count = 5, hp = 720,  damage = 30, armor = 3, bounty = 32, scale = 1.05 },
        },
    },
    {
        name = "第5波: 恐惧魔王终战",
        clearBonus = 500,
        groups = {
            { typeId = "uabo", count = 4, hp = 1300, damage = 42, armor = 5, bounty = 55,  scale = 1.1 },
            { typeId = "ucry", count = 4, hp = 820,  damage = 34, armor = 4, bounty = 38,  scale = 1.05 },
            { typeId = "Udre", count = 1, hp = 4600, damage = 68, armor = 7, bounty = 400, scale = 1.65, isBoss = true },
        },
    },
}

return Config
