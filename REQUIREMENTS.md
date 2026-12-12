# Ghost-Vault: requirements check (S8.3)

Every item from the course list, with the file and procedure where it is really used.
All source files are in `Ghost Vault/Ghost Vault/`.

Status: **YES** = real use, **PARTIAL** = used, but not exactly in the asked form,
**GAP** = no real use yet.

| # | Requirement | Status | Where it is used (file: procedure, what it does) |
|---|---|---|---|
| 1 | Data segment: variables, constants, strings, arrays, structs | YES | Variables: `selftest.asm` passCount/failCount; `report.asm` progressOn, lastPercent. Constants: `ghost.inc` HEADER_SIZE, ERR_* (EQU and =). Strings: `main.asm` menuText, prompts. Arrays: `crc.asm` crcTable (256 DWORDs), `aes.asm` sbox (256 bytes), `catalog.asm` catOrder. Structs: `catalog.asm` catEntries (array of CATENTRY) |
| 2 | Direct, indirect and indexed addressing | YES | Direct: `report.asm` ProgressStep (`mov lastPercent, eax`). Indirect: `stego.asm` EmbedBit (`mov al, [esi]`). Indexed: `util.asm` PrintHex32 (`hexDigits[ebx]`), `selftest.asm` TestVault (`t9Secret[ecx]`) |
| 3 | MOV ADD SUB MUL DIV INC DEC | YES | `bmp.asm` CarrierOffset (MUL row*stride, DIV i / (width*3)); `util.asm` PrintDec32 (DIV by 10, DEC EDI); `report.asm` DrawProgress (MUL, DIV); `stego.asm` EmbedPayload (ADD, SUB, INC, DEC) |
| 4 | CMP with JE JNE JG JL | YES | JE/JNE everywhere (e.g. `vault.asm` HideCore error checks). JG: `catalog.asm` QuickSort (`jg NoSwap`), BinarySearch (`jg NotFound`). JL: `catalog.asm` BinarySearch (`jl GoLeft`), `bmp.asm` ValidateBmp (`jl Unsupported`, negative height) |
| 5 | LOOP JMP JECXZ | YES | LOOP: `crc.asm` CalcCrc32, `aes.asm` SubBytes. JECXZ: `crc.asm` CalcCrc32 (empty buffer), `stego.asm` EmbedBytes. JMP: `main.asm` main (menu loop) |
| 6 | PROC CALL RET with register and stack parameters | YES | Register parameter: `aes.asm` XTime (value in AL, called with CALL from MixColumns); Irvine WriteString/ReadString (EDX, ECX) in `main.asm` ReadMenuChoice. Stack parameters: every INVOKE, e.g. `stego.asm` EmbedPayload(pBmp, pData, dataLen, seed) |
| 7 | PUSH POP | YES | `util.asm` PrintFixed (keeps EDX around a DIV), ReadPassword (keeps ECX around ReadConsoleInput); `selftest.asm` WalkCheck |
| 8 | Menu with input validation | YES | `main.asm` main + ReadMenuChoice (jump table `call menuTable[eax*4]`, asks again on bad input); `util.asm` ParseChoice, ParseNumber; `catalog.asm` CatMenu |
| 9 | SHL SHR ROL ROR RCL RCR with AND OR | PARTIAL (RCL is a GAP) | SHL: `aes.asm` XTime. SHR: `stego.asm` EmbedBytes (data bit -> CF). ROL: `kdf.asm` FoldByte (ROL 3), `util.asm` PrintHex32. ROR: `aes.asm` KeyExpansion128 (RotWord). RCR: `stego.asm` ExtractBytes, ExtractPayload (CF -> top of DL). AND: `stego.asm` EmbedBit (`and al, 0FEh`). OR: `catalog.asm` RemoveEntry (`or al, 20h`, upper to lower case). **RCL: no use** |
| 10 | PROTO INVOKE ADDR | YES | `ghost.inc` holds the PROTO of every procedure; `vault.asm` HideCore (`INVOKE KdfDerive, pPass, passLen, ADDR hdr.salt, ADDR key`) |
| 11 | Stack frames and local variables | YES | `vault.asm` HideCore (`LOCAL hdr:VAULTHDR, key[16]:BYTE, ...`), ExtractFile (`LOCAL outPath[PATH_SIZE]:BYTE`); `util.asm` ReadPassword (`LOCAL keyEvent:INPUT_RECORD`) |
| 12 | 2D arrays of numbers and strings with base-index addressing | PARTIAL | Numbers: `report.asm` CountChanged and ComputeMse walk the picture row by row, `[esi + ecx]` = row base + column index. Strings: `util.asm` errTable is a 2D character array (14 rows x 64 bytes, made with the ERRROW macro); GetErrorText finds row n as errTable + n*64 with IMUL and ADD, not with a `[base + index]` operand |
| 13 | String and compare operations | YES | `catalog.asm` LabelCompare (REPE CMPSB); `main.asm` main (Irvine Str_compare for the command-line options); `vault.asm` SamePath (lstrcmpi), ExtractFile (Str_length, Str_copy) |
| 14 | Macros | YES | `ghost.inc` PRINT and PRINTLN (fixed text: puts the string in .data and calls PrintText), used in `report.asm` ShowCompare, ShowBar, ProgressEnd, `vault.asm` HideFile, ExtractFile, `selftest.asm` RunAllTests. `selftest.asm` CHECK (result in EAX = expected error code), used 115 times. `util.asm` ERRROW (one fixed-size row of the error table), used 14 times |
| 15 | Conditional assembly | YES | `selftest.asm` RunAllTests (IF DEBUG / ELSE / ENDIF banner) and TestAesBlock (IF DEBUG: print every AES round when T1 fails / ELSE: print a hint); `aes.asm` AesEncryptBlock (IF DEBUG TraceState); `ghost.inc` (AesSetTrace PROTO only IF DEBUG) |
| 16 | STRUCT, UNION, arrays of structs | PARTIAL (own UNION is a GAP) | STRUCT: `ghost.inc` BMPFILEHDR, BMPINFOHDR, VAULTHDR, WALKER, CATENTRY. Array of structs: `catalog.asm` catEntries (32 CATENTRY). UNION: only Irvine's INPUT_RECORD (its `Event` and `uChar` are unions), read in `util.asm` ReadPassword (`keyEvent.Event.uChar.AsciiChar`). **We define no UNION of our own** |
| 17 | USES | YES | Almost every procedure, e.g. `vault.asm` HideCore (`USES ebx ecx edx esi edi`) |
| 18 | ENTER and LEAVE | PARTIAL (ENTER is a GAP) | Every PROC with parameters or LOCALs gets a stack frame from MASM: `push ebp / mov ebp, esp` at the start and `leave` at the end (checked with dumpbin on report.obj). **We never write ENTER (or LEAVE) ourselves** |
| 19 | LEA and scaled index addressing | YES | LEA: `vault.asm` HideCore (`lea esi, hdr.nonce`), `aes.asm` AesEncryptBlock. Scaled index: `crc.asm` CalcCrc32 (`crcTable[ebx*4]`), `catalog.asm` QuickSort (`catOrder[edx*4]`), `aes.asm` KeyExpansion128 (`[edi + ecx*4]`), `main.asm` main (`menuTable[eax*4]`) |
| 20 | Multiple modules with PUBLIC and EXTERN and own .inc files | YES | 11 modules + `ghost.inc`. PUBLIC sbox in `aes.asm`, EXTERN in `selftest.asm`; PUBLIC catEntries/catOrder/catCount in `catalog.asm`; PUBLIC progressOn/testCancelAt in `report.asm`, EXTERN in `main.asm` and `selftest.asm` |
| 21 | String primitives with REP (MOVSB STOSB LODSB SCASB CMPSB) | PARTIAL (LODSB, SCASB are GAPs) | REP MOVSB: `bmp.asm` MakeOutputCopy, `vault.asm` HideCore (builds the payload). REP STOSB: `util.asm` WipeBytes, `report.asm` DrawProgress (fills '#' and '-'). REPE CMPSB: `catalog.asm` LabelCompare. **LODSB, SCASB: no use** |
| 22 | TEST XOR BT BTS | PARTIAL (BT is a GAP) | TEST: `aes.asm` KeyExpansion128 (`test ecx, 3`), `report.asm` ProgressStep (`test ax, 8001h`). XOR: `aes.asm` MixColumns, `crc.asm` CalcCrc32. BTS: `selftest.asm` WalkCheck (T6: each position only once). **BT: no use** |
| 23 | XCHG | YES | `aes.asm` ShiftRows (row 2 swaps), `catalog.asm` QuickSort (swap two indexes) |
| 24 | SETcc and CMOVcc | GAP | No use of either |
| 25 | FPU (FLD FADD FMUL FSTP) | YES | `report.asm` ComputeMse (FILD, FMUL ST(0),ST(0), FADDP = FADD and pop, FDIVP, FSTP), ComputePsnr (FLD, FLDLG2, FYL2X, FMUL, FSTP); `util.asm` RoundScaled (FLD, FIMUL, FISTP) |
| 26 | Recursion | YES | `catalog.asm` QuickSort calls itself on both halves |
| 27 | Sorting and searching | YES | `catalog.asm` QuickSort (by label, size or date), BinarySearch (by label), CatSortBy |
| 28 | Graph algorithm BFS or DFS | GAP (known) | No natural place in this project |
| 29 | Our own LCG besides Randomize and RandomRange | YES | Own LCG: `stego.asm` LcgNext, ScatterStart, ScatterNext (payload positions, cycle-walking). Irvine Randomize/RandomRange: `kdf.asm` InitRandom, MakeSaltNonce |
| 30 | Win32: GetStdHandle, ReadConsoleInput, SetConsoleCursorPosition, GetTickCount, CreateFile, ReadFile, WriteFile | YES | GetStdHandle: `util.asm` PrintText, ReadPassword. ReadConsoleInput: `util.asm` ReadPassword. SetConsoleCursorPosition: `report.asm` DrawProgress. GetTickCount: `report.asm` ProgressStart, ProgressEnd. CreateFile/ReadFile/WriteFile: `util.asm` LoadFile, SaveFile; `catalog.asm` CatSave, CatLoad |
| 31 | Non-blocking input (ReadKey or GetAsyncKeyState) and Delay or Sleep | YES | `report.asm` ProgressStep: GetAsyncKeyState(VK_ESCAPE) for the ESC cancel, Sleep(10) after each new percent |

## Gaps and suggested fixes (not added yet, waiting for your answer)

BFS/DFS (#28) stays a known gap. For the others, a small, natural use would fit here:

| Gap | Suggested place | What would change |
|---|---|---|
| SETcc (#24) | `selftest.asm` ZeroFlagToEcx | It does `mov ecx,0 / jne / mov ecx,1`, which is what SETE does: `sete cl` + `movzx ecx, cl`. Same in BytesDiffer with SETNE |
| CMOVcc (#24) | `util.asm` GetErrorText | Compute the row address, then `cmp errCode, ERR_LAST` + `cmova eax, edx` (EDX = address of "Unknown error") instead of the jump. `.686P` is already active in SmallWin.inc, so CMOV assembles |
| SCASB (#21) | `vault.asm` ExtractCore, step 5 | The name loop checks every byte for 0. `mov al,0 / mov ecx,nameLen / repne scasb / je BadData` finds a zero byte inside the stored name in one instruction |
| LODSB (#21) | `crc.asm` CalcCrc32 | `movzx ebx, BYTE PTR [esi]` + `inc esi` becomes `lodsb` (byte into AL, ESI+1). The CRC loop would need to keep the CRC in another register (e.g. EDX), because LODSB uses AL |
| BT (#22) | `selftest.asm` WalkCheck (T6) | After the walk, a second loop checks with `bt seenBits[ebx*4], eax` that every position 0..M-1 is really marked |
| RCL (#9) | new `PrintBin8` helper in `util.asm`, used inside IF DEBUG in `bmp.asm` ShowBmpInfo | Print a byte as 8 binary digits: `rcl al,1` moves the top bit into CF, `adc` (or SETC) turns it into '0'/'1'. Debug output: the lowest bits of the first 16 carriers (the start of the vault header) |
| ENTER (#18) | `stego.asm` LcgNext | Write this one small procedure by hand: `enter 0,0`, read the parameter at `[ebp+8]`, `leave`, `ret 4` (with OPTION PROLOGUE:NONE / EPILOGUE:NONE). Shows the stack frame clearly in the viva |
| Own UNION (#16) | `ghost.inc` VAULTHDR | Make `magic` a UNION of `magicBytes BYTE 4 DUP(?)` and `magicValue DWORD ?`. The header layout stays the same (4 bytes), and `stego.asm` ExtractHeader / `vault.asm` HideCore no longer need `DWORD PTR hdr.magic` |
| Base-index on 2D strings (#12) | `util.asm` GetErrorText | `mov ebx, OFFSET errTable` + `imul eax, ERR_MSG_LEN` + `lea eax, [ebx + eax]`: the row is found with a real base + index operand |

None of these changes the file formats, so pictures made before still extract, and all
known answers stay the same.
