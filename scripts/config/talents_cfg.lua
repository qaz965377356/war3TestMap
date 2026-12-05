---肉鸽天赋配置：天赋池、品质分层与刷新费用（纯数据，支持热重载）
---kind = hero（英雄属性）| army（军团加成）| enemy（敌方减益）
---hero.stats 的键与属性聚合字段一致；enemy.factor 为乘法系数

local TalentsCfg = {}

-- 天赋池（16 项）
TalentsCfg.pool = {
    -- ===== 强化英雄 =====
    { id = "t_str",      kind = "hero",  name = "力量祝福",   desc = "英雄力量 +5",           icon = "ReplaceableTextures\\CommandButtons\\BTNTome.blp",                    stats = { str = 5 } },
    { id = "t_agi",      kind = "hero",  name = "敏捷祝福",   desc = "英雄敏捷 +5",           icon = "ReplaceableTextures\\CommandButtons\\BTNSlippersOfAgility.blp",        stats = { agi = 5 } },
    { id = "t_int",      kind = "hero",  name = "智慧祝福",   desc = "英雄智力 +5",           icon = "ReplaceableTextures\\CommandButtons\\BTNMantleOfIntelligence.blp",     stats = { int = 5 } },
    { id = "t_hp",       kind = "hero",  name = "血脉觉醒",   desc = "英雄最大生命 +260",     icon = "ReplaceableTextures\\CommandButtons\\BTNPeriapt.blp",                  stats = { hp = 260 } },
    { id = "t_dmg",      kind = "hero",  name = "利刃精通",   desc = "英雄基础攻击 +14",      icon = "ReplaceableTextures\\CommandButtons\\BTNClawsOfAttack.blp",            stats = { dmg = 14 } },
    { id = "t_crit",     kind = "hero",  name = "猎手本能",   desc = "英雄物理暴击 +6%",      icon = "ReplaceableTextures\\CommandButtons\\BTNGrimWard.blp",                 stats = { crit = 6 } },
    { id = "t_spell",    kind = "hero",  name = "秘法共鸣",   desc = "英雄法术暴击 +6%",      icon = "ReplaceableTextures\\CommandButtons\\BTNStarWand.blp",                 stats = { spellCrit = 6 } },
    { id = "t_spell_amp", kind = "hero", name = "奥能增幅",   desc = "英雄技能增伤 +12%",     icon = "ReplaceableTextures\\CommandButtons\\BTNStarWand.blp",                 stats = { spellAmp = 12 } },
    { id = "t_leech",    kind = "hero",  name = "嗜血渴望",   desc = "英雄吸血 +4%",          icon = "ReplaceableTextures\\CommandButtons\\BTNPotionOfVampirism.blp",        stats = { leech = 4 } },
    { id = "t_regen",    kind = "hero",  name = "生命涌泉",   desc = "英雄回复 +18/秒",       icon = "ReplaceableTextures\\CommandButtons\\BTNHealingWard.blp",              stats = { regen = 18 } },
    { id = "t_cdr",      kind = "hero",  name = "时之沙漏",   desc = "英雄冷却缩减 +4%",      icon = "ReplaceableTextures\\CommandButtons\\BTNPendantOfEnergy.blp",          stats = { cdr = 4 } },
    { id = "t_thorn",    kind = "hero",  name = "荆棘护体",   desc = "英雄反伤 +45",          icon = "ReplaceableTextures\\CommandButtons\\BTNSpellShieldAmulet.blp",        stats = { thorn = 45 } },
    -- ===== 强化军团 =====
    { id = "a_atk",      kind = "army",  name = "军团磨刀",   desc = "AI 部队攻击 +6",        icon = "ReplaceableTextures\\CommandButtons\\BTNGlove.blp",                    army = { key = "atk", value = 6 } },
    { id = "a_hp",       kind = "army",  name = "军团血祭",   desc = "AI 部队生命 +160",      icon = "ReplaceableTextures\\CommandButtons\\BTNHealthStone.blp",              army = { key = "hp", value = 160 } },
    { id = "a_armor",    kind = "army",  name = "军团铁壁",   desc = "AI 部队护甲 +1",        icon = "ReplaceableTextures\\CommandButtons\\BTNMedalionOfCourage.blp",        army = { key = "armor", value = 1 } },
    -- ===== 削弱敌人 =====
    { id = "e_dmg",      kind = "enemy", name = "恐惧侵蚀",   desc = "全体敌方攻击 -5%",      icon = "ReplaceableTextures\\CommandButtons\\BTNOrbOfDarkness.blp",            enemy = { key = "dmgMult", factor = 0.95 } },
    { id = "e_hp",       kind = "enemy", name = "枯萎诅咒",   desc = "全体敌方生命 -5%",      icon = "ReplaceableTextures\\CommandButtons\\BTNOrbOfFrost.blp",               enemy = { key = "hpMult", factor = 0.95 } },
}

---@type table<string, table> id -> 天赋 索引
TalentsCfg.poolById = {}
for i = 1, #TalentsCfg.pool do
    TalentsCfg.poolById[TalentsCfg.pool[i].id] = TalentsCfg.pool[i]
end

-- 英雄专属金卡天赋池（仅对应英雄抽取金卡时出现，不加入通用 pool）
TalentsCfg.heroExclusive = {
    H000 = {
        {
            id = "ex_solar_flare", heroId = "H000", kind = "hero_exclusive", flag = "solar_flare",
            name = "专属 · 日冕耀斑",
            desc = "烈阳星术师专属：法术暴击 +12%，法术暴伤 +35%",
            icon = "ReplaceableTextures\\CommandButtons\\BTNBloodMage2.blp",
            stats = { spellCrit = 12, spellCritDmg = 35 },
        },
        {
            id = "ex_solar_core", heroId = "H000", kind = "hero_exclusive", flag = "solar_core",
            name = "专属 · 恒星秘核",
            desc = "烈阳星术师专属：智力 +14，冷却缩减 +8%",
            icon = "ReplaceableTextures\\PassiveButtons\\PASBTNIncinerate.blp",
            stats = { int = 14, cdr = 8 },
        },
    },
    H001 = {
        {
            id = "ex_wl_fury", heroId = "H001", kind = "hero_exclusive", flag = "warlord_full_q_crit",
            name = "专属 · 断岳极意",
            desc = "斗神专属：Q 满蓄力必触发高额暴击，物理暴伤 +35%，攻击 +20",
            icon = "warlord\\icons\\BTNWarlordBloodStance.blp",
            stats = { dmg = 20, critDmg = 35 },
        },
        {
            id = "ex_wl_blood", heroId = "H001", kind = "hero_exclusive", flag = "warlord_blood_double",
            name = "专属 · 狂血魔铠",
            desc = "斗神专属：破军血铠击杀回血翻倍，力量 +14，生命 +450",
            icon = "warlord\\icons\\PASBTNWarlordBloodArmor.blp",
            stats = { str = 14, hp = 450 },
        },
    },
    H002 = {
        {
            id = "ex_gl_echo", heroId = "H002", kind = "hero_exclusive", flag = "gale_echo_crit",
            name = "专属 · 无双剑心",
            desc = "疾风专属：物理暴击 +12%，物理暴伤 +35%",
            icon = "ReplaceableTextures\\CommandButtons\\BTNHeroBlademaster.blp",
            stats = { crit = 12, critDmg = 35 },
        },
        {
            id = "ex_gl_blade", heroId = "H002", kind = "hero_exclusive", flag = "gale_blade_haste",
            name = "专属 · 疾影千闪",
            desc = "疾风专属：敏捷 +14，冷却缩减 +8%",
            icon = "ReplaceableTextures\\PassiveButtons\\PASBTNEvasion.blp",
            stats = { agi = 14, cdr = 8 },
        },
    },
    Hmkg = {
        {
            id = "ex_mkg_hammer", heroId = "Hmkg", kind = "hero_exclusive", flag = "mkg_hammer_cdr",
            name = "专属 · 雷霆回响",
            desc = "山丘专属：Q 截阵飞锤命中精英缩减 Q 冷却 25%，力量 +12",
            icon = "ReplaceableTextures\\CommandButtons\\BTNHeroMountainKing.blp",
            stats = { str = 12 },
        },
        {
            id = "ex_mkg_stone", heroId = "Hmkg", kind = "hero_exclusive", flag = "mkg_stone_bastion",
            name = "专属 · 泰山御体",
            desc = "山丘专属：最大生命 +550，反伤 +90",
            icon = "ReplaceableTextures\\PassiveButtons\\PASBTNBash.blp",
            stats = { hp = 550, thorn = 90 },
        },
    },
    Hpal = {
        {
            id = "ex_pal_aegis", heroId = "Hpal", kind = "hero_exclusive", flag = "pal_sanctuary",
            name = "专属 · 圣盾庇佑",
            desc = "圣骑士专属：最大生命 +500，回复 +35/秒",
            icon = "ReplaceableTextures\\CommandButtons\\BTNHeroPaladin.blp",
            stats = { hp = 500, regen = 35 },
        },
        {
            id = "ex_pal_light", heroId = "Hpal", kind = "hero_exclusive", flag = "pal_zeal",
            name = "专属 · 圣光惩戒",
            desc = "圣骑士专属：力量 +12，冷却缩减 +10%",
            icon = "ReplaceableTextures\\PassiveButtons\\PASBTNDevotion.blp",
            stats = { str = 12, cdr = 10 },
        },
    },
    Hamg = {
        {
            id = "ex_amg_nova", heroId = "Hamg", kind = "hero_exclusive", flag = "amg_frost_surge",
            name = "专属 · 极寒星涡",
            desc = "大法师专属：法术暴击 +12%，冷却缩减 +8%",
            icon = "ReplaceableTextures\\CommandButtons\\BTNHeroArchMage.blp",
            stats = { spellCrit = 12, cdr = 8 },
        },
        {
            id = "ex_amg_mana", heroId = "Hamg", kind = "hero_exclusive", flag = "amg_arcane_well",
            name = "专属 · 奥术洪流",
            desc = "大法师专属：智力 +14，法术暴伤 +35%",
            icon = "ReplaceableTextures\\PassiveButtons\\PASBTNBrilliance.blp",
            stats = { int = 14, spellCritDmg = 35 },
        },
    },
    H003 = {
        {
            id = "ex_vela_prism", heroId = "H003", kind = "hero_exclusive", flag = "vela_prism_amp",
            name = "专属 · 双星棱镜",
            desc = "维拉专属：触发元素反应额外造成 35% 反应伤害，法术暴击 +10%",
            icon = "ReplaceableTextures\\PassiveButtons\\PASBTNMagicalSentry.blp",
            stats = { spellCrit = 10 },
        },
        {
            id = "ex_vela_weave", heroId = "H003", kind = "hero_exclusive", flag = "vela_weave_cdr",
            name = "专属 · 万象编织",
            desc = "维拉专属：智力 +12，冷却缩减 +10%",
            icon = "ReplaceableTextures\\CommandButtons\\BTNStarWand.blp",
            stats = { int = 12, cdr = 10 },
        },
    },
    H004 = {
        {
            id = "ex_hwk_banner", heroId = "H004", kind = "hero_exclusive", flag = "hwk_iron_banner",
            name = "专属 · 统帅战旗",
            desc = "霍克专属：AI 部队与防御塔攻击 +20",
            icon = "ReplaceableTextures\\PassiveButtons\\PASBTNGnollCommandAura.blp",
            army = { key = "atk", value = 20 },
        },
        {
            id = "ex_hwk_iron", heroId = "H004", kind = "hero_exclusive", flag = "hwk_bulwark",
            name = "专属 · 不灭铁幕",
            desc = "霍克专属：力量 +14，最大生命 +450",
            icon = "ReplaceableTextures\\CommandButtons\\BTNHumanArmorUpThree.blp",
            stats = { str = 14, hp = 450 },
        },
    },
    H005 = {
        {
            id = "ex_dk_breath", heroId = "H005", kind = "hero_exclusive", flag = "dk_dragon_sustain",
            name = "专属 · 龙息永燃",
            desc = "赤龙骑士专属：龙形态击杀回复 8% 最大法力延长滞空，法术暴击 +10%",
            icon = "dragonknight\\icons\\BTNDragonFormToggle.blp",
            stats = { spellCrit = 10 },
        },
        {
            id = "ex_dk_scale", heroId = "H005", kind = "hero_exclusive", flag = "dk_furnace_scale",
            name = "专属 · 熔炉逆鳞",
            desc = "赤龙骑士专属：智力 +12，生命 +450，吸血 +6%",
            icon = "dragonknight\\icons\\PASBTNDragonBloodFurnace.blp",
            stats = { int = 12, hp = 450, leech = 6 },
        },
    },
    H007 = {
        {
            id = "ex_rng_volley", heroId = "H007", kind = "hero_exclusive", flag = "ranger_split_barrage",
            name = "专属 · 万箭齐发",
            desc = "逐风游侠专属：敏捷 +14，分裂箭 +2，物理暴伤 +35%，追风齐射额外 +1 目标",
            icon = "ReplaceableTextures\\CommandButtons\\BTNBansheeRanger.blp",
            stats = { agi = 14, split = 2, critDmg = 35 },
        },
        {
            id = "ex_rng_pierce", heroId = "H007", kind = "hero_exclusive", flag = "ranger_pierce_mark",
            name = "专属 · 猎风绝杀",
            desc = "逐风游侠专属：猎风印记引爆增伤提升至 +60%，攻击 +22，冷却缩减 +10%",
            icon = "common\\icons\\BTNCommonWarBow.blp",
            stats = { dmg = 22, cdr = 10 },
        },
    },
}

TalentsCfg.exclusiveById = {}
for _, list in pairs(TalentsCfg.heroExclusive) do
    for i = 1, #list do
        local item = list[i]
        TalentsCfg.exclusiveById[item.id] = item
        TalentsCfg.poolById[item.id] = item
    end
end

-- 英雄升级触发间隔（每升 2 级触发一次，配合清波/Boss/挑战维持合理节奏）
TalentsCfg.levelUpInterval = 2

-- 敌方减益乘区下限（最多削弱敌方 25%，防止中期怪物沦为纸糊）
TalentsCfg.minEnemyMult = 0.75

-- 卡牌品质：数值倍率与展示颜色（普卡默认；紫卡 15% 概率；金卡由击杀 BOSS 授予）
TalentsCfg.quality = {
    normal = { name = "普卡", color = "cccccc", mult = 1.0 },
    purple = { name = "紫卡", color = "bb66ff", mult = 1.5 },
    gold   = { name = "金卡", color = "ffaa00", mult = 2.0 },
}

-- 紫卡随机概率（%）
TalentsCfg.purpleChance = 15

-- 三选一刷新（换一换）价格与同张卡递增步长（金币，选卡后重置）
TalentsCfg.rerollCost = 300
TalentsCfg.rerollStep = 150

-- 待选队列上限（同帧多触发全部入队，防止吞卡；正常对局不会触顶）
TalentsCfg.maxQueue = 8

return TalentsCfg
