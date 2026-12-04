package.path = './scripts/?.lua;./scripts/?/init.lua;' .. package.path
local Util = require 'xg.util'
local function close(actual, expected)
    assert(math.abs(actual - expected) < 1e-8, tostring(actual) .. ' ~= ' .. tostring(expected))
end
local dx, dy, distance = Util.directionTo(-40, 70, -340, 470)
close(dx, -0.6); close(dy, 0.8); close(distance, 500)
dx, dy, distance = Util.directionTo(2, 3, 2, 3)
assert(dx == 0 and dy == 0 and distance == 0)
dx, dy, distance = Util.directionTo(0, 0, 0.0005, 0, 0.001)
assert(dx == 0 and dy == 0); close(distance, 0.0005)
local along, across = Util.corridorProjection(-40, 70, -0.6, 0.8, -340, 470)
close(along, 500); close(across, 0)
along, across = Util.corridorProjection(0, 0, 1, 0, 25, 90)
assert(along == 25 and across == -90)

-- 验证 xg.effect 传给 YDWE/KKWE EXEffectMatRotateZ 的是角度制（度）且基准偏移为 0
local rotCalls = {}
package.loaded['jass.common'] = {
    AddSpecialEffect = function() return 101 end,
    DestroyEffect = function() end,
}
package.loaded['jass.japi'] = {
    EXEffectMatRotateZ = function(e, deg) rotCalls[#rotCalls + 1] = { e = e, deg = deg } end,
    EXSetEffectSize = function() end,
}
package.loaded['xg.timer'] = { after = function() end }
package.loaded['xg.effect'] = nil
local Effect = require 'xg.effect'
assert(Effect.YAW_OFFSET_DEG == 0, 'YAW_OFFSET_DEG should be 0 for +X models')
Effect.create('test.mdx', 0, 0, { yawDeg = 90 })
Effect.create('test.mdx', 0, 0, { yawDeg = -90 })
close(rotCalls[1].deg, 90)
close(rotCalls[2].deg, 270)
print('PASS util direction, corridor projection, and effect yawDeg degrees')
