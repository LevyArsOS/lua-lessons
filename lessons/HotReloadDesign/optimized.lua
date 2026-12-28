local max = math.max

local M = {}

M.v1_system = {
    step = function(state, rules, dt)
        local xs, vxs, energies, ticks = state.xs, state.vxs, state.energies, state.ticks
        local damp = 1 - rules.drag * dt
        local regen = rules.regen * dt
        for i = 1, state.count do
            local vx = vxs[i] * damp
            vxs[i] = vx
            xs[i] = xs[i] + vx * dt
            energies[i] = energies[i] + regen
            ticks[i] = ticks[i] + 1
        end
    end,
}

M.v2_system = {
    step = function(state, rules, dt)
        local xs, vxs, hps, energies, ticks = state.xs, state.vxs, state.hps, state.energies, state.ticks
        local damp = 1 - rules.drag * dt
        local accel = 1.5 * dt
        local regen = rules.regen * dt
        local drain = rules.drain * dt
        for i = 1, state.count do
            local vx = (vxs[i] + accel) * damp
            vxs[i] = vx
            xs[i] = xs[i] + vx * dt
            energies[i] = energies[i] + regen
            local hp = hps[i] - drain
            hps[i] = max(0, hp)
            ticks[i] = ticks[i] + 1
        end
    end,
}

function M.create_world(count, rules, system)
    local hps, energies, xs, vxs, ticks = {}, {}, {}, {}, {}
    for i = 1, count do
        hps[i] = 100
        energies[i] = 50
        xs[i] = i * 0.1
        vxs[i] = 5 + (i % 7)
        ticks[i] = 0
    end
    return {
        state = { count = count, hps = hps, energies = energies, xs = xs, vxs = vxs, ticks = ticks },
        rules = rules,
        system = system,
    }
end

function M.swap(world, new_rules, new_system)
    world.rules = new_rules
    world.system = new_system
end

function M.step(world, dt)
    local state = world.state
    world.system.step(state, world.rules, dt)
    local xs, hps, energies = state.xs, state.hps, state.energies
    local sum = 0
    for i = 1, state.count do
        sum = sum + xs[i] + hps[i] + energies[i]
    end
    return sum
end

return M
