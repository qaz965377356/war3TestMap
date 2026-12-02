#!/usr/bin/env python3

from pathlib import Path
import re
import sys

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from vela_asset_manifest import (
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
from war3_art_lib import (
    decode_and_verify_blp1,
    disabled_icon_game_path,
    find_war3mdlx,
    parse_mdl,
    validate_mdx_roundtrip,
)


def _check_keyframes_in_sequences(name: str, parsed: dict) -> None:
    bones = parsed["bones"]
    assert list(bones.keys()) == ["Bone_Root"], f"{name}: 骨骼名必须仅为 Bone_Root，实际为 {list(bones.keys())}"
    tracks = bones["Bone_Root"]
    all_times = sorted(set(tracks["Rotation"]) | set(tracks["Scaling"]) | set(tracks["Translation"]))
    assert all_times, f"{name}: 没有任何骨骼关键帧"

    sequences = parsed["sequences"]
    names = [s[0] for s in sequences]
    assert names == ["Birth", "Stand", "Death"], f"{name}: 序列列表异常 {names}"
    assert sequences[0][3] is True, f"{name}: Birth 应为 NonLooping"
    assert sequences[1][3] is False, f"{name}: Stand 应为循环序列"
    assert sequences[2][3] is True, f"{name}: Death 应为 NonLooping"

    for seq_name, start, end, _ in sequences:
        in_range = [t for t in all_times if start <= t <= end]
        assert len(in_range) >= 2, f"{name}: 序列 {seq_name} [{start}, {end}] 内关键帧不足 ({in_range})"

    last_end = max(s[2] for s in sequences)
    assert max(all_times) <= last_end, f"{name}: 存在超出最后序列末尾的关键帧 ({max(all_times)} > {last_end})"

    alpha_times = parsed["alpha_times"]
    assert len(alpha_times) >= 3, f"{name}: 缺少 Layer Alpha 淡入淡出关键帧 ({alpha_times})"
    assert max(alpha_times) <= last_end, f"{name}: Layer Alpha 超出序列末尾 ({max(alpha_times)} > {last_end})"


def _load_lua_radii() -> dict:
    lua_text = (ROOT / "scripts" / "modules" / "skills" / "hero_vela.lua").read_text(encoding="utf-8")
    rune_m = re.search(r"local\s+RUNE_RING_RADIUS\s*=\s*([0-9.]+)", lua_text)
    nova_m = re.search(r"local\s+NOVA_RING_RADIUS\s*=\s*([0-9.]+)", lua_text)
    prism_m = re.search(r"local\s+PRISM_ARRAY_RADIUS\s*=\s*([0-9.]+)", lua_text)
    bloom_m = re.search(
        r"local\s+BLOOM_RADIUS\s*=\s*\{\s*fire\s*=\s*([0-9.]+)\s*,\s*frost\s*=\s*([0-9.]+)\s*,\s*thunder\s*=\s*([0-9.]+)\s*\}",
        lua_text,
    )
    assert all((rune_m, nova_m, prism_m, bloom_m)), "无法从 hero_vela.lua 解析范围半径常量"
    return {
        "VelaRuneRing": float(rune_m.group(1)),
        "VelaNovaRing": float(nova_m.group(1)),
        "VelaPrismArray": float(prism_m.group(1)),
        "VelaBloomFire": float(bloom_m.group(1)),
        "VelaBloomFrost": float(bloom_m.group(2)),
        "VelaBloomThunder": float(bloom_m.group(3)),
    }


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
        assert gp.lower() in entry_set, f"imp.ini 缺少资源: {gp}"
    stale_vela = [
        e for e in entries
        if (e.lower().startswith("vela\\") or e.lower().startswith("replaceabletextures\\commandbuttonsdisabled\\disbtnvela"))
        and e.lower() not in {g.lower() for g in GAME_PATHS}
    ]
    assert not stale_vela, f"imp.ini 存在废弃的维拉残留条目: {stale_vela}"


def _check_resource_hygiene() -> None:
    for p in OUT.rglob("*"):
        if not p.is_file():
            continue
        assert p.suffix.lower() in (".blp", ".mdx"), f"map/resource/vela 存在非法中间文件: {p}"
        assert not p.name.startswith("DISBTN"), f"DISBTN 不得留在 vela/ 目录: {p}"
    for game_path in ICON_GAME_PATHS:
        p = icon_resource_path(game_path)
        assert p.is_file(), f"缺少图标文件: {p}"
        expected = Image.open(ART / "icons" / "final" / f"{p.stem}.png").convert("RGBA")
        decode_and_verify_blp1(p, expected)
        assert p.stat().st_size <= 8192, f"{p.name}: 图标体积超限 ({p.stat().st_size} bytes > 8192)"
    for active_btn in ACTIVE_ICON_BLPS:
        dis_rel = disabled_icon_game_path(active_btn)
        assert (RESOURCE_ROOT / dis_rel.replace("\\", "/")).is_file(), f"缺少对应禁用图标: {dis_rel}"


def validate():
    war3mdlx = find_war3mdlx()
    lua_radii = _load_lua_radii()
    parsed_by_name = {}
    referenced_textures = set()

    for mdx_name in MODEL_MDXS:
        stem = mdx_name[:-4]
        mdx_path = OUT / "models" / mdx_name
        mdl_path = ART / "mdl" / f"{stem}.mdl"
        assert mdx_path.is_file(), f"缺少 MDX: {mdx_path}"
        assert mdl_path.is_file(), f"缺少 MDL: {mdl_path}"
        assert len(mdx_path.read_bytes()) < 512_000, f"{mdx_name} 体积过大"

        mdl_parsed = parse_mdl(mdl_path.read_text(encoding="utf-8"))
        rt_parsed = validate_mdx_roundtrip(mdx_path, war3mdlx)
        parsed_by_name[stem] = rt_parsed

        assert rt_parsed["format_version"] == 800, stem
        assert rt_parsed["triangles"] <= 500, (stem, rt_parsed["triangles"])
        assert rt_parsed["geosets"] <= 2, (stem, rt_parsed["geosets"])
        assert rt_parsed["bounds_radius"] > 0, (stem, rt_parsed["bounds_radius"])
        assert rt_parsed["textures"] == mdl_parsed["textures"], (stem, rt_parsed["textures"], mdl_parsed["textures"])

        for tex in rt_parsed["textures"]:
            assert not tex.startswith(("/", "\\")) and ":" not in tex, (stem, tex)
            assert tex.startswith("vela\\textures\\"), (stem, tex)
            referenced_textures.add(tex)

        _check_keyframes_in_sequences(stem, rt_parsed)

        if stem in ("VelaRuneRing", "VelaNovaRing", "VelaPrismArray"):
            assert rt_parsed["min_z"] >= 10.0, f"{stem}: 地面法阵 min_z 应 >= 10 防穿模，实际 {rt_parsed['min_z']}"

        if stem in lua_radii:
            diff = abs(rt_parsed["max_xy_radius"] - lua_radii[stem])
            assert diff <= 0.5, (
                f"{stem}: MDL max_xy_radius={rt_parsed['max_xy_radius']:.2f} 与 hero_vela.lua={lua_radii[stem]} 不一致"
            )

    # 确认各模型动画没有串台（修复旧版全套用 VelaOrbFire 关键帧的问题）
    orb_times = parsed_by_name["VelaOrbFire"]["bones"]["Bone_Root"]["Scaling"]
    assert parsed_by_name["VelaBloomFire"]["bones"]["Bone_Root"]["Scaling"] != orb_times, "VelaBloomFire 与 VelaOrbFire 动画串台"
    assert parsed_by_name["VelaNovaRing"]["bones"]["Bone_Root"]["Scaling"] != orb_times, "VelaNovaRing 与 VelaOrbFire 动画串台"

    # 确认三法球共用白底贴图并通过 GeosetAnim ConstantColor 分别染色
    orb_colors = []
    for orb in ("VelaOrbFire", "VelaOrbFrost", "VelaOrbThunder"):
        p = parsed_by_name[orb]
        assert p["textures"] == ["vela\\textures\\VelaOrb.blp"], (orb, p["textures"])
        assert p["has_constant_color"] and p["has_geoset_anim"] and p["geoset_anim_colors"], (
            f"{orb}: 缺少 ConstantColor / GeosetAnim 染色"
        )
        orb_colors.append(p["geoset_anim_colors"][0])
    assert len(set(orb_colors)) == 3, f"三法球 GeosetAnim 颜色未区分: {orb_colors}"

    # 校验全部纹理存在、黑底预乘且像素无误
    expected_tex_paths = {f"vela\\textures\\{t}" for t in TEXTURE_BLPS}
    assert referenced_textures == expected_tex_paths, (referenced_textures, expected_tex_paths)
    for tex in TEXTURE_BLPS:
        blp_path = OUT / "textures" / tex
        expected = Image.open(ART / "textures" / "final" / f"{tex[:-4]}.png").convert("RGBA")
        decode_and_verify_blp1(blp_path, expected)
        px = list(expected.getdata())
        assert min(a for _, _, _, a in px) == 0, f"{tex}: alpha_min != 0"
        assert len({(r, g, b) for r, g, b, _ in px}) > 1, f"{tex}: unique_rgb <= 1"
        assert all((r, g, b) == (0, 0, 0) for r, g, b, a in px if a == 0), f"{tex}: alpha=0 处存在非黑 RGB"

    _check_resource_hygiene()
    _check_imp_ini()

    icon_kb = sum(icon_resource_path(p).stat().st_size for p in ICON_GAME_PATHS) / 1024.0
    assert icon_kb <= 100.0, f"20 张维拉图标总体积超限: {icon_kb:.1f}KB > 100.0KB"
    tex_kb = sum((OUT / "textures" / t).stat().st_size for t in TEXTURE_BLPS) / 1024.0
    mdx_kb = sum((OUT / "models" / m).stat().st_size for m in MODEL_MDXS) / 1024.0
    print(
        f"校验通过: {len(MODEL_MDXS)} MDX800 (全部通过 mdx2l 往返/独立动画/Alpha淡出/半径校验), "
        f"{len(TEXTURE_BLPS)} 纹理 ({tex_kb:.1f}KB), {len(ICON_GAME_PATHS)} 图标 ({icon_kb:.1f}KB), "
        f"模型总计 {mdx_kb:.1f}KB, 资源包合计 {icon_kb + tex_kb + mdx_kb:.1f}KB"
    )

    w3a_path = ROOT / "map" / "map" / "war3map.w3a"
    if w3a_path.is_file() and b"BTNVela" not in w3a_path.read_bytes():
        print(
            "[WARN] map/map/war3map.w3a 尚未包含 BTNVela* 静态物编图标；"
            "请在 Windows 运行 .\\tools\\xlsx2slk.exe -x .\\物编.xlsx -o .\\map\\map 后重新打包。"
        )


if __name__ == "__main__":
    validate()
