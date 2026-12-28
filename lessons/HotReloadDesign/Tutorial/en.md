# Hot-Reload Design: Separated State & Stateless Logic

## Table of Contents

1. [Overview](#overview)
2. [Why Coupled Lua Objects Break Hot-Reload](#why-coupled-lua-objects-break-hot-reload)
3. [Coupled Instances vs. Separated `State` + `System`](#coupled-instances-vs-separated-state--system)
4. [Naive Approach: Per-Instance Closures & Migration](#naive-approach-per-instance-closures--migration)
5. [Optimized Approach: Persistent State & System Swap](#optimized-approach-persistent-state--system-swap)
6. [Benchmark Results](#benchmark-results)
7. [Common Pitfalls](#common-pitfalls)
8. [Diagnostics & Profiling](#diagnostics--profiling)
9. [Summary](#summary)

---

## Overview

Live hot-reloading is one of Lua's biggest advantages in game development. Yet when entity state lives inside the same table as behavior closures (`entity.update = function(...)`), or when module-level locals store entity lists (`local entities = {}`), clearing `package.loaded[mod]` either wipes live state or leaves old instances running stale functions.

This lesson compares two architectures across 10,000 entities reloaded mid-simulation from `v1` to `v2`:

- `naive.lua`: Per-instance closure tables requiring full rebuild and state migration.
- `optimized.lua`: Persistent SoA `world.state` table paired with hot-swappable stateless `v1_system` / `v2_system` tables.

---

## Why Coupled Lua Objects Break Hot-Reload

1. **Stale closures**: Existing entity tables keep references to the old `v1` function even after `package.loaded` reloads `v2`.
2. **State loss**: Putting `local entities = {}` inside the reloaded module discards all live positions and HP when the module re-executes.
3. **Migration GC spike**: Rebuilding 10,000 tables and closures on reload allocates `4,474.80 KB` and takes `10.7900 ms`.

---

## Coupled Instances vs. Separated `State` + `System`

```mermaid
flowchart LR
    P["package.loaded['enemy_system'] = nil"] --> N["Naive: rebuild 10k entity tables + closures (4.4 MB)"]
    P --> S["Optimized: swap world.system & world.rules (O(1), 0 B)"]
    W["world.state (persistent xs[], vxs[], hps[], energies[], ticks[])"] --> S
```

Keeping `world.state` strictly separate from stateless logic means a reload replaces only two references (`world.rules`, `world.system`) without touching any of the 10,000 entities.

---

## Naive Approach: Per-Instance Closures & Migration

```lua
function M.reload_v2(entities, rules)
    local migrated = {}
    for i = 1, #entities do
        local old = entities[i]
        migrated[i] = {
            hp = old.hp,
            energy = old.energy,
            x = old.x,
            vx = old.vx,
            ticks = old.ticks,
            update = make_v2_update(rules.drag, rules.regen, rules.drain),
        }
    end
    return migrated
end
```

---

## Optimized Approach: Persistent State & System Swap

```lua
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
```

---

## Benchmark Results

Measured with `lua lessons/HotReloadDesign/benchmark.lua` (Lua 5.4, 10,000 entities, `v1 -> v2` reload + 1 step):

| Approach | Reload (ms) | Total (ms) | Reload Heap (KB) | Speedup |
|---|---:|---:|---:|---:|
| Naive (migrate closures) | 10.7900 | 12.6990 | 4,474.80 | 1.00x |
| Optimized (swap system) | 0.0020 | 1.0760 | 0.00 | 11.80x |

---

## Common Pitfalls

1. **Cached top-level local function references**: Remember from `ModuleCaching`: if module A caches `local step = sys.step`, reloading `package.loaded["sys"]` leaves module A calling the old function. Dispatch through the swappable table (`world.system.step`) during development.
2. **Module-level mutable state**: Never store live entity lists in `local entities = {}` inside a reloadable script module.
3. **Schema changes**: When `v2` introduces a brand-new field on `world.state`, add a small lazy default or migration step before running `v2_system`.

---

## Diagnostics & Profiling

- **`bench.assert_zero_alloc`**: Confirms `optimized.swap` allocates `0 KB` in both Lua 5.4 and LuaJIT.
- **State checksum parity**: Verify `naive` and `optimized` match within `1e-6` before and after reload.

---

## Summary

| Architecture | Reload Complexity | Reload Time (10k) | Reload Allocation | State Preserved? |
|---|---:|---:|---:|---|
| Coupled closures + migration | $O(n)$ | 10.7900 ms | 4,474.80 KB | Only via copy |
| Separated `world.state` + swap | $O(1)$ | 0.0020 ms | 0.00 KB | Automatically |
