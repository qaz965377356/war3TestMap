#!/usr/bin/env python3
"""通用 War3 1.27a 素材库一键构建、索引/图鉴生成与门禁入口。"""

from __future__ import annotations

import argparse
import base64
import html
import io
import json
import subprocess
import sys
from pathlib import Path
from typing import Dict, List

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common_library_manifest import ART_DIR, ICON_SPECS, LIB_ROOT, MODEL_SPECS, PACKS, ROOT, TEXTURE_SPECS
from compose_common_previews import compose_all
from validate_common_assets import validate
from war3_art_lib import decode_blp1_to_rgba, find_blender, find_war3mdlx


def _png_data_uri(img: Image.Image, max_size: int = 160) -> str:
    thumb = img.convert("RGBA")
    thumb.thumbnail((max_size, max_size), Image.Resampling.LANCZOS)
    buf = io.BytesIO()
    thumb.save(buf, format="PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode("ascii")


def build_manifest_and_catalog() -> None:
    icons_data = []
    for sp in ICON_SPECS:
        iid = sp["id"]
        btn_rel = f"common\\icons\\BTN{iid}.blp"
        dis_rel = f"ReplaceableTextures\\CommandButtonsDisabled\\DISBTN{iid}.blp"
        btn_file = LIB_ROOT / btn_rel.replace("\\", "/")
        dis_file = LIB_ROOT / dis_rel.replace("\\", "/")
        icons_data.append({
            "id": iid,
            "zh": sp["zh"],
            "pack": sp["pack"],
            "cat": sp["cat"],
            "usage": sp["usage"],
            "game_path": btn_rel,
            "disabled_path": dis_rel,
            "files": [btn_rel, dis_rel],
            "size_bytes": btn_file.stat().st_size + dis_file.stat().st_size,
            "thumb": _png_data_uri(decode_blp1_to_rgba(btn_file), 128),
        })

    models_data = []
    for sp in MODEL_SPECS:
        name = str(sp["name"])
        mdx_rel = f"common\\models\\{name}.mdx"
        mdx_file = LIB_ROOT / mdx_rel.replace("\\", "/")
        deps = list(sp["textures"])
        prev_png = ART_DIR / "previews" / f"{name}.png"
        models_data.append({
            "name": name,
            "zh": sp["zh"],
            "pack": sp["pack"],
            "cat": sp["cat"],
            "usage": sp["usage"],
            "game_path": mdx_rel,
            "textures": deps,
            "files": [mdx_rel, *deps],
            "ref_radius": sp["ref_radius"],
            "size_bytes": mdx_file.stat().st_size,
            "thumb": _png_data_uri(Image.open(prev_png), 180) if prev_png.is_file() else "",
        })

    # 写入精简 manifest.json（不含 base64 缩略图，供 import CLI 读取）
    clean_manifest = {
        "version": 1,
        "packs": PACKS,
        "textures": [
            {"name": k, "game_path": f"common\\textures\\{k}", **v}
            for k, v in TEXTURE_SPECS.items()
        ],
        "icons": [{k: v for k, v in item.items() if k != "thumb"} for item in icons_data],
        "models": [{k: v for k, v in item.items() if k != "thumb"} for item in models_data],
    }
    (LIB_ROOT / "manifest.json").write_text(
        json.dumps(clean_manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )

    # 渲染自包含 catalog.html
    cards_html: List[str] = []
    for item in icons_data:
        lua_code = f'icon = [[{item["game_path"]}]]'
        cards_html.append(
            f'<div class="card" data-pack="{item["pack"]}" data-q="{html.escape(item["id"] + " " + item["zh"] + " " + item["cat"] + " " + item["usage"])}">'
            f'<div class="thumb"><img src="{item["thumb"]}" alt="{item["id"]}"></div>'
            f'<div class="meta">'
            f'<div class="badge">{html.escape(item["cat"])} · {item["size_bytes"]/1024:.1f}KB</div>'
            f'<h3>{html.escape(item["zh"])}</h3>'
            f'<div class="sub">{html.escape(item["id"])}</div>'
            f'<p>{html.escape(item["usage"])}</p>'
            f'<div class="actions">'
            f'<button onclick="copyText(\'{item["game_path"].replace(chr(92), chr(92)*2)}\', this)">复制路径</button>'
            f'<button onclick="copyText(\'{lua_code.replace(chr(92), chr(92)*2)}\', this)">复制 Lua</button>'
            f'</div></div></div>'
        )
    for item in models_data:
        if item["pack"] == "vfx_pack":
            lua_code = f'Bridge.Effect.timed([[{item["game_path"]}]], x, y, 0, {item["ref_radius"]:g} / {item["ref_radius"]:g}, 1.0)'
        else:
            lua_code = f'file = [[{item["game_path"]}]]'
        cards_html.append(
            f'<div class="card" data-pack="{item["pack"]}" data-q="{html.escape(item["name"] + " " + item["zh"] + " " + item["cat"] + " " + item["usage"])}">'
            f'<div class="thumb"><img src="{item["thumb"]}" alt="{item["name"]}"></div>'
            f'<div class="meta">'
            f'<div class="badge">{html.escape(item["cat"])} · R={int(item["ref_radius"])} · {item["size_bytes"]/1024:.1f}KB</div>'
            f'<h3>{html.escape(item["zh"])}</h3>'
            f'<div class="sub">{html.escape(item["name"])}</div>'
            f'<p>{html.escape(item["usage"])}</p>'
            f'<div class="actions">'
            f'<button onclick="copyText(\'{item["game_path"].replace(chr(92), chr(92)*2)}\', this)">复制路径</button>'
            f'<button onclick="copyText(\'{lua_code.replace(chr(92), chr(92)*2)}\', this)">复制 Lua</button>'
            f'</div></div></div>'
        )

    pack_buttons = ['<button class="tab active" onclick="filterPack(\'all\', this)">全部 (35)</button>']
    counts: Dict[str, int] = {}
    for x in icons_data + models_data:
        counts[x["pack"]] = counts.get(x["pack"], 0) + 1
    for pid, pinfo in PACKS.items():
        pack_buttons.append(
            f'<button class="tab" onclick="filterPack(\'{pid}\', this)">{html.escape(pinfo["name"])} ({counts.get(pid, 0)})</button>'
        )

    catalog_html = f"""<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<title>War3 通用美术素材库图鉴</title>
<style>
  :root {{ --bg:#0b0f17; --card:#141b28; --border:#273349; --gold:#e8be62; --text:#e8eef8; --muted:#95a4bc; }}
  * {{ box-sizing:border-box; }}
  body {{ margin:0; font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif; background:var(--bg); color:var(--text); padding:24px; }}
  header {{ max-width:1320px; margin:0 auto 20px; display:flex; flex-wrap:wrap; gap:14px; align-items:center; justify-content:space-between; }}
  h1 {{ margin:0; font-size:22px; color:var(--gold); }}
  .hint {{ color:var(--muted); font-size:13px; margin-top:4px; }}
  .toolbar {{ max-width:1320px; margin:0 auto 20px; display:flex; flex-wrap:wrap; gap:8px; align-items:center; }}
  .tab {{ background:#162032; color:var(--muted); border:1px solid var(--border); padding:7px 14px; border-radius:8px; cursor:pointer; font-size:13px; }}
  .tab.active {{ background:#26344d; color:var(--gold); border-color:var(--gold); }}
  input[type=search] {{ margin-left:auto; background:#111722; color:var(--text); border:1px solid var(--border); border-radius:8px; padding:8px 12px; width:260px; }}
  .grid {{ max-width:1320px; margin:0 auto; display:grid; grid-template-columns:repeat(auto-fill,minmax(265px,1fr)); gap:14px; }}
  .card {{ background:var(--card); border:1px solid var(--border); border-radius:10px; overflow:hidden; display:flex; flex-direction:column; }}
  .thumb {{ height:168px; background:#070a10; display:flex; align-items:center; justify-content:center; border-bottom:1px solid var(--border); }}
  .thumb img {{ max-width:92%; max-height:92%; object-fit:contain; }}
  .meta {{ padding:12px; display:flex; flex-direction:column; flex:1; }}
  .badge {{ font-size:11px; color:var(--gold); margin-bottom:4px; }}
  h3 {{ margin:0 0 2px; font-size:15px; }}
  .sub {{ font-size:12px; color:#7fa6d6; font-family:ui-monospace,SFMono-Regular,Menlo,monospace; margin-bottom:6px; }}
  p {{ margin:0 0 10px; font-size:12px; color:var(--muted); line-height:1.45; flex:1; }}
  .actions {{ display:flex; gap:8px; }}
  .actions button {{ flex:1; background:#1c2638; color:var(--text); border:1px solid var(--border); border-radius:6px; padding:6px 8px; cursor:pointer; font-size:12px; }}
  .actions button:hover {{ border-color:var(--gold); color:var(--gold); }}
</style>
</head>
<body>
<header>
  <div>
    <h1>War3 1.27a 通用美术素材库图鉴（assets/common）</h1>
    <div class="hint">按需导入当前图或新图：<code>python3 docs/py/import_common_assets.py --pack vfx_pack</code>（支持 --all / --target）</div>
  </div>
</header>
<div class="toolbar">
  {''.join(pack_buttons)}
  <input id="q" type="search" placeholder="搜索名称 / 用途 / 类别..." oninput="applyFilter()">
</div>
<div class="grid" id="grid">
  {''.join(cards_html)}
</div>
<script>
let activePack = 'all';
function filterPack(p, btn) {{
  activePack = p;
  document.querySelectorAll('.tab').forEach(b => b.classList.remove('active'));
  btn.classList.add('active');
  applyFilter();
}}
function applyFilter() {{
  const q = document.getElementById('q').value.trim().toLowerCase();
  document.querySelectorAll('.card').forEach(c => {{
    const okPack = activePack === 'all' || c.dataset.pack === activePack;
    const okQ = !q || c.dataset.q.toLowerCase().includes(q);
    c.style.display = (okPack && okQ) ? 'flex' : 'none';
  }});
}}
function copyText(txt, btn) {{
  navigator.clipboard.writeText(txt);
  const old = btn.textContent;
  btn.textContent = '已复制';
  setTimeout(() => btn.textContent = old, 900);
}}
</script>
</body>
</html>
"""
    (LIB_ROOT / "catalog.html").write_text(catalog_html, encoding="utf-8")
    print(f"[CATALOG] 已生成 manifest.json 与 catalog.html ({len(icons_data)} 图标 + {len(models_data)} 模型)")


def main() -> int:
    parser = argparse.ArgumentParser(description="通用 War3 美术素材库构建与校验总入口")
    parser.add_argument("--all", action="store_true", help="全量重建纹理、模型、预览与图鉴并校验")
    parser.add_argument("--verify-only", action="store_true", help="仅执行全量校验")
    parser.add_argument("--skip-icons", action="store_true", help="跳过 icons/raw 图标重转")
    args = parser.parse_args()

    py = sys.executable
    if args.verify_only:
        validate()
        return 0

    if not args.skip_icons:
        subprocess.run([
            py, str(ROOT / "docs/py/build_war3_icons.py"),
            "--input", str(ART_DIR / "icons/raw"),
            "--kind", "btn", "--frame", "obsidian", "--group", "common",
            "--art-dir", str(ART_DIR),
            "--resource-root", str(LIB_ROOT),
        ], cwd=str(ROOT), check=True)

    subprocess.run([py, str(ROOT / "docs/py/generate_common_textures.py"), "--verify"], cwd=str(ROOT), check=True)

    blender = find_blender()
    subprocess.run([
        blender, "--background", "--python-exit-code", "1",
        "--python", str(ROOT / "docs/blender/build_common_models.py"),
    ], cwd=str(ROOT), check=True)

    war3mdlx = find_war3mdlx()
    models_out = LIB_ROOT / "common" / "models"
    models_out.mkdir(parents=True, exist_ok=True)
    for sp in MODEL_SPECS:
        name = str(sp["name"])
        subprocess.run([
            war3mdlx, "--mdl2x", "-f",
            str(ART_DIR / "mdl" / f"{name}.mdl"),
            str(models_out / f"{name}.mdx"),
        ], cwd=str(ROOT), check=True)

    compose_all()
    build_manifest_and_catalog()
    validate()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
