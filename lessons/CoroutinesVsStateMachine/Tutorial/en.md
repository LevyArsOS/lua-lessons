# Coroutines vs. Flat State Machine

## Table of Contents

1. [Overview](#overview)
2. [Why Per-Entity Coroutines Are Expensive](#why-per-entity-coroutines-are-expensive)
3. [`lua_State` Thread Stack vs. Flat FSM](#lua_state-thread-stack-vs-flat-fsm)
4. [Naive Approach: One Coroutine per Entity](#naive-approach-one-coroutine-per-entity)
5. [Optimized Approach: Flat Table-Driven FSM](#optimized-approach-flat-table-driven-fsm)
6. [Benchmark Results](#benchmark-results)
7. [Pitfalls & When Coroutines ARE Better](#pitfalls--when-coroutines-are-better)
8. [Diagnostics & Profiling](#diagnostics--profiling)
9. [Summary](#summary)

---

## Overview

Lua coroutines (`coroutine.create`, `coroutine.resume`, `coroutine.yield`) make sequential gameplay scripts easy to read. However, allocating one coroutine per enemy, projectile, or NPC turns every entity into its own `lua_State` thread with a dedicated VM stack.

This lesson compares two approaches across 2,000 concurrent entities cycling through `IDLE -> MOVE -> ATTACK -> COOLDOWN` over 120 ticks:

- `naive.lua`: One `coroutine.create` thread per entity resumed every tick.
- `optimized.lua`: Flat arrays (`states`, `timers`, `xs`, `energies`) updated in one loop with zero coroutine allocations.

---

## Why Per-Entity Coroutines Are Expensive

1. **Heap memory per entity**: Each coroutine allocates a `lua_State` thread header, call stack, and upvalue frames (~1+ KB per entity, totaling `2,142.05 KB` for 2,000 entities).
2. **Resume/yield overhead**: Every tick executes `coroutine.resume` and `coroutine.yield` 2,000 times, crossing the C/VM coroutine boundary.
3. **Poor cache locality**: Scattered `lua_State` threads defeat sequential traversal compared to contiguous array tables.

---

## `lua_State` Thread Stack vs. Flat FSM

```mermaid
flowchart LR
    C1["Entity 1: lua_State + VM stack (~1 KB)"] --> R1["coroutine.resume / yield"]
    C2["Entity 2: lua_State + VM stack (~1 KB)"] --> R1
    F["Flat SoA Arrays: states[], timers[], xs[], energies[]"] --> L["Single for i = 1, count loop (0 threads)"]
```

In the flat FSM, each entity's entire execution context is just an integer state ID and a float countdown timer (`states[i]`, `timers[i]`).

---

## Naive Approach: One Coroutine per Entity

```lua
function M.create(count)
    local entities = {}
    for i = 1, count do
        local e = { x = 0, energy = 100, state = IDLE }
        e.co = coroutine.create(behavior)
        entities[i] = e
    end
    return entities
end

function M.step(entities, count, dt, started)
    local resume = coroutine.resume
    for i = 1, count do
        local e = entities[i]
        local ok, err
        if not started then ok, err = resume(e.co, e, dt)
        else ok, err = resume(e.co, dt) end
        if not ok then error(err) end
    end
end
```

---

## Optimized Approach: Flat Table-Driven FSM

```lua
function M.step(fsm, count, dt)
    local states, timers, xs, energies = fsm.states, fsm.timers, fsm.xs, fsm.energies
    for i = 1, count do
        local st = states[i]
        local t = timers[i]
        if st == MOVE then xs[i] = xs[i] + 10 * dt end
        t = t - dt
        if t <= 1e-6 then
            if st == IDLE then states[i] = MOVE; timers[i] = 0.50
            elseif st == MOVE then states[i] = ATTACK; energies[i] = energies[i] - 5; timers[i] = 0.25
            elseif st == ATTACK then states[i] = COOLDOWN; timers[i] = 0.50
            else states[i] = IDLE; timers[i] = 0.25 end
        else
            timers[i] = t
        end
    end
end
```

---

## Benchmark Results

Measured with `lua lessons/CoroutinesVsStateMachine/benchmark.lua` (Lua 5.4, 2,000 entities x 120 ticks):

| Approach | Time (s) | Heap (KB) | Speedup | Memory Reduction |
|---|---:|---:|---:|---:|
| Naive (coroutine/entity) | 0.0351 | 2,142.05 | 1.00x | 1.00x |
| Optimized (flat FSM) | 0.0086 | 128.37 | 4.06x | 16.69x |

---

## Pitfalls & When Coroutines ARE Better

1. **Do NOT replace every coroutine**: For 5 to 20 complex boss phases, cutscenes, or dialogue scripts, coroutines win massively on readability while spending only a few kilobytes of RAM.
2. **Serialization / save games**: Lua coroutines cannot be cleanly serialized to disk mid-stack, whereas a flat FSM (`states[i]`, `timers[i]`) serializes trivially as plain numbers.
3. **Transition-tick drift**: When comparing a coroutine and FSM, make sure entering a new state yields cleanly so both advance one tick per state step.

---

## Diagnostics & Profiling

- **`collectgarbage("count")`**: Compare heap growth immediately after `create(2000)` to isolate thread-stack overhead.
- **`os.clock()`**: Measure total tick loop time over 120+ frames to capture `resume`/`yield` switching cost.

---

## Summary

| Approach | Heap (2,000 entities) | Time (120 ticks) | Serializable? | Best For |
|---|---:|---:|---|---|
| Coroutine per entity | 2,142.05 KB | 0.0351 s | No | 5–20 cutscenes / dialogues |
| Flat FSM | 128.37 KB (`16.69x` less) | 0.0086 s (`4.06x` faster) | Yes | Hundreds/thousands of entities |
