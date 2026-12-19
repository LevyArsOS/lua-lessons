# Spatial Hash & Pre-Allocated Uniform Grid

## Table of Contents

1. [Overview](#overview)
2. [Why $O(n^2)$ Loops & String Keys Stall Lua](#why-on2-loops--string-keys-stall-lua)
3. [$3 \times 3$ Cell Query & Bucket Reuse](#3-x-3-cell-query--bucket-reuse)
4. [Naive Approach: $O(n^2)$ All-Pairs](#naive-approach-on2-all-pairs)
5. [Optimized Approach: Pre-Allocated Grid](#optimized-approach-pre-allocated-grid)
6. [Benchmark Results](#benchmark-results)
7. [Common Pitfalls](#common-pitfalls)
8. [Diagnostics & Profiling](#diagnostics--profiling)
9. [Summary](#summary)

---

## Overview

Checking every pair of $N = 5,000$ moving circles requires $12,497,500$ distance checks per frame. Meanwhile, naive Lua spatial hashes often build string keys (`cx .. "," .. cy`) and allocate fresh `{}` bucket tables every frame, triggering heavy GC sweeps.

This lesson compares:

- `naive.lua`: $O(n^2)$ nested loops over flat `xs`, `ys`, `rs` arrays.
- `optimized.lua`: Pre-allocated 2D grid indexed by integer keys (`cy * cols + cx + 1`), resetting `counts[cell] = 0` only for active cells.

---

## Why $O(n^2)$ Loops & String Keys Stall Lua

1. **Quadratic growth**: 5,000 entities produce 12.5M iterations per frame (`0.3963 s` on Lua 5.4).
2. **String interning churn**: Formatting `cx .. "," .. cy` allocates and interns thousands of short-lived strings every frame.
3. **Bucket table churn**: Creating `grid[key] = {}` every frame forces the Lua garbage collector to sweep thousands of dead hash tables.

---

## $3 \times 3$ Cell Query & Bucket Reuse

```mermaid
flowchart LR
    A["Reset counts[active[k]] = 0"] --> B["Insert body i into cell = cy * cols + cx + 1"]
    B --> C["Query 3x3 neighbor cells (cx-1..cx+1, cy-1..cy+1)"]
    C --> D["Test pair only when j > i (zero duplicate checks)"]
```

Because `buckets[cell]` tables are created once in `new_grid(cols, rows, cell_size)` and never discarded, `optimized.step` reuses existing array slots (`buckets[cell][cnt] = i`) and tracks `active` cells so empty cells are never touched during reset.

---

## Naive Approach: $O(n^2)$ All-Pairs

```lua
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
```

---

## Optimized Approach: Pre-Allocated Grid

```lua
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
```

Key optimizations:

- **Integer cell index**: `cy * cols + cx + 1` hits the contiguous array part of `buckets` and `counts`.
- **Active-cell dirty reset**: Only cells populated on the previous frame are reset to `0`.
- **`j > i` filter**: Ensures every colliding pair is counted once without a visited set.

---

## Benchmark Results

Measured with `lua lessons/SpatialHash/benchmark.lua` (Lua 5.4, 5,000 bodies):

| Approach | Time (s) | Speedup | Pairs | GC Delta (KB) |
|---|---:|---:|---:|---:|
| Naive ($O(n^2)$ brute force) | 0.3963 | 1.00x | 6,750 | N/A |
| Optimized (pre-allocated grid) | 0.0054 | 73.91x | 6,750 | 1.25 |

---

## Common Pitfalls

1. **`cell_size < 2 * max_radius`**: Causes missed collisions across cell borders because a $3 \times 3$ search only covers one neighbor ring.
2. **String keys `cx .. "," .. cy`**: Allocates strings on every insert and query, triggering GC spikes.
3. **Pathological clustering**: If all 5,000 bodies stack in a single cell, that bucket falls back to $O(n^2)$ pairwise tests.

---

## Diagnostics & Profiling

- **`collectgarbage("count")`**: Warm up the grid and JIT traces, then verify steady-state `step()` allocates ~`0 KB`.
- **`os.clock()`**: Compare brute force vs grid time as `COUNT` scales (`1,000` -> `5,000`).

---

## Summary

| Pattern | Cell Key | Bucket Allocation | Time (5,000 bodies) |
|---|---|---|---|
| Nested $O(n^2)$ loops | None | 0 KB | 0.3963 s |
| Pre-allocated uniform grid | Integer `1..cols*rows` | 0 KB steady-state | 0.0054 s (`73.91x` faster) |
