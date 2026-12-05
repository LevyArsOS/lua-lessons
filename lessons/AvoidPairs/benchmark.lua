package.path = "./?.lua;./?/init.lua;" .. package.path

local naive = require("lessons.AvoidPairs.naive")
local optimized = require("lessons.AvoidPairs.optimized")

local SPAWN_COUNT = 10000
local FRAMES = 60
local DT = 0.016

local function build_and_churn(mod)
    local store = mod.new_store()
    for i = 1, SPAWN_COUNT do
        local id = i * 7
        mod.add(store, id, i * 0.5, i * 0.25, 1.5, -0.5)
    end
    for i = 1, SPAWN_COUNT, 2 do
        mod.remove(store, i * 7)
    end
    return store
end

-- Warmup
local w1 = build_and_churn(naive)
local w2 = build_and_churn(optimized)
naive.update(w1, 2, DT)
optimized.update(w2, 2, DT)

local s_naive = build_and_churn(naive)
local s_opt = build_and_churn(optimized)

local t0 = os.clock()
local sum_naive = naive.update(s_naive, FRAMES, DT)
local naive_s = os.clock() - t0

local t1 = os.clock()
local sum_opt = optimized.update(s_opt, FRAMES, DT)
local opt_s = os.clock() - t1

print(string.format("AvoidPairs Benchmark (%d live entities after 50%% churn x %d frames)",
    s_opt.n, FRAMES))
print(string.format("%-32s | %10s | %14s", "Approach", "Time (s)", "Checksum"))
print(string.rep("-", 62))
print(string.format("%-32s | %10.4f | %14.4f", "Naive (pairs over hash table)", naive_s, sum_naive))
print(string.format("%-32s | %10.4f | %14.4f", "Optimized (dense 1..n array)", opt_s, sum_opt))
print(string.format("\nSpeedup: %.2fx | Checksum diff: %.9f",
    naive_s / opt_s, math.abs(sum_naive - sum_opt)))
