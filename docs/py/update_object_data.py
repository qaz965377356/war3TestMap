"""通过 物编.xlsx 幂等新增/更新自定义英雄 H000 与 4 个 ANcl 自定义技能 (A001~A004)。"""

from pathlib import Path
import re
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
    }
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
            "|n|cffffcc00冷却：22秒  耗蓝：100|r"
        ),
    },
]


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


def main():
    if not XLSX_PATH.exists():
        print(f"未找到物编表格: {XLSX_PATH}", file=sys.stderr)
        return 1

    wb = openpyxl.load_workbook(XLSX_PATH)
    upsert_rows(wb["单位"], UNIT_RECORDS)
    upsert_rows(wb["技能"], SKILL_RECORDS)
    wb.save(XLSX_PATH)
    print(f"已保存物编表格: {XLSX_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
