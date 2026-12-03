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
    damage = 58,
    armor = 8,
}

WavesCfg.builtTowerStats = {
    maxHp = 1350,
    damage = 88,
    armor = 10,
}

-- 防御塔波次成长、军团协同与寒霜多重齐射配置（单位：地图距离、秒、比例）
WavesCfg.towerScaling = {
    -- 每波成长（开局赠塔取半，保留前期破阵压力）
    waveDmg = 14,
    waveHp = 110,
    waveArmorPer2 = 1,
    giftGrowthRatio = 0.5,
    -- 军团强化对防御塔的转化倍率
    armyAtkMult = 1.5,
    armyHpMult = 1.0,
    armyArmorMult = 1.0,
    -- 寒霜箭减速（全部防御塔生效）
    slowRatio = 0.22,
    slowDuration = 1.8,
    -- 多重齐射（仅玩家自建箭塔触发，最多额外命中 2 个 360 码内敌人）
    multishotIcd = 1.1,
    multishotExtraTargets = 2,
    multishotRadius = 360,
    multishotDamageRatio = 0.65,
    multishotSlowRatio = 0.18,
    multishotSlowDuration = 1.2,
}

-- 生命之泉配置（基地西南侧）
WavesCfg.fountain = {
    typeId = "nfoh",
    x = -430,
    y = -820,
}

-- 装备商店建筑（金币购买装备与吞噬丹，具体商品由装备商城 UI 提供）
WavesCfg.shop = {
    typeId = "ngme", -- 地精商店
    x = 330,
    y = -830,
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
    interval = 75,      -- 每隔多少秒强化一档
    maxTier = 12,       -- 档位上限
    baseHpMult = 1.12,       -- 新生成敌方单位基础生命乘区（第 0 档基线）
    baseDmgMult = 1.10,      -- 新生成敌方单位基础攻击乘区（第 0 档基线）
    spawnHpPerTier = 0.16,   -- 新生成敌方单位生命乘区（每档 +16%）
    spawnDmgPerTier = 0.14,  -- 新生成敌方单位攻击乘区（每档 +14%）
    spawnArmorPer2Tier = 1,  -- 每 2 档新生成单位护甲 +1
    buffHpBase = 180,        -- 已在场敌方单位每档生命加值
    buffHpGrowth = 60,       -- 每档生命加值递增
    buffDmgBase = 9,         -- 已在场敌方单位每档攻击加值
    buffDmgGrowth = 5,       -- 每档攻击加值递增
}

-- 敌方英雄专属技能（按单位 rawcode；伤害/冷却均弱于玩家英雄的 Q/W/E/R）
-- cd 秒；range 为选敌半径；radius>0 时以最近敌人为中心结算范围伤害；selfOnly 为自我恢复类
WavesCfg.enemyHeroSkills = {
    Udea = {
        {
            key = "death_coil", name = "死亡缠绕", cd = 9, range = 520,
            dmgBase = 90, dmgPerWave = 24, healRatio = 0.45,
            vfx = [[Abilities\Spells\Other\Doom\DoomTarget.mdx]], color = { 190, 110, 255 },
        },
        {
            key = "death_nova", name = "死亡新星", cd = 13, range = 380, radius = 280,
            dmgBase = 60, dmgPerWave = 16, slowRatio = 0.28, slowDur = 2.0,
            vfx = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget.mdx]], color = { 150, 100, 255 },
        },
    },
    Ulic = {
        {
            key = "frost_nova", name = "霜冻新星", cd = 10, range = 420, radius = 300,
            dmgBase = 80, dmgPerWave = 20, slowRatio = 0.32, slowDur = 2.5,
            vfx = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget.mdx]], color = { 120, 210, 255 },
        },
        {
            key = "frost_bolt", name = "寒冰锁链", cd = 8, range = 560,
            dmgBase = 70, dmgPerWave = 18, slowRatio = 0.25, slowDur = 1.6,
            vfx = [[Abilities\Spells\Other\BreathOfFrost\BreathOfFrostMissile.mdx]], color = { 120, 210, 255 },
        },
    },
    Udre = {
        {
            key = "carrion_swarm", name = "腐尸蜂群", cd = 11, range = 460, radius = 320,
            dmgBase = 75, dmgPerWave = 18,
            vfx = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]], color = { 190, 120, 80 },
        },
        {
            key = "vampiric_bite", name = "吸血撕咬", cd = 8, range = 420,
            dmgBase = 85, dmgPerWave = 20, healRatio = 0.6,
            vfx = [[Abilities\Spells\Undead\VampiricAura\VampiricAuraTarget.mdx]], color = { 255, 80, 80 },
        },
    },
    Ucrl = {
        {
            key = "impale", name = "穿刺地刺", cd = 12, range = 420, radius = 300,
            dmgBase = 90, dmgPerWave = 20, slowRatio = 0.25, slowDur = 1.8,
            vfx = [[Abilities\Spells\Orc\WarStomp\WarStompCaster.mdx]], color = { 200, 160, 90 },
        },
        {
            key = "carapace", name = "甲壳壁垒", cd = 18, selfOnly = true, selfHealPct = 0.12,
            vfx = [[Abilities\Spells\Human\DivineShield\DivineShieldTarget.mdx]], color = { 120, 255, 160 },
        },
    },
}

-- 精英词缀定义（8 种；第 3 波起每波 1 个，第 5 波起每波 1~2 个）
-- desc: 词缀效果说明；counter: 一句反制建议（HUD 悬浮 Tooltip 用）
WavesCfg.affixes = {
    {
        key = "furious", name = "狂暴", color = "ff4444",
        icon = [[ReplaceableTextures\CommandButtons\BTNOrbOfFire.blp]],
        dmgMul = 1.25, aoe = true,
        desc = "精英伤害 +25%，并每 6 秒释放范围暗影震荡",
        counter = "提示：优先集火秒杀，避免站在震荡圈内输出",
    },
    {
        key = "swift", name = "迅捷", color = "66ddff",
        icon = [[ReplaceableTextures\CommandButtons\BTNBootsOfSpeed.blp]],
        spdMul = 1.35,
        desc = "精英移速 +35%，快速冲击防线",
        counter = "提示：在路口建塔消耗，主英雄回防截击高速精英",
    },
    {
        key = "tough", name = "坚韧", color = "ffcc44",
        icon = [[ReplaceableTextures\CommandButtons\BTNHumanArmorUpThree.blp]],
        hpMul = 1.3, armorBonus = 3,
        desc = "精英生命 +30%、护甲 +3",
        counter = "提示：法术伤害无视部分护甲，用法系技能处理",
    },
    {
        key = "elementshield", name = "元素护盾", color = "5CE1E6",
        icon = [[ReplaceableTextures\CommandButtons\BTNStarWand.blp]],
        elementShield = true,
        desc = "元素护盾使受到的元素伤害降低 60%",
        counter = "提示：使用无属性或物理攻击可破盾",
    },
    {
        key = "deathsplit", name = "亡语分裂", color = "b86bff",
        icon = [[ReplaceableTextures\CommandButtons\BTNOrbOfDarkness.blp]],
        deathSplit = true,
        desc = "精英死亡时分裂为 2 只食尸鬼（各继承 40% 生命）",
        counter = "提示：分裂怪很脆，留一个 AOE 技能清理",
    },
    {
        key = "regenaura", name = "回复光环", color = "66ff88",
        icon = [[ReplaceableTextures\CommandButtons\BTNHealingWard.blp]],
        regenAura = true,
        desc = "每 2 秒治疗周围友军 3% 最大生命",
        counter = "提示：优先击杀光环源，阻止亡灵群体回血",
    },
    {
        key = "hasteaura", name = "加速光环", color = "ffd24a",
        icon = [[ReplaceableTextures\CommandButtons\BTNPipeOfInsight.blp]],
        hasteAura = true,
        desc = "光环使周围友军移速提升 30%",
        counter = "提示：光环怪冲得快，注意侧翼防守",
    },
    {
        key = "thorns", name = "荆棘", color = "ff8a5c",
        icon = [[ReplaceableTextures\CommandButtons\BTNSpellShieldAmulet.blp]],
        thorns = true,
        desc = "受到攻击时将 12% 伤害反弹给攻击者",
        counter = "提示：远程消耗或让 AI 部队先手抗伤",
    },
}

-- 词缀出现波次：第 3 波起 1 个，第 5 波起 1~2 个（multiChance 为第二个词缀概率）
WavesCfg.affixStartWave = 3
WavesCfg.affixMultiStartWave = 5
WavesCfg.affixMultiChance = 0.4

-- 波次间隙随机事件：每 EVENT_INTERVAL 波保底触发一次，其余波按 EVENT_CHANCE 概率
WavesCfg.events = {
    interval = 4,      -- 每 4 波保底（第 4/8/12... 波必触发）
    chance = 0.20,     -- 非保底波额外触发概率
    raidBountyBase = 15,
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
        mainLane = 1, -- 仅显式标为 breacher 的正式精英集中进攻
        clearBonus = 300,
        groups = {
            { typeId = "uabo", count = 10, hp = 1700, damage = 42, armor = 6, bounty = 56, scale = 1.1 },
            { typeId = "ucry", count = 8,  hp = 1050, damage = 34, armor = 4, bounty = 36, scale = 1.05 },
            { typeId = "uabo", count = 2,  hp = 2900, damage = 56, armor = 8, bounty = 95, scale = 1.2, elite = true, breacher = true },
        },
    },
    {
        name = "第5波: 恐惧魔王登场",
        clearBonus = 380,
        groups = {
            { typeId = "uabo", count = 6, hp = 1900, damage = 46, armor = 6, bounty = 62,  scale = 1.1 },
            { typeId = "ucry", count = 6, hp = 1200, damage = 38, armor = 4, bounty = 42,  scale = 1.05 },
            { typeId = "Udre", count = 1, hp = 7000, damage = 85, armor = 8, bounty = 450, scale = 1.7, isBoss = true, shockWindup = 1.0 },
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
