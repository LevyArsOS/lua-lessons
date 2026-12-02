# IntegerVsFloat Benchmark

## Environment
- Runtime: Lua 5.4 (`lua lessons/IntegerVsFloat/benchmark.lua`)
- Workload: 50,000 entities x 20 simulation ticks on a `64`-column tile grid

## Results

| Approach | Time (s) | Setup Memory (KB) | Speedup | Total |
|---|---:|---:|---:|---:|
| Naive (`math.floor(a/b)` + flag tables) | 0.0802 | 13,524.05 | 1.00x | 9539124 |
| Optimized (native `//` + integer bitmask) | **0.0446** | **2,048.26** | **1.80x** | 9539124 |

## Key Takeaways
- Replacing per-entity boolean flag tables (`{ active = ..., moving = ..., shielded = ..., frozen = ... }`) with a single integer bitmask eliminates 50,000 sub-tables, saving **11,475.80 KB** (`84.9%` less setup memory).
- Using Lua 5.3+ native integer floor division (`//`) and bitwise operators (`&`, `|`) preserves the `"integer"` `TValue` subtype and runs **1.80x faster** (`0.0446 s` vs `0.0802 s`).
