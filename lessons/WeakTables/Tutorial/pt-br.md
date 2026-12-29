# Tabelas Fracas (`__mode = "k"`)

> Evite vazamentos silenciosos de memória em caches e registros de entidades permitindo que o coletor de lixo do Lua remova entradas cujas chaves não têm mais referências externas.

## Sumário

- [Por que Caches Fortes Vazam Memória](#por-que-caches-fortes-vazam-memória)
- [Como Tabelas Fracas Funcionam](#como-tabelas-fracas-funcionam)
- [Ingênuo vs Otimizado](#ingênuo-vs-otimizado)
- [Análise do Código](#análise-do-código)
- [Armadilhas Comuns](#armadilhas-comuns)
- [Diagnóstico e Verificação](#diagnóstico-e-verificação)
- [Resumo do Benchmark](#resumo-do-benchmark)
- [Principais Lições](#principais-lições)

## Por que Caches Fortes Vazam Memória

Em loops de jogos e ferramentas, é comum associar metadados derivados (raios de colisão, rótulos de debug, handles de UI, cálculos em cache) a tabelas de entidades sem modificar a própria entidade. Um cache lateral `cache[entity] = meta` é limpo e desacoplado, mas por padrão toda referência em Lua é **forte**.

Mesmo depois que a simulação destrói uma entidade e a remove da lista ativa do mundo, a tabela de cache continua mantendo uma referência forte à chave. O coletor de lixo (GC) enxerga a entidade como alcançável e mantém tanto a entidade quanto seus metadados vivos para sempre.

```mermaid
flowchart LR
    subgraph Strong["Cache Forte (Vazamento)"]
        direction LR
        S1["tabela cache"] -- "chave forte" --> S2["entidade morta"]
        S2 -. "mantida viva" .-> S3["metadados"]
    end
    subgraph Weak["Cache de Chaves Fracas (__mode = 'k')"]
        direction LR
        W1["tabela cache"] -. "chave fraca" .-> W2["entidade morta (coletável)"]
        W2 -- "recolhida" --> W3["entrada removida"]
    end
```

## Como Tabelas Fracas Funcionam

A metatable de uma tabela pode declarar o campo string `__mode`:

| `__mode` | Comportamento | Caso de Uso Típico |
|---|---|---|
| `"k"` | Chaves fracas, valores fortes | Caches laterais de metadados indexados por entidade/objeto |
| `"v"` | Chaves fortes, valores fracos | Caches de assets/texturas indexados por caminho string |
| `"kv"` | Chaves e valores fracos | Registros bidirecionais efêmeros |

Quando `__mode = "k"` está definido, o coletor ignora as referências guardadas nas **chaves** do cache durante a fase de marcação. Se nenhum outro lugar do programa referenciar a tabela da entidade, o par `(entidade, metadados)` é automaticamente descartado na coleta.

## Ingênuo vs Otimizado

- **Ingênuo (`naive.lua`)**: Retorna uma tabela `{}` comum como cache. Entidades transientes se acumulam indefinidamente até a memória acabar.
- **Otimizado (`optimized.lua`)**: Retorna `setmetatable({}, WEAK_KEYS_MT)` onde `WEAK_KEYS_MT = { __mode = "k" }` é compartilhada entre todas as instâncias de cache para evitar alocar metatables extras.

## Análise do Código

Em `lessons/WeakTables/naive.lua`:

```lua
function M.new_cache()
    return {}
end

function M.get_or_compute(cache, entity)
    local meta = cache[entity]
    if not meta then
        local r = entity.radius
        meta = { area = math.pi * r * r, diag = r * 2 }
        cache[entity] = meta
    end
    return meta
end
```

Em `lessons/WeakTables/optimized.lua`:

```lua
local WEAK_KEYS_MT = { __mode = "k" }

function M.new_cache()
    return setmetatable({}, WEAK_KEYS_MT)
end
```

Compartilhar uma única metatable mantém o código simples e evita alocações repetidas. As funções `get_or_compute` e `count_entries` permanecem idênticas nas duas versões.

## Armadilhas Comuns

1. **Valor referencia a própria chave**: No Lua 5.4, se o valor dentro de uma tabela de chaves fracas mantiver uma referência forte para a própria chave (por exemplo, `cache[entity] = { owner = entity }`), o ciclo pode atrasar ou complicar a coleta dependendo da versão da VM. Mantenha os metadados apenas com dados derivados.
2. **Chaves primitivas nunca são fracas**: Strings, números e booleanos não são coletados como tabelas, funções ou userdata. Uma chave numérica `cache[entity.id]` **não** será removida por `__mode = "k"`. Use a própria tabela da entidade como chave.
3. **Iterar esperando ordem fixa**: Entradas fracas podem desaparecer a qualquer passo do GC. Nunca assuma que uma chave vista no frame anterior ainda existe sem manter uma referência forte ou tratar `nil`.
4. **Capacidade da tabela hash retida**: Remover entradas mortas libera as chaves e valores, mas o array de buckets da parte hash continua alocado até um rehash ou recriação da tabela.
5. **Vazamento por referência cruzada em testes**: Se outra tabela forte apontar para o mesmo objeto de teste, o cache fraco não conseguirá coletá-lo.

## Diagnóstico e Verificação

- Verifique a liberação nos testes mantendo um subconjunto `active` e descartando um subconjunto transiente dentro de `do ... end`, seguido de `collectgarbage("collect")`.
- Confirme que `naive` e `optimized` retornam metadados idênticos para entidades vivas.
- Execute a suíte tanto no Lua 5.4 quanto no LuaJIT:

```bash
LUA_BIN=lua ./scripts/check
LUA_BIN=luajit ./scripts/check
lua lessons/WeakTables/benchmark.lua
```

## Resumo do Benchmark

Resultados de `lua lessons/WeakTables/benchmark.lua` (20.000 entidades transientes descartadas):

| Abordagem | Memória Retida (KB) | Entradas Restantes | GC (ms) |
|---|---:|---:|---:|
| Ingênuo (cache forte) | 4830.50 | 20000 | 6.07 |
| Otimizado (`__mode = "k"`) | 767.94 | 0 | 5.99 |

- **84,1% menos memória retida** (redução de `6,29x`) após um único ciclo de GC.
- **0 entradas vazadas** contra 20.000 entradas retidas no cache forte.

## Principais Lições

- Use `__mode = "k"` sempre que associar metadados derivados a chaves de tabela ou objeto de curta duração.
- Compartilhe uma única metatable no escopo do módulo (`local WEAK_KEYS_MT = { __mode = "k" }`) em vez de alocar uma nova por cache.
- Não use inteiros ou strings como chave de cache fraco se você espera remoção automática pelo GC.
