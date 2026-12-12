; ============================================================
; util.asm - helper procedures
;   Printing:     PrintText, PrintCrlf, PrintHex32, PrintDec32, PrintHexBytes,
;                 PrintFixed (with RoundScaled, uses the FPU)
;   Command line: NextArg
;   S1.3: LoadFile, SaveFile, FreeBuf
;   S1.4: ShowError (error message table)
;   S5.2: AllocBuf, WipeBytes, ReadPassword
;   S6.2: PrintDecPadded, PrintPadded, ParseNumber (catalog table and menu)
; No "END main" here: only main.asm has the program start.
; ============================================================

INCLUDE ghost.inc

; ---------- Error message table (S1.4) ----------
; A 2D array of characters: one row per error code, every row
; ERR_MSG_LEN bytes long. Row n starts at errTable + n*ERR_MSG_LEN.
ERR_MSG_LEN = 64

; ERRROW macro: store the text, then fill the rest of the row
; with zero bytes so every row is exactly ERR_MSG_LEN bytes.
; (If a text is too long, the DUP count goes negative and the
; assembler stops with an error, so a row can never overflow.)
ERRROW MACRO text
    LOCAL rowStart
rowStart BYTE text
    BYTE (ERR_MSG_LEN - ($ - rowStart)) DUP(0)
ENDM

.data
errTable LABEL BYTE
    ERRROW "OK"                                                 ; 0  ERR_OK
    ERRROW "Could not open or read the file"                    ; 1  ERR_FILE
    ERRROW "Not a valid BMP file"                               ; 2  ERR_NOT_BMP
    ERRROW "Unsupported BMP (need 24-bit, uncompressed, bottom-up)" ; 3 ERR_UNSUPPORTED
    ERRROW "Secret file is too big for this picture"            ; 4  ERR_TOO_BIG
    ERRROW "No Ghost-Vault data found in this picture"          ; 5  ERR_NO_VAULT
    ERRROW "Wrong password or damaged data"                     ; 6  ERR_BAD_PASSWORD
    ERRROW "Could not write the output file"                    ; 7  ERR_WRITE
    ERRROW "Out of memory"                                      ; 8  ERR_MEMORY
    ERRROW "Cancelled by user (ESC)"                            ; 9  ERR_CANCELLED
    ERRROW "Catalog is full"                                    ; 10 ERR_CATALOG_FULL
    ERRROW "Invalid input"                                      ; 11 ERR_INPUT
    ERRROW "The two pictures do not have the same width and height" ; 12 ERR_SIZE_MISMATCH
    ERRROW "Catalog file is damaged, starting with an empty catalog" ; 13 ERR_CATALOG_BAD
unknownErrText BYTE "Unknown error",0
errorWord      BYTE "Error ",0
colonText      BYTE ": ",0

crlfText  BYTE 0Dh,0Ah,0
pointText BYTE ".",0
zeroText  BYTE "0",0
starText  BYTE "*",0
spaceText BYTE " ",0
eraseText BYTE 8," ",8,0            ; backspace, space, backspace: removes one *
hexDigits BYTE "0123456789ABCDEF"
hexText   BYTE 9 DUP(0)             ; 8 hex digits + zero byte
decText   BYTE 11 DUP(0)            ; up to 10 decimal digits + zero byte

.code

; ------------------------------------------------------------
; PrintText: write a zero-terminated text to standard output.
; We use WriteFile (not Irvine's WriteString) so the text also
; appears when the output is redirected, e.g. GhostVault.exe /selftest > out.txt
; Receives: pText = address of the text
; Returns:  nothing, all registers kept
;
; S8.3: this procedure builds its stack frame by hand with ENTER
; and LEAVE (OPTION PROLOGUE:NONE stops MASM from making its own).
; The frame after "enter 12, 0":
;   [ebp+8]  = pText             (the parameter, pushed by the caller)
;   [ebp+4]  = return address
;   [ebp]    = old EBP           (pushed by ENTER)
;   [ebp-4]  = textLen           (3 local DWORDs = 12 bytes,
;   [ebp-8]  = hOut               made by ENTER: ESP = EBP - 12)
;   [ebp-12] = written
; ------------------------------------------------------------
OPTION PROLOGUE:NONE                    ; no automatic push ebp / mov ebp, esp
OPTION EPILOGUE:NONE                    ; no automatic leave / ret 4
PrintText PROC, pText:PTR BYTE
    enter 12, 0                         ; push ebp, mov ebp,esp, sub esp,12
    push eax                            ; keep the registers (no USES here)
    push ecx
    push edx
    INVOKE Str_length, DWORD PTR [ebp+8]    ; EAX = number of characters
    mov  [ebp-4], eax                   ; textLen
    INVOKE GetStdHandle, STD_OUTPUT_HANDLE
    mov  [ebp-8], eax                   ; hOut = handle of standard output
    lea  eax, [ebp-12]                  ; EAX = address of "written"
    INVOKE WriteFile, DWORD PTR [ebp-8], DWORD PTR [ebp+8], DWORD PTR [ebp-4], eax, NULL
    pop  edx
    pop  ecx
    pop  eax
    leave                               ; mov esp,ebp, pop ebp: locals are gone
    ret  4                              ; STDCALL: remove the 1 parameter (4 bytes)
PrintText ENDP
OPTION PROLOGUE:PrologueDef             ; back to normal for the other procedures
OPTION EPILOGUE:EpilogueDef

; ------------------------------------------------------------
; PrintCrlf: go to a new line (carriage return + line feed).
; ------------------------------------------------------------
PrintCrlf PROC
    INVOKE PrintText, ADDR crlfText
    ret
PrintCrlf ENDP

; ------------------------------------------------------------
; PrintHex32: print a 32-bit value as 8 hex digits, e.g. CBF43926
; Receives: value
; ------------------------------------------------------------
PrintHex32 PROC USES eax ebx ecx edi, value:DWORD
    mov  eax, value
    mov  edi, OFFSET hexText
    mov  ecx, 8                         ; 8 digits of 4 bits each
HexLoop:
    rol  eax, 4                         ; move the top 4 bits to the bottom
    mov  ebx, eax
    and  ebx, 0Fh                       ; EBX = one digit 0..15
    mov  bl, hexDigits[ebx]             ; turn it into '0'..'F'
    mov  [edi], bl
    inc  edi
    loop HexLoop
    mov  BYTE PTR [edi], 0              ; end of text
    INVOKE PrintText, ADDR hexText
    ret
PrintHex32 ENDP

; ------------------------------------------------------------
; PrintHexBytes: print count bytes as hex, 2 digits per byte,
; no spaces, in memory order. Example: 3925841D02DC...
; Used by the self-tests and the AES round printout.
; Receives: pBuf, count
; ------------------------------------------------------------
PrintHexBytes PROC USES eax ebx ecx esi, pBuf:PTR BYTE, count:DWORD
    mov  esi, pBuf
    mov  ecx, count
    jecxz Done                          ; nothing to print
ByteLoop:
    movzx eax, BYTE PTR [esi]
    mov  ebx, eax
    shr  ebx, 4                         ; high 4 bits
    mov  bl, hexDigits[ebx]
    mov  hexText[0], bl
    and  eax, 0Fh                       ; low 4 bits
    mov  al, hexDigits[eax]
    mov  hexText[1], al
    mov  hexText[2], 0
    INVOKE PrintText, ADDR hexText
    inc  esi
    loop ByteLoop
Done:
    ret
PrintHexBytes ENDP

; ------------------------------------------------------------
; RoundScaled: multiply a REAL8 by scale and round to the nearest
; whole number with the FPU (FISTP rounds to nearest by default).
; Example: 51.1411 with scale 100 -> 5114.
; Receives: pReal, scale (the result must fit in 32 bits)
; Returns:  EAX = the rounded value
;
; S8.3: stack frame made by hand with ENTER and LEAVE:
;   [ebp+12] = scale, [ebp+8] = pReal, [ebp+4] = return address,
;   [ebp] = old EBP, [ebp-4] = result (1 local DWORD)
; ------------------------------------------------------------
OPTION PROLOGUE:NONE
OPTION EPILOGUE:NONE
RoundScaled PROC, pReal:PTR REAL8, scale:DWORD
    enter 4, 0                          ; push ebp, mov ebp,esp, sub esp,4
    push esi
    mov  esi, [ebp+8]                   ; ESI = pReal
    fld  REAL8 PTR [esi]                ; ST(0) = value
    fimul DWORD PTR [ebp+12]            ; ST(0) = value * scale
    fistp DWORD PTR [ebp-4]             ; result = rounded value, pop
    mov  eax, [ebp-4]                   ; EAX = result
    pop  esi
    leave                               ; mov esp,ebp, pop ebp
    ret  8                              ; STDCALL: remove 2 parameters (8 bytes)
RoundScaled ENDP
OPTION PROLOGUE:PrologueDef
OPTION EPILOGUE:EpilogueDef

; ------------------------------------------------------------
; PrintFixed: print a positive REAL8 with a fixed number of digits
; after the decimal point, e.g. 51.14 or 0.5000.
;   scaled = round(value * 10^decimals)
;   print scaled / 10^decimals, ".", then the remainder with
;   leading zeros so it always has "decimals" digits.
; Receives: pReal, decimals (1..9)
; ------------------------------------------------------------
PrintFixed PROC USES eax ebx ecx edx, pReal:PTR REAL8, decimals:DWORD
    ; EBX = 10^decimals
    mov  ebx, 1
    mov  ecx, decimals
PowerLoop:
    imul ebx, ebx, 10
    loop PowerLoop

    INVOKE RoundScaled, pReal, ebx      ; EAX = value * 10^decimals
    mov  edx, 0                         ; clear EDX before DIV
    div  ebx                            ; EAX = whole part, EDX = fraction digits
    INVOKE PrintDec32, eax
    INVOKE PrintText, ADDR pointText

    ; leading zeros: while fraction < 10^(digits left - 1), print "0"
    mov  eax, ebx                       ; EAX = divisor, starts at 10^decimals
LeadingZeros:
    push edx
    mov  edx, 0
    mov  ecx, 10
    div  ecx                            ; divisor = divisor / 10
    pop  edx
    cmp  eax, 1
    jbe  ZerosDone                      ; last digit: PrintDec32 prints it
    cmp  edx, eax
    jae  ZerosDone                      ; fraction already has enough digits
    INVOKE PrintText, ADDR zeroText
    jmp  LeadingZeros
ZerosDone:
    INVOKE PrintDec32, edx
    ret
PrintFixed ENDP

; ------------------------------------------------------------
; PrintDec32: print an unsigned 32-bit value in decimal.
; Divides by 10 again and again; each remainder is one digit,
; filled in from the right end of decText.
; Receives: value
; ------------------------------------------------------------
PrintDec32 PROC USES eax ebx edx edi, value:DWORD
    mov  eax, value
    mov  edi, OFFSET decText + 10       ; last byte of the buffer
    mov  BYTE PTR [edi], 0              ; end of text
    mov  ebx, 10
DecLoop:
    mov  edx, 0                         ; clear EDX before DIV
    div  ebx                            ; EAX = EAX / 10, EDX = remainder
    add  dl, '0'                        ; remainder 0..9 -> '0'..'9'
    dec  edi
    mov  [edi], dl
    cmp  eax, 0
    jne  DecLoop                        ; more digits left
    INVOKE PrintText, edi               ; EDI = first digit
    ret
PrintDec32 ENDP

; ------------------------------------------------------------
; NextArg: read one word from the command line.
; Skips spaces and tabs, then copies the word into pArg.
; A word in double quotes may contain spaces: "C:\My Pics\a.bmp"
; (the quotes are not copied). Copies at most argMax-1 characters.
; Receives: pCmd   = where to start reading
;           pArg   = buffer for the word
;           argMax = size of that buffer in bytes
; Returns:  EAX = address just after the word,
;           or 0 if there is no word left (pArg is then empty)
; ------------------------------------------------------------
NextArg PROC USES ecx esi edi, pCmd:PTR BYTE, pArg:PTR BYTE, argMax:DWORD
    mov  esi, pCmd                      ; ESI = reading position
    mov  edi, pArg                      ; EDI = writing position
    mov  ecx, argMax
    dec  ecx                            ; ECX = room left (keep 1 byte for the zero)

SkipSpaces:
    mov  al, [esi]
    cmp  al, ' '
    je   SkipOne
    cmp  al, 9                          ; tab
    jne  SpacesDone
SkipOne:
    inc  esi
    jmp  SkipSpaces

SpacesDone:
    cmp  al, 0
    je   NoWord                         ; end of the command line
    cmp  al, '"'
    je   QuotedWord

PlainWord:                              ; copy until space, tab or end
    mov  al, [esi]
    cmp  al, 0
    je   WordDone
    cmp  al, ' '
    je   WordDone
    cmp  al, 9
    je   WordDone
    jecxz PlainSkip                     ; buffer full: read on but do not store
    mov  [edi], al
    inc  edi
    dec  ecx
PlainSkip:
    inc  esi
    jmp  PlainWord

QuotedWord:                             ; copy until the closing quote or end
    inc  esi                            ; skip the opening quote
QuotedLoop:
    mov  al, [esi]
    cmp  al, 0
    je   WordDone
    cmp  al, '"'
    je   QuoteEnd
    jecxz QuotedSkip
    mov  [edi], al
    inc  edi
    dec  ecx
QuotedSkip:
    inc  esi
    jmp  QuotedLoop
QuoteEnd:
    inc  esi                            ; skip the closing quote

WordDone:
    mov  BYTE PTR [edi], 0              ; end the copied word
    mov  eax, esi                       ; where the next word starts
    ret

NoWord:
    mov  BYTE PTR [edi], 0              ; empty word
    mov  eax, 0
    ret
NextArg ENDP

; ------------------------------------------------------------
; LoadFile (S1.3): read a whole file into a new heap buffer.
; Steps: CreateFile (open) -> GetFileSize -> HeapAlloc -> ReadFile -> CloseHandle
; The buffer is 1 byte bigger than the file (and zeroed), so an
; empty file still gets a valid buffer. Free it with FreeBuf.
; Receives: pPath  = file name
;           ppBuf  = address of a DWORD that gets the buffer address
;           pSize  = address of a DWORD that gets the file size
; Returns:  EAX = ERR_OK, ERR_FILE or ERR_MEMORY
;           (on error *ppBuf = 0 and *pSize = 0)
; ------------------------------------------------------------
LoadFile PROC USES ebx, pPath:PTR BYTE, ppBuf:PTR DWORD, pSize:PTR DWORD
    LOCAL hFile:DWORD, fileLen:DWORD, pData:DWORD, bytesRead:DWORD

    mov  ebx, ppBuf                     ; start with "nothing loaded"
    mov  DWORD PTR [ebx], 0
    mov  ebx, pSize
    mov  DWORD PTR [ebx], 0

    INVOKE CreateFile, pPath, GENERIC_READ, FILE_SHARE_READ, NULL,
           OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0
    cmp  eax, INVALID_HANDLE_VALUE
    je   OpenFailed                     ; file missing or no permission
    mov  hFile, eax

    INVOKE GetFileSize, hFile, NULL     ; EAX = size in bytes
    cmp  eax, INVALID_FILE_SIZE
    je   ReadFailed
    mov  fileLen, eax

    INVOKE GetProcessHeap               ; EAX = heap handle
    mov  ebx, fileLen
    inc  ebx                            ; one extra byte
    INVOKE HeapAlloc, eax, HEAP_ZERO_MEMORY, ebx
    cmp  eax, NULL
    je   NoMemory
    mov  pData, eax

    INVOKE ReadFile, hFile, pData, fileLen, ADDR bytesRead, NULL
    cmp  eax, 0
    je   ReadFailedFree                 ; ReadFile returned FALSE
    mov  eax, bytesRead
    cmp  eax, fileLen
    jne  ReadFailedFree                 ; did not get the whole file

    INVOKE CloseHandle, hFile
    mov  ebx, ppBuf                     ; give the results to the caller
    mov  eax, pData
    mov  [ebx], eax
    mov  ebx, pSize
    mov  eax, fileLen
    mov  [ebx], eax
    mov  eax, ERR_OK
    ret

ReadFailedFree:
    INVOKE FreeBuf, pData
ReadFailed:
    INVOKE CloseHandle, hFile
OpenFailed:
    mov  eax, ERR_FILE
    ret
NoMemory:
    INVOKE CloseHandle, hFile
    mov  eax, ERR_MEMORY
    ret
LoadFile ENDP

; ------------------------------------------------------------
; SaveFile (S1.3): write bufSize bytes from pBuf to a file.
; The file is created new (an old file with that name is replaced).
; If writing fails, the half-written file is deleted.
; Receives: pPath, pBuf, bufSize (may be 0 for an empty file)
; Returns:  EAX = ERR_OK or ERR_WRITE
; ------------------------------------------------------------
SaveFile PROC, pPath:PTR BYTE, pBuf:PTR BYTE, bufSize:DWORD
    LOCAL hFile:DWORD, written:DWORD

    INVOKE CreateFile, pPath, GENERIC_WRITE, 0, NULL,
           CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0
    cmp  eax, INVALID_HANDLE_VALUE
    je   OpenFailed                     ; bad folder, read-only, in use...
    mov  hFile, eax

    INVOKE WriteFile, hFile, pBuf, bufSize, ADDR written, NULL
    cmp  eax, 0
    je   WriteFailed                    ; WriteFile returned FALSE
    mov  eax, written
    cmp  eax, bufSize
    jne  WriteFailed                    ; disk full: not everything written

    INVOKE CloseHandle, hFile
    mov  eax, ERR_OK
    ret

WriteFailed:
    INVOKE CloseHandle, hFile
    INVOKE DeleteFile, pPath            ; do not leave a broken file behind
OpenFailed:
    mov  eax, ERR_WRITE
    ret
SaveFile ENDP

; ------------------------------------------------------------
; FreeBuf (S1.3): give a buffer from LoadFile back to the heap.
; Does nothing if pBuf is 0.
; Receives: pBuf
; Returns:  EAX = ERR_OK
; ------------------------------------------------------------
FreeBuf PROC, pBuf:PTR BYTE
    cmp  pBuf, NULL
    je   Done
    INVOKE GetProcessHeap               ; EAX = heap handle
    INVOKE HeapFree, eax, 0, pBuf
Done:
    mov  eax, ERR_OK
    ret
FreeBuf ENDP

; ------------------------------------------------------------
; AllocBuf (S5.2): get a zeroed buffer from the heap, 1 byte bigger
; than asked (like LoadFile), so a size of 0 still works.
; Free it with FreeBuf.
; Receives: bufSize
; Returns:  EAX = buffer address, or 0 if there is not enough memory
; ------------------------------------------------------------
AllocBuf PROC USES ebx ecx edx, bufSize:DWORD
    mov  ebx, bufSize
    inc  ebx                            ; one extra byte
    jz   NoMemory                       ; bufSize was FFFFFFFF
    ; (Windows functions may change ECX and EDX, but never EBX)
    INVOKE GetProcessHeap               ; EAX = heap handle
    INVOKE HeapAlloc, eax, HEAP_ZERO_MEMORY, ebx
    ret                                 ; EAX = address or NULL (0)
NoMemory:
    mov  eax, 0
    ret
AllocBuf ENDP

; ------------------------------------------------------------
; WipeBytes (S5.2): overwrite count bytes with zeros, so keys,
; passwords and plaintext do not stay in memory.
; Receives: pBuf (may be 0: then nothing happens), count
; ------------------------------------------------------------
WipeBytes PROC USES eax ecx edi, pBuf:PTR BYTE, count:DWORD
    mov  edi, pBuf
    cmp  edi, 0
    je   Done
    mov  ecx, count
    mov  al, 0
    cld
    rep  stosb
Done:
    ret
WipeBytes ENDP

; ------------------------------------------------------------
; ReadPassword (S5.2, rewritten in S8.1): read a password from the
; keyboard without showing it. We print one * per character.
; Backspace removes the last character, Enter ends.
; At most maxLen-1 characters; a zero byte is added.
;
; Why not Irvine's ReadChar: ReadChar calls ReadKey, and ReadKey
; empties the whole console input buffer (ReadKeyFlush) after EVERY
; key it reads. A key typed in the short time before the next read
; was thrown away, so fast typing lost letters. We tested a
; FlushConsoleInputBuffer before reading: it does not help (8 fast
; keys gave only the first one), because the flush inside ReadKey
; still happens after each key.
; Now we read the console's own key events with ReadConsoleInput.
; Windows keeps every event in a queue until we read it, and we
; never empty that queue, so no key is lost. Every key press gives
; a key-down and a key-up event; we use key-down events only.
; Receives: pBuf (maxLen bytes), maxLen, pLen = gets the length
; Returns:  EAX = ERR_OK
; ------------------------------------------------------------
ReadPassword PROC USES ebx ecx edx edi, pBuf:PTR BYTE, maxLen:DWORD, pLen:PTR DWORD
    LOCAL hIn:DWORD, eventsRead:DWORD, keyEvent:INPUT_RECORD
    INVOKE GetStdHandle, STD_INPUT_HANDLE
    mov  hIn, eax                       ; handle of the keyboard (console input)
    mov  edi, pBuf
    mov  ecx, 0                         ; ECX = characters so far
KeyLoop:
    push ecx                            ; Windows functions may change ECX
    INVOKE ReadConsoleInput, hIn, ADDR keyEvent, 1, ADDR eventsRead ; waits for 1 event
    pop  ecx
    cmp  eax, 0
    je   Finished                       ; no console (input redirected): stop
    cmp  keyEvent.EventType, KEY_EVENT
    jne  KeyLoop                        ; mouse, focus, resize event: ignore
    cmp  keyEvent.Event.bKeyDown, 0
    je   KeyLoop                        ; key released (key-up): ignore
    mov  dx, keyEvent.Event.wVirtualKeyCode
    cmp  dx, VK_RETURN
    je   Finished                       ; Enter
    cmp  dx, VK_BACK
    je   BackSpace
    mov  al, keyEvent.Event.uChar.AsciiChar ; the typed character (0 for Shift, F1, ...)
    cmp  al, ' '
    jb   KeyLoop                        ; other control keys and AL = 0: ignore
    mov  ebx, maxLen
    dec  ebx                            ; keep room for the zero byte
    cmp  ecx, ebx
    jae  KeyLoop                        ; full: ignore more keys
    mov  [edi + ecx], al
    inc  ecx
    INVOKE PrintText, ADDR starText
    jmp  KeyLoop
BackSpace:
    cmp  ecx, 0
    je   KeyLoop                        ; nothing to remove
    dec  ecx
    mov  BYTE PTR [edi + ecx], 0        ; forget that character
    INVOKE PrintText, ADDR eraseText
    jmp  KeyLoop
Finished:
    mov  BYTE PTR [edi + ecx], 0        ; end of text
    mov  ebx, pLen
    mov  [ebx], ecx
    INVOKE PrintCrlf
    mov  eax, ERR_OK
    ret
ReadPassword ENDP

; ------------------------------------------------------------
; PrintPadded (S6.2): print a text, then spaces until fieldWidth
; characters were printed (for table columns). A longer text is
; printed whole.
; Receives: pText, fieldWidth
; ------------------------------------------------------------
PrintPadded PROC USES eax ecx, pText:PTR BYTE, fieldWidth:DWORD
    INVOKE PrintText, pText
    INVOKE Str_length, pText            ; EAX = characters printed
    mov  ecx, fieldWidth
SpaceLoop:
    cmp  eax, ecx
    jae  Done                           ; column is full
    INVOKE PrintText, ADDR spaceText
    inc  eax
    jmp  SpaceLoop
Done:
    ret
PrintPadded ENDP

; ------------------------------------------------------------
; PrintDecPadded (S6.2): print an unsigned number right-aligned in
; fieldWidth columns: first count its digits (divide by 10 until
; 0), print the missing spaces, then the number.
; Receives: value, fieldWidth
; ------------------------------------------------------------
PrintDecPadded PROC USES eax ebx ecx edx, value:DWORD, fieldWidth:DWORD
    mov  eax, value
    mov  ebx, 10
    mov  ecx, 0                         ; ECX = number of digits
CountLoop:
    mov  edx, 0                         ; clear EDX before DIV
    div  ebx
    inc  ecx
    cmp  eax, 0
    jne  CountLoop
SpaceLoop:
    cmp  ecx, fieldWidth
    jae  PrintIt
    INVOKE PrintText, ADDR spaceText
    inc  ecx
    jmp  SpaceLoop
PrintIt:
    INVOKE PrintDec32, value
    ret
PrintDecPadded ENDP

; ------------------------------------------------------------
; ParseNumber (S6.2): turn typed digits into a number.
; Valid only if the text is 1 to 8 digits and nothing else.
;   value = value * 10 + digit, for each digit
; Receives: pText, textLen
; Returns:  EAX = the number (0 .. 99999999), or -1 if not valid
; ------------------------------------------------------------
ParseNumber PROC USES ebx ecx esi, pText:PTR BYTE, textLen:DWORD
    mov  ecx, textLen
    cmp  ecx, 0
    je   Invalid                        ; empty
    cmp  ecx, 8
    ja   Invalid                        ; too many digits
    mov  esi, pText
    mov  eax, 0                         ; EAX = value so far
DigitLoop:
    movzx ebx, BYTE PTR [esi]
    cmp  ebx, '0'
    jb   Invalid
    cmp  ebx, '9'
    ja   Invalid
    sub  ebx, '0'                       ; '0'..'9' -> 0..9
    imul eax, eax, 10
    add  eax, ebx
    inc  esi
    loop DigitLoop
    ret
Invalid:
    mov  eax, -1
    ret
ParseNumber ENDP

; ------------------------------------------------------------
; GetErrorText (S1.4): find the message for an error code.
;   address = errTable + errCode * ERR_MSG_LEN
; Codes above ERR_LAST give "Unknown error".
; Receives: errCode
; Returns:  EAX = address of the zero-terminated message
; ------------------------------------------------------------
GetErrorText PROC, errCode:DWORD
    mov  eax, errCode
    cmp  eax, ERR_LAST
    ja   Unknown                        ; unsigned: also catches "negative" codes
    imul eax, eax, ERR_MSG_LEN          ; row number * row length
    add  eax, OFFSET errTable           ; + start of the table
    ret
Unknown:
    mov  eax, OFFSET unknownErrText
    ret
GetErrorText ENDP

; ------------------------------------------------------------
; ShowError (S1.4): print "Error N: message" on its own line.
; Receives: errCode
; Returns:  EAX = ERR_OK
; ------------------------------------------------------------
ShowError PROC, errCode:DWORD
    INVOKE PrintText, ADDR errorWord    ; "Error "
    INVOKE PrintDec32, errCode          ; "N"
    INVOKE PrintText, ADDR colonText    ; ": "
    INVOKE GetErrorText, errCode        ; EAX = message
    INVOKE PrintText, eax
    INVOKE PrintCrlf
    mov  eax, ERR_OK
    ret
ShowError ENDP

; ------------------------------------------------------------
; ParseChoice (S1.4): check a typed menu choice.
; Valid only if the text is exactly ONE digit from '0' to the
; digit maxChoice (so maxChoice must be 0..9).
; Receives: pText = typed text, textLen = number of characters,
;           maxChoice = highest allowed choice
; Returns:  EAX = the choice 0..maxChoice, or -1 if not valid
; ------------------------------------------------------------
ParseChoice PROC USES esi, pText:PTR BYTE, textLen:DWORD, maxChoice:DWORD
    cmp  textLen, 1
    jne  Invalid                        ; empty, or more than one character
    mov  esi, pText
    movzx eax, BYTE PTR [esi]           ; EAX = the character
    cmp  eax, '0'
    jb   Invalid                        ; below '0'
    sub  eax, '0'                       ; '0'..'9' -> 0..9 (others become > 9)
    cmp  eax, maxChoice
    ja   Invalid                        ; above the highest choice
    ret                                 ; EAX = valid choice
Invalid:
    mov  eax, -1
    ret
ParseChoice ENDP

END
