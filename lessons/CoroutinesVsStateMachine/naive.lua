local M = {}

local IDLE, MOVE, ATTACK, COOLDOWN = 1, 2, 3, 4

local function behavior(e, dt)
    while true do
        -- IDLE
        e.state = IDLE
        local t = 0.25
        while t > 1e-6 do
            t = t - dt
            dt = coroutine.yield()
        end

        -- MOVE
        e.state = MOVE
        t = 0.50
        while t > 1e-6 do
            e.x = e.x + 10 * dt
            t = t - dt
            dt = coroutine.yield()
        end

        -- ATTACK
        e.state = ATTACK
        e.energy = e.energy - 5
        t = 0.25
        while t > 1e-6 do
            t = t - dt
            dt = coroutine.yield()
        end

        -- COOLDOWN
        e.state = COOLDOWN
        t = 0.50
        while t > 1e-6 do
            t = t - dt
            dt = coroutine.yield()
        end
    end
end

function M.create(count)
    local entities = {}
    for i = 1, count do
        local e = { x = 0, energy = 100, state = IDLE }
        e.co = coroutine.create(behavior)
        entities[i] = e
    end
    return entities
end

function M.step(entities, count, dt, started)
    local resume = coroutine.resume
    for i = 1, count do
        local e = entities[i]
        local ok, err
        if not started then
            ok, err = resume(e.co, e, dt)
        else
            ok, err = resume(e.co, dt)
        end
        if not ok then error(err) end
    end
end

return M
