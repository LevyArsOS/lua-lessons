local naive = require("lessons.HotReloadDesign.naive")
local optimized = require("lessons.HotReloadDesign.optimized")

local COUNT = 10000
local DT = 1 / 60
local V1 = { drag = 0.05, regen = 2.0, drain = 0.0 }
local V2 = { drag = 0.10, regen = 3.5, drain = 1.2 }

local n_entities = naive.create(COUNT, V1)
local world = optimized.create_world(COUNT, V1, optimized.v1_system)

for _ = 1, 10 do
    naive.step(n_entities, DT)
    optimized.step(world, DT)
end

collectgarbage("collect")
local mn0 = collectgarbage("count")
local t0 = os.clock()
n_entities = naive.reload_v2(n_entities, V2)
local dt_n_reload = os.clock() - t0
local mn1 = collectgarbage("count")
local ns = naive.step(n_entities, DT)
local dt_n_total = os.clock() - t0

collectgarbage("collect")
local mo0 = collectgarbage("count")
local t1 = os.clock()
optimized.swap(world, V2, optimized.v2_system)
local dt_o_reload = os.clock() - t1
local mo1 = collectgarbage("count")
local osum = optimized.step(world, DT)
local dt_o_total = os.clock() - t1

print(string.format("HotReloadDesign Benchmark (%d entities, v1 -> v2 reload + 1 step)", COUNT))
print(string.format("%-26s | %12s | %12s | %12s", "Approach", "Reload (ms)", "Total (ms)", "Reload KB"))
print(string.rep("-", 72))
print(string.format("%-26s | %12.4f | %12.4f | %12.2f", "Naive (migrate closures)", dt_n_reload * 1000, dt_n_total * 1000, mn1 - mn0))
print(string.format("%-26s | %12.4f | %12.4f | %12.2f", "Optimized (swap system)", dt_o_reload * 1000, dt_o_total * 1000, mo1 - mo0))
print(string.format("\nTotal speedup: %.2fx | Checksum diff: %.9f", dt_n_total / math.max(1e-9, dt_o_total), math.abs(ns - osum)))
