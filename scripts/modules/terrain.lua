---地图地形模块
---地形已改为静态生成：地图地形（分区地貌、三路进攻道路、补给道路、
---边界山脊、树林/岩石/路灯装饰、通行阻挡 wpm、区域 w3r）全部由
---tools/terrain_gen/generate.js 无头驱动地形工作台引擎离线烘焙到
---map/map/war3map.w3e / wpm / w3r / doo 中，运行时不再铺装。
---
---需要调整地形时：
---  1. 修改 tools/terrain_gen/generate.js 中的蓝图（zones/roads）或种子等参数
---  2. 运行 `node tools/terrain_gen/generate.js` 重新生成
---  3. 重新打包地图（robocopy scripts -> map/scripts 后 w2l obj map）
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
    Bridge.Log.info("[Terrain] 静态地形已由 tools/terrain_gen 离线生成，运行时跳过铺装")
end

return Terrain
