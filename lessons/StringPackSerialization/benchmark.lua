package.path = "./?.lua;./?/init.lua;" .. package.path

local naive = require("lessons.StringPackSerialization.naive")
local optimized = require("lessons.StringPackSerialization.optimized")

local ENTITY_COUNT = 5000
local entities = naive.create_entities(ENTITY_COUNT)

local function measure(label, encode_fn, decode_fn, reuse_buf)
    collectgarbage("collect")
    collectgarbage("stop")
    local mem_before = collectgarbage("count")
    local t0 = os.clock()
    local blob = encode_fn(entities)
    local decoded = decode_fn(blob, reuse_buf)
    local elapsed = os.clock() - t0
    local mem_after = collectgarbage("count")
    collectgarbage("restart")
    collectgarbage("collect")
    return {
        label = label,
        elapsed = elapsed,
        alloc_kb = mem_after - mem_before,
        bytes = #blob,
        count = #decoded,
    }
end

-- Warmup
local warm_buf = {}
local _ = optimized.decode(optimized.encode(naive.create_entities(50)), warm_buf)
_ = naive.decode(naive.encode(naive.create_entities(50)))

local reuse = {}
local r_naive = measure("Naive (string.format+gmatch)", naive.encode, naive.decode, nil)
local r_opt = measure("Optimized (string.pack)", optimized.encode, optimized.decode, reuse)

print(string.format("StringPackSerialization Benchmark (%d entities round-trip)", ENTITY_COUNT))
print(string.format("%-30s | %10s | %12s | %12s", "Approach", "Time (s)", "GC Alloc(KB)", "Payload (B)"))
print(string.rep("-", 74))
print(string.format("%-30s | %10.4f | %12.2f | %12d",
    r_naive.label, r_naive.elapsed, r_naive.alloc_kb, r_naive.bytes))
print(string.format("%-30s | %10.4f | %12.2f | %12d",
    r_opt.label, r_opt.elapsed, r_opt.alloc_kb, r_opt.bytes))
print(string.format("\nSpeedup: %.2fx | Payload reduction: %.1f%% (%d -> %d bytes)",
    r_naive.elapsed / r_opt.elapsed,
    (1.0 - (r_opt.bytes / r_naive.bytes)) * 100.0,
    r_naive.bytes, r_opt.bytes))
