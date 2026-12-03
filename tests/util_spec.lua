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
print('PASS util direction and corridor projection')
