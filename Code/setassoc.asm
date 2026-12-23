;==============================================================
; File   : setassoc.asm   Owner: MEMBER 3
; Purpose: 2-way / 4-way set-associative cache, LRU or FIFO.
; Layout : line number = set * ways + way
;          saLast = time of last use  (LRU removes the smallest)
;          saLoad = time of loading   (FIFO removes the smallest)
;==============================================================

; SA_Init: marks every line as empty and restarts the clock.
SA_Init PROC
    push ax
    push bx
    mov  word ptr [saClock], 0
    mov  al, 0
    mov  bx, 0
siNext:
    mov  saValid[bx], al
    inc  bx
    cmp  bx, MAX_LINES
    jb   siNext
    pop  bx
    pop  ax
    ret
SA_Init ENDP

;--------------------------------------------------------------
; SA_Access: looks up one address and loads it on a miss.
; In : AX = address
; Out: AL = 1 hit / 0 miss, DL = 1 if a valid block was replaced
;--------------------------------------------------------------
SA_Access PROC
    push bx
    push cx
    push si
    push di
    inc  word ptr [saClock]
    mov  bx, [saSets]
    mov  cl, [saIndexBits]
    call DecodeAddress

    mov  ax, [decIndex]         ; BX = first line of the set
    mul  word ptr [cfgWays]
    mov  bx, ax
    mov  di, ax                 ; DI keeps the first line
    mov  cx, [cfgWays]
    mov  ax, [decTag]
saSearch:                       ; compare the tag with every way
    mov  dl, saValid[bx]
    cmp  dl, 0
    je   saNoMatch
    mov  si, bx
    shl  si, 1
    cmp  saTag[si], ax
    je   saHit
saNoMatch:
    inc  bx
    dec  cx
    jnz  saSearch

    mov  bx, di                 ; MISS
    call FindVictim             ; BX = line to use, DL = replaced
    mov  si, bx
    shl  si, 1
    mov  dh, 1                  ; DL must keep "replaced"
    mov  saValid[bx], dh
    mov  saTag[si], ax
    mov  ax, [saClock]
    mov  saLoad[si], ax
    mov  saLast[si], ax
    mov  al, 0
    jmp  saExit
saHit:
    mov  ax, [saClock]
    mov  saLast[si], ax         ; only LRU looks at this value
    mov  al, 1
    mov  dl, 0
saExit:
    pop  di
    pop  si
    pop  cx
    pop  bx
    ret
SA_Access ENDP

;--------------------------------------------------------------
; FindVictim: chooses the line that receives the new block.
; An empty way is used first; otherwise the smallest time.
; In : BX = first line of the set
; Out: BX = chosen line, DL = 1 if it held a valid block
;--------------------------------------------------------------
FindVictim PROC
    push ax
    push cx
    push si
    push di
    mov  cx, [cfgWays]
    mov  di, bx                 ; DI = best line so far
    mov  ax, 0FFFFh             ; AX = smallest time so far
fvNext:
    mov  dl, saValid[bx]
    cmp  dl, 0
    je   fvEmpty
    mov  si, bx
    shl  si, 1
    cmp  word ptr [cfgPolicy], 0
    jne  fvFifo
    mov  dx, saLast[si]
    jmp  fvCompare
fvFifo:
    mov  dx, saLoad[si]
fvCompare:
    cmp  dx, ax
    jae  fvSkip
    mov  ax, dx
    mov  di, bx
fvSkip:
    inc  bx
    dec  cx
    jnz  fvNext
    mov  bx, di
    mov  dl, 1
    jmp  fvExit
fvEmpty:
    mov  dl, 0
fvExit:
    pop  di
    pop  si
    pop  cx
    pop  ax
    ret
FindVictim ENDP

; SA_Display: prints every way of every set.
SA_Display PROC
    push ax
    push bx
    push cx
    push dx
    push si
    mov  dx, offset msgSaTitle
    call PrintStr
    mov  word ptr [rowCount], 0
    mov  bx, 0
sdNext:
    mov  ax, bx                 ; set = line / ways, way = rest
    mov  dx, 0
    div  word ptr [cfgWays]
    mov  cx, 4
    call PrintDec
    mov  ax, dx
    mov  cx, 5
    call PrintDec
    mov  al, saValid[bx]
    mov  ah, 0
    mov  cx, 7
    call PrintDec
    mov  dx, offset msgGap
    call PrintStr
    cmp  al, 0
    je   sdEmpty
    mov  si, bx
    shl  si, 1
    mov  ax, saTag[si]
    call PrintHex
    mov  cx, 10
    mov  ax, saLast[si]
    call PrintDec
    mov  ax, saLoad[si]
    call PrintDec
    jmp  sdRow
sdEmpty:
    mov  dx, offset msgEmpty
    call PrintStr
sdRow:
    call NewLine
    call PauseRows
    inc  bx
    cmp  bx, [dmLines]          ; both caches have equal lines
    jb   sdNext
    pop  si
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
SA_Display ENDP
