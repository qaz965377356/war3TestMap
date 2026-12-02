# War3 图标绘制模板、色板与转制命令行参考

## 1. 项目统一色板（曜金黑曜 Sunlit Obsidian）

| 用途 | Hex | 说明 |
| --- | --- | --- |
| 深黑曜底色 | `#0A0E16` / `#101521` | 命令栏图标底色与接触表背景 |
| 曜金边框/主强调 | `#B5924D` / `#E7BD63` | 外框、金钉角标与符文亮线 |
| 板岩内框 | `#2E3950` | 双层边框内线 |
| 火元素 | `#FF6B4A` | 与 `UiLayoutCfg.elementColors` 一致 |
| 冰元素 | `#5CE1E6` | 与 `UiLayoutCfg.elementColors` 一致 |
| 雷元素 | `#C084FC` | 与 `UiLayoutCfg.elementColors` 一致 |
| 棱镜/奥术 | `#B86BFF` | 紫金高能主色 |
| 高光核心 | `#FFF5D6` | 256×256 画布中心最亮高光线条 |

## 2. 路线 A 代码模板（无生图能力模型程序化绘制）

```python
from pathlib import Path
from PIL import ImageDraw
from war3_art_lib import (
    ICON_MASTER_SIZE,
    apply_icon_frame,
    draw_soft_glow,
    disabled_icon_game_path,
    finalize_icon,
    make_disabled_icon,
    make_obsidian_bg,
    write_and_verify_blp,
)

def build_custom_btn(name: str, accent_hex: str, out_root: Path):
    # 1. 256×256 满幅黑曜底
    canvas = make_obsidian_bg(accent_hex, ICON_MASTER_SIZE)

    # 2. 柔光底层（先画后模糊叠加）
    draw_soft_glow(
        canvas,
        lambda d: d.polygon([(128, 40), (196, 128), (128, 216), (60, 128)], outline=accent_hex, width=22),
        blur_radius=10.0,
    )

    # 3. 锐利主轮廓 + 亮核（64×64 下有效笔画 >= 2px，即 256 画布 width >= 8）
    draw = ImageDraw.Draw(canvas)
    draw.polygon([(128, 44), (192, 128), (128, 212), (64, 128)], outline=accent_hex, width=14)
    draw.line((128, 68, 128, 188), fill="#FFF5D6", width=8)

    # 4. 套用满幅不透明边框、降采样至 64×64 并编码为紧凑 BLP1 JPEG
    framed = apply_icon_frame(canvas, style="obsidian")
    btn_64 = finalize_icon(framed, opaque=True, quantize=False)
    dis_64 = make_disabled_icon(btn_64, quantize=False)

    btn_file = f"BTN{name}.blp"
    write_and_verify_blp(out_root / "hero" / "icons" / btn_file, btn_64, fmt="jpeg", quality=65, has_alpha=False)
    write_and_verify_blp(
        out_root / disabled_icon_game_path(btn_file).replace("\\", "/"),
        dis_64,
        fmt="jpeg",
        quality=50,
        has_alpha=False,
    )
```

## 3. 路线 B Prompt 模板与 `build_war3_icons.py` 命令

### 3.1 AI 生图 Prompt 模板（有生图能力模型）
> "Warcraft 3 classic painterly RPG skill icon, centered glowing [元素/武器剪影], dark obsidian background (#0A0E16), bold high-contrast silhouette occupying 70% of frame, warm gold highlights, clean dark outer margin, NO border frame, NO text, NO letters, square 1:1 composition."

把生成 PNG 存到 `docs/art/<group>/icons/raw/<Name>.png` 后批量转制：

### 3.2 macOS / Windows 转制命令

```bash
# 主动技能单张转制（默认 64×64 BLP1 JPEG q=65 / DISBTN q=50，自动生成禁用图并登记 imp.ini）
python3 docs/py/build_war3_icons.py \
  --input docs/art/hawke/icons/raw/Rally.png \
  --name HawkeRally \
  --kind btn \
  --frame obsidian \
  --group hawke \
  --sync-imp

# 被动技能整目录批量转制（生成 PASBTN + DISPASBTN）
python3 docs/py/build_war3_icons.py \
  --input docs/art/hawke/icons/raw_passive \
  --kind pasbtn \
  --group hawke \
  --sync-imp

# 自绘 HUD / Buff 透明底图标转制（默认 32×32 无损调色板 BLP1，保留透明通道，不生成 DISBTN）
python3 docs/py/build_war3_icons.py \
  --input docs/art/ui/icons/raw_buffs \
  --kind hud \
  --group ui \
  --sync-imp

# 可选参数：自定义压缩质量、尺寸或切换无损调色板（flags=0 无透明通道 6.5KB）
python3 docs/py/build_war3_icons.py \
  --input docs/art/hawke/icons/raw/Rally.png \
  --kind btn --group hawke --quality 75 --disabled-quality 55
python3 docs/py/build_war3_icons.py \
  --input docs/art/hawke/icons/raw/Rally.png \
  --kind btn --group hawke --format paletted --size 64
```

### 3.3 典型体积预算参考

| 图标类别 | 默认格式与规格 | Mipmap | 单张参考体积 |
| --- | --- | --- | --- |
| `BTN` / `PASBTN` / `ATCBTN`（亮态） | `64×64` BLP1 JPEG (`comp=0, flags=0, q=65`) | 7 层 (`64→1`) | `~4.1–5.1 KB` |
| `DISBTN` / `DISPASBTN`（禁用态） | `64×64` BLP1 JPEG (`comp=0, flags=0, q=50`) | 7 层 (`64→1`) | `~2.3–2.9 KB` |
| `hud`（状态栏/小徽章，可选） | `32×32` 无损调色板 (`comp=1, flags=8`) | 6 层 (`32→1`) | `3.82 KB` |
| `--format paletted` 无损不透明回退 | `64×64` 无损调色板 (`comp=1, flags=0, pt=5`) | 7 层 (`64→1`) | `6.49 KB` |

Windows PowerShell 将 `python3` 替换为 `py -3`。转制后务必打开 `docs/art/<group>/previews/<group>-icons-cli.png` 目视检查真实 BLP1 反解缩放图与禁用态对比度。

## 4. 图标路径与文件名映射速查

| 亮态文件路径（`map/resource/` 下） | 禁用态路径（`map/resource/` 下） | 物编 `Art` / Lua 路径 | `imp.ini` 示例 |
| --- | --- | --- | --- |
| `vela/icons/BTNVelaShift.blp` | `ReplaceableTextures/CommandButtonsDisabled/DISBTNVelaShift.blp` | `vela\icons\BTNVelaShift.blp` | `"vela\\icons\\BTNVelaShift.blp",` + `"ReplaceableTextures\\CommandButtonsDisabled\\DISBTNVelaShift.blp",` |
| `hawke/icons/PASBTNHawkeAura.blp` | `ReplaceableTextures/CommandButtonsDisabled/DISPASBTNHawkeAura.blp` | `hawke\icons\PASBTNHawkeAura.blp` | `"hawke\\icons\\PASBTNHawkeAura.blp",` + `"ReplaceableTextures\\CommandButtonsDisabled\\DISPASBTNHawkeAura.blp",` |
| `vela/icons/VelaElementFire.blp` | （不需要） | `vela\icons\VelaElementFire.blp` | `"vela\\icons\\VelaElementFire.blp",` |
