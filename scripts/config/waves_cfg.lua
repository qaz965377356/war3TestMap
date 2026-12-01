---波次配置：地图布局、出怪节奏、10 波怪物表、BOSS 技能与敌方成长（纯数据，支持热重载）

local WavesCfg = {}

-- 敌方玩家索引 (Player 11 = 玩家12 电脑)
WavesCfg.enemyPlayerIndex = 11

-- 开局初始金币
WavesCfg.initialGold = 300

-- 敌方亡灵要塞中心（我方部队的最终进攻目标；摧毁亡灵主城即胜利）
WavesCfg.enemyBase = {
    x = 0,
    y = 2500,
}

-- 波次时间与刷怪节奏（秒）
WavesCfg.prepareFirstWave = 12
WavesCfg.prepareNextWave = 12
WavesCfg.spawnInterval = 0.75
WavesCfg.reissueInterval = 5.0
WavesCfg.heroReviveDelay = 8.0

-- 基地配置（位于地图中央，三路自北方俯冲，河流横贯中部形成天然防线）
WavesCfg.base = {
    typeId = "hcas", -- 城堡
    x = 0,
    y = -350,
    maxHp = 3000,
    armor = 6,
    alertCooldown = 8.0,
}

-- 开局赠送箭塔位置与属性（基地北翼，面向三路来敌方向）
WavesCfg.towers = {
    { typeId = "hgtw", x = -320, y = -170 },
    { typeId = "hgtw", x = 320, y = -170 },
}

WavesCfg.initialTowerStats = {
    maxHp = 650,
    damage = 20,
    armor = 5,
}

WavesCfg.builtTowerStats = {
    maxHp = 750,
    damage = 26,
    armor = 6,
}

-- 生命之泉配置（基地西南侧）
WavesCfg.fountain = {
    typeId = "nfoh",
    x = -430,
    y = -820,
}

-- 装备商店建筑（基地旁；药水走原生物品，装备类商品由装备模块动态提供）
WavesCfg.shop = {
    typeId = "ngme", -- 地精商店
    x = 330,
    y = -830,
    items = {
        {
            id = "phea",
            name = "治疗药水",
            price = 80,
            desc = "使用后恢复 250 生命",
            icon = [[ReplaceableTextures\CommandButtons\BTNPotionGreenSmall.blp]],
        },
        {
            id = "pman",
            name = "魔法药水",
            price = 80,
            desc = "使用后恢复 150 魔法",
            icon = [[ReplaceableTextures\CommandButtons\BTNPotionBlueSmall.blp]],
        },
    },
}

-- 三路刷怪点（自西北/正北/东北向中央基地俯冲，均位于可行走区域 X:-3328..3200, Y:-3584..2944 内）
WavesCfg.spawnPoints = {
    { name = "左路", x = -2350, y = 1700 },
    { name = "中路", x = 0,     y = 1850 },
    { name = "右路", x = 2350,  y = 1700 },
}

-- BOSS 周期范围技能默认配置（波次 group 内可用 bossCfg 覆盖）
WavesCfg.bossSkill = {
    interval = 6.5,
    radius = 300,
    damage = 120,
    summon1 = { typeId = "ugho", count = 5, hp = 500, damage = 28 },
    summon2 = { typeId = "ucry", count = 5, hp = 750, damage = 38 },
    enrageRatio = 0.5,
    enrageMul = 1.6,
}

-- 敌方进化：敌方部队每隔一段时间自动强化（时间压力，迫使玩家推进）
WavesCfg.enemyScaling = {
    interval = 90,      -- 每隔多少秒强化一档
    maxTier = 12,       -- 档位上限
    spawnHpPerTier = 0.12,   -- 新生成敌方单位生命乘区（每档 +12%）
    spawnDmgPerTier = 0.10,  -- 新生成敌方单位攻击乘区（每档 +10%）
    spawnArmorPer2Tier = 1,  -- 每 2 档新生成单位护甲 +1
    buffHpBase = 120,        -- 已在场敌方单位每档生命加值
    buffHpGrowth = 40,       -- 每档生命加值递增
    buffDmgBase = 6,         -- 已在场敌方单位每档攻击加值
    buffDmgGrowth = 3,       -- 每档攻击加值递增
}

-- 10 波怪物配置（含精英词缀部队、冰龙空中波与第 5/10 波双 BOSS；数值对应满装备强度曲线）
-- group 字段: typeId/count/hp/damage/armor/bounty/scale/isBoss/elite/bossCfg
WavesCfg.waves = {
    {
        name = "第1波: 食尸鬼先遣队",
        clearBonus = 130,
        groups = {
            { typeId = "ugho", count = 16, hp = 380, damage = 16, armor = 2, bounty = 18, scale = 1.0 },
        },
    },
    {
        name = "第2波: 亡灵骷髅阵",
        clearBonus = 170,
        groups = {
            { typeId = "uske", count = 16, hp = 560, damage = 21, armor = 2, bounty = 20, scale = 1.0 },
            { typeId = "ugho", count = 8,  hp = 650, damage = 24, armor = 2, bounty = 24, scale = 1.05 },
        },
    },
    {
        name = "第3波: 暗影魔蛛先锋",
        clearBonus = 230,
        groups = {
            { typeId = "uske", count = 10, hp = 750,  damage = 25, armor = 3, bounty = 24, scale = 1.0 },
            { typeId = "ucry", count = 10, hp = 900,  damage = 29, armor = 3, bounty = 34, scale = 1.05 },
            { typeId = "ucry", count = 2,  hp = 1700, damage = 38, armor = 5, bounty = 70, scale = 1.15, elite = true },
        },
    },
    {
        name = "第4波: 憎恶重装团",
        clearBonus = 300,
        groups = {
            { typeId = "uabo", count = 10, hp = 1700, damage = 42, armor = 6, bounty = 56, scale = 1.1 },
            { typeId = "ucry", count = 8,  hp = 1050, damage = 34, armor = 4, bounty = 36, scale = 1.05 },
            { typeId = "uabo", count = 2,  hp = 2900, damage = 56, armor = 8, bounty = 95, scale = 1.2, elite = true },
        },
    },
    {
        name = "第5波: 恐惧魔王登场",
        clearBonus = 380,
        groups = {
            { typeId = "uabo", count = 6, hp = 1900, damage = 46, armor = 6, bounty = 62,  scale = 1.1 },
            { typeId = "ucry", count = 6, hp = 1200, damage = 38, armor = 4, bounty = 42,  scale = 1.05 },
            { typeId = "Udre", count = 1, hp = 7000, damage = 85, armor = 8, bounty = 450, scale = 1.7, isBoss = true },
        },
    },
    {
        name = "第6波: 地穴恶魔大军",
        clearBonus = 400,
        groups = {
            { typeId = "ucry", count = 16, hp = 1400, damage = 41, armor = 5, bounty = 40, scale = 1.0 },
            { typeId = "uske", count = 14, hp = 850,  damage = 30, armor = 4, bounty = 24, scale = 1.0 },
        },
    },
    {
        name = "第7波: 天灾冰龙团",
        clearBonus = 440,
        groups = {
            { typeId = "ufro", count = 9,  hp = 1250, damage = 50, armor = 4, bounty = 62, scale = 1.0 },
            { typeId = "ucry", count = 10, hp = 1400, damage = 42, armor = 5, bounty = 40, scale = 1.0 },
        },
    },
    {
        name = "第8波: 血肉傀儡混编",
        clearBonus = 480,
        groups = {
            { typeId = "uabo", count = 12, hp = 2200, damage = 50, armor = 7, bounty = 58,  scale = 1.1 },
            { typeId = "ufro", count = 5,  hp = 1400, damage = 54, armor = 4, bounty = 68,  scale = 1.0 },
            { typeId = "uabo", count = 3,  hp = 4000, damage = 68, armor = 9, bounty = 130, scale = 1.25, elite = true },
        },
    },
    {
        name = "第9波: 恐惧魔王亲卫",
        clearBonus = 520,
        groups = {
            { typeId = "ucry", count = 14, hp = 1650, damage = 50, armor = 6, bounty = 46,  scale = 1.0 },
            { typeId = "uabo", count = 4,  hp = 4600, damage = 74, armor = 10, bounty = 150, scale = 1.3, elite = true },
        },
    },
    {
        name = "第10波: 亡灵君主终战",
        clearBonus = 800,
        groups = {
            { typeId = "uabo", count = 8, hp = 2700, damage = 58, armor = 8, bounty = 70,  scale = 1.15 },
            { typeId = "ucry", count = 10, hp = 1700, damage = 52, armor = 6, bounty = 48,  scale = 1.0 },
            {
                typeId = "Ucrl", count = 1, hp = 15000, damage = 120, armor = 11, bounty = 900, scale = 2.0,
                isBoss = true,
                bossCfg = {
                    interval = 5.5,
                    radius = 340,
                    damage = 170,
                    summon1 = { typeId = "uske", count = 8, hp = 700, damage = 32 },
                    summon2 = { typeId = "ucry", count = 6, hp = 1100, damage = 44 },
                    enrageRatio = 0.45,
                    enrageMul = 1.6,
                },
            },
        },
    },
}

return WavesCfg
