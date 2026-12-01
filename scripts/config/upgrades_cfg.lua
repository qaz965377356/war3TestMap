---升级与强化配置：指令消费价格梯度、军团强化（纯数据，支持热重载）

local UpgradesCfg = {}

-- 指令消费与平衡配置
UpgradesCfg.costs = {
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

-- 军团强化：玩家花钱强化 AI 队友部队与 AI 英雄（全队共享等级）
-- cost = base + step × level；per = 每级加值；max = 等级上限
UpgradesCfg.armyUpgrades = {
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

return UpgradesCfg
