from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "docs" / "art" / "warlord"
RESOURCE_ROOT = ROOT / "map" / "resource"
OUT = RESOURCE_ROOT / "warlord"

BTN_ICON_BLPS = (
    "BTNWarlordChargeCleave.blp",
    "BTNWarlordLeapSlam.blp",
    "BTNWarlordBloodStance.blp",
    "BTNWarlordCataclysm.blp",
)
PAS_ICON_BLPS = (
    "PASBTNWarlordBloodArmor.blp",
)
ACTIVE_ICON_BLPS = BTN_ICON_BLPS + PAS_ICON_BLPS

DISABLED_ICON_BLPS = tuple(
    ("DISBTN" + name[3:]) if name.startswith("BTN") else ("DISPASBTN" + name[6:])
    for name in ACTIVE_ICON_BLPS
)

HUD_ICON_BLPS = (
    "WarlordBloodHud.blp",
    "WarlordChargeHud.blp",
)

ICON_BLPS = ACTIVE_ICON_BLPS + DISABLED_ICON_BLPS + HUD_ICON_BLPS

ICON_GAME_PATHS = (
    tuple(f"warlord\\icons\\{name}" for name in ACTIVE_ICON_BLPS)
    + tuple(f"ReplaceableTextures\\CommandButtonsDisabled\\{name}" for name in DISABLED_ICON_BLPS)
    + tuple(f"warlord\\icons\\{name}" for name in HUD_ICON_BLPS)
)

TEXTURE_BLPS = (
    "WarlordSlash.blp",
    "WarlordFissure.blp",
    "WarlordQuake.blp",
    "WarlordVortex.blp",
    "WarlordEmber.blp",
    "WarlordScorch.blp",
    "WarlordSpark.blp",
    "WarlordSmoke.blp",
)

MODEL_MDXS = (
    "WarlordChargeAura.mdx",
    "WarlordChargePreview.mdx",
    "WarlordCleaveArc.mdx",
    "WarlordQuakeRing.mdx",
    "WarlordCataclysm.mdx",
    "WarlordBloodAura.mdx",
)

GAME_PATHS = (
    ICON_GAME_PATHS
    + tuple(f"warlord\\textures\\{name}" for name in TEXTURE_BLPS)
    + tuple(f"warlord\\models\\{name}" for name in MODEL_MDXS)
)


def icon_resource_path(game_path: str) -> Path:
    return RESOURCE_ROOT / game_path.replace("\\", "/")


def is_warlord_managed_import(norm_path: str) -> bool:
    low = norm_path.lower()
    return (
        low.startswith("warlord\\")
        or low.startswith("replaceabletextures\\commandbuttonsdisabled\\disbtnwarlord")
        or low.startswith("replaceabletextures\\commandbuttonsdisabled\\dispasbtnwarlord")
    )


assert len(ACTIVE_ICON_BLPS) == 5
assert len(DISABLED_ICON_BLPS) == 5
assert len(HUD_ICON_BLPS) == 2
assert len(ICON_BLPS) == 12
assert len(ICON_GAME_PATHS) == 12
assert len(TEXTURE_BLPS) == 8
assert len(MODEL_MDXS) == 6
assert len(GAME_PATHS) == 26
