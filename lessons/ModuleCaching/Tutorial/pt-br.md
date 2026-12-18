# Cache de Módulos e Locais no Escopo do Arquivo

## Índice

1. [Visão Geral](#visão-geral)
2. [Por que `require()` em Loops Quentes Custa Caro](#por-que-require-em-loops-quentes-custa-caro)
3. [Estrutura do Módulo (`math_utils.lua`)](#estrutura-do-módulo-math_utilslua)
4. [Abordagem Ingênua: `require` no Loop e Lookups Aninhados](#abordagem-ingênua-require-no-loop-e-lookups-aninhados)
5. [Abordagem Otimizada: Cache em `local` no Topo do Arquivo](#abordagem-otimizada-cache-em-local-no-topo-do-arquivo)
6. [Resultados do Benchmark](#resultados-do-benchmark)
7. [Armadilhas Comuns](#armadilhas-comuns)
8. [Diagnóstico e Profiling](#diagnóstico-e-profiling)
9. [Resumo](#resumo)

---

## Visão Geral

O `require()` em Lua guarda módulos carregados em `package.loaded`, então chamar `require("meu_modulo")` uma segunda vez não lê nem executa o arquivo novamente. Mesmo assim, chamar `require()` ou navegar em tabelas aninhadas (`utils.Vec2.length_sq`) dentro de um loop quente por entidade ainda paga buscas em tabela hash a cada iteração.

Esta lição compara duas abordagens em 50.000 entidades simuladas por 20 frames (1.000.000 de passos):

- `naive.lua`: Chama `require("lessons.ModuleCaching.math_utils")` e indexa campos aninhados dentro do loop interno.
- `optimized.lua`: Faz cache da tabela do módulo e das funções quentes (`damp`, `clamp`, `length_sq`) em variáveis `local` no topo do arquivo.

---

## Por que `require()` em Loops Quentes Custa Caro

Todo acesso a campo de tabela Lua com chave string executa uma busca na parte hash da tabela. Chamar `require("lessons.ModuleCaching.math_utils").Vec2.length_sq(...)` dentro de um loop executa quatro etapas por entidade:

```mermaid
flowchart LR
    L1["Iteração do Loop"] --> R1["require('...math_utils') -> busca hash em package.loaded"]
    R1 --> F1["utils.Vec2 -> busca hash na tabela do módulo"]
    F1 --> F2["Vec2.length_sq -> busca hash na tabela Vec2"]
    L2["Otimizado: Local no Topo"] --> U1["GETUPVAL -> leitura direta de registrador da VM"]
```

Ao vincular `local length_sq = utils.Vec2.length_sq` no topo do arquivo, o compilador Lua resolve a referência uma única vez na carga do módulo e emite apenas leituras de upvalue (`GETUPVAL`) dentro do loop.

---

## Estrutura do Módulo (`math_utils.lua`)

O módulo compartilhado expõe funções escalares e o namespace aninhado `Vec2`:

```lua
local M = {}
M.Vec2 = {}

function M.Vec2.length_sq(x, y)
    return x * x + y * y
end

function M.damp(current, target, factor)
    return current + (target - current) * factor
end

function M.clamp(value, min_val, max_val)
    if value < min_val then return min_val end
    if value > max_val then return max_val end
    return value
end

return M
```

---

## Abordagem Ingênua: `require` no Loop e Lookups Aninhados

```lua
function M.step(xs, ys, vxs, vys, count, dt)
    local total = 0
    for i = 1, count do
        local utils = require("lessons.ModuleCaching.math_utils")
        local vx = utils.damp(vxs[i], 0, dt)
        local vy = utils.damp(vys[i], -9.81, dt)
        vx = utils.clamp(vx, -50, 50)
        vy = utils.clamp(vy, -50, 50)
        vxs[i] = vx
        vys[i] = vy
        xs[i] = xs[i] + vx * dt
        ys[i] = ys[i] + vy * dt
        total = total + utils.Vec2.length_sq(vx, vy)
    end
    return total
end
```

Por que isso é lento:

1. **1.000.000 de chamadas a `require()`**: Mesmo com hit em `package.loaded`, `require` dispara uma chamada C, consulta `package.loaded[name]` e retorna.
2. **Lookups `GETFIELD` repetidos**: `utils.damp`, `utils.clamp`, `utils.Vec2` e `Vec2.length_sq` são buscados novamente em cada passo.

---

## Abordagem Otimizada: Cache em `local` no Topo do Arquivo

```lua
local utils = require("lessons.ModuleCaching.math_utils")
local damp = utils.damp
local clamp = utils.clamp
local length_sq = utils.Vec2.length_sq

local M = {}

function M.step(xs, ys, vxs, vys, count, dt)
    local total = 0
    for i = 1, count do
        local vx = damp(vxs[i], 0, dt)
        local vy = damp(vys[i], -9.81, dt)
        vx = clamp(vx, -50, 50)
        vy = clamp(vy, -50, 50)
        vxs[i] = vx
        vys[i] = vy
        xs[i] = xs[i] + vx * dt
        ys[i] = ys[i] + vy * dt
        total = total + length_sq(vx, vy)
    end
    return total
end

return M
```

Por que isso é mais rápido:

1. **Apenas um `require()` no carregamento**: `package.loaded` é consultado uma única vez quando o módulo é carregado.
2. **Zero lookups de tabela no loop**: `damp`, `clamp` e `length_sq` viram upvalues em registradores da VM, eliminando buscas hash do loop interno.

---

## Resultados do Benchmark

Medido com Lua 5.4 (`lua lessons/ModuleCaching/benchmark.lua`) em 50.000 entidades x 20 frames (1.000.000 de passos):

| Abordagem | Tempo (s) | Speedup | Checksum |
|---|---:|---:|---:|
| Ingênua (`require` no loop) | 0,2434 | 1,00x | 93089693.3242 |
| Otimizada (`local` no topo) | 0,1500 | 1,62x | 93089693.3242 |

---

## Armadilhas Comuns

1. **Monkey-patch após o carregamento**: Fazer `local fn = utils.fn` fixa a referência no load time; se outro script substituir `utils.fn` depois (ex.: stub em testes), a variável local continua apontando para a função antiga.
2. **Estourar limite de locais/upvalues**: Lua limita funções a 200 variáveis locais e 255 upvalues. Faça cache apenas das funções quentes ou mantenha apenas `local utils = require(...)` para módulos grandes.
3. **Dependência circular no topo**: Dois módulos chamando `require` entre si no escopo de arquivo falham a menos que um deles quebre o ciclo.

---

## Diagnóstico e Profiling

- **`luac -l`**: Inspecione o bytecode para confirmar que `GETTABUP`/`GETFIELD` sumiram do loop quente e viraram `GETUPVAL`.
- **`os.clock()`**: Meça tempo de CPU em 1.000.000+ passos para isolar o custo de lookup do ruído de alocação.
- **`LuaJIT -jv` / `-jdump`**: No LuaJIT, locais no topo permitem que o compilador de traces especialize e faça inline das funções quentes.

---

## Resumo

| Padrão | Consultas a `package.loaded` | Lookups de Campo / Passo | Tempo (1M passos) |
|---|---:|---:|---:|
| `require` no loop + acesso aninhado | 1.000.000 | 6 | 0,2434 s |
| Cache em `local` no topo | 1 | 0 | 0,1500 s (`1,62x` mais rápido) |
