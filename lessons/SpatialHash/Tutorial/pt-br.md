# Spatial Hash & Grade Uniforme Pré-Alocada

## Índice

1. [Visão Geral](#visão-geral)
2. [Por que Loops $O(n^2)$ e Chaves String Travam Lua](#por-que-loops-on2-e-chaves-string-travam-lua)
3. [Busca $3 \times 3$ e Reúso de Buckets](#busca-3-x-3-e-reúso-de-buckets)
4. [Abordagem Ingênua: Força Bruta $O(n^2)$](#abordagem-ingênua-força-bruta-on2)
5. [Abordagem Otimizada: Grade Pré-Alocada](#abordagem-otimizada-grade-pré-alocada)
6. [Resultados do Benchmark](#resultados-do-benchmark)
7. [Armadilhas Comuns](#armadilhas-comuns)
8. [Diagnóstico e Profiling](#diagnóstico-e-profiling)
9. [Resumo](#resumo)

---

## Visão Geral

Testar todos os pares de $N = 5.000$ círculos em movimento exige $12.497.500$ checagens por frame. Por outro lado, hashes espaciais ingênuos em Lua costumam montar chaves string (`cx .. "," .. cy`) e alocar novas tabelas `{}` por frame, disparando coletas de lixo frequentes.

Esta lição compara:

- `naive.lua`: Loops aninhados $O(n^2)$ sobre arrays planos `xs`, `ys`, `rs`.
- `optimized.lua`: Grade 2D pré-alocada indexada por inteiros (`cy * cols + cx + 1`), zerando `counts[cell] = 0` apenas para células ativas.

---

## Por que Loops $O(n^2)$ e Chaves String Travam Lua

1. **Crescimento quadrático**: 5.000 entidades geram 12,5 milhões de iterações por frame (`0,3963 s` no Lua 5.4).
2. **Churn de interning de strings**: Formatar `cx .. "," .. cy` cria e faz hash de milhares de strings curtas a cada frame.
3. **Churn de tabelas bucket**: Criar `grid[key] = {}` todo frame força o coletor de lixo a varrer milhares de tabelas mortas.

---

## Busca $3 \times 3$ e Reúso de Buckets

```mermaid
flowchart LR
    A["Zera counts[active[k]] = 0"] --> B["Insere corpo i em cell = cy * cols + cx + 1"]
    B --> C["Consulta 3x3 células vizinhas (cx-1..cx+1, cy-1..cy+1)"]
    C --> D["Testa par apenas se j > i (zero duplicatas)"]
```

Como as tabelas `buckets[cell]` são criadas uma única vez em `new_grid(cols, rows, cell_size)` e nunca descartadas, `optimized.step` reutiliza os slots de array (`buckets[cell][cnt] = i`) e rastreia apenas as células `active`.

---

## Abordagem Ingênua: Força Bruta $O(n^2)$

```lua
function M.step(xs, ys, rs, count)
    local collisions = 0
    local checksum = 0
    for i = 1, count - 1 do
        local xi, yi, ri = xs[i], ys[i], rs[i]
        for j = i + 1, count do
            local dx = xs[j] - xi
            local dy = ys[j] - yi
            local rsum = ri + rs[j]
            if dx * dx + dy * dy <= rsum * rsum then
                collisions = collisions + 1
                checksum = checksum + i * 100003 + j
            end
        end
    end
    return collisions, checksum
end
```

---

## Abordagem Otimizada: Grade Pré-Alocada

```lua
for k = 1, grid.active_count do
    counts[active[k]] = 0
end
local active_count = 0

for i = 1, count do
    local cx = clamp(floor(xs[i] * inv), cols)
    local cy = clamp(floor(ys[i] * inv), rows)
    local cell = cy * cols + cx + 1
    local cnt = counts[cell]
    if cnt == 0 then
        active_count = active_count + 1
        active[active_count] = cell
    end
    cnt = cnt + 1
    counts[cell] = cnt
    buckets[cell][cnt] = i
end
grid.active_count = active_count
```

Otimizações principais:

- **Índice inteiro da célula**: `cy * cols + cx + 1` acessa diretamente a parte array de `buckets` e `counts`.
- **Limpeza apenas das células ativas**: Só células ocupadas no frame anterior voltam a `0`.
- **Filtro `j > i`**: Garante que cada par colidente seja contado uma única vez sem conjunto auxiliar.

---

## Resultados do Benchmark

Medido com `lua lessons/SpatialHash/benchmark.lua` (Lua 5.4, 5.000 corpos):

| Abordagem | Tempo (s) | Speedup | Pares | Delta GC (KB) |
|---|---:|---:|---:|---:|
| Ingênua (força bruta $O(n^2)$) | 0,3963 | 1,00x | 6.750 | N/A |
| Otimizada (grade pré-alocada) | 0,0054 | 73,91x | 6.750 | 1,25 |

---

## Armadilhas Comuns

1. **`cell_size < 2 * max_radius`**: Faz perder colisões na borda entre células porque a busca $3 \times 3$ cobre apenas um anel vizinho.
2. **Chaves string `cx .. "," .. cy`**: Aloca strings em toda inserção e busca, gerando picos de GC.
3. **Empilhamento patológico**: Se todos os 5.000 corpos ficarem na mesma célula, aquele bucket regride para $O(n^2)$.

---

## Diagnóstico e Profiling

- **`collectgarbage("count")`**: Aqueça a grade e os traces JIT e confirme que `step()` em regime estacionário aloca ~`0 KB`.
- **`os.clock()`**: Compare força bruta vs grade conforme `COUNT` cresce (`1.000` -> `5.000`).

---

## Resumo

| Padrão | Chave da Célula | Alocação de Buckets | Tempo (5.000 corpos) |
|---|---|---|---|
| Loops $O(n^2)$ aninhados | Nenhuma | 0 KB | 0,3963 s |
| Grade uniforme pré-alocada | Inteiro `1..cols*rows` | 0 KB em regime | 0,0054 s (`73,91x` mais rápido) |
