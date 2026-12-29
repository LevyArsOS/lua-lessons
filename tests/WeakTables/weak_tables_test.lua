local naive = require("lessons.WeakTables.naive")
local optimized = require("lessons.WeakTables.optimized")

local nc = naive.new_cache()
local oc = optimized.new_cache()

-- Active entities keep identical cached metadata
local strong_active = {}
local weak_active = {}
for i = 1, 100 do
    strong_active[i] = { id = i, radius = i * 0.5 }
    weak_active[i] = { id = i, radius = i * 0.5 }
    local nm = naive.get_or_compute(nc, strong_active[i])
    local om = optimized.get_or_compute(oc, weak_active[i])
    assert(nm.area == om.area and nm.diag == om.diag)
end

-- Transient entities dropped after caching (separate objects so strong cache
-- does not keep weak-cache keys alive)
do
    for i = 1, 500 do
        local strong_temp = { id = 1000 + i, radius = 3 }
        local weak_temp = { id = 1000 + i, radius = 3 }
        naive.get_or_compute(nc, strong_temp)
        optimized.get_or_compute(oc, weak_temp)
    end
end

collectgarbage("collect")
assert(naive.count_entries(nc) == 600, "Strong cache retains all 600 entries")
assert(optimized.count_entries(oc) == 100, "Weak-key cache reclaims the 500 dead entries")

-- Dropping remaining active references clears weak cache completely
strong_active = nil
weak_active = nil
collectgarbage("collect")
assert(optimized.count_entries(oc) == 0, "Weak-key cache must be empty after all keys are dropped")
assert(naive.count_entries(nc) == 600, "Strong cache still leaks all 600 entries")

print("All WeakTables tests passed.")
