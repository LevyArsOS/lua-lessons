-- Optimized: dense 1..n array + pos_of[id] reverse map with O(1) swap-and-pop removal
-- and sequential numeric for i = 1, n iteration.

local M = {}

function M.new_store()
    return { items = {}, pos_of = {}, n = 0 }
end

function M.add(store, id, x, y, vx, vy)
    local existing = store.pos_of[id]
    if existing ~= nil then
        local e = store.items[existing]
        e.x, e.y, e.vx, e.vy = x, y, vx, vy
        return
    end
    local next_idx = store.n + 1
    store.n = next_idx
    store.pos_of[id] = next_idx
    store.items[next_idx] = { id = id, x = x, y = y, vx = vx, vy = vy }
end

function M.remove(store, id)
    local idx = store.pos_of[id]
    if idx == nil then
        return false
    end
    local n = store.n
    local items = store.items
    if idx ~= n then
        local moved = items[n]
        items[idx] = moved
        store.pos_of[moved.id] = idx
    end
    items[n] = nil
    store.pos_of[id] = nil
    store.n = n - 1
    return true
end

function M.update(store, frames, dt)
    local n = store.n
    if n == 0 or frames <= 0 then
        return 0.0
    end
    local items = store.items
    for _ = 1, frames do
        for i = 1, n do
            local e = items[i]
            e.x = e.x + e.vx * dt
            e.y = e.y + e.vy * dt
        end
    end
    local sum = 0.0
    for i = 1, n do
        local e = items[i]
        sum = sum + e.x + e.y
    end
    return sum
end

return M
