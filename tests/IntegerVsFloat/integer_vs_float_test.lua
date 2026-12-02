local naive = require("lessons.IntegerVsFloat.naive")
local optimized = require("lessons.IntegerVsFloat.optimized")

local ENTITY_COUNT = 50000
local FRAMES = 5
local GRID_W = 64

-- 1. Parity across 50,000 entities
local e_naive = naive.create_entities(ENTITY_COUNT)
local e_opt = optimized.create_entities(ENTITY_COUNT)

local total_naive = naive.simulate(e_naive, FRAMES, GRID_W)
local total_opt = optimized.simulate(e_opt, FRAMES, GRID_W)

assert(total_opt == total_naive,
    string.format("Total mismatch: expected %d, got %d", total_naive, total_opt))

-- 2. Lua 5.3+ integer subtype preservation check
if math.type ~= nil then
    assert(math.type(total_opt) == "integer", "Expected integer subtype for total_opt")
    assert(math.type(e_opt.cells[1]) == "integer", "Expected integer subtype for cell")
    assert(math.type(e_opt.masks[1]) == "integer", "Expected integer subtype for bitmask")
end

-- 3. Edge cases: zero entities and zero frames
assert(naive.simulate(naive.create_entities(0), FRAMES, GRID_W) == 0, "Naive zero entities")
assert(optimized.simulate(optimized.create_entities(0), FRAMES, GRID_W) == 0, "Optimized zero entities")
assert(naive.simulate(naive.create_entities(10), 0, GRID_W) == 0, "Naive zero frames")
assert(optimized.simulate(optimized.create_entities(10), 0, GRID_W) == 0, "Optimized zero frames")

-- All-bits-set mask (including FLAG_FROZEN) should skip all entities -> total 0
local frozen_data = optimized.create_entities(10)
for i = 1, 10 do
    frozen_data.masks[i] = 15
end
assert(optimized.simulate(frozen_data, 5, GRID_W) == 0, "All-bits-set frozen mask")

print("All IntegerVsFloat tests passed.")
