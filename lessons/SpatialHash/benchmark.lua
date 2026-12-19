local naive = require("lessons.SpatialHash.naive")
local optimized = require("lessons.SpatialHash.optimized")

local COUNT = 5000
local WORLD = 1000
local CELL = 20
local DIM = 50

local xs, ys, rs = {}, {}, {}
local seed = 42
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
-- Warm up grid buckets once
optimized.step(grid, xs, ys, rs, COUNT)

collectgarbage("collect")
local t0 = os.clock()
local nc, nsum = naive.step(xs, ys, rs, COUNT)
local dt_naive = os.clock() - t0

collectgarbage("collect")
local mem_before = collectgarbage("count")
local t1 = os.clock()
local oc, osum = optimized.step(grid, xs, ys, rs, COUNT)
local dt_opt = os.clock() - t1
local mem_after = collectgarbage("count")

print(string.format("SpatialHash Benchmark (%d bodies)", COUNT))
print(string.format("%-28s | %10s | %10s | %12s", "Approach", "Time (s)", "Pairs", "GC Delta KB"))
print(string.rep("-", 70))
print(string.format("%-28s | %10.4f | %10d | %12s", "Naive (O(n^2) brute force)", dt_naive, nc, "N/A"))
print(string.format("%-28s | %10.4f | %10d | %12.2f", "Optimized (pre-alloc grid)", dt_opt, oc, mem_after - mem_before))
print(string.format("\nSpeedup: %.2fx | Checksum diff: %d", dt_naive / dt_opt, math.abs(nsum - osum)))
