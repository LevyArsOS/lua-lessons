# SpatialHash Benchmark Results

## Environment

- **Runtime**: Lua 5.4 (`lua`)
- **Script**: `lessons/SpatialHash/benchmark.lua`
- **Workload**: 5,000 moving circles (`1000x1000` arena, `50x50` grid with `cell_size = 20`)

## Results

| Approach | Time (s) | Speedup | Pairs | GC Delta (KB) |
|---|---:|---:|---:|---:|
| Naive ($O(n^2)$ brute force) | 0.3963 | 1.00x | 6,750 | N/A |
| Optimized (pre-allocated grid) | 0.0054 | 73.91x | 6,750 | 1.25 |

Checksum difference: `0`.

## Analysis

1. **Quadratic pair checks (`0.3963 s`)**: Checking all $\frac{5000 \times 4999}{2} = 12,497,500$ pairs in Lua nested loops consumes ~400 ms per frame — over 24x a 16.6 ms 60 FPS frame budget.
2. **Pre-allocated integer-keyed grid (`0.0054 s`, `73.91x` faster)**: Using integer cell keys (`cy * cols + cx + 1`), pre-allocated `buckets[cell]` tables, and resetting `counts[cell] = 0` only for previously active cells cuts runtime by `73.91x` with exact pair parity (`6,750` pairs, checksum diff `0`).
