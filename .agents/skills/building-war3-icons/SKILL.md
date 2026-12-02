---
name: building-war3-icons
description: Use when drawing, generating, converting, importing, or integrating Warcraft III 1.27a/KKWE custom icons (BTN, DISBTN, PASBTN, DISPASBTN, ATCBTN, Buff/Status/HUD BLP1), supporting both programmatic drawing for models without image generation and external/AI PNG conversion, imp.ini paths, 物编.xlsx Art fields, and Bridge.setAbilityArt.
---

# War3 图标绘制、转制与游戏内使用

> 3D 技能特效建模、动画与 `Bridge.Effect` 使用请用配套技能 `.agents/skills/building-war3-models/SKILL.md`。

## 核心原则

不管由**无生图能力模型程序化绘制**，还是由**有生图能力模型/美术外包 PNG 转制**，所有图标必须收敛到同一套 War3 1.27a BLP1 输出、目录与验收标准：

```text
路线 A（无生图能力）：256×256 分层程序化绘制（底色 + 柔光 + 厚剪影 + 高光核 + 边框）
路线 B（有生图能力）：512×512+ 源图生成 → 裁切 + 边框合成
   ↓
docs/py/war3_art_lib.py / docs/py/build_war3_icons.py
   ├─ 命令栏 BTN/DIS*：LANCZOS 64×64 → BLP1 JPEG (comp=0, flags=0, 亮态 q=65 / 禁用 q=50, ~2.3~5.1 KB)
   └─ 透明状态 HUD：  LANCZOS 32×32 → 无损调色板 BLP1 (comp=1, flags=8, ~3.8 KB, 无白/黑边溢色)
   ├─ 亮态 / HUD：map/resource/<group>/icons/*.blp
   └─ 禁用态：    map/resource/ReplaceableTextures/CommandButtonsDisabled/DIS*.blp
   ↓
map/table/imp.ini + 物编.xlsx (Art) / Bridge.setAbilityArt / DzFrame UI
```

两条路线的代码模板、项目色板、Prompt 模板与命令行参数见 [references/icon-recipes.md](references/icon-recipes.md)。

## 何时使用

- 为新英雄、新技能、物品、科技或 Buff/装备系统新增或重绘图标。
- 将 AI 生图或手绘 PNG 转成 War3 1.27a 兼容的 64×64 BLP1 并生成对应 `DISBTN` / `DISPASBTN`。
- 排查技能冷却/蓝耗不足时变成绿色方块、边缘透明黑缝、禁用态过亮、动态图标切换不生效等问题。

## 两条制作路线（按模型能力选择）

### 路线 A：无生图能力模型 / 强确定性需求（程序化 4× 超采样）

1. 复用 `docs/py/war3_art_lib.py`，**严禁在 64×64 原图上直接画细线**；必须在 `256×256`（4× 超采样）画布绘制后 `finalize_icon(..., opaque=...)` 降采样。
2. 标准四层画法（详见维拉 `docs/py/generate_vela_icons.py`）：
   - **底色**：命令栏用 `make_obsidian_bg(accent_hex, 256)`（或暗色主题背景），HUD/状态栏用透明底 `(0,0,0,0)`；
   - **柔光**：调用 `draw_soft_glow(canvas, fn, blur_radius=10)` 给主体周围垫一层同色光晕；
   - **剪影与高光**：主体占画布 `65%–78%`，64×64 下有效笔画 `>= 2px`（即 256×256 画布线条宽度 `>= 8px`），并在最中心叠加金/白高光核增强立体感；
   - **边框**：调用 `apply_icon_frame(canvas, style=...)`。
3. 如需复杂曲线，可优先用脚本生成后经 `build_war3_icons.py` 或 Pillow/矢量原语分块叠加，避免纯细单线几何感过弱。

### 路线 B：有生图能力模型 / 外部美术原稿（PNG 转制）

1. 先产出或获取 `>= 512×512` 源 PNG 放进 `docs/art/<group>/icons/raw/`：主体居中占 `65%–78%`、轮廓粗壮清晰、暗底高对比、**不含任何 Q/W/E/R 按键文字或边框**（边框由工具统一套用，避免重框或畸变）。
2. 调用通用 CLI 一键裁切、套框、生成 `DIS*`、编码 BLP1 并输出接触表：
   ```bash
   python3 docs/py/build_war3_icons.py --input docs/art/<group>/icons/raw --kind btn --frame obsidian --group <group> --sync-imp
   ```

## 必须遵守

1. **`DISBTN` / `DISPASBTN` 必须放在 War3 固定禁用目录**：命令栏禁用图标无论 `BTN`/`PASBTN` 存放在什么子目录，引擎冷却/缺蓝/眩晕/沉默时**只会**按文件名去 `ReplaceableTextures\CommandButtonsDisabled\DISBTN<名称>.blp`（或 `DISPASBTN<名称>.blp`）读取。禁止把 `DISBTN*` 留在 `map/resource/<hero>/icons/`，必须落盘 `map/resource/ReplaceableTextures/CommandButtonsDisabled/` 并以此路径写进 `imp.ini`。
2. **命令栏图标全不透明（`alpha=255`），贴合边缘无暗缝**：`BTN` / `DISBTN` / `PASBTN` / `DISPASBTN` 必须四边铺满不留透明角落（否则命令槽显示黑边或透底错乱）；只有自绘 `DzFrame` HUD/状态栏/Buff 图标才允许保留透明通道且无需 `DIS*`。
3. **区分 `DISBTN` 与物编 `Unart`**：`DISBTN` 是引擎自动查找的冷却/不可用灰化图；物编 `Unart` 是开关技能“关闭状态”的另一张主动图标，不能混用。
4. **紧凑 BLP1 编码与头规范**：
   - 命令栏不透明图标默认用 `war3_art_lib.encode_blp1_jpeg`（`compression=0, flags=0, pictureType=5, pictureSubType=1`，4 通道 raw BGRA DCT 且共享 JPEG 头 `<= 624B`、无 `APP14` 标记，保留完整 7 级 mipmap 链），亮态默认 `quality=65`（约 4.2–5.1 KB）、禁用态 `quality=50`（约 2.3–2.8 KB）；如需绝对无损可选 `--format paletted`（`flags=0, pictureType=5`, 6.5 KB）。
   - 透明底 HUD / 状态图标默认 `32×32` + `encode_blp1_paletted(..., include_alpha=True)`（`compression=1, flags=8`, `3.82 KB`）配合 `quantize_rgb_keep_alpha`（仅量化 RGB、保留完整 8-bit Alpha，消除 JPEG 透明边振铃）。
   - 每张均须经 `decode_and_verify_blp1`（JPEG 核验 PSNR/MAE 与每层 mipmap，调色板核验像素精度）及真实 BLP1 反解接触表目视确认。
5. **物编修改边界与同步提示**：静态图标仅改 `物编.xlsx`（禁止手改 `.w3a/.w3t/.w3u` 或 SLK），并提醒在 Windows 用 `tools/xlsx2slk.exe -x .\物编.xlsx -o .\map\map` 重新导出；修改代码或路径前确认 `map/table/imp.ini` 双向同步无重复。

## 图标类型与规格总表

| 类型 (`--kind`) | 文件名与游戏路径 | 边框 (`--frame`) | 默认尺寸与编码 | Alpha 要求 | 是否生成禁用图 | 典型用途 |
| --- | --- | --- | --- | --- | --- | --- |
| `btn` | `<group>\icons\BTN<Name>.blp` | `obsidian` 或 `classic` | `64×64` BLP1 JPEG (`q=65` / 禁用 `q=50`) | 全不透明 `255` | 是（`CommandButtonsDisabled\DISBTN<Name>.blp`） | 主动技能、物品、建造按钮 |
| `pasbtn` | `<group>\icons\PASBTN<Name>.blp` | `pasbtn`（无立体框+暗角） | `64×64` BLP1 JPEG (`q=65` / 禁用 `q=50`) | 全不透明 `255` | 是（`CommandButtonsDisabled\DISPASBTN<Name>.blp`） | 被动技能图标 |
| `atcbtn` | `<group>\icons\BTN<Name>.blp` | `atcbtn`（斜面+四角金标） | `64×64` BLP1 JPEG (`q=65` / 禁用 `q=50`) | 全不透明 `255` | 是（`CommandButtonsDisabled\DISBTN<Name>.blp`） | 自动施法开关技能 |
| `hud` | `<group>\icons\<Name>.blp` | `hud`（无边框） | `32×32` 无损调色板 BLP1 (`3.8 KB`) | 允许透明 `0..255` | 否 | 状态栏、Buff 带、装备/UI 面板图标 |

## 游戏内使用规范

### 1. 静态物编图标（技能 / 物品 / 单位）

- 在根目录 `物编.xlsx` 的对应工作表设置 `Art`（如 `vela\icons\BTNVelaBurstFire.blp`），被动物编写 `vela\icons\PASBTNXxx.blp`；
- 对应的 `DISBTN` / `DISPASBTN` 只要按规范放在 `map/resource/ReplaceableTextures/CommandButtonsDisabled/` 并写入 `map/table/imp.ini`，物编无需额外填写禁用路径。

### 2. 动态技能切换图标

```lua
-- 仅在同步上下文（初始化、切换技能、复活统一入口）调用
Bridge.setAbilityArt(hero, Bridge.Util.s2id("A013"), [[vela\icons\BTNVelaBurstFrost.blp]])
```

- 技能 ID 必须先用 `Bridge.Util.s2id(...)` 转为整数；
- 传入的每个变体 `BTNVelaBurstFrost.blp` / `BTNVelaBurstThunder.blp`，都**必须**在 `ReplaceableTextures\CommandButtonsDisabled\` 存在同名 `DISBTN*`，否则切换元素后一进冷却就会变绿块；
- 游戏内必须实测：默认态、冷却中、蓝耗不足、英雄死亡/沉默时的显示。

### 3. 自绘 HUD / Buff / 装备图标

- Buff/Debuff 登记在 `scripts/config/buff_vfx_cfg.lua` 的 `icon` 字段；
- 状态栏、装备面板、挑战卡等在 `scripts/ui/` 中通过 `UiKit` / `Bridge.UI.setTexture` 加载（记住：选人/悬停等异步回调只允许改本机 Frame，不可改游戏状态）。

## 常见错误

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| 平时正常，技能冷却/缺蓝立刻变绿方块 | `DISBTN*` 放到了 `<hero>\icons\` 而非 `ReplaceableTextures\CommandButtonsDisabled\` | 迁移至 `CommandButtonsDisabled\` 并用 `sync_imp_ini` 清理旧条目 |
| 技能按钮四周出现黑缝或透出底部背景 | 边框用了带透明圆角或外边留了空隙 | 命令栏使用 `apply_icon_frame(..., "obsidian"/"classic")` 满幅直角全不透明 (`alpha=255`) |
| 64×64 下线条断裂、锯齿或糊成一团 | 在 64×64 原尺寸直绘或源图细节过密 | 改用 256×256 分层绘制（主笔画 >= 8px）再 `LANCZOS` 降采样，且检查接触表 |
| 动态切换元素图标后，冷却期间还是火图标或变绿 | 未为每个动态 `BTN*` 配齐 `CommandButtonsDisabled\DISBTN*` | 为每个形态都导出 `BTN` + `DISBTN` 对 |
| 状态栏小图标带硬黑方块底 | 误用了命令栏 `obsidian` 边框和不透明背景 | 状态栏 / Buff 图标改用 `--kind hud --frame hud` 保留透明底 |
