# Design de Hot-Reload: Estado Separado & Lógica Stateless

## Índice

1. [Visão Geral](#visão-geral)
2. [Por que Objetos Lua Acoplados Quebram Hot-Reload](#por-que-objetos-lua-acoplados-quebram-hot-reload)
3. [Instâncias Acopladas vs. `State` + `System` Separados](#instâncias-acopladas-vs-state--system-separados)
4. [Abordagem Ingênua: Closures por Instância e Migração](#abordagem-ingênua-closures-por-instância-e-migração)
5. [Abordagem Otimizada: Estado Persistente e Troca de Sistema](#abordagem-otimizada-estado-persistente-e-troca-de-sistema)
6. [Resultados do Benchmark](#resultados-do-benchmark)
7. [Armadilhas Comuns](#armadilhas-comuns)
8. [Diagnóstico e Profiling](#diagnóstico-e-profiling)
9. [Resumo](#resumo)

---

## Visão Geral

Hot-reload ao vivo é uma das maiores forças de Lua em desenvolvimento de jogos. Mas quando o estado das entidades vive junto com closures de comportamento (`entity.update = function(...)`), ou em variáveis locais do módulo (`local entities = {}`), limpar `package.loaded[mod]` perde estado ou deixa instâncias antigas executando funções desatualizadas.

Esta lição compara duas arquiteturas em 10.000 entidades recarregadas no meio da simulação de `v1` para `v2`:

- `naive.lua`: Tabelas com closures por instância exigindo reconstrução e migração completa.
- `optimized.lua`: Tabela `world.state` persistente em SoA combinada com sistemas stateless `v1_system` / `v2_system`.

---

## Por que Objetos Lua Acoplados Quebram Hot-Reload

1. **Closures desatualizadas**: Tabelas existentes mantêm ponteiros para a função `v1` antiga mesmo após recarregar `v2` em `package.loaded`.
2. **Perda de estado**: Guardar `local entities = {}` dentro do módulo recarregado apaga posições e HP ao reexecutar o script.
3. **Pico de GC na migração**: Recriar 10.000 tabelas e closures aloca `4.474,80 KB` e leva `10,7900 ms`.

---

## Instâncias Acopladas vs. `State` + `System` Separados

```mermaid
flowchart LR
    P["package.loaded['enemy_system'] = nil"] --> N["Ingênua: recria 10k tabelas + closures (4,4 MB)"]
    P --> S["Otimizada: troca world.system e world.rules (O(1), 0 B)"]
    W["world.state (xs[], vxs[], hps[], energies[], ticks[] persistentes)"] --> S
```

Manter `world.state` estritamente separado da lógica stateless permite trocar apenas duas referências (`world.rules`, `world.system`) sem tocar nas 10.000 entidades.

---

## Abordagem Ingênua: Closures por Instância e Migração

```lua
function M.reload_v2(entities, rules)
    local migrated = {}
    for i = 1, #entities do
        local old = entities[i]
        migrated[i] = {
            hp = old.hp,
            energy = old.energy,
            x = old.x,
            vx = old.vx,
            ticks = old.ticks,
            update = make_v2_update(rules.drag, rules.regen, rules.drain),
        }
    end
    return migrated
end
```

---

## Abordagem Otimizada: Estado Persistente e Troca de Sistema

```lua
function M.swap(world, new_rules, new_system)
    world.rules = new_rules
    world.system = new_system
end

function M.step(world, dt)
    local state = world.state
    world.system.step(state, world.rules, dt)
    local xs, hps, energies = state.xs, state.hps, state.energies
    local sum = 0
    for i = 1, state.count do
        sum = sum + xs[i] + hps[i] + energies[i]
    end
    return sum
end
```

---

## Resultados do Benchmark

Medido com `lua lessons/HotReloadDesign/benchmark.lua` (Lua 5.4, 10.000 entidades, reload `v1 -> v2` + 1 passo):

| Abordagem | Reload (ms) | Total (ms) | Heap no Reload (KB) | Speedup |
|---|---:|---:|---:|---:|
| Ingênua (migrar closures) | 10,7900 | 12,6990 | 4.474,80 | 1,00x |
| Otimizada (trocar sistema) | 0,0020 | 1,0760 | 0,00 | 11,80x |

---

## Armadilhas Comuns

1. **Funções em cache em `local` no topo**: Como visto em `ModuleCaching`, se o módulo A guarda `local step = sys.step`, recarregar `package.loaded["sys"]` mantém o módulo A chamando a função antiga. Em dev, despache via tabela trocável (`world.system.step`).
2. **Estado mutável no topo do módulo**: Nunca guarde listas vivas de entidades em `local entities = {}` dentro de um script recarregável.
3. **Evolução de schema**: Se `v2` introduzir um novo campo em `world.state`, preencha um valor padrão antes de rodar `v2_system`.

---

## Diagnóstico e Profiling

- **`bench.assert_zero_alloc`**: Confirma que `optimized.swap` aloca `0 KB` tanto em Lua 5.4 quanto em LuaJIT.
- **Paridade de checksum**: Valida que `naive` e `optimized` coincidem com tolerância `1e-6` antes e depois do reload.

---

## Resumo

| Arquitetura | Complexidade do Reload | Tempo de Reload (10k) | Alocação no Reload | Estado Preservado? |
|---|---:|---:|---:|---|
| Closures acopladas + migração | $O(n)$ | 10,7900 ms | 4.474,80 KB | Só por cópia |
| `world.state` separado + swap | $O(1)$ | 0,0020 ms | 0,00 KB | Automaticamente |
