# Evitando `pairs()` com Arrays Densos e Swap-and-Pop em Lua

## Índice

- [Introdução](#introdução)
- [O Que Realmente Acontece por Baixo dos Panos?](#o-que-realmente-acontece-por-baixo-dos-panos)
- [Passo a Passo do Código](#passo-a-passo-do-código)
  - [Abordagem Ingênua: `pairs()` em Tabela Hash Esparsa](#abordagem-ingênua-pairs-em-tabela-hash-esparsa)
  - [Abordagem Otimizada: Array Denso `1..n` + `pos_of[id]` Swap-and-Pop](#abordagem-otimizada-array-denso-1n--pos_ofid-swap-and-pop)
- [Resultados do Benchmark](#resultados-do-benchmark)
- [Armadilhas Comuns e Quando NÃO Usar](#armadilhas-comuns-e-quando-não-usar)
- [Como Diagnosticar Gargalos de `pairs()`](#como-diagnosticar-gargalos-de-pairs)
- [Tabela Resumo Comparativa](#tabela-resumo-comparativa)

---

## Introdução

Criar e remover entidades por ID (`entities[id] = entity`, `entities[id] = nil`) é natural em Lua, e iterar com `for id, e in pairs(entities)` é prático. Porém, após remoções, `pairs()` continua percorrendo os buckets alocados da tabela hash via `luaH_next`, passando por slots mortos a cada frame.

Por outro lado, `table.remove(list, idx)` em um array denso desloca todos os elementos seguintes em $O(n)$. Combinar um array denso `1..n` com um mapa reverso `pos_of[id]` e **remoção swap-and-pop em $O(1)$** garante iteração sequencial `for i = 1, n` rápida com inserção e remoção em $O(1)$.

---

## O Que Realmente Acontece por Baixo dos Panos?

1. **Tombstones no Hash em `pairs()`:** Fazer `items[id] = nil` marca o valor como `nil` sem encolher a parte hash. `luaH_next` visita slots vazios até haver rehash.
2. **Swap-and-Pop (`items[idx] = items[n]`):** Mover o último elemento vivo para a vaga removida mantém `items[1..n]` 100% denso, permitindo que `for i = 1, n` acesse apenas a parte array contígua.

```mermaid
flowchart LR
    subgraph Naive["Ingênuo: pairs() em Hash Esparso"]
        N1["items[id] = nil (50% slots mortos)"] --> N2["pairs() chama luaH_next"]
        N2 --> N3["Varre nós hash vazios todo frame"]
    end

    subgraph Optimized["Otimizado: Denso 1..n + Swap-and-Pop"]
        O1["Remove idx: items[idx] = items[n]"] --> O2["pos_of[moved.id] = idx; items[n] = nil"]
        O2 --> O3["for i = 1, n (parte array contígua)"]
    end
```

---

## Passo a Passo do Código

### Abordagem Ingênua: `pairs()` em Tabela Hash Esparsa

Em [naive.lua](../naive.lua), 10.000 entidades são inseridas com IDs esparsos (`i * 7`), 5.000 são removidas com `store.items[id] = nil`, e 60 frames iteram `for _, e in pairs(items)`.

### Abordagem Otimizada: Array Denso `1..n` + `pos_of[id]` Swap-and-Pop

Em [optimized.lua](../optimized.lua), `remove` move o elemento `n` para `idx` apenas quando `idx ~= n`, atualiza `pos_of[moved.id]` e decrementa `n`:

```lua
if idx ~= n then
    local moved = items[n]
    items[idx] = moved
    store.pos_of[moved.id] = idx
end
items[n] = nil
store.pos_of[id] = nil
store.n = n - 1
```

---

## Resultados do Benchmark

Medido em Lua 5.4 (`lua lessons/AvoidPairs/benchmark.lua`) com 5.000 entidades vivas (após 50% de remoções de 10.000 spawns) x 60 frames:

| Abordagem | Tempo (s) | Speedup | Checksum |
|---|---:|---:|---:|
| Ingênuo (`pairs()` em tabela hash) | 0.0217 | 1.00x | 18758550.0000 |
| Otimizado (array denso `1..n` + swap-and-pop) | **0.0139** | **1.56x** | 18758550.0000 |

---

## Armadilhas Comuns e Quando NÃO Usar

- **Swap-and-pop quebra a ordem de inserção:** Se a ordem de desenho ou z-order importar, não faça swap-and-pop diretamente.
- **Remover durante a iteração:** Ao remover elementos dentro do loop, itere **de trás para frente** (`for i = n, 1, -1`) para não pular o elemento recém-movido de `n`.
- **Trate `idx == n` corretamente:** Sempre cheque `if idx ~= n` antes de atualizar `pos_of[moved.id]`, senão remover o último elemento reinseriria `pos_of[id]`.

---

## Como Diagnosticar Gargalos de `pairs()`

1. **Faça profiling com `LuaJIT -jv`:** Em LuaJIT, `pairs()` (`TNEXT`) sofre em tabelas mutáveis, enquanto `for i = 1, n` compila para loops nativos enxutos.
2. **Audite loops de frame** procurando `pairs(` ou `ipairs(` sobre registros esparsos de entidades.

---

## Tabela Resumo Comparativa

| Critério | `pairs()` em Tabela Hash | Denso `1..n` + Swap-and-Pop |
|---|---|---|
| Inserção / Remoção | $O(1)$ / $O(1)$ (deixa nós mortos) | **$O(1)$ / $O(1)$ (sempre compacto)** |
| Iteração de frame | `luaH_next` em buckets esparsos | **`for i = 1, n` na parte array** |
| 5k vivas x 60 frames | 0.0217 s | **0.0139 s (1.56x mais rápido)** |
| Ordem garantida | Não determinística | Não ordenada (troca ao remover) |
