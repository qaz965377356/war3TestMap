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
    maxHp = 4200,
    armor = 8,
    waveHp = 400,       -- 每波最大生命成长（同步回血）
    waveArmorPer3 = 1,  -- 每 3 波护甲加成
    alertCooldown = 8.0,
}

-- 开局赠送箭塔位置与属性（基地北翼，面向三路来敌方向）
WavesCfg.towers = {
    { typeId = "hgtw", x = -320, y = -170 },
    { typeId = "hgtw", x = 320, y = -170 },
}

-- 开局赠塔基础 maxHp 严格保持 650（守护 H1/E4/F4/TW1 第 4 波破阵回防契约）
WavesCfg.initialTowerStats = {
    maxHp = 650,
    damage = 68,
    armor = 9,
}

WavesCfg.builtTowerStats = {
    maxHp = 1650,
    damage = 105,
    armor = 12,
}

-- 防御塔波次成长、军团协同与寒霜多重齐射配置（单位：地图距离、秒、比例）
WavesCfg.towerScaling = {
    -- 每波成长（开局赠塔取半，保留前期破阵压力）
    waveDmg = 20,
    waveHp = 170,
    waveArmorPer2 = 1,
    giftGrowthRatio = 0.5,
    -- 军团强化对防御塔的转化倍率
    armyAtkMult = 1.5,
    armyHpMult = 1.0,
    armyArmorMult = 1.0,
    -- 寒霜箭减速（全部防御塔生效）
    slowRatio = 0.24,
    slowDuration = 2.0,
    -- 多重齐射（仅玩家自建箭塔触发，最多额外命中 2 个 360 码内敌人）
    multishotIcd = 1.1,
    multishotExtraTargets = 2,
    multishotRadius = 360,
    multishotDamageRatio = 0.72,
    multishotSlowRatio = 0.20,
    multishotSlowDuration = 1.4,
}

-- 多人动态平衡：按在线真人人数缩减 AI 队友数量，并按比例增强敌方属性
WavesCfg.aiCountByUsers = {
    [1] = 2,
    [2] = 1,
    [3] = 0,
    [4] = 0,
}

WavesCfg.playerScaling = {
    [1] = { hp = 1.00, dmg = 1.00, armor = 0 },
    [2] = { hp = 1.55, dmg = 1.12, armor = 1 },
    [3] = { hp = 2.15, dmg = 1.24, armor = 2 },
    [4] = { hp = 2.80, dmg = 1.36, armor = 3 },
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
    damage = 140,
    summon1 = { typeId = "ugho", count = 5, hp = 1000, damage = 34 },
    summon2 = { typeId = "ucry", count = 5, hp = 1500, damage = 46 },
    enrageRatio = 0.5,
    enrageMul = 1.5,
}

-- 敌方进化：敌方部队每隔一段时间自动强化（时间压力，迫使玩家推进）
WavesCfg.enemyScaling = {
    interval = 90,      -- 每隔多少秒强化一档
    maxTier = 12,       -- 档位上限
    baseHpMult = 1.00,       -- 新生成敌方单位基础生命乘区（第 0 档基线）
    baseDmgMult = 1.00,      -- 新生成敌方单位基础攻击乘区（第 0 档基线）
    spawnHpPerTier = 0.10,   -- 新生成敌方单位生命乘区（每档 +10%）
    spawnDmgPerTier = 0.08,  -- 新生成敌方单位攻击乘区（每档 +8%）
    spawnArmorPer2Tier = 1,  -- 每 2 档新生成单位护甲 +1
    buffHpBase = 140,        -- 已在场敌方单位每档生命加值
    buffHpGrowth = 45,       -- 每档生命加值递增
    buffDmgBase = 6,         -- 已在场敌方单位每档攻击加值
    buffDmgGrowth = 3,       -- 每档攻击加值递增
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
    Nplh = {
        {
            key = "rain_of_fire", name = "末日火雨", cd = 8, range = 520, radius = 340,
            dmgBase = 130, dmgPerWave = 26,
            vfx = [[Abilities\Spells\Human\FlameStrike\FlameStrikeTarget.mdx]], color = { 255, 95, 45 },
        },
        {
            key = "doom_stomp", name = "深渊裂地", cd = 11, range = 420, radius = 300,
            dmgBase = 115, dmgPerWave = 24, slowRatio = 0.30, slowDur = 2.2,
            vfx = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]], color = { 220, 60, 255 },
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

-- 10 波怪物配置（含精英词缀部队、冰龙空中波与第 5/10 波双 BOSS；阶梯成长匹配装备主驱动曲线）
-- group 字段: typeId/count/hp/damage/armor/bounty/scale/isBoss/elite/bossCfg
WavesCfg.waves = {
    {
        name = "第1波: 食尸鬼先遣队",
        clearBonus = 130,
        groups = {
            { typeId = "ugho", count = 16, hp = 350, damage = 15, armor = 2, bounty = 18, scale = 1.0 },
        },
    },
    {
        name = "第2波: 亡灵骷髅阵",
        clearBonus = 170,
        groups = {
            { typeId = "uske", count = 16, hp = 520, damage = 19, armor = 2, bounty = 20, scale = 1.0 },
            { typeId = "ugho", count = 8,  hp = 620, damage = 22, armor = 2, bounty = 24, scale = 1.05 },
        },
    },
    {
        name = "第3波: 暗影魔蛛先锋",
        clearBonus = 230,
        groups = {
            { typeId = "uske", count = 10, hp = 780,  damage = 24, armor = 3, bounty = 24, scale = 1.0 },
            { typeId = "ucry", count = 10, hp = 950,  damage = 28, armor = 3, bounty = 34, scale = 1.05 },
            { typeId = "ucry", count = 2,  hp = 1900, damage = 38, armor = 5, bounty = 75, scale = 1.15, elite = true },
        },
    },
    {
        name = "第4波: 憎恶重装团",
        mainLane = 1, -- 仅显式标为 breacher 的正式精英集中进攻
        clearBonus = 300,
        groups = {
            { typeId = "uabo", count = 10, hp = 1850, damage = 42, armor = 6, bounty = 56, scale = 1.1 },
            { typeId = "ucry", count = 8,  hp = 1200, damage = 34, armor = 4, bounty = 36, scale = 1.05 },
            { typeId = "uabo", count = 2,  hp = 3400, damage = 56, armor = 8, bounty = 100, scale = 1.2, elite = true, breacher = true },
        },
    },
    {
        name = "第5波: 恐惧魔王登场",
        clearBonus = 380,
        groups = {
            { typeId = "uabo", count = 6, hp = 2600, damage = 48, armor = 6, bounty = 65,  scale = 1.1 },
            { typeId = "ucry", count = 6, hp = 1700, damage = 40, armor = 5, bounty = 45,  scale = 1.05 },
            { typeId = "Udre", count = 1, hp = 12000, damage = 95, armor = 10, bounty = 500, scale = 1.7, isBoss = true, shockWindup = 1.0 },
        },
    },
    {
        name = "第6波: 地穴恶魔大军",
        clearBonus = 400,
        groups = {
            { typeId = "ucry", count = 16, hp = 2400, damage = 48, armor = 6, bounty = 44, scale = 1.0 },
            { typeId = "uske", count = 14, hp = 1600, damage = 36, armor = 5, bounty = 28, scale = 1.0 },
        },
    },
    {
        name = "第7波: 天灾冰龙团",
        clearBonus = 440,
        groups = {
            { typeId = "ufro", count = 9,  hp = 3000, damage = 62, armor = 6, bounty = 70, scale = 1.0 },
            { typeId = "ucry", count = 10, hp = 3200, damage = 52, armor = 6, bounty = 46, scale = 1.0 },
        },
    },
    {
        name = "第8波: 血肉傀儡混编",
        clearBonus = 480,
        groups = {
            { typeId = "uabo", count = 12, hp = 4800, damage = 68, armor = 8,  bounty = 66,  scale = 1.1 },
            { typeId = "ufro", count = 5,  hp = 3600, damage = 72, armor = 6,  bounty = 78,  scale = 1.0 },
            { typeId = "uabo", count = 3,  hp = 9500, damage = 92, armor = 11, bounty = 150, scale = 1.25, elite = true },
        },
    },
    {
        name = "第9波: 恐惧魔王亲卫",
        clearBonus = 520,
        groups = {
            { typeId = "ucry", count = 14, hp = 4800,  damage = 68,  armor = 8,  bounty = 54,  scale = 1.0 },
            { typeId = "uabo", count = 4,  hp = 13500, damage = 108, armor = 13, bounty = 180, scale = 1.3, elite = true },
        },
    },
    {
        name = "第10波: 亡灵君主终战",
        clearBonus = 800,
        groups = {
            { typeId = "uabo", count = 8,  hp = 7500, damage = 82, armor = 10, bounty = 80, scale = 1.15 },
            { typeId = "ucry", count = 10, hp = 5200, damage = 74, armor = 8,  bounty = 56, scale = 1.0 },
            {
                typeId = "Ucrl", count = 1, hp = 48000, damage = 165, armor = 15, bounty = 1200, scale = 2.0,
                isBoss = true,
                bossCfg = {
                    interval = 5.5,
                    radius = 340,
                    damage = 220,
                    summon1 = { typeId = "uske", count = 8, hp = 1800, damage = 48 },
                    summon2 = { typeId = "ucry", count = 6, hp = 2800, damage = 62 },
                    enrageRatio = 0.45,
                    enrageMul = 1.5,
                },
            },
        },
    },
}

-- 敌方要塞纵深防线配置（EF1 前哨高攻防御塔 / EF2 产线被毁复仇 BOSS / EF3 主城半血魔神锁血）
WavesCfg.enemyFortress = {
    -- 前哨与后翼防御塔（1 人基线；实际建塔时按 EnemyScaling.getPlayerCountMult() 缩放）
    towers = {
        { role = "vanguard", typeId = "uzg1", x = -540, y = 1880, maxHp = 4200, armor = 12, damage = 240 },
        { role = "vanguard", typeId = "uzg1", x =  540, y = 1880, maxHp = 4200, armor = 12, damage = 240 },
        { role = "gate",     typeId = "uzg1", x = -340, y = 2240, maxHp = 4600, armor = 13, damage = 250 },
        { role = "gate",     typeId = "uzg1", x =  340, y = 2240, maxHp = 4600, armor = 13, damage = 250 },
        { role = "flank",    typeId = "uzg2", x = -920, y = 2240, maxHp = 4600, armor = 14, damage = 195 },
        { role = "flank",    typeId = "uzg2", x =  920, y = 2240, maxHp = 4600, armor = 14, damage = 195 },
        { role = "rear",     typeId = "uzg1", x = -950, y = 2780, maxHp = 3600, armor = 12, damage = 210 },
        { role = "rear",     typeId = "uzg1", x =  950, y = 2780, maxHp = 3600, armor = 12, damage = 210 },
    },
    -- 生产建筑被摧毁时触发的专属复仇 BOSS
    buildingBosses = {
        crypt = {
            id = "Ucrl", name = "地穴暴君·噬骨领主", level = 10, scale = 1.65, minWave = 4,
            hpBase = 12000, hpPerWave = 2800, dmgBase = 135, dmgPerWave = 24,
            armorBase = 11, armorPerWave = 0.7, moveSpeed = 305,
            bountyBase = 450, bountyPerWave = 40, grantGoldTalent = true, dropKind = "boss",
        },
        altar = {
            id = "Ulic", name = "冥魂大巫妖·克尔苏加德", level = 11, scale = 1.65, minWave = 4,
            hpBase = 11500, hpPerWave = 2700, dmgBase = 145, dmgPerWave = 25,
            armorBase = 9, armorPerWave = 0.7, moveSpeed = 310,
            bountyBase = 480, bountyPerWave = 40, grantGoldTalent = true, dropKind = "boss",
        },
        abattoir = {
            id = "uabo", name = "血肉缝合巨兽·屠夫王", scale = 1.85, minWave = 4,
            hpBase = 14500, hpPerWave = 3200, dmgBase = 140, dmgPerWave = 24,
            armorBase = 12, armorPerWave = 0.8, moveSpeed = 290,
            bountyBase = 460, bountyPerWave = 40, grantGoldTalent = true, dropKind = "boss",
            customSkill = {
                name = "腐毒重击", cd = 8, range = 360, radius = 320,
                dmgBase = 110, dmgPerWave = 22, slowRatio = 0.28, slowDur = 2.2,
                vfx = [[Abilities\Spells\Undead\PlagueCloud\PlagueCloudCaster.mdx]], color = { 120, 220, 90 },
            },
        },
        boneyard = {
            id = "ufro", name = "霜骸古龙·冰霜母龙", scale = 1.75, minWave = 5,
            hpBase = 13000, hpPerWave = 3000, dmgBase = 155, dmgPerWave = 26,
            armorBase = 10, armorPerWave = 0.7, moveSpeed = 315,
            bountyBase = 500, bountyPerWave = 45, grantGoldTalent = true, dropKind = "boss",
            customSkill = {
                name = "极寒龙息", cd = 8, range = 480, radius = 340,
                dmgBase = 120, dmgPerWave = 24, slowRatio = 0.34, slowDur = 2.5,
                vfx = [[Abilities\Spells\Undead\FrostNova\FrostNovaTarget.mdx]], color = { 110, 215, 255 },
            },
        },
        portal = {
            id = "ninf", name = "炼狱毁灭领主·地狱火巨像", scale = 1.80, minWave = 5,
            hpBase = 15500, hpPerWave = 3400, dmgBase = 160, dmgPerWave = 28,
            armorBase = 12, armorPerWave = 0.8, moveSpeed = 300,
            bountyBase = 550, bountyPerWave = 50, grantGoldTalent = true, dropKind = "boss",
            customSkill = {
                name = "地狱烈焰", cd = 7, range = 420, radius = 360,
                dmgBase = 130, dmgPerWave = 26,
                vfx = [[Abilities\Spells\Human\FlameStrike\FlameStrikeTarget.mdx]], color = { 255, 110, 50 },
            },
        },
        lane_1 = {
            id = "Udea", name = "西线暗影领主·骸骨骑士", level = 8, scale = 1.50, minWave = 3,
            hpBase = 7500, hpPerWave = 1800, dmgBase = 100, dmgPerWave = 18,
            armorBase = 8, armorPerWave = 0.6, moveSpeed = 310,
            bountyBase = 300, bountyPerWave = 30, grantGoldTalent = false, dropKind = "boss",
        },
        lane_2 = {
            id = "Udre", name = "中线嗜血魔王·恐惧督军", level = 8, scale = 1.50, minWave = 3,
            hpBase = 7800, hpPerWave = 1850, dmgBase = 105, dmgPerWave = 18,
            armorBase = 8, armorPerWave = 0.6, moveSpeed = 310,
            bountyBase = 300, bountyPerWave = 30, grantGoldTalent = false, dropKind = "boss",
        },
        lane_3 = {
            id = "Ulic", name = "东线冰霜督军·寒骨巫妖", level = 8, scale = 1.50, minWave = 3,
            hpBase = 7400, hpPerWave = 1750, dmgBase = 110, dmgPerWave = 19,
            armorBase = 7, armorPerWave = 0.6, moveSpeed = 305,
            bountyBase = 300, bountyPerWave = 30, grantGoldTalent = false, dropKind = "boss",
        },
    },
    -- 亡灵主城 50% 血量无敌并召唤恶魔守卫 BOSS
    necropolisPhase = {
        hpRatio = 0.50,
        shieldVfx = [[Abilities\Spells\Human\DivineShield\DivineShieldTarget.mdx]],
        breakVfx = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]],
        spawnOffsetX = 0,
        spawnOffsetY = -120,
        boss = {
            id = "Nplh", name = "深渊魔王·玛诺洛斯", level = 16, scale = 1.85, minWave = 6,
            hpBase = 24000, hpPerWave = 4500, dmgBase = 180, dmgPerWave = 30,
            armorBase = 14, armorPerWave = 0.8, moveSpeed = 315,
            bountyBase = 1000, bountyPerWave = 80, grantGoldTalent = true, dropKind = "finalboss",
            summonCount = 2,
        },
    },
}

-- 开局难度阶梯（N1 常规严格保持 1.0× 基线；高难度提升敌方曲线与产线速率，并补偿掉落与洗炼石）
WavesCfg.difficulties = {
    [1] = {
        level = 1, key = "N1", name = "N1 常规", desc = "标准防守节奏，适合首次开荒",
        hpMult = 1.00, dmgMult = 1.00, armorAdd = 0, extraAffix = 0, prodSpeedMult = 1.00,
        dropBonus = 0, rerollBonus = 0,
    },
    [2] = {
        level = 2, key = "N2", name = "N2 噩梦", desc = "敌方血攻小幅强化，掉率 +15%，通关/哥布林额外 +1 洗炼石",
        hpMult = 1.35, dmgMult = 1.20, armorAdd = 2, extraAffix = 0, prodSpeedMult = 1.15,
        dropBonus = 15, rerollBonus = 1,
    },
    [3] = {
        level = 3, key = "N3", name = "N3 炼狱", desc = "第2波提前词缀，敌方大幅强化，掉率 +30%，额外 +2 洗炼石",
        hpMult = 1.80, dmgMult = 1.45, armorAdd = 4, extraAffix = 1, prodSpeedMult = 1.30,
        dropBonus = 30, rerollBonus = 2,
    },
    [4] = {
        level = 4, key = "N4", name = "N4 深渊", desc = "极限高压试炼，高双词缀率，掉率 +50%，额外 +3 洗炼石",
        hpMult = 2.40, dmgMult = 1.75, armorAdd = 7, extraAffix = 1, prodSpeedMult = 1.45,
        dropBonus = 50, rerollBonus = 3,
    },
}

-- 自建箭塔可切换战术模组（开局赠塔始终保持基础寒霜减速）
WavesCfg.towerModes = {
    order = { "frost", "sniper", "element" },
    frost = {
        key = "frost",
        name = "寒霜多重",
        short = "霜",
        desc = "3目标寒霜多重齐射与群体减速",
    },
    sniper = {
        key = "sniper",
        name = "破甲狙击",
        short = "狙",
        desc = "对主目标附加85%穿甲狙击伤害与4秒+20%易伤",
        dmgRatio = 0.85,
        sunderAmp = 0.20,
        sunderDuration = 4.0,
    },
    element = {
        key = "element",
        name = "元素增幅",
        short = "元",
        desc = "轮转附着火/冰/雷元素并造成45%法术范围溅射",
        dmgRatio = 0.45,
        radius = 240,
        extraTargets = 2,
    },
}

return WavesCfg
