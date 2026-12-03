"""通过 物编.xlsx 幂等新增/更新自定义英雄 H000 与 4 个 ANcl 自定义技能 (A001~A004)。"""

from pathlib import Path
import re
import subprocess
import sys
import openpyxl


PROJECT_ROOT = Path(__file__).resolve().parents[2]
XLSX_PATH = PROJECT_ROOT / "物编.xlsx"


UNIT_RECORDS = [
    {
        "customId": "H000",
        "baseId": "Hblm",
        "Name": "烈阳星术师",
        "Propernames": "凯尔萨斯·烈阳",
        "nameCount": 1,
        "Levels": 30,
        "Primary": "INT",
        "STR": 22,
        "AGI": 18,
        "INT": 24,
        "STRplus": 2.5,
        "AGIplus": 1.5,
        "INTplus": 3.5,
        "HP": 250,
        "regenHP": 2.5,
        "manaN": 120,
        "mana0": 480,
        "regenMana": 5.0,
        "def": 2,
        "spd": 320,
        "dmgplus1": 16,
        "dice1": 2,
        "sides1": 5,
        "cool1": 1.45,
        "rangeN1": 620,
        "Requires": "_",
        "Requires1": "_",
        "Requires2": "_",
        "heroAbilList": "_",
        "abilList": "AInv,A001,A002,A003,A004",
    },
    {
        "customId": "H001",
        "baseId": "Hmkg",
        "Name": "斗神·破军",
        "Propernames": "破军·苍岚",
        "nameCount": 1,
        "Levels": 30,
        "Primary": "STR",
        "STR": 28,
        "AGI": 20,
        "INT": 14,
        "STRplus": 3.2,
        "AGIplus": 2.0,
        "INTplus": 1.4,
        "HP": 300,
        "regenHP": 3.0,
        "manaN": 100,
        "mana0": 260,
        "regenMana": 2.5,
        "def": 5,
        "spd": 300,
        "dmgplus1": 20,
        "dice1": 2,
        "sides1": 6,
        "cool1": 1.50,
        "rangeN1": 128,
        "Requires": "_",
        "Requires1": "_",
        "Requires2": "_",
        "heroAbilList": "_",
        "abilList": "AInv,A005,A006,A007,A008",
    },
    {
        "customId": "H002",
        "baseId": "Obla",
        "Name": "疾风·千刃",
        "Propernames": "千刃·疾风",
        "nameCount": 1,
        "Levels": 30,
        "Primary": "AGI",
        "STR": 15,
        "AGI": 32,
        "INT": 15,
        "STRplus": 1.8,
        "AGIplus": 4.2,
        "INTplus": 1.5,
        "HP": 250,
        "regenHP": 2.0,
        "manaN": 90,
        "mana0": 240,
        "regenMana": 1.8,
        "def": 3,
        "spd": 320,
        "dmgplus1": 14,
        "dice1": 2,
        "sides1": 4,
        "cool1": 0.85,
        "rangeN1": 128,
        "Requires": "_",
        "Requires1": "_",
        "Requires2": "_",
        "heroAbilList": "_",
        "abilList": "AInv,A009,A010,A011,A012",
    },
    # 标准英雄等级上限覆盖（自定义地图默认 10 级，统一放宽到 30 级）
    {"customId": "Hmkg", "baseId": "Hmkg", "Levels": 30},
    {"customId": "Hpal", "baseId": "Hpal", "Levels": 30},
    {"customId": "Hamg", "baseId": "Hamg", "Levels": 30},
    # 魔法宝库商店变体：nmgv 底 + 原生商店能力（Aneu 中立交互 / Asid 出售物品），
    # 与原版市场 nmrk 同能力集，保证货架系统原生可用
    {
        "customId": "n001",
        "baseId": "nmgv",
        "Name": "魔法宝库",
        "Propernames": "魔法宝库",
        "nameCount": 1,
        "abilList": "Aneu,Asid",
        "Requires": "_",
        "Requires1": "_",
        "Requires2": "_",
    },
]


SKILL_RECORDS = [
    {
        "customId": "A001",
        "baseId": "ANcl",
        "Name": "炽焰陨星",
        "Animnames": "spell",
        "hero": 0,
        "item": 0,
        "levels": 1,
        "Buttonpos": 0,
        "Buttonpos1": 2,
        "Art": r"ReplaceableTextures\CommandButtons\BTNInfernal.blp",
        "CasterArt": "_",
        "TargetArt": "_",
        "SpecialArt": "_",
        "EffectArt": "_",
        "Areaeffectart": "_",
        "Targetattach": "_",
        "Casterattach": "_",
        "Hotkey": "Q",
        "Order": "flamestrike",
        "Cool1": 6,
        "Cost1": 45,
        "Area1": 280,
        "Rng1": 750,
        "DataA1": 0.15,
        "DataB1": 2,
        "DataC1": 3,
        "DataD1": 0.2,
        "DataE1": 0,
        "DataF1": "flamestrike",
        "Tip1": "炽焰陨星 [|cffffcc00Q|r]",
        "Ubertip1": (
            "召唤天火陨星砸向目标区域，引发剧烈爆裂并扩散 4 圈螺旋烈焰与焦土灼烧。"
            "|n|cff66ccff爆裂伤害：|r90 + 英雄等级×18 + 智力×2.8"
            "|n|cff66ccff灼烧伤害：|r每跳 25 + 英雄等级×5 + 智力×0.7（共 3 跳）"
            "|n|cffffcc00冷却：6秒  耗蓝：45|r"
        ),
    },
    {
        "customId": "A002",
        "baseId": "ANcl",
        "Name": "极寒星阵",
        "Animnames": "spell",
        "hero": 0,
        "item": 0,
        "levels": 1,
        "Buttonpos": 1,
        "Buttonpos1": 2,
        "Art": r"ReplaceableTextures\CommandButtons\BTNGlacier.blp",
        "CasterArt": "_",
        "TargetArt": "_",
        "SpecialArt": "_",
        "EffectArt": "_",
        "Areaeffectart": "_",
        "Targetattach": "_",
        "Casterattach": "_",
        "Hotkey": "W",
        "Order": "blizzard",
        "Cool1": 8,
        "Cost1": 55,
        "Area1": 320,
        "Rng1": 750,
        "DataA1": 0.15,
        "DataB1": 2,
        "DataC1": 3,
        "DataD1": 0.2,
        "DataE1": 0,
        "DataF1": "blizzard",
        "Tip1": "极寒星阵 [|cffffcc00W|r]",
        "Ubertip1": (
            "展开六芒冰星阵，连续降下 4 波旋转暴雪并在终末引爆冰晶碎裂，令敌人减速 40% 持续 3 秒。"
            "|n|cff66ccff每波伤害：|r42 + 英雄等级×8 + 智力×1.2（共 4 波）"
            "|n|cff66ccff碎裂终结：|r65 + 英雄等级×12 + 智力×1.5"
            "|n|cffffcc00冷却：8秒  耗蓝：55|r"
        ),
    },
    {
        "customId": "A003",
        "baseId": "ANcl",
        "Name": "圣炎灵盾",
        "Animnames": "spell",
        "hero": 0,
        "item": 0,
        "levels": 1,
        "Buttonpos": 2,
        "Buttonpos1": 2,
        "Art": r"ReplaceableTextures\CommandButtons\BTNDivineIntervention.blp",
        "CasterArt": "_",
        "TargetArt": "_",
        "SpecialArt": "_",
        "EffectArt": "_",
        "Areaeffectart": "_",
        "Targetattach": "_",
        "Casterattach": "_",
        "Hotkey": "E",
        "Order": "divineshield",
        "Cool1": 11,
        "Cost1": 50,
        "Area1": 260,
        "Rng1": 0,
        "DataA1": 0.15,
        "DataB1": 0,
        "DataC1": 1,
        "DataD1": 0.2,
        "DataE1": 0,
        "DataF1": "divineshield",
        "Tip1": "圣炎灵盾 [|cffffcc00E|r]",
        "Ubertip1": (
            "以圣炎护体，立刻回复生命并获得 +6 护甲与 +20% 移速（持续 5 秒），"
            "同时召唤 4 颗凤凰圣火球环绕英雄高速旋转，每 0.5 秒灼烧周围敌人。"
            "|n|cff66ff66立即治疗：|r140 + 英雄等级×25 + 智力×3.5"
            "|n|cff66ccff环绕脉冲：|r28 + 英雄等级×6 + 智力×0.9（共 10 次）"
            "|n|cffffcc00冷却：11秒  耗蓝：50|r"
        ),
    },
    {
        "customId": "A004",
        "baseId": "ANcl",
        "Name": "星辰天罚",
        "Animnames": "spell",
        "hero": 0,
        "item": 0,
        "levels": 1,
        "Buttonpos": 3,
        "Buttonpos1": 2,
        "Art": r"ReplaceableTextures\CommandButtons\BTNStarfall.blp",
        "CasterArt": "_",
        "TargetArt": "_",
        "SpecialArt": "_",
        "EffectArt": "_",
        "Areaeffectart": "_",
        "Targetattach": "_",
        "Casterattach": "_",
        "Hotkey": "R",
        "Order": "starfall",
        "Cool1": 22,
        "Cost1": 100,
        "Area1": 400,
        "Rng1": 850,
        "DataA1": 0.15,
        "DataB1": 2,
        "DataC1": 3,
        "DataD1": 0.2,
        "DataE1": 0,
        "DataF1": "starfall",
        "Tip1": "星辰天罚 [|cffffcc00R|r]",
        "Ubertip1": (
            "【终极技能】开启苍穹星阵，2.6 秒内密集降下星陨、天雷与火柱轰击目标区域，并在终末触发超新星大爆裂！"
            "|n|cff66ccff持续轰击：|r每跳 58 + 英雄等级×14 + 智力×1.8（共 6 跳）"
            "|n|cff66ccff终焉爆裂：|r160 + 英雄等级×35 + 智力×4.5"
            "|n|n|cffffcc00冷却：22秒  耗蓝：100|r"
        ),
    },
    {
        "customId": "A005",
        "baseId": "ANcl",
        "Name": "斗神旋风斩",
        "Animnames": "spell",
        "hero": 0,
        "item": 0,
        "levels": 1,
        "Buttonpos": 0,
        "Buttonpos1": 2,
        "Art": r"ReplaceableTextures\CommandButtons\BTNCleavingAttack.blp",
        "CasterArt": "_",
        "TargetArt": "_",
        "SpecialArt": "_",
        "EffectArt": "_",
        "Areaeffectart": "_",
        "Targetattach": "_",
        "Casterattach": "_",
        "Hotkey": "Q",
        "Order": "thunderclap",
        "Cool1": 8,
        "Cost1": 40,
        "Area1": 300,
        "Rng1": 0,
        "DataA1": 0.15,
        "DataB1": 0,
        "DataC1": 1,
        "DataD1": 0.2,
        "DataE1": 0,
        "DataF1": "thunderclap",
        "Tip1": "斗神旋风斩 [|cffffcc00Q|r]",
        "Ubertip1": (
            "斗神旋转巨刃掀起三波剑气风暴，切割周围敌人并减速。"
            "|n|cff66ccff每波伤害：|r70 + 英雄等级×15 + 力量×1.5（共 3 波）"
            "|n|n|cffffcc00冷却：8秒  耗蓝：40|r"
        ),
    },
    {
        "customId": "A006",
        "baseId": "ANcl",
        "Name": "斗神冲锋",
        "Animnames": "spell",
        "hero": 0,
        "item": 0,
        "levels": 1,
        "Buttonpos": 1,
        "Buttonpos1": 2,
        "Art": r"ReplaceableTextures\CommandButtons\BTNStaffOfTeleportation.blp",
        "CasterArt": "_",
        "TargetArt": "_",
        "SpecialArt": "_",
        "EffectArt": "_",
        "Areaeffectart": "_",
        "Targetattach": "_",
        "Casterattach": "_",
        "Hotkey": "W",
        "Order": "shockwave",
        "Cool1": 10,
        "Cost1": 45,
        "Area1": 200,
        "Rng1": 650,
        "DataA1": 0.15,
        "DataB1": 2,
        "DataC1": 3,
        "DataD1": 0.2,
        "DataE1": 0,
        "DataF1": "shockwave",
        "Tip1": "斗神冲锋 [|cffffcc00W|r]",
        "Ubertip1": (
            "向目标点发起势不可挡的冲锋，沿途切割敌人，抵达时引爆剑气冲击并减速。"
            "|n|cff66ccff沿途伤害：|r每步 45 + 英雄等级×9 + 力量×0.8"
            "|n|cff66ccff冲撞爆发：|r90 + 英雄等级×18 + 力量×1.8"
            "|n|n|cffffcc00冷却：10秒  耗蓝：45|r"
        ),
    },
    {
        "customId": "A007",
        "baseId": "ANcl",
        "Name": "斗神战吼",
        "Animnames": "spell",
        "hero": 0,
        "item": 0,
        "levels": 1,
        "Buttonpos": 2,
        "Buttonpos1": 2,
        "Art": r"ReplaceableTextures\CommandButtons\BTNOrcBattleStandard.blp",
        "CasterArt": "_",
        "TargetArt": "_",
        "SpecialArt": "_",
        "EffectArt": "_",
        "Areaeffectart": "_",
        "Targetattach": "_",
        "Casterattach": "_",
        "Hotkey": "E",
        "Order": "healingwave",
        "Cool1": 12,
        "Cost1": 40,
        "Area1": 0,
        "Rng1": 0,
        "DataA1": 0.15,
        "DataB1": 0,
        "DataC1": 1,
        "DataD1": 0.2,
        "DataE1": 0,
        "DataF1": "healingwave",
        "Tip1": "斗神战吼 [|cffffcc00E|r]",
        "Ubertip1": (
            "发出震慑战吼，立即回复生命并获得 +8 护甲与 +20% 移速（持续 6 秒）。"
            "|n|cff66ff66立即治疗：|r120 + 英雄等级×22 + 力量×3"
            "|n|n|cffffcc00冷却：12秒  耗蓝：40|r"
        ),
    },
    {
        "customId": "A008",
        "baseId": "ANcl",
        "Name": "斗神裂地猛击",
        "Animnames": "spell",
        "hero": 0,
        "item": 0,
        "levels": 1,
        "Buttonpos": 3,
        "Buttonpos1": 2,
        "Art": r"ReplaceableTextures\CommandButtons\BTNEarthquake.blp",
        "CasterArt": "_",
        "TargetArt": "_",
        "SpecialArt": "_",
        "EffectArt": "_",
        "Areaeffectart": "_",
        "Targetattach": "_",
        "Casterattach": "_",
        "Hotkey": "R",
        "Order": "rainoffire",
        "Cool1": 24,
        "Cost1": 90,
        "Area1": 380,
        "Rng1": 700,
        "DataA1": 0.15,
        "DataB1": 2,
        "DataC1": 3,
        "DataD1": 0.2,
        "DataE1": 0,
        "DataF1": "rainoffire",
        "Tip1": "斗神裂地猛击 [|cffffcc00R|r]",
        "Ubertip1": (
            "【终极技能】三连裂地猛击撕碎大地，冲击波逐波扩大并大幅减速敌人。"
            "|n|cff66ccff三连伤害：|r90/125/165 + 英雄等级×18/25/32 + 力量×1.5/2.0/2.5"
            "|n|cffff66cc每波附带 40% 减速 2 秒|r"
            "|n|n|cffffcc00冷却：24秒  耗蓝：90|r"
        ),
    },
    {
        "customId": "A009",
        "baseId": "ANcl",
        "Name": "影刃跳劈",
        "Animnames": "spell",
        "hero": 0,
        "item": 0,
        "levels": 1,
        "Buttonpos": 0,
        "Buttonpos1": 2,
        "Art": r"ReplaceableTextures\CommandButtons\BTNHeroBlademaster.blp",
        "CasterArt": "_",
        "TargetArt": "_",
        "SpecialArt": "_",
        "EffectArt": "_",
        "Areaeffectart": "_",
        "Targetattach": "_",
        "Casterattach": "_",
        "Hotkey": "Q",
        "Order": "fanofknives",
        "Cool1": 8,
        "Cost1": 40,
        "Area1": 280,
        "Rng1": 700,
        "DataA1": 0.15,
        "DataB1": 2,
        "DataC1": 3,
        "DataD1": 0.2,
        "DataE1": 0,
        "DataF1": "fanofknives",
        "Tip1": "影刃跳劈 [|cffffcc00Q|r]",
        "Ubertip1": (
            "跃向目标区域劈落，落地连续三段斩击并引爆光刃剑气（跳跃可跨越地形）。"
            "|n|cff66ccff每段斩击：|r55 + 英雄等级×10 + 敏捷×0.9（共 3 段）"
            "|n|cff66ccff落地剑气：|r90 + 英雄等级×18 + 敏捷×1.8"
            "|n|n|cffffcc00冷却：8秒  耗蓝：40|r"
        ),
    },
    {
        "customId": "A010",
        "baseId": "ANcl",
        "Name": "疾风之势",
        "Animnames": "spell",
        "hero": 0,
        "item": 0,
        "levels": 1,
        "Buttonpos": 1,
        "Buttonpos1": 2,
        "Art": r"ReplaceableTextures\CommandButtons\BTNTornado.blp",
        "CasterArt": "_",
        "TargetArt": "_",
        "SpecialArt": "_",
        "EffectArt": "_",
        "Areaeffectart": "_",
        "Targetattach": "_",
        "Casterattach": "_",
        "Hotkey": "W",
        "Order": "bloodlust",
        "Cool1": 16,
        "Cost1": 35,
        "Area1": 0,
        "Rng1": 0,
        "DataA1": 0.15,
        "DataB1": 0,
        "DataC1": 1,
        "DataD1": 0.2,
        "DataE1": 0,
        "DataF1": "bloodlust",
        "Tip1": "疾风之势 [|cffffcc00W|r]",
        "Ubertip1": (
            "风之意志灌注全身，进入极速状态：敏捷 +40（约 +80% 攻击速度）与 25% 移速，持续 8 秒。"
            "|n|cff66ccff核心增伤：|r攻速加成让被动攻击/吸血/暴击收益成倍放大。"
            "|n|n|cffffcc00冷却：16秒  耗蓝：35|r"
        ),
    },
    {
        "customId": "A011",
        "baseId": "ANcl",
        "Name": "剑刃风暴",
        "Animnames": "spell",
        "hero": 0,
        "item": 0,
        "levels": 1,
        "Buttonpos": 2,
        "Buttonpos1": 2,
        "Art": r"ReplaceableTextures\CommandButtons\BTNFanOfKnives.blp",
        "CasterArt": "_",
        "TargetArt": "_",
        "SpecialArt": "_",
        "EffectArt": "_",
        "Areaeffectart": "_",
        "Targetattach": "_",
        "Casterattach": "_",
        "Hotkey": "E",
        "Order": "blink",
        "Cool1": 14,
        "Cost1": 50,
        "Area1": 240,
        "Rng1": 0,
        "DataA1": 0.15,
        "DataB1": 0,
        "DataC1": 1,
        "DataD1": 0.2,
        "DataE1": 0,
        "DataF1": "blink",
        "Tip1": "剑刃风暴 [|cffffcc00E|r]",
        "Ubertip1": (
            "四柄寒刃环绕自身高速飞旋 5 秒，持续切割周围敌人并减速。"
            "|n|cff66ccff每跳伤害：|r30 + 英雄等级×6 + 敏捷×0.6（共 10 跳）"
            "|n|cff66ccff附带 20% 减速 1 秒|r"
            "|n|n|cffffcc00冷却：14秒  耗蓝：50|r"
        ),
    },
    {
        "customId": "A012",
        "baseId": "ANcl",
        "Name": "无双乱舞",
        "Animnames": "spell",
        "hero": 0,
        "item": 0,
        "levels": 1,
        "Buttonpos": 3,
        "Buttonpos1": 2,
        "Art": r"ReplaceableTextures\CommandButtons\BTNWhirlwind.blp",
        "CasterArt": "_",
        "TargetArt": "_",
        "SpecialArt": "_",
        "EffectArt": "_",
        "Areaeffectart": "_",
        "Targetattach": "_",
        "Casterattach": "_",
        "Hotkey": "R",
        "Order": "carrionswarm",
        "Cool1": 24,
        "Cost1": 90,
        "Area1": 400,
        "Rng1": 750,
        "DataA1": 0.15,
        "DataB1": 2,
        "DataC1": 3,
        "DataD1": 0.2,
        "DataE1": 0,
        "DataF1": "carrionswarm",
        "Tip1": "无双乱舞 [|cffffcc00R|r]",
        "Ubertip1": (
            "【终极技能】化身疾风风暴，沿黄金螺旋轨迹高速穿行 3.2 秒连续斩击四周敌人，终段引爆超范围剑气！"
            "|n|cff66ccff穿行斩击：|r每跳 60 + 英雄等级×12 + 敏捷×1.1（共 8 跳）"
            "|n|cff66ccff终焉爆裂：|r140 + 英雄等级×28 + 敏捷×2.4"
            "|n|n|cffffcc00冷却：24秒  耗蓝：90|r"
        ),
    },
]


# 挑战令物品（魔法宝库 NPC 用原生商店售卖；购买即触发对应挑战，金币由商店按 goldcost 自动扣除）
# goldcost 与 scripts/game/challenge.lua 中 CHALLENGES[kind].cost 保持一致
ITEM_RECORDS = [
    {
        "customId": "I000",
        "baseId": "pres",
        "Name": "黄金挑战令",
        "class": "Permanent",
        "Art": r"ReplaceableTextures\CommandButtons\BTNChestOfGold.blp",
        "goldcost": 300,
        "lumbercost": 0,
        "sellable": 1,
        "pawnable": 0,
        "Tip": "黄金挑战令 [|cffffcc00G|r]",
        "Hotkey": "G",
        "Ubertip": (
            "第 2 波解锁。向魔法宝库购买后立即在西方训练场召唤黄金首领，"
            "击杀可获得 700 + 波数×80 的大额金币。|n|cff999999训练场同时只能存在一名首领。|r"
        ),
    },
    {
        "customId": "I001",
        "baseId": "pres",
        "Name": "经验挑战令",
        "class": "Permanent",
        "Art": r"ReplaceableTextures\CommandButtons\BTNTomeBrown.blp",
        "goldcost": 400,
        "lumbercost": 0,
        "sellable": 1,
        "pawnable": 0,
        "Tip": "经验挑战令 [|cffffcc00X|r]",
        "Hotkey": "X",
        "Ubertip": (
            "第 2 波解锁。向魔法宝库购买后立即召唤高等级经验首领，"
            "击杀可获得海量经验（首领等级随波数提升）。|n|cff999999训练场同时只能存在一名首领。|r"
        ),
    },
    {
        "customId": "I002",
        "baseId": "pres",
        "Name": "装备挑战令",
        "class": "Permanent",
        "Art": r"ReplaceableTextures\CommandButtons\BTNThoriumArmor.blp",
        "goldcost": 800,
        "lumbercost": 0,
        "sellable": 1,
        "pawnable": 0,
        "Tip": "装备挑战令 [|cffffcc00C|r]",
        "Hotkey": "C",
        "Ubertip": (
            "第 4 波解锁。向魔法宝库购买后立即召唤装备首领，"
            "击杀必掉两件高品质装备。|n|cff999999训练场同时只能存在一名首领。|r"
        ),
    },
    {
        "customId": "I003",
        "baseId": "pres",
        "Name": "天赋挑战令",
        "class": "Permanent",
        "Art": r"ReplaceableTextures\CommandButtons\BTNTomeOfRetraining.blp",
        "goldcost": 1500,
        "lumbercost": 0,
        "sellable": 1,
        "pawnable": 0,
        "Tip": "天赋挑战令 [|cffffcc00V|r]",
        "Hotkey": "V",
        "Ubertip": (
            "第 6 波解锁。向魔法宝库购买后立即召唤天赋首领，"
            "击杀后全员获得金卡天赋三选一。|n|cff999999训练场同时只能存在一名首领。|r"
        ),
    },
]


# 原生装备物品与吞噬丹/宠物：由 items_cfg.lua 生成，保证 Lua 配置与物编 rawcode 一致
ITEMS_CFG_PATH = PROJECT_ROOT / "scripts" / "config" / "items_cfg.lua"

STAT_LABELS = {
    "dmg": "攻击", "hp": "生命", "armor": "护甲", "spd": "移速",
    "str": "力量", "agi": "敏捷", "int": "智力",
    "crit": "物暴", "critDmg": "物暴伤", "spellCrit": "法暴", "spellCritDmg": "法暴伤",
    "cdr": "冷却缩减", "leech": "吸血", "thorn": "反伤",
    "cleave": "顺劈", "split": "分裂箭", "regen": "每秒回复",
}


def _split_top_level_tables(block):
    """按顶层花括号切分 Lua 表条目（字符串内的括号不计数）。"""
    tables = []
    depth = 0
    start = None
    in_str = False
    esc = False
    for i, ch in enumerate(block):
        if in_str:
            if esc:
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == '"':
                in_str = False
            continue
        if ch == '"':
            in_str = True
        elif ch == "{":
            if depth == 0:
                start = i
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0 and start is not None:
                tables.append(block[start:i + 1])
                start = None
    return tables


def _field_str(block, name):
    m = re.search(rf'\b{name}\s*=\s*"([^"]*)"', block)
    return m.group(1) if m else None


def _field_num(block, name):
    m = re.search(rf'\b{name}\s*=\s*(-?\d+(?:\.\d+)?)', block)
    return m.group(1) if m else None


def load_equip_item_records():
    """解析 items_cfg.lua，生成 54 条原生装备物品记录。"""
    text = ITEMS_CFG_PATH.read_text(encoding="utf-8")

    map_match = re.search(r"ItemsConfig\.itemTypeIds\s*=\s*\{(.*?)\n\}", text, re.S)
    if not map_match:
        raise RuntimeError("items_cfg.lua 中未找到 ItemsConfig.itemTypeIds")
    type_ids = dict(re.findall(r'(\w+)\s*=\s*"(E\d{3})"', map_match.group(1)))

    items_match = re.search(r"ItemsConfig\.items\s*=\s*\{(.*?)\n---@type table<string, table>",
                            text, re.S)
    if not items_match:
        raise RuntimeError("items_cfg.lua 中未找到 ItemsConfig.items")
    item_blocks = _split_top_level_tables(items_match.group(1))

    records = []
    seen_type_ids = set()
    for block in item_blocks:
        cfg_id = _field_str(block, "id")
        name = _field_str(block, "name")
        rarity = _field_num(block, "rarity")
        icon = re.search(r'icon\s*=\s*ICON\s*\.\.\s*"([^"]+)"', block)
        if cfg_id is None or name is None or rarity is None or icon is None:
            raise RuntimeError(f"装备条目解析失败: {block[:120]}")
        type_id = type_ids.get(cfg_id)
        if type_id is None:
            raise RuntimeError(f"装备 {cfg_id} 缺少 itemTypeIds 映射")
        if type_id in seen_type_ids:
            raise RuntimeError(f"物品类型 ID 重复: {type_id}")
        seen_type_ids.add(type_id)

        stats_block = re.search(r"stats\s*=\s*\{(.*?)\}", block, re.S)
        stat_parts = []
        if stats_block:
            for key, val in re.findall(r"(\w+)\s*=\s*(-?\d+(?:\.\d+)?)", stats_block.group(1)):
                label = STAT_LABELS.get(key, key)
                suffix = "%" if key in ("crit", "critDmg", "spellCrit", "spellCritDmg",
                                        "cdr", "leech", "cleave") else ""
                stat_parts.append(f"{label}+{val}{suffix}")
        enchant = _field_str(block, "enchant")
        if enchant:
            stat_parts.append(f"附魔:{enchant}")

        ubertip = "基础属性：" + ("  ".join(stat_parts) if stat_parts else "无")
        ubertip += "|n在装备宠物处可升星 / 洗炼 / 合成 / 吞噬。"

        records.append({
            "customId": type_id,
            "baseId": "rat6",
            "Name": name,
            "Art": "ReplaceableTextures\\CommandButtons\\" + icon.group(1),
            "class": "Permanent",
            "Level": int(float(rarity)),
            "oldLevel": int(float(rarity)),
            "goldcost": 0,
            "lumbercost": 0,
            "sellable": 0,
            "pawnable": 0,
            "droppable": 1,
            "drop": 0,
            "usable": 0,
            "perishable": 0,
            "pickRandom": 0,
            "powerup": 0,
            "morph": 0,
            "stockMax": 0,
            "stockRegen": 0,
            "stockStart": 0,
            "abilList": "jne0",
            "Tip": name,
            "Ubertip": ubertip,
            "Description": "装备",
        })

    expected = set(type_ids.values())
    if seen_type_ids != expected:
        raise RuntimeError(
            f"装备与 itemTypeIds 数量不一致: items={len(seen_type_ids)} map={len(expected)}")
    if len(records) != 54:
        raise RuntimeError(f"装备物品记录数应为 54，实际 {len(records)}")
    return records


EQUIP_ITEM_RECORDS = load_equip_item_records()

DEVOUR_PILL_RECORD = {
    "customId": "E000",
    "baseId": "rat6",
    "Name": "吞噬丹",
    "Art": r"ReplaceableTextures\CommandButtons\BTNOrbOfDarkness.blp",
    "class": "Charged",
    "Level": 1,
    "oldLevel": 1,
    "goldcost": 0,
    "lumbercost": 0,
    "sellable": 0,
    "pawnable": 0,
    "droppable": 1,
    "drop": 0,
    "usable": 0,
    "perishable": 0,
    "pickRandom": 0,
    "powerup": 0,
    "morph": 0,
    "stockMax": 0,
    "stockRegen": 0,
    "stockStart": 0,
    "abilList": "jne0",
    "uses": 1,
    "Tip": "吞噬丹",
    "Ubertip": "在装备宠物处消耗：永久吞噬一件装备的属性与技能，装备不再占用装备栏。",
    "Description": "吞噬丹",
}

PET_UNIT_RECORD = {
    "customId": "npet",
    "baseId": "nshe",
    "Name": "装备宠物",
    "Propernames": "装备宠物",
    "nameCount": 1,
    "EditorSuffix": "装备",
    "race": "critters",
    "useClickHelper": 1,
    "goldcost": 0,
    "lumbercost": 0,
    "fused": 0,
    "HP": 50000,
    "def": 100,
    "spd": 0,
    "minSpd": 0,
    "maxSpd": 0,
    "canFlee": 0,
    "canSleep": 0,
    "dropItems": 0,
    "hostilePal": 0,
    "bountyplus": 0,
    "points": 0,
    "Requires": "_",
    "Requires1": "_",
    "Requires2": "_",
    "modelScale": 1.2,
    "Art": r"ReplaceableTextures\CommandButtons\BTNSheep.blp",
    "Tip": "装备宠物",
    "Ubertip": "选中后打开装备养成与吞噬图鉴。",
    "Description": "装备宠物",
}

NOOP_ITEM_ABILITY = {
    "customId": "jne0",
    "baseId": "AIat",
    "Name": "装备载体",
    "EditorSuffix": "(装备)",
    "item": 1,
    "hero": 0,
    "race": "other",
    "levels": 1,
    "Art": "None",
    "TargetArt": "None",
    "CasterArt": "None",
    "Targetattach": "None",
    "Casterattach": "None",
    "Tip1": "装备载体",
    "Ubertip1": "占位被动，不提供任何属性。",
    "Cool1": 0,
    "Cost1": 0,
    "DataA1": 0,
}


def build_header_map(ws):
    """解析第 1 行表头中的 [fieldKey] 到列序号映射。"""
    col_map = {}
    for col_idx in range(1, ws.max_column + 1):
        val = ws.cell(row=1, column=col_idx).value
        if not val:
            continue
        m = re.search(r"\[([^\]]+)\]", str(val))
        if m:
            col_map[m.group(1)] = col_idx
    return col_map


def ensure_column(ws, field_key, display_name):
    """确保工作表存在指定字段列（不存在时在首个空列写入表头，供新增字段如 Levels 使用）。"""
    col_map = build_header_map(ws)
    if field_key in col_map:
        return col_map[field_key]
    new_col = ws.max_column + 1
    ws.cell(row=1, column=new_col).value = f"{display_name}\n[{field_key}]"
    return new_col


def upsert_rows(ws, records):
    """按 customId 幂等写入或更新指定工作表行。"""
    col_map = build_header_map(ws)
    id_col = col_map.get("customId", 1)

    existing_rows = {}
    last_non_empty = 1
    for row_idx in range(2, ws.max_row + 1):
        cid = ws.cell(row=row_idx, column=id_col).value
        if cid not in (None, ""):
            existing_rows[str(cid)] = row_idx
            last_non_empty = row_idx

    for rec in records:
        cid = rec["customId"]
        target_row = existing_rows.get(cid)
        if target_row is None:
            last_non_empty += 1
            target_row = last_non_empty
            existing_rows[cid] = target_row

        missing = [k for k in rec if k not in col_map]
        if missing:
            raise KeyError(f"工作表 {ws.title} 缺少列: {missing}")

        for field, value in rec.items():
            ws.cell(row=target_row, column=col_map[field]).value = value

        print(f"[{ws.title}] 已更新行 {target_row}: {cid} ({rec.get('Name', '')})")


def normalize_xlsx_with_excel(path):
    """openpyxl 保存的 inlineStr 结构 xlsx2slk 无法解析，用 Excel 另存一次恢复标准结构。"""
    ps = (
        "$ErrorActionPreference='Stop';"
        f"$p='{path}';"
        "$x=New-Object -ComObject Excel.Application;"
        "$x.Visible=$false;$x.DisplayAlerts=$false;"
        "$wb=$x.Workbooks.Open($p);$wb.Save();$wb.Close($false);$x.Quit()"
    )
    try:
        subprocess.run(
            ["powershell", "-NoProfile", "-Command", ps],
            check=True, capture_output=True, text=True,
        )
        print("已用 Excel 规范化 xlsx（保证 xlsx2slk 可解析）")
    except Exception as exc:
        print(f"警告: Excel 规范化失败，xlsx2slk 可能无法解析: {exc}", file=sys.stderr)


def main():
    if not XLSX_PATH.exists():
        print(f"未找到物编表格: {XLSX_PATH}", file=sys.stderr)
        return 1

    wb = openpyxl.load_workbook(XLSX_PATH)
    unit_ws = wb["单位"]
    ensure_column(unit_ws, "Levels", "等级上限 - 英雄")
    upsert_rows(unit_ws, UNIT_RECORDS + [PET_UNIT_RECORD])
    upsert_rows(wb["技能"], SKILL_RECORDS + [NOOP_ITEM_ABILITY])
    upsert_rows(wb["物品"], ITEM_RECORDS + [DEVOUR_PILL_RECORD] + EQUIP_ITEM_RECORDS)
    wb.save(XLSX_PATH)
    print(f"已保存物编表格: {XLSX_PATH}")
    normalize_xlsx_with_excel(XLSX_PATH)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
