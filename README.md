# Pac-Man Simplificado (PEPE) — Grupo 15

Projeto desenvolvido para a UC **Arquitectura de Computadores (2025/2026)**.

## Autores

- Renato Costa — 942 905 394
- Vitorino Aires — 942 969 089
- Leonel Ferreira Quizembe — 976 110 856
- Romão Mendes Domingos — 931 171 108

## Descrição

Implementação de um **Pac-Man simplificado** em Assembly para o processador **PEPE**, com desenho no **PixelScreen**, leitura de teclado 4x4 e atualização de tempo/movimento baseada em **interrupções**.

## Ficheiros

- `pacman.asm` — código principal (pronto para carregar e executar no simulador)

## Requisitos

- Simulador/ambiente do processador **PEPE**
- Circuito com periféricos conforme o enunciado:
  - `PixelScreen` em `8000H`
  - `POUT1` em `0A000H` (displays)
  - `POUT2` em `0C000H` (linhas do teclado)
  - `PIN` em `0E000H` (colunas do teclado + bits dos relógios)
- Ligações de relógio:
  - **Relógio 1 -> INT0** (tick para movimento)
  - **Relógio 2 -> INT1** (tick de 1s para contador)

## Como executar

1. Abrir o simulador do PEPE.
2. Carregar o ficheiro `pacman.asm`.
3. Executar o programa.
4. No circuito, iniciar os relógios ligados às interrupções.

## Controlos

O teclado é um **4x4**. As teclas estão mapeadas no código como:

- `KEY_START` = tecla `0x03` (linha 0, coluna 3)
- `KEY_STOP` = tecla `0x05` (linha 1, coluna 1)

Direções (8 movimentos) conforme o mapeamento no `pacman.asm`:

- `KEY_UP_LEFT`  = `0x00`
- `KEY_UP`       = `0x01`
- `KEY_UP_RIGHT` = `0x02`
- `KEY_LEFT`     = `0x04`
- `KEY_RIGHT`    = `0x06`
- `KEY_DOWN_LEFT`  = `0x08`
- `KEY_DOWN`       = `0x09`
- `KEY_DOWN_RIGHT` = `0x0A`

## Notas técnicas

- O jogo usa **processos cooperativos** (ciclo principal) para teclado, controlo, Pac-Man, fantasmas e displays.
- As interrupções têm ISRs leves (apenas sinalizam flags em memória) e o processamento é feito nos processos.
- O período do movimento dos fantasmas é controlado por `FANT_TICKS_POR_MOV`.

## Mapa de endereços (resumo)

- RAM: `0000H`–`5FFFH`
- `POUT3`: `6000H`
- `PixelScreen`: `8000H`–`807FH`
- `POUT1`: `0A000H`
- `POUT2`: `0C000H`
- `PIN`: `0E000H`
