local naive = require("lessons.WeakTables.naive")
local optimized = require("lessons.WeakTables.optimized")

local COUNT = 20000

local function run_wave(mod)
    local cache = mod.new_cache()
    collectgarbage("collect")
    local base_kb = collectgarbage("count")

    do
        local wave = {}
        for i = 1, COUNT do
            local e = { id = i, radius = 1 + (i % 10) }
            wave[i] = e
            mod.get_or_compute(cache, e)
        end
    end -- wave dropped here

    local t0 = os.clock()
    collectgarbage("collect")
    local gc_ms = (os.clock() - t0) * 1000
    local retained_kb = collectgarbage("count") - base_kb
    local retained_entries = mod.count_entries(cache)
    return retained_kb, retained_entries, gc_ms
end

local n_kb, n_entries, n_gc = run_wave(naive)
local o_kb, o_entries, o_gc = run_wave(optimized)

print(string.format("WeakTables Benchmark (%d transient entities dropped)", COUNT))
print(string.format("%-26s | %12s | %12s | %10s", "Approach", "Retained KB", "Entries Left", "GC (ms)"))
print(string.rep("-", 68))
print(string.format("%-26s | %12.2f | %12d | %10.2f", "Naive (strong cache)", n_kb, n_entries, n_gc))
print(string.format("%-26s | %12.2f | %12d | %10.2f", "Optimized (__mode = 'k')", o_kb, o_entries, o_gc))
