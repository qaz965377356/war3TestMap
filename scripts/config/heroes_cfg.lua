---英雄配置：默认英雄与开局选人候选（纯数据，支持热重载）
---H000/H001 为物编自定义英雄，其余为 1.27a 原生英雄，均动态追加自定义技能

local HeroesCfg = {}

-- 默认英雄与自定义技能配置（H000 + A001~A004 均定义在 物编.xlsx）
HeroesCfg.hero = {
    typeId = "H000", -- 烈阳星术师（基于 Hblm）
    spawnX = 0,
    spawnY = 30,
    levelupModel = [[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]],
    reviveModel = [[Abilities\Spells\Human\ReviveHuman\ReviveHuman.mdl]],
}

-- 开局英雄选择配置（全员选定或超时后开始进攻）
-- primary 为主属性类型：主属性每点额外 +2 基础攻击（装备/天赋成长显著提升攻击）
HeroesCfg.heroSelect = {
    timeLimit = 60,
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
        {
            id = "H003",
            name = "元素织咒师·维拉",
            tag = "智力 · 高频元素反应 · 聚怪阵地",
            primary = "int",
            icon = [[ReplaceableTextures\CommandButtons\BTNBloodMage2.blp]],
            desc = "W 切换火/冰/雷元素，反应叠共鸣（CDR+法爆），双棱镜强化大招。",
            attrs = { str = 16, agi = 18, int = 28 },
            stats = { maxHp = 720, maxMana = 460, damage = 31, armor = 3, moveSpeed = 295 },
            skills = { q = "A013", w = "A014", e = "A015", r = "A016" },
            specWidget = "vela",
        },
        {
            id = "H004",
            name = "铁幕统帅·霍克",
            tag = "力量 · 友军指挥官 · 嘲讽反伤",
            primary = "str",
            icon = [[ReplaceableTextures\CommandButtons\BTNHeroPaladin.blp]],
            desc = "震荡壁垒吸收反伤，威慑嘲讽聚敌，全军总攻强化全队输出。",
            attrs = { str = 30, agi = 17, int = 15 },
            stats = { maxHp = 1300, maxMana = 260, damage = 43, armor = 7, moveSpeed = 290 },
            skills = { q = "A017", w = "A018", e = "A019", r = "A020" },
            specWidget = "hawke",
        },
    },
}

return HeroesCfg
