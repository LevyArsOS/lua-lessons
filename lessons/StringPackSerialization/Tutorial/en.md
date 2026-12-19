# Binary Serialization with `string.pack` and `string.unpack` in Lua

## Table of Contents

- [Introduction](#introduction)
- [What Actually Happens Under the Hood?](#what-actually-happens-under-the-hood)
- [Step-by-Step Code Walkthrough](#step-by-step-code-walkthrough)
  - [The Naive Approach: `string.format` + `string.gmatch`](#the-naive-approach-stringformat--stringgmatch)
  - [The Optimized Approach: `string.pack` + Cursor `string.unpack`](#the-optimized-approach-stringpack--cursor-stringunpack)
- [Benchmark Results](#benchmark-results)
- [Common Pitfalls & When NOT to Use This](#common-pitfalls--when-not-to-use-this)
- [How to Diagnose Serialization Bottlenecks](#how-to-diagnose-serialization-bottlenecks)
- [Summary Comparison](#summary-comparison)

---

## Introduction

Saving game snapshots or sending entity updates over a network socket often starts with text formatting: `string.format("%d:%.8f:%.8f:%d:%d;", ...)` paired with `string.gmatch` on the receiving end. While human-readable, ASCII serialization bloats packet sizes, rounds floating-point coordinates, and forces the Lua VM to allocate temporary strings and sub-tables for every record.

Lua 5.3+ provides built-in binary packing via `string.pack` and `string.unpack`, turning each entity into a fixed 24-byte binary record with zero regex parsing and exact IEEE-754 float fidelity.

---

## What Actually Happens Under the Hood?

With format `"<I4ddI2I2"`:
- `<`: forces **little-endian** byte order across all CPUs.
- `I4`: 4-byte unsigned integer (`id`).
- `dd`: two 8-byte IEEE-754 doubles (`x`, `y`) copied directly as raw bytes without base-10 conversion.
- `I2I2`: two 2-byte unsigned integers (`hp`, `flags`).

```mermaid
flowchart LR
    subgraph Naive["Naive: Text Format (184,337 B)"]
        N1["string.format ASCII"] --> N2["Variable-length text blob"]
        N2 --> N3["string.gmatch + tonumber() + new tables"]
    end

    subgraph Optimized["Optimized: string.pack (120,000 B)"]
        O1["pack('<I4ddI2I2') -> 24 B"] --> O2["Fixed binary stream"]
        O2 --> O3["unpack(FMT, blob, pos) + slot reuse"]
    end
```

---

## Step-by-Step Code Walkthrough

### The Naive Approach: `string.format` + `string.gmatch`

In [naive.lua](../naive.lua), encoding formats every number into decimal ASCII (`184,337 B` for 5,000 entities) and decoding runs a Lua pattern capture loop allocating a new table per entity.

### The Optimized Approach: `string.pack` + Cursor `string.unpack`

In [optimized.lua](../optimized.lua), `string.pack` encodes 24 bytes per entity (`120,000 B` total), and `string.unpack` advances an integer cursor `pos` in $O(1)$ without slicing substrings:

```lua
local pos = 1
local idx = 0
while pos <= len do
    idx = idx + 1
    local id, x, y, hp, flags, next_pos = unpack(FMT, blob, pos)
    local slot = out[idx]
    if slot == nil then slot = {}; out[idx] = slot end
    slot.id, slot.x, slot.y, slot.hp, slot.flags = id, x, y, hp, flags
    pos = next_pos
end
```

On LuaJIT (Lua 5.1 ABI), `optimized.lua` falls back cleanly to an `ffi` `#pragma pack(push, 1)` struct of the exact same 24-byte layout.

---

## Benchmark Results

Measured with Lua 5.4 (`lua lessons/StringPackSerialization/benchmark.lua`) over 5,000 entity packets:

| Approach | Time (s) | GC Alloc (KB) | Payload (B) | Speedup |
|---|---:|---:|---:|---:|
| Naive (`string.format` + `gmatch`) | 0.0140 | 2,398.19 | 184,337 | 1.00x |
| Optimized (`string.pack` / `unpack`) | **0.0037** | **1,855.57** | **120,000** | **3.79x** |

- **3.79x faster** round-trip encode + decode.
- **34.9% smaller payload** (`120,000 B` vs `184,337 B`) with exact double-precision fidelity.

---

## Common Pitfalls & When NOT to Use This

- **Always specify endianness (`<` or `>`):** Omitting `<` uses native host endianness, breaking cross-platform save files or network packets.
- **Beware of alignment padding (`!n`):** Default `string.pack` uses no padding (`!1`), which matches packed wire buffers. Never add `!8` unintentionally.
- **Validate untrusted network buffers:** Wrap `string.unpack` in `pcall` or verify `#blob % 24 == 0` before decoding external packets so truncated payloads cannot raise runtime errors.

---

## How to Diagnose Serialization Bottlenecks

1. **Measure `#blob` and `os.clock()`** across encode and decode separately to see whether CPU time is spent in `tonumber`/pattern matching or string concatenation.
2. **Track GC delta with `collectgarbage("count")`** during decode to catch per-entity table allocations.

---

## Summary Comparison

| Criterion | `string.format` + `gmatch` | `string.pack` + Cursor `unpack` |
|---|---|---|
| Payload size (5,000 entities) | 184,337 B | **120,000 B (-34.9%)** |
| Round-trip time | 0.0140 s | **0.0037 s (3.79x faster)** |
| Float precision | Rounded to `%.8f` | **Exact IEEE-754 binary** |
| Decode strategy | Regex captures + new tables | **$O(1)$ cursor offset + slot reuse** |
