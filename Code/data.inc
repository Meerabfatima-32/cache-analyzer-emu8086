;==============================================================
; File   : data.inc       Owner: ALL (agree before changing)
; Purpose: shared variables and messages.
;==============================================================

; --- settings (keep these six together and in this order) ---
cfgSize     dw 128              ; bytes
cfgBlock    dw 16               ; bytes
cfgWays     dw 2
cfgPolicy   dw 0                ; 0 = LRU, 1 = FIFO
cfgHitTime  dw 1                ; cycles
cfgPenalty  dw 100              ; cycles
cfgBackup   dw 6 dup(0)

; --- values derived by ValidateConfig ---
offsetBits  db 0
dmIndexBits db 0
saIndexBits db 0
dmLines     dw 0
saSets      dw 0

; --- output of DecodeAddress ---
decTag      dw 0
decIndex    dw 0
decOffset   dw 0

; --- trace ---
traceCount  dw 0
curAddr     dw 0
trace       dw 64 dup(0)

; --- direct-mapped cache ---
dmValid     db 64 dup(0)
dmTag       dw 64 dup(0)

; --- set-associative cache ---
saClock     dw 0
saValid     db 64 dup(0)
saTag       dw 64 dup(0)
saLast      dw 64 dup(0)
saLoad      dw 64 dup(0)

; --- statistics: accesses, hits, misses, replacements ---
dmStats     dw 4 dup(0)
saStats     dw 4 dup(0)

; --- program state ---
hasRun      db 0
verbose     db 0
rowCount    dw 0
timeRuns    dw 0
timeCache   db 0
startTick   dw 0
reportMode  db 0
reportLen   dw 0

; --- built-in tests: length, then addresses ---
testTable   dw offset testSeq
            dw offset testConf
            dw offset testThrash
            dw offset testPolicy
testSeq     dw 16, 00h,04h,08h,0Ch,10h,14h,18h,1Ch
            dw 20h,24h,28h,2Ch,30h,34h,38h,3Ch
testConf    dw 8, 000h,080h,000h,080h,000h,080h,000h,080h
testThrash  dw 9, 000h,080h,100h,000h,080h,100h,000h,080h,100h
testPolicy  dw 5, 000h,080h,000h,100h,000h

; --- files ---
traceFile   db 'trace.txt',0
reportFile  db 'report.txt',0

; --- messages ---
msgMenu     db 13,10,'=== CACHE ANALYZER ===',13,10
            db '1 Configure      2 Load trace',13,10
            db '3 Run analysis   4 Show cache contents',13,10
            db '5 Compare        6 Execution time',13,10
            db '7 Save report    0 Exit',13,10,'Choice: $'
msgBadKey   db 'Invalid choice.',13,10,'$'
msgNoTrace  db 'Load a trace first (option 2).',13,10,'$'
msgNotRun   db 'Run the analysis first (option 3).',13,10,'$'
msgPause    db '-- press any key --$'

msgAskSize    db 'Cache size in bytes, 16-1024 [$'
msgAskBlock   db 'Block size in bytes, 4-64 [$'
msgAskWays    db 'Ways, 2 or 4 [$'
msgAskPolicy  db 'Policy, 0=LRU 1=FIFO [$'
msgAskHit     db 'Hit time in cycles, 1-99 [$'
msgAskPenalty db 'Miss penalty in cycles, 1-999 [$'
msgAskEnd     db ']: $'
msgBadConfig  db 'Invalid: sizes must be powers of 2 giving 4-64 lines.',13,10
              db 'Previous settings kept.',13,10,'$'

msgCfgSize    db 13,10,'Cache $'
msgCfgBlock   db ' B, block $'
msgCfgWays    db ' B, ways $'
msgCfgLru     db ', LRU$'
msgCfgFifo    db ', FIFO$'
msgCfgHit     db 13,10,'Hit time $'
msgCfgPenalty db ', miss penalty $'
msgBitsDM     db 13,10,'Direct    tag/index/offset bits: $'
msgBitsSA     db 13,10,'Set-assoc tag/index/offset bits: $'
msgTagMem     db '  tag+valid memory: $'
msgBitsEnd    db ' bits$'

msgTraceMenu  db 13,10,'1 Sequential   2 Conflict   3 Thrashing',13,10
              db '4 LRU vs FIFO  5 Keyboard   6 File trace.txt',13,10,'Choice: $'
msgKeys       db 'Type hex addresses, max 64. Empty line ends.',13,10,'$'
msgPrompt     db '> $'
msgBadHex     db 'Not a hex number from 0 to FFFF.',13,10,'$'
msgLoaded     db ' addresses loaded.',13,10,'$'
msgNoFile     db 'Cannot open trace.txt.',13,10,'$'
msgBadFile    db 'trace.txt must hold 1-64 hex addresses (max 511 bytes).',13,10,'$'

msgTable      db 13,10,'(R = a valid block was replaced)',13,10
              db ' No  Addr | DIRECT-MAPPED          | SET-ASSOCIATIVE',13,10
              db '          | Tag  Idx Off Result    | Tag  Set Off Result',13,10,'$'
msgGap        db '  $'
msgBar        db ' | $'
msgHit        db '  HIT      $'
msgMiss       db '  MISS     $'
msgMissR      db '  MISS (R) $'
msgEmpty      db '----$'
msgDmTitle    db 13,10,'DIRECT-MAPPED CACHE',13,10,' Line  Valid  Tag',13,10,'$'
msgSaTitle    db 13,10,'SET-ASSOCIATIVE CACHE',13,10
              db ' Set  Way  Valid  Tag   Last used    Loaded',13,10,'$'

msgCmpTitle   db 13,10,'                      Direct   Set-assoc',13,10,'$'
cmpLabels     dw offset msgAcc
              dw offset msgHits
              dw offset msgMisses
              dw offset msgRepl
msgAcc        db 'Accesses        $'
msgHits       db 'Hits            $'
msgMisses     db 'Misses          $'
msgRepl       db 'Replacements    $'
msgRate       db 'Hit rate (%)    $'
msgAmat       db 'AMAT (cycles)   $'
msgSetWins    db 'Result: SET-ASSOCIATIVE is better. Blocks that share an',13,10
              db 'index can stay together, so there are fewer conflicts.',13,10,'$'
msgDirectWins db 'Result: DIRECT-MAPPED is better. The set-associative cache',13,10
              db 'removed blocks that this trace needed again.',13,10,'$'
msgTie        db 'Result: SAME hit rate. Direct-mapped is preferable here',13,10
              db 'because its hardware is simpler.',13,10,'$'

msgAskRepeat  db 'Repeat the trace how many times, 1-99: $'
msgBadRepeat  db 'Enter a number from 1 to 99.',13,10,'$'
msgTimeDM     db 'Direct-mapped  :$'
msgTimeSA     db 'Set-associative:$'
msgTicks      db ' ticks (1 tick = about 55 ms)',13,10,'$'
msgSaved      db 'Saved to report.txt.',13,10,'$'
msgNotSaved   db 'Could not write report.txt.',13,10,'$'

; --- buffers ---
inBuf       db 8, 0, 8 dup(0)   ; DOS input: max, length, text
fileBuf     db 513 dup(0)
reportBuf   db 1200 dup(0)
