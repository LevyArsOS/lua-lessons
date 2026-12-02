# Aritmética Inteira vs. Float e Bitmasks em Lua 5.3+

## Índice

- [Introdução](#introdução)
- [O Que Realmente Acontece por Baixo dos Panos?](#o-que-realmente-acontece-por-baixo-dos-panos)
- [Passo a Passo do Código](#passo-a-passo-do-código)
  - [Abordagem Ingênua: `math.floor(a / b)` + Sub-tabelas de Flags](#abordagem-ingênua-mathfloora--b--sub-tabelas-de-flags)
  - [Abordagem Otimizada: `//` Nativo + Bitmasks Inteiros](#abordagem-otimizada--nativo--bitmasks-inteiros)
- [Resultados do Benchmark](#resultados-do-benchmark)
- [Armadilhas Comuns e Quando NÃO Usar](#armadilhas-comuns-e-quando-não-usar)
- [Como Diagnosticar Promoção para Float e Excesso de Sub-tabelas](#como-diagnosticar-promoção-para-float-e-excesso-de-sub-tabelas)
- [Tabela Resumo Comparativa](#tabela-resumo-comparativa)

---

## Introdução

Em Lua 5.1 e 5.2, todo número era um float IEEE-754 de 64 bits; por isso era comum calcular coordenadas de tile com `math.floor(cell / grid_w)` e guardar flags de entidade em tabelas como `{ active = true, moving = false, frozen = false }`.

Lua 5.3+ trouxe dois subtipos numéricos em `TValue` — `integer` (64 bits com sinal) e `float` — além da divisão inteira nativa (`//`) e operadores bitwise (`&`, `|`, `~`, `<<`, `>>`). Usar `//` e bitmasks inteiros elimina 50.000 sub-tabelas e mantém os cálculos em inteiros.

---

## O Que Realmente Acontece por Baixo dos Panos?

1. **Promoção de Subtipo Numérico:** Dividir dois inteiros com `/` (`10 / 3`) promove os operandos para `float` (`math.type == "float"`), e `math.floor()` chama uma função em C. Já `//` (`10 // 3`) executa o opcode `IDIV` direto em inteiros de 64 bits (`math.type == "integer"`).
2. **Bitmask vs. Sub-tabelas Hash:** Um único inteiro armazena até 64 flags booleanas em 8 bytes dentro de um array plano, enquanto uma sub-tabela de flags aloca um cabeçalho `Table` e nós `Node` para cada entidade.

```mermaid
flowchart LR
    subgraph Naive["Ingênuo: Float / + Tabelas de Flags (13.524 KB)"]
        N1["50.000 sub-tabelas de flags"] --> N2["Busca hash: f.active e f.moving"]
        N2 --> N3["Divisão float / + C math.floor()"]
    end

    subgraph Optimized["Otimizado: // Nativo + Bitmask (2.048 KB)"]
        O1["Array plano de inteiros masks[i]"] --> O2["Bitwise (m & check_mask) == req_mask"]
        O2 --> O3["IDIV nativo: c // grid_w (integer)"]
    end
```

---

## Passo a Passo do Código

### Abordagem Ingênua: `math.floor(a / b)` + Sub-tabelas de Flags

Em [naive.lua](../naive.lua), cada entidade possui uma sub-tabela `flags`, e o loop executa três buscas hash mais `math.floor(e.cell / grid_w)`:

```lua
if f.active and f.moving and not f.frozen then
    local row = math.floor(e.cell / grid_w)
    local col = e.cell % grid_w
    total = total + row + col
end
```

### Abordagem Otimizada: `//` Nativo + Bitmasks Inteiros

Em [optimized.lua](../optimized.lua), todas as 4 flags são empacotadas em um único inteiro (`FLAG_ACTIVE = 1`, `FLAG_MOVING = 2`, `FLAG_SHIELDED = 4`, `FLAG_FROZEN = 8`), e Lua 5.3+ executa `IDIV` e `BAND` nativos:

```lua
if (m & check_mask) == req_mask then
    local c = cells[i]
    local row = c // grid_w
    local col = c % grid_w
    total = total + row + col
end
```

Para manter compatibilidade de parse com LuaJIT (sintaxe Lua 5.1), o kernel com `//` e `&` é compilado via `load()` quando `math.type ~= nil`, com fallback automático para `require("bit")` no LuaJIT.

---

## Resultados do Benchmark

Medido em Lua 5.4 (`lua lessons/IntegerVsFloat/benchmark.lua`) em 50.000 entidades x 20 frames:

| Abordagem | Tempo (s) | Memória Setup (KB) | Speedup | Total |
|---|---:|---:|---:|---:|
| Ingênuo (`math.floor(a/b)` + tabelas) | 0.0802 | 13,524.05 | 1.00x | 9539124 |
| Otimizado (`//` nativo + bitmask) | **0.0446** | **2,048.26** | **1.80x** | 9539124 |

- **84.9% menos memória** (`11.475,80 KB` economizados ao remover 50.000 sub-tabelas de flags).
- **1.80x mais rápido** no loop de simulação.

---

## Armadilhas Comuns e Quando NÃO Usar

- **Promoção acidental para float:** Somar `0.0` ou usar `/` em vez de `//` converte silenciosamente para `"float"`; operadores bitwise (`&`, `|`) falharão se houver parte fracionária.
- **Overflow com wraparound em 64 bits:** Inteiros em Lua 5.3+ dão wrap silencioso (`math.maxinteger + 1 == math.mininteger`) sem virar float.
- **Sintaxe no LuaJIT:** `//` e `&` causam erro de sintaxe no parser do LuaJIT (`Lua 5.1`). Use `bit.band` ou guardas com `load()` quando precisar suportar ambos.

---

## Como Diagnosticar Promoção para Float e Excesso de Sub-tabelas

1. **Verifique `math.type(val)`** nos testes unitários para garantir que coordenadas, IDs e bitmasks permaneçam `"integer"`.
2. **Meça `collectgarbage("count")` antes e depois de criar entidades** para identificar sub-tabelas ocultas.

---

## Tabela Resumo Comparativa

| Critério | `math.floor(a/b)` + Tabelas | `//` Nativo + Bitmask |
|---|---|---|
| Memória inicial (50.000 entidades) | 13,524.05 KB | **2,048.26 KB (-84.9%)** |
| Tempo de simulação (20 frames) | 0.0802 s | **0.0446 s (1.80x mais rápido)** |
| Subtipo (`math.type`) | `"float"` em `/` | **`"integer"` preservado** |
| Custo da consulta de flags | Múltiplas buscas hash | **Um único `BAND` bitwise** |
