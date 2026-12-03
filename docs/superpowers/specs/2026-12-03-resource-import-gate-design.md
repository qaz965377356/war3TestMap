# 模型资源引用门禁设计

日期：2026-12-03。适用：Python 3 标准库、War3 MDX800。参考 `x-lik/xlik-jade` 的模型资源检查思路，不复制其 Go 源码或素材。

## 目标与非目标

既有资源深度校验依赖维拉专用清单和外部模型工具，普通协作者无法从统一门禁发现模型/贴图路径漏导入。本批新增只读扫描，检查 `map/resource/**/*.mdx` 与 `map/table/imp.ini` 的引用闭合，并接入 `python3 docs/py/check_gameplay.py`。

不引入 Go 工具链，不更换 Windows 出包流程，不导入第三方模型、贴图或字体，不重做维拉现有 MDX 往返、像素、动画与模型半径校验，不声称路径检查等价于 KKWE 实机显示验证。

## 方案比较

1. **采用：Python 标准库直接解析 MDX chunk。** 无新依赖，当前 macOS、Windows 与 CI 都能运行，合成二进制和临时目录可以覆盖反例。
2. **复制 xlik 的 model.go。** 需要 Go 依赖，其重点是模型预览图生成而非当前仓库的导入闭合，排除。
3. **只复用维拉深度校验。** 依赖专用清单和 war3mdlx，不能覆盖未来其他英雄或通用资源，排除。

## R1 契约

- MDX 解析只接受 `MDLX` 头和版本 800，按 chunk 长度定位 `TEXS`；每条纹理记录为 268 字节（replaceableId、260 字节路径、flags）。空路径表示可替换内置纹理，不要求导入。
- 自定义纹理路径统一反斜杠并做大小写不敏感比较；拒绝绝对路径、盘符、`..` 穿越和不存在的文件。模型自身及自定义纹理必须存在于 `map/resource`，且都登记在 `imp.ini`。
- `imp.ini` 的重复路径（含大小写/斜杠差异）报错。其他导入项仅检查明确支持的资源扩展名，脚本入口 `main.lua` 不被误判。
- 正例：当前维拉模型和贴图全部通过；合成 MDX 能读出一个纹理路径。反例：非 MDX800、损坏 TEXS、绝对/穿越路径、贴图缺失、模型或贴图漏登记、重复导入必须失败。
- 检查只读、仅用标准库；未安装 Blender/war3mdlx 也执行，不能静默跳过。现有 `build_war3_assets.py --hero vela --verify-only` 的深度美术校验保持独立。

## 实施记录

- R1 已新增 `docs/py/check_resource_imports.py`，由统一门禁调用；没有改写 `map/resource` 或 `map/table/imp.ini`，没有引入第三方依赖。
- 红灯记录：资源检查器缺失导致 4 个初始资源测试报错；实现后另补绝对路径反例，共 5 个资源测试。
- `python3 -B tests/test_gameplay_check.py && python3 -B docs/py/check_resource_imports.py`：8/8 通过，当前 9 个 MDX800 与导入路径闭合。
- `python3 docs/py/check_gameplay.py`：80 个 Lua 文件语法、8 个 Python 测试、5 套 Lua 回归和资源门禁全部通过。本机实际工具为 Lua/LUAC 5.5.1；目标 5.3 仍由 CI 或相应本机工具验证。
- `git diff --check` 通过；未生成地图包或测试缓存。模型实际显示、贴图解码、Windows 出包和双端同步仍待各自验收。
