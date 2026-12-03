-- Optimized: packs binary records with Lua 5.3+ string.pack("<I4ddI2I2", ...) (24 bytes/entity)
-- and unpacks with cursor offset advancement, falling back to fixed-width binary bytes on LuaJIT.

local M = {}

local HAS_STRING_PACK = (string.pack ~= nil)
local FMT = "<I4ddI2I2"

function M.create_entities(count)
    local entities = {}
    for i = 1, count do
        entities[i] = {
            id = i,
            x = (i * 0.5) - 100.0,
            y = ((i % 256) * 0.25) - 32.0,
            hp = 100 + (i % 500),
            flags = i % 16,
        }
    end
    return entities
end

if HAS_STRING_PACK then
    local pack = string.pack
    local unpack = string.unpack

    function M.encode(entities)
        local count = #entities
        if count == 0 then
            return ""
        end
        local parts = {}
        for i = 1, count do
            local e = entities[i]
            parts[i] = pack(FMT, e.id, e.x, e.y, e.hp, e.flags)
        end
        return table.concat(parts)
    end

    function M.decode(blob, out)
        out = out or {}
        local len = #blob
        if len == 0 then
            return out, 0
        end
        local pos = 1
        local idx = 0
        while pos <= len do
            idx = idx + 1
            local id, x, y, hp, flags, next_pos = unpack(FMT, blob, pos)
            local slot = out[idx]
            if slot == nil then
                slot = {}
                out[idx] = slot
            end
            slot.id = id
            slot.x = x
            slot.y = y
            slot.hp = hp
            slot.flags = flags
            pos = next_pos
        end
        return out, idx
    end
else
    -- LuaJIT / Lua 5.1 fallback using FFI struct packing for 24-byte fixed layout
    local ffi = require("ffi")
    ffi.cdef[[
        #pragma pack(push, 1)
        typedef struct { uint32_t id; double x; double y; uint16_t hp; uint16_t flags; } WireEntity;
        #pragma pack(pop)
    ]]
    local rec_size = ffi.sizeof("WireEntity")

    function M.encode(entities)
        local count = #entities
        if count == 0 then
            return ""
        end
        local buf = ffi.new("WireEntity[?]", count)
        for i = 1, count do
            local e = entities[i]
            buf[i - 1].id = e.id
            buf[i - 1].x = e.x
            buf[i - 1].y = e.y
            buf[i - 1].hp = e.hp
            buf[i - 1].flags = e.flags
        end
        return ffi.string(buf, count * rec_size)
    end

    function M.decode(blob, out)
        out = out or {}
        local len = #blob
        if len == 0 then
            return out, 0
        end
        local count = math.floor(len / rec_size)
        local ptr = ffi.cast("const WireEntity*", blob)
        for i = 1, count do
            local rec = ptr[i - 1]
            local slot = out[i]
            if slot == nil then
                slot = {}
                out[i] = slot
            end
            slot.id = tonumber(rec.id)
            slot.x = rec.x
            slot.y = rec.y
            slot.hp = rec.hp
            slot.flags = rec.flags
        end
        return out, count
    end
end

return M
