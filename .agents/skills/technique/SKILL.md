---
name: "technique"
description: "提供 War3 单位、可破坏物、物品、特效和投射物的模型材质效果指导，支持模型描边、卡通渲染等特殊效果。当用户需要通过 XMSetWidgetTechnique 或 XMMissileSetTechnique 应用/清除模型技术效果，或新增材质 shader 时调用。"
---

# technique - 模型技术效果

本 Skill 用于给 War3 模型应用材质技术（technique）。典型效果包括模型描边、卡通分段光照、边缘光和其他由材质/shader实现的渲染效果。

## 触发时机

- 给单位、可破坏物、物品或特效添加/移除模型描边。
- 给模型应用卡通渲染、分段明暗、边缘光或高光效果。
- 给 `xmmissile` 投射物添加或清除模型技术效果。
- 修改或新增 `.m3d` / `.mgl` 材质文件及其 D3D/OpenGL shader。
- 排查技术效果不显示、材质文件找不到、技术名称不匹配等问题。

不用于文字、Cocos UI 或普通贴图替换；这些需求分别使用文字/UI或物体贴图相关能力。

## 核心 API

```lua
local xmapi = require "engine.xmapi"

-- widget 可以是单位、可破坏物、物品或特效句柄
xmapi.XMSetWidgetTechnique(widget, file, space, tech)
xmapi.XMClearWidgetTechnique(widget)

-- 投射物必须是仍然有效的 xmmissile
xmapi.XMMissileSetTechnique(missile, file, space, tech)
xmapi.XMMissileClearTechnique(missile)
```

参数含义：

| 参数 | 含义 |
|---|---|
| `file` | 材质属性文件路径。通常使用与当前渲染后端匹配的 `.m3d`（D3D）或 `.mgl`（OpenGL）文件。 |
| `space` | 材质命名空间，对应材质文件第一行的 `material` 名称。 |
| `tech` | 技术名称，对应材质文件中的 `technique` 名称。 |

`file`、`space`、`tech` 必须同时匹配。`space` 不是 shader 文件夹名，`tech` 也不是 pass 名称。

## 内置材质

资源位于 `.agents/skills/technique/references/`。部署到地图资源目录时，保持材质文件与 `d3d/`、`opengl/` shader 子目录的相对结构，并保留 `.m3d` 与 `.mgl` 的同名配对。

| 材质 | `space` | `tech` | 效果 | 适用场景 |
|---|---|---|---|---|
| `native_outline.m3d` / `native_outline.mgl` | `native_outline` | `object_outline` | 原生材质渲染 + 轮廓描边 | 只想给模型加描边，尽量保留原模型外观 |
| `anime_toon.m3d` / `anime_toon.mgl` | `anime_toon` | `anime_toon` | 轮廓描边 + 卡通分段光照、边缘光和高光 | 角色卡通化或风格化渲染 |

材质文件中的 uniform（如 `uOutlineColor`、`uOutlineWidth`、`uShadowColor`）是默认常量。当前 xmapi 只暴露设置材质技术的接口，没有暴露运行时 uniform setter；需要换描边颜色、宽度或明暗颜色时，应复制并修改对应 `.m3d` / `.mgl` 和 shader 配置，而不是向 API 追加参数。

## 使用示例

### 单位描边

```lua
local material = "war3mapImported\\technique\\native_outline.m3d"

local function EnableOutline(unit)
    xmapi.XMSetWidgetTechnique(unit, material, "native_outline", "object_outline")
end

local function DisableOutline(unit)
    xmapi.XMClearWidgetTechnique(unit)
end
```

在使用 OpenGL 版本时，将 `file` 换成同目录下的 `native_outline.mgl`。材质文件内部的 shader 路径必须仍然能找到 `d3d/` 或 `opengl/` 目录。

### 卡通模型

```lua
local toonMaterial = "war3mapImported\\technique\\anime_toon.m3d"

local function EnableToon(unit)
    xmapi.XMSetWidgetTechnique(unit, toonMaterial, "anime_toon", "anime_toon")
end

local function ResetModel(unit)
    xmapi.XMClearWidgetTechnique(unit)
end
```

### 投射物效果

```lua
local function ApplyMissileOutline(missile)
    xmapi.XMMissileSetTechnique(
        missile,
        "war3mapImported\\technique\\native_outline.m3d",
        "native_outline",
        "object_outline"
    )
end

local function ClearMissileOutline(missile)
    xmapi.XMMissileClearTechnique(missile)
end
```

## 资源与 shader 约定

- `.m3d` 使用 `d3d/*.vsh` 和 `d3d/*.ps`；`.mgl` 使用 `opengl/*.vert` 和 `opengl/*.frag`。不要只部署材质文件而遗漏 shader。
- 材质文件中的 `material` 名称必须与 `space` 一致，`technique` 名称必须与 `tech` 一致；`pass` 名称只用于材质内部组织，不传给 xmapi。
- 描边通常通过扩张顶点法线的外壳 pass 实现，再叠加原模型或 toon pass。应保留 `depthTest`、`depthWrite`、剔除面和 alpha discard 设置，否则透明模型容易出现黑块、穿帮或深度闪烁。
- `uOutlineWidth` 是归一化屏幕宽度参数，不是 War3 世界坐标。宽度过大时会产生断裂或遮挡；优先从现有材质的小幅调整开始。
- 透明贴图模型依赖 `uTextureModes` 和 alpha threshold。修改 alpha threshold 前要检查树叶、披风、武器等镂空材质，避免描边覆盖透明区域。

## 推荐工作流

1. 先确认目标对象类型和当前渲染后端，选择对应 `.m3d` 或 `.mgl` 文件。
2. 从 `native_outline` 或 `anime_toon` 开始，不要先重写 shader；确认 `space` 和 `tech` 与材质内容完全一致。
3. 在对象创建完成且句柄有效后调用 `XMSetWidgetTechnique`；投射物必须在销毁前调用 `XMMissileClearTechnique`（如仍需要清理）。
4. 对同一对象切换效果时先清除旧技术，再设置新技术，避免残留材质状态。
5. 对共享游戏对象使用同步逻辑；不要只在某个玩家的异步分支中修改共享单位、物品或投射物的材质状态。
6. 若效果完全不显示，依次检查文件路径、扩展名、shader 相对路径、`space`、`tech`、模型 alpha，以及当前后端是否支持该 shader。

## 注意事项

- 技术效果改变的是渲染材质，不会替换模型文件，也不会改变单位属性、动画或碰撞。
- `XMSetWidgetTechnique` 和 `XMMissileSetTechnique` 的参数不是颜色/宽度快捷参数；颜色、宽度、光照阈值应在材质资源中配置。
- 不要把 `native_outline` 的 `object_outline` 或 `anime_toon` 的 `anime_toon` 写成 pass 名称；传错名称通常会导致材质创建失败或无可见效果。
- 新增材质时同时维护 D3D 与 OpenGL 版本，并使用相同的 `space`/`tech` 命名，避免不同客户端表现不一致。

## 参考资源

- [native_outline.m3d](references/native_outline.m3d)：D3D 原生描边材质
- [native_outline.mgl](references/native_outline.mgl)：OpenGL 原生描边材质
- [anime_toon.m3d](references/anime_toon.m3d)：D3D 卡通材质
- [anime_toon.mgl](references/anime_toon.mgl)：OpenGL 卡通材质
- `references/d3d/`：D3D 顶点/像素 shader
- `references/opengl/`：OpenGL 顶点/片元 shader
