# StringPackSerialization Benchmark

## Environment
- Runtime: Lua 5.4 (`lua lessons/StringPackSerialization/benchmark.lua`)
- Workload: 5,000 entity packets `(id, x, y, hp, flags)` round-trip encode + decode

## Results

| Approach | Time (s) | GC Alloc (KB) | Payload (B) | Speedup |
|---|---:|---:|---:|---:|
| Naive (`string.format` + `gmatch`) | 0.0140 | 2,398.19 | 184,337 | 1.00x |
| Optimized (`string.pack` / `unpack`) | **0.0037** | **1,855.57** | **120,000** | **3.79x** |

## Key Takeaways
- `string.pack("<I4ddI2I2", ...)` packs each entity into an exact 24-byte binary record (`120,000 B` total vs `184,337 B` ASCII text, a **34.9% payload reduction**).
- Cursor-based `string.unpack(FMT, blob, pos)` decodes in-place without regex pattern matching or substring slicing, running **3.79x faster** (`0.0037 s` vs `0.0140 s`) while reusing output slot tables.
