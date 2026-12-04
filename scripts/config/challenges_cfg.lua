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

-- 传奇装备 Boss 阶位（T1~T5；击败 Tn 解锁 Tn+1，掉落与强度随阶位提升）
ChallengesCfg.gearTiers = {
    [1] = { name = "T1", hpMult = 1.0, dmgMult = 1.0, drops = 2, dropKind = "challenge" },
    [2] = { name = "T2", hpMult = 1.6, dmgMult = 1.2, drops = 2, dropKind = "challenge2" },
    [3] = { name = "T3", hpMult = 2.5, dmgMult = 1.45, drops = 3, dropKind = "challenge3" },
    [4] = { name = "T4", hpMult = 3.8, dmgMult = 1.75, drops = 3, dropKind = "challenge4" },
    [5] = { name = "T5", hpMult = 5.5, dmgMult = 2.1, drops = 4, dropKind = "challenge5" },
}

-- 元素试炼碑：限时达成指定元素反应次数（对训练场区域内的敌人），奖励全员天赋三选一
ChallengesCfg.trial = {
    name = "元素试炼碑",
    wave = 3,          -- 解锁波次
    cost = 0,          -- 免费入场
    cooldown = 90,     -- 冷却（秒）
    window = 30,       -- 试炼时限（秒）
    need = 15,         -- 目标反应次数
    radius = 600,      -- 计数区域半径
    x = -1230,         -- 试炼碑位置（训练场）
    y = -330,
    -- typeId 为物编单位（可选：物编就绪后自动显示实体碑，未就绪时以元素法阵特效代替）
    typeId = "n0st",
}

-- 秘境哥布林：25 秒内击杀运宝哥布林，获得海量金币与洗炼石；超时则卷款逃逸
ChallengesCfg.goblin = {
    name = "贪婪秘境·哥布林",
    wave = 4,
    cost = 300,
    cooldown = 90,
    window = 25,       -- 输出考核时限（秒）
    x = -1230,
    y = -330,
    baseGold = 500,    -- 击杀奖励基础金币
    goldPerWave = 100,
    stones = 2,        -- 击杀奖励洗炼石
    -- typeId 为物编单位（未就绪时回退 uabo 模型缩放）
    typeId = "n0gb",
}

return ChallengesCfg
