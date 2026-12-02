package.path = "./?.lua;./?/init.lua;" .. package.path

local naive = require("lessons.IntegerVsFloat.naive")
local optimized = require("lessons.IntegerVsFloat.optimized")

local ENTITY_COUNT = 50000
local FRAMES = 20
local GRID_W = 64

local function measure(label, create_fn, sim_fn)
    collectgarbage("collect")
    collectgarbage("stop")
    local mem_before = collectgarbage("count")
    local data = create_fn(ENTITY_COUNT)
    local mem_after_create = collectgarbage("count")

    local t0 = os.clock()
    local total = sim_fn(data, FRAMES, GRID_W)
    local elapsed = os.clock() - t0

    collectgarbage("restart")
    collectgarbage("collect")
    return {
        label = label,
        elapsed = elapsed,
        alloc_kb = mem_after_create - mem_before,
        total = total,
    }
end

-- Warmup
naive.simulate(naive.create_entities(100), 2, GRID_W)
optimized.simulate(optimized.create_entities(100), 2, GRID_W)

local r_naive = measure("Naive (float + flag tables)", naive.create_entities, naive.simulate)
local r_opt = measure("Optimized (int // + bitmask)", optimized.create_entities, optimized.simulate)

print(string.format("IntegerVsFloat Benchmark (%d entities x %d frames, grid_w=%d)",
    ENTITY_COUNT, FRAMES, GRID_W))
print(string.format("%-30s | %10s | %12s | %12s", "Approach", "Time (s)", "Setup (KB)", "Total"))
print(string.rep("-", 72))
print(string.format("%-30s | %10.4f | %12.2f | %12d",
    r_naive.label, r_naive.elapsed, r_naive.alloc_kb, r_naive.total))
print(string.format("%-30s | %10.4f | %12.2f | %12d",
    r_opt.label, r_opt.elapsed, r_opt.alloc_kb, r_opt.total))
print(string.format("\nSpeedup: %.2fx | Memory saved: %.2f KB",
    r_naive.elapsed / r_opt.elapsed, r_naive.alloc_kb - r_opt.alloc_kb))
