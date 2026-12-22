# Direct-Mapped and Set-Associative Cache Analyzer (emu8086)

Runs one list of memory addresses through a direct-mapped cache and a 2-way or
4-way set-associative cache, then compares hit rate and average memory access time.

## Run
1. Keep all files of this folder together.
2. In emu8086 choose File > Open and select `main.asm` (only this file).
3. Click **compile**, then **emulate**, then **run**.
4. Press `2` then `2` to load the conflict test, and `3` to run it.
   Expected hit rate: direct 0.00, set-associative 75.00.

Option 6 of the trace menu reads `trace.txt`, and Save report writes
`report.txt`. emu8086 keeps both in `C:\emu8086\MyBuild`, so copy
`trace.txt` there before using option 6.

## Files
| File | Owner | Contents |
|---|---|---|
| main.asm | Member 2 | Menu, integration, step-by-step table |
| input.asm | Member 1 | Settings, trace loading, address decoding, screen/keyboard |
| direct.asm | Member 2 | Direct-mapped cache |
| setassoc.asm | Member 3 | Set-associative cache, LRU and FIFO |
| stats.asm | Member 4 | Counters, hit rate, AMAT, comparison, timing, report |
| data.inc | All | Shared variables and messages |

## Interface between modules
`DM_Access` and `SA_Access`: address in AX; return AL = 1 hit or 0 miss,
and DL = 1 if a valid block was replaced.

## Limits
Cache 16-1024 bytes, block 4-64 bytes, 4-64 lines, up to 64 addresses of 16 bits.
Reads and writes are treated the same; write policies are not modelled.

## Expected results (default: 128-byte cache, 16-byte blocks)
| Test | Direct | 2-way LRU | 2-way FIFO | 4-way LRU |
|---|---|---|---|---|
| 1 Sequential | 75.00 | 75.00 | 75.00 | 75.00 |
| 2 Conflict | 0.00 | 75.00 | 75.00 | 75.00 |
| 3 Thrashing | 0.00 | 0.00 | 0.00 | 66.67 |
| 4 LRU vs FIFO | 0.00 | 40.00 | 20.00 | 40.00 |
