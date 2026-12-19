# Module Caching & Top-Level Locals

## Table of Contents

1. [Overview](#overview)
2. [Why `require()` Inside Hot Loops Hurts](#why-require-inside-hot-loops-hurts)
3. [Module Structure (`math_utils.lua`)](#module-structure-math_utilslua)
4. [Naive Approach: In-Loop `require` & Nested Lookups](#naive-approach-in-loop-require--nested-lookups)
5. [Optimized Approach: Top-Level `local` Caching](#optimized-approach-top-level-local-caching)
6. [Benchmark Results](#benchmark-results)
7. [Common Pitfalls](#common-pitfalls)
8. [Diagnostics & Profiling](#diagnostics--profiling)
9. [Summary](#summary)

---

## Overview

Lua's `require()` caches loaded modules in `package.loaded`, so calling `require("my_module")` a second time does not re-read or re-execute the file. However, calling `require()` or traversing nested module tables (`utils.Vec2.length_sq`) inside a tight per-entity loop still pays hash-table lookup costs on every iteration.

This lesson compares two approaches across 50,000 entities simulated over 20 frames (1,000,000 steps):

- `naive.lua`: Calls `require("lessons.ModuleCaching.math_utils")` and indexes nested fields inside the inner loop.
- `optimized.lua`: Caches the module table and hot functions (`damp`, `clamp`, `length_sq`) as file-scope `local` upvalues once at load time.

---

## Why `require()` Inside Hot Loops Hurts

Every Lua table field access with a string key executes a hash lookup in the table's hash part. Calling `require("lessons.ModuleCaching.math_utils").Vec2.length_sq(...)` inside a loop forces four separate steps per entity:

```mermaid
flowchart LR
    L1["Loop Iteration"] --> R1["require('...math_utils') -> hash lookup in package.loaded"]
    R1 --> F1["utils.Vec2 -> hash lookup in module table"]
    F1 --> F2["Vec2.length_sq -> hash lookup in Vec2 table"]
    L2["Optimized: Top-Level Local"] --> U1["GETUPVAL -> direct VM register call"]
```

By binding `local length_sq = utils.Vec2.length_sq` at the top of the file, the Lua compiler resolves the function pointer once during module initialization and emits a single upvalue read (`GETUPVAL`) inside the hot loop.

---

## Module Structure (`math_utils.lua`)

The shared helper module exposes scalar helpers and a nested `Vec2` namespace:

```lua
local M = {}
M.Vec2 = {}

function M.Vec2.length_sq(x, y)
    return x * x + y * y
end

function M.damp(current, target, factor)
    return current + (target - current) * factor
end

function M.clamp(value, min_val, max_val)
    if value < min_val then return min_val end
    if value > max_val then return max_val end
    return value
end

return M
```

---

## Naive Approach: In-Loop `require` & Nested Lookups

```lua
function M.step(xs, ys, vxs, vys, count, dt)
    local total = 0
    for i = 1, count do
        local utils = require("lessons.ModuleCaching.math_utils")
        local vx = utils.damp(vxs[i], 0, dt)
        local vy = utils.damp(vys[i], -9.81, dt)
        vx = utils.clamp(vx, -50, 50)
        vy = utils.clamp(vy, -50, 50)
        vxs[i] = vx
        vys[i] = vy
        xs[i] = xs[i] + vx * dt
        ys[i] = ys[i] + vy * dt
        total = total + utils.Vec2.length_sq(vx, vy)
    end
    return total
end
```

Why this is slow:

1. **1,000,000 `require()` calls**: Even on a cache hit in `package.loaded`, `require` executes a Lua C-function call, checks `package.loaded[name]`, and returns.
2. **Repeated `GETFIELD` hash lookups**: `utils.damp`, `utils.clamp`, `utils.Vec2`, and `Vec2.length_sq` are re-resolved on every entity step.

---

## Optimized Approach: Top-Level `local` Caching

```lua
local utils = require("lessons.ModuleCaching.math_utils")
local damp = utils.damp
local clamp = utils.clamp
local length_sq = utils.Vec2.length_sq

local M = {}

function M.step(xs, ys, vxs, vys, count, dt)
    local total = 0
    for i = 1, count do
        local vx = damp(vxs[i], 0, dt)
        local vy = damp(vys[i], -9.81, dt)
        vx = clamp(vx, -50, 50)
        vy = clamp(vy, -50, 50)
        vxs[i] = vx
        vys[i] = vy
        xs[i] = xs[i] + vx * dt
        ys[i] = ys[i] + vy * dt
        total = total + length_sq(vx, vy)
    end
    return total
end

return M
```

Why this is faster:

1. **Single load-time `require()`**: `package.loaded` is queried once when the module loads.
2. **Zero table lookups in the loop**: `damp`, `clamp`, and `length_sq` are upvalues stored in VM registers, eliminating all hash-table probing from the inner loop.

---

## Benchmark Results

Measured with Lua 5.4 (`lua lessons/ModuleCaching/benchmark.lua`) over 50,000 entities x 20 frames (1,000,000 steps):

| Approach | Time (s) | Speedup | Checksum |
|---|---:|---:|---:|
| Naive (in-loop `require`) | 0.2434 | 1.00x | 93089693.3242 |
| Optimized (top-level locals) | 0.1500 | 1.62x | 93089693.3242 |

---

## Common Pitfalls

1. **Monkey-patching after load**: Caching `local fn = utils.fn` binds the function reference at load time; if another script replaces `utils.fn` later (e.g. in a test stub), the cached local still points to the original function.
2. **Exceeding local/upvalue limits**: Lua limits functions to 200 locals and 255 upvalues. Cache only hot functions or keep a single `local utils = require(...)` when a module has dozens of helpers.
3. **Circular `require` at top level**: Two modules calling `require` on each other at file scope can fail unless one defers the `require` or breaks the cycle.

---

## Diagnostics & Profiling

- **`luac -l`**: Inspect bytecode to verify `GETTABUP`/`GETFIELD` disappeared inside the hot loop and were replaced by `GETUPVAL`.
- **`os.clock()`**: Measure wall-clock CPU time across 1,000,000+ steps to isolate lookup overhead from allocation noise.
- **`LuaJIT -jv` / `-jdump`**: Under LuaJIT, top-level locals allow the trace compiler to specialize and inline hot helpers cleanly.

---

## Summary

| Pattern | `package.loaded` Lookups | Field Lookups / Step | Time (1M steps) |
|---|---:|---:|---:|
| In-loop `require` + nested access | 1,000,000 | 6 | 0.2434 s |
| Top-level `local` caching | 1 | 0 | 0.1500 s (`1.62x` faster) |
