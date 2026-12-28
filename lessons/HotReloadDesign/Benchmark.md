# HotReloadDesign Benchmark Results

## Environment

- **Runtime**: Lua 5.4 (`lua`)
- **Script**: `lessons/HotReloadDesign/benchmark.lua`
- **Workload**: 10,000 entities, `v1 -> v2` mid-simulation hot-reload + 1 simulation step

## Results

| Approach | Reload (ms) | Total (ms) | Reload Heap (KB) | Speedup |
|---|---:|---:|---:|---:|
| Naive (migrate closures) | 10.7900 | 12.6990 | 4,474.80 | 1.00x |
| Optimized (swap stateless system) | 0.0020 | 1.0760 | 0.00 | 11.80x |

Checksum difference: `0.000000000`.

## Analysis

1. **Instance-bound closures (`10.7900 ms` reload, `4,474.80 KB`)**: Binding `entity.update = function(self, dt) ... end` forces a full reconstruction and migration of all 10,000 entity tables and closures on reload, creating heavy GC churn.
2. **Separated state + stateless system (`0.0020 ms` reload, `0.00 KB`)**: Swapping only `world.rules` and `world.system` runs in $O(1)$ time with zero entity allocations, preserves 100% of live state, and finishes reload + step **`11.80x` faster**.
