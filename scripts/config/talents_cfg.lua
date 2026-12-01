---肉鸽天赋配置：天赋池、品质分层与刷新费用（纯数据，支持热重载）
---kind = hero（英雄属性）| army（军团加成）| enemy（敌方减益）
---hero.stats 的键与属性聚合字段一致；enemy.factor 为乘法系数

local TalentsCfg = {}

-- 天赋池（16 项）
TalentsCfg.pool = {
    -- ===== 强化英雄 =====
    { id = "t_str",      kind = "hero",  name = "力量祝福",   desc = "英雄力量 +6",           icon = "ReplaceableTextures\\CommandButtons\\BTNTome.blp",                    stats = { str = 6 } },
    { id = "t_agi",      kind = "hero",  name = "敏捷祝福",   desc = "英雄敏捷 +6",           icon = "ReplaceableTextures\\CommandButtons\\BTNSlippersOfAgility.blp",        stats = { agi = 6 } },
    { id = "t_int",      kind = "hero",  name = "智慧祝福",   desc = "英雄智力 +6",           icon = "ReplaceableTextures\\CommandButtons\\BTNMantleOfIntelligence.blp",     stats = { int = 6 } },
    { id = "t_hp",       kind = "hero",  name = "血脉觉醒",   desc = "英雄最大生命 +300",     icon = "ReplaceableTextures\\CommandButtons\\BTNPeriapt.blp",                  stats = { hp = 300 } },
    { id = "t_dmg",      kind = "hero",  name = "利刃精通",   desc = "英雄基础攻击 +12",      icon = "ReplaceableTextures\\CommandButtons\\BTNClawsOfAttack.blp",            stats = { dmg = 12 } },
    { id = "t_crit",     kind = "hero",  name = "猎手本能",   desc = "英雄物理暴击 +8%",      icon = "ReplaceableTextures\\CommandButtons\\BTNGrimWard.blp",                 stats = { crit = 8 } },
    { id = "t_spell",    kind = "hero",  name = "秘法共鸣",   desc = "英雄法术暴击 +8%",      icon = "ReplaceableTextures\\CommandButtons\\BTNStarWand.blp",                 stats = { spellCrit = 8 } },
    { id = "t_leech",    kind = "hero",  name = "嗜血渴望",   desc = "英雄吸血 +6%",          icon = "ReplaceableTextures\\CommandButtons\\BTNPotionOfVampirism.blp",        stats = { leech = 6 } },
    { id = "t_regen",    kind = "hero",  name = "生命涌泉",   desc = "英雄回复 +6/秒",        icon = "ReplaceableTextures\\CommandButtons\\BTNHealingWard.blp",              stats = { regen = 6 } },
    { id = "t_cdr",      kind = "hero",  name = "时之沙漏",   desc = "英雄冷却缩减 +4%",      icon = "ReplaceableTextures\\CommandButtons\\BTNPendantOfEnergy.blp",          stats = { cdr = 4 } },
    { id = "t_thorn",    kind = "hero",  name = "荆棘护体",   desc = "英雄反伤 +12",          icon = "ReplaceableTextures\\CommandButtons\\BTNSpellShieldAmulet.blp",        stats = { thorn = 12 } },
    -- ===== 强化军团 =====
    { id = "a_atk",      kind = "army",  name = "军团磨刀",   desc = "AI 部队攻击 +5",        icon = "ReplaceableTextures\\CommandButtons\\BTNGlove.blp",                    army = { key = "atk", value = 5 } },
    { id = "a_hp",       kind = "army",  name = "军团血祭",   desc = "AI 部队生命 +120",      icon = "ReplaceableTextures\\CommandButtons\\BTNHealthStone.blp",              army = { key = "hp", value = 120 } },
    { id = "a_armor",    kind = "army",  name = "军团铁壁",   desc = "AI 部队护甲 +1",        icon = "ReplaceableTextures\\CommandButtons\\BTNMedalionOfCourage.blp",        army = { key = "armor", value = 1 } },
    -- ===== 削弱敌人 =====
    { id = "e_dmg",      kind = "enemy", name = "恐惧侵蚀",   desc = "全体敌方攻击 -8%",      icon = "ReplaceableTextures\\CommandButtons\\BTNOrbOfDarkness.blp",            enemy = { key = "dmgMult", factor = 0.92 } },
    { id = "e_hp",       kind = "enemy", name = "枯萎诅咒",   desc = "全体敌方生命 -8%",      icon = "ReplaceableTextures\\CommandButtons\\BTNOrbOfFrost.blp",               enemy = { key = "hpMult", factor = 0.92 } },
}

---@type table<string, table> id -> 天赋 索引
TalentsCfg.poolById = {}
for i = 1, #TalentsCfg.pool do
    TalentsCfg.poolById[TalentsCfg.pool[i].id] = TalentsCfg.pool[i]
end

-- 敌方减益乘区下限
TalentsCfg.minEnemyMult = 0.5

-- 卡牌品质：数值倍率与展示颜色（普卡默认；紫卡 15% 概率；金卡由击杀 BOSS 授予）
TalentsCfg.quality = {
    normal = { name = "普卡", color = "cccccc", mult = 1.0 },
    purple = { name = "紫卡", color = "bb66ff", mult = 1.8 },
    gold   = { name = "金卡", color = "ffaa00", mult = 2.6 },
}

-- 紫卡随机概率（%）
TalentsCfg.purpleChance = 15

-- 三选一刷新（换一换）价格（金币）
TalentsCfg.rerollCost = 200

-- 待选队列上限（同帧多触发全部入队，防止吞卡；正常对局不会触顶）
TalentsCfg.maxQueue = 8

return TalentsCfg
