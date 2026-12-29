local M = {}

local WEAK_KEYS_MT = { __mode = "k" }

function M.new_cache()
    return setmetatable({}, WEAK_KEYS_MT)
end

function M.get_or_compute(cache, entity)
    local meta = cache[entity]
    if not meta then
        local r = entity.radius
        meta = { area = math.pi * r * r, diag = r * 2 }
        cache[entity] = meta
    end
    return meta
end

function M.count_entries(cache)
    local n = 0
    for _ in pairs(cache) do
        n = n + 1
    end
    return n
end

return M
