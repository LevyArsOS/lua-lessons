# ModuleCaching Benchmark Results

## Environment

- **Runtime**: Lua 5.4 (`lua`)
- **Script**: `lessons/ModuleCaching/benchmark.lua`
- **Workload**: 50,000 entities x 20 frames (1,000,000 simulation steps)

## Results

| Approach | Time (s) | Speedup | Checksum |
|---|---:|---:|---:|
| Naive (in-loop `require`) | 0.2434 | 1.00x | 93089693.3242 |
| Optimized (top-level locals) | 0.1500 | 1.62x | 93089693.3242 |

Checksum difference: `0.000000000`.

## Analysis

1. **Repeated `package.loaded` and nested table lookups**: Even though `require("lessons.ModuleCaching.math_utils")` returns the cached module table without re-executing the file, calling `require` inside the inner entity loop performs a string hash lookup in `package.loaded` on every step, followed by `utils.damp`, `utils.clamp`, and `utils.Vec2.length_sq` hash lookups (`GETTABUP` / `GETFIELD`).
2. **Top-level local caching**: Binding `local utils = require(...)` and `local damp = utils.damp`, `local clamp = utils.clamp`, and `local length_sq = utils.Vec2.length_sq` once at module load time places every function reference directly in a Lua VM register (`upvalue`), reducing runtime from `0.2434 s` to `0.1500 s` (`1.62x` faster) with identical numerical output.
