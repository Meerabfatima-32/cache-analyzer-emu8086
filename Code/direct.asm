;==============================================================
; File   : direct.asm     Owner: MEMBER 1
; Purpose: direct-mapped cache. Each block has exactly ONE
;          possible line: line = block number MOD lines.
;==============================================================

; DM_Init: marks every line as empty.
DM_Init PROC
    push ax
    push bx
    mov  al, 0
    mov  bx, 0
diNext:
    mov  dmValid[bx], al
    inc  bx
    cmp  bx, MAX_LINES
    jb   diNext
    pop  bx
    pop  ax
    ret
DM_Init ENDP

;--------------------------------------------------------------
; DM_Access: looks up one address and loads it on a miss.
; In : AX = address
; Out: AL = 1 hit / 0 miss, DL = 1 if a valid block was replaced
;--------------------------------------------------------------
DM_Access PROC
    push bx
    push cx
    push si
    mov  bx, [dmLines]
    mov  cl, [dmIndexBits]
    call DecodeAddress
    mov  bx, [decIndex]         ; BX indexes the byte array
    mov  si, bx
    shl  si, 1                  ; SI indexes the word array
    mov  cx, [decTag]
    mov  dl, 0
    mov  al, dmValid[bx]
    cmp  al, 0
    je   daMiss                 ; empty line
    cmp  dmTag[si], cx
    je   daHit
    mov  dl, 1                  ; other block here: conflict
daMiss:
    mov  al, 1
    mov  dmValid[bx], al
    mov  dmTag[si], cx
    mov  al, 0
    jmp  daExit
daHit:
    mov  al, 1
daExit:
    pop  si
    pop  cx
    pop  bx
    ret
DM_Access ENDP

; DM_Display: prints the valid bit and tag of every line.
DM_Display PROC
    push ax
    push bx
    push cx
    push dx
    push si
    mov  dx, offset msgDmTitle
    call PrintStr
    mov  word ptr [rowCount], 0
    mov  bx, 0
ddNext:
    mov  cx, 5
    mov  ax, bx
    call PrintDec
    mov  al, dmValid[bx]
    mov  ah, 0
    mov  cx, 7
    call PrintDec
    mov  dx, offset msgGap
    call PrintStr
    cmp  al, 0
    je   ddEmpty
    mov  si, bx
    shl  si, 1
    mov  ax, dmTag[si]
    call PrintHex
    jmp  ddRow
ddEmpty:
    mov  dx, offset msgEmpty
    call PrintStr
ddRow:
    call NewLine
    call PauseRows
    inc  bx
    cmp  bx, [dmLines]
    jb   ddNext
    pop  si
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
DM_Display ENDP
