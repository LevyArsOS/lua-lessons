# CoroutinesVsStateMachine Benchmark Results

## Environment

- **Runtime**: Lua 5.4 (`lua`)
- **Script**: `lessons/CoroutinesVsStateMachine/benchmark.lua`
- **Workload**: 2,000 concurrent entities x 120 ticks (`IDLE -> MOVE -> ATTACK -> COOLDOWN`)

## Results

| Approach | Time (s) | Heap Allocated (KB) | Speedup | Memory Reduction |
|---|---:|---:|---:|---:|
| Naive (coroutine per entity) | 0.0351 | 2,142.05 | 1.00x | 1.00x |
| Optimized (flat FSM) | 0.0086 | 128.37 | 4.06x | 16.69x |

## Analysis

1. **Per-entity coroutine threads (`2,142.05 KB`, `0.0351 s`)**: Each `coroutine.create(behavior)` allocates an independent `lua_State` thread structure with its own call stack and closure state (~1 KB+ per entity in Lua 5.4). Every tick also pays `coroutine.resume` / `coroutine.yield` C-boundary context switching across all 2,000 threads.
2. **Flat table-driven FSM (`128.37 KB`, `0.0086 s`)**: Storing `states`, `timers`, `xs`, and `energies` in flat integer-indexed arrays cuts heap memory by **`16.69x`** and runs **`4.06x` faster** with identical entity states, energy values, and positions.
