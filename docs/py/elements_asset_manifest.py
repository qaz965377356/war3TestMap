from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "docs" / "art" / "elements"
RESOURCE_ROOT = ROOT / "map" / "resource"
OUT = RESOURCE_ROOT / "elements"

TEXTURE_BLPS = (
    "ElemFire.blp",
    "ElemFrost.blp",
    "ElemWater.blp",
    "ElemThunder.blp",
    "ElemLight.blp",
    "ElemReactRing.blp",
    "ElemSpark.blp",
)

MODEL_MDXS = (
    "ElementMarkFire.mdx",
    "ElementMarkFrost.mdx",
    "ElementMarkWater.mdx",
    "ElementMarkThunder.mdx",
    "ElementMarkLight.mdx",
    "ElementEnchantFire.mdx",
    "ElementEnchantFrost.mdx",
    "ElementEnchantWater.mdx",
    "ElementEnchantThunder.mdx",
    "ElementEnchantLight.mdx",
    "ElementReactBurst.mdx",
)

GAME_PATHS = (
    tuple(f"elements\\textures\\{name}" for name in TEXTURE_BLPS)
    + tuple(f"elements\\models\\{name}" for name in MODEL_MDXS)
)


def is_elements_managed_import(norm_path: str) -> bool:
    return norm_path.lower().startswith("elements\\")


assert len(TEXTURE_BLPS) == 7
assert len(MODEL_MDXS) == 11
assert len(GAME_PATHS) == 18
