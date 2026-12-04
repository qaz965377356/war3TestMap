#!/usr/bin/env python3

from pathlib import Path
import sys

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from elements_asset_manifest import (
    ART,
    GAME_PATHS,
    MODEL_MDXS,
    OUT,
    ROOT,
    TEXTURE_BLPS,
)
from war3_art_lib import (
    decode_and_verify_blp1,
    find_war3mdlx,
    parse_mdl,
    validate_mdx_roundtrip,
)


def _check_sequences_and_bones(name: str, parsed: dict) -> None:
    bones = parsed["bones"]
    assert "Bone_Root" in bones and "Bone_Layer" in bones, f"{name}: 必须包含双骨骼 Bone_Root + Bone_Layer，实际 {list(bones.keys())}"
    sequences = parsed["sequences"]
    names = [s[0] for s in sequences]
    assert names == ["Birth", "Stand", "Death"], f"{name}: 序列异常 {names}"
    assert sequences[0][3] is True, f"{name}: Birth 应为 NonLooping"
    assert sequences[1][3] is False, f"{name}: Stand 应为循环序列"
    assert sequences[2][3] is True, f"{name}: Death 应为 NonLooping"

    all_times = set()
    for tracks in bones.values():
        for track_list in tracks.values():
            all_times.update(track_list)
    assert all_times, f"{name}: 骨骼缺少关键帧"
    last_end = max(s[2] for s in sequences)
    assert max(all_times) <= last_end, f"{name}: 存在越界关键帧 {max(all_times)} > {last_end}"

    alpha_times = parsed["alpha_times"]
    assert len(alpha_times) >= 3, f"{name}: 缺少 Layer Alpha 淡入淡出关键帧"
    assert max(alpha_times) <= last_end, f"{name}: Alpha 超出序列末尾"


def _check_persist_stand_alpha(stem: str, mdl_text: str) -> None:
    if stem == "ElementReactBurst":
        return
    # 确保常驻附着/附魔模型在 Stand 区间 (233..1200ms) Alpha 保持高亮
    assert "233: 0.96," in mdl_text and "1200: 0.96," in mdl_text, f"{stem}: 常驻模型 Stand 期 Alpha 未保持常亮"


def _check_imp_ini() -> None:
    imp_text = (ROOT / "map" / "table" / "imp.ini").read_text(encoding="utf-8")
    entries = []
    for line in imp_text.splitlines():
        s = line.strip()
        if s.startswith('"'):
            entries.append(s.rstrip(",").strip('"').replace("\\\\", "\\"))
    lowered = [e.lower() for e in entries]
    assert len(lowered) == len(set(lowered)), "imp.ini 存在重复路径"
    entry_set = set(lowered)
    for gp in GAME_PATHS:
        assert gp.lower() in entry_set, f"imp.ini 缺少元素特效资源: {gp}"


def _check_hygiene() -> None:
    for p in OUT.rglob("*"):
        if not p.is_file():
            continue
        assert p.suffix.lower() in (".blp", ".mdx"), f"map/resource/elements 存在非法中间文件: {p}"


def validate():
    war3mdlx = find_war3mdlx()
    referenced_textures = set()

    for mdx_name in MODEL_MDXS:
        stem = mdx_name[:-4]
        mdx_path = OUT / "models" / mdx_name
        mdl_path = ART / "mdl" / f"{stem}.mdl"
        assert mdx_path.is_file(), f"缺少 MDX: {mdx_path}"
        assert mdl_path.is_file(), f"缺少 MDL: {mdl_path}"

        mdl_text = mdl_path.read_text(encoding="utf-8")
        mdl_parsed = parse_mdl(mdl_text)
        rt_parsed = validate_mdx_roundtrip(mdx_path, war3mdlx)

        assert rt_parsed["format_version"] == 800, stem
        assert rt_parsed["triangles"] <= 500, (stem, rt_parsed["triangles"])
        assert rt_parsed["geosets"] <= 2, (stem, rt_parsed["geosets"])
        assert rt_parsed["bounds_radius"] > 0, (stem, rt_parsed["bounds_radius"])
        assert rt_parsed["textures"] == mdl_parsed["textures"], (stem, rt_parsed["textures"], mdl_parsed["textures"])

        for tex in rt_parsed["textures"]:
            assert tex.startswith("elements\\textures\\"), (stem, tex)
            referenced_textures.add(tex)

        _check_sequences_and_bones(stem, rt_parsed)
        _check_persist_stand_alpha(stem, mdl_text)
        assert "TextureAnims" in mdl_text, f"{stem}: 缺少 UV 流动 TextureAnims"

    expected_tex_paths = {f"elements\\textures\\{t}" for t in TEXTURE_BLPS}
    assert referenced_textures == expected_tex_paths, (referenced_textures, expected_tex_paths)
    for tex in TEXTURE_BLPS:
        blp_path = OUT / "textures" / tex
        expected = Image.open(ART / "textures" / "final" / f"{tex[:-4]}.png").convert("RGBA")
        decode_and_verify_blp1(blp_path, expected)

    _check_hygiene()
    _check_imp_ini()

    tex_kb = sum((OUT / "textures" / t).stat().st_size for t in TEXTURE_BLPS) / 1024.0
    mdx_kb = sum((OUT / "models" / m).stat().st_size for m in MODEL_MDXS) / 1024.0
    print(
        f"校验通过: {len(MODEL_MDXS)} MDX800 (双骨骼/UV流动/ParticleEmitter2 往返全绿), "
        f"{len(TEXTURE_BLPS)} 纹理 ({tex_kb:.1f}KB), 模型 {mdx_kb:.1f}KB, 资源包合计 {tex_kb + mdx_kb:.1f}KB"
    )


if __name__ == "__main__":
    validate()
