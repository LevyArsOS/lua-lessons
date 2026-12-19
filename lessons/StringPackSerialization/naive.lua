-- Naive: formats ASCII text records via string.format and parses with string.gmatch into new sub-tables.

local M = {}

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

function M.encode(entities)
    local count = #entities
    if count == 0 then
        return ""
    end
    local parts = {}
    for i = 1, count do
        local e = entities[i]
        parts[i] = string.format("%d:%.8f:%.8f:%d:%d;", e.id, e.x, e.y, e.hp, e.flags)
    end
    return table.concat(parts)
end

function M.decode(blob)
    local out = {}
    if blob == "" then
        return out
    end
    local idx = 0
    for id, x, y, hp, flags in string.gmatch(blob, "(%d+):([%-%d%.]+):([%-%d%.]+):(%d+):(%d+);") do
        idx = idx + 1
        out[idx] = {
            id = tonumber(id),
            x = tonumber(x),
            y = tonumber(y),
            hp = tonumber(hp),
            flags = tonumber(flags),
        }
    end
    return out
end

return M
