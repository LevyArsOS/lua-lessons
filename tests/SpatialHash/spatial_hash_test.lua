local naive = require("lessons.SpatialHash.naive")
local optimized = require("lessons.SpatialHash.optimized")

local COUNT = 5000
local WORLD = 1000
local CELL = 20
local DIM = 50

local xs, ys, rs = {}, {}, {}
local seed = 1234
local function next_rand()
    seed = (seed * 1103515245 + 12345) % 2147483648
    return seed / 2147483648
end

for i = 1, COUNT do
    xs[i] = next_rand() * WORLD
    ys[i] = next_rand() * WORLD
    rs[i] = 4 + next_rand() * 5
end

local grid = optimized.new_grid(DIM, DIM, CELL)
local nc, nsum = naive.step(xs, ys, rs, COUNT)
local oc1, osum1 = optimized.step(grid, xs, ys, rs, COUNT)
assert(oc1 == nc, "Expected collision count parity on 5000 bodies")
assert(osum1 == nsum, "Expected checksum parity on 5000 bodies")

-- Warm up JIT traces / buckets before steady-state zero allocation check
for _ = 1, 10 do
    optimized.step(grid, xs, ys, rs, COUNT)
end

collectgarbage("collect")
collectgarbage("stop")
local before = collectgarbage("count")
local oc2, osum2 = optimized.step(grid, xs, ys, rs, COUNT)
local after = collectgarbage("count")
collectgarbage("restart")
assert(oc2 == nc and osum2 == nsum)
assert(after - before < 1.0, string.format("Expected ~0 KB steady-state GC delta, got %.2f KB", after - before))

-- Cross-cell and out-of-bounds clamping
local ex_x = { 19.5, 21.0, -5.0, -4.0, 150.0 }
local ex_y = { 10.0, 10.0, -5.0, -5.0, 150.0 }
local ex_r = { 3.0, 3.0, 2.0, 2.0, 1.0 }
local small_grid = optimized.new_grid(5, 5, 20)
local enc, ensum = naive.step(ex_x, ex_y, ex_r, 5)
local eoc, eosum = optimized.step(small_grid, ex_x, ex_y, ex_r, 5)
assert(enc == 2 and eoc == 2 and ensum == eosum)

-- Empty / single-body edge cases
local zc, zsum = optimized.step(small_grid, {}, {}, {}, 0)
assert(zc == 0 and zsum == 0)

print("All SpatialHash tests passed.")
