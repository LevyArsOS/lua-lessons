# AvoidPairs Benchmark

## Environment
- Runtime: Lua 5.4 (`lua lessons/AvoidPairs/benchmark.lua`)
- Workload: 10,000 spawns, 5,000 removals (50% churn), and 60 update frames (300,000 live entity updates)

## Results

| Approach | Time (s) | Speedup | Checksum |
|---|---:|---:|---:|
| Naive (`pairs()` over sparse hash table) | 0.0217 | 1.00x | 18758550.0000 |
| Optimized (dense `1..n` array + swap-and-pop) | **0.0139** | **1.56x** | 18758550.0000 |

## Key Takeaways
- Deleting 50% of keys from a sparse ID-keyed hash table leaves dead hash nodes behind and forces `pairs()` (`luaH_next`) to scan empty slots on every frame.
- Maintaining a dense `1..n` array with a `pos_of[id]` reverse map and $O(1)$ swap-and-pop removal keeps `for i = 1, n` sequential, deterministic in memory, and **1.56x faster** (`0.0139 s` vs `0.0217 s`).
