#!/usr/bin/env python3

from pathlib import Path
import sys

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import mdx800_codec as codec
from war3_art_lib import (
    decode_and_verify_blp1,
    disabled_icon_game_path,
    find_war3mdlx,
    parse_mdl,
    validate_mdx_roundtrip,
)
from warlord_asset_manifest import (
    ACTIVE_ICON_BLPS,
    ART,
    GAME_PATHS,
    ICON_GAME_PATHS,
    MODEL_MDXS,
    OUT,
    RESOURCE_ROOT,
    ROOT,
    TEXTURE_BLPS,
    icon_resource_path,
)


def _check_sequences_and_bones(name: str, parsed: dict) -> None:
    bones = parsed["bones"]
    assert "Bone_Root" in bones and "Bone_Layer" in bones, f"{name}: 必须包含核心骨骼 Bone_Root + Bone_Layer，实际 {list(bones.keys())}"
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
        assert gp.lower() in entry_set, f"imp.ini 缺少破军资源: {gp}"


def _check_hygiene() -> None:
    for p in OUT.rglob("*"):
        if not p.is_file():
            continue
        assert p.suffix.lower() in (".blp", ".mdx"), f"map/resource/warlord 存在非法中间文件: {p}"
        assert not p.name.startswith(("DISBTN", "DISPASBTN")), f"禁用图标不得留在 warlord/ 目录: {p}"
    for gp in ICON_GAME_PATHS:
        p = icon_resource_path(gp)
        assert p.is_file(), f"缺少图标: {p}"
        expected = Image.open(ART / "icons" / "final" / f"{p.stem}.png").convert("RGBA")
        decode_and_verify_blp1(p, expected)
        assert p.stat().st_size <= 8192, f"{p.name}: 图标体积超限 ({p.stat().st_size} bytes)"
    for active_btn in ACTIVE_ICON_BLPS:
        dis_rel = disabled_icon_game_path(active_btn)
        assert (RESOURCE_ROOT / dis_rel.replace("\\", "/")).is_file(), f"缺少禁用图标: {dis_rel}"


def validate():
    try:
        war3mdlx = find_war3mdlx()
    except FileNotFoundError:
        war3mdlx = None

    referenced_textures = set()

    for mdx_name in MODEL_MDXS:
        stem = mdx_name[:-4]
        mdx_path = OUT / "models" / mdx_name
        mdl_path = ART / "mdl" / f"{stem}.mdl"
        assert mdx_path.is_file(), f"缺少 MDX: {mdx_path}"
        assert mdl_path.is_file(), f"缺少 MDL: {mdl_path}"

        mdl_text = mdl_path.read_text(encoding="utf-8")
        mdl_parsed = parse_mdl(mdl_text)
        bin_parsed = codec.parse_mdx_binary(mdx_path.read_bytes())
        rt_parsed = validate_mdx_roundtrip(mdx_path, war3mdlx) if war3mdlx else bin_parsed

        assert rt_parsed["format_version"] == 800, stem
        assert 1 <= rt_parsed["triangles"] <= 1600, (stem, rt_parsed["triangles"])
        assert 1 <= rt_parsed["geosets"] <= 4, (stem, rt_parsed["geosets"])
        assert rt_parsed["bounds_radius"] > 0, (stem, rt_parsed["bounds_radius"])
        assert rt_parsed["textures"] == mdl_parsed["textures"], (stem, rt_parsed["textures"], mdl_parsed["textures"])

        for tex in rt_parsed["textures"]:
            assert tex.startswith("warlord\\textures\\"), (stem, tex)
            referenced_textures.add(tex)

        _check_sequences_and_bones(stem, rt_parsed)
        assert "TextureAnims" in mdl_text, f"{stem}: 缺少 UV 流动 TextureAnims"

        if stem == "WarlordChargePreview":
            assert bin_parsed["min_z"] >= 10.0, f"{stem}: 地面预览 min_z 应 >= 10, 实际 {bin_parsed['min_z']}"

    expected_tex_paths = {f"warlord\\textures\\{t}" for t in TEXTURE_BLPS}
    assert referenced_textures == expected_tex_paths, (referenced_textures, expected_tex_paths)
    for tex in TEXTURE_BLPS:
        blp_path = OUT / "textures" / tex
        expected = Image.open(ART / "textures" / "final" / f"{tex[:-4]}.png").convert("RGBA")
        decode_and_verify_blp1(blp_path, expected)

    _check_hygiene()
    _check_imp_ini()

    icon_kb = sum(icon_resource_path(p).stat().st_size for p in ICON_GAME_PATHS) / 1024.0
    tex_kb = sum((OUT / "textures" / t).stat().st_size for t in TEXTURE_BLPS) / 1024.0
    mdx_kb = sum((OUT / "models" / m).stat().st_size for m in MODEL_MDXS) / 1024.0
    mode = "war3mdlx+bin" if war3mdlx else "mdx800_codec"
    print(
        f"校验通过 ({mode}): {len(MODEL_MDXS)} MDX800 (多骨骼/Blend+Additive/爆发双粒子全绿), "
        f"{len(TEXTURE_BLPS)} 纹理 ({tex_kb:.1f}KB), {len(ICON_GAME_PATHS)} 图标 ({icon_kb:.1f}KB), "
        f"模型 {mdx_kb:.1f}KB, 资源包合计 {icon_kb + tex_kb + mdx_kb:.1f}KB"
    )


if __name__ == "__main__":
    validate()
