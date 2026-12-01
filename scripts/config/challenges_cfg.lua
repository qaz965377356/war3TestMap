---挑战配置：训练场挑战令、降临特效与场地坐标（纯数据，支持热重载）
---item: 物编挑战令物品（物品 goldcost 与 cost 一致，由商店扣费）
---wave: 解锁波次；cost: 退款用金额；cooldown: 冷却秒数

local ChallengesCfg = {}

-- 魔法宝库商店（nmgv 底 + 物编原生商店能力 Aneu/Asid）
ChallengesCfg.hall = {
    typeId = "n001",
    x = -800,
    y = -480,
}

-- 训练场首领降临点（宝库西侧空地）
ChallengesCfg.spawnX = -1230
ChallengesCfg.spawnY = -330

-- 挑战类型（顺序数组，保证遍历确定性）
ChallengesCfg.challenges = {
    gold = {
        name = "黄金挑战", item = "I000", cost = 300, wave = 2, cooldown = 45,
        desc = "召唤黄金首领，击杀获大额金币",
        icon = [[ReplaceableTextures\CommandButtons\BTNChestOfGold.blp]],
    },
    xp = {
        name = "经验挑战", item = "I001", cost = 400, wave = 2, cooldown = 45,
        desc = "召唤高等级首领，击杀获海量经验",
        icon = [[ReplaceableTextures\CommandButtons\BTNTomeBrown.blp]],
    },
    gear = {
        name = "装备挑战", item = "I002", cost = 800, wave = 4, cooldown = 60,
        desc = "召唤装备首领，必掉两件高品质装备",
        icon = [[ReplaceableTextures\CommandButtons\BTNThoriumArmor.blp]],
    },
    talent = {
        name = "天赋挑战", item = "I003", cost = 1500, wave = 6, cooldown = 90,
        desc = "召唤天赋首领，击杀全员金卡三选一",
        icon = [[ReplaceableTextures\CommandButtons\BTNTomeOfRetraining.blp]],
    },
}

-- 顺序键列表（供 ipairs 遍历，防异步）
ChallengesCfg.order = { "gold", "xp", "gear", "talent" }

-- 各类挑战降临特效
ChallengesCfg.vfxByKind = {
    gold = [[Abilities\Spells\Other\Levelup\Levelupcaster.mdl]],
    xp = [[Abilities\Spells\Human\Resurrect\ResurrectCaster.mdx]],
    gear = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]],
    talent = [[Abilities\Spells\NightElf\Starfall\StarfallTarget.mdx]],
}

ChallengesCfg.vfxSummon = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]]

return ChallengesCfg
