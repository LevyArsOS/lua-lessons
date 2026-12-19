local M = {}

function M.step(xs, ys, rs, count)
    local collisions = 0
    local checksum = 0
    for i = 1, count - 1 do
        local xi, yi, ri = xs[i], ys[i], rs[i]
        for j = i + 1, count do
            local dx = xs[j] - xi
            local dy = ys[j] - yi
            local rsum = ri + rs[j]
            if dx * dx + dy * dy <= rsum * rsum then
                collisions = collisions + 1
                checksum = checksum + i * 100003 + j
            end
        end
    end
    return collisions, checksum
end

return M
