local M = {}

M.Vec2 = {}

function M.Vec2.length_sq(vx, vy)
    return (vx * vx) + (vy * vy)
end

function M.Vec2.damp(v, factor, dt)
    return v * (1.0 - (factor * dt))
end

function M.Vec2.clamp(v, min_v, max_v)
    if v < min_v then return min_v end
    if v > max_v then return max_v end
    return v
end

return M
