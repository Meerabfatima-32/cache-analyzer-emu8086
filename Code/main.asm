;==============================================================
; DIRECT-MAPPED AND SET-ASSOCIATIVE CACHE ANALYZER  (emu8086)
; File   : main.asm       Owner: MEMBER 2
; Purpose: menu and integration. OPEN THIS FILE in emu8086.
;          The other files must stay in the same folder.
;
; Flow: trace -> DecodeAddress -> DM_Access / SA_Access
;             -> UpdateStats -> CompareCaches
;==============================================================
org 100h

; Limits used by all modules (array sizes in data.inc match)
MAX_LINES  EQU 64
MAX_TRACE  EQU 64
FILE_MAX   EQU 512
REPORT_MAX EQU 1200

    jmp  start                  ; skip over the data

; emu8086 needs variables defined BEFORE the code that uses them
include 'data.inc'

start:
    call ValidateConfig         ; derive bits/sets from defaults

menuLoop:
    mov  dx, offset msgMenu
    call PrintStr
    call ReadKey                ; AL = key pressed
    call PrintChar
    call NewLine

    cmp  al, '1'
    je   menuConfig
    cmp  al, '2'
    je   menuTrace
    cmp  al, '3'
    je   menuRun
    cmp  al, '4'
    je   menuShow
    cmp  al, '5'
    je   menuCompare
    cmp  al, '6'
    je   menuTime
    cmp  al, '7'
    je   menuSave
    cmp  al, '0'
    je   menuExit
    mov  dx, offset msgBadKey
    call PrintStr
    jmp  menuLoop

menuConfig:
    call GetConfig
    jmp  menuLoop
menuTrace:
    call LoadTrace
    jmp  menuLoop
menuRun:
    cmp  word ptr [traceCount], 0
    je   menuNoTrace
    mov  byte ptr [verbose], 1
    call RunTrace
    call CompareCaches
    jmp  menuLoop
menuShow:
    cmp  byte ptr [hasRun], 0
    je   menuNotRun
    call DM_Display
    call SA_Display
    jmp  menuLoop
menuCompare:
    cmp  byte ptr [hasRun], 0
    je   menuNotRun
    call PrintConfig
    call CompareCaches
    jmp  menuLoop
menuTime:
    cmp  word ptr [traceCount], 0
    je   menuNoTrace
    call TimeRun
    jmp  menuLoop
menuSave:
    cmp  byte ptr [hasRun], 0
    je   menuNotRun
    call SaveReport
    jmp  menuLoop
menuNoTrace:
    mov  dx, offset msgNoTrace
    call PrintStr
    jmp  menuLoop
menuNotRun:
    mov  dx, offset msgNotRun
    call PrintStr
    jmp  menuLoop
menuExit:
    mov  ax, 4C00h
    int  21h

;--------------------------------------------------------------
; RunTrace: sends every trace address through BOTH caches.
; In : [verbose] = 1 to print one table row per access
; Out: dmStats, saStats, cache contents, [hasRun] = 1
;--------------------------------------------------------------
RunTrace PROC
    push ax
    push cx
    push dx
    push si
    push di
    call DM_Init
    call SA_Init
    call ClearStats
    mov  word ptr [rowCount], 0
    cmp  byte ptr [verbose], 0
    je   rtBegin
    mov  dx, offset msgTable
    call PrintStr
rtBegin:
    mov  si, 0                  ; SI = access number (0-based)
rtNext:
    cmp  si, [traceCount]
    jae  rtDone
    mov  di, si
    shl  di, 1                  ; word array
    mov  ax, trace[di]
    mov  [curAddr], ax
    cmp  byte ptr [verbose], 0
    je   rtDirect
    mov  ax, si
    inc  ax
    mov  cx, 3
    call PrintDec
    mov  dx, offset msgGap
    call PrintStr
    mov  ax, [curAddr]
    call PrintHex
rtDirect:
    mov  ax, [curAddr]
    call DM_Access              ; AL = hit, DL = replaced
    mov  di, offset dmStats
    call UpdateStats
    call PrintAccess
    mov  ax, [curAddr]
    call SA_Access              ; AL = hit, DL = replaced
    mov  di, offset saStats
    call UpdateStats
    call PrintAccess
    cmp  byte ptr [verbose], 0
    je   rtSkipRow
    call NewLine
    call PauseRows
rtSkipRow:
    inc  si
    jmp  rtNext
rtDone:
    mov  byte ptr [hasRun], 1
    pop  di
    pop  si
    pop  dx
    pop  cx
    pop  ax
    ret
RunTrace ENDP

;--------------------------------------------------------------
; PrintAccess: prints tag, index, offset and HIT/MISS.
; In : AL = hit, DL = replaced, decTag/decIndex/decOffset
;--------------------------------------------------------------
PrintAccess PROC
    push ax
    push cx
    push dx
    cmp  byte ptr [verbose], 0
    je   paDone
    push ax
    push dx
    mov  dx, offset msgBar
    call PrintStr
    mov  ax, [decTag]
    call PrintHex
    mov  cx, 4
    mov  ax, [decIndex]
    call PrintDec
    mov  ax, [decOffset]
    call PrintDec
    pop  dx
    pop  ax
    cmp  al, 1
    je   paHit
    cmp  dl, 1
    je   paReplaced
    mov  dx, offset msgMiss
    jmp  paPrint
paReplaced:
    mov  dx, offset msgMissR
    jmp  paPrint
paHit:
    mov  dx, offset msgHit
paPrint:
    call PrintStr
paDone:
    pop  dx
    pop  cx
    pop  ax
    ret
PrintAccess ENDP

include 'input.asm'
include 'direct.asm'
include 'setassoc.asm'
include 'stats.asm'
