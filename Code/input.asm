;==============================================================
; File   : input.asm      Owner: MEMBER 2
; Purpose: configuration, trace loading, address decoding and
;          the shared keyboard/screen procedures.
; Rule   : registers are preserved unless listed under "Out".
;==============================================================

;--------------------------------------------------------------
; DecodeAddress: splits an address into tag, index and offset.
;   offset = address AND (blockSize - 1)
;   index  = (address >> offsetBits) AND (sets - 1)
;   tag    = address >> offsetBits >> indexBits
; In : AX = address, BX = number of sets, CL = index bits
; Out: decTag, decIndex, decOffset
;--------------------------------------------------------------
DecodeAddress PROC
    push ax
    push bx
    push cx
    push dx
    mov  dx, [cfgBlock]
    dec  dx
    and  dx, ax
    mov  [decOffset], dx
    mov  ch, cl                 ; keep index bits
    mov  cl, [offsetBits]
    shr  ax, cl                 ; AX = block number
    dec  bx
    and  bx, ax
    mov  [decIndex], bx
    mov  cl, ch
    shr  ax, cl
    mov  [decTag], ax
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
DecodeAddress ENDP

;--------------------------------------------------------------
; Log2: In : AX = value
;       Out: CL = log2(AX), CF = 1 if AX is not a power of 2
;--------------------------------------------------------------
Log2 PROC
    push ax
    mov  cl, 0
    cmp  ax, 0
    je   lgBad
lgLoop:
    shr  ax, 1
    jc   lgBitOut               ; lowest set bit reached
    inc  cl
    jmp  lgLoop
lgBitOut:
    cmp  ax, 0                  ; any other bit means not 2^n
    jne  lgBad
    clc
    pop  ax
    ret
lgBad:
    stc
    pop  ax
    ret
Log2 ENDP

;--------------------------------------------------------------
; ValidateConfig: checks the settings and derives the rest.
; Limits: size 16-1024, block 4-64, ways 2 or 4, 4-64 lines
; Out: CF = 1 if invalid
;      dmLines, dmIndexBits, saSets, saIndexBits, offsetBits
;--------------------------------------------------------------
ValidateConfig PROC
    push ax
    push bx
    push cx
    push dx
    mov  ax, [cfgSize]
    cmp  ax, 16
    jb   vcBad
    cmp  ax, 1024
    ja   vcBad
    call Log2
    jc   vcBad
    mov  ax, [cfgBlock]
    cmp  ax, 4
    jb   vcBad
    cmp  ax, 64
    ja   vcBad
    call Log2
    jc   vcBad
    mov  [offsetBits], cl
    mov  ax, [cfgWays]
    cmp  ax, 2
    je   vcWaysOk
    cmp  ax, 4
    jne  vcBad
vcWaysOk:
    cmp  word ptr [cfgPolicy], 1
    ja   vcBad
    cmp  word ptr [cfgHitTime], 1
    jb   vcBad
    cmp  word ptr [cfgHitTime], 99
    ja   vcBad
    cmp  word ptr [cfgPenalty], 1
    jb   vcBad
    cmp  word ptr [cfgPenalty], 999
    ja   vcBad

    mov  ax, [cfgSize]          ; lines = size / block
    mov  dx, 0
    div  word ptr [cfgBlock]
    cmp  ax, 4
    jb   vcBad
    cmp  ax, MAX_LINES
    ja   vcBad
    mov  [dmLines], ax
    call Log2
    mov  [dmIndexBits], cl
    mov  dx, 0                  ; sets = lines / ways
    div  word ptr [cfgWays]
    mov  [saSets], ax
    call Log2
    mov  [saIndexBits], cl
    clc
    jmp  vcExit
vcBad:
    stc
vcExit:
    pop  dx                     ; POP does not change CF
    pop  cx
    pop  bx
    pop  ax
    ret
ValidateConfig ENDP

;--------------------------------------------------------------
; GetConfig: asks for all settings. Enter keeps the old value.
; If anything is invalid, the previous settings are restored.
;--------------------------------------------------------------
GetConfig PROC
    push ax
    push cx
    push dx
    push si
    push di
    mov  si, offset cfgSize     ; back up the 6 settings
    mov  di, offset cfgBackup
    mov  cx, 6
    cld
    rep  movsw

    mov  dx, offset msgAskSize
    mov  di, offset cfgSize
    call AskSetting
    jc   gcBad
    mov  dx, offset msgAskBlock
    mov  di, offset cfgBlock
    call AskSetting
    jc   gcBad
    mov  dx, offset msgAskWays
    mov  di, offset cfgWays
    call AskSetting
    jc   gcBad
    mov  dx, offset msgAskPolicy
    mov  di, offset cfgPolicy
    call AskSetting
    jc   gcBad
    mov  dx, offset msgAskHit
    mov  di, offset cfgHitTime
    call AskSetting
    jc   gcBad
    mov  dx, offset msgAskPenalty
    mov  di, offset cfgPenalty
    call AskSetting
    jc   gcBad
    call ValidateConfig
    jc   gcBad
    mov  byte ptr [hasRun], 0   ; old results no longer apply
    call PrintConfig
    jmp  gcExit
gcBad:
    mov  si, offset cfgBackup
    mov  di, offset cfgSize
    mov  cx, 6
    cld
    rep  movsw
    call ValidateConfig
    mov  dx, offset msgBadConfig
    call PrintStr
gcExit:
    pop  di
    pop  si
    pop  dx
    pop  cx
    pop  ax
    ret
GetConfig ENDP

; AskSetting: In : DX = prompt, DI = address of the setting
;             Out: CF = 1 if the text is not a number
AskSetting PROC
    push ax
    push cx
    call PrintStr
    mov  ax, [di]
    mov  cx, 0
    call PrintDec
    mov  dx, offset msgAskEnd
    call PrintStr
    mov  cx, 10
    call ReadNum
    jc   asExit
    cmp  byte ptr [inBuf+1], 0  ; blank = keep current value
    je   asKeep
    mov  [di], ax
asKeep:
    clc
asExit:
    pop  cx
    pop  ax
    ret
AskSetting ENDP

;--------------------------------------------------------------
; PrintConfig: settings, address fields and tag memory used.
;--------------------------------------------------------------
PrintConfig PROC
    push ax
    push bx
    push cx
    push dx
    mov  cx, 0
    mov  dx, offset msgCfgSize
    call PrintStr
    mov  ax, [cfgSize]
    call PrintDec
    mov  dx, offset msgCfgBlock
    call PrintStr
    mov  ax, [cfgBlock]
    call PrintDec
    mov  dx, offset msgCfgWays
    call PrintStr
    mov  ax, [cfgWays]
    call PrintDec
    mov  dx, offset msgCfgLru
    cmp  word ptr [cfgPolicy], 0
    je   pcPolicy
    mov  dx, offset msgCfgFifo
pcPolicy:
    call PrintStr
    mov  dx, offset msgCfgHit
    call PrintStr
    mov  ax, [cfgHitTime]
    call PrintDec
    mov  dx, offset msgCfgPenalty
    call PrintStr
    mov  ax, [cfgPenalty]
    call PrintDec
    mov  dx, offset msgBitsDM
    call PrintStr
    mov  bl, [dmIndexBits]
    call PrintBits
    mov  dx, offset msgBitsSA
    call PrintStr
    mov  bl, [saIndexBits]
    call PrintBits
    call NewLine
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
PrintConfig ENDP

; PrintBits: In: BL = index bits. Prints tag/index/offset bits
; and storage for tags: lines * (tag bits + 1 valid bit).
PrintBits PROC
    push ax
    push bx
    push cx
    push dx
    mov  cx, 0
    mov  ax, 16                 ; addresses are 16 bits wide
    sub  al, bl
    sub  al, [offsetBits]
    push ax
    call PrintDec
    mov  al, '/'
    call PrintChar
    mov  al, bl
    mov  ah, 0
    call PrintDec
    mov  al, '/'
    call PrintChar
    mov  al, [offsetBits]
    mov  ah, 0
    call PrintDec
    mov  dx, offset msgTagMem
    call PrintStr
    pop  ax
    inc  ax                     ; + valid bit
    mul  word ptr [dmLines]     ; same line count in both caches
    call PrintDec
    mov  dx, offset msgBitsEnd
    call PrintStr
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
PrintBits ENDP

;--------------------------------------------------------------
; LoadTrace: built-in tests (1-4), keyboard (5) or file (6)
; Out: trace[], traceCount
;--------------------------------------------------------------
LoadTrace PROC
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    mov  dx, offset msgTraceMenu
    call PrintStr
    call ReadKey
    call PrintChar
    call NewLine
    cmp  al, '1'
    jb   ltBadKey
    cmp  al, '6'
    ja   ltBadKey
    mov  byte ptr [hasRun], 0
    cmp  al, '5'
    je   ltKeys
    cmp  al, '6'
    je   ltFile

    sub  al, '1'                ; built-in test 0..3
    mov  ah, 0
    mov  bx, ax
    shl  bx, 1
    mov  si, testTable[bx]
    mov  cx, [si]               ; first word = length
    mov  [traceCount], cx
    add  si, 2
    mov  di, offset trace
    cld
    rep  movsw
    jmp  ltReport

ltKeys:
    mov  dx, offset msgKeys
    call PrintStr
    mov  word ptr [traceCount], 0
ltKeyNext:
    cmp  word ptr [traceCount], MAX_TRACE
    jae  ltReport
    mov  dx, offset msgPrompt
    call PrintStr
    mov  cx, 16
    call ReadNum
    jc   ltKeyBad
    cmp  byte ptr [inBuf+1], 0  ; blank line = finished
    je   ltReport
    call AddAddress
    jmp  ltKeyNext
ltKeyBad:
    mov  dx, offset msgBadHex
    call PrintStr
    jmp  ltKeyNext

ltFile:
    call LoadFile
    jc   ltExit
ltReport:
    mov  ax, [traceCount]
    mov  cx, 0
    call PrintDec
    mov  dx, offset msgLoaded
    call PrintStr
    jmp  ltExit
ltBadKey:
    mov  dx, offset msgBadKey
    call PrintStr
ltExit:
    pop  di
    pop  si
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
LoadTrace ENDP

; AddAddress: In: AX = address to append (caller checks space)
AddAddress PROC
    push bx
    mov  bx, [traceCount]
    shl  bx, 1
    mov  trace[bx], ax
    inc  word ptr [traceCount]
    pop  bx
    ret
AddAddress ENDP

;--------------------------------------------------------------
; LoadFile: reads hex addresses separated by spaces/new lines
; from trace.txt. Out: CF = 1 on error (message printed)
;--------------------------------------------------------------
LoadFile PROC
    push ax
    push bx
    push cx
    push dx
    push si
    mov  word ptr [traceCount], 0
    mov  ax, 3D00h              ; open for reading
    mov  dx, offset traceFile
    int  21h
    jc   lfNoFile
    mov  bx, ax
    mov  ah, 3Fh                ; read
    mov  cx, FILE_MAX
    mov  dx, offset fileBuf
    int  21h
    pushf
    push ax
    mov  ah, 3Eh                ; close
    int  21h
    pop  ax
    popf
    jc   lfNoFile
    cmp  ax, FILE_MAX           ; full buffer: file is too long
    jae  lfBad
    mov  si, offset fileBuf
    mov  bx, ax
    mov  byte ptr [bx+si], ' '  ; separator after last number
    mov  cx, ax
    inc  cx                     ; CX = characters to scan
    mov  bx, 0                  ; BX = value being built
    mov  dx, 0                  ; DX = digits in this number
lfNext:
    mov  al, [si]
    inc  si
    cmp  al, ' '
    jbe  lfSeparator            ; space, tab, CR, LF
    call CharToDigit
    jc   lfBad
    cmp  dx, 4                  ; more than 16 bits
    jae  lfBad
    shl  bx, 1
    shl  bx, 1
    shl  bx, 1
    shl  bx, 1
    or   bl, al
    inc  dx
    jmp  lfLoop
lfSeparator:
    cmp  dx, 0
    je   lfLoop
    cmp  word ptr [traceCount], MAX_TRACE
    jae  lfBad
    mov  ax, bx
    call AddAddress
    mov  bx, 0
    mov  dx, 0
lfLoop:
    dec  cx
    jnz  lfNext
    cmp  word ptr [traceCount], 0
    je   lfBad
    clc
    jmp  lfExit
lfNoFile:
    mov  dx, offset msgNoFile
    jmp  lfFail
lfBad:
    mov  dx, offset msgBadFile
lfFail:
    mov  word ptr [traceCount], 0
    call PrintStr
    stc
lfExit:
    pop  si
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
LoadFile ENDP

; CharToDigit: In : AL = character
;              Out: AL = 0..15, CF = 1 if not a hex digit
CharToDigit PROC
    cmp  al, '0'
    jb   cdBad
    cmp  al, '9'
    jbe  cdDecimal
    and  al, 0DFh               ; to upper case
    cmp  al, 'A'
    jb   cdBad
    cmp  al, 'F'
    ja   cdBad
    sub  al, 55                 ; 'A' becomes 10
    clc
    ret
cdDecimal:
    sub  al, '0'
    clc
    ret
cdBad:
    stc
    ret
CharToDigit ENDP

;--------------------------------------------------------------
; ReadNum: reads a line and converts it to a number.
; In : CX = base (10 or 16)
; Out: AX = value, CF = 1 if invalid or above 65535
;      [inBuf+1] = number of characters typed (0 = blank)
;--------------------------------------------------------------
ReadNum PROC
    push bx
    push dx
    push si
    push di
    mov  ah, 0Ah                ; buffered keyboard input
    mov  dx, offset inBuf
    int  21h
    call NewLine
    mov  bl, [inBuf+1]
    mov  bh, 0
    mov  di, bx                 ; DI = characters left
    mov  si, offset inBuf
    add  si, 2
    mov  ax, 0                  ; AX = result so far
rnNext:
    cmp  di, 0
    je   rnGood
    mul  cx                     ; result * base
    jc   rnBad                  ; does not fit in 16 bits
    mov  bx, ax
    mov  al, [si]
    call CharToDigit
    jc   rnBad
    mov  ah, 0
    cmp  ax, cx                 ; digit must be below the base
    jae  rnBad
    add  ax, bx
    jc   rnBad
    inc  si
    dec  di
    jmp  rnNext
rnGood:
    clc
    jmp  rnExit
rnBad:
    stc
rnExit:
    pop  di
    pop  si
    pop  dx
    pop  bx
    ret
ReadNum ENDP

; ReadKey: Out: AL = key (waits, does not echo)
ReadKey PROC
    mov  ah, 0
    int  16h
    ret
ReadKey ENDP

;--------------------------------------------------------------
; PrintChar: In: AL = character. Goes to the screen, or to the
; report buffer while SaveReport is running.
;--------------------------------------------------------------
PrintChar PROC
    push ax
    push bx
    push dx
    cmp  byte ptr [reportMode], 1
    je   chReport
    mov  dl, al
    mov  ah, 2
    int  21h
    jmp  chExit
chReport:
    mov  bx, [reportLen]
    cmp  bx, REPORT_MAX
    jae  chExit
    mov  reportBuf[bx], al
    inc  word ptr [reportLen]
chExit:
    pop  dx
    pop  bx
    pop  ax
    ret
PrintChar ENDP

; PrintStr: In: DX = address of a text ending with '$'
PrintStr PROC
    push ax
    push si
    mov  si, dx
psNext:
    mov  al, [si]
    cmp  al, '$'
    je   psExit
    call PrintChar
    inc  si
    jmp  psNext
psExit:
    pop  si
    pop  ax
    ret
PrintStr ENDP

NewLine PROC
    push ax
    mov  al, 13
    call PrintChar
    mov  al, 10
    call PrintChar
    pop  ax
    ret
NewLine ENDP

; PrintDec: In: AX = number, CX = minimum width (0 = none)
PrintDec PROC
    push ax
    push bx
    push cx
    push dx
    push si
    mov  bx, 10
    mov  si, 0                  ; SI = digits on the stack
pdDivide:
    mov  dx, 0
    div  bx
    push dx
    inc  si
    cmp  ax, 0
    jne  pdDivide
pdPad:
    cmp  cx, si                 ; pad with spaces on the left
    jbe  pdDigits
    mov  al, ' '
    call PrintChar
    dec  cx
    jmp  pdPad
pdDigits:
    pop  ax
    add  al, '0'
    call PrintChar
    dec  si
    jnz  pdDigits
    pop  si
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
PrintDec ENDP

; PrintHex: In: AX = number, printed as 4 hex digits
PrintHex PROC
    push ax
    push bx
    push cx
    push dx
    mov  bx, ax
    mov  dx, 4                  ; 4 digits
phNext:
    mov  cl, 4
    rol  bx, cl                 ; highest digit moves to BL
    mov  al, bl
    and  al, 0Fh
    add  al, '0'
    cmp  al, '9'
    jbe  phPrint
    add  al, 7
phPrint:
    call PrintChar
    dec  dx
    jnz  phNext
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
PrintHex ENDP

; PauseRows: counts table rows and waits for a key every 16.
PauseRows PROC
    push ax
    push dx
    inc  word ptr [rowCount]
    cmp  word ptr [rowCount], 16
    jb   prExit
    mov  word ptr [rowCount], 0
    mov  dx, offset msgPause
    call PrintStr
    call ReadKey
    call NewLine
prExit:
    pop  dx
    pop  ax
    ret
PauseRows ENDP
