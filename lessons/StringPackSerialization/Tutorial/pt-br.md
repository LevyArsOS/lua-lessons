# Serialização Binária com `string.pack` e `string.unpack` em Lua

## Índice

- [Introdução](#introdução)
- [O Que Realmente Acontece por Baixo dos Panos?](#o-que-realmente-acontece-por-baixo-dos-panos)
- [Passo a Passo do Código](#passo-a-passo-do-código)
  - [Abordagem Ingênua: `string.format` + `string.gmatch`](#abordagem-ingênua-stringformat--stringgmatch)
  - [Abordagem Otimizada: `string.pack` + Cursor `string.unpack`](#abordagem-otimizada-stringpack--cursor-stringunpack)
- [Resultados do Benchmark](#resultados-do-benchmark)
- [Armadilhas Comuns e Quando NÃO Usar](#armadilhas-comuns-e-quando-não-usar)
- [Como Diagnosticar Gargalos de Serialização](#como-diagnosticar-gargalos-de-serialização)
- [Tabela Resumo Comparativa](#tabela-resumo-comparativa)

---

## Introdução

Salvar snapshots de jogo ou enviar pacotes de rede em Lua costuma começar com formatação de texto: `string.format("%d:%.8f:%.8f:%d:%d;", ...)` combinado com `string.gmatch` na leitura. Embora legível, texto ASCII infla o tamanho dos pacotes, arredonda coordenadas de ponto flutuante e força a VM a alocar strings e sub-tabelas temporárias para cada entidade.

Lua 5.3+ oferece empacotamento binário nativo via `string.pack` e `string.unpack`, transformando cada entidade em um registro binário fixo de 24 bytes sem regex e com precisão exata IEEE-754.

---

## O Que Realmente Acontece por Baixo dos Panos?

Com o formato `"<I4ddI2I2"`:
- `<`: força ordem de bytes **little-endian** em qualquer CPU.
- `I4`: inteiro sem sinal de 4 bytes (`id`).
- `dd`: dois floats IEEE-754 de 8 bytes (`x`, `y`) copiados diretamente em binário sem conversão decimal.
- `I2I2`: dois inteiros sem sinal de 2 bytes (`hp`, `flags`).

```mermaid
flowchart LR
    subgraph Naive["Ingênuo: Formato Texto (184.337 B)"]
        N1["string.format ASCII"] --> N2["Blob de texto variável"]
        N2 --> N3["string.gmatch + tonumber() + novas tabelas"]
    end

    subgraph Optimized["Otimizado: string.pack (120.000 B)"]
        O1["pack('<I4ddI2I2') -> 24 B"] --> O2["Stream binário fixo"]
        O2 --> O3["unpack(FMT, blob, pos) + reuso de slots"]
    end
```

---

## Passo a Passo do Código

### Abordagem Ingênua: `string.format` + `string.gmatch`

Em [naive.lua](../naive.lua), a codificação converte cada número para ASCII (`184.337 B` para 5.000 entidades) e a decodificação roda um loop de padrões alocando uma nova tabela por entidade.

### Abordagem Otimizada: `string.pack` + Cursor `string.unpack`

Em [optimized.lua](../optimized.lua), `string.pack` gera 24 bytes por entidade (`120.000 B` no total), e `string.unpack` avança um cursor inteiro `pos` em $O(1)$ sem fatiar substrings:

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

No LuaJIT (ABI Lua 5.1), `optimized.lua` usa fallback automático com `ffi` (`#pragma pack(push, 1)`) mantendo exatamente o mesmo layout de 24 bytes.

---

## Resultados do Benchmark

Medido em Lua 5.4 (`lua lessons/StringPackSerialization/benchmark.lua`) em 5.000 pacotes de entidades:

| Abordagem | Tempo (s) | Alocação GC (KB) | Payload (B) | Speedup |
|---|---:|---:|---:|---:|
| Ingênuo (`string.format` + `gmatch`) | 0.0140 | 2,398.19 | 184,337 | 1.00x |
| Otimizado (`string.pack` / `unpack`) | **0.0037** | **1,855.57** | **120,000** | **3.79x** |

- **3.79x mais rápido** no ciclo completo de encode + decode.
- **34.9% menor payload** (`120.000 B` contra `184.337 B`) com precisão exata.

---

## Armadilhas Comuns e Quando NÃO Usar

- **Sempre especifique endianness (`<` ou `>`):** Omitir `<` usa a ordem nativa do host, quebrando saves ou pacotes entre arquiteturas diferentes.
- **Cuidado com alinhamento (`!n`):** O padrão do `string.pack` não insere padding (`!1`), ideal para buffers compactos de rede.
- **Valide buffers externos:** Proteja `string.unpack` com `pcall` ou verifique `#blob % 24 == 0` ao receber dados não confiáveis.

---

## Como Diagnosticar Gargalos de Serialização

1. **Meça `#blob` e `os.clock()`** separadamente em encode e decode para identificar gargalos de regex/`tonumber`.
2. **Acompanhe `collectgarbage("count")`** durante o decode para detectar alocação de tabelas por entidade.

---

## Tabela Resumo Comparativa

| Critério | `string.format` + `gmatch` | `string.pack` + Cursor `unpack` |
|---|---|---|
| Tamanho do payload (5.000 entidades) | 184,337 B | **120,000 B (-34.9%)** |
| Tempo de round-trip | 0.0140 s | **0.0037 s (3.79x mais rápido)** |
| Precisão de floats | Arredondado para `%.8f` | **Binário IEEE-754 exato** |
| Estratégia de decode | Captura regex + novas tabelas | **Cursor $O(1)$ + reuso de slots** |
