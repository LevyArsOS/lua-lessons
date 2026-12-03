local naive = require("lessons.StringPackSerialization.naive")
local optimized = require("lessons.StringPackSerialization.optimized")

local function assert_near(a, b, eps, msg)
    if math.abs(a - b) > eps then
        error(string.format("%s: expected %.9f, got %.9f", msg, b, a))
    end
end

-- 1. Round-trip parity across 5,000 entities
local count = 5000
local entities = naive.create_entities(count)

local text_blob = naive.encode(entities)
local bin_blob = optimized.encode(entities)

assert(#bin_blob == count * 24, string.format("Expected %d bytes, got %d", count * 24, #bin_blob))
assert(#bin_blob < #text_blob, "Binary payload must be smaller than text payload")

local dec_naive = naive.decode(text_blob)
local dec_opt, dec_count = optimized.decode(bin_blob, {})
assert(#dec_naive == count and dec_count == count, "Decoded count mismatch")

for i = 1, count do
    local e = entities[i]
    local n = dec_naive[i]
    local o = dec_opt[i]
    assert(o.id == e.id and n.id == e.id, "id mismatch")
    assert_near(o.x, e.x, 1e-12, "binary x exact round-trip")
    assert_near(o.y, e.y, 1e-12, "binary y exact round-trip")
    assert_near(n.x, e.x, 1e-6, "text x round-trip")
    assert_near(n.y, e.y, 1e-6, "text y round-trip")
    assert(o.hp == e.hp and n.hp == e.hp, "hp mismatch")
    assert(o.flags == e.flags and n.flags == e.flags, "flags mismatch")
end

-- 2. Empty entity list edge case
assert(naive.encode({}) == "", "Naive empty encode")
assert(optimized.encode({}) == "", "Optimized empty encode")
assert(#naive.decode("") == 0, "Naive empty decode")
local empty_out, empty_count = optimized.decode("", {})
assert(empty_count == 0 and #empty_out == 0, "Optimized empty decode")

print("All StringPackSerialization tests passed.")
