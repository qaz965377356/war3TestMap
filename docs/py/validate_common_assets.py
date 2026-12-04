#!/usr/bin/env python3
"""通用 War3 1.27a 素材库全量自动化门禁校验。"""

from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common_library_manifest import ART_DIR, ICON_SPECS, LIB_ROOT, MODEL_SPECS, TEXTURE_SPECS
from war3_art_lib import (
    decode_and_verify_blp1,
    find_war3mdlx,
    parse_mdl,
    validate_mdx_roundtrip,
)


def validate() -> None:
    war3mdlx = find_war3mdlx()

    # 1. 目录卫生：成品资源目录只允许 .blp 与 .mdx
    for sub in ("common", "ReplaceableTextures"):
        sub_dir = LIB_ROOT / sub
        assert sub_dir.is_dir(), f"缺少成品目录: {sub_dir}"
        for p in sub_dir.rglob("*"):
            if not p.is_file():
                continue
            assert p.suffix.lower() in (".blp", ".mdx"), f"成品目录存在非法文件: {p}"
            if p.name.startswith("DISBTN"):
                assert p.parent.name == "CommandButtonsDisabled", f"DISBTN 必须在 CommandButtonsDisabled 目录: {p}"

    # 2. 校验 16 套图标（32 张 BLP1）
    for sp in ICON_SPECS:
        iid = sp["id"]
        btn_blp = LIB_ROOT / "common" / "icons" / f"BTN{iid}.blp"
        dis_blp = LIB_ROOT / "ReplaceableTextures" / "CommandButtonsDisabled" / f"DISBTN{iid}.blp"
        btn_png = ART_DIR / "icons" / "final" / f"BTN{iid}.png"
        dis_png = ART_DIR / "icons" / "final" / f"DISBTN{iid}.png"
        for p in (btn_blp, dis_blp, btn_png, dis_png):
            assert p.is_file(), f"缺少图标文件: {p}"
        decode_and_verify_blp1(btn_blp, Image.open(btn_png).convert("RGBA"))
        decode_and_verify_blp1(dis_blp, Image.open(dis_png).convert("RGBA"))
        assert btn_blp.stat().st_size <= 8192, f"{btn_blp.name} 超体积上限: {btn_blp.stat().st_size}"
        assert dis_blp.stat().st_size <= 8192, f"{dis_blp.name} 超体积上限: {dis_blp.stat().st_size}"

    # 3. 校验 8 张共享纹理
    referenced_textures = set()
    for tname, tspec in TEXTURE_SPECS.items():
        blp_path = LIB_ROOT / "common" / "textures" / tname
        png_path = ART_DIR / "textures" / "final" / f"{Path(tname).stem}.png"
        assert blp_path.is_file() and png_path.is_file(), f"缺少纹理: {tname}"
        expected = Image.open(png_path).convert("RGBA")
        decode_and_verify_blp1(blp_path, expected)
        if tspec["mode"] == "additive":
            a_min, _ = expected.getchannel("A").getextrema()
            assert a_min == 0, f"{tname}: Additive 贴图缺少透明零点"
            for r, g, b, a in expected.getdata():
                if a == 0:
                    assert (r, g, b) == (0, 0, 0), f"{tname}: 透明区非纯黑 ({r},{g},{b})"

    # 4. 校验 19 个 MDX 800 往返与语义规范
    for sp in MODEL_SPECS:
        name = str(sp["name"])
        mdx_path = LIB_ROOT / "common" / "models" / f"{name}.mdx"
        mdl_path = ART_DIR / "mdl" / f"{name}.mdl"
        assert mdx_path.is_file() and mdl_path.is_file(), f"缺少模型: {name}"

        mdl_text = mdl_path.read_text(encoding="utf-8")
        mdl_parsed = parse_mdl(mdl_text)
        rt_parsed = validate_mdx_roundtrip(mdx_path, war3mdlx)

        assert rt_parsed["format_version"] == 800, name
        assert rt_parsed["triangles"] <= int(sp["max_tris"]), (name, rt_parsed["triangles"], sp["max_tris"])
        assert rt_parsed["geosets"] <= int(sp["max_geosets"]), (name, rt_parsed["geosets"], sp["max_geosets"])
        assert rt_parsed["bounds_radius"] > 0, name
        assert rt_parsed["textures"] == mdl_parsed["textures"], (name, rt_parsed["textures"], mdl_parsed["textures"])

        for tex in rt_parsed["textures"]:
            assert tex.startswith("common\\textures\\"), (name, tex)
            assert (LIB_ROOT / tex.replace("\\", "/")).is_file(), f"{name} 引用缺失贴图: {tex}"
            referenced_textures.add(Path(tex.replace("\\", "/")).name)

        # 序列检查
        seqs = rt_parsed["sequences"]
        assert [s[0] for s in seqs] == ["Birth", "Stand", "Death"], (name, seqs)
        assert seqs[0][3] is True and seqs[1][3] is False and seqs[2][3] is True, (name, seqs)
        last_end = max(s[2] for s in seqs)

        # 骨骼与关键帧不越界
        for bname in sp["bones"]:
            assert bname in rt_parsed["bones"], f"{name} 缺少骨骼 {bname}: {list(rt_parsed['bones'].keys())}"
        all_times = [t for tr in rt_parsed["bones"].values() for lst in tr.values() for t in lst]
        if all_times:
            assert max(all_times) <= last_end, (name, max(all_times), last_end)

        # vfx_pack 需有 UV 流动与 Layer Alpha 淡入淡出
        if sp["pack"] == "vfx_pack":
            assert "TextureAnims" in mdl_text, f"{name}: 缺少 TextureAnims"
            assert len(rt_parsed["alpha_times"]) >= 3, f"{name}: 缺少 Layer Alpha 淡入淡出"
            assert max(rt_parsed["alpha_times"]) <= last_end, f"{name}: Alpha 超界"

        # 地面抬高防穿模
        if sp["ground_lift"]:
            assert rt_parsed["min_z"] >= 10.0, f"{name}: min_z={rt_parsed['min_z']} < 10"

        # 挂点与碰撞体
        for att in sp["require_attachments"]:
            assert f'Attachment "{att}"' in mdl_text, f"{name}: 缺少挂点 {att}"
        if sp["require_collision"]:
            assert "CollisionShape " in mdl_text, f"{name}: 缺少 CollisionShape"

    assert referenced_textures == set(TEXTURE_SPECS.keys()), (referenced_textures, set(TEXTURE_SPECS.keys()))

    # 5. 清单与图鉴检查
    manifest_path = LIB_ROOT / "manifest.json"
    catalog_path = LIB_ROOT / "catalog.html"
    assert manifest_path.is_file() and catalog_path.is_file(), "缺少 manifest.json 或 catalog.html"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    assert len(manifest["icons"]) == len(ICON_SPECS)
    assert len(manifest["models"]) == len(MODEL_SPECS)

    icon_kb = sum(p.stat().st_size for p in (LIB_ROOT / "common" / "icons").glob("*.blp")) / 1024.0
    dis_kb = sum(p.stat().st_size for p in (LIB_ROOT / "ReplaceableTextures" / "CommandButtonsDisabled").glob("*.blp")) / 1024.0
    tex_kb = sum(p.stat().st_size for p in (LIB_ROOT / "common" / "textures").glob("*.blp")) / 1024.0
    mdx_kb = sum(p.stat().st_size for p in (LIB_ROOT / "common" / "models").glob("*.mdx")) / 1024.0
    print(
        f"[OK] 通用素材库校验通过: {len(ICON_SPECS)} 图标({icon_kb+dis_kb:.1f}KB), "
        f"{len(TEXTURE_SPECS)} 纹理({tex_kb:.1f}KB), {len(MODEL_SPECS)} MDX800({mdx_kb:.1f}KB), "
        f"总计 {icon_kb+dis_kb+tex_kb+mdx_kb:.1f}KB"
    )


if __name__ == "__main__":
    validate()
