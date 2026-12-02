-- Optimized: uses Lua 5.3+ native integer division (//) and bitwise (&) operators via load(),
-- falling back cleanly to bit.band + floor division on LuaJIT / Lua 5.1.

local M = {}

M.FLAG_ACTIVE = 1
M.FLAG_MOVING = 2
M.FLAG_SHIELDED = 4
M.FLAG_FROZEN = 8

local HAS_NATIVE_INT = (math.type ~= nil)

local function build_lua53_runner()
    local src = [[
        return function(cells, masks, count, frames, grid_w, req_mask, forbid_mask)
            local total = 0
            local check_mask = req_mask | forbid_mask
            for _ = 1, frames do
                for i = 1, count do
                    local m = masks[i]
                    if (m & check_mask) == req_mask then
                        local c = cells[i]
                        local row = c // grid_w
                        local col = c % grid_w
                        total = total + row + col
                        cells[i] = (c + 1) % 4096
                    end
                end
            end
            return total
        end
    ]]
    return assert(load(src))()
end

local function build_luajit_runner()
    local bit = require("bit")
    local band = bit.band
    local bor = bit.bor
    return function(cells, masks, count, frames, grid_w, req_mask, forbid_mask)
        local total = 0
        local check_mask = bor(req_mask, forbid_mask)
        for _ = 1, frames do
            for i = 1, count do
                local m = masks[i]
                if band(m, check_mask) == req_mask then
                    local c = cells[i]
                    local col = c % grid_w
                    local row = (c - col) / grid_w
                    total = total + row + col
                    cells[i] = (c + 1) % 4096
                end
            end
        end
        return total
    end
end

local run_kernel = HAS_NATIVE_INT and build_lua53_runner() or build_luajit_runner()

function M.create_entities(count)
    local cells = {}
    local masks = {}
    for i = 1, count do
        cells[i] = (i * 13) % 4096
        local mask = 0
        if i % 2 == 0 then mask = mask + M.FLAG_ACTIVE end
        if i % 3 == 0 then mask = mask + M.FLAG_MOVING end
        if i % 5 == 0 then mask = mask + M.FLAG_SHIELDED end
        if i % 11 == 0 then mask = mask + M.FLAG_FROZEN end
        masks[i] = mask
    end
    return { cells = cells, masks = masks, count = count }
end

function M.simulate(data, frames, grid_w)
    if data.count == 0 or frames <= 0 or grid_w <= 0 then
        return 0
    end
    local req_mask = M.FLAG_ACTIVE + M.FLAG_MOVING
    return run_kernel(data.cells, data.masks, data.count, frames, grid_w, req_mask, M.FLAG_FROZEN)
end

return M
