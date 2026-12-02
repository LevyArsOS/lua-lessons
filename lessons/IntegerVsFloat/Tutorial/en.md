# Integer vs. Float Arithmetic & Bitmasks in Lua 5.3+

## Table of Contents

- [Introduction](#introduction)
- [What Actually Happens Under the Hood?](#what-actually-happens-under-the-hood)
- [Step-by-Step Code Walkthrough](#step-by-step-code-walkthrough)
  - [The Naive Approach: `math.floor(a / b)` + Flag Sub-Tables](#the-naive-approach-mathfloora--b--flag-sub-tables)
  - [The Optimized Approach: Native `//` + Integer Bitmasks](#the-optimized-approach-native---integer-bitmasks)
- [Benchmark Results](#benchmark-results)
- [Common Pitfalls & When NOT to Use This](#common-pitfalls--when-not-to-use-this)
- [How to Diagnose Float Promotion & Flag Churn](#how-to-diagnose-float-promotion--flag-churn)
- [Summary Comparison](#summary-comparison)

---

## Introduction

In Lua 5.1 and 5.2, every number was an IEEE-754 double-precision float, so calculating a 2D tile coordinate required `math.floor(cell / grid_w)` and entity flags were commonly stored as `{ active = true, moving = false, frozen = false }`.

Lua 5.3+ introduced two distinct `TValue` numeric subtypes—64-bit signed `integer` and 64-bit `float`—alongside native integer floor division (`//`) and bitwise operators (`&`, `|`, `~`, `<<`, `>>`). Using `//` and integer bitmasks eliminates 50,000 flag sub-tables and keeps arithmetic in integer registers.

---

## What Actually Happens Under the Hood?

1. **Numeric Subtype Promotion:** Dividing two integers with `/` (`10 / 3`) promotes both operands to `float` (`math.type == "float"`), and calling `math.floor()` invokes a C function. Using `//` (`10 // 3`) executes the `IDIV` opcode directly on 64-bit integers (`math.type == "integer"`).
2. **Bitmask Packing vs. Hash Sub-Tables:** A single integer bitmask stores up to 64 boolean flags in 8 bytes inside a flat array, whereas a boolean flag sub-table allocates a `Table` header plus hash `Node` entries for every entity.

```mermaid
flowchart LR
    subgraph Naive["Naive: Float / + Flag Tables (13,524 KB)"]
        N1["50,000 entity flag sub-tables"] --> N2["Hash lookup: f.active and f.moving"]
        N2 --> N3["Float division / + C math.floor()"]
    end

    subgraph Optimized["Optimized: Native // + Bitmask (2,048 KB)"]
        O1["Flat masks[i] integer array"] --> O2["Bitwise (m & check_mask) == req_mask"]
        O2 --> O3["Native IDIV: c // grid_w (integer)"]
    end
```

---

## Step-by-Step Code Walkthrough

### The Naive Approach: `math.floor(a / b)` + Flag Sub-Tables

In [naive.lua](../naive.lua), every entity owns a nested `flags` hash table, and the hot loop performs three table lookups plus `math.floor(e.cell / grid_w)`:

```lua
if f.active and f.moving and not f.frozen then
    local row = math.floor(e.cell / grid_w)
    local col = e.cell % grid_w
    total = total + row + col
end
```

### The Optimized Approach: Native `//` + Integer Bitmasks

In [optimized.lua](../optimized.lua), all 4 flags are packed into a single integer (`FLAG_ACTIVE = 1`, `FLAG_MOVING = 2`, `FLAG_SHIELDED = 4`, `FLAG_FROZEN = 8`), and Lua 5.3+ executes native `IDIV` and `BAND`:

```lua
if (m & check_mask) == req_mask then
    local c = cells[i]
    local row = c // grid_w
    local col = c % grid_w
    total = total + row + col
end
```

To keep full parse-time compatibility with LuaJIT (which uses Lua 5.1 syntax), the `//` and `&` kernel is compiled via `load()` when `math.type ~= nil`, falling back cleanly to `require("bit")` on LuaJIT.

---

## Benchmark Results

Measured with Lua 5.4 (`lua lessons/IntegerVsFloat/benchmark.lua`) over 50,000 entities x 20 frames:

| Approach | Time (s) | Setup Memory (KB) | Speedup | Total |
|---|---:|---:|---:|---:|
| Naive (`math.floor(a/b)` + flag tables) | 0.0802 | 13,524.05 | 1.00x | 9539124 |
| Optimized (native `//` + integer bitmask) | **0.0446** | **2,048.26** | **1.80x** | 9539124 |

- **84.9% less memory** (`11,475.80 KB` saved by eliminating 50,000 flag sub-tables).
- **1.80x faster** frame loop execution.

---

## Common Pitfalls & When NOT to Use This

- **Accidental float promotion:** Adding `0.0` or using `/` instead of `//` silently converts an integer to `"float"`; bitwise operators (`&`, `|`) will then throw `"number has no integer representation"` if the float has a fractional part.
- **64-bit signed integer wraparound:** Lua 5.3+ integers wrap silently on overflow (`math.maxinteger + 1 == math.mininteger`) instead of promoting to float.
- **LuaJIT syntax:** `//` and `&` do not parse in LuaJIT (`Lua 5.1` parser). Always use `bit.band` or `load()` guards if targeting both Lua 5.4 and LuaJIT.

---

## How to Diagnose Float Promotion & Flag Churn

1. **Check `math.type(val)`** in unit tests on coordinates, IDs, and bitmasks to catch unintended `"float"` conversions.
2. **Measure `collectgarbage("count")` before and after entity creation** to spot hidden per-entity sub-table allocations.

---

## Summary Comparison

| Criterion | `math.floor(a/b)` + Flag Tables | Native `//` + Bitmask |
|---|---|---|
| Setup memory (50,000 entities) | 13,524.05 KB | **2,048.26 KB (-84.9%)** |
| Simulation time (20 frames) | 0.0802 s | **0.0446 s (1.80x faster)** |
| `math.type` result | `"float"` from `/` | **`"integer"` preserved** |
| Flag query cost | Multiple hash lookups | **Single bitwise `BAND`** |
