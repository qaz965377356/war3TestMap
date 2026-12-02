from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "docs" / "art" / "vela"
RESOURCE_ROOT = ROOT / "map" / "resource"
OUT = RESOURCE_ROOT / "vela"
ELEMENTS = ("Fire", "Frost", "Thunder")

ACTIVE_ICON_BLPS = tuple(
    f"BTNVela{kind}{element}.blp"
    for kind in ("Burst", "Nova")
    for element in ELEMENTS
) + (
    "BTNVelaShift.blp",
    "BTNVelaPrismStorm.blp",
)
DISABLED_ICON_BLPS = tuple(f"DIS{name}" for name in ACTIVE_ICON_BLPS)
HUD_ICON_BLPS = (
    "VelaElementFire.blp",
    "VelaElementFrost.blp",
    "VelaElementThunder.blp",
    "VelaPrism.blp",
)
ICON_BLPS = ACTIVE_ICON_BLPS + DISABLED_ICON_BLPS + HUD_ICON_BLPS

ICON_GAME_PATHS = (
    tuple(f"vela\\icons\\{name}" for name in ACTIVE_ICON_BLPS)
    + tuple(f"ReplaceableTextures\\CommandButtonsDisabled\\{name}" for name in DISABLED_ICON_BLPS)
    + tuple(f"vela\\icons\\{name}" for name in HUD_ICON_BLPS)
)

TEXTURE_BLPS = (
    "VelaOrb.blp",
    "VelaRunes.blp",
    "VelaNova.blp",
    "VelaPrism.blp",
    "VelaBloomFire.blp",
    "VelaBloomFrost.blp",
    "VelaBloomThunder.blp",
)
MODEL_MDXS = (
    "VelaOrbFire.mdx",
    "VelaOrbFrost.mdx",
    "VelaOrbThunder.mdx",
    "VelaRuneRing.mdx",
    "VelaNovaRing.mdx",
    "VelaPrismArray.mdx",
    "VelaBloomFire.mdx",
    "VelaBloomFrost.mdx",
    "VelaBloomThunder.mdx",
)
GAME_PATHS = (
    ICON_GAME_PATHS
    + tuple(f"vela\\textures\\{name}" for name in TEXTURE_BLPS)
    + tuple(f"vela\\models\\{name}" for name in MODEL_MDXS)
)


def icon_resource_path(game_path: str) -> Path:
    return RESOURCE_ROOT / game_path.replace("\\", "/")


def is_vela_managed_import(norm_path: str) -> bool:
    low = norm_path.lower()
    return low.startswith("vela\\") or low.startswith(
        "replaceabletextures\\commandbuttonsdisabled\\disbtnvela"
    )


assert len(ACTIVE_ICON_BLPS) == 8
assert len(DISABLED_ICON_BLPS) == 8
assert len(HUD_ICON_BLPS) == 4
assert len(ICON_BLPS) == 20
assert len(ICON_GAME_PATHS) == 20
assert len(TEXTURE_BLPS) == 7
assert len(MODEL_MDXS) == 9
assert len(GAME_PATHS) == 36
