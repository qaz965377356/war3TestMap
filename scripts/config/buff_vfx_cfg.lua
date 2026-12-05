---增益/减益表现登记表（L2 纯数据，支持 -reload 热重载）
---所有给友方/敌方上的状态在此登记名称、图标与常驻特效：
---  * BuffManager.apply 时按 key 自动挂载常驻特效，到期/死亡自动销毁（见 core/buff_manager.lua）
---  * 自绘英雄状态栏的增益图标带按同一张表显示名称与倒计时
---  * managed = true：该 buff 的 onAttach/onDetach 已自行挂/收特效，此处只登记图标与说明
---未登记的 key（内部冷却/闸门类 *_icd、*_gate）既不挂特效也不显示。
---模型只使用 War3 1.27a 原版路径；新增路径后请在游戏内确认无绿色方块。

local BuffVfxCfg = {}

-- 常驻特效并发上限：超限时只跳过特效，buff 本身照常生效（防止大范围减速/光环瞬间挤爆帧率）
BuffVfxCfg.caps = {
    perKey = 40,
    total = 120,
}

BuffVfxCfg.visuals = {
    ------------------------------------------------------------------
    -- 通用状态
    ------------------------------------------------------------------
    -- 技能减速（modules.skills.applySlow，全代码库共用入口）
    skill_slow = {
        name = "减速", kind = "debuff",
        icon = [[ReplaceableTextures\CommandButtons\BTNSlow.blp]],
        model = [[Abilities\Spells\Human\Slow\SlowTarget.mdl]], point = "origin",
        tip = "移动速度降低",
    },
    -- 元素附着（core/element_system；按附着元素切换名称与图标，特效由元素系统自管）
    element_attach = {
        name = "元素附着", kind = "debuff", managed = true,
        icon = [[ReplaceableTextures\CommandButtons\BTNFire.blp]],
        tip = "附着元素，被异属性命中触发元素反应",
        byData = {
            field = "element",
            fire = { name = "火附着", icon = [[ReplaceableTextures\CommandButtons\BTNFire.blp]] },
            frost = { name = "冰附着", icon = [[ReplaceableTextures\CommandButtons\BTNFrostBolt.blp]] },
            water = { name = "水附着", icon = [[ReplaceableTextures\CommandButtons\BTNSummonWaterElemental.blp]] },
            thunder = { name = "雷附着", icon = [[ReplaceableTextures\CommandButtons\BTNChainLightning.blp]] },
            light = { name = "光附着", icon = [[ReplaceableTextures\CommandButtons\BTNHolyBolt.blp]] },
        },
    },
    -- 命中演出由截阵飞锤播放，状态栏只展示停步及剩余时间。
    mountain_stagger = {
        name = "截阵停步", kind = "debuff", managed = true,
        icon = [[ReplaceableTextures\CommandButtons\BTNStormBolt.blp]],
        tip = "被截阵飞锤命中，暂时无法行动",
    },
    -- 冻结（水+冰反应；特效与暂停由元素系统自管）
    element_frozen = {
        name = "冻结", kind = "debuff", managed = true,
        icon = [[ReplaceableTextures\CommandButtons\BTNFrostNova.blp]],
        tip = "被冻结，无法行动",
    },
    -- 圣炎灵盾（特效由技能自管：护盾 + 辉煌光环 + 环绕火球）
    skill_holy_shield = {
        name = "圣炎灵盾", kind = "buff", managed = true,
        icon = [[ReplaceableTextures\CommandButtons\BTNHolyBolt.blp]],
        tip = "+6护甲 +20%移速，环绕火球灼烧周围敌人",
    },
    -- 疾风之势 / 剑刃风暴：展示用 Buff（特效由原技能逻辑负责，此处只提供状态栏图标与倒计时）
    skill_gale_stance = {
        name = "疾风剑意", kind = "buff", managed = true,
        icon = [[ReplaceableTextures\CommandButtons\BTNWhirlwind.blp]],
        tip = "敏捷大幅提升 +90移速 +20%物理暴击",
    },
    skill_blade_storm = {
        name = "寒岚剑刃风暴", kind = "buff", managed = true,
        icon = [[ReplaceableTextures\CommandButtons\BTNFrostBolt.blp]],
        tip = "+50移速，高频寒刃切割周围敌人，每3跳释放外圈寒岚裂斩",
    },

    ------------------------------------------------------------------
    -- 斗神·破军（方案 A：血燃巨斧·断岳狂战）
    ------------------------------------------------------------------
    warlord_blood_armor = {
        name = "破军血铠", kind = "buff", noCountdown = true,
        icon = [[warlord\icons\PASBTNWarlordBloodArmor.blp]],
        model = [[Abilities\Spells\Human\InnerFire\InnerFireTarget.mdl]], point = "origin",
        tip = "低血量触发血燃护体：按损血层数获得全伤减免、攻击/暴击与主动增伤",
    },
    warlord_blood_stance = {
        name = "燃血战体", kind = "buff", managed = true,
        icon = [[warlord\icons\BTNWarlordBloodStance.blp]],
        tip = "+8护甲 +14%吸血 +45移速，体型增大且 Q 蓄力速度加快 35%",
    },
    warlord_blood_shield = {
        name = "血燃护盾", kind = "buff", managed = true,
        icon = [[warlord\icons\BTNWarlordBloodStance.blp]],
        tip = "燃血转化护盾，吸收所受物理与技能伤害",
    },
    warlord_sunder = {
        name = "碎甲裂痕", kind = "debuff", managed = true,
        icon = [[warlord\icons\BTNWarlordLeapSlam.blp]],
        tip = "护甲崩裂：被破军 Q 或 R 终段命中将引爆 +35% 额外伤害",
    },
    warlord_stagger = {
        name = "断岳震慑", kind = "debuff", managed = true,
        icon = [[warlord\icons\BTNWarlordChargeCleave.blp]],
        tip = "被重斧蓄力/灭阵终段震慑，暂时无法行动",
    },

    ------------------------------------------------------------------
    -- 炽焰龙裔·赤龙骑士（H005 / H006）
    ------------------------------------------------------------------
    dragon_form = {
        name = "赤龙真身", kind = "buff", noCountdown = true, managed = true,
        icon = [[dragonknight\icons\BTNDragonFormRevert.blp]],
        tip = "化身为红龙：普攻转为远程龙息，Q/W/E/R 升级为范围版本；每秒高速消耗法力",
    },
    dragon_furnace = {
        name = "龙血余烬", kind = "buff", managed = true,
        icon = [[dragonknight\icons\PASBTNDragonBloodFurnace.blp]],
        tip = "人形态普攻与击杀叠层，提升攻速与法强，快速积攒变身法力",
    },
    dragon_burn = {
        name = "龙炎灼烧", kind = "debuff",
        icon = [[dragonknight\icons\BTNDragonBreath.blp]],
        model = [[Abilities\Spells\Other\Incinerate\FireLordDeathExplode.mdx]], point = "origin",
        tip = "被炽焰龙息灼伤，每秒受到火焰持续伤害",
    },
    dragon_sunder = {
        name = "龙炎破甲", kind = "debuff", managed = true,
        icon = [[dragonknight\icons\BTNDragonLance.blp]],
        tip = "护甲灼穿：受到龙裔伤害 +25%，可被龙形态【炽焰吐息】额外引爆",
    },
    dragon_stagger = {
        name = "龙威震慑", kind = "debuff", managed = true,
        icon = [[dragonknight\icons\BTNDragonSlash.blp]],
        tip = "被斩龙裂波或赤龙炎柱震慑，暂时无法行动",
    },
    dragon_scale_buff = {
        name = "龙鳞护佑", kind = "buff", managed = true,
        icon = [[dragonknight\icons\BTNDragonScale.blp]],
        tip = "+7护甲 +30%攻速 +35移速，每秒额外回复 4% 最大法力",
    },
    dragon_scale_shield = {
        name = "龙鳞护盾", kind = "buff", managed = true,
        icon = [[dragonknight\icons\BTNDragonScale.blp]],
        tip = "炽金龙鳞护盾，吸收所受物理与技能伤害",
    },
    dragon_domain_self = {
        name = "龙威烈域", kind = "buff", managed = true,
        icon = [[dragonknight\icons\BTNDragonDomain.blp]],
        tip = "展开 520 码烈焰领域：强化护盾，每秒灼烧周围敌人并强化友军",
    },
    dragon_domain_ally = {
        name = "龙威赐福", kind = "buff", managed = true,
        icon = [[dragonknight\icons\BTNDragonDomain.blp]],
        tip = "受龙威烈域庇佑：+25%攻速 +5护甲 +15%全伤害",
    },

    ------------------------------------------------------------------
    -- 逐风游侠·希尔维娅（H007）
    ------------------------------------------------------------------
    ranger_focus = {
        name = "追风箭意", kind = "buff", managed = true,
        icon = [[ReplaceableTextures\PassiveButtons\PASBTNEvasion.blp]],
        tip = "普攻叠层（上限6层）：每层提升敏捷、物理暴击率与移速",
    },
    ranger_mark = {
        name = "猎风印记", kind = "debuff",
        icon = [[ReplaceableTextures\CommandButtons\BTNFaerieFire.blp]],
        model = [[Abilities\Spells\NightElf\FaerieFire\FaerieFireTarget.mdx]], point = "overhead",
        tip = "被游侠技能引爆时额外承受 +30%/+60% 伤害",
    },
    ranger_haste = {
        name = "逐风疾步", kind = "buff", managed = true,
        icon = [[ReplaceableTextures\CommandButtons\BTNBootsOfSpeed.blp]],
        tip = "移速+75 物暴+20% 分裂箭+2",
    },
    ranger_stagger = {
        name = "箭雨震慑", kind = "debuff", managed = true,
        icon = [[ReplaceableTextures\CommandButtons\BTNStarfall.blp]],
        tip = "被箭雨裁决命中，暂时无法行动",
    },

    ------------------------------------------------------------------
    -- 铁幕统帅·霍克
    ------------------------------------------------------------------
    hawke_wall_shield = {
        name = "壁垒护盾", kind = "buff", managed = true,
        icon = [[ReplaceableTextures\CommandButtons\BTNDivineShield.blp]],
        tip = "吸收伤害，耗尽或到期消失",
    },
    hawke_wall_thorns = {
        name = "壁垒反震", kind = "buff",
        icon = [[ReplaceableTextures\PassiveButtons\PASBTNThorns.blp]],
        model = [[Abilities\Spells\Orc\LightningShield\LightningShieldTarget.mdl]], point = "origin",
        tip = "受击触发范围雷波反震",
    },
    hawke_vulnerable = {
        name = "破甲易伤", kind = "debuff", managed = true,
        icon = [[ReplaceableTextures\CommandButtons\BTNFaerieFire.blp]],
        tip = "受到友军伤害增加",
    },
    hawke_rally_self = {
        name = "死战", kind = "buff", managed = true,
        icon = [[ReplaceableTextures\CommandButtons\BTNInnerFire.blp]],
        tip = "受到伤害降低，每秒释放战意脉冲",
    },
    -- 全军总攻：施放时挂到范围内全体友军（含 AI 部队），全程可见
    hawke_rally = {
        name = "全军总攻", kind = "buff",
        icon = [[ReplaceableTextures\CommandButtons\BTNCommandAura.blp]],
        model = [[Abilities\Spells\Human\InnerFire\InnerFireTarget.mdl]], point = "origin",
        tip = "伤害提升；AI 部队额外提升攻击与移速",
    },
    -- 钢铁阵线：仅挂在霍克身上的常驻光环源（全军增益的状态栏图标同此）；noCountdown = 常驻刷新型，不显示倒计时
    hawke_presence = {
        name = "钢铁阵线", kind = "buff", noCountdown = true,
        icon = [[ReplaceableTextures\PassiveButtons\PASBTNGnollCommandAura.blp]],
        model = [[Abilities\Spells\Human\DevotionAura\DevotionAura.mdl]], point = "origin",
        tip = "全军攻击/生命/护甲提升，周边友军持续回血；周边友军越多自身护甲与攻击越高",
    },

    ------------------------------------------------------------------
    -- 六大经典英雄被动状态
    ------------------------------------------------------------------
    passive_solar_stack = {
        name = "星炎炽核", kind = "buff",
        icon = [[ReplaceableTextures\PassiveButtons\PASBTNIncinerate.blp]],
        model = [[Abilities\Spells\Other\ImmolationRed\ImmolationRedTarget.mdl]], point = "origin",
        tip = "每层 +6%法爆 +5%法伤，满 5 层引爆",
    },
    passive_archmage_react = {
        name = "奥术涌泉", kind = "buff",
        icon = [[ReplaceableTextures\PassiveButtons\PASBTNBrilliance.blp]],
        model = [[Abilities\Spells\Human\Brilliance\Brilliance.mdl]], point = "origin",
        tip = "元素反应触发：+25%法爆伤害",
    },
    passive_pal_shield = {
        name = "圣光护盾", kind = "buff", managed = true,
        icon = [[ReplaceableTextures\PassiveButtons\PASBTNDevotion.blp]],
        tip = "吸收伤害，耗尽或到期消失",
    },

    ------------------------------------------------------------------
    -- 暗金特效
    ------------------------------------------------------------------
    mythic_flame_shield = {
        name = "炎狱守心", kind = "buff",
        icon = [[ReplaceableTextures\PassiveButtons\PASBTNImmolation.blp]],
        model = [[Abilities\Spells\Other\ImmolationRed\ImmolationRedTarget.mdl]], point = "origin",
        tip = "炎狱护盾，吸收伤害",
    },

    ------------------------------------------------------------------
    -- 精英词缀
    ------------------------------------------------------------------
    -- 加速光环影响标记（挂在光环范围内的敌方单位上，由精英 1s 心跳刷新）
    affix_haste_mark = {
        name = "加速光环", kind = "buff",
        icon = [[ReplaceableTextures\CommandButtons\BTNUnholyAura.blp]],
        model = [[Abilities\Spells\Undead\UnholyAura\UnholyAura.mdl]], point = "origin",
        tip = "受精英加速光环影响，移速提升",
    },
}

return BuffVfxCfg
