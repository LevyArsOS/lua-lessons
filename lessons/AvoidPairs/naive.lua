-- Naive: stores entities in a sparse ID-keyed hash table, removes via t[id] = nil,
-- and iterates with pairs() (scanning empty tombstone buckets).

local M = {}

function M.new_store()
    return { items = {}, count = 0 }
end

function M.add(store, id, x, y, vx, vy)
    if store.items[id] == nil then
        store.count = store.count + 1
    end
    store.items[id] = { id = id, x = x, y = y, vx = vx, vy = vy }
end

function M.remove(store, id)
    if store.items[id] == nil then
        return false
    end
    store.items[id] = nil
    store.count = store.count - 1
    return true
end

function M.update(store, frames, dt)
    if store.count == 0 or frames <= 0 then
        return 0.0
    end
    local items = store.items
    for _ = 1, frames do
        for _, e in pairs(items) do
            e.x = e.x + e.vx * dt
            e.y = e.y + e.vy * dt
        end
    end
    local sum = 0.0
    for _, e in pairs(items) do
        sum = sum + e.x + e.y
    end
    return sum
end

return M
