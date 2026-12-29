# Weak Tables (`__mode = "k"`)

> Prevent silent memory leaks in caches and entity registries by letting Lua's garbage collector reclaim entries whose keys are no longer referenced elsewhere.

## Table of Contents

- [Why Strong Caches Leak Memory](#why-strong-caches-leak-memory)
- [How Weak Tables Work](#how-weak-tables-work)
- [Naive vs Optimized](#naive-vs-optimized)
- [Code Walkthrough](#code-walkthrough)
- [Common Pitfalls](#common-pitfalls)
- [Diagnostics & Verification](#diagnostics--verification)
- [Benchmark Summary](#benchmark-summary)
- [Key Takeaways](#key-takeaways)

## Why Strong Caches Leak Memory

In game loops and tools, it is common to attach derived metadata (bounding radii, debug labels, UI handles, cached math) to entity tables without modifying the entity itself. A side-table cache `cache[entity] = meta` is clean and decoupled, but by default every table reference in Lua is **strong**.

Even after the simulation destroys an entity and removes it from the active world list, the cache table still holds a strong key reference to that entity. The garbage collector sees the entity as reachable and keeps both the entity table and its metadata alive forever.

```mermaid
flowchart LR
    subgraph Strong["Strong Cache (Memory Leak)"]
        direction LR
        S1["cache table"] -- "strong key" --> S2["dead entity"]
        S2 -. "kept alive" .-> S3["metadata"]
    end
    subgraph Weak["Weak-Key Cache (__mode = 'k')"]
        direction LR
        W1["cache table"] -. "weak key" .-> W2["dead entity (GC eligible)"]
        W2 -- "reclaimed" --> W3["entry dropped"]
    end
```

## How Weak Tables Work

A table's metatable can declare a `__mode` string field:

| `__mode` | Behavior | Typical Use Case |
|---|---|---|
| `"k"` | Weak keys, strong values | Side-table metadata caches keyed by entity/object |
| `"v"` | Strong keys, weak values | Asset/texture caches keyed by string path |
| `"kv"` | Both keys and values are weak | Ephemeral bi-directional registries |

When `__mode = "k"` is set, the collector ignores references stored in the cache's **keys** during mark traversal. If nothing else in the program references an entity table, the entire `(entity, metadata)` entry is automatically evicted during collection.

## Naive vs Optimized

- **Naive (`naive.lua`)**: Returns a plain `{}` table as the cache. Transient entities accumulate indefinitely until the process runs out of memory.
- **Optimized (`optimized.lua`)**: Returns `setmetatable({}, WEAK_KEYS_MT)` where `WEAK_KEYS_MT = { __mode = "k" }` is shared across all cache instances so creating a new cache allocates no extra metatable.

## Code Walkthrough

In `lessons/WeakTables/naive.lua`:

```lua
function M.new_cache()
    return {}
end

function M.get_or_compute(cache, entity)
    local meta = cache[entity]
    if not meta then
        local r = entity.radius
        meta = { area = math.pi * r * r, diag = r * 2 }
        cache[entity] = meta
    end
    return meta
end
```

In `lessons/WeakTables/optimized.lua`:

```lua
local WEAK_KEYS_MT = { __mode = "k" }

function M.new_cache()
    return setmetatable({}, WEAK_KEYS_MT)
end
```

One shared metatable keeps the implementation minimal and avoids per-cache metatable churn. Note that `get_or_compute` and `count_entries` remain identical between both versions.

## Common Pitfalls

1. **Value references the key**: In Lua 5.4, if the value stored inside a weak-key table holds a strong reference back to its own key (for example, `cache[entity] = { owner = entity }`), both survive collection unless ephemeron handling breaks the cycle. Keep metadata tables focused on derived data only.
2. **Primitive keys are never weak**: Strings, numbers, and booleans are not collected in the same way as tables, functions, or userdata—a numeric ID key `cache[entity.id]` will **not** be evicted by `__mode = "k"`. Use the entity table itself as the key.
3. **Iterating while expecting deterministic order**: Weak entries may vanish on any GC step. Never assume a key that existed on the previous frame is still present without holding a strong reference or guarding against `nil`.
4. **Retained bucket capacity**: Clearing dead entries frees the keys and values, but Lua's hash array keeps its allocated slot count until a table resize/rehash or recreation.
5. **Cross-reference leaks in tests**: If a separate strong table holds the same test object, the weak table cannot collect it.

## Diagnostics & Verification

- Verify eviction in unit tests by keeping an `active` subset and dropping a transient subset inside a `do ... end` block, followed by `collectgarbage("collect")`.
- Confirm both `naive` and `optimized` return identical metadata for live entities.
- Run the suite under both Lua 5.4 and LuaJIT:

```bash
LUA_BIN=lua ./scripts/check
LUA_BIN=luajit ./scripts/check
lua lessons/WeakTables/benchmark.lua
```

## Benchmark Summary

Results from `lua lessons/WeakTables/benchmark.lua` (20,000 transient entities dropped):

| Approach | Retained KB | Entries Left | GC (ms) |
|---|---:|---:|---:|
| Naive (strong cache) | 4830.50 | 20000 | 6.07 |
| Optimized (`__mode = "k"`) | 767.94 | 0 | 5.99 |

- **84.1% less retained memory** (`6.29x` reduction) after a single GC cycle.
- **0 leaked entries** versus 20,000 retained entries in the strong cache.

## Key Takeaways

- Use `__mode = "k"` whenever you attach derived metadata to short-lived object or table keys.
- Share a single module-level metatable (`local WEAK_KEYS_MT = { __mode = "k" }`) instead of allocating a new metatable per cache.
- Never key a weak cache by plain integers or strings if you expect automatic eviction.
