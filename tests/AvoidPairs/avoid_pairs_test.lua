local naive = require("lessons.AvoidPairs.naive")
local optimized = require("lessons.AvoidPairs.optimized")

local function assert_near(a, b, eps, msg)
    if math.abs(a - b) > eps then
        error(string.format("%s: expected %.9f, got %.9f", msg, b, a))
    end
end

-- 1. Swap-and-pop first, middle, last, and double-remove invariants
local sn = naive.new_store()
local so = optimized.new_store()

for _, id in ipairs({ 10, 20, 30, 40, 50 }) do
    naive.add(sn, id, id, id * 2, 1.0, 2.0)
    optimized.add(so, id, id, id * 2, 1.0, 2.0)
end

assert(naive.remove(sn, 10) and optimized.remove(so, 10), "Remove first")
assert(naive.remove(sn, 50) and optimized.remove(so, 50), "Remove last (idx == n)")
assert(naive.remove(sn, 30) and optimized.remove(so, 30), "Remove middle")
assert(not optimized.remove(so, 30), "Double remove no-op")
assert(not optimized.remove(so, 999), "Non-existent remove no-op")

assert_near(optimized.update(so, 10, 0.016), naive.update(sn, 10, 0.016), 1e-6, "Small store parity")

-- 2. Large-scale 10,000 spawns, 5,000 removals, 60 frames
local bn = naive.new_store()
local bo = optimized.new_store()
for i = 1, 10000 do
    local id = i * 7
    naive.add(bn, id, i * 0.5, i * 0.25, 1.5, -0.5)
    optimized.add(bo, id, i * 0.5, i * 0.25, 1.5, -0.5)
end
for i = 1, 10000, 2 do
    assert(naive.remove(bn, i * 7))
    assert(optimized.remove(bo, i * 7))
end
assert(bn.count == 5000 and bo.n == 5000, "Active count mismatch")
assert_near(optimized.update(bo, 60, 0.016), naive.update(bn, 60, 0.016), 1e-3, "10k churn parity")

-- 3. Empty store edge case
local empty = optimized.new_store()
assert_near(optimized.update(empty, 10, 0.016), 0.0, 1e-9, "Empty store update")

print("All AvoidPairs tests passed.")
