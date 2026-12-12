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
| 9 | SHL SHR ROL ROR RCL RCR with AND OR | PARTIAL (RCL is a known gap) | SHL: `aes.asm` XTime. SHR: `stego.asm` EmbedBytes (data bit -> CF). ROL: `kdf.asm` FoldByte (ROL 3), `util.asm` PrintHex32. ROR: `aes.asm` KeyExpansion128 (RotWord). RCR: `stego.asm` ExtractBytes, ExtractPayload (CF -> top of DL). AND: `stego.asm` EmbedBit (`and al, 0FEh`). OR: `catalog.asm` RemoveEntry (`or al, 20h`, upper to lower case). **RCL: no natural use, see below** |
| 10 | PROTO INVOKE ADDR | YES | `ghost.inc` holds the PROTO of every procedure; `vault.asm` HideCore (`INVOKE KdfDerive, pPass, passLen, ADDR hdr.salt, ADDR key`) |
| 11 | Stack frames and local variables | YES | MASM-made frames: `vault.asm` HideCore (`LOCAL hdr:VAULTHDR, key[16]:BYTE, ...`), ExtractFile (`LOCAL outPath[PATH_SIZE]:BYTE`). Hand-made frames with ENTER/LEAVE: `util.asm` PrintText (3 locals at [ebp-4], [ebp-8], [ebp-12]) and RoundScaled (1 local at [ebp-4]) |
| 12 | 2D arrays of numbers and strings with base-index addressing | PARTIAL | Numbers: `report.asm` CountChanged and ComputeMse walk the picture row by row, `[esi + ecx]` = row base + column index. Strings: `util.asm` errTable is a 2D character array (14 rows x 64 bytes, made with the ERRROW macro); GetErrorText finds row n as errTable + n*64 with IMUL and ADD, not with a `[base + index]` operand |
| 13 | String and compare operations | YES | `catalog.asm` LabelCompare (REPE CMPSB); `vault.asm` FileNamePart (REPNE SCASB finds the end of the path); `main.asm` main (Irvine Str_compare for the command-line options); `vault.asm` SamePath (lstrcmpi), ExtractFile (Str_length, Str_copy) |
| 14 | Macros | YES | `ghost.inc` PRINT and PRINTLN (fixed text: puts the string in .data and calls PrintText), used in `report.asm` ShowCompare, ShowBar, ProgressEnd, `vault.asm` HideFile, ExtractFile, `selftest.asm` RunAllTests. `selftest.asm` CHECK (result in EAX = expected error code), used 115 times. `util.asm` ERRROW (one fixed-size row of the error table), used 14 times |
| 15 | Conditional assembly | YES | `selftest.asm` RunAllTests (IF DEBUG / ELSE / ENDIF banner) and TestAesBlock (IF DEBUG: print every AES round when T1 fails / ELSE: print a hint); `aes.asm` AesEncryptBlock (IF DEBUG TraceState); `ghost.inc` (AesSetTrace PROTO only IF DEBUG) |
| 16 | STRUCT, UNION, arrays of structs | YES | STRUCT: `ghost.inc` BMPFILEHDR, BMPINFOHDR, VAULTHDR, WALKER, CATENTRY. UNION: `ghost.inc` VAULTHDR, where `magic` (4 bytes) and `magicValue` (DWORD) are the same 4 bytes; `vault.asm` HideCore writes `hdr.magicValue` and `stego.asm` ExtractHeader checks "GVLT" with one `cmp ... magicValue, VAULT_MAGIC`. (Irvine's INPUT_RECORD unions are also read in `util.asm` ReadPassword.) Array of structs: `catalog.asm` catEntries (32 CATENTRY) |
| 17 | USES | YES | Almost every procedure, e.g. `vault.asm` HideCore (`USES ebx ecx edx esi edi`) |
| 18 | ENTER and LEAVE | YES | Written by hand in `util.asm` PrintText (`enter 12, 0` ... `leave`, `ret 4`) and RoundScaled (`enter 4, 0` ... `leave`, `ret 8`), with OPTION PROLOGUE:NONE / EPILOGUE:NONE so MASM adds no frame of its own (checked with dumpbin). All other procedures get `push ebp / mov ebp, esp ... leave` from MASM |
| 19 | LEA and scaled index addressing | YES | LEA: `vault.asm` HideCore (`lea esi, hdr.nonce`), `aes.asm` AesEncryptBlock. Scaled index: `crc.asm` CalcCrc32 (`crcTable[ebx*4]`), `catalog.asm` QuickSort (`catOrder[edx*4]`), `aes.asm` KeyExpansion128 (`[edi + ecx*4]`), `main.asm` main (`menuTable[eax*4]`) |
| 20 | Multiple modules with PUBLIC and EXTERN and own .inc files | YES | 11 modules + `ghost.inc`. PUBLIC sbox in `aes.asm`, EXTERN in `selftest.asm`; PUBLIC catEntries/catOrder/catCount in `catalog.asm`; PUBLIC progressOn/testCancelAt in `report.asm`, EXTERN in `main.asm` and `selftest.asm` |
| 21 | String primitives with REP (MOVSB STOSB LODSB SCASB CMPSB) | YES | REP MOVSB: `bmp.asm` MakeOutputCopy, `vault.asm` HideCore (builds the payload), `main.asm` CatalogHide (copies the default label). REP STOSB: `util.asm` WipeBytes, `report.asm` DrawProgress (fills '#' and '-'). LODSB: `crc.asm` CalcCrc32 (reads each byte). REPNE SCASB: `vault.asm` FileNamePart (finds the zero byte at the end of the path). REPE CMPSB: `catalog.asm` LabelCompare, `selftest.asm` BytesDiffer |
| 22 | TEST XOR BT BTS | YES | TEST: `aes.asm` KeyExpansion128 (`test ecx, 3`), `report.asm` ProgressStep (`test ax, 8001h`). XOR: `aes.asm` MixColumns, `crc.asm` CalcCrc32. BT and BTS: `selftest.asm` WalkCheck (T6): BT tests whether position v was seen before, BTS then marks it |
| 23 | XCHG | YES | `aes.asm` ShiftRows (row 2 swaps), `catalog.asm` QuickSort (swap two indexes) |
| 24 | SETcc and CMOVcc | YES | SETZ: `selftest.asm` ZeroFlagToEcx (ZF -> ECX = 0/1 after Str_compare). SETNZ: `selftest.asm` BytesDiffer (after REPE CMPSB). CMOVB: `main.asm` CatalogHide (default label length = min(name length, 31)) |
| 25 | FPU (FLD FADD FMUL FSTP) | YES | `report.asm` ComputeMse (FILD, FMUL ST(0),ST(0), FADDP = FADD and pop, FDIVP, FSTP), ComputePsnr (FLD, FLDLG2, FYL2X, FMUL, FSTP); `util.asm` RoundScaled (FLD, FIMUL, FISTP) |
| 26 | Recursion | YES | `catalog.asm` QuickSort calls itself on both halves |
| 27 | Sorting and searching | YES | `catalog.asm` QuickSort (by label, size or date), BinarySearch (by label), CatSortBy |
| 28 | Graph algorithm BFS or DFS | GAP (known) | No natural place in this project |
| 29 | Our own LCG besides Randomize and RandomRange | YES | Own LCG: `stego.asm` LcgNext, ScatterStart, ScatterNext (payload positions, cycle-walking). Irvine Randomize/RandomRange: `kdf.asm` InitRandom, MakeSaltNonce |
| 30 | Win32: GetStdHandle, ReadConsoleInput, SetConsoleCursorPosition, GetTickCount, CreateFile, ReadFile, WriteFile | YES | GetStdHandle: `util.asm` PrintText, ReadPassword. ReadConsoleInput: `util.asm` ReadPassword. SetConsoleCursorPosition: `report.asm` DrawProgress. GetTickCount: `report.asm` ProgressStart, ProgressEnd. CreateFile/ReadFile/WriteFile: `util.asm` LoadFile, SaveFile; `catalog.asm` CatSave, CatLoad |
| 31 | Non-blocking input (ReadKey or GetAsyncKeyState) and Delay or Sleep | YES | `report.asm` ProgressStep: GetAsyncKeyState(VK_ESCAPE) for the ESC cancel, Sleep(10) after each new percent |

## Remaining gaps

| Gap | Why it stays |
|---|---|
| BFS / DFS (#28) | Known gap: nothing in the project is a graph. |
| RCL (#9) | No natural use. All our bit streams (vault header, payload, catalog) store the **lowest** bit first. When we rebuild a byte from bits, the first bit read must end up in bit 0, so it has to come in from the top and move down: that is RCR (`stego.asm` ExtractBytes, ExtractPayload). RCL would only fit a highest-bit-first format, or a left shift of a number wider than 32 bits, and we have neither. CRC32 is the reflected version (SHR), AES XTime only shifts one byte (SHL), and the KDF rotates inside a byte without the carry (ROL). Adding RCL anyway would be a trick, not a real use. |
| `[base + index]` on the 2D string table (#12) | Not on the list of changes we agreed on, so left as it is: `util.asm` GetErrorText finds row n as errTable + n*64 with IMUL and ADD. The 2D number arrays (picture rows in `report.asm`) do use `[esi + ecx]`. |

All changes from S8.3 keep the behaviour exactly the same: the self-tests still give
242 passed, 0 failed, and a picture hidden before these changes still extracts byte for byte.
