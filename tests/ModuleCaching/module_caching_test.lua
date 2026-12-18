local math_utils = require("lessons.ModuleCaching.math_utils")
local naive = require("lessons.ModuleCaching.naive")
local optimized = require("lessons.ModuleCaching.optimized")

local function assert_near(a, b, eps, msg)
    if math.abs(a - b) > eps then
        error(string.format("%s: expected %.9f, got %.9f", msg, b, a))
    end
end

-- 1. Helper math functions
assert_near(math_utils.Vec2.length_sq(3.0, 4.0), 25.0, 1e-9, "length_sq")
assert_near(math_utils.Vec2.clamp(120.0, -50.0, 50.0), 50.0, 1e-9, "clamp high")
assert_near(math_utils.Vec2.clamp(-120.0, -50.0, 50.0), -50.0, 1e-9, "clamp low")

-- 2. Parity across 50,000 entities
local count = 50000
local frames = 5
local dt = 0.016

local e_naive = naive.create_entities(count)
local e_opt = optimized.create_entities(count)

local sum_naive = naive.simulate(e_naive, frames, dt)
local sum_opt = optimized.simulate(e_opt, frames, dt)

assert_near(sum_opt, sum_naive, 1e-6, "50k entity checksum parity")

-- 3. Edge cases: empty list and zero frames
assert_near(naive.simulate({}, frames, dt), 0.0, 1e-9, "Naive empty")
assert_near(optimized.simulate({}, frames, dt), 0.0, 1e-9, "Optimized empty")
assert_near(naive.simulate(naive.create_entities(10), 0, dt), 0.0, 1e-9, "Naive zero frames")
assert_near(optimized.simulate(optimized.create_entities(10), 0, dt), 0.0, 1e-9, "Optimized zero frames")

print("All ModuleCaching tests passed.")
