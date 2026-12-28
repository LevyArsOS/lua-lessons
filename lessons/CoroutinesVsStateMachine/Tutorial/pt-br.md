# Coroutines vs. Máquina de Estados Plana (FSM)

## Índice

1. [Visão Geral](#visão-geral)
2. [Por que Coroutines por Entidade Custam Caro](#por-que-coroutines-por-entidade-custam-caro)
3. [Pilha `lua_State` vs. FSM Plana](#pilha-lua_state-vs-fsm-plana)
4. [Abordagem Ingênua: Uma Coroutine por Entidade](#abordagem-ingênua-uma-coroutine-por-entidade)
5. [Abordagem Otimizada: FSM Plana em Arrays](#abordagem-otimizada-fsm-plana-em-arrays)
6. [Resultados do Benchmark](#resultados-do-benchmark)
7. [Armadilhas e Quando Coroutines SÃO Melhores](#armadilhas-e-quando-coroutines-são-melhores)
8. [Diagnóstico e Profiling](#diagnóstico-e-profiling)
9. [Resumo](#resumo)

---

## Visão Geral

Coroutines em Lua (`coroutine.create`, `coroutine.resume`, `coroutine.yield`) tornam scripts sequenciais fáceis de ler. Porém, criar uma coroutine por inimigo, projétil ou NPC transforma cada entidade em uma thread `lua_State` própria com pilha de VM dedicada.

Esta lição compara duas abordagens em 2.000 entidades simultâneas executando `IDLE -> MOVE -> ATTACK -> COOLDOWN` por 120 ticks:

- `naive.lua`: Uma thread `coroutine.create` por entidade retomada a cada tick.
- `optimized.lua`: Arrays planos (`states`, `timers`, `xs`, `energies`) atualizados em um único loop sem coroutines.

---

## Por que Coroutines por Entidade Custam Caro

1. **Memória heap por entidade**: Cada coroutine aloca cabeçalho `lua_State`, pilha de chamadas e frames de upvalue (~1+ KB por entidade, somando `2.142,05 KB` para 2.000 entidades).
2. **Custo de resume/yield**: Cada tick executa `coroutine.resume` e `coroutine.yield` 2.000 vezes, cruzando a fronteira C/VM.
3. **Baixa localidade de cache**: Threads `lua_State` espalhadas perdem para varredura sequencial em arrays contíguos.

---

## Pilha `lua_State` vs. FSM Plana

```mermaid
flowchart LR
    C1["Entidade 1: lua_State + pilha VM (~1 KB)"] --> R1["coroutine.resume / yield"]
    C2["Entidade 2: lua_State + pilha VM (~1 KB)"] --> R1
    F["Arrays SoA Planos: states[], timers[], xs[], energies[]"] --> L["Loop único for i = 1, count (0 threads)"]
```

Na FSM plana, todo o contexto de execução de cada entidade cabe em um inteiro de estado e um float de timer (`states[i]`, `timers[i]`).

---

## Abordagem Ingênua: Uma Coroutine por Entidade

```lua
function M.create(count)
    local entities = {}
    for i = 1, count do
        local e = { x = 0, energy = 100, state = IDLE }
        e.co = coroutine.create(behavior)
        entities[i] = e
    end
    return entities
end

function M.step(entities, count, dt, started)
    local resume = coroutine.resume
    for i = 1, count do
        local e = entities[i]
        local ok, err
        if not started then ok, err = resume(e.co, e, dt)
        else ok, err = resume(e.co, dt) end
        if not ok then error(err) end
    end
end
```

---

## Abordagem Otimizada: FSM Plana em Arrays

```lua
function M.step(fsm, count, dt)
    local states, timers, xs, energies = fsm.states, fsm.timers, fsm.xs, fsm.energies
    for i = 1, count do
        local st = states[i]
        local t = timers[i]
        if st == MOVE then xs[i] = xs[i] + 10 * dt end
        t = t - dt
        if t <= 1e-6 then
            if st == IDLE then states[i] = MOVE; timers[i] = 0.50
            elseif st == MOVE then states[i] = ATTACK; energies[i] = energies[i] - 5; timers[i] = 0.25
            elseif st == ATTACK then states[i] = COOLDOWN; timers[i] = 0.50
            else states[i] = IDLE; timers[i] = 0.25 end
        else
            timers[i] = t
        end
    end
end
```

---

## Resultados do Benchmark

Medido com `lua lessons/CoroutinesVsStateMachine/benchmark.lua` (Lua 5.4, 2.000 entidades x 120 ticks):

| Abordagem | Tempo (s) | Heap (KB) | Speedup | Redução de Memória |
|---|---:|---:|---:|---:|
| Ingênua (coroutine/entidade) | 0,0351 | 2.142,05 | 1,00x | 1,00x |
| Otimizada (FSM plana) | 0,0086 | 128,37 | 4,06x | 16,69x |

---

## Armadilhas e Quando Coroutines SÃO Melhores

1. **NÃO substitua toda coroutine**: Para 5 a 20 cutscenes, fases de chefão ou diálogos complexos, coroutines ganham em legibilidade gastando apenas alguns kilobytes.
2. **Serialização / save games**: Coroutines Lua não serializam o meio da pilha para disco, enquanto uma FSM plana (`states[i]`, `timers[i]`) serializa trivialmente como números.
3. **Desalinhamento de tick**: Ao comparar coroutine e FSM, garanta que cada transição ceda (`yield`) corretamente para ambos avançarem um tick por passo.

---

## Diagnóstico e Profiling

- **`collectgarbage("count")`**: Compare o heap logo após `create(2000)` para isolar o custo das pilhas de thread.
- **`os.clock()`**: Meça o tempo total do loop em 120+ frames para capturar o custo de troca `resume`/`yield`.

---

## Resumo

| Abordagem | Heap (2.000 entidades) | Tempo (120 ticks) | Serializável? | Melhor Para |
|---|---:|---:|---|---|
| Coroutine por entidade | 2.142,05 KB | 0,0351 s | Não | 5–20 cutscenes / diálogos |
| FSM plana | 128,37 KB (`16,69x` menor) | 0,0086 s (`4,06x` mais rápido) | Sim | Centenas/milhares de entidades |
