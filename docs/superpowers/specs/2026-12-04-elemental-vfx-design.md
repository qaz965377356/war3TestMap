# 方案 A：五系元素附着、英雄武器附魔与反应聚爆定制 3D 特效设计

日期：2026-12-04。适用：KKWE 1.27a / Lua 5.3.6，基于 [Hero 视觉资源流程](../../../自定义英雄视觉资源制作流程.md)。

## 意图与方案选择

解决当前 `scripts/core/element_system.lua` 使用原版通用投射物/光环（如水=法力护盾、光=辉煌光环、雷=闪电盾）导致的混战识别度低、视觉杂乱问题，并补齐英雄持有附魔武器（`weaponEnchant`）时缺少人物身上视觉反馈的空缺。

选用**方案 A（专属定制 3D 悬浮徽记 + 轻量化周身/武器缠绕 + 聚爆星环）**：通过 Blender 3.4.1 + `war3mdlx` 生成 11 个低面数 MDX 800 模型与 7 张黑底预乘 Additive BLP1 纹理，在俯视角混战下 0.1 秒即可分辨五系元素归属，且兼顾 30+ 单位同屏帧率。

## 五系视觉剪影与原版/原创分工

| 元素 | 头顶 3D 徽记 (`overhead`) | 周身 / 武器缠绕 (`chest` / `weapon`) | 反应爆发协同 |
|---|---|---|---|
| `fire` 火 | `ElementMarkFire.mdx`：3 片交错弯曲立体焰瓣 + 炽核菱晶 | `ElementEnchantFire.mdx`：炽橙金上扬双螺旋焰带 | 原版火爆/融化 + `ElementReactBurst.mdx` |
| `frost` 冰 | `ElementMarkFrost.mdx`：六棱双锥冰晶核 + 6 向雪花棱翼 | `ElementEnchantFrost.mdx`：冰蓝棱角双螺旋霜环 | 原版冰环/冻结 + `ElementReactBurst.mdx` |
| `water` 水 | `ElementMarkWater.mdx`：立体泪滴水珠 + 底部双层涟漪环 | `ElementEnchantWater.mdx`：湛蓝柔波螺旋水流带 | 原版水爆/圣泉 + `ElementReactBurst.mdx` |
| `thunder` 雷 | `ElementMarkThunder.mdx`：双垂直交错 Z 型雷霆刃 + 斜电弧环 | `ElementEnchantThunder.mdx`：紫金折线急旋电弧环 | 原版雷暴/感电 + `ElementReactBurst.mdx` |
| `light` 光 | `ElementMarkLight.mdx`：立体四芒星刃 + 水平光环 + 圣光核 | `ElementEnchantLight.mdx`：金白圣辉双交错光带 | 原版圣光/天罚 + `ElementReactBurst.mdx` |

## 资产清单（`map/resource/elements/`，共 18 项）

- **纹理（7 张，BLP1 Additive 黑底预乘）**：`ElemFire.blp`、`ElemFrost.blp`、`ElemWater.blp`、`ElemThunder.blp`、`ElemLight.blp`、`ElemReactRing.blp`、`ElemSpark.blp`。
- **模型（11 个，MDX 800，≤220 三角面，≤2 Geosets，双骨骼 `Bone_Root` + `Bone_Layer`）**：
  - `ElementMarkFire/Frost/Water/Thunder/Light.mdx`（常驻 `Stand` Alpha > 0.9）
  - `ElementEnchantFire/Frost/Water/Thunder/Light.mdx`（常驻 `Stand` Alpha > 0.9）
  - `ElementReactBurst.mdx`（一次性聚爆符文星环，抬高 `z >= 14` 防 Z-fighting）

## 契约编号（`EL1–EL5`）

| 编号 | 正例 | 反例 / 必须保持的行为 |
|---|---|---|
| `EL1` 头顶徽记 | 五系附着在敌方 `overhead` 挂载各自独立剪影的 `ElementMark<El>.mdx`，`Stand` 常亮微动。 | 不可挂在己方或敌方建筑上；不可因 `Stand` 结尾 Alpha 归 0 导致周期闪烁。 |
| `EL2` 缠绕与附魔 | 敌方 `chest` 与英雄 `weapon` 共用轻量化 `ElementEnchant<El>.mdx`（替换法力护盾/辉煌光环/闪电盾），且吞噬附魔武器后英雄手部保留附魔微光。 | 同一英雄同附魔多次 `applyHeroStats` 不重复建句柄闪烁；未持附魔武器时不挂载。 |
| `EL3` 反应聚爆 | 触发五系反应或灵息时，先消耗并销毁原附着印记，再释放 `ElementReactBurst.mdx` 与原版冲击特效。 | 6 秒反应内部冷却期间不重复误触聚爆；局终不再触发反应与特效。 |
| `EL4` 生命周期 | 英雄死亡/卸装/局终 100% 销毁武器附魔句柄；复活后自动重挂；敌方死亡/消耗/切换元素 100% 清理旧印记。 | 严禁使用 `os.clock()` 门控同步特效分配；无残留孤儿句柄。 |
| `EL5` 资源门禁 | `build_war3_assets.py --hero elements --skip-ui --verify-only`、`check_resource_imports.py`、`check_gameplay.py` 与预览目检全绿。 | `map/resource/elements/` 不得混入 `.blend`/`.mdl`/`.png` 中间文件；`imp.ini` 路径幂等无重复。 |

## 实机验收（Windows 打包后）

1. 执行「打包Obj」并进图，使用附魔武器（`w11` 冰刃/`w12` 火刃/`w15` 水/`w16` 雷/`w17` 光）及各系技能攻击敌人，核对 5 种头顶 3D 徽记与周身缠绕辨识度高、无绿色方块或灰白方框。
2. 切换/卸下/吞噬附魔武器及英雄阵亡复活，核对武器手部附魔光效同步切换且无残留。
3. 触发融化/感电/冻结等反应时，核对旧印记消失、地面 `ElementReactBurst` 清晰无穿模闪烁、群怪帧率稳定。
