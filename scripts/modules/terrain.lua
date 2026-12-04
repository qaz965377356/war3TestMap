---地图地形模块
---地形已改为静态生成：地图地形（12 槽石砌对称要塞地砖、正交边界悬崖、
---北境高台荒芜、横贯运河与三座石桥、镜像树阵/灯柱/花圃、通行阻挡 wpm、
---区域 w3r、烘焙阴影 shd 与小地图 war3mapMap.blp）全部由仓库内地形设计器
---docs/py/terrain_designer.py 读取 docs/terrain/blueprint_sunwatch_symmetric.json
---离线烘焙到 map/map/ 与 map/resource/ 中，运行时不再铺装。
---
---需要调整地形时（详见 docs/地形设计器与重烘焙流程.md）：
---  1. 在 docs/terrain/designer.html 预览或直接修改 docs/terrain/blueprint_sunwatch_symmetric.json
---  2. 运行 `python3 docs/py/terrain_designer.py --bake --preview --designer-html --verify-only`
---  3. 跑 `python3 docs/py/check_gameplay.py` 后，在 Windows 下用“打包Obj”重新出包
---
---本模块仅保留 Terrain.init 空壳，维持 main.lua 的加载顺序不变。

local Bridge = require "bridge.engine_bridge"

---@class GameTerrain
local Terrain = {}

local _inited = false

---初始化地形（静态地形已离线烘焙，此处仅打日志）
function Terrain.init()
    if _inited then
        return
    end
    _inited = true
    Bridge.Log.info("[Terrain] 静态对称地形已由 docs/py/terrain_designer.py 离线烘焙，运行时跳过铺装")
end

return Terrain
