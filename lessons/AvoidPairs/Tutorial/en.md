# Avoiding `pairs()` with Dense Arrays & Swap-and-Pop in Lua

## Table of Contents

- [Introduction](#introduction)
- [What Actually Happens Under the Hood?](#what-actually-happens-under-the-hood)
- [Step-by-Step Code Walkthrough](#step-by-step-code-walkthrough)
  - [The Naive Approach: `pairs()` Over a Sparse Hash Table](#the-naive-approach-pairs-over-a-sparse-hash-table)
  - [The Optimized Approach: Dense `1..n` Array + `pos_of[id]` Swap-and-Pop](#the-optimized-approach-dense-1n-array--pos_ofid-swap-and-pop)
- [Benchmark Results](#benchmark-results)
- [Common Pitfalls & When NOT to Use This](#common-pitfalls--when-not-to-use-this)
- [How to Diagnose `pairs()` Bottlenecks](#how-to-diagnose-pairs-bottlenecks)
- [Summary Comparison](#summary-comparison)

---

## Introduction

Spawning and despawning entities by ID (`entities[id] = entity`, `entities[id] = nil`) is natural in Lua, and iterating them with `for id, e in pairs(entities)` is convenient. However, after entities are deleted, `pairs()` must still walk the hash table's allocated bucket array via `luaH_next`, skipping dead tombstone slots on every frame.

Conversely, `table.remove(list, idx)` on a dense array shifts every trailing element in $O(n)$. Pairing a dense `1..n` array with a `pos_of[id]` reverse index map and **$O(1)$ swap-and-pop removal** gives you fast `for i = 1, n` array iteration with $O(1)$ insertion and deletion.

---

## What Actually Happens Under the Hood?

1. **Hash Tombstones in `pairs()`:** Setting `items[id] = nil` marks the node's value as `nil` without shrinking the hash part. `luaH_next` still visits empty slots until a rehash occurs.
2. **Swap-and-Pop (`items[idx] = items[n]`):** Moving the last live element into the removed slot keeps `items[1..n]` 100% dense, so `for i = 1, n` hits Lua's contiguous array part with zero `next()` calls.

```mermaid
flowchart LR
    subgraph Naive["Naive: pairs() over Sparse Hash"]
        N1["items[id] = nil (50% dead slots)"] --> N2["pairs() calls luaH_next"]
        N2 --> N3["Scans empty hash nodes every frame"]
    end

    subgraph Optimized["Optimized: Dense 1..n + Swap-and-Pop"]
        O1["Remove idx: items[idx] = items[n]"] --> O2["pos_of[moved.id] = idx; items[n] = nil"]
        O2 --> O3["for i = 1, n (contiguous array part)"]
    end
```

---

## Step-by-Step Code Walkthrough

### The Naive Approach: `pairs()` Over a Sparse Hash Table

In [naive.lua](../naive.lua), 10,000 entities are inserted by sparse IDs (`i * 7`), 5,000 are deleted with `store.items[id] = nil`, and 60 frames iterate `for _, e in pairs(items)`.

### The Optimized Approach: Dense `1..n` Array + `pos_of[id]` Swap-and-Pop

In [optimized.lua](../optimized.lua), `remove` swaps element `n` into `idx` only when `idx ~= n`, updates `pos_of[moved.id]`, and decrements `n`:

```lua
if idx ~= n then
    local moved = items[n]
    items[idx] = moved
    store.pos_of[moved.id] = idx
end
items[n] = nil
store.pos_of[id] = nil
store.n = n - 1
```

---

## Benchmark Results

Measured with Lua 5.4 (`lua lessons/AvoidPairs/benchmark.lua`) over 5,000 live entities (after 50% churn from 10,000 spawns) x 60 frames:

| Approach | Time (s) | Speedup | Checksum |
|---|---:|---:|---:|
| Naive (`pairs()` over sparse hash table) | 0.0217 | 1.00x | 18758550.0000 |
| Optimized (dense `1..n` array + swap-and-pop) | **0.0139** | **1.56x** | 18758550.0000 |

---

## Common Pitfalls & When NOT to Use This

- **Swap-and-pop breaks insertion order:** If draw order or UI z-order matters, do not swap-and-pop directly; sort indices or keep an ordered list.
- **Removing while iterating:** If you remove elements during a loop, iterate **backwards** (`for i = n, 1, -1`) so swapping from `n` never skips an unvisited element.
- **Handle `idx == n` carefully:** Always check `if idx ~= n` before updating `pos_of[moved.id]`, otherwise removing the last element would re-insert `pos_of[id]`.

---

## How to Diagnose `pairs()` Bottlenecks

1. **Profile with `LuaJIT -jv` or a sampling profiler:** In LuaJIT, `pairs()` (`TNEXT`) cannot always compile cleanly when hash tables mutate frequently, whereas `for i = 1, n` compiles to tight machine loops.
2. **Audit per-frame loops** for `pairs(` or `ipairs(` over sparse entity registries.

---

## Summary Comparison

| Criterion | `pairs()` over Hash Table | Dense `1..n` + Swap-and-Pop |
|---|---|---|
| Insert / Remove | $O(1)$ / $O(1)$ (leaves dead nodes) | **$O(1)$ / $O(1)$ (always compact)** |
| Frame iteration | `luaH_next` across sparse buckets | **`for i = 1, n` array part** |
| 5k live x 60 frames | 0.0217 s | **0.0139 s (1.56x faster)** |
| Order stability | Non-deterministic | Unordered (swapped on remove) |
