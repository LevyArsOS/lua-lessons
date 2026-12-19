package.path = "./?.lua;./?/init.lua;" .. package.path

local naive = require("lessons.ModuleCaching.naive")
local optimized = require("lessons.ModuleCaching.optimized")

local ENTITY_COUNT = 50000
local FRAMES = 20
local DT = 0.016

-- Warmup
naive.simulate(naive.create_entities(100), 2, DT)
optimized.simulate(optimized.create_entities(100), 2, DT)

local e_naive = naive.create_entities(ENTITY_COUNT)
local e_opt = optimized.create_entities(ENTITY_COUNT)

local t0 = os.clock()
local sum_naive = naive.simulate(e_naive, FRAMES, DT)
local naive_s = os.clock() - t0

local t1 = os.clock()
local sum_opt = optimized.simulate(e_opt, FRAMES, DT)
local opt_s = os.clock() - t1

print(string.format("ModuleCaching Benchmark (%d entities x %d frames = %d steps)",
    ENTITY_COUNT, FRAMES, ENTITY_COUNT * FRAMES))
print(string.format("%-32s | %10s | %14s", "Approach", "Time (s)", "Checksum"))
print(string.rep("-", 62))
print(string.format("%-32s | %10.4f | %14.4f", "Naive (in-loop require)", naive_s, sum_naive))
print(string.format("%-32s | %10.4f | %14.4f", "Optimized (top-level locals)", opt_s, sum_opt))
print(string.format("\nSpeedup: %.2fx | Checksum diff: %.9f",
    naive_s / opt_s, math.abs(sum_naive - sum_opt)))
