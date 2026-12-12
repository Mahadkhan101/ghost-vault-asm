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
