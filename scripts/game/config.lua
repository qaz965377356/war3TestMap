---简单防守图全局配置
---所有单位/技能/特效/界面贴图均采用 War3 1.27a 原生资产，无需 XM 插件

---@class GameConfig
local Config = {}

-- 敌方玩家索引 (Player 11 = 玩家12 电脑)
Config.enemyPlayerIndex = 11

-- 敌方亡灵要塞中心（我方部队的最终进攻目标；摧毁亡灵主城即胜利）
Config.enemyBase = {
    x = 0,
    y = 2500,
}

-- 开局初始金币
Config.initialGold = 300

-- 波次时间与刷怪节奏（秒）
Config.prepareFirstWave = 12
Config.prepareNextWave = 12
Config.spawnInterval = 0.75
Config.reissueInterval = 5.0
Config.heroReviveDelay = 8.0

-- 基地配置（位于地图中央，三路自北方俯冲，河流横贯中部形成天然防线）
Config.base = {
    typeId = "hcas", -- 城堡
    x = 0,
    y = -350,
    maxHp = 3000,
    armor = 6,
    alertCooldown = 8.0,
}

-- 开局赠送箭塔位置与属性（基地北翼，面向三路来敌方向）
Config.towers = {
    { typeId = "hgtw", x = -320, y = -170 },
    { typeId = "hgtw", x = 320, y = -170 },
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

-- 生命之泉配置（基地西南侧）
Config.fountain = {
    typeId = "nfoh",
    x = -430,
    y = -820,
}

-- 英雄与自定义技能配置（H000 + A001~A004 均定义在 物编.xlsx）
Config.hero = {
    typeId = "H000", -- 烈阳星术师（基于 Hblm）
    spawnX = 0,
    spawnY = 30,
    levelupModel = [[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]],
    reviveModel = [[Abilities\Spells\Human\ReviveHuman\ReviveHuman.mdl]],
}

Config.skills = {
    q = "A001", -- 炽焰陨星
    w = "A002", -- 极寒星阵
    e = "A003", -- 圣炎灵盾
    r = "A004", -- 星辰天罚
}

-- 自定义技能基础冷却（与物编 Cool1 一致），装备冷却缩减按此基数缩放后经 japi 写回技能实例
-- 覆盖全部 12 个自定义英雄技能（三套 Q/W/E/R），EXGetUnitAbility 对未习得技能安全跳过
Config.skillCooldowns = {
    A001 = 6,
    A002 = 8,
    A003 = 11,
    A004 = 22,
    A005 = 8,
    A006 = 10,
    A007 = 12,
    A008 = 24,
    A009 = 8,
    A010 = 16,
    A011 = 14,
    A012 = 24,
}

-- 技能元素标签（元素反应系统；nil = 无属性，命中已附着元素的目标可触发 灵息 +15%）
-- 火附着 + 冰伤害（或反向）→ 融化 x2；元素附着持续 6 秒，反应内部冷却 6 秒
Config.skillElements = {
    A001 = "fire",  -- 炽焰陨星
    A002 = "frost", -- 极寒星阵
    A003 = nil,     -- 圣炎灵盾（自我增益）
    A004 = "fire",  -- 星辰天罚
    A005 = "fire",  -- 斗神旋风斩
    A006 = nil,     -- 斗神冲锋
    A007 = nil,     -- 斗神战吼（自我增益）
    A008 = "frost", -- 斗神裂地猛击
    A009 = "light", -- 影刃三连斩（光刃）
    A010 = nil,     -- 疾风之势（自我增益）
    A011 = "frost", -- 剑刃风暴（寒刃）
    A012 = "fire",  -- 无双乱舞
}

-- 军团强化：玩家花钱强化 AI 队友部队与 AI 英雄（全队共享等级）
-- cost = base + step × level；per = 每级加值；max = 等级上限
Config.armyUpgrades = {
    atk = {
        name = "攻击强化", per = 14, base = 300, step = 220, max = 10,
        icon = [[ReplaceableTextures\CommandButtons\BTNClawsOfAttack.blp]],
        desc = "全部 AI 部队与 AI 英雄基础攻击提升",
    },
    hp = {
        name = "生命强化", per = 300, base = 250, step = 180, max = 10,
        icon = [[ReplaceableTextures\CommandButtons\BTNPeriapt.blp]],
        desc = "全部 AI 部队与 AI 英雄最大生命提升",
    },
    armor = {
        name = "护甲强化", per = 2, base = 400, step = 300, max = 10,
        icon = [[ReplaceableTextures\CommandButtons\BTNHumanArmorUpThree.blp]],
        desc = "全部 AI 部队与 AI 英雄护甲提升",
    },
}

-- 敌方进化：敌方部队每隔一段时间自动强化（时间压力，迫使玩家推进）
Config.enemyScaling = {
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

-- 开局英雄选择配置（全员选定或超时后开始进攻）
-- primary 为主属性类型：主属性每点额外 +2 基础攻击（装备/天赋成长显著提升攻击）
Config.heroSelect = {
    timeLimit = 60,
    -- 候选英雄：H000/H001 为物编自定义英雄，其余为 1.27a 原生英雄，均动态追加自定义技能
    options = {
        {
            id = "H000",
            name = "烈阳星术师",
            tag = "智力 · 爆发",
            primary = "int",
            icon = [[ReplaceableTextures\CommandButtons\BTNBloodMage2.blp]],
            desc = "技能威力最高，正面清场核心。",
            attrs = { str = 17, agi = 15, int = 26 },
            stats = { maxHp = 760, maxMana = 420, damage = 33, armor = 3, moveSpeed = 290 },
        },
        {
            id = "H001",
            name = "斗神·破军",
            tag = "力量 · 近战爆发",
            primary = "str",
            icon = [[ReplaceableTextures\CommandButtons\BTNHornOfDoom.blp]],
            desc = "近战输出之王，冲锋裂地专治建筑与精英。",
            attrs = { str = 28, agi = 20, int = 14 },
            stats = { maxHp = 1250, maxMana = 240, damage = 44, armor = 7, moveSpeed = 300 },
            skills = { q = "A005", w = "A006", e = "A007", r = "A008" },
        },
        {
            id = "H002",
            name = "疾风·千刃",
            tag = "敏捷 · 极速连斩",
            primary = "agi",
            icon = [[ReplaceableTextures\CommandButtons\BTNHeroBlademaster.blp]],
            desc = "攻速冠绝全场，疾风连斩收割成群敌人。",
            attrs = { str = 15, agi = 32, int = 15 },
            stats = { maxHp = 950, maxMana = 260, damage = 42, armor = 4, moveSpeed = 320 },
            skills = { q = "A009", w = "A010", e = "A011", r = "A012" },
        },
        {
            id = "Hmkg",
            name = "山丘之王",
            tag = "力量 · 坦克",
            primary = "str",
            icon = [[ReplaceableTextures\CommandButtons\BTNHeroMountainKing.blp]],
            desc = "厚血高甲，前排吸收伤害。",
            attrs = { str = 26, agi = 14, int = 16 },
            stats = { maxHp = 1100, maxMana = 240, damage = 38, armor = 6, moveSpeed = 280 },
        },
        {
            id = "Hpal",
            name = "圣骑士",
            tag = "力量 · 续航",
            primary = "str",
            icon = [[ReplaceableTextures\CommandButtons\BTNHeroPaladin.blp]],
            desc = "均衡耐打，配合灵盾续航强。",
            attrs = { str = 23, agi = 16, int = 19 },
            stats = { maxHp = 950, maxMana = 320, damage = 34, armor = 5, moveSpeed = 285 },
        },
        {
            id = "Hamg",
            name = "大法师",
            tag = "智力 · 控场",
            primary = "int",
            icon = [[ReplaceableTextures\CommandButtons\BTNHeroArchMage.blp]],
            desc = "高蓝高机动，极寒星阵控场。",
            attrs = { str = 16, agi = 17, int = 27 },
            stats = { maxHp = 700, maxMana = 480, damage = 30, armor = 3, moveSpeed = 300 },
        },
    },
}

-- 装备商店配置（基地旁商店建筑；药水走原生物品，装备类商品由 equipment 模块动态提供）
Config.shop = {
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
Config.spawnPoints = {
    { name = "左路", x = -2350, y = 1700 },
    { name = "中路", x = 0,     y = 1850 },
    { name = "右路", x = 2350,  y = 1700 },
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

-- BOSS 周期范围技能默认配置（波次 group 内可用 bossCfg 覆盖）
Config.bossSkill = {
    interval = 6.5,
    radius = 300,
    damage = 120,
    summon1 = { typeId = "ugho", count = 5, hp = 500, damage = 28 },
    summon2 = { typeId = "ucry", count = 5, hp = 750, damage = 38 },
    enrageRatio = 0.5,
    enrageMul = 1.6,
}

-- 10 波怪物配置（含精英词缀部队、冰龙空中波与第 5/10 波双 BOSS；数值对应满装备强度曲线）
-- group 字段: typeId/count/hp/damage/armor/bounty/scale/isBoss/elite/bossCfg
Config.waves = {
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

return Config
