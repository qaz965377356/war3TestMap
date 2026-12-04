# 通用 War3 1.27a 美术素材库（首批 4 包 / 35 套资产）设计

## 1. 目标与边界

按方案 A 在独立目录 `assets/common/` 沉淀一套可跨地图复用的 War3 1.27a / KKWE 通用美术素材库，源文件、Blender 工程与预览留在 `docs/art/common/`。

- **包体隔离**：默认不改写当前《烈阳守望》的 `map/resource/` 与 `map/table/imp.ini`，避免未使用的通用资产挤占主图包体。
- **按需复用**：通过 `docs/py/import_common_assets.py` 按分包（`--pack <name>` / `--all`）一键导入当前图或任意 `scaffold_new_map.py` 导出的新图，并幂等同步 `imp.ini`。
- **管线隔离**：清单命名为 `docs/py/common_library_manifest.py`（不使用 `*_asset_manifest.py` 命名），防止 `docs/py/build_war3_assets.py` 的英雄自动发现逻辑误扫描。

## 2. 目录结构

```text
assets/common/
  common/icons/BTN*.blp                              # 16 个亮态 64x64 BLP1 JPEG
  ReplaceableTextures/CommandButtonsDisabled/DISBTN*.blp # 16 个禁用态 64x64 BLP1 JPEG
  common/textures/*.blp                              # 8 个共享纹理 BLP1
  common/models/*.mdx                                # 19 个 MDX 800 模型
  manifest.json                                      # 全量资产索引（含分包、依赖、参考半径与 Lua 示例）
  catalog.html                                       # 自包含本地图鉴（内嵌缩略图、按包筛选与复制）

docs/art/common/
  icons/raw/                                         # AI 图标原稿 PNG
  icons/final/                                       # 64x64 最终 PNG（用于解码校验）
  textures/final/                                    # 共享纹理 PNG（用于解码校验与 Blender 预览）
  models/*.blend                                     # Blender 3.4.1 工程
  mdl/*.mdl                                          # MDL 800 文本
  previews/*.png                                     # 单模型预览与 5 张接触表
```

## 3. 验收标准（AL1–AL5）

- **AL1 目录与管线隔离**：
  - `assets/common/` 与 `docs/art/common/` 独立于 `map/resource/` 与 `map/table/imp.ini`；
  - `assets/common/common/` 与 `assets/common/ReplaceableTextures/` 内仅包含 `.blp` 与 `.mdx`，无 `.blend`/`.mdl`/`.png` 中间文件；
  - `python3 docs/py/check_gameplay.py` 全绿且不改写主图资源。
- **AL2 `equip_icons` 装备图标包（16 套 / 32 张 BLP1）**：
  - 武器（符文长剑、暗铁战斧、秘法法杖、猎风长弓）、防具（铁卫头盔、圣钢胸甲、疾行战靴、纹章钢盾）、饰品（红宝石戒指、烈阳护符、暗影披风、符文腰带）、消耗/战利品（生命药水、法力药水、技能卷轴、鎏金宝箱）。
  - 统一使用 `build_war3_icons.py --kind btn --frame obsidian`，亮态/禁用态均为 64×64 全不透明 BLP1 JPEG，单文件 `<= 8192B`，`decode_and_verify_blp1` 全部通过。
- **AL3 `equip_models`（6 MDX）与 `shop_models`（3 MDX）实体模型**：
  - 实模主体采用 `FilterMode None` 光照材质，发光点缀/火焰/粒子采用 `FilterMode Additive`；严禁把 `ConstantColor` 染到实模漫反射贴图上。
  - `equip_models`：4 把武器/盾牌原型（原点对齐握柄/背握点，方便挂点与掉落展示）+ `CommonLootChest`（铰链开盖与金光粒子）+ `CommonLootBeam`（地面符文 `z >= 10` + 上升光柱）。
  - `shop_models`：`CommonWeaponShop`、`CommonPotionShop`、`CommonRelicAltar`，包含 `Birth/Stand/Death` 序列、标准挂点 `Origin Ref` / `Overhead Ref` / `Chest Ref` 及碰撞盒 `CollisionBox` / `CollisionSphere`。
  - 实体面数 `<= 900` 三角面，全部通过 `war3mdlx` 往返校验。
- **AL4 `vfx_pack` 通用技能特效（10 MDX）**：
  - 刀光 3（`VfxSlashHorizontal`, `VfxSlashCross`, `VfxSlashHeavyCleave`）、冲击波 2（`VfxShockwaveRing`, `VfxShockwaveCone`）、法术 5（`VfxTelegraphCircle`, `VfxSpellFireBurst`, `VfxSpellFrostNova`, `VfxSpellArcaneOrb`, `VfxSpellHolyAura`）。
  - 满足 `<= 500` 三角面、`<= 2` geoset、双骨骼 `Bone_Root` + `Bone_Layer`、`TextureAnims` UV 流动、`Layer Alpha` 淡入淡出与 `Birth/Stand/Death` 序列；地面组件 `min_z >= 10`，并登记标准参考半径供 Lua `缩放 = 作用半径 / ref_radius` 使用。
- **AL5 图鉴、元数据与按需导入 CLI**：
  - 自动生成 `assets/common/manifest.json` 与自包含 `assets/common/catalog.html`。
  - `docs/py/import_common_assets.py` 支持 `--list`、`--pack`、`--all`、`--target`、`--dry-run`，重复导入幂等无重复项，导入目标经 `check_resource_imports.audit_resources` 校验 0 问题。

## 4. 《烈阳守望》当前图接入映射

已通过 `python3 docs/py/import_common_assets.py --all --target .` 将全部分包导入当前地图，并完成以下视觉升级（纯视觉与图标替换，不改变任何伤害/冷却/判定逻辑）：

- **Lua 实时生效项**：
  - Boss 震荡预警与爆震（`scripts/modules/encounters/ground_shock.lua`）：`VfxTelegraphCircle.mdx`（`R=200`）+ `VfxShockwaveRing.mdx`（`R=250`）。
  - 装备掉落光柱与战斗触发（`scripts/modules/equip_system.lua`、`scripts/config/items_cfg.lua`）：稀有掉落光柱 `CommonLootBeam.mdx`、暴击 `VfxSlashCross.mdx`、顺劈 `VfxSlashHorizontal.mdx`、暗金触发 `VfxSpellFireBurst` / `VfxSpellFrostNova` / `VfxSpellHolyAura`，以及 F3 面板/商店列表中的 16 套厚涂装备图标。
  - 挑战令表现（`scripts/config/challenges_cfg.lua`）与尚未有定制特效的老英雄技能：`hero_gale.lua`（横斩/十字斩/寒岚冰圈/锥形气浪）、`hero_hawke.lua`（震荡环/圣光光环）、`skills.lua`（烈阳星术师/大法师/圣骑士火冰圣光爆发）。
- **需 Windows `xlsx2slk` + `w2l` 重新打包后进图生效项（`物编.xlsx`）**：
  - 基地升级商店 `ngme` → `CommonWeaponShop.mdx`；挑战魔法宝库 `n001` → `CommonPotionShop.mdx`；元素试炼碑 `n0st` → `CommonRelicAltar.mdx`。
  - `E000~E054`、`I000~I003`、`ts02` 地面模型分别配置 `CommonRuneSword` / `CommonWarAxe` / `CommonArcaneStaff` / `CommonKiteShield` / `CommonLootChest`，并与 `items_cfg.lua` / `challenges_cfg.lua` 同步 `Art` 图标路径。
