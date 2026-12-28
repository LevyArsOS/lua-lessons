local naive = require("lessons.CoroutinesVsStateMachine.naive")
local optimized = require("lessons.CoroutinesVsStateMachine.optimized")

local COUNT = 2000
local TICKS = 120
local DT = 1 / 60

collectgarbage("collect")
local mn0 = collectgarbage("count")
local n_entities = naive.create(COUNT)
local mn1 = collectgarbage("count")
for tick = 1, TICKS do
    naive.step(n_entities, COUNT, DT, tick > 1)
end

collectgarbage("collect")
local mo0 = collectgarbage("count")
local fsm = optimized.create(COUNT)
local mo1 = collectgarbage("count")
for _ = 1, TICKS do
    optimized.step(fsm, COUNT, DT)
end

for i = 1, COUNT do
    local ne = n_entities[i]
    assert(math.abs(ne.x - fsm.xs[i]) < 1e-6, "Position mismatch at entity " .. i)
    assert(ne.energy == fsm.energies[i], "Energy mismatch at entity " .. i)
    assert(ne.state == fsm.states[i], "State mismatch at entity " .. i)
end

assert((mo1 - mo0) < (mn1 - mn0), "Expected flat FSM to allocate less heap than coroutines")

print("All CoroutinesVsStateMachine tests passed.")
