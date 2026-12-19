-- Optimized: requires math_utils once at module load and caches hot helper functions as locals.

local utils = require("lessons.ModuleCaching.math_utils")
local damp = utils.Vec2.damp
local clamp = utils.Vec2.clamp
local length_sq = utils.Vec2.length_sq

local M = {}

function M.create_entities(count)
    local entities = {}
    for i = 1, count do
        entities[i] = {
            vx = ((i % 20) - 10) * 1.5,
            vy = ((i % 14) - 7) * 1.25,
            factor = 0.25,
        }
    end
    return entities
end

local function step_entity(e, dt)
    e.vx = clamp(damp(e.vx, e.factor, dt), -50.0, 50.0)
    e.vy = clamp(damp(e.vy, e.factor, dt), -50.0, 50.0)
    return length_sq(e.vx, e.vy)
end

function M.simulate(entities, frames, dt)
    local count = #entities
    if count == 0 or frames <= 0 then
        return 0.0
    end
    local total = 0.0
    for _ = 1, frames do
        for i = 1, count do
            total = total + step_entity(entities[i], dt)
        end
    end
    return total
end

return M
