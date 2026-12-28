local M = {}

local IDLE, MOVE, ATTACK, COOLDOWN = 1, 2, 3, 4

function M.create(count)
    local states, timers, xs, energies = {}, {}, {}, {}
    for i = 1, count do
        states[i] = IDLE
        timers[i] = 0.25
        xs[i] = 0
        energies[i] = 100
    end
    return {
        states = states,
        timers = timers,
        xs = xs,
        energies = energies,
    }
end

function M.step(fsm, count, dt)
    local states = fsm.states
    local timers = fsm.timers
    local xs = fsm.xs
    local energies = fsm.energies

    for i = 1, count do
        local st = states[i]
        local t = timers[i]
        if st == MOVE then
            xs[i] = xs[i] + 10 * dt
        end
        t = t - dt
        if t <= 1e-6 then
            if st == IDLE then
                states[i] = MOVE
                timers[i] = 0.50
            elseif st == MOVE then
                states[i] = ATTACK
                energies[i] = energies[i] - 5
                timers[i] = 0.25
            elseif st == ATTACK then
                states[i] = COOLDOWN
                timers[i] = 0.50
            else
                states[i] = IDLE
                timers[i] = 0.25
            end
        else
            timers[i] = t
        end
    end
end

return M
