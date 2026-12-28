local bench = require("lessons.common.bench")
local naive = require("lessons.HotReloadDesign.naive")
local optimized = require("lessons.HotReloadDesign.optimized")

local COUNT = 10000
local DT = 1 / 60
local V1 = { drag = 0.05, regen = 2.0, drain = 0.0 }
local V2 = { drag = 0.10, regen = 3.5, drain = 1.2 }

local n_entities = naive.create(COUNT, V1)
local world = optimized.create_world(COUNT, V1, optimized.v1_system)

for _ = 1, 10 do
    assert(math.abs(naive.step(n_entities, DT) - optimized.step(world, DT)) < 1e-6)
end

-- Reload to v2
n_entities = naive.reload_v2(n_entities, V2)
bench.assert_zero_alloc(function()
    optimized.swap(world, V2, optimized.v2_system)
end, 10, 1.0)

for _ = 1, 10 do
    assert(math.abs(naive.step(n_entities, DT) - optimized.step(world, DT)) < 1e-5)
end

for i = 1, COUNT do
    assert(world.state.ticks[i] == 20)
    assert(math.abs(n_entities[i].x - world.state.xs[i]) < 1e-6)
    assert(math.abs(n_entities[i].hp - world.state.hps[i]) < 1e-6)
    assert(math.abs(n_entities[i].energy - world.state.energies[i]) < 1e-6)
end

print("All HotReloadDesign tests passed.")
