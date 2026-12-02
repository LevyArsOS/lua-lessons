-- Naive: uses math.floor(cell / grid_w) float division and per-entity boolean flag sub-tables.

local M = {}

function M.create_entities(count)
    local entities = {}
    for i = 1, count do
        entities[i] = {
            cell = (i * 13) % 4096,
            flags = {
                active = (i % 2 == 0),
                moving = (i % 3 == 0),
                shielded = (i % 5 == 0),
                frozen = (i % 11 == 0),
            },
        }
    end
    return entities
end

function M.simulate(entities, frames, grid_w)
    local count = #entities
    if count == 0 or frames <= 0 or grid_w <= 0 then
        return 0
    end

    local total = 0
    for _ = 1, frames do
        for i = 1, count do
            local e = entities[i]
            local f = e.flags
            if f.active and f.moving and not f.frozen then
                local row = math.floor(e.cell / grid_w)
                local col = e.cell % grid_w
                total = total + row + col
                e.cell = (e.cell + 1) % 4096
            end
        end
    end
    return total
end

return M
