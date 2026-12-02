from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "docs" / "art" / "vela"
OUT = ROOT / "map" / "resource" / "vela"
ELEMENTS = ("Fire", "Frost", "Thunder")

ICON_BLPS = tuple(
    f"{prefix}Vela{kind}{element}.blp"
    for kind in ("Burst", "Nova")
    for element in ELEMENTS
    for prefix in ("BTN", "DISBTN")
) + (
    "BTNVelaShift.blp",
    "DISBTNVelaShift.blp",
    "BTNVelaPrismStorm.blp",
    "DISBTNVelaPrismStorm.blp",
    "VelaElementFire.blp",
    "VelaElementFrost.blp",
    "VelaElementThunder.blp",
    "VelaPrism.blp",
)
TEXTURE_BLPS = (
    "VelaOrbFire.blp",
    "VelaOrbFrost.blp",
    "VelaOrbThunder.blp",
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
    tuple(f"vela\\icons\\{name}" for name in ICON_BLPS)
    + tuple(f"vela\\textures\\{name}" for name in TEXTURE_BLPS)
    + tuple(f"vela\\models\\{name}" for name in MODEL_MDXS)
)

assert len(ICON_BLPS) == 20
assert len(TEXTURE_BLPS) == 9
assert len(MODEL_MDXS) == 9
assert len(GAME_PATHS) == 38
