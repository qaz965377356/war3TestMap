from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "docs" / "art" / "dragonknight"
RESOURCE_ROOT = ROOT / "map" / "resource"
OUT = RESOURCE_ROOT / "dragonknight"

BTN_ICON_BLPS = (
    "BTNDragonLance.blp",
    "BTNDragonSweep.blp",
    "BTNDragonScale.blp",
    "BTNDragonSlash.blp",
    "BTNDragonBreath.blp",
    "BTNDragonMeteor.blp",
    "BTNDragonDomain.blp",
    "BTNDragonCataclysm.blp",
    "BTNDragonFormToggle.blp",
    "BTNDragonFormRevert.blp",
)
PAS_ICON_BLPS = (
    "PASBTNDragonBloodFurnace.blp",
)
ACTIVE_ICON_BLPS = BTN_ICON_BLPS + PAS_ICON_BLPS

DISABLED_ICON_BLPS = tuple(
    ("DISBTN" + name[3:]) if name.startswith("BTN") else ("DISPASBTN" + name[6:])
    for name in ACTIVE_ICON_BLPS
)

HUD_ICON_BLPS = (
    "DragonKnightHumanHud.blp",
    "DragonKnightDragonHud.blp",
)

ICON_BLPS = ACTIVE_ICON_BLPS + DISABLED_ICON_BLPS + HUD_ICON_BLPS

ICON_GAME_PATHS = (
    tuple(f"dragonknight\\icons\\{name}" for name in ACTIVE_ICON_BLPS)
    + tuple(f"ReplaceableTextures\\CommandButtonsDisabled\\{name}" for name in DISABLED_ICON_BLPS)
    + tuple(f"dragonknight\\icons\\{name}" for name in HUD_ICON_BLPS)
)

TEXTURE_BLPS = (
    "DragonFlameSlash.blp",
    "DragonBreathStream.blp",
    "DragonMeteorCore.blp",
    "DragonRuneAura.blp",
    "DragonEmber.blp",
    "DragonScorch.blp",
    "DragonSpark.blp",
    "DragonSmoke.blp",
)

MODEL_MDXS = (
    "DragonTransformBurst.mdx",
    "DragonLanceThrust.mdx",
    "DragonBreathCone.mdx",
    "DragonMeteorStrike.mdx",
    "DragonDomainAura.mdx",
    "DragonCataclysm.mdx",
)

GAME_PATHS = (
    ICON_GAME_PATHS
    + tuple(f"dragonknight\\textures\\{name}" for name in TEXTURE_BLPS)
    + tuple(f"dragonknight\\models\\{name}" for name in MODEL_MDXS)
)


def icon_resource_path(game_path: str) -> Path:
    return RESOURCE_ROOT / game_path.replace("\\", "/")


def is_dragonknight_managed_import(norm_path: str) -> bool:
    low = norm_path.lower()
    return (
        low.startswith("dragonknight\\")
        or low.startswith("replaceabletextures\\commandbuttonsdisabled\\disbtndragon")
        or low.startswith("replaceabletextures\\commandbuttonsdisabled\\dispasbtndragon")
    )


assert len(ACTIVE_ICON_BLPS) == 11
assert len(DISABLED_ICON_BLPS) == 11
assert len(HUD_ICON_BLPS) == 2
assert len(ICON_BLPS) == 24
assert len(ICON_GAME_PATHS) == 24
assert len(TEXTURE_BLPS) == 8
assert len(MODEL_MDXS) == 6
assert len(GAME_PATHS) == 38
