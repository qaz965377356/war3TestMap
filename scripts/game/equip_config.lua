---装备系统配置：部位、品阶、装备目录、掉落规则与合成链
---装备为纯 Lua 数据（不占用原生物品栏，也无需新增物编），通过装备面板穿戴到对应部位
---所有图标均取自 War3 1.27a 原生 BLP，已与标准物品表逐一核对存在

---@class GameEquipConfig
local EquipConfig = {}

-- 装备部位定义（装备面板穿戴槽位顺序）
EquipConfig.slots = { "weapon", "head", "chest", "belt", "boots", "neck", "ring1", "ring2" }

-- 部位中文名（键为穿戴槽位或装备类别；ring1/ring2 共用 ring 类装备）
EquipConfig.slotNames = {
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

-- 品阶定义：颜色（War3 颜色码）与名称
EquipConfig.rarities = {
    [1] = { name = "普通", color = "bbbbbb" },
    [2] = { name = "优秀", color = "66ff66" },
    [3] = { name = "精良", color = "4fa8ff" },
    [4] = { name = "史诗", color = "bb66ff" },
    [5] = { name = "传说", color = "ffaa00" },
}

-- 背包容量（面板 2 行 × 10 格）
EquipConfig.bagSize = 20
-- 出售返还金币比例
EquipConfig.sellRatio = 0.4
-- 基础暴击倍率（百分比，物理/法术共用，装备 critDmg/spellCritDmg 为加值）
EquipConfig.baseCritDamage = 180
-- 护甲加成上限（由 AId1..AId8 原生物品护甲技能组合实现）
EquipConfig.maxArmorBonus = 30
-- 移速上限（War3 引擎上限）
EquipConfig.maxMoveSpeed = 522
-- 冷却缩减上限（直接改写 Q/W/E/R 技能冷却数据）
EquipConfig.maxCooldownReduction = 50
-- 顺劈溅射半径（以受击目标为中心）
EquipConfig.cleaveRadius = 260
-- 分裂箭参数：split 每点分裂一支箭，每支为落地伤害 × splitRatio，向目标周围 splitRadius 内最近敌人射出
EquipConfig.splitRatio = 0.55
EquipConfig.splitRadius = 320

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

EquipConfig.items = {
    -- ============ 武器 ============
    {
        id = "w1", name = "铁剑", slot = "weapon", rarity = 1,
        icon = ICON .. "BTNDaggerOfEscape.blp", price = 150, shop = true, up = "w2",
        stats = { dmg = 6 },
    },
    {
        id = "w2", name = "精钢战剑", slot = "weapon", rarity = 2,
        icon = ICON .. "BTNClawsOfAttack.blp", price = 420, shop = true, up = "w3",
        stats = { dmg = 14, crit = 8 },
    },
    {
        id = "w3", name = "血饮魔剑", slot = "weapon", rarity = 3,
        icon = ICON .. "BTNArcaniteMelee.blp", price = 950, up = "w4",
        stats = { dmg = 26, leech = 10 },
    },
    {
        id = "w4", name = "屠龙巨刃", slot = "weapon", rarity = 4,
        icon = ICON .. "BTNThoriumMelee.blp", price = 1900,
        stats = { dmg = 45, crit = 15, critDmg = 30 }, enchant = "fire",
    },
    {
        id = "w5", name = "烈阳神剑", slot = "weapon", rarity = 5,
        icon = ICON .. "BTNSpiritWalkerAdeptTraining.blp", price = 3600,
        stats = { dmg = 80, crit = 25, critDmg = 50, str = 8, leech = 12 }, enchant = "fire",
    },

    -- ============ 头盔 ============
    {
        id = "h1", name = "皮革兜帽", slot = "head", rarity = 1,
        icon = ICON .. "BTNHoodOfCunning.blp", price = 130, shop = true, up = "h2",
        stats = { armor = 2, hp = 60 },
    },
    {
        id = "h2", name = "精铁头盔", slot = "head", rarity = 2,
        icon = ICON .. "BTNGrimWard.blp", price = 340, up = "h3",
        stats = { armor = 4, hp = 140 },
    },
    {
        id = "h3", name = "英勇面甲", slot = "head", rarity = 3,
        icon = ICON .. "BTNHelmOfValor.blp", price = 780, up = "h4",
        stats = { armor = 6, hp = 220, str = 4 },
    },
    {
        id = "h4", name = "亡君王冠", slot = "head", rarity = 4,
        icon = ICON .. "BTNHelmutPurple.blp", price = 1700,
        stats = { armor = 8, hp = 340, str = 6, crit = 10 },
    },

    -- ============ 胸甲 ============
    {
        id = "c1", name = "粗布长袍", slot = "chest", rarity = 1,
        icon = ICON .. "BTNCloak.blp", price = 130, shop = true, up = "c2",
        stats = { armor = 2, hp = 90 },
    },
    {
        id = "c2", name = "精制锁甲", slot = "chest", rarity = 2,
        icon = ICON .. "BTNThoriumArmor.blp", price = 350, up = "c3",
        stats = { armor = 5, hp = 170 },
    },
    {
        id = "c3", name = "圣殿铠甲", slot = "chest", rarity = 3,
        icon = ICON .. "BTNHumanArmorUpThree.blp", price = 820, up = "c4",
        stats = { armor = 8, hp = 300, agi = 4 },
    },
    {
        id = "c4", name = "永恒守誓铠甲", slot = "chest", rarity = 5,
        icon = ICON .. "BTNArcaniteArmor.blp", price = 3200,
        stats = { armor = 12, hp = 650, regen = 8, thorn = 18, cdr = 8 },
    },

    -- ============ 腰带 ============
    {
        id = "b1", name = "粗布腰带", slot = "belt", rarity = 1,
        icon = ICON .. "BTNBelt.blp", price = 120, shop = true, up = "b2",
        stats = { hp = 70, str = 2 },
    },
    {
        id = "b2", name = "巨人力量腰带", slot = "belt", rarity = 2,
        icon = ICON .. "BTNRunedBracers.blp", price = 400, up = "b3",
        stats = { hp = 160, str = 5 },
    },
    {
        id = "b3", name = "龙脊腰带", slot = "belt", rarity = 3,
        icon = ICON .. "BTNBoneChimes.blp", price = 880,
        stats = { hp = 280, str = 8, regen = 4, cdr = 6 },
    },

    -- ============ 靴子 ============
    {
        id = "o1", name = "轻皮靴", slot = "boots", rarity = 1,
        icon = ICON .. "BTNSlippersOfAgility.blp", price = 120, shop = true, up = "o2",
        stats = { spd = 15, agi = 2 },
    },
    {
        id = "o2", name = "疾行战靴", slot = "boots", rarity = 2,
        icon = ICON .. "BTNBootsOfSpeed.blp", price = 350, up = "o3",
        stats = { spd = 30, agi = 4 },
    },
    {
        id = "o3", name = "奎尔萨拉斯之靴", slot = "boots", rarity = 3,
        icon = ICON .. "BTNBoots.blp", price = 820,
        stats = { spd = 45, agi = 7, crit = 6, cdr = 8 },
    },

    -- ============ 项链 ============
    {
        id = "n1", name = "兽骨项链", slot = "neck", rarity = 1,
        icon = ICON .. "BTNAmulet.blp", price = 140, shop = true, up = "n2",
        stats = { hp = 60, int = 2 },
    },
    {
        id = "n2", name = "生命护符", slot = "neck", rarity = 2,
        icon = ICON .. "BTNPeriapt.blp", price = 380, up = "n3",
        stats = { hp = 150, regen = 3 },
    },
    {
        id = "n3", name = "星辰护符", slot = "neck", rarity = 3,
        icon = ICON .. "BTNNecklace.blp", price = 840, up = "n4",
        stats = { int = 6, hp = 140, regen = 4, spellCrit = 8 },
    },
    {
        id = "n4", name = "烈阳圣契", slot = "neck", rarity = 5,
        icon = ICON .. "BTNPeriapt1.blp", price = 3000,
        stats = { int = 10, hp = 320, spellCrit = 15, spellCritDmg = 50, cdr = 10 },
    },

    -- ============ 戒指 ============
    {
        id = "r1x", name = "守护指环", slot = "ring", rarity = 1,
        icon = ICON .. "BTNRingGreen.blp", price = 150, shop = true, up = "r2x",
        stats = { armor = 2, regen = 2 },
    },
    {
        id = "r2x", name = "恢复指环", slot = "ring", rarity = 2,
        icon = ICON .. "BTNRingSkull.blp", price = 400, up = "r3x",
        stats = { armor = 3, regen = 5, hp = 90 },
    },
    {
        id = "r3x", name = "暴君之戒", slot = "ring", rarity = 3,
        icon = ICON .. "BTNRingJadeFalcon.blp", price = 860, up = "r4x",
        stats = { spellCrit = 10, spellCritDmg = 20 },
    },
    {
        id = "r4x", name = "星辰之戒", slot = "ring", rarity = 4,
        icon = ICON .. "BTNGoldRing.blp", price = 1750,
        stats = { crit = 16, critDmg = 40, agi = 5, spellCrit = 8, cdr = 8 },
    },

    -- ============ 扩展装备（掉落为主，丰富流派选择）============
    {
        id = "w6", name = "秘法权杖", slot = "weapon", rarity = 4,
        icon = ICON .. "BTNScepterOfMastery.blp", price = 1900,
        stats = { dmg = 30, int = 8, spellCrit = 12, spellCritDmg = 30 },
    },
    {
        id = "w7", name = "巨神重锤", slot = "weapon", rarity = 4,
        icon = ICON .. "BTNHammer.blp", price = 1800,
        stats = { dmg = 38, str = 6, hp = 150, crit = 8 },
    },
    {
        id = "h5", name = "秘法之冠", slot = "head", rarity = 4,
        icon = ICON .. "BTNBansheeAdept.blp", price = 1600,
        stats = { armor = 5, int = 8, hp = 180, spellCrit = 10 },
    },
    {
        id = "h6", name = "狂战面甲", slot = "head", rarity = 4,
        icon = ICON .. "BTNMaskOfDeath.blp", price = 1600,
        stats = { armor = 6, str = 5, hp = 160, crit = 12 },
    },
    {
        id = "c5", name = "秘法长袍", slot = "chest", rarity = 3,
        icon = ICON .. "BTNRobeOfTheMagi.blp", price = 780, shop = true,
        stats = { armor = 4, int = 6, hp = 220, spellCrit = 6 },
    },
    {
        id = "c6", name = "龙鳞战甲", slot = "chest", rarity = 4,
        icon = ICON .. "BTNArmorGolem.blp", price = 1800,
        stats = { armor = 10, hp = 380, thorn = 14, regen = 5 },
    },
    {
        id = "b4", name = "灵巧腰带", slot = "belt", rarity = 3,
        icon = ICON .. "BTNDrum.blp", price = 840,
        stats = { hp = 180, agi = 6, spd = 10, crit = 6 },
    },
    {
        id = "b5", name = "秘法腰带", slot = "belt", rarity = 3,
        icon = ICON .. "BTNManaStone.blp", price = 840,
        stats = { hp = 160, int = 6, cdr = 6, regen = 3 },
    },
    {
        id = "o4", name = "坚韧之靴", slot = "boots", rarity = 3,
        icon = ICON .. "BTNGauntletsOfOgrePower.blp", price = 800,
        stats = { armor = 4, hp = 160, spd = 25, regen = 3 },
    },
    {
        id = "n5", name = "吸血魔坠", slot = "neck", rarity = 4,
        icon = ICON .. "BTNPotionOfVampirism.blp", price = 1600,
        stats = { hp = 200, leech = 8, dmg = 12 },
    },
    {
        id = "n6", name = "暴风项圈", slot = "neck", rarity = 4,
        icon = ICON .. "BTNPipeOfInsight.blp", price = 1700,
        stats = { int = 8, spellCrit = 10, spellCritDmg = 30 },
    },
    {
        id = "r5x", name = "巨石指环", slot = "ring", rarity = 3,
        icon = ICON .. "BTNRingVioletSpider.blp", price = 800,
        stats = { armor = 4, hp = 120, thorn = 8 },
    },
    {
        id = "r6x", name = "疾风之戒", slot = "ring", rarity = 4,
        icon = ICON .. "BTNRingLionHead.blp", price = 1700,
        stats = { agi = 8, crit = 12, critDmg = 20, spd = 10 },
    },

    -- ============ 附魔武器（普攻附加元素，参与元素反应；商店有售）============
    {
        id = "w11", name = "霜华冰刃", slot = "weapon", rarity = 3,
        icon = ICON .. "BTNOrbOfFrost.blp", price = 950, shop = true,
        stats = { dmg = 16, agi = 5, crit = 6 }, enchant = "frost",
    },
    {
        id = "w12", name = "烈焰战刃", slot = "weapon", rarity = 3,
        icon = ICON .. "BTNOrbOfFire.blp", price = 950, shop = true,
        stats = { dmg = 18, str = 4, crit = 6 }, enchant = "fire",
    },
    {
        id = "w15", name = "潮汐战刃", slot = "weapon", rarity = 4,
        icon = ICON .. "BTNOrbOfVenom.blp", price = 1900,
        stats = { dmg = 32, hp = 150, regen = 4, crit = 8 }, enchant = "water",
    },
    {
        id = "w16", name = "落雷刃", slot = "weapon", rarity = 4,
        icon = ICON .. "BTNOrbOfLightning.blp", price = 1900,
        stats = { dmg = 36, agi = 6, crit = 12, critDmg = 20 }, enchant = "thunder",
    },
    {
        id = "w17", name = "圣辉之刃", slot = "weapon", rarity = 4,
        icon = ICON .. "BTNHealing.blp", price = 1900,
        stats = { dmg = 30, int = 8, spellCrit = 10 }, enchant = "light",
    },

    -- ============ 顺劈系（AOE 流派：普攻溅射，掉落获取）============
    {
        id = "w9", name = "碎地劈刃", slot = "weapon", rarity = 4,
        icon = ICON .. "BTNOrbOfChaos.blp", price = 1900, up = "w10",
        stats = { dmg = 36, str = 5, cleave = 30, leech = 5 },
    },
    {
        id = "w10", name = "崩山裂地斩", slot = "weapon", rarity = 5,
        icon = ICON .. "BTNOrbOfCorruption.blp", price = 3600,
        stats = { dmg = 70, str = 8, cleave = 50, crit = 15, critDmg = 25, leech = 10 },
    },

    -- ============ 分裂系（AOE 流派：远程普攻分裂，掉落获取）============
    {
        id = "w13", name = "疾风连弩", slot = "weapon", rarity = 4,
        icon = ICON .. "BTNHumanMissileUpThree.blp", price = 1900, up = "w14",
        stats = { dmg = 32, agi = 6, crit = 10, split = 2 },
    },
    {
        id = "w14", name = "鹰神长弓", slot = "weapon", rarity = 5,
        icon = ICON .. "BTNEnvenomedSpear.blp", price = 3600,
        stats = { dmg = 60, agi = 10, crit = 20, critDmg = 30, split = 3 },
    },

    -- ============ 测试装备（1 金价，验证用；平衡后可整段移除）============
    {
        id = "tt1", name = "测试·冷却核心", slot = "ring", rarity = 1,
        icon = ICON .. "BTNManaStone.blp", price = 1, shop = true,
        stats = { cdr = 50 },
    },
    {
        id = "tt2", name = "测试·吸血之刃", slot = "weapon", rarity = 1,
        icon = ICON .. "BTNArcaniteMelee.blp", price = 1, shop = true,
        stats = { dmg = 10, leech = 50 },
    },

    -- ============ 斗神神装（近战英雄专属传说套，掉落获取）============
    {
        id = "w8", name = "斗神战刃", slot = "weapon", rarity = 5,
        icon = ICON .. "BTNThoriumMelee.blp", price = 3800,
        stats = { dmg = 85, str = 10, crit = 30, critDmg = 60, leech = 15 }, enchant = "fire",
    },
    {
        id = "h7", name = "斗神战盔", slot = "head", rarity = 5,
        icon = ICON .. "BTNAdvancedUnholyStrength.blp", price = 3400,
        stats = { armor = 10, hp = 400, str = 8, crit = 15 },
    },
    {
        id = "o5", name = "斗神战靴", slot = "boots", rarity = 5,
        icon = ICON .. "BTNBootsOfSpeed.blp", price = 3000,
        stats = { spd = 50, str = 6, agi = 8, crit = 10 },
    },
}

---@type table<string, table> id -> 装备配置 索引
EquipConfig.itemById = {}
for i = 1, #EquipConfig.items do
    EquipConfig.itemById[EquipConfig.items[i].id] = EquipConfig.items[i]
end

-- 掉落规则：chance 触发概率；rolls 掉落次数；tiers 品阶权重 {品阶, 权重}
-- （概率判定使用整数形式 math.random(1,10000)，权重需为整数）
EquipConfig.dropRules = {
    normal = { chance = 0.005, rolls = 1, tiers = { { 2, 65 }, { 3, 30 }, { 4, 5 } } },
    elite = { chance = 0.25, rolls = 1, tiers = { { 2, 35 }, { 3, 50 }, { 4, 15 } } },
    boss = { chance = 1.0, rolls = 1, tiers = { { 3, 20 }, { 4, 60 }, { 5, 20 } } },
    finalboss = { chance = 1.0, rolls = 2, tiers = { { 4, 50 }, { 5, 50 } } },
    enemyhero = { chance = 0.25, rolls = 1, tiers = { { 3, 60 }, { 4, 40 } } },
    challenge = { chance = 1.0, rolls = 2, tiers = { { 3, 30 }, { 4, 50 }, { 5, 20 } } },
}

-- 按品阶取装备的候选池（掉落 roll 到品阶后随机抽取该阶装备）
---@param rarity integer
---@return table[]
function EquipConfig.getItemsByRarity(rarity)
    local list = {}
    for i = 1, #EquipConfig.items do
        if EquipConfig.items[i].rarity == rarity then
            list[#list + 1] = EquipConfig.items[i]
        end
    end
    return list
end

return EquipConfig
