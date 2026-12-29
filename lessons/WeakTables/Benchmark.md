# Weak Tables Benchmark

Comparing a strong-reference metadata cache against a weak-key cache (`__mode = "k"`) after 20,000 transient entity tables go out of scope and a full garbage collection cycle runs.

## Environment

- **Runtime**: Lua 5.4 (local run via `lua lessons/WeakTables/benchmark.lua`)
- **Command**: `lua lessons/WeakTables/benchmark.lua`
- **Workload**: 20,000 transient entity tables inserted into the cache, dropped out of scope, followed by `collectgarbage("collect")`.

## Results

| Approach | Retained KB | Entries Left | GC (ms) |
|---|---:|---:|---:|
| Naive (strong cache) | 4830.50 | 20000 | 6.07 |
| Optimized (`__mode = "k"`) | 767.94 | 0 | 5.99 |

## Analysis

- **Memory leak eliminated**: The strong cache retains all `20000` dead entity keys and their metadata tables (`4830.50 KB`). With `__mode = "k"`, the collector removes every unreachable key-value pair automatically (`0` entries left), cutting retained memory by `84.1%` (`6.29x` lower baseline).
- **Zero GC pause penalty**: Full collection time is effectively identical (`6.07 ms` vs `5.99 ms`).
- **Residual baseline**: The remaining `767.94 KB` in the optimized run comes from Lua's internal hash-table bucket array capacity reserved during the 20,000-entry peak. Reusing or re-creating the cache periodically releases even the backing hash array if peak sizes vary wildly.
