local naive = require("lessons.CoroutinesVsStateMachine.naive")
local optimized = require("lessons.CoroutinesVsStateMachine.optimized")

local COUNT = 2000
local TICKS = 120
local DT = 1 / 60

collectgarbage("collect")
local mem_n0 = collectgarbage("count")
local t0 = os.clock()
local n_entities = naive.create(COUNT)
local mem_n1 = collectgarbage("count")
for tick = 1, TICKS do
    naive.step(n_entities, COUNT, DT, tick > 1)
end
local dt_naive = os.clock() - t0

collectgarbage("collect")
local mem_o0 = collectgarbage("count")
local t1 = os.clock()
local fsm = optimized.create(COUNT)
local mem_o1 = collectgarbage("count")
for _ = 1, TICKS do
    optimized.step(fsm, COUNT, DT)
end
local dt_opt = os.clock() - t1

print(string.format("CoroutinesVsStateMachine Benchmark (%d entities x %d ticks)", COUNT, TICKS))
print(string.format("%-28s | %10s | %12s", "Approach", "Time (s)", "Heap (KB)"))
print(string.rep("-", 56))
print(string.format("%-28s | %10.4f | %12.2f", "Naive (coroutine/entity)", dt_naive, mem_n1 - mem_n0))
print(string.format("%-28s | %10.4f | %12.2f", "Optimized (flat FSM)", dt_opt, mem_o1 - mem_o0))
print(string.format("\nSpeedup: %.2fx | Memory reduction: %.2fx", dt_naive / dt_opt, (mem_n1 - mem_n0) / math.max(0.01, mem_o1 - mem_o0)))
