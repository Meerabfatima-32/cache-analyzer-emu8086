;==============================================================
; File   : stats.asm      Owner: MEMBER 4
; Purpose: counters, hit rate, AMAT, comparison, timing, report
; Record : +0 accesses, +2 hits, +4 misses, +6 replacements
;==============================================================

ClearStats PROC
    push ax
    push bx
    mov  ax, 0
    mov  bx, 0
csNext:
    mov  dmStats[bx], ax
    mov  saStats[bx], ax
    add  bx, 2
    cmp  bx, 8
    jb   csNext
    pop  bx
    pop  ax
    ret
ClearStats ENDP

; UpdateStats: In: DI = record, AL = hit, DL = replaced
UpdateStats PROC
    inc  word ptr [di]
    cmp  al, 1
    jne  usMiss
    inc  word ptr [di+2]
    ret
usMiss:
    inc  word ptr [di+4]
    cmp  dl, 1
    jne  usExit
    inc  word ptr [di+6]
usExit:
    ret
UpdateStats ENDP

;--------------------------------------------------------------
; CalcHitRate: hits * 10000 / accesses, rounded
; In : DI = record      Out: AX = whole percent, DX = hundredths
;--------------------------------------------------------------
CalcHitRate PROC
    push bx
    push cx
    mov  ax, [di+2]
    mov  bx, 10000
    mul  bx                     ; DX:AX = hits * 10000
    mov  cx, [di]
    mov  bx, cx
    shr  bx, 1
    add  ax, bx                 ; + half the divisor = rounding
    adc  dx, 0
    div  cx
    mov  dx, 0
    mov  bx, 100
    div  bx
    pop  cx
    pop  bx
    ret
CalcHitRate ENDP

;--------------------------------------------------------------
; CalcAMAT: hit time + misses * penalty / accesses
; In : DI = record      Out: AX = whole cycles, DX = hundredths
; Fits 16 bits: 64 * 999 = 63936. The hundredths cannot round
; up to 100 because there are at most 64 accesses.
;--------------------------------------------------------------
CalcAMAT PROC
    push bx
    push cx
    mov  ax, [di+4]
    mul  word ptr [cfgPenalty]
    mov  cx, [di]
    div  cx                     ; AX = whole, DX = remainder
    add  ax, [cfgHitTime]
    push ax
    mov  ax, dx
    mov  bx, 100
    mul  bx
    mov  bx, cx
    shr  bx, 1
    add  ax, bx
    mov  dx, 0
    div  cx
    mov  dx, ax
    pop  ax
    pop  cx
    pop  bx
    ret
CalcAMAT ENDP

; PrintFixed: In: AX = whole part, DX = hundredths (0-99)
PrintFixed PROC
    push ax
    push cx
    push dx
    mov  cx, 9
    call PrintDec
    mov  al, '.'
    call PrintChar
    mov  ax, dx
    mov  cl, 10
    div  cl                     ; AL = tens, AH = units
    add  ax, 3030h              ; both to ASCII
    call PrintChar
    mov  al, ah
    call PrintChar
    pop  dx
    pop  cx
    pop  ax
    ret
PrintFixed ENDP

;--------------------------------------------------------------
; CompareCaches: result table and the conclusion.
;--------------------------------------------------------------
CompareCaches PROC
    push ax
    push bx
    push cx
    push dx
    push di
    mov  dx, offset msgCmpTitle
    call PrintStr
    mov  cx, 12
    mov  bx, 0                  ; BX = offset inside the record
ccCounter:
    mov  dx, cmpLabels[bx]
    call PrintStr
    mov  ax, dmStats[bx]
    call PrintDec
    mov  ax, saStats[bx]
    call PrintDec
    call NewLine
    add  bx, 2
    cmp  bx, 8
    jb   ccCounter

    mov  dx, offset msgRate
    call PrintStr
    mov  di, offset dmStats
    call CalcHitRate
    call PrintFixed
    mov  di, offset saStats
    call CalcHitRate
    call PrintFixed
    call NewLine
    mov  dx, offset msgAmat
    call PrintStr
    mov  di, offset dmStats
    call CalcAMAT
    call PrintFixed
    mov  di, offset saStats
    call CalcAMAT
    call PrintFixed
    call NewLine

    mov  ax, [dmStats+2]        ; compare the hits
    cmp  ax, [saStats+2]
    jb   ccSetWins
    ja   ccDirectWins
    mov  dx, offset msgTie
    jmp  ccVerdict
ccSetWins:
    mov  dx, offset msgSetWins
    jmp  ccVerdict
ccDirectWins:
    mov  dx, offset msgDirectWins
ccVerdict:
    call PrintStr
    pop  di
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
CompareCaches ENDP

;--------------------------------------------------------------
; TimeRun: repeats the trace on each cache and counts BIOS
; timer ticks (18.2 per second, about 55 ms each).
;--------------------------------------------------------------
TimeRun PROC
    push ax
    push cx
    push dx
    mov  dx, offset msgAskRepeat
    call PrintStr
    mov  cx, 10
    call ReadNum
    jc   trBad
    cmp  ax, 1
    jb   trBad
    cmp  ax, 99
    ja   trBad
    mov  [timeRuns], ax

    mov  dx, offset msgTimeDM
    call PrintStr
    call DM_Init
    mov  byte ptr [timeCache], 0
    call TimeOne
    mov  dx, offset msgTimeSA
    call PrintStr
    call SA_Init
    mov  byte ptr [timeCache], 1
    call TimeOne

    mov  byte ptr [verbose], 0  ; restore the normal results
    call RunTrace
    jmp  trExit
trBad:
    mov  dx, offset msgBadRepeat
    call PrintStr
trExit:
    pop  dx
    pop  cx
    pop  ax
    ret
TimeRun ENDP

; TimeOne: In: [timeCache] = 0 direct / 1 set-associative
TimeOne PROC
    push ax
    push bx
    push cx
    push dx
    push si
    mov  ah, 0
    int  1Ah                    ; CX:DX = ticks since midnight
    mov  [startTick], dx
    mov  bx, [timeRuns]
toRepeat:
    mov  si, 0
    mov  cx, [traceCount]
toAccess:
    mov  ax, trace[si]
    cmp  byte ptr [timeCache], 0
    jne  toSet
    call DM_Access
    jmp  toNext
toSet:
    call SA_Access
toNext:
    add  si, 2
    dec  cx
    jnz  toAccess
    dec  bx
    jnz  toRepeat
    mov  ah, 0
    int  1Ah
    mov  ax, dx
    sub  ax, [startTick]
    mov  cx, 6
    call PrintDec
    mov  dx, offset msgTicks
    call PrintStr
    pop  si
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
TimeOne ENDP

;--------------------------------------------------------------
; SaveReport: writes configuration and comparison to report.txt
;--------------------------------------------------------------
SaveReport PROC
    push ax
    push bx
    push cx
    push dx
    mov  word ptr [reportLen], 0
    mov  byte ptr [reportMode], 1   ; PrintChar fills the buffer
    call PrintConfig
    call CompareCaches
    mov  byte ptr [reportMode], 0

    mov  ah, 3Ch                ; create file
    mov  cx, 0
    mov  dx, offset reportFile
    int  21h
    jc   srBad
    mov  bx, ax
    mov  ah, 40h                ; write
    mov  cx, [reportLen]
    mov  dx, offset reportBuf
    int  21h
    pushf
    mov  ah, 3Eh                ; close
    int  21h
    popf
    jc   srBad
    mov  dx, offset msgSaved
    jmp  srExit
srBad:
    mov  dx, offset msgNotSaved
srExit:
    call PrintStr
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
SaveReport ENDP
