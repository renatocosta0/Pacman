; =====================================================
; PROJECTO ARQUITECTURA DE COMPUTADORES 2025/2026
; Pac-Man Simplificado (PEPE)
;
; Grupo 15
; Renato Costa - 942 905 394
; Vitorino Aires - 942 969 089
; Leonel Ferreira Quizembe - 976 110 856
; Romão Mendes Domingos - 931 171 108
;
; Processador: PEPE
; =====================================================

; ---------------- Endereços (Mapa oficial) ----------------
RAM_START      EQU 0000H
RAM_END        EQU 5FFFH
POUT3          EQU 6000H
PIXELSCREEN    EQU 8000H
POUT1          EQU 0A000H
POUT2          EQU 0C000H
PIN            EQU 0E000H

stackSize      EQU 0100H

; ---------------- Constantes do jogo ----------------
JOGO_PARADO    EQU 0
JOGO_ATIVO     EQU 1
JOGO_FIM       EQU 2
JOGO_VITORIA   EQU 3

; Tamanho do ecrã
SCREEN_W       EQU 32
SCREEN_H       EQU 32
BYTES_POR_LINHA EQU 4

; Caixa central (exemplo compatível com o enunciado)
BOX_X          EQU 12
BOX_Y          EQU 12
BOX_W          EQU 7
BOX_H          EQU 7

OBJ_INSET_X    EQU 2
OBJ_INSET_Y    EQU 1

PAC_INIT_X     EQU 12
PAC_INIT_Y     EQU 26

GHOST0_INIT_X  EQU 15
GHOST0_INIT_Y  EQU 6

; Fantasmas
N_FANT         EQU 2          ; pode variar entre 0 e 4
FANT_SAI_PASSOS EQU 4         ; sobe 4 pixeis para sair da caixa

; Período do movimento (em ticks do Relógio 1)
; Ajustar conforme a configuração do circuito (sugestão: 3 a 5 segundos)
FANT_TICKS_POR_MOV EQU 3

; ---------------- Mapeamento de teclas (4x4) ----------------
; Vamos codificar a tecla como na figura do enunciado (0..F):
; tecla = linha*4 + coluna, com linha/coluna em 0..3
; A varredura escreve em POUT2 um 1-hot: 0001b, 0010b, 0100b, 1000b
; Lê PIN bits 3..0 como coluna 1-hot.
;
; Direções (8):
;  7 8 9
;  4 5 6
;  1 2 3
;
; Exemplo de escolha (ajusta se o teu teclado/guia usa outra convenção):
KEY_UP_LEFT    EQU 00H  ; linha 0 col 0
KEY_UP         EQU 01H  ; linha 0 col 1
KEY_UP_RIGHT   EQU 02H  ; linha 0 col 2
KEY_START      EQU 03H  ; linha 0 col 3

KEY_LEFT       EQU 04H  ; linha 1 col 0
KEY_STOP       EQU 05H  ; linha 1 col 1
KEY_RIGHT      EQU 06H  ; linha 1 col 2
KEY_UNUSED_07  EQU 07H

KEY_DOWN_LEFT  EQU 08H  ; linha 2 col 0
KEY_DOWN       EQU 09H  ; linha 2 col 1
KEY_DOWN_RIGHT EQU 0AH  ; linha 2 col 2
KEY_UNUSED_0B  EQU 0BH

KEY_UNUSED_0C  EQU 0CH
KEY_UNUSED_0D  EQU 0DH
KEY_UNUSED_0E  EQU 0EH
KEY_UNUSED_0F  EQU 0FH

KEY_NONE       EQU 0FFFFH

; ============================================================
; ZONA DE DADOS
; ============================================================
; Este assembler (como no ficheiro projecto.asm) não aceita "WORD".
; Vamos mapear variáveis para endereços fixos em RAM (3000H..)

VAR_BASE        EQU 3000H

TeclaAtual       EQU 3000H
TeclaRaw         EQU 3002H
TeclaLastRaw     EQU 3004H

EstadoJogo       EQU 3006H
NumFantasmas     EQU 3008H

Segundos         EQU 300AH
RandomCounter    EQU 300CH
FlagRel1         EQU 300EH
FlagRel2         EQU 3010H

PacX             EQU 3012H
PacY             EQU 3014H
PacDX            EQU 3016H
PacDY            EQU 3018H

ObjTL            EQU 301AH
ObjTR            EQU 301CH
ObjBL            EQU 301EH
ObjBR            EQU 3020H
ObjRestantes     EQU 3022H

; Fantasma 0
F0_X             EQU 3024H
F0_Y             EQU 3026H
F0_EST           EQU 3028H
F0_SAI           EQU 302AH
F0_DELAY         EQU 302CH

; Fantasma 1
F1_X             EQU 302EH
F1_Y             EQU 3030H
F1_EST           EQU 3032H
F1_SAI           EQU 3034H
F1_DELAY         EQU 3036H

; Fantasma 2
F2_X             EQU 3038H
F2_Y             EQU 303AH
F2_EST           EQU 303CH
F2_SAI           EQU 303EH
F2_DELAY         EQU 3040H

; Fantasma 3
F3_X             EQU 3042H
F3_Y             EQU 3044H
F3_EST           EQU 3046H
F3_SAI           EQU 3048H
F3_DELAY         EQU 304AH

FantTickDiv      EQU 304CH

Rel1Prev         EQU 304EH
Rel2Prev         EQU 3050H

ExTab            EQU 3052H

            PLACE 2000H
pilha:      TABLE stackSize
stackBase:

; offsets (WORD) dentro da estrutura do fantasma
OFF_X            EQU 0
OFF_Y            EQU 2
OFF_EST          EQU 4
OFF_SAI          EQU 6
OFF_DELAY        EQU 8

; ============================================================
; VECTORES DE INTERRUPÇÃO
; (ajusta endereços se o teu simulador usar outros)
; ============================================================
            PLACE 0100H
            JMP ISR_Relogio1

            PLACE 0102H
            JMP ISR_Relogio2

; ============================================================
; PROGRAMA PRINCIPAL (ciclo de processos cooperativos)
; ============================================================
            PLACE 0000H
            JMP Main

            PLACE 0200H

Main:
            DI
            MOV SP, stackBase
            CALL InitSistema

            ; Tabela de excepções em RAM (INT0 em +0, INT1 em +2)
            MOV R0, ISR_Relogio1
            MOV R1, ExTab
            MOV [R1], R0
            MOV R0, ISR_Relogio2
            MOV R1, ExTab
            ADD R1, 2
            MOV [R1], R0

            MOV BTE, ExTab

            ; Configuração das interrupções externas (RCN)
            ; NSI0=00 e NSI1=00 => flanco 0->1 com memória
            MOV R0, 0
            MOV RCN, R0

            EI
            EI0
            EI1

LoopMain:
            CALL Processo_Gerador
            CALL Processo_Teclado
            CALL Processo_Controlo
            CALL Processo_PacMan
            CALL Processo_Fantasmas
            CALL Processo_Displays
            JMP LoopMain

InitSistema:
            PUSH R0
            PUSH R1

            MOV R0, 0
            NOT R0
            MOV R1, TeclaAtual
            MOV [R1], R0
            MOV R1, TeclaRaw
            MOV [R1], R0
            MOV R1, TeclaLastRaw
            MOV [R1], R0

            MOV R0, JOGO_ATIVO
            MOV R1, EstadoJogo
            MOV [R1], R0

            MOV R0, 0
            MOV R1, Segundos
            MOV [R1], R0
            MOV R1, RandomCounter
            MOV [R1], R0
            MOV R1, FlagRel1
            MOV [R1], R0
            MOV R1, FlagRel2
            MOV [R1], R0
            MOV R1, FantTickDiv
            MOV [R1], R0

            MOV R1, Rel1Prev
            MOV [R1], R0
            MOV R1, Rel2Prev
            MOV [R1], R0

            MOV R1, NumFantasmas
            MOV [R1], R0

            MOV R0, PAC_INIT_X
            MOV R1, PacX
            MOV [R1], R0
            MOV R0, PAC_INIT_Y
            MOV R1, PacY
            MOV [R1], R0

            MOV R0, 0

            MOV R1, PacDX
            MOV [R1], R0
            MOV R1, PacDY
            MOV [R1], R0

            MOV R1, ObjTL
            MOV [R1], R0
            MOV R1, ObjTR
            MOV [R1], R0
            MOV R1, ObjBL
            MOV [R1], R0
            MOV R1, ObjBR
            MOV [R1], R0

            MOV R0, 4
            MOV R1, ObjRestantes
            MOV [R1], R0

            CALL LimparEcra

            CALL DesenhaParedes
            CALL DesenhaCaixa
            CALL DesenhaObjetos
            CALL DesenhaPac

            CALL DesenhaFantasmasFixos

            CALL AtualizaDisplays

            POP R1
            POP R0
            RET

DesenhaFantasmasFixos:
            PUSH R1
            PUSH R2
            PUSH R3
            ; fantasma fora da caixa (igual à figura do enunciado)
            ; alinha o X de cima com a borda direita da caixa
            MOV R1, BOX_X
            MOV R0, BOX_W
            ADD R1, R0
            SUB R1, 1
            MOV R2, BOX_Y
            SUB R2, 6
            MOV R3, Fantasma_Tabela
            CALL DesenhaObjeto3x3
            ; fantasma dentro da caixa (centrado)
            MOV R1, BOX_X
            MOV R0, BOX_W
            SHR R0, 1
            ADD R1, R0
            SUB R1, 1
            MOV R2, BOX_Y
            ADD R2, 1
            MOV R3, Fantasma_Tabela
            CALL DesenhaObjeto3x3
            POP R3
            POP R2
            POP R1
            RET

Processo_Relogios:
            CALL Processo_Relogio1
            CALL Processo_Relogio2
            RET

Processo_Relogio1:
            PUSH R0
            PUSH R1
            PUSH R2
            PUSH R3

            MOV R1, PIN
            MOVB R0, [R1]
            BIT R0, 4
            JZ  PR1_Zero
            MOV R0, 1
            JMP PR1_BitDone
PR1_Zero:
            MOV R0, 0
PR1_BitDone:
            MOV R1, Rel1Prev
            MOV R2, [R1]
            CMP R2, 0
            JNZ PR1_Prev1
            CMP R0, 0
            JZ  PR1_Store
            MOV R3, 1
            MOV R1, FlagRel1
            MOV [R1], R3
            JMP PR1_Store

PR1_Prev1:
            ; prev=1
            ; só interessa voltar a 0 para rearmar

PR1_Store:
            MOV R1, Rel1Prev
            MOV [R1], R0

            POP R3
            POP R2
            POP R1
            POP R0
            RET

Processo_Relogio2:
            PUSH R0
            PUSH R1
            PUSH R2
            PUSH R3
            PUSH R4

            MOV R1, PIN
            MOVB R0, [R1]
            BIT R0, 5
            JZ  PR2_Zero
            MOV R0, 1
            JMP PR2_BitDone
PR2_Zero:
            MOV R0, 0
PR2_BitDone:
            MOV R1, Rel2Prev
            MOV R2, [R1]
            CMP R2, 0
            JNZ PR2_Store
            CMP R0, 0
            JZ  PR2_Store

            ; Congela o tempo quando o jogo terminou (fim ou vitória)
            MOV R1, EstadoJogo
            MOV R1, [R1]
            MOV R4, JOGO_ATIVO
            CMP R1, R4
            JNZ PR2_SetFlag

            MOV R1, Segundos
            MOV R3, [R1]
            ADD R3, 1
            MOV R4, 100
            CMP R3, R4
            JNZ PR2_NoWrap
            MOV R3, 0
PR2_NoWrap:
            MOV [R1], R3

            MOV R3, 1
            MOV R1, FlagRel2
            MOV [R1], R3
            JMP PR2_Store

PR2_SetFlag:
            MOV R3, 1
            MOV R1, FlagRel2
            MOV [R1], R3

PR2_Store:
            MOV R1, Rel2Prev
            MOV [R1], R0

            POP R4
            POP R3
            POP R2
            POP R1
            POP R0
            RET

; ============================================================
; PROCESSO DISPLAYS (atualiza quando Relógio 2 sinaliza 1s)
; ============================================================
Processo_Displays:
	MOV R1, FlagRel2
	MOV R0, [R1]
	CMP R0, 1
	JNZ FimDisp
	MOV R0, 0
	MOV [R1], R0
	CALL AtualizaDisplays
FimDisp:
	RET

AtualizaFant2:
            PUSH R1
            PUSH R0
            MOV R1, NumFantasmas
            MOV R1, [R1]
            MOV R0, 3
            CMP R1, R0
            JN  F2Fim
            MOV R1, F2_X
            CALL AtualizaFantasma
F2Fim:
            POP R0
            POP R1
            RET

AtualizaFant3:
            PUSH R1
            PUSH R0
            MOV R1, NumFantasmas
            MOV R1, [R1]
            MOV R0, 4
            CMP R1, R0
            JN  F3Fim
            MOV R1, F3_X
            CALL AtualizaFantasma
F3Fim:
            POP R0
            POP R1
            RET

; ============================================================
; PROCESSO GERADOR (contador "aleatório")
; ============================================================
Processo_Gerador:
            MOV R0, RandomCounter
            MOV R0, [R0]
            ADD R0, 1
            MOV R1, RandomCounter
            MOV [R1], R0
            RET

; ============================================================
; PROCESSO TECLADO (varrimento 4x4 + filtro premir/largar)
; Saída: TeclaAtual (evento) e TeclaRaw (estado instantâneo)
; ============================================================
Processo_Teclado:
            PUSH R1
            PUSH R2
            PUSH R3
            PUSH R4

            ; Lê tecla raw (0 se nada)
            CALL LeTeclaRaw
            MOV R1, TeclaRaw
            MOV [R1], R0

            ; Filtro "premir e largar":
            ; - quando raw != KEY_NONE e lastRaw==KEY_NONE => memoriza lastRaw
            ; - quando raw == KEY_NONE e lastRaw!=KEY_NONE => gera evento em TeclaAtual e limpa lastRaw
            MOV R1, TeclaRaw
            MOV R1, [R1]
            MOV R2, TeclaLastRaw
            MOV R2, [R2]

            ; R4 = KEY_NONE (FFFFH) sem usar literal fora de bounds
            MOV R4, 0
            NOT R4

            CMP R1, R4
            JZ  RawZero

            CMP R2, R4
            JNZ FimTeclado
            MOV R3, TeclaLastRaw
            MOV [R3], R1
            JMP FimTeclado

RawZero:
            CMP R2, R4
            JZ  SemEvento
            MOV R3, TeclaAtual
            MOV [R3], R2
            MOV R1, R4
            MOV R3, TeclaLastRaw
            MOV [R3], R1
            JMP FimTeclado

SemEvento:
            MOV R1, R4
            MOV R3, TeclaAtual
            MOV [R3], R1

FimTeclado:
            POP R4
            POP R3
            POP R2
            POP R1
            RET

; ------------------------------------------------------------
; LeTeclaRaw
; Varre 4 linhas e devolve em R0 a tecla (linha<<4 | col)
; R0=KEY_NONE significa nenhuma tecla.
; ------------------------------------------------------------
LeTeclaRaw:
            PUSH R1
            PUSH R2
            PUSH R3
            PUSH R4
            PUSH R5
            PUSH R6
            PUSH R7

            MOV R0, 0
            NOT R0
            MOV R1, 0          ; linha = 0..3
            MOV R2, 1          ; mascara 1-hot para POUT2

            MOV R5, PIN
            MOV R6, POUT2

ScanLinha:
            MOV R7, 4
            CMP R1, R7
            JZ  FimLeTecla

            ; ativa linha R1
            MOVB [R6], R2

            ; lê colunas (PIN bits 3..0)
            MOVB R3, [R5]
            MOV R7, 000FH
            AND  R3, R7
            CMP R3, 0
            JZ  ProxLinha

            ; descobre coluna a partir do 1-hot em R4
            ; col 0 => 0001, col1=>0010, col2=>0100, col3=>1000
            MOV R4, 0
ColLoop:
            MOV R7, 4
            CMP R4, R7
            JZ  ProxLinha
            MOV R7, 1
            MOV R6, R4
LT_ShiftMask:
            CMP R6, 0
            JZ  LT_MaskDone
            SHL R7, 1
            SUB R6, 1
            JMP LT_ShiftMask
LT_MaskDone:
            CMP R3, R7
            JZ  Achou
            ADD R4, 1
            JMP ColLoop

Achou:
            ; R0 = linha*4 + coluna (0..15)
            MOV R0, R1
            SHL R0, 2
            ADD R0, R4
            JMP FimLeTecla

ProxLinha:
            MOV R6, POUT2
            ADD R1, 1
            SHL R2, 1
            JMP ScanLinha

FimLeTecla:
            POP R7
            POP R6
            POP R5
            POP R4
            POP R3
            POP R2
            POP R1
            RET

; ============================================================
; PROCESSO CONTROLO (START / STOP)
; ============================================================
Processo_Controlo:
            PUSH R1
            PUSH R0

            MOV R1, TeclaRaw
            MOV R1, [R1]
            MOV R0, KEY_START
            CMP R1, R0
            JNZ TestaStop
            CALL InicializarJogo
            JMP FimControlo

TestaStop:
            MOV R0, KEY_STOP
            CMP R1, R0
            JNZ FimControlo
            MOV R1, JOGO_FIM
            MOV R0, EstadoJogo
            MOV [R0], R1
            CALL LimparEcra

FimControlo:
            POP R0
            POP R1
            RET

; ============================================================
; InicializarJogo
; ============================================================
InicializarJogo:
            ; estado
            MOV R0, JOGO_ATIVO
            MOV R1, EstadoJogo
            MOV [R1], R0
            MOV R0, 0
            MOV R1, Segundos
            MOV [R1], R0

            MOV R1, FlagRel1
            MOV [R1], R0
            MOV R1, Rel1Prev
            MOV [R1], R0

            MOV R1, FlagRel2
            MOV [R1], R0
            MOV R1, Rel2Prev
            MOV [R1], R0

            MOV R0, N_FANT
            MOV R1, NumFantasmas
            MOV [R1], R0

            ; pacman
            MOV R0, PAC_INIT_X
            MOV R1, PacX
            MOV [R1], R0
            MOV R0, PAC_INIT_Y
            MOV R1, PacY
            MOV [R1], R0
            MOV R0, 0
            MOV R1, PacDX
            MOV [R1], R0
            MOV R1, PacDY
            MOV [R1], R0

            ; objetos
            MOV R0, 0
            MOV R1, ObjTL
            MOV [R1], R0
            MOV R1, ObjTR
            MOV [R1], R0
            MOV R1, ObjBL
            MOV [R1], R0
            MOV R1, ObjBR
            MOV [R1], R0
            MOV R0, 4
            MOV R1, ObjRestantes
            MOV [R1], R0

            ; fantasmas (com delay aleatório simples)
            CALL InitFantasmas

            ; ecrã
            CALL LimparEcra
            CALL DesenhaParedes
            CALL DesenhaCaixa
            CALL DesenhaObjetos
            CALL DesenhaPac

            ; mostra displays
            CALL AtualizaDisplays
            RET

InitFantasmas:
            PUSH R1

            PUSH R2
            PUSH R3

            MOV R1, 0
            MOV R0, FantTickDiv
            MOV [R0], R1

            ; centro da caixa para spawn (canto sup esq do sprite 3x3)
            ; spawnX = BOX_X + (BOX_W/2) - 1
            MOV R2, BOX_X
            MOV R0, BOX_W
            SHR R0, 1
            ADD R2, R0
            SUB R2, 1
            ; spawnY = BOX_Y + (BOX_H/2) - 1
            MOV R3, BOX_Y
            MOV R0, BOX_H
            SHR R0, 1
            ADD R3, R0
            SUB R3, 1

            ; fant 0
            MOV R0, F0_X
            MOV [R0], R2
            MOV R0, F0_Y
            MOV [R0], R3
            MOV R1, 0
            MOV R0, F0_EST
            MOV [R0], R1
            MOV R0, F0_SAI
            MOV [R0], R1
            MOV R1, RandomCounter
            MOV R1, [R1]
            MOV R0, 0007H
            AND R1, R0
            MOV R0, 4
            ADD R1, R0
            MOV R0, F0_DELAY
            MOV [R0], R1

            ; fant 1
            MOV R0, F1_X
            MOV [R0], R2
            MOV R0, F1_Y
            MOV [R0], R3
            MOV R1, 0
            MOV R0, F1_EST
            MOV [R0], R1
            MOV R0, F1_SAI
            MOV [R0], R1
            MOV R1, RandomCounter
            MOV R1, [R1]
            SHR R1, 2
            MOV R0, 0007H
            AND R1, R0
            MOV R0, 6
            ADD R1, R0
            MOV R0, F1_DELAY
            MOV [R0], R1

            ; fant 2
            MOV R0, F2_X
            MOV [R0], R2
            MOV R0, F2_Y
            MOV [R0], R3
            MOV R1, 0
            MOV R0, F2_EST
            MOV [R0], R1
            MOV R0, F2_SAI
            MOV [R0], R1
            MOV R1, RandomCounter
            MOV R1, [R1]
            SHR R1, 4
            MOV R0, 0007H
            AND R1, R0
            MOV R0, 8
            ADD R1, R0
            MOV R0, F2_DELAY
            MOV [R0], R1

            ; fant 3
            MOV R0, F3_X
            MOV [R0], R2
            MOV R0, F3_Y
            MOV [R0], R3
            MOV R1, 0
            MOV R0, F3_EST
            MOV [R0], R1
            MOV R0, F3_SAI
            MOV [R0], R1
            MOV R1, RandomCounter
            MOV R1, [R1]
            SHR R1, 6
            MOV R0, 0007H
            AND R1, R0
            MOV R0, 10
            ADD R1, R0
            MOV R0, F3_DELAY
            MOV [R0], R1

            POP R3
            POP R2
            POP R1
            RET

; ============================================================
; PROCESSO PAC-MAN
; - Direção por tecla evento
; - Movimento com verificação de posição
; ============================================================
Processo_PacMan:
            PUSH R1
            PUSH R2
            PUSH R3

            MOV R0, EstadoJogo
            MOV R0, [R0]
            MOV R3, JOGO_ATIVO
            CMP R0, R3
            JNZ FimPac

            MOV R1, TeclaRaw
            MOV R1, [R1]
            ; só altera direção quando existe tecla (evita TeclaRaw=KEY_LEFT por bug/ruído)
            MOV R0, 0
            NOT R0
            CMP R1, R0
            JZ  PacSemTecla
            CALL DirecaoPac
PacSemTecla:

            ; calcula nova posição
            MOV R2, PacX
            MOV R2, [R2]
            MOV R0, PacDX
            MOV R0, [R0]
            ADD R2, R0
            MOV R3, PacY
            MOV R3, [R3]
            MOV R0, PacDY
            MOV R0, [R0]
            ADD R3, R0

            ; valida
            MOV R1, R2
            MOV R2, R3
            CALL PosicaoValida
            CMP R0, 1
            JNZ SoObjetos

            ; aplica
            CALL ApagaPac
            MOV R3, PacX
            MOV [R3], R1
            MOV R3, PacY
            MOV [R3], R2
            CALL DesenhaPac

SoObjetos:
            CALL VerificaObjetos

FimPac:
            POP R3
            POP R2
            POP R1
            RET

; ------------------------------------------------------------
; DirecaoPac
; Entrada: R1 = tecla evento
; Saída: PacDX/PacDY
; ------------------------------------------------------------
DirecaoPac:
            ; default: não altera se tecla sem função

            PUSH R3

            MOV R3, KEY_UP
            CMP R1, R3
            JNZ TUpRight
            MOV R0, 0
            MOV R2, PacDX
            MOV [R2], R0
            MOV R0, 0
            NOT R0
            MOV R2, PacDY
            MOV [R2], R0
            JMP FimDir

TUpRight:
            MOV R3, KEY_UP_RIGHT
            CMP R1, R3
            JNZ TRight
            MOV R0, 1
            MOV R2, PacDX
            MOV [R2], R0
            MOV R0, 0
            NOT R0
            MOV R2, PacDY
            MOV [R2], R0
            JMP FimDir

TRight:
            MOV R3, KEY_RIGHT
            CMP R1, R3
            JNZ TDownRight
            MOV R0, 1
            MOV R2, PacDX
            MOV [R2], R0
            MOV R0, 0
            MOV R2, PacDY
            MOV [R2], R0
            JMP FimDir

TDownRight:
            MOV R3, KEY_DOWN_RIGHT
            CMP R1, R3
            JNZ TDown
            MOV R0, 1
            MOV R2, PacDX
            MOV [R2], R0
            MOV R2, PacDY
            MOV [R2], R0
            JMP FimDir

TDown:
            MOV R3, KEY_DOWN
            CMP R1, R3
            JNZ TDownLeft
            MOV R0, 0
            MOV R2, PacDX
            MOV [R2], R0
            MOV R0, 1
            MOV R2, PacDY
            MOV [R2], R0
            JMP FimDir

TDownLeft:
            MOV R3, KEY_DOWN_LEFT
            CMP R1, R3
            JNZ TLeft
            MOV R0, 0
            NOT R0
            MOV R2, PacDX
            MOV [R2], R0
            MOV R0, 1
            MOV R2, PacDY
            MOV [R2], R0
            JMP FimDir

TLeft:
            MOV R3, KEY_LEFT
            CMP R1, R3
            JNZ TUpLeft
            MOV R0, 0
            NOT R0
            MOV R2, PacDX
            MOV [R2], R0
            MOV R0, 0
            MOV R2, PacDY
            MOV [R2], R0
            JMP FimDir

TUpLeft:
            MOV R3, KEY_UP_LEFT
            CMP R1, R3
            JNZ FimDir
            MOV R0, 0
            NOT R0
            MOV R2, PacDX
            MOV [R2], R0
            MOV R2, PacDY
            MOV [R2], R0

FimDir:
            POP R3
            RET

; ============================================================
; PROCESSO FANTASMAS
; - Usa FlagRel1 (tick) e divisor para controlar período
; - Spawns com delay aleatório
; - Saída inicial: sobe 4 pixeis
; - Depois persegue reduzindo diferença em X e Y
; - Não reentra na caixa central
; ============================================================
Processo_Fantasmas:
            PUSH R1
            PUSH R2

            MOV R0, EstadoJogo
            MOV R0, [R0]
            MOV R1, JOGO_ATIVO
            CMP R0, R1
            JNZ FimFantProc

            MOV R0, FlagRel1
            MOV R0, [R0]
            MOV R2, 1
            CMP R0, R2
            JNZ FimFantProc
            MOV R0, 0
            MOV R1, FlagRel1
            MOV [R1], R0

            ; 1) a cada tick, avança apenas o spawn (decrementa delays e ativa quando chega a 0)
            MOV R8, 0
            CALL AtualizaFant0
            MOV R0, EstadoJogo
            MOV R0, [R0]
            MOV R1, JOGO_ATIVO
            CMP R0, R1
            JNZ FimFantProc
            CALL AtualizaFant1
            MOV R0, EstadoJogo
            MOV R0, [R0]
            MOV R1, JOGO_ATIVO
            CMP R0, R1
            JNZ FimFantProc
            CALL AtualizaFant2
            MOV R0, EstadoJogo
            MOV R0, [R0]
            MOV R1, JOGO_ATIVO
            CMP R0, R1
            JNZ FimFantProc
            CALL AtualizaFant3
            MOV R0, EstadoJogo
            MOV R0, [R0]
            MOV R1, JOGO_ATIVO
            CMP R0, R1
            JNZ FimFantProc

            ; divisor
            MOV R1, FantTickDiv
            MOV R1, [R1]
            ADD R1, 1
            MOV R0, FantTickDiv
            MOV [R0], R1
            MOV R2, FANT_TICKS_POR_MOV
            CMP R1, R2
            JNZ FimFantProc
            MOV R1, 0
            MOV R0, FantTickDiv
            MOV [R0], R1

            ; 2) quando chega ao período, move (sair/perseguir)
            MOV R8, 1
            CALL AtualizaFant0
            MOV R0, EstadoJogo
            MOV R0, [R0]
            MOV R1, JOGO_ATIVO
            CMP R0, R1
            JNZ FimFantProc
            CALL AtualizaFant1
            MOV R0, EstadoJogo
            MOV R0, [R0]
            MOV R1, JOGO_ATIVO
            CMP R0, R1
            JNZ FimFantProc
            CALL AtualizaFant2
            MOV R0, EstadoJogo
            MOV R0, [R0]
            MOV R1, JOGO_ATIVO
            CMP R0, R1
            JNZ FimFantProc
            CALL AtualizaFant3
            MOV R0, EstadoJogo
            MOV R0, [R0]
            MOV R1, JOGO_ATIVO
            CMP R0, R1
            JNZ FimFantProc

FimFantProc:
            POP R2
            POP R1
            RET

AtualizaFant0:
            PUSH R1
            MOV R1, NumFantasmas
            MOV R1, [R1]
            MOV R0, 1
            CMP R1, R0
            JN  F0Fim
            MOV R1, F0_X
            CALL AtualizaFantasma
F0Fim:
            POP R1
            RET

AtualizaFant1:
            PUSH R1
            MOV R1, NumFantasmas
            MOV R1, [R1]
            MOV R0, 2
            CMP R1, R0
            JN  F1Fim
            MOV R1, F1_X
            CALL AtualizaFantasma
F1Fim:
            POP R1
            RET

; ------------------------------------------------------------
; AtualizaFantasma
; Entrada: R1 = endereço base do fantasma (X)
; Estados: 0=INATIVO (a contar delay), 1=A_SAIR, 2=ATIVO
; ------------------------------------------------------------
AtualizaFantasma:
            PUSH R1
            PUSH R2
            PUSH R3
            PUSH R4
            PUSH R5
            PUSH R6
            PUSH R7
            PUSH R8

            ; R6 = base
            MOV R6, R1

            ; lê estado
            MOV R7, R6
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 0
            JZ  AF_EstZero
            JMP TestaSair

AF_EstZero:

            ; INATIVO: decrementa delay até 0
            MOV R7, R6
            MOV R0, OFF_DELAY
            ADD R7, R0
            MOV R2, [R7]
            CMP R2, 0
            JZ  AtivaSpawn
            SUB R2, 1
            MOV [R7], R2
            JMP AFim

AtivaSpawn:
            ; só ativa se a posição de spawn não estiver ocupada por outro fantasma ativo
            ; (senão, fica INATIVO e tenta no próximo tick)
            MOV R7, R6
            MOV R0, OFF_X
            ADD R7, R0
            MOV R4, [R7]          ; spawnX (atual)
            MOV R7, R6
            MOV R0, OFF_Y
            ADD R7, R0
            MOV R5, [R7]          ; spawnY (atual)

            ; também bloqueia enquanto a saída (topo da caixa) estiver ocupada
            ; exitY = BOX_Y - 3 (sprite 3x3 fora da caixa)
            MOV R2, BOX_Y
            SUB R2, 3             ; exitY

            ; se existir algum fantasma (≠ este) ainda A_SAIR, não deixa spawnear outro
            ; para evitar sobreposição dentro/na saída da caixa
            MOV R7, F0_X
            CMP R6, R7
            JZ  SpawnCheckF1State
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 1
            JNZ SpawnCheckF1State
            JMP SpawnBloqueado

SpawnCheckF1State:
            MOV R7, F1_X
            CMP R6, R7
            JZ  SpawnCheckF2State
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 1
            JNZ SpawnCheckF2State
            JMP SpawnBloqueado

SpawnCheckF2State:
            MOV R7, F2_X
            CMP R6, R7
            JZ  SpawnCheckF3State
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 1
            JNZ SpawnCheckF3State
            JMP SpawnBloqueado

SpawnCheckF3State:
            MOV R7, F3_X
            CMP R6, R7
            JZ  SpawnExitYCheckF0
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 1
            JNZ SpawnExitYCheckF0
            JMP SpawnBloqueado

            ; se existir algum fantasma (≠ este) ainda colado no topo da caixa (Y==exitY),
            ; não deixa spawnear outro
            ; (exitY já está em R2)
SpawnExitYCheckF0:
            MOV R7, F0_X
            CMP R6, R7
            JZ  SpawnExitYCheckF1
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 0
            JZ  SpawnExitYCheckF1
            MOV R7, F0_Y
            MOV R1, [R7]
            CMP R1, R2
            JNZ SpawnExitYCheckF1
            JMP SpawnBloqueado

SpawnExitYCheckF1:
            MOV R7, F1_X
            CMP R6, R7
            JZ  SpawnExitYCheckF2
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 0
            JZ  SpawnExitYCheckF2
            MOV R7, F1_Y
            MOV R1, [R7]
            CMP R1, R2
            JNZ SpawnExitYCheckF2
            JMP SpawnBloqueado

SpawnExitYCheckF2:
            MOV R7, F2_X
            CMP R6, R7
            JZ  SpawnExitYCheckF3
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 0
            JZ  SpawnExitYCheckF3
            MOV R7, F2_Y
            MOV R1, [R7]
            CMP R1, R2
            JNZ SpawnExitYCheckF3
            JMP SpawnBloqueado

SpawnExitYCheckF3:
            MOV R7, F3_X
            CMP R6, R7
            JZ  CheckF0
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 0
            JZ  CheckF0
            MOV R7, F3_Y
            MOV R1, [R7]
            CMP R1, R2
            JNZ CheckF0
            JMP SpawnBloqueado

CheckF0:
            ; check F0
            MOV R7, F0_X
            CMP R6, R7
            JZ  CheckF1
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 0
            JZ  CheckF1
            MOV R7, F0_X
            MOV R1, [R7]
            CMP R1, R4
            JNZ CheckF1
            MOV R7, F0_Y
            MOV R1, [R7]
            CMP R1, R5
            JNZ CheckF1
            JMP SpawnBloqueado

CheckF1:
            MOV R7, F1_X
            CMP R6, R7
            JZ  CheckF2
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 0
            JZ  CheckF2
            MOV R7, F1_X
            MOV R1, [R7]
            CMP R1, R4
            JNZ CheckF2
            MOV R7, F1_Y
            MOV R1, [R7]
            CMP R1, R5
            JNZ CheckF2
            JMP SpawnBloqueado

CheckF2:
            MOV R7, F2_X
            CMP R6, R7
            JZ  CheckF3
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 0
            JZ  CheckF3
            MOV R7, F2_X
            MOV R1, [R7]
            CMP R1, R4
            JNZ CheckF3
            MOV R7, F2_Y
            MOV R1, [R7]
            CMP R1, R5
            JNZ CheckF3
            JMP SpawnBloqueado

CheckF3:
            MOV R7, F3_X
            CMP R6, R7
            JZ  StartExitCheck
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 0
            JZ  StartExitCheck
            MOV R7, F3_X
            MOV R1, [R7]
            CMP R1, R4
            JNZ StartExitCheck
            MOV R7, F3_Y
            MOV R1, [R7]
            CMP R1, R5
            JNZ StartExitCheck
            JMP SpawnBloqueado

StartExitCheck:
            ; saída: (spawnX, BOX_Y-3)
            MOV R2, BOX_Y
            SUB R2, 3             ; exitY
            ; usa R4 como spawnX
            JMP CheckExitF0

CheckExitF0:
            MOV R7, F0_X
            CMP R6, R7
            JZ  CheckExitF1
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 0
            JZ  CheckExitF1
            MOV R7, F0_X
            MOV R1, [R7]
            CMP R1, R4
            JNZ CheckExitF1
            MOV R7, F0_Y
            MOV R1, [R7]
            CMP R1, R2
            JNZ CheckExitF1
            JMP SpawnBloqueado

CheckExitF1:
            MOV R7, F1_X
            CMP R6, R7
            JZ  CheckExitF2
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 0
            JZ  CheckExitF2
            MOV R7, F1_X
            MOV R1, [R7]
            CMP R1, R4
            JNZ CheckExitF2
            MOV R7, F1_Y
            MOV R1, [R7]
            CMP R1, R2
            JNZ CheckExitF2
            JMP SpawnBloqueado

CheckExitF2:
            MOV R7, F2_X
            CMP R6, R7
            JZ  CheckExitF3
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 0
            JZ  CheckExitF3
            MOV R7, F2_X
            MOV R1, [R7]
            CMP R1, R4
            JNZ CheckExitF3
            MOV R7, F2_Y
            MOV R1, [R7]
            CMP R1, R2
            JNZ CheckExitF3
            JMP SpawnBloqueado

CheckExitF3:
            MOV R7, F3_X
            CMP R6, R7
            JZ  DoSpawn
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R1, [R7]
            CMP R1, 0
            JZ  DoSpawn
            MOV R7, F3_X
            MOV R1, [R7]
            CMP R1, R4
            JNZ DoSpawn
            MOV R7, F3_Y
            MOV R1, [R7]
            CMP R1, R2
            JNZ DoSpawn
            JMP SpawnBloqueado

SpawnBloqueado:
            ; posição de spawn ocupada: rearmar delay para voltar a tentar depois
            MOV R7, R6
            MOV R0, OFF_DELAY
            ADD R7, R0
            MOV R1, RandomCounter
            MOV R1, [R1]
            MOV R0, 0007H
            AND R1, R0
            MOV R0, 2
            ADD R1, R0
            MOV [R7], R1
            JMP AFim

DoSpawn:
            ; escreve coordenadas de spawn (já calculadas em R4/R5)
            MOV R7, R6
            MOV R0, OFF_X
            ADD R7, R0
            MOV [R7], R4
            MOV R7, R6
            MOV R0, OFF_Y
            ADD R7, R0
            MOV [R7], R5
            ; ativa e desenha dentro da caixa
            MOV R7, R6
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R0, 1
            MOV [R7], R0
            MOV R7, R6
            MOV R0, OFF_SAI
            ADD R7, R0
            MOV R0, 0
            MOV [R7], R0
            CALL DesenhaFantasmaBase
            JMP AFim

TestaSair:
            ; Se estamos só a tratar spawn (R8=0), ainda assim deixa a fase A_SAIR
            ; avançar em todos os ticks para o fantasma sair da caixa rapidamente.
            CMP R8, 0
            JNZ TestaSairGo
            CMP R1, 1
            JZ  EstadoASair
            JMP AFim

TestaSairGo:
            CMP R1, 1
            JNZ EstadoAtivo

EstadoASair:

            ; A_SAIR: sobe 1 pixel por atualização, durante 4 passos
            CALL ApagaFantasmaBase

            MOV R7, R6
            MOV R0, OFF_Y
            ADD R7, R0
            MOV R2, [R7]
            SUB R2, 1
            MOV [R7], R2

            MOV R7, R6
            MOV R0, OFF_SAI
            ADD R7, R0
            MOV R3, [R7]
            ADD R3, 1
            MOV [R7], R3
            MOV R5, FANT_SAI_PASSOS
            CMP R3, R5
            JNZ DesenhaESai

            ; após 4 passos, garante que fica completamente fora da caixa
            ; y = BOX_Y - 3 (sprite 3x3)
            MOV R7, R6
            MOV R0, OFF_Y
            ADD R7, R0
            MOV R2, BOX_Y
            SUB R2, 3
            MOV [R7], R2

            ; tenta desocupar a saída: move 1 para a esquerda/direita se possível
            MOV R7, R6
            MOV R0, OFF_X
            ADD R7, R0
            MOV R1, [R7]          ; x atual
            MOV R10, R1
            MOV R7, R6
            MOV R0, OFF_Y
            ADD R7, R0
            MOV R2, [R7]          ; y atual (já fora da caixa)

            MOV R0, RandomCounter
            MOV R0, [R0]
            MOV R3, 0001H
            AND R0, R3
            CMP R0, 0
            JZ  TryRight

TryLeft:
            MOV R1, R10
            SUB R1, 1
            CALL PosicaoValida
            CMP R0, 1
            JNZ TryRight
            CALL OcupadoPorOutroFantasma
            CMP R0, 1
            JZ  TryRight
            JMP DoShift

TryRight:
            MOV R1, R10
            ADD R1, 1
            CALL PosicaoValida
            CMP R0, 1
            JNZ SkipShift
            CALL OcupadoPorOutroFantasma
            CMP R0, 1
            JZ  SkipShift

DoShift:
            MOV R7, R6
            MOV R0, OFF_X
            ADD R7, R0
            MOV [R7], R1

SkipShift:

            ; passou a ATIVO
            MOV R7, R6
            MOV R0, OFF_EST
            ADD R7, R0
            MOV R0, 2
            MOV [R7], R0

            MOV R7, R6
            MOV R0, OFF_SAI
            ADD R7, R0
            MOV R0, RandomCounter
            MOV R0, [R0]
            MOV [R7], R0

            ; ao passar a ATIVO, faz já 1 passo de perseguição (não espera pelo período)
            MOV R8, 1
            JMP EstadoAtivo

DesenhaESai:
            CALL DesenhaFantasmaBase
            CALL VerColisaoFantasmaBase
            JMP AFim

EstadoAtivo:
            ; ATIVO: persegue (reduz diferença em X e Y)
            CALL ApagaFantasmaBase

            ; calcula deltaX = sinal((PacX+1) - (FantX+1)) => sinal(PacX - FantX)
            MOV R2, PacX
            MOV R2, [R2]
            MOV R7, R6
            MOV R0, OFF_X
            ADD R7, R0
            MOV R3, [R7]
            SUB R2, R3
            MOV R1, R2
            CALL Sinal
            MOV R4, R1          ; dx

            ; deltaY
            MOV R2, PacY
            MOV R2, [R2]
            MOV R7, R6
            MOV R0, OFF_Y
            ADD R7, R0
            MOV R3, [R7]
            SUB R2, R3
            MOV R1, R2
            CALL Sinal
            MOV R5, R1          ; dy

            CMP R5, 1
            JNZ SemTopoCaixa

            MOV R7, R6
            MOV R0, OFF_Y
            ADD R7, R0
            MOV R2, [R7]
            MOV R0, BOX_Y
            SUB R0, 3
            CMP R2, R0
            JNZ SemTopoCaixa

            MOV R7, R6
            MOV R0, OFF_X
            ADD R7, R0
            MOV R1, [R7]
            ADD R2, 1
            CALL PosicaoValida
            CMP R0, 1
            JZ  SemTopoCaixa

            MOV R7, R6
            MOV R0, OFF_SAI
            ADD R7, R0
            MOV R0, [R7]
            MOV R1, 0001H
            AND R0, R1
            CMP R0, 0
            JNZ DesviaEsqTopo
            MOV R4, 1
            MOV R5, 0
            JMP SemRand
DesviaEsqTopo:
            MOV R4, 0
            NOT R4
            MOV R5, 0
            JMP SemRand

SemTopoCaixa:

            ; aleatoriedade controlada: quando dá para mexer em 45° (dx!=0 e dy!=0),
            ; às vezes escolhe mexer só num eixo para evitar caminhos idênticos.
            CMP R4, 0
            JZ  SemRand
            CMP R5, 0
            JZ  SemRand

            MOV R7, R6
            MOV R0, OFF_SAI
            ADD R7, R0
            MOV R0, [R7]
            ADD R0, 1
            MOV [R7], R0

            MOV R1, 0003H
            AND R0, R1
            CMP R0, 0
            JZ  SemRand
            CMP R0, 1
            JNZ RandSoY
            MOV R5, 0           ; só X
            JMP SemRand
RandSoY:
            MOV R4, 0           ; só Y

SemRand:
            ; nova posição candidata
            MOV R7, R6
            MOV R0, OFF_X
            ADD R7, R0
            MOV R2, [R7]          ; origX
            MOV R9, R2
            ADD R2, R4            ; candX
            MOV R7, R6
            MOV R0, OFF_Y
            ADD R7, R0
            MOV R3, [R7]          ; origY
            MOV R10, R3
            ADD R3, R5            ; candY

            ; valida posição mas proíbe reentrada na caixa
            MOV R1, R2
            MOV R2, R3
            CALL PosicaoValida
            CMP R0, 1
            JZ  AplicaMov

            ; fallback 1: tenta mover só em X
            CMP R4, 0
            JZ  FallbackSoY
            MOV R1, R9
            ADD R1, R4
            MOV R2, R10
            CALL PosicaoValida
            CMP R0, 1
            JZ  AplicaMov

            ; fallback 2: tenta mover só em Y
FallbackSoY:
            CMP R5, 0
            JZ  FallbackLateral
            MOV R1, R9
            MOV R2, R10
            ADD R2, R5
            CALL PosicaoValida
            CMP R0, 1
            JZ  AplicaMov

            ; fallback 3: se dx=0 (alinhado em X) e não dá para ir em Y,
            ; tenta um passo lateral para contornar a caixa/obstáculo
FallbackLateral:
            CMP R4, 0
            JNZ Mantem
            MOV R1, R9
            ADD R1, 1
            MOV R2, R10
            CALL PosicaoValida
            CMP R0, 1
            JZ  AplicaMov
            MOV R1, R9
            SUB R1, 1
            MOV R2, R10
            CALL PosicaoValida
            CMP R0, 1
            JZ  AplicaMov
            JMP Mantem

AplicaMov:

            CALL OcupadoPorOutroFantasma
            CMP R0, 1
            JZ  Mantem

            ; aplica movimento
            MOV R7, R6
            MOV R0, OFF_X
            ADD R7, R0
            MOV [R7], R1
            MOV R7, R6
            MOV R0, OFF_Y
            ADD R7, R0
            MOV [R7], R2
            JMP DesenhaAtivo

Mantem:
            ; se inválida, não move (mantém coordenadas)

DesenhaAtivo:
            CALL DesenhaFantasmaBase
            CALL VerColisaoFantasmaBase

AFim:
            POP R8
            POP R7
            POP R6
            POP R5
            POP R4
            POP R3
            POP R2
            POP R1
            RET

Sinal:
            CMP R1, 0
            JZ  SinalZero
            JN  SinalNeg
            MOV R1, 1
            RET

SinalZero:
            MOV R1, 0
            RET

SinalNeg:
            MOV R1, 0
            NOT R1
            RET

OcupadoPorOutroFantasma:
            PUSH R3
            PUSH R4
            PUSH R5
            PUSH R7

            MOV R0, 0

            MOV R7, F0_X
            CMP R6, R7
            JZ  OPF_CheckF1
            MOV R3, F0_EST
            MOV R3, [R3]
            CMP R3, 0
            JZ  OPF_CheckF1
            MOV R3, [R7]
            CMP R3, R1
            JNZ OPF_CheckF1
            MOV R3, F0_Y
            MOV R3, [R3]
            CMP R3, R2
            JNZ OPF_CheckF1
            MOV R0, 1
            JMP OPF_Done

OPF_CheckF1:
            MOV R7, F1_X
            CMP R6, R7
            JZ  OPF_CheckF2
            MOV R3, F1_EST
            MOV R3, [R3]
            CMP R3, 0
            JZ  OPF_CheckF2
            MOV R3, [R7]
            CMP R3, R1
            JNZ OPF_CheckF2
            MOV R3, F1_Y
            MOV R3, [R3]
            CMP R3, R2
            JNZ OPF_CheckF2
            MOV R0, 1
            JMP OPF_Done

OPF_CheckF2:
            MOV R7, F2_X
            CMP R6, R7
            JZ  OPF_CheckF3
            MOV R3, F2_EST
            MOV R3, [R3]
            CMP R3, 0
            JZ  OPF_CheckF3
            MOV R3, [R7]
            CMP R3, R1
            JNZ OPF_CheckF3
            MOV R3, F2_Y
            MOV R3, [R3]
            CMP R3, R2
            JNZ OPF_CheckF3
            MOV R0, 1
            JMP OPF_Done

OPF_CheckF3:
            MOV R7, F3_X
            CMP R6, R7
            JZ  OPF_Done
            MOV R3, F3_EST
            MOV R3, [R3]
            CMP R3, 0
            JZ  OPF_Done
            MOV R3, [R7]
            CMP R3, R1
            JNZ OPF_Done
            MOV R3, F3_Y
            MOV R3, [R3]
            CMP R3, R2
            JNZ OPF_Done
            MOV R0, 1

OPF_Done:
            POP R7
            POP R5
            POP R4
            POP R3
            RET

; ============================================================
; ROTINAS DE JOGO: objetos, vitória, colisão
; ============================================================
VerificaObjetos:
            PUSH R1
            PUSH R2
            PUSH R4

            ; Considera "centro" como PacX+1, PacY+1 (sprite 3x3)
            MOV R1, PacX
            MOV R1, [R1]
            ADD R1, 1
            MOV R2, PacY
            MOV R2, [R2]
            ADD R2, 1

            ; cantos alvo (centros) para objetos 3x3 desenhados em (2,1), (27,1), (2,28), (27,28):
            ; centros: (3,2), (28,2), (3,29), (28,29)
            ; TL
            MOV R4, 3
            CMP R1, R4
            JNZ TObjTR
            MOV R4, 2
            CMP R2, R4
            JNZ TObjTR
            MOV R3, ObjTL
            MOV R0, [R3]
            CMP R0, 1
            JZ  TObjTR
            MOV R0, 1
            MOV [R3], R0
            MOV R3, ObjRestantes
            MOV R0, [R3]
            MOV R4, 1
            SUB R0, R4
            MOV [R3], R0

TObjTR:
            MOV R4, 28
            CMP R1, R4
            JNZ TObjBL
            MOV R4, 2
            CMP R2, R4
            JNZ TObjBL
            MOV R3, ObjTR
            MOV R0, [R3]
            CMP R0, 1
            JZ  TObjBL
            MOV R0, 1
            MOV [R3], R0
            MOV R3, ObjRestantes
            MOV R0, [R3]
            MOV R4, 1
            SUB R0, R4
            MOV [R3], R0

TObjBL:
            MOV R4, 3
            CMP R1, R4
            JNZ TObjBR
            MOV R4, 29
            CMP R2, R4
            JNZ TObjBR
            MOV R3, ObjBL
            MOV R0, [R3]
            CMP R0, 1
            JZ  TObjBR
            MOV R0, 1
            MOV [R3], R0
            MOV R3, ObjRestantes
            MOV R0, [R3]
            MOV R4, 1
            SUB R0, R4
            MOV [R3], R0

TObjBR:
            MOV R4, 28
            CMP R1, R4
            JNZ VerVitoria
            MOV R4, 29
            CMP R2, R4
            JNZ VerVitoria
            MOV R3, ObjBR
            MOV R0, [R3]
            CMP R0, 1
            JZ  VerVitoria
            MOV R0, 1
            MOV [R3], R0
            MOV R3, ObjRestantes
            MOV R0, [R3]
            MOV R4, 1
            SUB R0, R4
            MOV [R3], R0

VerVitoria:
            MOV R3, ObjRestantes
            MOV R0, [R3]
            CMP R0, 0
            JNZ FimVerObj
            MOV R0, JOGO_VITORIA
            MOV R3, EstadoJogo
            MOV [R3], R0
            CALL LimparEcra

FimVerObj:
            POP R4
            POP R2
            POP R1
            RET

; ============================================================
; POSIÇÃO VÁLIDA
; Entrada: R1=X, R2=Y (canto sup esq do sprite 3x3)
; Saída: R0=1 válida, R0=0 inválida
; ============================================================
PosicaoValida:
            PUSH R3
            ; Limites para sprite 3x3: x em [1..28], y em [1..28]
            CMP R1, 1
            JN  Invalida
            MOV R3, 28
            CMP R3, R1
            JN  Invalida

            CMP R2, 1
            JN  Invalida
            MOV R3, 28
            CMP R3, R2
            JN  Invalida

            ; Proíbe caixa central: bloqueia qualquer overlap do sprite 3x3 com a caixa
            ; overlap se: (x <= boxRight) && (x+2 >= boxLeft) && (y <= boxBottom) && (y+2 >= boxTop)
            MOV R3, BOX_X
            MOV R0, BOX_W
            ADD R0, R3
            SUB R0, 1              ; boxRight
            CMP R0, R1
            JN  Valida             ; x > boxRight => sem overlap
            MOV R0, R1
            ADD R0, 2              ; x+2
            CMP R0, R3
            JN  Valida             ; x+2 < boxLeft => sem overlap

            MOV R3, BOX_Y
            MOV R0, BOX_H
            ADD R0, R3
            SUB R0, 1              ; boxBottom
            CMP R0, R2
            JN  Valida             ; y > boxBottom => sem overlap
            MOV R0, R2
            ADD R0, 2              ; y+2
            CMP R0, R3
            JN  Valida             ; y+2 < boxTop => sem overlap

            ; se chegou aqui, há overlap com a caixa
            JMP Invalida

Invalida:
            MOV R0, 0
            POP R3
            RET

Valida:
            MOV R0, 1
            POP R3
            RET

; ============================================================
; INTERRUPÇÕES (não fazer lógica pesada aqui)
; ============================================================
ISR_Relogio1:
            PUSH R0
            PUSH R1
            MOV R0, 1
            MOV R1, FlagRel1
            MOV [R1], R0
            POP R1
            POP R0
            RFE

ISR_Dummy:
            RFE

ISR_Relogio2:
            PUSH R0
            PUSH R1
            PUSH R2
            PUSH R3

            ; Congela o tempo quando o jogo terminou (fim ou vitória)
            MOV R2, EstadoJogo
            MOV R2, [R2]
            MOV R3, JOGO_ATIVO
            CMP R2, R3
            JNZ ISR2_SoFlag

            MOV R1, Segundos
            MOV R0, [R1]
            ADD R0, 1

            ; R2 = 100 (sem imediato em CMP)
            MOV R2, 1
            SHL R2, 6          ; 64
            MOV R3, 1
            SHL R3, 5          ; 32
            ADD R2, R3         ; 96
            MOV R3, 4
            ADD R2, R3         ; 100

            CMP R0, R2
            JNZ NoWrap
            MOV R0, 0
NoWrap:
            MOV [R1], R0

ISR2_SoFlag:
            MOV R0, 1
            MOV R1, FlagRel2
            MOV [R1], R0
            POP R3
            POP R2
            POP R1
            POP R0
            RFE

; ============================================================
; DISPLAYS (POUT1: dezenas/unidades em decimal)
; ============================================================
AtualizaDisplays:
            PUSH R1
            PUSH R2
            PUSH R3
            PUSH R4

            MOV R1, Segundos
            MOV R1, [R1]

            ; calcula dezenas e unidades (0..99)
            MOV R2, 0
            MOV R3, 1
Div10Loop:
            MOV R4, 10
            CMP R1, R4
            JN  Div10Done
            SUB R1, R4
            ADD R2, R3
            JMP Div10Loop

Div10Done:
            ; R2=dezenas, R1=unidades
            MOV R3, R2
            SHL R3, 4
            OR  R3, R1
            MOV R2, POUT1
            MOVB [R2], R3

            POP R4
            POP R3
            POP R2
            POP R1
            RET

; ============================================================
; ECRÃ / PIXELS
; IMPORTANTE: PixelScreen é 128 bytes (4 bytes/linha). Um pixel é um bit.
; ============================================================

; ------------------------------------------------------------
; SetPixel
; Entrada: R1=X (0..31), R2=Y(0..31), R3=1 liga, R3=0 desliga
; ------------------------------------------------------------
SetPixel:
            PUSH R0
            PUSH R4
            PUSH R5
            PUSH R6
            PUSH R7

            ; offsetByte = Y*4 + (X/8)
            MOV R4, R2
            SHL R4, 2

            MOV R5, R1
            SHR R5, 3
            ADD R4, R5

            ; converte offset em endereço absoluto do ecrã
            MOV R0, PIXELSCREEN
            ADD R4, R0

            ; mask = 80H >> (X % 8)
            MOV R6, R1
            MOV R0, 0007H
            AND R6, R0
            MOV R7, 80H
MaskShift:
            CMP R6, 0
            JZ  MaskDone
            SHR R7, 1
            SUB R6, 1
            JMP MaskShift
MaskDone:

            ; lê byte
            MOVB R5, [R4]

            CMP R3, 0
            JZ  DoClear

            ; set bit
            OR  R5, R7
            JMP WriteBack

DoClear:
            ; clear bit: R5 = R5 & ~mask
            MOV R6, R7
            NOT R6
            AND R5, R6

WriteBack:
            MOVB [R4], R5

            POP R7
            POP R6
            POP R5
            POP R4
            POP R0
            RET

; ------------------------------------------------------------
; LimparEcra
; ------------------------------------------------------------
LimparEcra:
            PUSH R1
            PUSH R2
            PUSH R0
            PUSH R3

            MOV R1, 0
            MOV R2, PIXELSCREEN
            MOV R3, 0
ClearLoop:
            MOV R0, 128
            CMP R1, R0
            JZ  ClearDone
            MOV R0, R2
            ADD R0, R1
            MOVB [R0], R3
            ADD R1, 1
            JMP ClearLoop

ClearDone:
            POP R3
            POP R0
            POP R2
            POP R1
            RET

; ============================================================
; OBJETOS (TABELAS 3x3)
; ============================================================

; 3x3 Pac-Man (exemplo)
PacMan_Tabela:
            STRING  01H,01H,01H,01H,00H,00H,01H,01H,01H

; 3x3 Fantasma (exemplo)
Fantasma_Tabela:
            STRING  01H,00H,01H,00H,01H,00H,01H,00H,01H

; 3x3 Objecto canto ("+")
Objeto_Tabela:
            STRING  00H,01H,00H,01H,01H,01H,00H,01H,00H

; ------------------------------------------------------------
; DesenhaObjeto3x3
; Entrada: R1=X, R2=Y, R3=ptr tabela WORDs (9)
; ------------------------------------------------------------
DesenhaObjeto3x3:
            PUSH R1
            PUSH R2
            PUSH R3
            PUSH R4
            PUSH R5
            PUSH R6
            PUSH R7

            PUSH R8
            PUSH R9

            MOV R8, R1
            MOV R9, R2

            MOV R6, R3

            MOV R4, 0
DLinha:
            MOV R0, 3
            CMP R4, R0
            JZ  DFim
            MOV R5, 0
DCol:
            MOV R0, 3
            CMP R5, R0
            JZ  DProxLinha

            MOV R7, 0
            MOVB R7, [R6]
            ADD R6, 1
            MOV R0, 0
            CMP R7, R0
            JZ  DSkip

            ; SetPixel(x+col, y+linha, 1)
            MOV R7, R8
            ADD R7, R5
            MOV R0, R9
            ADD R0, R4
            MOV R3, 1
            MOV R1, R7
            MOV R2, R0
            CALL SetPixel
            MOV R1, R8
            MOV R2, R9

DSkip:
            ADD R5, 1
            JMP DCol

DProxLinha:
            ADD R4, 1
            JMP DLinha

DFim:
            POP R9
            POP R8
            POP R7
            POP R6
            POP R5
            POP R4
            POP R3
            POP R2
            POP R1
            RET

; ------------------------------------------------------------
; ApagaObjeto3x3 (apaga retângulo 3x3)
; Entrada: R1=X, R2=Y
; ------------------------------------------------------------
ApagaObjeto3x3:
            PUSH R1
            PUSH R2
            PUSH R4
            PUSH R5
            PUSH R6
            PUSH R7

            PUSH R8
            PUSH R9

            MOV R8, R1
            MOV R9, R2

            MOV R4, 0
ALinha:
            MOV R0, 3
            CMP R4, R0
            JZ  DO3_Fim
            MOV R5, 0
ACol:
            MOV R0, 3
            CMP R5, R0
            JZ  AProxLinha

            MOV R7, R8
            ADD R7, R5
            MOV R0, R9
            ADD R0, R4
            MOV R3, 0
            MOV R1, R7
            MOV R2, R0
            CALL SetPixel
            MOV R1, R8
            MOV R2, R9

            ADD R5, 1
            JMP ACol

AProxLinha:
            ADD R4, 1
            JMP ALinha

DO3_Fim:
            POP R9
            POP R8
            POP R7
            POP R6
            POP R5
            POP R4
            POP R2
            POP R1
            RET

; ------------------------------------------------------------
; Wrappers Pac-Man
; ------------------------------------------------------------
DesenhaPac:
            PUSH R1
            PUSH R2
            PUSH R3
            MOV R0, PacX
            MOV R1, [R0]
            MOV R0, PacY
            MOV R2, [R0]
            MOV R3, PacMan_Tabela
            CALL DesenhaObjeto3x3
            POP R3
            POP R2
            POP R1
            RET

ApagaPac:
            PUSH R1
            PUSH R2
            MOV R0, PacX
            MOV R1, [R0]
            MOV R0, PacY
            MOV R2, [R0]
            CALL ApagaObjeto3x3
            POP R2
            POP R1
            RET

; ------------------------------------------------------------
; Wrappers Fantasma (base em R6 dentro das rotinas)
; ------------------------------------------------------------
DesenhaFantasmaBase:
            PUSH R1
            PUSH R2
            PUSH R3
            PUSH R0
            PUSH R6
            PUSH R7
            MOV R7, R6
            MOV R0, OFF_X
            ADD R7, R0
            MOV R1, [R7]
            MOV R7, R6
            MOV R0, OFF_Y
            ADD R7, R0
            MOV R2, [R7]
            MOV R3, Fantasma_Tabela
            CALL DesenhaObjeto3x3
            POP R7
            POP R6
            POP R0
            POP R3
            POP R2
            POP R1
            RET

ApagaFantasmaBase:
            PUSH R1
            PUSH R2
            PUSH R0
            PUSH R6
            PUSH R7
            MOV R7, R6
            MOV R0, OFF_X
            ADD R7, R0
            MOV R1, [R7]
            MOV R7, R6
            MOV R0, OFF_Y
            ADD R7, R0
            MOV R2, [R7]
            CALL ApagaObjeto3x3
            POP R7
            POP R6
            POP R0
            POP R2
            POP R1
            RET

VerColisaoFantasmaBase:
            PUSH R1
            PUSH R2
            PUSH R3
            PUSH R4
            PUSH R0
            PUSH R6
            PUSH R7

            ; colisão por centro: (X+1,Y+1)
            MOV R1, PacX
            MOV R1, [R1]
            ADD R1, 1
            MOV R2, PacY
            MOV R2, [R2]
            ADD R2, 1

            MOV R7, R6
            MOV R0, OFF_X
            ADD R7, R0
            MOV R3, [R7]
            ADD R3, 1
            MOV R7, R6
            MOV R0, OFF_Y
            ADD R7, R0
            MOV R4, [R7]
            ADD R4, 1

            CMP R1, R3
            JNZ VCFim
            CMP R2, R4
            JNZ VCFim

            MOV R0, JOGO_FIM
            MOV R1, EstadoJogo
            MOV [R1], R0
            CALL LimparEcra

VCFim:
            POP R7
            POP R6
            POP R0
            POP R4
            POP R3
            POP R2
            POP R1
            RET

; ------------------------------------------------------------
; Objetos dos cantos
; ------------------------------------------------------------
DesenhaObjetos:
            PUSH R1
            PUSH R2
            PUSH R3

            ; objetos 3x3 em posições dentro das paredes
            MOV R1, OBJ_INSET_X
            MOV R2, OBJ_INSET_Y
            MOV R3, Objeto_Tabela
            CALL DesenhaObjeto3x3

            MOV R1, 29
            SUB R1, OBJ_INSET_X
            MOV R2, OBJ_INSET_Y
            MOV R3, Objeto_Tabela
            CALL DesenhaObjeto3x3

            MOV R1, OBJ_INSET_X
            MOV R2, 29
            SUB R2, OBJ_INSET_Y
            MOV R3, Objeto_Tabela
            CALL DesenhaObjeto3x3

            MOV R1, 29
            SUB R1, OBJ_INSET_X
            MOV R2, 29
            SUB R2, OBJ_INSET_Y
            MOV R3, Objeto_Tabela
            CALL DesenhaObjeto3x3

            POP R3
            POP R2
            POP R1
            RET

; ============================================================
; PAREDES E CAIXA
; ============================================================
DesenhaParedes:
            PUSH R1
            PUSH R2

            PUSH R4
            PUSH R5

            MOV R4, 31
            MOV R5, 32

            ; linha 0 e 31
            MOV R2, 0
Linha0:
            MOV R1, 0
Col0:
            MOV R3, 1
            CALL SetPixel
            ADD R1, 1
            CMP R1, R5
            JNZ Col0

            MOV R2, 31
            MOV R1, 0
Col31:
            MOV R3, 1
            CALL SetPixel
            ADD R1, 1
            CMP R1, R5
            JNZ Col31

            ; colunas 0 e 31
            MOV R1, 0
            MOV R2, 1
Colunas:
            CMP R2, R4
            JZ  FimParedes
            MOV R3, 1
            CALL SetPixel

            MOV R1, 31
            MOV R3, 1
            CALL SetPixel

            MOV R1, 0
            ADD R2, 1
            JMP Colunas

FimParedes:
            POP R5
            POP R4
            POP R2
            POP R1
            RET

DesenhaCaixa:
            PUSH R1
            PUSH R2
            PUSH R4
            PUSH R5
            PUSH R6
            PUSH R7

            MOV R4, BOX_Y
            MOV R0, BOX_H
            ADD R4, R0
            MOV R5, BOX_X
            MOV R0, BOX_W
            ADD R5, R0

            MOV R2, BOX_Y
LinhaBox:
            CMP R2, R4
            JZ  FimBox
            MOV R1, BOX_X
ColBox:
            CMP R1, R5
            JZ  ProxLinhaBox

            ; desenha apenas o contorno: topo/base/esquerda/direita
            MOV R6, BOX_Y
            CMP R2, R6
            JZ  BoxTopo
            MOV R6, BOX_Y
            MOV R0, BOX_H
            ADD R6, R0
            SUB R6, 1
            CMP R2, R6
            JZ  BoxPix
            MOV R7, BOX_X
            CMP R1, R7
            JZ  BoxPix
            MOV R7, BOX_X
            MOV R0, BOX_W
            ADD R7, R0
            SUB R7, 1
            CMP R1, R7
            JZ  BoxPix
            JMP BoxSkip

BoxTopo:
            ; abertura no topo da caixa (centrada, 3 pixeis)
            ; gap_start = BOX_X + (BOX_W/2) - 1
            ; gap_end   = gap_start + 2
            MOV R6, BOX_X
            MOV R0, BOX_W
            SHR R0, 1
            ADD R6, R0
            SUB R6, 1
            CMP R1, R6
            JN  BoxPix
            ADD R6, 2
            CMP R6, R1
            JN  BoxPix
            JMP BoxSkip

BoxPix:
            MOV R3, 1
            CALL SetPixel
BoxSkip:

            ADD R1, 1
            JMP ColBox

ProxLinhaBox:
            ADD R2, 1
            JMP LinhaBox

FimBox:
            POP R7
            POP R6
            POP R5
            POP R4
            POP R2
            POP R1
            RET
