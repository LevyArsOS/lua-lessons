# Glossary

Shared vocabulary of this project. Lessons, code names, commits and discussions use these terms
exactly; a concept that needs a sentence to explain gets an entry here instead.

| Term | Meaning | Not to be confused with |
|---|---|---|
| Lesson | One topic folder under `lessons/` with examples, a benchmark and a tutorial in English and Brazilian Portuguese | A single tutorial file |
| Tutorial | The explanatory text of a lesson (`Tutorial/en.md`, `Tutorial/pt-br.md`) | The benchmark report (`Benchmark.md`) |
| Benchmark | A Lua script measuring the lesson's scenarios (`os.clock()` and `collectgarbage("count")`); run on demand, never in `scripts/check` | A unit test |
| Array part | Contiguous integer-indexed part (`1..n`) of a Lua table | The hash part of a Lua table |
| Upvalue | Local variable captured from an enclosing lexical scope | A global variable in `_G` |
| Table churn | Rapid allocation and discarding of short-lived Lua tables triggering frequent GC sweeps | Long-lived table growth |
| Scratch table | A reusable pre-allocated table for transient calculations that is never retained across calls | A permanent data model table |
| Object pool | A pre-allocated collection of reusable instances acquired and returned with deterministic state reset | Dynamic per-frame table creation |
| Environment lookup | Resolving a global name via hash-table lookup in `_ENV` (`GETTABUP`) at runtime | Local variable / upvalue register access |
| SoA (Structure of Arrays) | Parallel `1..n` flat arrays (`xs`, `ys`, `vxs`, `vys`) avoiding per-entity subtables | Array of entity tables (`AoS`) |
| String interning | Deduplicating and hashing immutable strings in Lua's global string table upon creation | Mutable string builder buffer (`table.concat`) |
| Metatable chain (`__index`) | Delegating missing table key lookups through one or more prototype tables via `__index` metamethods | Direct field access on a flat table |
| AoS (Array of Structs) | Dense `1..n` array of per-entity tables (`entities[i].x`) | Structure of Arrays (`SoA`) |
| Hash part | Chained scatter-table region (`Node`) of a Lua table for string or sparse keys | The contiguous array part (`1..n`) |
| VM register | Fixed stack slot (`0..249`) holding a `local` variable in a Lua function frame | Environment lookup in `_ENV` |
| Closure allocation (`CLOSURE`) | Heap-allocating a new `LClosure` header and `UpVal` cells each time `function(...) ... end` executes | Calling a pre-allocated stateless `local function` with explicit context arguments |
| Incremental GC step | Running a bounded slice of Lua's tri-color mark-and-sweep collector (`collectgarbage("step", step_kb)`) at frame boundaries instead of letting the collector spike mid-frame | Full stop-the-world `collectgarbage("collect")` |
| Bitmask | Packing multiple boolean entity flags as individual bits inside a single 64-bit integer queried via bitwise `&` / `|` | A per-entity hash table of boolean keys (`{ active = true, ... }`) |
| Binary packing (`string.pack`) | Encoding fixed-width integers and IEEE-754 floats directly into compact binary strings with explicit endianness (`<I4ddI2I2`) and $O(1)$ cursor decoding (`string.unpack`) | Formatting ASCII text with `string.format` and parsing with `string.gmatch` |
| Swap-and-pop | $O(1)$ removal from a dense `1..n` array by moving element `n` into the removed slot and updating its reverse `pos_of[id]` index | Shifting elements with `table.remove(t, i)` ($O(n)$) or leaving tombstones via `t[id] = nil` |
| Module cache (`package.loaded`) | Lua's global registry table mapping loaded module names to their returned module tables so `require()` skips re-executing files | A local upvalue alias of a module function |
| Top-level local caching | Binding `local fn = module.fn` once at file scope so hot loops read a VM upvalue register instead of repeating `require()` and hash-table `GETFIELD` lookups | Calling `require(...).fn()` inside a loop |
| Uniform spatial hash | Pre-allocated 2D cell array indexed by integer keys (`cy * cols + cx + 1`) with pooled bucket tables and active-cell count resets for $O(n)$ broadphase collision detection | Building string keys (`cx .. "," .. cy`) and allocating fresh `{}` buckets per frame |
| Flat FSM | Storing entity state IDs and timers in contiguous integer-indexed arrays stepped by a single loop with zero `coroutine.create` thread allocations | Allocating one `lua_State` coroutine thread per entity |
| Hot-reload state separation | Storing persistent simulation data in a plain state table (`world.state`) separate from stateless system tables swapped in $O(1)$ without reallocating entities | Instance-bound closures or module-local mutable tables cleared on `package.loaded[m] = nil` |
| Weak-key table | A table with metatable `{ __mode = "k" }` whose keys do not keep referenced objects alive across garbage collection cycles | A strong-reference cache `{}` or integer-keyed registry |

