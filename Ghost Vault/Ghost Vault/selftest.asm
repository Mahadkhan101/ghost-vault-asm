; ============================================================
; selftest.asm - known-answer self-tests
;   RunAllTests: runs every test, prints PASS or FAIL for each
;                and a summary. Menu choice 6 and the command
;                line option /selftest both call it.
; Tests never wait for a key press.
; ============================================================

INCLUDE ghost.inc

.data
passCount  DWORD 0                  ; tests passed in this run
failCount  DWORD 0                  ; tests failed in this run

titleText  BYTE "===== Ghost-Vault self-tests =====",0
passText   BYTE ": PASS",0
failText   BYTE ": FAIL",0
expectText BYTE "      expected ",0
gotText    BYTE ", got ",0
gotText2   BYTE "      got      ",0
sumText1   BYTE "Passed: ",0
sumText2   BYTE "   Failed: ",0
allOkText  BYTE "ALL TESTS PASSED",0
someBadText BYTE "SOME TESTS FAILED",0

; ----- S1.2: CRC32 -----
crcInput   BYTE "123456789"             ; no zero byte: we pass the length
crcA       BYTE "a"
t5Name     BYTE "T5  CRC32(",22h,"123456789",22h,") = CBF43926",0
crcAName   BYTE "    CRC32(",22h,"a",22h,") = E8B7BE43",0
crcEmptyName BYTE "    CRC32 of empty buffer = 00000000",0

; ----- S1.3: files -----
tmpFileName  BYTE "gv_selftest.tmp",0         ; made and deleted by the test
missingName  BYTE "gv_no_such_file.tmp",0     ; must NOT exist
testData     BYTE 256 DUP(0)                  ; filled with 0,1,2..255
loadedPtr    DWORD 0                          ; buffer from LoadFile
loadedSize   DWORD 0
saveName     BYTE "    SaveFile 256-byte test file returns OK",0
loadName     BYTE "    LoadFile test file returns OK",0
sizeName     BYTE "    Loaded size is 256",0
sameName     BYTE "    Loaded bytes equal saved bytes",0
emptyName    BYTE "    Save and load an empty file, size 0",0
missingTest  BYTE "    LoadFile of a missing file returns ERR_FILE (1)",0

; ----- S1.4: error table and menu input -----
err1Text     BYTE "Could not open or read the file",0   ; must match row 1
err11Text    BYTE "Invalid input",0                     ; must match row 11
unknownText  BYTE "Unknown error",0
allRowsName  BYTE "    Error codes 0..11 all have a message",0
row1Name     BYTE "    Error text for code 1 is correct",0
row11Name    BYTE "    Error text for code 11 (last row) is correct",0
unknownName  BYTE "    Error codes 12 and FFFFFFFF give ",22h,"Unknown error",22h,0

in0     BYTE "0"
in7     BYTE "7"
in8     BYTE "8"
inA     BYTE "a"
in12    BYTE "12"
inSp1   BYTE " 1"
inMinus BYTE "-1"
inSlash BYTE "/"                ; the character just below '0'
inColon BYTE ":"                ; the character just above '9'
pc0Name     BYTE "    ParseChoice(",22h,"0",22h,") = 0",0
pc7Name     BYTE "    ParseChoice(",22h,"7",22h,") = 7",0
pc8Name     BYTE "    ParseChoice(",22h,"8",22h,") = invalid",0
pcAName     BYTE "    ParseChoice(",22h,"a",22h,") = invalid",0
pc12Name    BYTE "    ParseChoice(",22h,"12",22h,") = invalid",0
pcEmptyName BYTE "    ParseChoice(empty) = invalid",0
pcSp1Name   BYTE "    ParseChoice(",22h," 1",22h,") = invalid",0
pcMinusName BYTE "    ParseChoice(",22h,"-1",22h,") = invalid",0
pcSlashName BYTE "    ParseChoice(",22h,"/",22h,") = invalid",0
pcColonName BYTE "    ParseChoice(",22h,":",22h,") = invalid",0

; ----- S2.1: BMP checks (T7) -----
; Test pictures are built in memory by MakeTestBmp, so the test
; does not depend on files or on the working folder.
TEST_BMP_MAX = 256                            ; biggest test picture: 54 + 24*3 = 126 bytes
testBmp      BYTE TEST_BMP_MAX DUP(0)
testBmpSize  DWORD 0                          ; file size from MakeTestBmp
t7w1Name     BYTE "T7  width 1, 24-bit, height 3 accepted",0
t7w5Name     BYTE "T7  width 5, 24-bit, height 3 accepted",0
t7w7Name     BYTE "T7  width 7, 24-bit, height 3 accepted",0
t7w8Name     BYTE "T7  width 8, 24-bit, height 3 accepted",0
t7NotBmName  BYTE "T7  not 'BM' rejected with error 2",0
t7SmallName  BYTE "T7  file under 54 bytes rejected with error 2",0
t7HdrName    BYTE "T7  info header size 12 rejected with error 2",0
t7ZeroWName  BYTE "T7  width 0 rejected with error 2",0
t7ZeroHName  BYTE "T7  height 0 rejected with error 2",0
t7Bits8Name  BYTE "T7  8-bit picture rejected with error 3",0
t7ComprName  BYTE "T7  compressed picture rejected with error 3",0
t7TopName    BYTE "T7  negative height (top-down) rejected with error 3",0
t7TruncName  BYTE "T7  truncated picture (1 byte short) rejected with error 2",0
stride1Name  BYTE "    GetStride(1) = 4",0
stride5Name  BYTE "    GetStride(5) = 16",0
stride7Name  BYTE "    GetStride(7) = 24",0
stride8Name  BYTE "    GetStride(8) = 24",0
carr5Name    BYTE "    carriers of 5 x 3 picture = 45",0
carr8Name    BYTE "    carriers of 8 x 3 picture = 72",0
cap45Name    BYTE "    GetCapacity(45) = 0",0
cap448Name   BYTE "    GetCapacity(448) = 0",0
cap456Name   BYTE "    GetCapacity(456) = 1",0
cap9216Name  BYTE "    GetCapacity(9216) = 1096 (64 x 48 picture)",0

; ----- S2.3: carrier offsets and output copy -----
; Test pictures start their pixels at bfOffBits = 54.
w5c0Name     BYTE "    width 5: carrier 0  -> offset 54 (bfOffBits+0)",0
w5c14Name    BYTE "    width 5: carrier 14 -> offset 68 (bfOffBits+14)",0
w5c15Name    BYTE "    width 5: carrier 15 -> offset 70 (bfOffBits+16)",0
w5c44Name    BYTE "    width 5: carrier 44 (last) -> offset 100 (bfOffBits+46)",0
w7c20Name    BYTE "    width 7: carrier 20 -> offset 74 (bfOffBits+20)",0
w7c21Name    BYTE "    width 7: carrier 21 -> offset 78 (bfOffBits+24)",0
w7c62Name    BYTE "    width 7: carrier 62 (last) -> offset 122 (bfOffBits+68)",0
w8c24Name    BYTE "    width 8: carrier 24 -> offset 78 (no padding)",0
copyOkName   BYTE "    MakeOutputCopy returns OK",0
copyNewName  BYTE "    the copy is a different buffer",0
copySameName BYTE "    the copy equals the original (126 bytes)",0
copyPtr      DWORD 0

; ----- S2.2: AES tables and key expansion (T2) -----
EXTERN sbox:BYTE                              ; PUBLIC in aes.asm
aesKey       BYTE 02Bh,07Eh,015h,016h,028h,0AEh,0D2h,0A6h  ; FIPS-197 / NIST key
             BYTE 0ABh,0F7h,015h,088h,009h,0CFh,04Fh,03Ch
sboxRow0     BYTE 063h,07Ch,077h,07Bh,0F2h,06Bh,06Fh,0C5h  ; S-box first row (typed
             BYTE 030h,001h,067h,02Bh,0FEh,0D7h,0ABh,076h  ; from FIPS-197 Figure 7)
words4to7    BYTE 0A0h,0FAh,0FEh,017h, 088h,054h,02Ch,0B1h ; FIPS-197 Appendix A.1
             BYTE 023h,0A3h,039h,039h, 02Ah,06Ch,076h,005h
words40to43  BYTE 0D0h,014h,0F9h,0A8h, 0C9h,0EEh,025h,089h
             BYTE 0E1h,03Fh,00Ch,0C8h, 0B6h,063h,00Ch,0A6h
roundKeys    BYTE 176 DUP(0)                  ; 11 round keys of 16 bytes
t2Sbox00Name BYTE "T2  S-box[00] = 63",0
t2Sbox53Name BYTE "T2  S-box[53] = ED",0
t2Row0Name   BYTE "T2  S-box first row = 63 7c 77 7b ... ab 76",0
t2Key0Name   BYTE "T2  round key words 0..3 = the key",0
t2Key4Name   BYTE "T2  words 4..7 = a0fafe17 88542cb1 23a33939 2a6c7605",0
t2Key40Name  BYTE "T2  words 40..43 = d014f9a8 c9ee2589 e13f0cc8 b6630ca6",0

; ----- S3.1: AES block (T1) -----
; FIPS-197 Appendix B. Each line of hex below is 16 bytes in memory order.
t1Plain      BYTE 032h,043h,0F6h,0A8h,088h,05Ah,030h,08Dh,031h,031h,098h,0A2h,0E0h,037h,007h,034h
t1Cipher     BYTE 039h,025h,084h,01Dh,002h,0DCh,009h,0FBh,0DCh,011h,085h,097h,019h,06Ah,00Bh,032h
r1Start      BYTE 019h,03Dh,0E3h,0BEh,0A0h,0F4h,0E2h,02Bh,09Ah,0C6h,08Dh,02Ah,0E9h,0F8h,048h,008h
r1AfterSub   BYTE 0D4h,027h,011h,0AEh,0E0h,0BFh,098h,0F1h,0B8h,0B4h,05Dh,0E5h,01Eh,041h,052h,030h
r1AfterShift BYTE 0D4h,0BFh,05Dh,030h,0E0h,0B4h,052h,0AEh,0B8h,041h,011h,0F1h,01Eh,027h,098h,0E5h
r1AfterMix   BYTE 004h,066h,081h,0E5h,0E0h,0CBh,019h,09Ah,048h,0F8h,0D3h,07Ah,028h,006h,026h,04Ch
r2Start      BYTE 0A4h,09Ch,07Fh,0F2h,068h,09Fh,035h,02Bh,06Bh,05Bh,0EAh,043h,002h,06Ah,050h,049h
aesWork      BYTE 16 DUP(0)                   ; state used by the step tests
aesOut       BYTE 16 DUP(0)
subName      BYTE "    SubBytes   (round 1 of FIPS-197 Appendix B)",0
shiftName    BYTE "    ShiftRows  (round 1 of FIPS-197 Appendix B)",0
mixName      BYTE "    MixColumns (round 1 of FIPS-197 Appendix B)",0
arkName      BYTE "    AddRoundKey(round 1 of FIPS-197 Appendix B)",0
t1Name       BYTE "T1  AES-128(3243f6a8...) = 3925841d02dc09fbdc118597196a0b32",0
t1InPlName   BYTE "    AesEncryptBlock with in = out (same buffer)",0
traceMsg     BYTE "    T1 failed: state after every round (compare with FIPS-197 Appendix B):",0

; ----- S4.1: AES-CTR (T3, T4) -----
; NIST SP 800-38A F.5.1 (CTR-AES128), first two blocks
ctrStart     BYTE 0F0h,0F1h,0F2h,0F3h,0F4h,0F5h,0F6h,0F7h,0F8h,0F9h,0FAh,0FBh,0FCh,0FDh,0FEh,0FFh
ctrSecond    BYTE 0F0h,0F1h,0F2h,0F3h,0F4h,0F5h,0F6h,0F7h,0F8h,0F9h,0FAh,0FBh,0FCh,0FDh,0FFh,000h
t3KeyStream  BYTE 0ECh,08Ch,0DFh,073h,098h,060h,07Ch,0B0h,0F2h,0D2h,016h,075h,0EAh,09Eh,0A1h,0E4h
t3Plain      BYTE 06Bh,0C1h,0BEh,0E2h,02Eh,040h,09Fh,096h,0E9h,03Dh,07Eh,011h,073h,093h,017h,02Ah
             BYTE 0AEh,02Dh,08Ah,057h,01Eh,003h,0ACh,09Ch,09Eh,0B7h,06Fh,0ACh,045h,0AFh,08Eh,051h
t3Cipher     BYTE 087h,04Dh,061h,091h,0B6h,020h,0E3h,026h,01Bh,0EFh,068h,064h,099h,00Dh,0B6h,0CEh
             BYTE 098h,006h,0F6h,06Bh,079h,070h,0FDh,0FFh,086h,017h,018h,07Bh,0B9h,0FFh,0FDh,0FFh
ctrWork      BYTE 32 DUP(0)
ctrCopy      BYTE 16 DUP(0)
incIn1       BYTE 15 DUP(0), 0FFh                 ; 00..00 FF
incOut1      BYTE 14 DUP(0), 001h, 000h           ; 00..01 00
incIn2       BYTE 16 DUP(0FFh)                    ; FF..FF
incOut2      BYTE 16 DUP(0)                       ; wraps to 00..00
incIn3       BYTE 000h, 15 DUP(0FFh)              ; 00 FF..FF
incOut3      BYTE 001h, 15 DUP(000h)              ; 01 00..00
t3KsName     BYTE "T3  keystream AES(f0f1...feff) = ec8cdf7398607cb0f2d21675ea9ea1e4",0
t3CtName     BYTE "T3  AesCtr 16 bytes = 874d6191b620e3261bef6864990db6ce",0
t3Ct2Name    BYTE "T3  AesCtr 32 bytes (counter ...feff -> ...ff00) = 874d...b6ce 9806...fdff",0
t3SameName   BYTE "    AesCtr leaves the caller's counter block unchanged",0
inc1Name     BYTE "    IncCounter128(00..00FF) = 00..0100",0
inc2Name     BYTE "    IncCounter128(FF..FF) = 00..00 (wraps)",0
inc3Name     BYTE "    IncCounter128(00FF..FF) = 0100..00",0
T4_MAX = 1000
t4Orig       BYTE T4_MAX DUP(0)                   ; pattern, never changed
t4Buf        BYTE T4_MAX DUP(0)                   ; encrypted and decrypted
t4Len0Name   BYTE "T4  CTR twice gives the original, length 0",0
t4Len1Name   BYTE "T4  CTR twice gives the original, length 1",0
t4Len15Name  BYTE "T4  CTR twice gives the original, length 15",0
t4Len16Name  BYTE "T4  CTR twice gives the original, length 16",0
t4Len17Name  BYTE "T4  CTR twice gives the original, length 17",0
t4Len1000Name BYTE "T4  CTR twice gives the original, length 1000",0

.code

; ------------------------------------------------------------
; ReportResult: print "<name>: PASS" or "<name>: FAIL" and count it.
; Receives: pName = test name, passed = 1 if passed, 0 if failed
; ------------------------------------------------------------
ReportResult PROC, pName:PTR BYTE, passed:DWORD
    INVOKE PrintText, pName
    cmp  passed, 0
    je   Failed
    INVOKE PrintText, ADDR passText
    inc  passCount
    jmp  Done
Failed:
    INVOKE PrintText, ADDR failText
    inc  failCount
Done:
    INVOKE PrintCrlf
    ret
ReportResult ENDP

; ------------------------------------------------------------
; CheckEqual32: compare a 32-bit result with the expected value,
; report PASS/FAIL, and on FAIL also print both values in hex.
; Receives: pName, gotValue, expectedValue
; ------------------------------------------------------------
CheckEqual32 PROC USES eax, pName:PTR BYTE, gotValue:DWORD, expectedValue:DWORD
    mov  eax, gotValue
    cmp  eax, expectedValue
    jne  NotEqual
    INVOKE ReportResult, pName, 1
    ret
NotEqual:
    INVOKE ReportResult, pName, 0
    INVOKE PrintText, ADDR expectText
    INVOKE PrintHex32, expectedValue
    INVOKE PrintText, ADDR gotText
    INVOKE PrintHex32, gotValue
    INVOKE PrintCrlf
    ret
CheckEqual32 ENDP

; ------------------------------------------------------------
; CheckBytes: compare len bytes at pGot with pExpected and report
; PASS/FAIL. On FAIL also print both in hex.
; Receives: pName, pGot, pExpected, len
; Returns:  EAX = 1 if equal (PASS), 0 if not (FAIL)
; ------------------------------------------------------------
CheckBytes PROC USES ecx esi edi, pName:PTR BYTE, pGot:PTR BYTE, pExpected:PTR BYTE, len:DWORD
    mov  esi, pGot
    mov  edi, pExpected
    mov  ecx, len
    cld
    repe cmpsb                          ; stops at the first different byte
    jne  NotEqual                       ; (with len 0 the flags say "equal")
    INVOKE ReportResult, pName, 1
    mov  eax, 1
    ret
NotEqual:
    INVOKE ReportResult, pName, 0
    INVOKE PrintText, ADDR expectText
    INVOKE PrintHexBytes, pExpected, len
    INVOKE PrintCrlf
    INVOKE PrintText, ADDR gotText2
    INVOKE PrintHexBytes, pGot, len
    INVOKE PrintCrlf
    mov  eax, 0
    ret
CheckBytes ENDP

; ------------------------------------------------------------
; TestCrc (S1.2): CRC32 known answers.
; ------------------------------------------------------------
TestCrc PROC
    INVOKE CalcCrc32, ADDR crcInput, LENGTHOF crcInput
    INVOKE CheckEqual32, ADDR t5Name, eax, 0CBF43926h

    INVOKE CalcCrc32, ADDR crcA, LENGTHOF crcA
    INVOKE CheckEqual32, ADDR crcAName, eax, 0E8B7BE43h

    INVOKE CalcCrc32, ADDR crcInput, 0
    INVOKE CheckEqual32, ADDR crcEmptyName, eax, 0
    ret
TestCrc ENDP

; ------------------------------------------------------------
; TestFiles (S1.3): save a 256-byte pattern, load it back and
; compare; also an empty file and a missing file.
; The temporary file is deleted at the end.
; ------------------------------------------------------------
TestFiles PROC USES ecx esi edi
    ; fill testData with 0,1,2,...,255
    mov  ecx, 0
FillLoop:
    mov  testData[ecx], cl
    inc  ecx
    cmp  ecx, 256
    jb   FillLoop

    ; save and load back
    INVOKE SaveFile, ADDR tmpFileName, ADDR testData, 256
    INVOKE CheckEqual32, ADDR saveName, eax, ERR_OK
    INVOKE LoadFile, ADDR tmpFileName, ADDR loadedPtr, ADDR loadedSize
    INVOKE CheckEqual32, ADDR loadName, eax, ERR_OK
    INVOKE CheckEqual32, ADDR sizeName, loadedSize, 256

    ; compare the bytes (only if the size is right)
    cmp  loadedSize, 256
    jne  NotSame
    mov  esi, loadedPtr
    mov  edi, OFFSET testData
    mov  ecx, 256
    cld                                 ; compare forwards
    repe cmpsb                          ; stop at the first different byte
    jne  NotSame                        ; ZF = 0: a byte was different
    INVOKE ReportResult, ADDR sameName, 1
    jmp  CompareDone
NotSame:
    INVOKE ReportResult, ADDR sameName, 0
CompareDone:
    INVOKE FreeBuf, loadedPtr

    ; empty file: save 0 bytes, load back, size must be 0
    INVOKE SaveFile, ADDR tmpFileName, ADDR testData, 0
    INVOKE LoadFile, ADDR tmpFileName, ADDR loadedPtr, ADDR loadedSize
    mov  ecx, 0                         ; ECX = 1 if both OK and size 0
    cmp  eax, ERR_OK
    jne  EmptyDone
    cmp  loadedSize, 0
    jne  EmptyDone
    mov  ecx, 1
EmptyDone:
    INVOKE ReportResult, ADDR emptyName, ecx
    INVOKE FreeBuf, loadedPtr
    INVOKE DeleteFile, ADDR tmpFileName

    ; a file that does not exist
    INVOKE LoadFile, ADDR missingName, ADDR loadedPtr, ADDR loadedSize
    INVOKE CheckEqual32, ADDR missingTest, eax, ERR_FILE
    ret
TestFiles ENDP

; ------------------------------------------------------------
; TestErrors (S1.4): check the 2D error message table.
; ------------------------------------------------------------
TestErrors PROC USES ebx ecx edi
    ; every code 0..ERR_LAST must give a real, non-empty message
    INVOKE GetErrorText, 99             ; address of "Unknown error"
    mov  edi, eax
    mov  ecx, 1                         ; ECX = 1 while all rows are fine
    mov  ebx, 0                         ; EBX = error code
RowLoop:
    INVOKE GetErrorText, ebx
    cmp  eax, edi
    je   RowBad                         ; gave "Unknown error"
    cmp  BYTE PTR [eax], 0
    jne  RowNext                        ; message is not empty
RowBad:
    mov  ecx, 0
RowNext:
    inc  ebx
    cmp  ebx, ERR_LAST
    jbe  RowLoop
    INVOKE ReportResult, ADDR allRowsName, ecx

    ; row 1 and the last row hold the right text (checks errTable + code*64)
    INVOKE GetErrorText, ERR_FILE
    INVOKE Str_compare, eax, ADDR err1Text
    call ZeroFlagToEcx
    INVOKE ReportResult, ADDR row1Name, ecx

    INVOKE GetErrorText, ERR_INPUT
    INVOKE Str_compare, eax, ADDR err11Text
    call ZeroFlagToEcx
    INVOKE ReportResult, ADDR row11Name, ecx

    ; codes outside the table
    mov  ebx, 1                         ; EBX = 1 while both are right
    INVOKE GetErrorText, ERR_LAST + 1
    INVOKE Str_compare, eax, ADDR unknownText
    je   FirstOk
    mov  ebx, 0
FirstOk:
    INVOKE GetErrorText, 0FFFFFFFFh
    INVOKE Str_compare, eax, ADDR unknownText
    je   SecondOk
    mov  ebx, 0
SecondOk:
    INVOKE ReportResult, ADDR unknownName, ebx
    ret
TestErrors ENDP

; ------------------------------------------------------------
; ZeroFlagToEcx: ECX = 1 if the zero flag is set (strings equal),
; otherwise ECX = 0. Used after Str_compare.
; ------------------------------------------------------------
ZeroFlagToEcx PROC
    mov  ecx, 0                         ; MOV does not change the flags
    jne  NotEqual
    mov  ecx, 1
NotEqual:
    ret
ZeroFlagToEcx ENDP

; ------------------------------------------------------------
; TestChoice (S1.4): menu input checking with good and bad input.
; -1 (FFFFFFFF) means "invalid".
; ------------------------------------------------------------
TestChoice PROC
    INVOKE ParseChoice, ADDR in0, 1, 7
    INVOKE CheckEqual32, ADDR pc0Name, eax, 0
    INVOKE ParseChoice, ADDR in7, 1, 7
    INVOKE CheckEqual32, ADDR pc7Name, eax, 7
    INVOKE ParseChoice, ADDR in8, 1, 7
    INVOKE CheckEqual32, ADDR pc8Name, eax, -1
    INVOKE ParseChoice, ADDR inA, 1, 7
    INVOKE CheckEqual32, ADDR pcAName, eax, -1
    INVOKE ParseChoice, ADDR in12, 2, 7
    INVOKE CheckEqual32, ADDR pc12Name, eax, -1
    INVOKE ParseChoice, ADDR in0, 0, 7          ; length 0 = just Enter
    INVOKE CheckEqual32, ADDR pcEmptyName, eax, -1
    INVOKE ParseChoice, ADDR inSp1, 2, 7
    INVOKE CheckEqual32, ADDR pcSp1Name, eax, -1
    INVOKE ParseChoice, ADDR inMinus, 2, 7
    INVOKE CheckEqual32, ADDR pcMinusName, eax, -1
    INVOKE ParseChoice, ADDR inSlash, 1, 7
    INVOKE CheckEqual32, ADDR pcSlashName, eax, -1
    INVOKE ParseChoice, ADDR inColon, 1, 7
    INVOKE CheckEqual32, ADDR pcColonName, eax, -1
    ret
TestChoice ENDP

; ------------------------------------------------------------
; MakeTestBmp (S2.1): build a small BMP file in testBmp.
; Pixel bytes are 0,1,2,... (the low byte of the file offset).
; Receives: imgWidth, imgHeight (negative = top-down),
;           bitCount (24 for a good picture), compr (0 = none)
; Returns:  EAX = file size = 54 + stride * |height|
;           (also stored in testBmpSize)
; ------------------------------------------------------------
MakeTestBmp PROC USES ebx ecx edx edi, imgWidth:DWORD, imgHeight:SDWORD, bitCount:DWORD, compr:DWORD
    ; fill the whole buffer with 0,1,2,...
    mov  ecx, 0
FillLoop:
    mov  testBmp[ecx], cl
    inc  ecx
    cmp  ecx, TEST_BMP_MAX
    jb   FillLoop

    ; EBX = pixel bytes = stride * |height|
    INVOKE GetStride, imgWidth
    mov  ebx, eax
    mov  eax, imgHeight
    cmp  eax, 0
    jge  HeightOk
    neg  eax                            ; |height|
HeightOk:
    mul  ebx                            ; EAX = stride * |height|
    mov  ebx, eax

    ; file header (offset 0)
    mov  edi, OFFSET testBmp
    mov  (BMPFILEHDR PTR [edi]).bfType, BMP_SIGNATURE   ; 'BM'
    mov  eax, ebx
    add  eax, BMP_MIN_SIZE
    mov  (BMPFILEHDR PTR [edi]).bfSize, eax
    mov  (BMPFILEHDR PTR [edi]).bfReserved1, 0
    mov  (BMPFILEHDR PTR [edi]).bfReserved2, 0
    mov  (BMPFILEHDR PTR [edi]).bfOffBits, BMP_MIN_SIZE ; pixels right after the headers

    ; info header (offset 14)
    add  edi, BMP_INFO_START
    mov  (BMPINFOHDR PTR [edi]).biSize, 40
    mov  eax, imgWidth
    mov  (BMPINFOHDR PTR [edi]).biWidth, eax
    mov  eax, imgHeight
    mov  (BMPINFOHDR PTR [edi]).biHeight, eax
    mov  (BMPINFOHDR PTR [edi]).biPlanes, 1
    mov  eax, bitCount
    mov  (BMPINFOHDR PTR [edi]).biBitCount, ax
    mov  eax, compr
    mov  (BMPINFOHDR PTR [edi]).biCompression, eax
    mov  (BMPINFOHDR PTR [edi]).biSizeImage, ebx
    mov  (BMPINFOHDR PTR [edi]).biXPelsPerMeter, 0
    mov  (BMPINFOHDR PTR [edi]).biYPelsPerMeter, 0
    mov  (BMPINFOHDR PTR [edi]).biClrUsed, 0
    mov  (BMPINFOHDR PTR [edi]).biClrImportant, 0

    mov  eax, ebx
    add  eax, BMP_MIN_SIZE              ; file size
    mov  testBmpSize, eax
    ret
MakeTestBmp ENDP

; ------------------------------------------------------------
; TestBmpRules (S2.1, T7): good pictures are accepted, bad ones are
; rejected with the right error code. Also stride, carriers
; and capacity values.
; ------------------------------------------------------------
TestBmpRules PROC USES edi
    ; ---- good pictures: widths 1, 5, 7, 8, height 3 ----
    INVOKE MakeTestBmp, 1, 3, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    INVOKE CheckEqual32, ADDR t7w1Name, eax, ERR_OK
    INVOKE MakeTestBmp, 5, 3, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    INVOKE CheckEqual32, ADDR t7w5Name, eax, ERR_OK
    INVOKE GetCarrierCount, ADDR testBmp
    INVOKE CheckEqual32, ADDR carr5Name, eax, 45
    INVOKE MakeTestBmp, 7, 3, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    INVOKE CheckEqual32, ADDR t7w7Name, eax, ERR_OK
    INVOKE MakeTestBmp, 8, 3, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    INVOKE CheckEqual32, ADDR t7w8Name, eax, ERR_OK
    INVOKE GetCarrierCount, ADDR testBmp
    INVOKE CheckEqual32, ADDR carr8Name, eax, 72

    ; ---- not a BMP: error 2 ----
    INVOKE MakeTestBmp, 5, 3, 24, 0
    mov  testBmp[1], 'X'                ; "BX" instead of "BM"
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    INVOKE CheckEqual32, ADDR t7NotBmName, eax, ERR_NOT_BMP

    INVOKE MakeTestBmp, 5, 3, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, 53 ; smaller than the two headers
    INVOKE CheckEqual32, ADDR t7SmallName, eax, ERR_NOT_BMP

    INVOKE MakeTestBmp, 5, 3, 24, 0
    mov  edi, OFFSET testBmp + BMP_INFO_START
    mov  (BMPINFOHDR PTR [edi]).biSize, 12  ; old OS/2 header size
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    INVOKE CheckEqual32, ADDR t7HdrName, eax, ERR_NOT_BMP

    INVOKE MakeTestBmp, 0, 3, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    INVOKE CheckEqual32, ADDR t7ZeroWName, eax, ERR_NOT_BMP

    INVOKE MakeTestBmp, 5, 0, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    INVOKE CheckEqual32, ADDR t7ZeroHName, eax, ERR_NOT_BMP

    ; ---- a BMP we do not support: error 3 ----
    INVOKE MakeTestBmp, 5, 3, 8, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    INVOKE CheckEqual32, ADDR t7Bits8Name, eax, ERR_UNSUPPORTED

    INVOKE MakeTestBmp, 5, 3, 24, 1
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    INVOKE CheckEqual32, ADDR t7ComprName, eax, ERR_UNSUPPORTED

    INVOKE MakeTestBmp, 5, -3, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    INVOKE CheckEqual32, ADDR t7TopName, eax, ERR_UNSUPPORTED

    ; ---- truncated: the last pixel byte is missing: error 2 ----
    INVOKE MakeTestBmp, 5, 3, 24, 0
    dec  eax                            ; pretend the file is 1 byte shorter
    INVOKE ValidateBmp, ADDR testBmp, eax
    INVOKE CheckEqual32, ADDR t7TruncName, eax, ERR_NOT_BMP

    ; ---- stride and capacity values ----
    INVOKE GetStride, 1
    INVOKE CheckEqual32, ADDR stride1Name, eax, 4
    INVOKE GetStride, 5
    INVOKE CheckEqual32, ADDR stride5Name, eax, 16
    INVOKE GetStride, 7
    INVOKE CheckEqual32, ADDR stride7Name, eax, 24
    INVOKE GetStride, 8
    INVOKE CheckEqual32, ADDR stride8Name, eax, 24
    INVOKE GetCapacity, 45
    INVOKE CheckEqual32, ADDR cap45Name, eax, 0
    INVOKE GetCapacity, 448
    INVOKE CheckEqual32, ADDR cap448Name, eax, 0
    INVOKE GetCapacity, 456
    INVOKE CheckEqual32, ADDR cap456Name, eax, 1
    INVOKE GetCapacity, 9216
    INVOKE CheckEqual32, ADDR cap9216Name, eax, 1096
    ret
TestBmpRules ENDP

; ------------------------------------------------------------
; TestCarriers (S2.3): CarrierOffset on width 5, 7 and 8
; pictures, and MakeOutputCopy.
; ------------------------------------------------------------
TestCarriers PROC USES ecx
    INVOKE MakeTestBmp, 5, 3, 24, 0     ; stride 16: 1 padding byte per row
    INVOKE CarrierOffset, ADDR testBmp, 0
    INVOKE CheckEqual32, ADDR w5c0Name, eax, 54
    INVOKE CarrierOffset, ADDR testBmp, 14
    INVOKE CheckEqual32, ADDR w5c14Name, eax, 68
    INVOKE CarrierOffset, ADDR testBmp, 15
    INVOKE CheckEqual32, ADDR w5c15Name, eax, 70
    INVOKE CarrierOffset, ADDR testBmp, 44
    INVOKE CheckEqual32, ADDR w5c44Name, eax, 100

    INVOKE MakeTestBmp, 7, 3, 24, 0     ; stride 24: 3 padding bytes per row
    INVOKE CarrierOffset, ADDR testBmp, 20
    INVOKE CheckEqual32, ADDR w7c20Name, eax, 74
    INVOKE CarrierOffset, ADDR testBmp, 21
    INVOKE CheckEqual32, ADDR w7c21Name, eax, 78
    INVOKE CarrierOffset, ADDR testBmp, 62
    INVOKE CheckEqual32, ADDR w7c62Name, eax, 122

    INVOKE MakeTestBmp, 8, 3, 24, 0     ; stride 24 = 8*3: no padding
    INVOKE CarrierOffset, ADDR testBmp, 24
    INVOKE CheckEqual32, ADDR w8c24Name, eax, 78

    ; copy the 8 x 3 picture (126 bytes) and compare
    INVOKE MakeOutputCopy, ADDR testBmp, testBmpSize, ADDR copyPtr
    INVOKE CheckEqual32, ADDR copyOkName, eax, ERR_OK
    mov  ecx, 0
    cmp  copyPtr, 0
    je   NotNew                         ; no buffer at all
    cmp  copyPtr, OFFSET testBmp
    je   NotNew                         ; same buffer: not a copy
    mov  ecx, 1
NotNew:
    INVOKE ReportResult, ADDR copyNewName, ecx
    INVOKE CheckBytes, ADDR copySameName, copyPtr, ADDR testBmp, testBmpSize
    INVOKE FreeBuf, copyPtr
    ret
TestCarriers ENDP

; ------------------------------------------------------------
; TestAesTables (S2.2, T2): S-box values and the key schedule.
; ------------------------------------------------------------
TestAesTables PROC
    movzx eax, sbox[0]
    INVOKE CheckEqual32, ADDR t2Sbox00Name, eax, 63h
    movzx eax, sbox[53h]
    INVOKE CheckEqual32, ADDR t2Sbox53Name, eax, 0EDh
    INVOKE CheckBytes, ADDR t2Row0Name, ADDR sbox, ADDR sboxRow0, 16

    INVOKE KeyExpansion128, ADDR aesKey, ADDR roundKeys
    INVOKE CheckBytes, ADDR t2Key0Name, ADDR roundKeys, ADDR aesKey, 16
    INVOKE CheckBytes, ADDR t2Key4Name, ADDR roundKeys + 4*4, ADDR words4to7, 16
    INVOKE CheckBytes, ADDR t2Key40Name, ADDR roundKeys + 40*4, ADDR words40to43, 16
    ret
TestAesTables ENDP

; ------------------------------------------------------------
; CopyBlock16: copy 16 bytes from pSrc to pDst (test helper).
; ------------------------------------------------------------
CopyBlock16 PROC USES ecx esi edi, pSrc:PTR BYTE, pDst:PTR BYTE
    mov  esi, pSrc
    mov  edi, pDst
    mov  ecx, 16
    cld
    rep  movsb
    ret
CopyBlock16 ENDP

; ------------------------------------------------------------
; TestAesBlock (S3.1, T1): each round step on the Appendix B
; round 1 values, then the whole block. If T1 fails, run it again
; with tracing on so the state after every round is printed.
; Needs roundKeys from TestAesTables (key 2b7e1516...).
; ------------------------------------------------------------
TestAesBlock PROC
    INVOKE CopyBlock16, ADDR r1Start, ADDR aesWork
    INVOKE SubBytes, ADDR aesWork
    INVOKE CheckBytes, ADDR subName, ADDR aesWork, ADDR r1AfterSub, 16

    INVOKE CopyBlock16, ADDR r1AfterSub, ADDR aesWork
    INVOKE ShiftRows, ADDR aesWork
    INVOKE CheckBytes, ADDR shiftName, ADDR aesWork, ADDR r1AfterShift, 16

    INVOKE CopyBlock16, ADDR r1AfterShift, ADDR aesWork
    INVOKE MixColumns, ADDR aesWork
    INVOKE CheckBytes, ADDR mixName, ADDR aesWork, ADDR r1AfterMix, 16

    INVOKE CopyBlock16, ADDR r1AfterMix, ADDR aesWork
    INVOKE AddRoundKey, ADDR aesWork, ADDR roundKeys + 16   ; round key 1
    INVOKE CheckBytes, ADDR arkName, ADDR aesWork, ADDR r2Start, 16

    ; the whole block
    INVOKE KeyExpansion128, ADDR aesKey, ADDR roundKeys
    INVOKE AesEncryptBlock, ADDR roundKeys, ADDR t1Plain, ADDR aesOut
    INVOKE CheckBytes, ADDR t1Name, ADDR aesOut, ADDR t1Cipher, 16
IF DEBUG
    cmp  eax, 1
    je   T1Passed
    INVOKE PrintText, ADDR traceMsg     ; failed: show every round
    INVOKE PrintCrlf
    INVOKE AesSetTrace, 1
    INVOKE AesEncryptBlock, ADDR roundKeys, ADDR t1Plain, ADDR aesOut
    INVOKE AesSetTrace, 0
T1Passed:
ENDIF

    ; in and out may be the same buffer
    INVOKE CopyBlock16, ADDR t1Plain, ADDR aesWork
    INVOKE AesEncryptBlock, ADDR roundKeys, ADDR aesWork, ADDR aesWork
    INVOKE CheckBytes, ADDR t1InPlName, ADDR aesWork, ADDR t1Cipher, 16
    ret
TestAesBlock ENDP

; ------------------------------------------------------------
; TestCtr (S4.1, T3): counter increment and the NIST CTR vector.
; ------------------------------------------------------------
TestCtr PROC
    ; IncCounter128 with carries
    INVOKE CopyBlock16, ADDR incIn1, ADDR ctrCopy
    INVOKE IncCounter128, ADDR ctrCopy
    INVOKE CheckBytes, ADDR inc1Name, ADDR ctrCopy, ADDR incOut1, 16
    INVOKE CopyBlock16, ADDR incIn2, ADDR ctrCopy
    INVOKE IncCounter128, ADDR ctrCopy
    INVOKE CheckBytes, ADDR inc2Name, ADDR ctrCopy, ADDR incOut2, 16
    INVOKE CopyBlock16, ADDR incIn3, ADDR ctrCopy
    INVOKE IncCounter128, ADDR ctrCopy
    INVOKE CheckBytes, ADDR inc3Name, ADDR ctrCopy, ADDR incOut3, 16

    ; keystream block = AES(key, counter)
    INVOKE KeyExpansion128, ADDR aesKey, ADDR roundKeys
    INVOKE AesEncryptBlock, ADDR roundKeys, ADDR ctrStart, ADDR aesOut
    INVOKE CheckBytes, ADDR t3KsName, ADDR aesOut, ADDR t3KeyStream, 16

    ; one block through AesCtr
    INVOKE CopyBlock16, ADDR t3Plain, ADDR ctrWork
    INVOKE AesCtr, ADDR aesKey, ADDR ctrStart, ADDR ctrWork, 16
    INVOKE CheckBytes, ADDR t3CtName, ADDR ctrWork, ADDR t3Cipher, 16

    ; two blocks: the counter must go from ...FEFF to ...FF00
    INVOKE CopyBlock16, ADDR t3Plain, ADDR ctrWork
    INVOKE CopyBlock16, ADDR t3Plain + 16, ADDR ctrWork + 16
    INVOKE CopyBlock16, ADDR ctrStart, ADDR ctrCopy
    INVOKE AesCtr, ADDR aesKey, ADDR ctrCopy, ADDR ctrWork, 32
    INVOKE CheckBytes, ADDR t3Ct2Name, ADDR ctrWork, ADDR t3Cipher, 32
    INVOKE CheckBytes, ADDR t3SameName, ADDR ctrCopy, ADDR ctrStart, 16
    ret
TestCtr ENDP

; ------------------------------------------------------------
; CtrTwice (S4.1, T4 helper): encrypt the first len bytes of t4Buf
; twice and check:
;   - after the first pass the bytes changed (if len > 0)
;   - after the second pass all 1000 bytes equal the original
;     (so bytes after len were never touched)
; Receives: len, pName
; ------------------------------------------------------------
CtrTwice PROC USES ecx esi edi, len:DWORD, pName:PTR BYTE
    ; t4Buf = t4Orig
    mov  esi, OFFSET t4Orig
    mov  edi, OFFSET t4Buf
    mov  ecx, T4_MAX
    cld
    rep  movsb

    INVOKE AesCtr, ADDR aesKey, ADDR ctrStart, ADDR t4Buf, len

    ; first pass must change the data (a 1-byte or longer block)
    cmp  len, 0
    je   SecondPass
    mov  esi, OFFSET t4Orig
    mov  edi, OFFSET t4Buf
    mov  ecx, len
    repe cmpsb
    jne  SecondPass                     ; some byte differs: good
    INVOKE ReportResult, pName, 0       ; nothing changed: encryption did nothing
    ret

SecondPass:
    INVOKE AesCtr, ADDR aesKey, ADDR ctrStart, ADDR t4Buf, len
    INVOKE CheckBytes, pName, ADDR t4Buf, ADDR t4Orig, T4_MAX
    ret
CtrTwice ENDP

; ------------------------------------------------------------
; TestCtrTwice (S4.1, T4): lengths 0, 1, 15, 16, 17 and 1000.
; ------------------------------------------------------------
TestCtrTwice PROC USES eax ecx
    ; t4Orig = 0, 7, 14, ... (i * 7, low byte)
    mov  ecx, 0
    mov  al, 0
FillLoop:
    mov  t4Orig[ecx], al
    add  al, 7
    inc  ecx
    cmp  ecx, T4_MAX
    jb   FillLoop

    INVOKE CtrTwice, 0, ADDR t4Len0Name
    INVOKE CtrTwice, 1, ADDR t4Len1Name
    INVOKE CtrTwice, 15, ADDR t4Len15Name
    INVOKE CtrTwice, 16, ADDR t4Len16Name
    INVOKE CtrTwice, 17, ADDR t4Len17Name
    INVOKE CtrTwice, 1000, ADDR t4Len1000Name
    ret
TestCtrTwice ENDP

; ------------------------------------------------------------
; RunAllTests: run every test and print a summary.
; Returns: EAX = number of failed tests (0 = all passed)
; ------------------------------------------------------------
RunAllTests PROC
    mov  passCount, 0
    mov  failCount, 0
    INVOKE PrintText, ADDR titleText
    INVOKE PrintCrlf

    INVOKE TestCrc                      ; S1.2
    INVOKE TestFiles                    ; S1.3
    INVOKE TestErrors                   ; S1.4
    INVOKE TestChoice                   ; S1.4
    INVOKE TestBmpRules                    ; S2.1 (T7)
    INVOKE TestCarriers                 ; S2.3
    INVOKE TestAesTables                ; S2.2 (T2)
    INVOKE TestAesBlock                 ; S3.1 (T1)
    INVOKE TestCtr                      ; S4.1 (T3)
    INVOKE TestCtrTwice                 ; S4.1 (T4)

    ; summary line: "Passed: N   Failed: M"
    INVOKE PrintText, ADDR sumText1
    INVOKE PrintDec32, passCount
    INVOKE PrintText, ADDR sumText2
    INVOKE PrintDec32, failCount
    INVOKE PrintCrlf
    cmp  failCount, 0
    jne  SomeFailed
    INVOKE PrintText, ADDR allOkText
    jmp  SummaryDone
SomeFailed:
    INVOKE PrintText, ADDR someBadText
SummaryDone:
    INVOKE PrintCrlf
    mov  eax, failCount
    ret
RunAllTests ENDP

END
