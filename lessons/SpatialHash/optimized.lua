local floor = math.floor

local M = {}

function M.new_grid(cols, rows, cell_size)
    local total = cols * rows
    local buckets = {}
    local counts = {}
    for c = 1, total do
        buckets[c] = {}
        counts[c] = 0
    end
    return {
        cols = cols,
        rows = rows,
        inv_cell_size = 1 / cell_size,
        buckets = buckets,
        counts = counts,
        active = {},
        active_count = 0,
    }
end

local function clamp(v, limit)
    if v < 0 then return 0 end
    if v >= limit then return limit - 1 end
    return v
end

function M.step(grid, xs, ys, rs, count)
    local cols = grid.cols
    local rows = grid.rows
    local inv = grid.inv_cell_size
    local buckets = grid.buckets
    local counts = grid.counts
    local active = grid.active

    for k = 1, grid.active_count do
        counts[active[k]] = 0
    end
    local active_count = 0

    for i = 1, count do
        local cx = clamp(floor(xs[i] * inv), cols)
        local cy = clamp(floor(ys[i] * inv), rows)
        local cell = cy * cols + cx + 1
        local cnt = counts[cell]
        if cnt == 0 then
            active_count = active_count + 1
            active[active_count] = cell
        end
        cnt = cnt + 1
        counts[cell] = cnt
        buckets[cell][cnt] = i
    end
    grid.active_count = active_count

    local collisions = 0
    local checksum = 0

    for i = 1, count do
        local xi, yi, ri = xs[i], ys[i], rs[i]
        local cx = clamp(floor(xi * inv), cols)
        local cy = clamp(floor(yi * inv), rows)

        local min_x = cx > 0 and cx - 1 or 0
        local max_x = cx + 1 < cols and cx + 1 or cols - 1
        local min_y = cy > 0 and cy - 1 or 0
        local max_y = cy + 1 < rows and cy + 1 or rows - 1

        for ny = min_y, max_y do
            local row_base = ny * cols + 1
            for nx = min_x, max_x do
                local cell = row_base + nx
                local bucket = buckets[cell]
                local bcount = counts[cell]
                for k = 1, bcount do
                    local j = bucket[k]
                    if j > i then
                        local dx = xs[j] - xi
                        local dy = ys[j] - yi
                        local rsum = ri + rs[j]
                        if dx * dx + dy * dy <= rsum * rsum then
                            collisions = collisions + 1
                            checksum = checksum + i * 100003 + j
                        end
                    end
                end
            end
        end
    end

    return collisions, checksum
end

return M
