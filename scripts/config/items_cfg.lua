---装备系统配置：部位、品阶、装备目录、掉落规则与合成链
---装备为纯 Lua 数据（不占用原生物品栏，也无需新增物编），通过装备面板穿戴到对应部位
---所有图标均取自 War3 1.27a 原生 BLP，已与标准物品表逐一核对存在

---@class ItemsConfig
local ItemsConfig = {}

-- 装备部位定义（装备面板穿戴槽位顺序）
ItemsConfig.slots = { "weapon", "head", "chest", "belt", "boots", "neck", "ring1", "ring2" }

-- 部位中文名（键为穿戴槽位或装备类别；ring1/ring2 共用 ring 类装备）
ItemsConfig.slotNames = {
    weapon = "武器",
    head = "头盔",
    chest = "胸甲",
    belt = "腰带",
    boots = "靴子",
    neck = "项链",
    ring = "戒指",
    ring1 = "戒指 I",
    ring2 = "戒指 II",
}

-- 品阶定义：颜色（War3 颜色码）与名称（6 = 暗金 · 猩红金，仅暗金特效装备）
ItemsConfig.rarities = {
    [1] = { name = "普通", color = "bbbbbb" },
    [2] = { name = "优秀", color = "66ff66" },
    [3] = { name = "精良", color = "4fa8ff" },
    [4] = { name = "史诗", color = "bb66ff" },
    [5] = { name = "传说", color = "ffaa00" },
    [6] = { name = "暗金", color = "ff4d4d" },
}

-- ===== 装备深度养成（升星 / 洗炼 / 熔炼 / 暗金特效）=====
-- 星级：物品本体 0~5 星，每星基础属性 +12%
ItemsConfig.maxStar = 5
ItemsConfig.starBonusPerStar = 12
-- 升星到 N 星消耗的强化石；熔炼/出售已升星装备返还已投入强化石的比例
ItemsConfig.starCost = { [1] = 5, [2] = 8, [3] = 12, [4] = 18, [5] = 26 }
ItemsConfig.starRefundRatio = 0.5
-- 洗炼一次消耗的洗炼石
ItemsConfig.reforgeCost = 1
-- 随机词条池（洗炼重 roll；key 与属性聚合字段一致）
ItemsConfig.affixPool = {
    { key = "crit",         name = "物理暴击率", min = 4,   max = 12,  pct = true },
    { key = "critDmg",      name = "物理暴伤",   min = 15,  max = 45,  pct = true },
    { key = "spellCrit",    name = "法术暴击率", min = 4,   max = 12,  pct = true },
    { key = "spellCritDmg", name = "法术暴伤",   min = 18,  max = 55,  pct = true },
    { key = "spellAmp",     name = "技能增伤",   min = 10,  max = 32,  pct = true },
    { key = "cdr",          name = "冷却缩减",   min = 3,   max = 10,  pct = true },
    { key = "leech",        name = "吸血",       min = 3,   max = 9,   pct = true },
    { key = "regen",        name = "每秒回复",   min = 12,  max = 35,  pct = false },
    { key = "thorn",        name = "反伤",       min = 30,  max = 90,  pct = false },
    { key = "dmg",          name = "基础攻击",   min = 15,  max = 45,  pct = false },
    { key = "hp",           name = "最大生命",   min = 160, max = 480, pct = false },
}
-- 品阶 → 随机词条数（掉落时 roll；商店购买不带词条）
ItemsConfig.affixCountByRarity = { [3] = 1, [4] = 2, [5] = 2, [6] = 3 }
-- 品阶 → 随机词条最低保底分位（防止传说/暗金 roll 出最低档废数值）
ItemsConfig.affixFloorRatioByRarity = { [3] = 0.0, [4] = 0.15, [5] = 0.35, [6] = 0.50 }
-- 熔炼价值：品阶 → 强化石
ItemsConfig.salvageValueByRarity = { [1] = 1, [2] = 2, [3] = 5, [4] = 12, [5] = 30, [6] = 80 }
-- 6 种暗金专属特效（rarity 6 装备掉落时随机绑定一种；经 ON_DAMAGE_PRE/POST / ON_UNIT_KILL 触发）
ItemsConfig.mythicEffects = {
    thunder_touch = { name = "雷怒之触", desc = "暴击时召唤雷柱，造成 80% 法术伤害并附着雷元素（内置 0.8s）",
        vfx = [[Abilities\Spells\Orc\LightningShield\LightningShieldCaster.mdx]] },
    storm_edge = { name = "风暴之刃", desc = "普攻 15% 概率引发连锁闪电，对 3 个目标造成 60% 伤害",
        vfx = [[Abilities\Weapons\FarseerMissile\FarseerMissile.mdx]] },
    blood_pact = { name = "血契", desc = "击杀敌人时回复 5% 最大生命",
        vfx = [[Abilities\Spells\Undead\VampiricAura\VampiricAuraTarget.mdx]] },
    flame_guard = { name = "炎狱守心", desc = "生命低于 35% 时获得 8% 最大生命护盾（每 60 秒一次）",
        vfx = [[common\models\VfxSpellFireBurst.mdx]] },
    frost_echo = { name = "霜寒回响", desc = "法术命中 20% 概率触发冰爆，减速周围敌人 2 秒",
        vfx = [[common\models\VfxSpellFrostNova.mdx]] },
    holy_aegis = { name = "圣光壁垒", desc = "每 20 秒自动格挡一次致命打击（保留 1 点生命）",
        vfx = [[common\models\VfxSpellHolyAura.mdx]] },
}

-- 背包容量（面板 2 行 × 10 格）
ItemsConfig.bagSize = 20
-- 出售返还金币比例
ItemsConfig.sellRatio = 0.4
-- 基础暴击倍率（百分比，物理/法术共用，装备 critDmg/spellCritDmg 为加值）
ItemsConfig.baseCritDamage = 180
-- 护甲加成上限（由 AId1..AId8 原生物品护甲技能组合实现）
ItemsConfig.maxArmorBonus = 30
-- 移速上限（War3 引擎上限）
ItemsConfig.maxMoveSpeed = 522
-- 冷却缩减上限（直接改写 Q/W/E/R 技能冷却数据）
ItemsConfig.maxCooldownReduction = 50
-- 暴击率上限（百分比）
ItemsConfig.maxCritChance = 100
ItemsConfig.maxSpellCritChance = 100
-- 顺劈溅射半径（以受击目标为中心）
ItemsConfig.cleaveRadius = 260
-- 分裂箭参数：split 每点分裂一支箭，每支为落地伤害 × splitRatio，向目标周围 splitRadius 内最近敌人射出
ItemsConfig.splitRatio = 0.55
ItemsConfig.splitRadius = 320

-- 装备目录
-- stats 字段: str/agi/int 绿字属性, hp 最大生命, dmg 基础攻击, armor 护甲, spd 移速
--             crit 物理暴击率%, critDmg 物理暴伤加值% (红色大字)
--             spellCrit 法术暴击率%, spellCritDmg 法术暴伤加值% (蓝色大字, 放大 Q/W/E/R 整次伤害)
--             leech 吸血%, thorn 反伤, regen 每秒回复, cdr 冷却缩减%
--             cleave 顺劈% (AOE：普攻对目标周围敌人溅射该比例的实际落地伤害)
--             split 分裂箭数 (AOE：远程普攻向目标周围最近敌人各射一支分裂箭)
-- enchant 武器附魔（"fire"/"frost"）：普攻附加对应元素，参与元素反应（见 elements.lua）
-- up: 收集 3 件自动合成目标装备；shop: 商店上架
local ICON = "ReplaceableTextures\\CommandButtons\\"
local CICON = "common\\icons\\"

ItemsConfig.items = {
    -- ============ 武器 ============
    {
        id = "w1", name = "铁剑", slot = "weapon", rarity = 1,
        icon = ICON .. "BTNDaggerOfEscape.blp", price = 150, shop = true, up = "w2",
        stats = { dmg = 8 },
    },
    {
        id = "w2", name = "精钢战剑", slot = "weapon", rarity = 2,
        icon = CICON .. "BTNCommonLongsword.blp", price = 420, shop = true, up = "w3",
        stats = { dmg = 18, crit = 8 },
    },
    {
        id = "w3", name = "血饮魔剑", slot = "weapon", rarity = 3,
        icon = ICON .. "BTNArcaniteMelee.blp", price = 950, up = "w4",
        stats = { dmg = 34, str = 8, leech = 10 },
    },
    {
        id = "w4", name = "屠龙巨刃", slot = "weapon", rarity = 4,
        icon = CICON .. "BTNCommonBattleAxe.blp", price = 1900,
        stats = { dmg = 62, str = 14, crit = 16, critDmg = 35 }, enchant = "fire",
    },
    {
        id = "w5", name = "烈阳神剑", slot = "weapon", rarity = 5,
        icon = CICON .. "BTNCommonLongsword.blp", price = 3600,
        stats = { dmg = 110, crit = 26, critDmg = 55, str = 20, leech = 14, spellAmp = 25 }, enchant = "fire",
    },

    -- ============ 头盔 ============
    {
        id = "h1", name = "皮革兜帽", slot = "head", rarity = 1,
        icon = ICON .. "BTNHoodOfCunning.blp", price = 130, shop = true, up = "h2",
        stats = { armor = 2, hp = 80 },
    },
    {
        id = "h2", name = "精铁头盔", slot = "head", rarity = 2,
        icon = CICON .. "BTNCommonIronHelm.blp", price = 340, up = "h3",
        stats = { armor = 4, hp = 180 },
    },
    {
        id = "h3", name = "英勇面甲", slot = "head", rarity = 3,
        icon = CICON .. "BTNCommonIronHelm.blp", price = 780, up = "h4",
        stats = { armor = 6, hp = 320, str = 10 },
    },
    {
        id = "h4", name = "亡君王冠", slot = "head", rarity = 4,
        icon = ICON .. "BTNHelmutPurple.blp", price = 1700,
        stats = { armor = 9, hp = 480, str = 16, crit = 12 },
    },

    -- ============ 胸甲 ============
    {
        id = "c1", name = "粗布长袍", slot = "chest", rarity = 1,
        icon = CICON .. "BTNCommonShadowCloak.blp", price = 130, shop = true, up = "c2",
        stats = { armor = 2, hp = 100 },
    },
    {
        id = "c2", name = "精制锁甲", slot = "chest", rarity = 2,
        icon = CICON .. "BTNCommonPlateArmor.blp", price = 350, up = "c3",
        stats = { armor = 5, hp = 210 },
    },
    {
        id = "c3", name = "圣殿铠甲", slot = "chest", rarity = 3,
        icon = CICON .. "BTNCommonPlateArmor.blp", price = 820, up = "c4",
        stats = { armor = 8, hp = 380, agi = 10 },
    },
    {
        id = "c4", name = "永恒守誓铠甲", slot = "chest", rarity = 5,
        icon = CICON .. "BTNCommonPlateArmor.blp", price = 3200,
        stats = { armor = 16, hp = 1200, regen = 55, thorn = 160, cdr = 10 },
    },

    -- ============ 腰带 ============
    {
        id = "b1", name = "粗布腰带", slot = "belt", rarity = 1,
        icon = ICON .. "BTNBelt.blp", price = 120, shop = true, up = "b2",
        stats = { hp = 85, str = 3 },
    },
    {
        id = "b2", name = "巨人力量腰带", slot = "belt", rarity = 2,
        icon = CICON .. "BTNCommonRuneBelt.blp", price = 400, up = "b3",
        stats = { hp = 200, str = 7 },
    },
    {
        id = "b3", name = "龙脊腰带", slot = "belt", rarity = 3,
        icon = CICON .. "BTNCommonRuneBelt.blp", price = 880,
        stats = { hp = 360, str = 12, regen = 16, cdr = 6 },
    },

    -- ============ 靴子 ============
    {
        id = "o1", name = "轻皮靴", slot = "boots", rarity = 1,
        icon = ICON .. "BTNSlippersOfAgility.blp", price = 120, shop = true, up = "o2",
        stats = { spd = 15, agi = 3 },
    },
    {
        id = "o2", name = "疾行战靴", slot = "boots", rarity = 2,
        icon = CICON .. "BTNCommonLeatherBoots.blp", price = 350, up = "o3",
        stats = { spd = 30, agi = 6 },
    },
    {
        id = "o3", name = "奎尔萨拉斯之靴", slot = "boots", rarity = 3,
        icon = CICON .. "BTNCommonLeatherBoots.blp", price = 820,
        stats = { spd = 45, agi = 12, crit = 8, cdr = 8 },
    },

    -- ============ 项链 ============
    {
        id = "n1", name = "兽骨项链", slot = "neck", rarity = 1,
        icon = ICON .. "BTNAmulet.blp", price = 140, shop = true, up = "n2",
        stats = { hp = 75, int = 3 },
    },
    {
        id = "n2", name = "生命护符", slot = "neck", rarity = 2,
        icon = CICON .. "BTNCommonSunAmulet.blp", price = 380, up = "n3",
        stats = { hp = 180, regen = 10 },
    },
    {
        id = "n3", name = "星辰护符", slot = "neck", rarity = 3,
        icon = CICON .. "BTNCommonSunAmulet.blp", price = 840, up = "n4",
        stats = { int = 12, hp = 240, regen = 18, spellCrit = 10 },
    },
    {
        id = "n4", name = "烈阳圣契", slot = "neck", rarity = 5,
        icon = CICON .. "BTNCommonSunAmulet.blp", price = 3000,
        stats = { int = 28, hp = 560, spellCrit = 20, spellCritDmg = 65, spellAmp = 35, cdr = 12 },
    },

    -- ============ 戒指 ============
    {
        id = "r1x", name = "守护指环", slot = "ring", rarity = 1,
        icon = CICON .. "BTNCommonRubyRing.blp", price = 150, shop = true, up = "r2x",
        stats = { armor = 2, regen = 6 },
    },
    {
        id = "r2x", name = "恢复指环", slot = "ring", rarity = 2,
        icon = CICON .. "BTNCommonRubyRing.blp", price = 400, up = "r3x",
        stats = { armor = 3, regen = 14, hp = 140 },
    },
    {
        id = "r3x", name = "暴君之戒", slot = "ring", rarity = 3,
        icon = CICON .. "BTNCommonRubyRing.blp", price = 860, up = "r4x",
        stats = { int = 10, spellCrit = 12, spellCritDmg = 28 },
    },
    {
        id = "r4x", name = "星辰之戒", slot = "ring", rarity = 4,
        icon = CICON .. "BTNCommonRubyRing.blp", price = 1750,
        stats = { crit = 16, critDmg = 45, agi = 16, spellCrit = 12, cdr = 8 },
    },

    -- ============ 扩展装备（掉落为主，丰富流派选择）============
    {
        id = "w6", name = "秘法权杖", slot = "weapon", rarity = 5,
        icon = CICON .. "BTNCommonArcaneStaff.blp", price = 3600,
        stats = { dmg = 55, int = 32, spellCrit = 22, spellCritDmg = 60, spellAmp = 40, cdr = 10 },
    },
    {
        id = "w7", name = "巨神重锤", slot = "weapon", rarity = 4,
        icon = CICON .. "BTNCommonBattleAxe.blp", price = 1800,
        stats = { dmg = 56, str = 16, hp = 360, crit = 10 },
    },
    {
        id = "h5", name = "秘法之冠", slot = "head", rarity = 4,
        icon = ICON .. "BTNBansheeAdept.blp", price = 1600,
        stats = { armor = 6, int = 20, hp = 380, spellCrit = 14, spellCritDmg = 25, spellAmp = 22 },
    },
    {
        id = "h6", name = "狂战面甲", slot = "head", rarity = 4,
        icon = ICON .. "BTNMaskOfDeath.blp", price = 1600,
        stats = { armor = 7, str = 15, hp = 360, crit = 14, critDmg = 20 },
    },
    {
        id = "c5", name = "秘法长袍", slot = "chest", rarity = 3,
        icon = CICON .. "BTNCommonShadowCloak.blp", price = 780, shop = true,
        stats = { armor = 5, int = 12, hp = 320, spellCrit = 8, spellAmp = 15 },
    },
    {
        id = "c6", name = "龙鳞战甲", slot = "chest", rarity = 4,
        icon = CICON .. "BTNCommonPlateArmor.blp", price = 1800,
        stats = { armor = 12, hp = 620, thorn = 75, regen = 28 },
    },
    {
        id = "b4", name = "灵巧腰带", slot = "belt", rarity = 3,
        icon = ICON .. "BTNDrum.blp", price = 840,
        stats = { hp = 280, agi = 12, spd = 15, crit = 8 },
    },
    {
        id = "b5", name = "秘法腰带", slot = "belt", rarity = 3,
        icon = CICON .. "BTNCommonRuneBelt.blp", price = 840,
        stats = { hp = 260, int = 12, cdr = 6, regen = 15, spellAmp = 15 },
    },
    {
        id = "o4", name = "坚韧之靴", slot = "boots", rarity = 3,
        icon = ICON .. "BTNGauntletsOfOgrePower.blp", price = 800,
        stats = { armor = 6, hp = 280, spd = 30, regen = 16 },
    },
    {
        id = "n5", name = "吸血魔坠", slot = "neck", rarity = 4,
        icon = CICON .. "BTNCommonHealthPotion.blp", price = 1600,
        stats = { hp = 420, leech = 10, dmg = 28, str = 12 },
    },
    {
        id = "n6", name = "暴风项圈", slot = "neck", rarity = 4,
        icon = ICON .. "BTNPipeOfInsight.blp", price = 1700,
        stats = { int = 20, hp = 260, spellCrit = 14, spellCritDmg = 40, spellAmp = 25 },
    },
    {
        id = "r5x", name = "巨石指环", slot = "ring", rarity = 3,
        icon = ICON .. "BTNRingVioletSpider.blp", price = 800,
        stats = { armor = 6, hp = 260, thorn = 40 },
    },
    {
        id = "r6x", name = "疾风之戒", slot = "ring", rarity = 4,
        icon = ICON .. "BTNRingLionHead.blp", price = 1700,
        stats = { agi = 18, crit = 14, critDmg = 30, spd = 15 },
    },

    -- ============ 附魔武器（普攻附加元素，参与元素反应；商店有售）============
    {
        id = "w11", name = "霜华冰刃", slot = "weapon", rarity = 3,
        icon = CICON .. "BTNCommonLongsword.blp", price = 950, shop = true,
        stats = { dmg = 26, agi = 10, crit = 8 }, enchant = "frost",
    },
    {
        id = "w12", name = "烈焰战刃", slot = "weapon", rarity = 3,
        icon = ICON .. "BTNOrbOfFire.blp", price = 950, shop = true,
        stats = { dmg = 28, str = 10, crit = 8 }, enchant = "fire",
    },
    {
        id = "w15", name = "潮汐战刃", slot = "weapon", rarity = 4,
        icon = ICON .. "BTNOrbOfVenom.blp", price = 1900,
        stats = { dmg = 48, hp = 320, regen = 22, crit = 10, int = 12 }, enchant = "water",
    },
    {
        id = "w16", name = "落雷刃", slot = "weapon", rarity = 4,
        icon = ICON .. "BTNOrbOfLightning.blp", price = 1900,
        stats = { dmg = 54, agi = 16, crit = 14, critDmg = 28 }, enchant = "thunder",
    },
    {
        id = "w17", name = "圣辉之刃", slot = "weapon", rarity = 4,
        icon = ICON .. "BTNHealing.blp", price = 1900,
        stats = { dmg = 45, int = 18, spellCrit = 14, spellCritDmg = 30, spellAmp = 22 }, enchant = "light",
    },

    -- ============ 顺劈系（AOE 流派：普攻溅射，掉落获取）============
    {
        id = "w9", name = "碎地劈刃", slot = "weapon", rarity = 4,
        icon = CICON .. "BTNCommonBattleAxe.blp", price = 1900, up = "w10",
        stats = { dmg = 54, str = 14, cleave = 35, leech = 6 },
    },
    {
        id = "w10", name = "崩山裂地斩", slot = "weapon", rarity = 5,
        icon = ICON .. "BTNOrbOfCorruption.blp", price = 3600,
        stats = { dmg = 100, str = 22, cleave = 55, crit = 18, critDmg = 35, leech = 12 },
    },

    -- ============ 分裂系（AOE 流派：远程普攻分裂，掉落获取）============
    {
        id = "w13", name = "疾风连弩", slot = "weapon", rarity = 4,
        icon = CICON .. "BTNCommonWarBow.blp", price = 1900, up = "w14",
        stats = { dmg = 48, agi = 16, crit = 12, split = 2 },
    },
    {
        id = "w14", name = "鹰神长弓", slot = "weapon", rarity = 5,
        icon = CICON .. "BTNCommonWarBow.blp", price = 3600,
        stats = { dmg = 92, agi = 24, crit = 22, critDmg = 40, split = 3, spellAmp = 20 },
    },

    -- ============ 测试装备（保留 rawcode 映射，已从正式商城下架）============
    {
        id = "tt1", name = "测试·冷却核心", slot = "ring", rarity = 1,
        icon = CICON .. "BTNCommonManaPotion.blp", price = 1,
        stats = { cdr = 50 },
    },
    {
        id = "tt2", name = "测试·吸血之刃", slot = "weapon", rarity = 1,
        icon = ICON .. "BTNArcaniteMelee.blp", price = 1,
        stats = { dmg = 10, leech = 50 },
    },

    -- ============ 斗神神装（近战英雄专属传说套，掉落获取）============
    {
        id = "w8", name = "斗神战刃", slot = "weapon", rarity = 5,
        icon = CICON .. "BTNCommonBattleAxe.blp", price = 3800,
        stats = { dmg = 125, str = 24, crit = 30, critDmg = 65, leech = 16, spellAmp = 20 }, enchant = "fire",
    },
    {
        id = "h7", name = "斗神战盔", slot = "head", rarity = 5,
        icon = CICON .. "BTNCommonIronHelm.blp", price = 3400,
        stats = { armor = 13, hp = 720, str = 20, crit = 16 },
    },
    {
        id = "o5", name = "斗神战靴", slot = "boots", rarity = 5,
        icon = CICON .. "BTNCommonLeatherBoots.blp", price = 3000,
        stats = { spd = 55, str = 14, agi = 18, crit = 14 },
    },
}

---@type table<string, table> id -> 装备配置 索引
ItemsConfig.itemById = {}
for i = 1, #ItemsConfig.items do
    ItemsConfig.itemById[ItemsConfig.items[i].id] = ItemsConfig.items[i]
end

-- 装备 -> 原生 War3 物品类型 ID（物编 xlsx 中 E001~E054）
-- 显式映射，避免以后插入/调整装备顺序导致已有物品 rawcode 漂移
ItemsConfig.itemTypeIds = {
    w1 = "E001",
    w2 = "E002",
    w3 = "E003",
    w4 = "E004",
    w5 = "E005",
    h1 = "E006",
    h2 = "E007",
    h3 = "E008",
    h4 = "E009",
    c1 = "E010",
    c2 = "E011",
    c3 = "E012",
    c4 = "E013",
    b1 = "E014",
    b2 = "E015",
    b3 = "E016",
    o1 = "E017",
    o2 = "E018",
    o3 = "E019",
    n1 = "E020",
    n2 = "E021",
    n3 = "E022",
    n4 = "E023",
    r1x = "E024",
    r2x = "E025",
    r3x = "E026",
    r4x = "E027",
    w6 = "E028",
    w7 = "E029",
    h5 = "E030",
    h6 = "E031",
    c5 = "E032",
    c6 = "E033",
    b4 = "E034",
    b5 = "E035",
    o4 = "E036",
    n5 = "E037",
    n6 = "E038",
    r5x = "E039",
    r6x = "E040",
    w11 = "E041",
    w12 = "E042",
    w15 = "E043",
    w16 = "E044",
    w17 = "E045",
    w9 = "E046",
    w10 = "E047",
    w13 = "E048",
    w14 = "E049",
    tt1 = "E050",
    tt2 = "E051",
    w8 = "E052",
    h7 = "E053",
    o5 = "E054",
}

-- 把物品类型 ID 回填到每件装备配置，供装备系统发放/识别原生物品
for i = 1, #ItemsConfig.items do
    local cfg = ItemsConfig.items[i]
    cfg.itemTypeId = ItemsConfig.itemTypeIds[cfg.id]
end

-- 原生装备栏与宠物养成配置
ItemsConfig.nativeSlots = 6
ItemsConfig.synthNeed = 3
ItemsConfig.collectionPageSize = 15

-- 吞噬丹：商城出售，纯虚拟计数不占用原生 6 格；渐进定价 3000 + 500×(已吞噬+已持有)
ItemsConfig.devourPill = {
    typeId = "E000",
    name = "吞噬丹",
    price = 3000,
    priceStep = 500,
    icon = [[ReplaceableTextures\CommandButtons\BTNOrbOfDarkness.blp]],
    desc = "不占装备栏（虚拟计数）；首颗 3000G，每购/吞噬 1 颗 +500G；在装备中心消耗 1 颗永久吞噬任意装备并保留其全部属性、暗金特效与套装共鸣。",
}

-- 4 组轻量化流派套装共鸣（英雄原生 6 格 + 吞噬图鉴合并计数，同名装备只计 1 件）
ItemsConfig.sets = {
    {
        id = "warlord",
        name = "斗神战意",
        color = "fb923c",
        items = { "w8", "h7", "o5" },
        bonuses = {
            [2] = { stats = { critDmg = 25, leech = 10 }, desc = "物理暴伤 +25% · 吸血 +10%" },
            [3] = { stats = { cleave = 25, dmg = 45, str = 15 }, desc = "顺劈 +25% · 攻击 +45 · 力量 +15" },
        },
    },
    {
        id = "arcane",
        name = "秘法共鸣",
        color = "38bdf8",
        items = { "w6", "h5", "c5", "b5" },
        bonuses = {
            [2] = { stats = { cdr = 10, spellCrit = 10 }, desc = "冷却缩减 +10% · 法术暴击 +10%" },
            [3] = { stats = { spellCritDmg = 45, spellAmp = 35, int = 24 }, desc = "法术暴伤 +45% · 技能增伤 +35% · 智力 +24" },
        },
    },
    {
        id = "bulwark",
        name = "铁壁守誓",
        color = "4ade80",
        items = { "c4", "c6", "h3", "r5x", "o4" },
        bonuses = {
            [2] = { stats = { armor = 8, hp = 500 }, desc = "护甲 +8 · 生命 +500" },
            [3] = { stats = { thorn = 90, regen = 35 }, desc = "反伤 +90 · 回复 +35/秒" },
        },
    },
    {
        id = "sunlit",
        name = "烈阳星辉",
        color = "ffd166",
        items = { "w5", "n4", "n3", "r4x" },
        bonuses = {
            [2] = { stats = { crit = 10, spellCrit = 10, cdr = 8 }, desc = "双暴 +10% · 冷却缩减 +8%" },
            [3] = { stats = { str = 20, agi = 20, int = 20, critDmg = 45, spellCritDmg = 45, spellAmp = 30 }, desc = "全属性 +20 · 双暴伤 +45% · 技能增伤 +30%" },
        },
    },
}

---@type table<string, table> setId -> setDef
ItemsConfig.setById = {}
---@type table<string, table> itemId -> setDef
ItemsConfig.setByItemId = {}
for i = 1, #ItemsConfig.sets do
    local s = ItemsConfig.sets[i]
    ItemsConfig.setById[s.id] = s
    for j = 1, #s.items do
        ItemsConfig.setByItemId[s.items[j]] = s
    end
end

-- 商城商品定位标签（便于玩家快速识别定位）
ItemsConfig.shopRoleTags = {
    w1 = "物理", w2 = "物理·暴击", w11 = "冰附魔", w12 = "火附魔",
    h1 = "防具", c1 = "防具", c5 = "法系·秘法套", b1 = "生命·力量",
    o1 = "移速·敏捷", n1 = "生命·智力", r1x = "护甲·续航",
}

-- 装备宠物 NPC
ItemsConfig.petNpc = {
    typeId = "npet",
    x = 560,
    y = -830,
}

-- 掉落规则：chance 触发概率；rolls 掉落次数；tiers 品阶权重 {品阶, 权重}
-- （概率判定使用整数形式 math.random(1,10000)，权重需为整数）
ItemsConfig.dropRules = {
    normal = { chance = 0.005, rolls = 1, tiers = { { 2, 65 }, { 3, 30 }, { 4, 5 } } },
    elite = { chance = 0.25, rolls = 1, tiers = { { 2, 35 }, { 3, 50 }, { 4, 15 } } },
    boss = { chance = 1.0, rolls = 1, tiers = { { 3, 20 }, { 4, 60 }, { 5, 20 } } },
    finalboss = { chance = 1.0, rolls = 2, tiers = { { 4, 50 }, { 5, 50 } } },
    enemyhero = { chance = 0.25, rolls = 1, tiers = { { 3, 60 }, { 4, 40 } } },
    challenge = { chance = 1.0, rolls = 2, tiers = { { 3, 30 }, { 4, 50 }, { 5, 20 } } },
    -- 传奇装备 Boss 阶位掉落（T2~T5：品阶权重逐档上移）
    challenge2 = { chance = 1.0, rolls = 2, tiers = { { 4, 55 }, { 5, 45 } } },
    challenge3 = { chance = 1.0, rolls = 3, tiers = { { 4, 45 }, { 5, 55 } } },
    challenge4 = { chance = 1.0, rolls = 3, tiers = { { 5, 75 }, { 6, 25 } } },
    challenge5 = { chance = 1.0, rolls = 4, tiers = { { 5, 60 }, { 6, 40 } } },
}

-- 按品阶取装备的候选池（掉落/合成 roll 到品阶后随机抽取该阶装备）
---@param rarity integer
---@param preferSlot string|nil 可选部位类别（定向合成时优先匹配同类别）
---@return table[]
function ItemsConfig.getItemsByRarity(rarity, preferSlot)
    -- 暗金（6）没有独立目录：从传说池中抽取并绑定暗金特效（掉落/合成侧处理）
    if rarity == 6 then
        rarity = 5
    end
    local all = {}
    local matched = {}
    for i = 1, #ItemsConfig.items do
        local cfg = ItemsConfig.items[i]
        -- 排除 1G 测试装备，防止掉落/合成池污染
        if cfg.rarity == rarity and cfg.id ~= "tt1" and cfg.id ~= "tt2" then
            all[#all + 1] = cfg
            if preferSlot ~= nil and cfg.slot == preferSlot then
                matched[#matched + 1] = cfg
            end
        end
    end
    if preferSlot ~= nil and #matched > 0 then
        return matched
    end
    return all
end

return ItemsConfig
